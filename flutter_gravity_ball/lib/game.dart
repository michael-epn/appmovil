import 'dart:math';
import 'package:flutter/widgets.dart';

/// Motor independiente del sensor y de la interfaz.
class GravityGame {
  final Random random;
  GravityGame({Random? random}) : random = random ?? Random();
  Size size = Size.zero;
  Offset ball = Offset.zero, velocity = Offset.zero, target = Offset.zero;
  List<Rect> obstacles = [];
  int score = 0, lives = 3;
  bool running = false;
  double elapsed = 0;
  List<double> obstacleDisabledUntil = [];
  double get radius => 14;
  double get targetRadius => 12;
  void reset(Size s) {
    size = s;
    score = 0;
    lives = 3;
    running = false;
    elapsed = 0;
    ball = Offset(s.width / 2, s.height / 2);
    velocity = Offset.zero;
    obstacles = [
      Rect.fromLTRB(
          s.width * .12, s.height * .30, s.width * .45, s.height * .35),
      Rect.fromLTRB(
          s.width * .55, s.height * .60, s.width * .88, s.height * .65),
      Rect.fromLTRB(
          s.width * .20, s.height * .78, s.width * .60, s.height * .83),
    ];
    obstacleDisabledUntil = List<double>.filled(obstacles.length, 0);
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

  /// Devuelve 1 al recoger un objetivo, -1 al chocar, 0 en otro caso.
  int step(Offset tilt, double dt) {
    if (!running || lives <= 0 || size.width < 40 || size.height < 40) return 0;
    elapsed += dt;
    velocity = (velocity + tilt * (95 * dt)) * pow(.97, dt * 60).toDouble();
    if (velocity.distance > 450) velocity = velocity / velocity.distance * 450;
    var p = ball + velocity * dt;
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
      lives--;
      ball = Offset(size.width / 2, size.height / 2);
      velocity = Offset.zero;
      if (lives == 0) running = false;
      return -1;
    }
    if ((ball - target).distance <= radius + targetRadius) {
      score += 10;
      relocate();
      return 1;
    }
    return 0;
  }
}
