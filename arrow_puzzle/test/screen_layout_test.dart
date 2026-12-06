import 'package:arrow_puzzle/game/levels.dart';
import 'package:arrow_puzzle/screens/daily_screen.dart';
import 'package:arrow_puzzle/screens/duel_screen.dart';
import 'package:arrow_puzzle/screens/game_screen.dart';
import 'package:arrow_puzzle/screens/home_screen.dart';
import 'package:arrow_puzzle/screens/world_screen.dart';
import 'package:arrow_puzzle/services/app_state.dart';
import 'package:arrow_puzzle/ui/board_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppState.instance.resetForTest();
  });

  testWidgets('home screen fits a small phone', (tester) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Level 1'), findsOneWidget);
    expect(find.text('DAILY'), findsOneWidget);
    expect(find.text('DUEL'), findsOneWidget);
    expect(find.text('WORLDS'), findsOneWidget);
    expect(find.textContaining('FIRST STEPS'), findsOneWidget);
  });

  testWidgets('world screen lists the 100 levels', (tester) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(home: WorldScreen(world: 0)),
    );
    await tester.pumpAndSettle();

    expect(find.text('First Steps'), findsOneWidget);
    expect(find.text('Continue at level 1'), findsOneWidget);
    expect(find.text('LEVELS'), findsOneWidget);
    expect(find.text('1'), findsWidgets);
  });

  testWidgets('daily screen shows the calendar and today board', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: DailyScreen()));
    await tester.pumpAndSettle();

    expect(find.text('One board\na day.'), findsOneWidget);
    expect(find.text("Play today's board"), findsOneWidget);
    expect(find.text('DAY STREAK'), findsOneWidget);
  });

  testWidgets('game screen fits a small phone', (tester) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final spec = LevelSpec.forLevel(12);
    await tester.pumpWidget(MaterialApp(home: GameScreen(spec: spec)));
    await tester.pump();

    expect(find.byType(BoardView), findsOneWidget);
    expect(find.text('Level 12'), findsOneWidget);
    expect(find.text('Hint · 2'), findsOneWidget);
    expect(find.textContaining(' left'), findsNothing);
    expect(find.text('0:00'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('a shaped milestone renders with its mask', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final spec = LevelSpec.forLevel(20);
    await tester.pumpWidget(
      MaterialApp(home: GameScreen(spec: spec)),
    );
    await tester.pump();

    expect(find.byType(BoardView), findsOneWidget);
    expect(find.textContaining('Diamond'), findsNothing);
    expect(find.textContaining(' left'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('biggest 9x9 board renders', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final spec = LevelSpec.forLevel(685);
    expect(spec.size, 9);
    expect(spec.isShaped, isTrue);
    expect(spec.mask.count, lessThan(81));
    await tester.pumpWidget(
      MaterialApp(home: GameScreen(spec: spec)),
    );
    await tester.pump();

    expect(find.byType(BoardView), findsOneWidget);
    expect(find.text('81 left'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('duel screen shows both racers and a countdown', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: DuelScreen()));
    await tester.pump();

    expect(find.text('DUEL'), findsOneWidget);
    expect(find.text('VS'), findsOneWidget);
    expect(find.text('Bot'), findsOneWidget);
    expect(find.text('GET READY'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
