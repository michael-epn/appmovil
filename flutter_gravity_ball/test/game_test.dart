import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_gravity_ball/game.dart';

void main() {
  test('la calibracion descuenta la inclinacion base del sensor', () {
    const baseTilt = Offset(3, -1.5);

    expect(GravityGame.tiltRelativeTo(baseTilt, baseTilt), Offset.zero);
    expect(
      GravityGame.tiltRelativeTo(
        baseTilt + const Offset(-2, 4),
        baseTilt,
      ),
      const Offset(-2, 4),
    );
  });

  test('recoger objetivo suma diez puntos', () {
    final g = GravityGame()..reset(const Size(320, 500));
    g.running = true;
    g.target = g.ball;
    expect(g.step(Offset.zero, .016), 1);
    expect(g.score, 10);
  });
  test('choque resta una vida', () {
    final g = GravityGame()..reset(const Size(320, 500));
    g.running = true;
    g.ball = g.obstacles.first.center;
    expect(g.step(Offset.zero, .016), -1);
    expect(g.lives, 2);
  });
  test('el pulso desactiva temporalmente un obstaculo cercano', () {
    final g = GravityGame()..reset(const Size(320, 500));
    g.running = true;
    g.ball = g.obstacles.first.center;

    expect(g.activateRepulsor(), 1);
    expect(g.step(Offset.zero, .016), 0);
    expect(g.lives, 3);

    expect(g.step(Offset.zero, 2.5), -1);
    expect(g.lives, 2);
  });

  test('avanzar de nivel aumenta dificultad y aplica bonificacion de tiempo',
      () {
    final g = GravityGame()..reset(const Size(320, 500));
    g.start();

    expect(g.levelGoal, 5);
    expect(g.levelTimeRemaining, 30);
    expect(g.obstacles, hasLength(3));
    final firstLevelGoal = g.levelGoal;
    for (var i = 0; i < firstLevelGoal; i++) {
      g.target = g.ball;
      expect(g.step(Offset.zero, .25), 1);
    }

    expect(g.level, 1);
    expect(g.status, GameStatus.levelComplete);
    expect(g.running, isFalse);
    expect(g.score, greaterThan(50));

    g.advanceToNextLevel();

    expect(g.level, 2);
    expect(g.levelGoal, 6);
    expect(g.levelTimeRemaining, 32);
    expect(g.targetRadius, 11);
    expect(g.obstacles, hasLength(5));
    expect(g.movingObstacleCount, 1);

    final movingIndex =
        g.obstacleVelocities.indexWhere((velocity) => velocity != Offset.zero);
    final initialPosition = g.obstacles[movingIndex];
    g.step(Offset.zero, .2);
    expect(g.obstacles[movingIndex], isNot(initialPosition));
  });

  test('completar el quinto nivel declara la victoria', () {
    final g = GravityGame()..reset(const Size(320, 500));
    g.start();

    while (g.status != GameStatus.victory && g.status != GameStatus.gameOver) {
      if (g.status == GameStatus.levelComplete) {
        g.advanceToNextLevel();
      } else {
        g.target = g.ball;
        g.step(Offset.zero, .01);
      }
    }

    expect(g.level, GravityGame.maxLevel);
    expect(g.status, GameStatus.victory);
    expect(g.running, isFalse);
  });

  test('agotar el temporizador termina la partida', () {
    final g = GravityGame()..reset(const Size(320, 500));
    g.start();

    g.step(Offset.zero, 30);

    expect(g.status, GameStatus.gameOver);
    expect(g.running, isFalse);
    expect(g.lives, 3);
  });

  test('perder todas las vidas termina la partida', () {
    final g = GravityGame()..reset(const Size(320, 500));
    g.start();

    for (var i = 0; i < 3; i++) {
      g.ball = g.obstacles.first.center;
      expect(g.step(Offset.zero, .1), -1);
    }

    expect(g.lives, 0);
    expect(g.status, GameStatus.gameOver);
    expect(g.running, isFalse);
  });

  test('dificil reduce el tiempo y aumenta los objetivos y obstaculos', () {
    final g = GravityGame()
      ..reset(
        const Size(320, 500),
        difficulty: GameDifficulty.hard,
      );

    expect(g.levelGoal, 7);
    expect(g.levelTimeRemaining, 22.5);
    expect(g.obstacles, hasLength(4));
  });

  test('redimensionar conserva el progreso de la partida', () {
    final g = GravityGame()..reset(const Size(320, 500));
    g.start();
    g.step(Offset.zero, .5);

    final remainingTime = g.levelTimeRemaining;
    g.resize(const Size(400, 600));

    expect(g.running, isTrue);
    expect(g.status, GameStatus.playing);
    expect(g.levelTimeRemaining, remainingTime);
    expect(g.size, const Size(400, 600));
  });

  test('aparece un power-up luego del intervalo de aparicion', () {
    final g = GravityGame(random: Random(1))
      ..reset(const Size(320, 500))
      ..start();

    g.step(Offset.zero, 8);

    expect(g.powerUp, isNotNull);
    expect((g.powerUp!.position - g.ball).distance, greaterThan(70));
  });

  test('el escudo absorbe un impacto sin perder vida ni combo', () {
    final g = GravityGame()..reset(const Size(320, 500));
    g.start();
    g.combo = 3;
    g.powerUp = PowerUp(position: g.ball, type: PowerUpType.shield);

    expect(g.step(Offset.zero, .1), 2);
    expect(g.shieldActive, isTrue);
    g.ball = g.obstacles.first.center;
    expect(g.step(Offset.zero, .1), -2);
    expect(g.lives, 3);
    expect(g.combo, 3);
    expect(g.shieldActive, isFalse);
  });

  test('el iman atrae el objetivo durante cinco segundos', () {
    final g = GravityGame()..reset(const Size(320, 500));
    g.start();
    g.target = g.ball + const Offset(100, 0);
    g.powerUp = PowerUp(position: g.ball, type: PowerUpType.magnet);

    expect(g.step(Offset.zero, .1), 2);
    expect(g.magnetActive, isTrue);
    final distanceBeforeAttraction = (g.target - g.ball).distance;

    g.step(Offset.zero, .1);

    expect((g.target - g.ball).distance, lessThan(distanceBeforeAttraction));
    expect(g.activePowerUpRemaining, closeTo(4.9, .001));
    g.step(Offset.zero, 5);
    expect(g.magnetActive, isFalse);
  });

  test('camara lenta reduce a la mitad la velocidad de obstaculos moviles', () {
    final g = GravityGame()..reset(const Size(320, 500));
    g.start();
    final firstLevelGoal = g.levelGoal;
    for (var i = 0; i < firstLevelGoal; i++) {
      g.target = g.ball;
      g.step(Offset.zero, .01);
    }
    g.advanceToNextLevel();
    final movingIndex =
        g.obstacleVelocities.indexWhere((velocity) => velocity != Offset.zero);
    g.powerUp = PowerUp(position: g.ball, type: PowerUpType.slowMotion);

    expect(g.step(Offset.zero, .1), 2);
    expect(g.slowMotionActive, isTrue);
    final before = g.obstacles[movingIndex].topLeft;
    final expectedDistance = g.obstacleVelocities[movingIndex].distance * .05;

    g.step(Offset.zero, .1);

    expect((g.obstacles[movingIndex].topLeft - before).distance,
        closeTo(expectedDistance, .001));
  });

  test('combo aumenta en recogidas rapidas y se reinicia al chocar', () {
    final g = GravityGame()..reset(const Size(320, 500));
    g.start();

    g.target = g.ball;
    g.step(Offset.zero, .5);
    g.target = g.ball;
    g.step(Offset.zero, .5);
    expect(g.combo, 2);
    expect(g.score, 30);

    g.ball = g.obstacles.first.center;
    expect(g.step(Offset.zero, .5), -1);
    expect(g.combo, 1);

    g.target = g.ball;
    g.step(Offset.zero, .5);
    expect(g.combo, 1);
    expect(g.score, 40);
  });
}
