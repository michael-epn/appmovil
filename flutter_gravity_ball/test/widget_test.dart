// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';

import 'package:flutter_gravity_ball/main.dart';

void main() {
  testWidgets('Gravity app starts with a playable menu',
      (WidgetTester tester) async {
    await tester.pumpWidget(const GravityApp());

    expect(find.text('GRAVITY'), findsOneWidget);
    expect(find.text('BALL'), findsOneWidget);
    expect(find.text('NORMAL'), findsOneWidget);
    expect(find.text('DIFÍCIL'), findsOneWidget);
    expect(find.text('RÉCORD MÁXIMO'), findsOneWidget);
    expect(find.text('JUGAR'), findsOneWidget);
  });

  testWidgets('starts, pauses, and resumes the game',
      (WidgetTester tester) async {
    await tester.pumpWidget(const GravityApp());
    await tester.tap(find.text('JUGAR'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    expect(find.text('PUNTOS'), findsOneWidget);
    await tester.tap(find.byTooltip('Pausar'));
    await tester.pump();
    expect(find.text('PAUSA'), findsOneWidget);
    expect(find.text('REANUDAR'), findsOneWidget);

    await tester.tap(find.text('REANUDAR'));
    await tester.pump();
    expect(find.text('PAUSA'), findsNothing);
  });

  testWidgets('starts a new run with the selected difficulty',
      (WidgetTester tester) async {
    await tester.pumpWidget(const GravityApp());
    await tester.tap(find.text('DIFÍCIL'));
    await tester.pump();
    await tester.tap(find.text('JUGAR'));
    await tester.pump();

    expect(find.text('PUNTOS'), findsOneWidget);
    expect(find.text('DIFÍCIL'), findsOneWidget);
  });

  testWidgets('keeps the active game through app lifecycle changes',
      (WidgetTester tester) async {
    await tester.pumpWidget(const GravityApp());
    await tester.tap(find.text('JUGAR'));
    await tester.pump();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(find.text('PUNTOS'), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('PUNTOS'), findsOneWidget);
  });
}
