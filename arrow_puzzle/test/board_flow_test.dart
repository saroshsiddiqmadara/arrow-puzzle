import 'package:arrow_puzzle/game/game_controller.dart';
import 'package:arrow_puzzle/game/levels.dart';
import 'package:arrow_puzzle/ui/board_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('an escaping arrow finishes its flight', (tester) async {
    final game = GameController(
      const LevelSpec(number: 1, size: 4, seed: 104729),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              height: 400,
              child: AnimatedBuilder(
                animation: game,
                builder: (context, _) =>
                    BoardView(game: game, onBlocked: () {}),
              ),
            ),
          ),
        ),
      ),
    );

    final safe = game.arrows.firstWhere(game.canEscape);
    final rect = tester.getRect(find.byType(BoardView));
    final cell = rect.width / game.size;
    final center = Offset(
      rect.left + (safe.col + 0.5) * cell,
      rect.top + (safe.row + 0.5) * cell,
    );

    await tester.tapAt(center);
    await tester.pump();
    expect(game.flying, hasLength(1));

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(game.flying, isEmpty, reason: 'onEnd should report the flight');
  });

  testWidgets('clearing every arrow wins the level', (tester) async {
    final game = GameController(
      const LevelSpec(number: 1, size: 4, seed: 104729),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              height: 400,
              child: AnimatedBuilder(
                animation: game,
                builder: (context, _) =>
                    BoardView(game: game, onBlocked: () {}),
              ),
            ),
          ),
        ),
      ),
    );

    final rect = tester.getRect(find.byType(BoardView));
    final cell = rect.width / game.size;

    var guard = 0;
    while (game.remaining > 0 && guard++ < 100) {
      final safe = game.arrows.firstWhere(game.canEscape);
      await tester.tapAt(
        Offset(
          rect.left + (safe.col + 0.5) * cell,
          rect.top + (safe.row + 0.5) * cell,
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));
    }
    await tester.pumpAndSettle();

    expect(game.status, GameStatus.won);
    expect(game.flying, isEmpty);
  });

  testWidgets('a shaped board clears from its own cells', (tester) async {
    final game = GameController(LevelSpec.forLevel(20));
    expect(game.puzzle.mask, isNotNull);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 420,
              height: 420,
              child: AnimatedBuilder(
                animation: game,
                builder: (context, _) =>
                    BoardView(game: game, onBlocked: () {}),
              ),
            ),
          ),
        ),
      ),
    );

    final rect = tester.getRect(find.byType(BoardView));
    final cell = rect.width / game.size;

    var guard = 0;
    while (game.remaining > 0 && guard++ < 120) {
      final safe = game.arrows.firstWhere(game.canEscape);
      await tester.tapAt(
        Offset(
          rect.left + (safe.col + 0.5) * cell,
          rect.top + (safe.row + 0.5) * cell,
        ),
      );
      await tester.pump(const Duration(milliseconds: 340));
    }
    await tester.pumpAndSettle();

    expect(game.status, GameStatus.won);
    expect(game.total, game.puzzle.mask!.count);
  });
}
