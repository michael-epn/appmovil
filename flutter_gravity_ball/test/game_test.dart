import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_gravity_ball/game.dart';

void main() {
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
}
