import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'game.dart';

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
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const GamePage());
}

class GamePage extends StatefulWidget {
  const GamePage({super.key});
  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final game = GravityGame();
  late final Ticker ticker;
  StreamSubscription<AccelerometerEvent>? subscription;
  StreamSubscription<UserAccelerometerEvent>? userAccelerometerSubscription;
  Offset tilt = Offset.zero;
  Offset latestRawTilt = Offset.zero;
  Offset baseTilt = Offset.zero;
  double tiltZ = 0;
  Duration? last;
  DateTime? nextRepulsorAt;
  bool hasAccelerometerSample = false, calibrationPending = false;
  bool manual = false,
      sensorError = false,
      shakeSensorError = false,
      foreground = true;
  int get repulsorSecondsRemaining {
    final remaining = nextRepulsorAt?.difference(DateTime.now()).inSeconds ?? 0;
    return remaining > 0 ? remaining : 0;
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
            .listen((e) {
      latestRawTilt = Offset(-e.x, e.y);
      hasAccelerometerSample = true;
      if (calibrationPending) {
        baseTilt = latestRawTilt;
        calibrationPending = false;
      }
      if (!manual) {
        tilt = latestRawTilt - baseTilt;
        tiltZ = e.z;
      }
    }, onError: (Object e) {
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
        if (mounted) setState(() {});
      }
    }, onError: (Object e) {
      if (mounted) setState(() => shakeSensorError = true);
    });
  }

  void _calibrateToCurrentTilt() {
    if (hasAccelerometerSample) {
      baseTilt = latestRawTilt;
      calibrationPending = false;
      if (!manual) tilt = Offset.zero;
    } else {
      calibrationPending = true;
    }
  }

  void calibrate() {
    _calibrateToCurrentTilt();
    setState(() {});
  }

  void tick(Duration now) {
    final dt = last == null
        ? 0.0
        : ((now - last!).inMicroseconds / 1000000).clamp(0.0, .035).toDouble();
    last = now;
    if (!foreground || !game.running) return;
    final event = game.step(tilt, dt);
    if (event == 1) HapticFeedback.selectionClick();
    if (event == -1) HapticFeedback.heavyImpact();
    if (mounted) setState(() {});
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
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    subscription?.cancel();
    userAccelerometerSubscription?.cancel();
    ticker.dispose();
    super.dispose();
  }

  void start() {
    if (game.status == GameStatus.gameOver ||
        game.status == GameStatus.victory) {
      game.reset(game.size);
    }
    _calibrateToCurrentTilt();
    game.start();
    setState(() {});
  }

  Widget direction(IconData icon, Offset value) => Listener(
      onPointerDown: (_) => tilt = value,
      onPointerUp: (_) => tilt = Offset.zero,
      onPointerCancel: (_) => tilt = Offset.zero,
      child: Padding(
          padding: const EdgeInsets.all(10), child: Icon(icon, size: 32)));
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Gravity Ball · Flutter'), actions: [
        IconButton(
            tooltip: 'Reiniciar',
            onPressed: () => setState(() => game.reset(game.size)),
            icon: const Icon(Icons.refresh))
      ]),
      body: SafeArea(
          child: Column(children: [
        Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Text('Puntos: ${game.score}',
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold)),
                  Text('Vidas: ${game.lives}',
                      style: const TextStyle(fontSize: 20))
                ])),
        Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
                'Nivel ${game.level}/${GravityGame.maxLevel} · Objetivos ${game.levelCollected}/${game.levelGoal} · ${game.levelTimeRemaining.ceil()} s')),
        SwitchListTile(
            title: Text(sensorError
                ? 'Sensor no disponible · control manual'
                : 'Control manual (emulador)'),
            value: manual,
            onChanged: (v) => setState(() {
                  manual = v;
                  tilt = Offset.zero;
                  tiltZ = 0;
                  if (!manual && hasAccelerometerSample) {
                    tilt = latestRawTilt - baseTilt;
                  }
                })),
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                      onPressed: calibrate,
                      icon: const Icon(Icons.my_location),
                      label: const Text('Calibrar')),
                  Expanded(
                      child: Text(
                          shakeSensorError
                              ? 'Pulso Repulsor no disponible'
                              : 'Pulso Repulsor: ${repulsorSecondsRemaining > 0 ? '$repulsorSecondsRemaining s' : 'listo'}',
                          textAlign: TextAlign.end,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis))
                ])),
        Expanded(
            child: Padding(
                padding: const EdgeInsets.all(12),
                child: LayoutBuilder(builder: (context, c) {
                  final s = Size(c.maxWidth, c.maxHeight);
                  if (s != game.size) game.reset(s);
                  return ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Stack(fit: StackFit.expand, children: [
                        CustomPaint(painter: GamePainter(game)),
                        if (!game.running)
                          Center(
                              child: Card(
                                  child: Padding(
                                      padding: const EdgeInsets.all(20),
                                      child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                                game.status ==
                                                        GameStatus.victory
                                                    ? '¡Victoria!'
                                                    : game.status ==
                                                            GameStatus.gameOver
                                                        ? 'Juego terminado'
                                                        : 'Gravity Ball',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .headlineSmall),
                                            const SizedBox(height: 12),
                                            Text(
                                                game.status ==
                                                        GameStatus.victory
                                                    ? 'Completaste los ${GravityGame.maxLevel} niveles. Puntaje final: ${game.score}'
                                                    : game.status ==
                                                            GameStatus.gameOver
                                                        ? '${game.lives == 0 ? 'Te quedaste sin vidas' : 'Se agotó el tiempo'}. Puntaje: ${game.score}'
                                                        : 'Inclina el celular. Recoge los objetivos verdes y evita los obstáculos rojos.',
                                                textAlign: TextAlign.center),
                                            const SizedBox(height: 12),
                                            FilledButton(
                                                onPressed: start,
                                                child: Text(game.status ==
                                                            GameStatus
                                                                .victory ||
                                                        game.status ==
                                                            GameStatus.gameOver
                                                    ? 'Jugar de nuevo'
                                                    : 'Jugar / continuar'))
                                          ]))))
                      ]));
                }))),
        if (manual)
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            direction(Icons.arrow_back, const Offset(-6, 0)),
            direction(Icons.arrow_upward, const Offset(0, -6)),
            direction(Icons.arrow_downward, const Offset(0, 6)),
            direction(Icons.arrow_forward, const Offset(6, 0))
          ]),
        Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
                'X: ${tilt.dx.toStringAsFixed(1)}   Y: ${tilt.dy.toStringAsFixed(1)}   Z: ${tiltZ.toStringAsFixed(1)} m/s²')),
      ])));
}

class GamePainter extends CustomPainter {
  final GravityGame game;
  GamePainter(this.game);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(const Color(0xffeef2ff), BlendMode.src);
    final grid = Paint()..color = const Color(0xffdbe3f5);
    for (double x = 0; x < size.width; x += 32) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (double y = 0; y < size.height; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    for (var i = 0; i < game.obstacles.length; i++) {
      if (!game.isObstacleActive(i)) continue;
      final r = game.obstacles[i];
      canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(6)),
          Paint()..color = Colors.redAccent);
    }
    canvas.drawCircle(
        game.target, game.targetRadius, Paint()..color = Colors.green);
    canvas.drawCircle(
        game.ball, game.radius, Paint()..color = Colors.deepOrange);
    canvas.drawCircle(
        game.ball - const Offset(4, 4), 4, Paint()..color = Colors.white70);
  }

  @override
  bool shouldRepaint(covariant GamePainter oldDelegate) => true;
}
