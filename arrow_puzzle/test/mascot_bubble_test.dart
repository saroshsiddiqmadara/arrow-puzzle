import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:arrow_puzzle/game/levels.dart';
import 'package:arrow_puzzle/ui/board_view.dart';
import 'package:arrow_puzzle/screens/game_screen.dart';
import 'package:arrow_puzzle/ui/mascot_bubble.dart';

void main() {
  testWidgets('bubble reveals its line one character at a time', (tester) async {
    var done = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MascotBubble(
            text: 'Save me!',
            accent: const Color(0xFFE0663F),
            onDone: () => done = true,
          ),
        ),
      ),
    );

    String drawn() {
      final rich = tester.widget<RichText>(find.byType(RichText).first);
      final span = rich.text as TextSpan;
      return (span.children!.first as TextSpan).text ?? '';
    }

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // the bubble lands first and holds a beat before typing
    expect(drawn(), '');

    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 150));
    final early = drawn();
    expect(early.length, greaterThan(0));
    expect(early.length, lessThan(9));

    await tester.pump(const Duration(milliseconds: 700));
    expect(drawn(), 'Save me!');

    // hold, then fade out
    await tester.pump(const Duration(milliseconds: 2600));
    await tester.pump(const Duration(milliseconds: 300));
    expect(done, isTrue);
  });

  testWidgets('the mascot speaks after a while on the game screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(spec: LevelSpec.forLevel(1)),
      ),
    );
    await tester.pump();

    expect(find.byType(MascotBubble), findsNothing);

    await tester.pump(const Duration(seconds: 8));
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byType(MascotBubble), findsOneWidget);

    // let it finish and clear before the test ends
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('hearts sit below the clock and the avatar is on the right', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(spec: LevelSpec.forLevel(1)),
      ),
    );
    await tester.pump();

    final clock = tester.getRect(find.text('0:00'));
    final hearts = tester.getRect(find.byType(LivesRow));
    final avatar = tester.getRect(find.byType(MascotAvatar));

    expect(hearts.top, greaterThan(clock.bottom));
    expect(hearts.center.dx, closeTo(clock.center.dx, 24));
    expect(avatar.center.dx, greaterThan(clock.center.dx));
  });

  testWidgets('a lost heart pops a caution bubble', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(home: GameScreen(spec: LevelSpec.forLevel(1))),
    );
    await tester.pump();

    final board = tester.widget<BoardView>(find.byType(BoardView));
    final blocked = board.game.arrows.firstWhere(
      (a) => !board.game.canEscape(a),
    );
    board.game.tap(blocked);
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));

    expect(find.byType(MascotBubble), findsOneWidget);
    final texts = tester
        .widgetList<RichText>(find.byType(RichText))
        .map((r) => (r.text as TextSpan).toPlainText())
        .join(' ');
    expect(texts.toLowerCase().contains('careful'), isTrue);

    await tester.pump(const Duration(seconds: 5));
  });
}
