import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'game.dart';

const _background = Color(0xff080d1a);
const _panel = Color(0xff111a2b);
const _cyan = Color(0xff36f1e2);
const _violet = Color(0xffa77bff);
const _pink = Color(0xffff4f8b);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const GravityApp());
}

class GravityApp extends StatelessWidget {
  const GravityApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(
            seedColor: _cyan,
            brightness: Brightness.dark,
          ),
          scaffoldBackgroundColor: _background,
          useMaterial3: true,
        ),
        home: const GamePage(),
      );
}

class GamePage extends StatefulWidget {
  const GamePage({super.key});

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final GravityGame game = GravityGame();
  final ValueNotifier<int> _frameRevision = ValueNotifier<int>(0);
  final List<Offset> _trail = [];
  final List<GameParticle> _particles = [];
  final Random _random = Random();

  late final Ticker ticker;
  StreamSubscription<AccelerometerEvent>? subscription;
  StreamSubscription<UserAccelerometerEvent>? userAccelerometerSubscription;

  Offset tilt = Offset.zero;
  Offset latestRawTilt = Offset.zero;
  Offset baseTilt = Offset.zero;
  double tiltZ = 0;
  Duration? last;
  DateTime? nextRepulsorAt;

  GameDifficulty _selectedDifficulty = GameDifficulty.normal;
  bool _showHome = true;
  bool _paused = false;
  bool hasAccelerometerSample = false, calibrationPending = false;
  bool manual = false,
      sensorError = false,
      shakeSensorError = false,
      foreground = true;
  int _highScore = 0;

  Duration get _repulsorRemaining {
    final remaining = nextRepulsorAt?.difference(DateTime.now());
    return remaining == null || remaining.isNegative
        ? Duration.zero
        : remaining;
  }

  double get _repulsorProgress {
    final remaining = _repulsorRemaining.inMilliseconds / 1000;
    return (1 - remaining / 8).clamp(0.0, 1.0);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ticker = createTicker(tick)..start();
    listen();
  }

  void listen() {
    subscription =
        accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval)
            .listen((event) {
      latestRawTilt = Offset(-event.x, event.y);
      hasAccelerometerSample = true;
      if (calibrationPending) {
        baseTilt = latestRawTilt;
        calibrationPending = false;
      }
      if (!manual) {
        tilt = latestRawTilt - baseTilt;
        tiltZ = event.z;
      }
    }, onError: (Object error) {
      if (mounted) {
        setState(() {
          sensorError = true;
          manual = true;
          tilt = Offset.zero;
          tiltZ = 0;
        });
      }
    });

    userAccelerometerSubscription = userAccelerometerEventStream(
            samplingPeriod: SensorInterval.gameInterval)
        .listen((event) {
      if (!foreground || !game.running) return;
      final magnitude = sqrt(
        event.x * event.x + event.y * event.y + event.z * event.z,
      );
      final now = DateTime.now();
      if (magnitude > 18 &&
          (nextRepulsorAt == null || !now.isBefore(nextRepulsorAt!))) {
        game.activateRepulsor();
        nextRepulsorAt = now.add(const Duration(seconds: 8));
        HapticFeedback.mediumImpact();
        _frameRevision.value++;
      }
    }, onError: (Object error) {
      if (mounted) setState(() => shakeSensorError = true);
    });
  }

  void _calibrate() {
    if (hasAccelerometerSample) {
      baseTilt = latestRawTilt;
      calibrationPending = false;
      if (!manual) tilt = Offset.zero;
    } else {
      calibrationPending = true;
    }
    setState(() {});
  }

  void tick(Duration now) {
    final dt = last == null
        ? 0.0
        : ((now - last!).inMicroseconds / 1000000).clamp(0.0, .035).toDouble();
    last = now;
    if (!foreground || _showHome) return;

    final wasRunning = game.running;
    if (wasRunning) {
      final previousStatus = game.status;
      final previousBall = game.ball;
      final previousTarget = game.target;
      final event = game.step(tilt, dt);
      if (event == 1) {
        HapticFeedback.selectionClick();
        _explode(previousTarget, _cyan);
      } else if (event == -1) {
        HapticFeedback.heavyImpact();
        _explode(previousBall, _pink);
        _trail.clear();
      }
      _rememberBallPosition();
      _advanceParticles(dt);
      _highScore = max(_highScore, game.score);
      if (game.status != previousStatus && mounted) setState(() {});
    } else if (_particles.isNotEmpty) {
      _advanceParticles(dt);
    }

    if (wasRunning || _particles.isNotEmpty) {
      _frameRevision.value++;
    }
  }

  void _rememberBallPosition() {
    if (_trail.isEmpty || (_trail.last - game.ball).distance >= 2) {
      _trail.add(game.ball);
      if (_trail.length > 10) _trail.removeAt(0);
    }
  }

  void _explode(Offset origin, Color color) {
    for (var i = 0; i < 16; i++) {
      final angle = _random.nextDouble() * pi * 2;
      final speed = 55 + _random.nextDouble() * 150;
      _particles.add(GameParticle(
        position: origin,
        velocity: Offset(cos(angle) * speed, sin(angle) * speed),
        color: color,
        lifetime: .35 + _random.nextDouble() * .3,
      ));
    }
    if (_particles.length > 64) {
      _particles.removeRange(0, _particles.length - 64);
    }
  }

  void _advanceParticles(double dt) {
    for (final particle in _particles) {
      particle.position += particle.velocity * dt;
      particle.velocity *= .96;
      particle.age += dt;
    }
    _particles.removeWhere((particle) => particle.age >= particle.lifetime);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (kIsWeb && state == AppLifecycleState.inactive) return;

    foreground = state == AppLifecycleState.resumed;
    if (!foreground) {
      subscription?.pause();
      userAccelerometerSubscription?.pause();
      tilt = Offset.zero;
      tiltZ = 0;
    } else {
      if (subscription?.isPaused ?? false) subscription?.resume();
      if (userAccelerometerSubscription?.isPaused ?? false) {
        userAccelerometerSubscription?.resume();
      }
      last = null;
      _frameRevision.value++;
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    subscription?.cancel();
    userAccelerometerSubscription?.cancel();
    ticker.dispose();
    _frameRevision.dispose();
    super.dispose();
  }

  void _beginGame() {
    game.reset(game.size, difficulty: _selectedDifficulty);
    nextRepulsorAt = null;
    _trail.clear();
    _particles.clear();
    _paused = false;
    game.start();
    setState(() => _showHome = false);
  }

  void _restartGame() {
    game.reset(game.size, difficulty: _selectedDifficulty);
    nextRepulsorAt = null;
    _trail.clear();
    _particles.clear();
    _paused = false;
    game.start();
    setState(() {});
    _frameRevision.value++;
  }

  void _pauseGame() {
    game.running = false;
    _paused = true;
    setState(() {});
    _frameRevision.value++;
  }

  void _resumeGame() {
    _paused = false;
    game.start();
    setState(() {});
    _frameRevision.value++;
  }

  void _goHome() {
    game.running = false;
    _paused = false;
    setState(() => _showHome = true);
  }

  void _nextLevel() {
    game.advanceToNextLevel();
    _trail.clear();
    _particles.clear();
    setState(() {});
    _frameRevision.value++;
  }

  Widget _difficultyOption(
      GameDifficulty difficulty, String title, String hint) {
    final selected = _selectedDifficulty == difficulty;
    final foreground = selected ? _background : const Color(0xffc5cde0);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: selected
            ? FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _cyan,
                  foregroundColor: foreground,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () =>
                    setState(() => _selectedDifficulty = difficulty),
                child: Column(
                  children: [
                    Text(title,
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(hint, style: const TextStyle(fontSize: 11)),
                  ],
                ),
              )
            : OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xffc5cde0),
                  side: const BorderSide(color: Color(0xff35415b)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () =>
                    setState(() => _selectedDifficulty = difficulty),
                child: Column(
                  children: [
                    Text(title,
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(hint, style: const TextStyle(fontSize: 11)),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildHome() => Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(.15, -.5),
            radius: 1.25,
            colors: [Color(0xff182443), _background],
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 82,
                      height: 82,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _cyan.withValues(alpha: .1),
                        border: Border.all(color: _cyan.withValues(alpha: .45)),
                        boxShadow: [
                          BoxShadow(
                            color: _cyan.withValues(alpha: .22),
                            blurRadius: 28,
                          )
                        ],
                      ),
                      child: const Icon(Icons.sports_esports,
                          size: 42, color: _cyan),
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      'GRAVITY',
                      style: TextStyle(
                        fontSize: 38,
                        height: 1,
                        letterSpacing: 7,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const Text(
                      'BALL',
                      style: TextStyle(
                        fontSize: 38,
                        height: 1.15,
                        letterSpacing: 12,
                        fontWeight: FontWeight.w300,
                        color: _cyan,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'INCLINA · ESQUIVA · DOMINA',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xff8793ad),
                        fontSize: 11,
                        letterSpacing: 2,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 38),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text('DIFICULTAD',
                          style:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                    letterSpacing: 1.4,
                                    color: const Color(0xffaab5cb),
                                  )),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _difficultyOption(
                            GameDifficulty.normal, 'NORMAL', 'Equilibrado'),
                        _difficultyOption(
                            GameDifficulty.hard, 'DIFÍCIL', 'Más presión'),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: _panel.withValues(alpha: .8),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xff293550)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.emoji_events,
                              color: Color(0xffffd166)),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text('RÉCORD MÁXIMO',
                                style: TextStyle(
                                    color: Color(0xff9aa7bf),
                                    letterSpacing: 1,
                                    fontSize: 11)),
                          ),
                          Text('$_highScore',
                              style: const TextStyle(
                                  fontSize: 20,
                                  color: Color(0xffffd166),
                                  fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: FilledButton.icon(
                        onPressed: _beginGame,
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text('JUGAR',
                            style: TextStyle(
                                fontWeight: FontWeight.w900, letterSpacing: 2)),
                        style: FilledButton.styleFrom(
                          backgroundColor: _cyan,
                          foregroundColor: _background,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _buildToolbar() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
        child: Row(
          children: [
            const Icon(Icons.brightness_1, size: 10, color: _cyan),
            const SizedBox(width: 9),
            const Expanded(
              child: Text(
                'GRAVITY BALL',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.4,
                ),
              ),
            ),
            Text(
              game.difficulty == GameDifficulty.hard ? 'DIFÍCIL' : 'NORMAL',
              style: const TextStyle(
                color: _violet,
                fontSize: 9,
                letterSpacing: .7,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: 'Calibrar sensor',
              onPressed: _calibrate,
              icon: const Icon(Icons.my_location, color: _cyan),
            ),
            IconButton(
              tooltip: 'Pausar',
              onPressed: game.running ? _pauseGame : null,
              icon: const Icon(Icons.pause_rounded),
            ),
          ],
        ),
      );

  Widget _hudCard({
    required String label,
    required Widget value,
    required IconData icon,
    Color accent = _cyan,
  }) =>
      Expanded(
        child: Container(
          height: 66,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.fromLTRB(7, 7, 5, 6),
          decoration: BoxDecoration(
            color: _panel,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xff26324b)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(icon, size: 12, color: accent),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Color(0xff8996b0),
                          fontSize: 9,
                          letterSpacing: .6,
                          fontWeight: FontWeight.w700),
                    ),
                  )
                ],
              ),
              value,
            ],
          ),
        ),
      );

  Widget _buildHud() => Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                _hudCard(
                  label: 'NIVEL',
                  icon: Icons.flag_rounded,
                  value: Text('${game.level}/${GravityGame.maxLevel}',
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w900)),
                ),
                _hudCard(
                  label: 'TIEMPO',
                  icon: Icons.timer_outlined,
                  accent: game.levelTimeRemaining <= 8 ? _pink : _violet,
                  value: Text('${game.levelTimeRemaining.ceil()}s',
                      style: TextStyle(
                          fontSize: 18,
                          color: game.levelTimeRemaining <= 8 ? _pink : null,
                          fontWeight: FontWeight.w900)),
                ),
                _hudCard(
                  label: 'PUNTOS',
                  icon: Icons.bolt,
                  accent: const Color(0xffffd166),
                  value: Row(
                    children: [
                      Flexible(
                        child: Text('${game.score}',
                            maxLines: 1,
                            overflow: TextOverflow.fade,
                            softWrap: false,
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.w900)),
                      ),
                      const SizedBox(width: 2),
                      Text('x${game.combo}',
                          style: const TextStyle(
                              color: _cyan,
                              fontSize: 10,
                              fontWeight: FontWeight.w900)),
                    ],
                  ),
                ),
                _hudCard(
                  label: 'VIDAS',
                  icon: Icons.favorite,
                  accent: _pink,
                  value: Row(
                    children: List.generate(
                      3,
                      (index) => Icon(
                        index < game.lives
                            ? Icons.favorite
                            : Icons.favorite_border,
                        size: 13,
                        color: index < game.lives
                            ? _pink
                            : const Color(0xff566078),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 9, 18, 6),
            child: Row(
              children: [
                const Icon(Icons.bolt, size: 16, color: _cyan),
                const SizedBox(width: 5),
                const Text('PULSO',
                    style: TextStyle(
                        color: Color(0xffaab5cb),
                        fontSize: 10,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w800)),
                const SizedBox(width: 10),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                      value: _repulsorProgress,
                      minHeight: 5,
                      backgroundColor: const Color(0xff26324b),
                      valueColor: const AlwaysStoppedAnimation<Color>(_cyan),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  shakeSensorError
                      ? 'OFF'
                      : _repulsorRemaining == Duration.zero
                          ? 'LISTO'
                          : '${_repulsorRemaining.inSeconds + 1}s',
                  style: const TextStyle(
                      color: _cyan, fontSize: 9, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ],
      );

  Widget _buildControls() => Padding(
        padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    sensorError
                        ? 'Sensor no disponible · control manual'
                        : 'Control manual',
                    style:
                        const TextStyle(color: Color(0xff9aa7bf), fontSize: 12),
                  ),
                ),
                Switch(
                  value: manual,
                  onChanged: (value) => setState(() {
                    manual = value;
                    tilt = Offset.zero;
                    tiltZ = 0;
                    if (!manual && hasAccelerometerSample) {
                      tilt = latestRawTilt - baseTilt;
                    }
                  }),
                ),
              ],
            ),
            if (manual)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _direction(Icons.arrow_back, const Offset(-6, 0)),
                  _direction(Icons.arrow_upward, const Offset(0, -6)),
                  _direction(Icons.arrow_downward, const Offset(0, 6)),
                  _direction(Icons.arrow_forward, const Offset(6, 0)),
                ],
              ),
          ],
        ),
      );

  Widget _direction(IconData icon, Offset value) => Listener(
        onPointerDown: (_) => tilt = value,
        onPointerUp: (_) => tilt = Offset.zero,
        onPointerCancel: (_) => tilt = Offset.zero,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 5),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _panel,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xff35415b)),
          ),
          child: Icon(icon, size: 23, color: _cyan),
        ),
      );

  Widget? _activeOverlay() {
    if (_paused) {
      return _buildModal(
        icon: Icons.pause_circle_outline,
        color: _cyan,
        title: 'PAUSA',
        subtitle: 'Tómate un respiro. Tu partida está segura.',
        actions: [
          _modalButton('REANUDAR', _resumeGame, primary: true),
          _modalButton('MENÚ PRINCIPAL', _goHome),
        ],
      );
    }
    switch (game.status) {
      case GameStatus.levelComplete:
        return _buildModal(
          icon: Icons.flag_circle_outlined,
          color: _cyan,
          title: 'NIVEL ${game.level} COMPLETADO',
          subtitle:
              'Objetivos: ${game.levelCollected} · Puntaje: ${game.score}',
          actions: [
            _modalButton('SIGUIENTE NIVEL', _nextLevel, primary: true),
            _modalButton('REINTENTAR', _restartGame),
          ],
        );
      case GameStatus.victory:
        return _buildModal(
          icon: Icons.emoji_events_outlined,
          color: const Color(0xffffd166),
          title: '¡VICTORIA!',
          subtitle:
              'Completaste los ${GravityGame.maxLevel} niveles.\nPuntaje ${game.score} · Objetivos ${game.totalCollected}',
          actions: [
            _modalButton('JUGAR DE NUEVO', _restartGame, primary: true),
            _modalButton('MENÚ PRINCIPAL', _goHome),
          ],
        );
      case GameStatus.gameOver:
        return _buildModal(
          icon: Icons.heart_broken_outlined,
          color: _pink,
          title: 'PARTIDA TERMINADA',
          subtitle:
              '${game.lives == 0 ? 'Sin vidas' : 'Tiempo agotado'} · Nivel ${game.level}\nPuntaje ${game.score} · Récord $_highScore',
          actions: [
            _modalButton('REINTENTAR', _restartGame, primary: true),
            _modalButton('MENÚ PRINCIPAL', _goHome),
          ],
        );
      case GameStatus.ready:
      case GameStatus.playing:
        return null;
    }
  }

  Widget _buildModal({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required List<Widget> actions,
  }) =>
      Container(
        color: Colors.black.withValues(alpha: .72),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(22),
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Container(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
              decoration: BoxDecoration(
                color: const Color(0xff111a2b),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: color.withValues(alpha: .55)),
                boxShadow: [
                  BoxShadow(color: color.withValues(alpha: .18), blurRadius: 30)
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 48, color: color),
                  const SizedBox(height: 14),
                  Text(title,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: color,
                          fontSize: 19,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w900)),
                  const SizedBox(height: 10),
                  Text(subtitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Color(0xffaab5cb), height: 1.5)),
                  const SizedBox(height: 20),
                  ...actions,
                ],
              ),
            ),
          ),
        ),
      );

  Widget _modalButton(String label, VoidCallback onPressed,
          {bool primary = false}) =>
      SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.only(top: 7),
          child: primary
              ? FilledButton(
                  onPressed: onPressed,
                  style: FilledButton.styleFrom(
                    backgroundColor: _cyan,
                    foregroundColor: _background,
                  ),
                  child: Text(label,
                      style: const TextStyle(fontWeight: FontWeight.w900)),
                )
              : OutlinedButton(
                  onPressed: onPressed,
                  child: Text(label,
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
        ),
      );

  Widget _buildGame() => Column(
        children: [
          _buildToolbar(),
          AnimatedBuilder(
            animation: _frameRevision,
            builder: (context, _) => _buildHud(),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final boardSize =
                      Size(constraints.maxWidth, constraints.maxHeight);
                  if (boardSize.width >= 40 &&
                      boardSize.height >= 40 &&
                      boardSize != game.size) {
                    game.resize(boardSize);
                  }
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        RepaintBoundary(
                          child: CustomPaint(
                            painter: GamePainter(
                              game: game,
                              trail: _trail,
                              particles: _particles,
                              repulsorProgress: () => _repulsorProgress,
                              repaint: _frameRevision,
                            ),
                          ),
                        ),
                        if (_paused ||
                            game.status == GameStatus.levelComplete ||
                            game.status == GameStatus.victory ||
                            game.status == GameStatus.gameOver)
                          Positioned.fill(child: _activeOverlay()!),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          _buildControls(),
        ],
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: _showHome ? _buildHome() : _buildGame(),
        ),
      );
}

class GameParticle {
  Offset position;
  Offset velocity;
  final Color color;
  final double lifetime;
  double age = 0;

  GameParticle({
    required this.position,
    required this.velocity,
    required this.color,
    required this.lifetime,
  });
}

class GamePainter extends CustomPainter {
  final GravityGame game;
  final List<Offset> trail;
  final List<GameParticle> particles;
  final double Function() repulsorProgress;

  GamePainter({
    required this.game,
    required this.trail,
    required this.particles,
    required this.repulsorProgress,
    required Listenable repaint,
  }) : super(repaint: repaint);

  static final Paint _gridPaint = Paint()..color = const Color(0x1c70a1cc);
  static final Paint _softGridPaint = Paint()..color = const Color(0x0d70a1cc);
  static final Paint _glowPaint = Paint()
    ..color = _cyan.withValues(alpha: .25)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 13);
  static final Paint _obstacleGlowPaint = Paint()
    ..color = _pink.withValues(alpha: .32)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9);
  static final Paint _ballGlowPaint = Paint()
    ..color = _cyan.withValues(alpha: .75)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
  static final Paint _targetGlowPaint = Paint()
    ..color = const Color(0xff72ff9a).withValues(alpha: .75)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(_background, BlendMode.src);

    for (double x = 0; x < size.width; x += 32) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), _gridPaint);
    }
    for (double y = 0; y < size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), _gridPaint);
    }
    for (double x = 16; x < size.width; x += 128) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), _softGridPaint);
    }

    _drawSpawnZone(canvas, size);
    _drawRepulsor(canvas, size);
    _drawObstacles(canvas);
    _drawTarget(canvas);
    _drawTrail(canvas);
    _drawParticles(canvas);
    _drawBall(canvas);
  }

  void _drawSpawnZone(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(center, 38, _glowPaint);
    canvas.drawCircle(
      center,
      33,
      Paint()
        ..color = const Color(0x287ce8ff)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.drawCircle(
      center,
      25,
      Paint()
        ..color = const Color(0x1c7ce8ff)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  void _drawRepulsor(Canvas canvas, Size size) {
    final center = Offset(size.width - 26, 26);
    final rect = Rect.fromCircle(center: center, radius: 13);
    canvas.drawArc(
      rect,
      0,
      pi * 2,
      false,
      Paint()
        ..color = const Color(0xff26324b)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawArc(
      rect,
      -pi / 2,
      pi * 2 * repulsorProgress().clamp(0.0, 1.0),
      false,
      Paint()
        ..color = _cyan
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3,
    );
    canvas.drawCircle(center, 3, Paint()..color = _cyan);
  }

  void _drawObstacles(Canvas canvas) {
    for (var i = 0; i < game.obstacles.length; i++) {
      if (!game.isObstacleActive(i)) continue;
      final rect =
          RRect.fromRectAndRadius(game.obstacles[i], const Radius.circular(7));
      canvas.drawRRect(rect, _obstacleGlowPaint);
      canvas.drawRRect(
        rect,
        Paint()..color = const Color(0xff5d1b3d),
      );
      canvas.drawRRect(
        rect,
        Paint()
          ..color = _pink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
  }

  void _drawTarget(Canvas canvas) {
    canvas.drawCircle(game.target, game.targetRadius + 5, _targetGlowPaint);
    canvas.drawCircle(
      game.target,
      game.targetRadius,
      Paint()..color = const Color(0xff63ff9c),
    );
    canvas.drawCircle(
      game.target,
      game.targetRadius - 4,
      Paint()..color = const Color(0xff173e35),
    );
    canvas.drawCircle(
      game.target,
      3,
      Paint()..color = const Color(0xffe6ffef),
    );
  }

  void _drawTrail(Canvas canvas) {
    for (var i = 0; i < trail.length; i++) {
      final progress = (i + 1) / trail.length;
      canvas.drawCircle(
        trail[i],
        game.radius * (.2 + progress * .45),
        Paint()..color = _cyan.withValues(alpha: .035 + progress * .24),
      );
    }
  }

  void _drawParticles(Canvas canvas) {
    for (final particle in particles) {
      final progress = (particle.age / particle.lifetime).clamp(0.0, 1.0);
      final alpha = (1 - progress).clamp(0.0, 1.0);
      canvas.drawCircle(
        particle.position,
        1.5 + (1 - progress) * 2.5,
        Paint()..color = particle.color.withValues(alpha: alpha),
      );
    }
  }

  void _drawBall(Canvas canvas) {
    canvas.drawCircle(game.ball, game.radius + 3, _ballGlowPaint);
    canvas.drawCircle(
      game.ball,
      game.radius,
      Paint()..color = _cyan,
    );
    canvas.drawCircle(
      game.ball - const Offset(4, 5),
      game.radius * .42,
      Paint()..color = const Color(0xffeaffff),
    );
  }

  @override
  bool shouldRepaint(covariant GamePainter oldDelegate) =>
      oldDelegate.game != game ||
      oldDelegate.trail != trail ||
      oldDelegate.particles != particles;
}
