import 'dart:math';
import 'package:flutter/widgets.dart';

enum GameStatus { ready, playing, levelComplete, victory, gameOver }

enum GameDifficulty { normal, hard }

enum PowerUpType { shield, magnet, slowMotion }

class PowerUp {
  final Offset position;
  final PowerUpType type;

  const PowerUp({required this.position, required this.type});
}

class GravityGame {
  static const int maxLevel = 5;
  static const int maxCombo = 5;
  static const int timeBonusPerSecond = 5;

  static const List<_LevelConfig> _levels = [
    _LevelConfig(5, 30, 3, 0, 12),
    _LevelConfig(6, 32, 4, 1, 11),
    _LevelConfig(8, 34, 5, 2, 10),
    _LevelConfig(10, 37, 6, 3, 9),
    _LevelConfig(12, 40, 7, 4, 8),
  ];

  static const List<Rect> _staticObstacleLayout = [
    Rect.fromLTRB(.12, .30, .45, .35),
    Rect.fromLTRB(.55, .60, .88, .65),
    Rect.fromLTRB(.20, .78, .60, .83),
    Rect.fromLTRB(.05, .46, .30, .50),
    Rect.fromLTRB(.66, .38, .94, .42),
    Rect.fromLTRB(.32, .17, .68, .21),
    Rect.fromLTRB(.02, .66, .29, .70),
  ];

  static const List<_MovingObstacleLayout> _movingObstacleLayout = [
    _MovingObstacleLayout(.05, .14, .23, .025, true),
    _MovingObstacleLayout(.78, .17, .025, .20, false),
    _MovingObstacleLayout(.05, .43, .22, .025, true),
    _MovingObstacleLayout(.76, .68, .025, .18, false),
  ];

  final Random random;
  GravityGame({Random? random}) : random = random ?? Random();

  Size size = Size.zero;
  Offset ball = Offset.zero, velocity = Offset.zero, target = Offset.zero;
  List<Rect> obstacles = [];
  List<Offset> obstacleVelocities = [];
  List<double> obstacleDisabledUntil = [];
  PowerUp? powerUp;
  int score = 0, lives = 3;
  int level = 1, levelCollected = 0, totalCollected = 0, combo = 1;
  bool running = false;
  GameStatus status = GameStatus.ready;
  GameDifficulty difficulty = GameDifficulty.normal;
  double elapsed = 0, levelTimeRemaining = 30;
  double? _lastTargetCollectionElapsed;
  double _nextPowerUpAt = 8;
  double _shieldUntil = 0;
  double _magnetUntil = 0;
  double _slowMotionUntil = 0;
  double _targetRadius = 12;

  int get levelGoal {
    final targetCount = _levels[level - 1].targetCount;
    return difficulty == GameDifficulty.hard
        ? (targetCount * 1.25).ceil()
        : targetCount;
  }

  double get radius => 14;
  double get targetRadius => _targetRadius;
  bool get shieldActive => elapsed < _shieldUntil;
  bool get magnetActive => elapsed < _magnetUntil;
  bool get slowMotionActive => elapsed < _slowMotionUntil;
  double get activePowerUpRemaining {
    final until = max(_shieldUntil, max(_magnetUntil, _slowMotionUntil));
    return max(0, until - elapsed);
  }

  int get movingObstacleCount =>
      obstacleVelocities.where((velocity) => velocity != Offset.zero).length;

  static Offset tiltRelativeTo(Offset rawTilt, Offset baseTilt) =>
      rawTilt - baseTilt;

  void reset(Size s, {GameDifficulty? difficulty}) {
    size = s;
    if (difficulty != null) this.difficulty = difficulty;
    score = 0;
    lives = 3;
    level = 1;
    levelCollected = 0;
    totalCollected = 0;
    combo = 1;
    _lastTargetCollectionElapsed = null;
    _nextPowerUpAt = 8;
    _shieldUntil = 0;
    _magnetUntil = 0;
    _slowMotionUntil = 0;
    powerUp = null;
    running = false;
    status = GameStatus.ready;
    elapsed = 0;
    ball = Offset(s.width / 2, s.height / 2);
    velocity = Offset.zero;
    _loadLevel();
  }

  void resize(Size s) {
    if (s == size) return;
    final remainingTime = levelTimeRemaining;
    size = s;
    _loadLevel();
    levelTimeRemaining = remainingTime;
  }

  void start() {
    if (status == GameStatus.levelComplete ||
        status == GameStatus.victory ||
        status == GameStatus.gameOver) {
      return;
    }
    status = GameStatus.playing;
    running = true;
  }

  void advanceToNextLevel() {
    if (status != GameStatus.levelComplete || level >= maxLevel) return;
    level++;
    levelCollected = 0;
    combo = 1;
    _lastTargetCollectionElapsed = null;
    _loadLevel();
    status = GameStatus.playing;
    running = true;
  }

  void _loadLevel() {
    final config = _levels[level - 1];
    final timeScale = difficulty == GameDifficulty.hard ? .75 : 1.0;
    levelTimeRemaining = config.timeLimit * timeScale;
    _targetRadius = config.targetRadius;

    obstacles = [];
    obstacleVelocities = [];
    obstacleDisabledUntil = [];

    final extraObstacle = difficulty == GameDifficulty.hard ? 1 : 0;
    final staticObstacleCount = min(_staticObstacleLayout.length,
        config.staticObstacleCount + extraObstacle);
    for (var i = 0; i < staticObstacleCount; i++) {
      final layout = _staticObstacleLayout[i];
      obstacles.add(Rect.fromLTRB(
        layout.left * size.width,
        layout.top * size.height,
        layout.right * size.width,
        layout.bottom * size.height,
      ));
      obstacleVelocities.add(Offset.zero);
    }

    for (var i = 0; i < config.movingObstacleCount; i++) {
      final layout = _movingObstacleLayout[i];
      final rect = Rect.fromLTWH(
        layout.x * size.width,
        layout.y * size.height,
        layout.width * size.width,
        layout.height * size.height,
      );
      obstacles.add(rect);
      final difficultySpeed = difficulty == GameDifficulty.hard ? 1.35 : 1.0;
      final speed = (layout.horizontal
              ? size.width * (.25 + .04 * (level - 1))
              : size.height * (.20 + .03 * (level - 1))) *
          difficultySpeed;
      obstacleVelocities.add(
        layout.horizontal ? Offset(speed, 0) : Offset(0, speed),
      );
    }

    obstacleDisabledUntil = List<double>.filled(obstacles.length, 0);
    powerUp = null;
    _nextPowerUpAt = elapsed + 8;
    ball = Offset(size.width / 2, size.height / 2);
    velocity = Offset.zero;
    relocate();
  }

  bool isObstacleActive(int index) => elapsed >= obstacleDisabledUntil[index];

  int activateRepulsor({double radius = 150, double duration = 2.5}) {
    var disabled = 0;
    for (var i = 0; i < obstacles.length; i++) {
      final rect = obstacles[i];
      final nearest = Offset(
        ball.dx.clamp(rect.left, rect.right).toDouble(),
        ball.dy.clamp(rect.top, rect.bottom).toDouble(),
      );
      if ((ball - nearest).distance <= radius) {
        obstacleDisabledUntil[i] = elapsed + duration;
        disabled++;
      }
    }
    return disabled;
  }

  bool hits(Offset p, double r, Rect rect) {
    final nearest = Offset(p.dx.clamp(rect.left, rect.right).toDouble(),
        p.dy.clamp(rect.top, rect.bottom).toDouble());
    return (p - nearest).distance <= r;
  }

  void relocate() {
    for (int i = 0; i < 300; i++) {
      final p = Offset(20 + random.nextDouble() * max(0, size.width - 40),
          20 + random.nextDouble() * max(0, size.height - 40));
      if ((p - ball).distance > radius + targetRadius + 12 &&
          !obstacles.any((r) => hits(p, targetRadius + 4, r))) {
        target = p;
        return;
      }
    }
    target = const Offset(20, 20);
  }

  void _maybeSpawnPowerUp() {
    if (powerUp != null || elapsed < _nextPowerUpAt) return;

    final types = PowerUpType.values;
    for (var attempt = 0; attempt < 100; attempt++) {
      final position = Offset(
        24 + random.nextDouble() * max(0, size.width - 48),
        24 + random.nextDouble() * max(0, size.height - 48),
      );
      final isSafe = (position - ball).distance > 70 &&
          (position - target).distance > 35 &&
          (position - Offset(size.width / 2, size.height / 2)).distance > 58 &&
          !obstacles.any((rect) => hits(position, 16, rect));
      if (isSafe) {
        powerUp = PowerUp(
          position: position,
          type: types[random.nextInt(types.length)],
        );
        _nextPowerUpAt = elapsed + 15;
        return;
      }
    }

    _nextPowerUpAt = elapsed + 3;
  }

  void _collectPowerUp() {
    final collected = powerUp;
    if (collected == null) return;

    final expiresAt = elapsed + 5;
    switch (collected.type) {
      case PowerUpType.shield:
        _shieldUntil = expiresAt;
      case PowerUpType.magnet:
        _magnetUntil = expiresAt;
      case PowerUpType.slowMotion:
        _slowMotionUntil = expiresAt;
    }
    powerUp = null;
  }

  void _moveObstacles(double dt) {
    for (var i = 0; i < obstacles.length; i++) {
      var rect = obstacles[i];
      var obstacleVelocity = obstacleVelocities[i];
      if (obstacleVelocity == Offset.zero) continue;

      final speedScale = slowMotionActive ? .5 : 1.0;
      var left = rect.left + obstacleVelocity.dx * dt * speedScale;
      var top = rect.top + obstacleVelocity.dy * dt * speedScale;
      if (left < 0) {
        left = 0;
        obstacleVelocity =
            Offset(obstacleVelocity.dx.abs(), obstacleVelocity.dy);
      } else if (left + rect.width > size.width) {
        left = size.width - rect.width;
        obstacleVelocity =
            Offset(-obstacleVelocity.dx.abs(), obstacleVelocity.dy);
      }
      if (top < 0) {
        top = 0;
        obstacleVelocity =
            Offset(obstacleVelocity.dx, obstacleVelocity.dy.abs());
      } else if (top + rect.height > size.height) {
        top = size.height - rect.height;
        obstacleVelocity =
            Offset(obstacleVelocity.dx, -obstacleVelocity.dy.abs());
      }

      obstacles[i] = Rect.fromLTWH(left, top, rect.width, rect.height);
      obstacleVelocities[i] = obstacleVelocity;
    }
  }

  void _advanceLevel() {
    score += levelTimeRemaining.floor() * timeBonusPerSecond;
    if (level == maxLevel) {
      status = GameStatus.victory;
      running = false;
      return;
    }

    status = GameStatus.levelComplete;
    running = false;
  }

  /// Devuelve 1 al recoger un objetivo, 2 al tomar un power-up,
  /// -1 al chocar y -2 cuando el escudo absorbe el impacto.
  int step(Offset tilt, double dt) {
    if (!running ||
        status == GameStatus.victory ||
        status == GameStatus.gameOver ||
        lives <= 0 ||
        size.width < 40 ||
        size.height < 40 ||
        dt <= 0) {
      return 0;
    }

    status = GameStatus.playing;
    elapsed += dt;
    levelTimeRemaining = max(0, levelTimeRemaining - dt);
    if (levelTimeRemaining <= 0) {
      status = GameStatus.gameOver;
      running = false;
      return 0;
    }

    _maybeSpawnPowerUp();
    if (magnetActive) {
      final difference = ball - target;
      final distance = difference.distance;
      if (distance > 0 && distance < 190) {
        final attraction = min(distance, 110 * dt);
        target += difference / distance * attraction;
      }
    }

    _moveObstacles(dt);
    velocity = (velocity + tilt * (95 * dt)) * pow(.97, dt * 60).toDouble();
    if (velocity.distance > 450) velocity = velocity / velocity.distance * 450;
    final p = ball + velocity * dt;
    if (p.dx < radius || p.dx > size.width - radius) {
      velocity = Offset(-velocity.dx * .65, velocity.dy);
    }
    if (p.dy < radius || p.dy > size.height - radius) {
      velocity = Offset(velocity.dx, -velocity.dy * .65);
    }
    ball = Offset(p.dx.clamp(radius, size.width - radius).toDouble(),
        p.dy.clamp(radius, size.height - radius).toDouble());

    if (obstacles.asMap().entries.any((entry) =>
        isObstacleActive(entry.key) && hits(ball, radius, entry.value))) {
      ball = Offset(size.width / 2, size.height / 2);
      velocity = Offset.zero;
      if (shieldActive) {
        _shieldUntil = 0;
        return -2;
      }
      lives--;
      combo = 1;
      _lastTargetCollectionElapsed = null;
      if (lives == 0) {
        status = GameStatus.gameOver;
        running = false;
      }
      return -1;
    }

    if (powerUp != null && (ball - powerUp!.position).distance <= radius + 12) {
      _collectPowerUp();
      return 2;
    }

    if ((ball - target).distance <= radius + targetRadius) {
      if (_lastTargetCollectionElapsed != null &&
          elapsed - _lastTargetCollectionElapsed! < 3) {
        combo = min(maxCombo, combo + 1);
      } else {
        combo = 1;
      }
      score += 10 * combo;
      levelCollected++;
      totalCollected++;
      _lastTargetCollectionElapsed = elapsed;
      if (levelCollected >= levelGoal) {
        _advanceLevel();
      } else {
        relocate();
      }
      return 1;
    }
    return 0;
  }
}

class _LevelConfig {
  final int targetCount;
  final double timeLimit;
  final int staticObstacleCount;
  final int movingObstacleCount;
  final double targetRadius;

  const _LevelConfig(
    this.targetCount,
    this.timeLimit,
    this.staticObstacleCount,
    this.movingObstacleCount,
    this.targetRadius,
  );
}

class _MovingObstacleLayout {
  final double x, y, width, height;
  final bool horizontal;

  const _MovingObstacleLayout(
    this.x,
    this.y,
    this.width,
    this.height,
    this.horizontal,
  );
}
