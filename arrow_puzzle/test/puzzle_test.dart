import 'package:arrow_puzzle/game/arrow.dart';
import 'package:arrow_puzzle/game/game_controller.dart';
import 'package:arrow_puzzle/game/levels.dart';
import 'package:arrow_puzzle/game/puzzle_generator.dart';
import 'package:flutter_test/flutter_test.dart';

List<List<bool>> occupancy(int size, List<Arrow> arrows) {
  final grid = List.generate(size, (_) => List.filled(size, false));
  for (final a in arrows) {
    grid[a.row][a.col] = true;
  }
  return grid;
}

void main() {
  group('escape rules', () {
    test('an arrow with a clear line to the edge can leave', () {
      const arrow = Arrow(id: 0, row: 1, col: 0, dir: ArrowDir.up);
      final grid = occupancy(4, [arrow]);
      expect(PuzzleGenerator.canExit(arrow, grid, 4), isTrue);
    });

    test('a blocking arrow stops the path', () {
      const target = Arrow(id: 0, row: 2, col: 0, dir: ArrowDir.up);
      const blocker = Arrow(id: 1, row: 0, col: 0, dir: ArrowDir.down);
      final grid = occupancy(4, [target, blocker]);
      expect(PuzzleGenerator.canExit(target, grid, 4), isFalse);
    });

    test('arrows beside the path do not block', () {
      const target = Arrow(id: 0, row: 3, col: 1, dir: ArrowDir.up);
      const neighbour = Arrow(id: 1, row: 2, col: 0, dir: ArrowDir.right);
      final grid = occupancy(4, [target, neighbour]);
      expect(PuzzleGenerator.canExit(target, grid, 4), isTrue);
    });
  });

  group('generation', () {
    test('every generated full board is solvable', () {
      for (var size = 4; size <= 9; size++) {
        for (var seed = 1; seed <= 8; seed++) {
          final puzzle = PuzzleGenerator.generate(size: size, seed: seed * 977);
          expect(
            PuzzleGenerator.isSolvable(puzzle.arrows, puzzle.size),
            isTrue,
            reason: 'size $size seed $seed should be solvable',
          );
        }
      }
    });

    test('every shape is solvable at 7 and 9', () {
      for (final shape in BoardShape.values) {
        for (final size in const [7, 9]) {
          final mask = BoardMask.of(shape, size);
          final puzzle = PuzzleGenerator.generate(
            size: size,
            seed: 451 + size,
            mask: mask,
          );
          expect(puzzle.arrows.length, mask.count);
          expect(
            PuzzleGenerator.isSolvable(puzzle.arrows, size),
            isTrue,
            reason: '${shape.name} $size should be solvable',
          );
          expect(PuzzleGenerator.escapable(puzzle.arrows, size), isNotEmpty);
        }
      }
    });

    test('masks look like their shapes', () {
      final heart = BoardMask.of(BoardShape.heart, 9);
      expect(heart.at(0, 0), isFalse);
      expect(heart.at(0, 2), isTrue);
      expect(heart.at(0, 4), isFalse, reason: 'the heart has a top notch');
      expect(heart.at(8, 4), isTrue);
      expect(heart.count, lessThan(81));

      final ring = BoardMask.of(BoardShape.ring, 9);
      expect(ring.at(4, 4), isFalse, reason: 'the ring has a hole');
      expect(ring.at(0, 4), isTrue);

      final diamond = BoardMask.of(BoardShape.diamond, 7);
      expect(diamond.at(0, 0), isFalse);
      expect(diamond.at(3, 3), isTrue);
    });

    test('generated boards start with at least one safe arrow', () {
      final puzzle = PuzzleGenerator.generate(size: 6, seed: 42);
      expect(puzzle.arrows.length, 36);
      expect(PuzzleGenerator.escapable(puzzle.arrows, 6), isNotEmpty);
    });

    test('the same seed and mask always build the same board', () {
      final mask = BoardMask.of(BoardShape.crown, 9);
      final a = PuzzleGenerator.generate(size: 5, seed: 1234);
      final b = PuzzleGenerator.generate(size: 5, seed: 1234);
      expect(
        a.arrows.map((e) => '${e.row},${e.col},${e.dir.name}').toList(),
        b.arrows.map((e) => '${e.row},${e.col},${e.dir.name}').toList(),
      );

      final c = PuzzleGenerator.generate(size: 9, seed: 77, mask: mask);
      final d = PuzzleGenerator.generate(size: 9, seed: 77, mask: mask);
      expect(
        c.arrows.map((e) => '${e.row},${e.col},${e.dir.name}').toList(),
        d.arrows.map((e) => '${e.row},${e.col},${e.dir.name}').toList(),
      );
    });

    test('daily seeds change from one day to the next', () {
      final today = LevelSpec.daily(DateTime(2026, 11, 17));
      final tomorrow = LevelSpec.daily(DateTime(2026, 11, 18));
      expect(today.seed, isNot(tomorrow.seed));
    });
  });

  group('level roadmap', () {
    test('levels after 10 open with only a few obvious moves', () {
      for (var level = 11; level <= 50; level++) {
        final spec = LevelSpec.forLevel(level);
        final game = GameController(spec);
        final free = PuzzleGenerator.escapable(
          game.puzzle.arrows,
          game.size,
        );
        expect(
          free.length,
          lessThanOrEqualTo((game.total * 0.35).ceil()),
          reason:
              'level $level frees ${free.length} of ${game.total} arrows at '
              'the start, which is too many to feel like a puzzle',
        );
        expect(
          PuzzleGenerator.isSolvable(game.puzzle.arrows, game.size),
          isTrue,
          reason: 'level $level must stay solvable',
        );
      }
    });

    test('ten worlds of one hundred levels', () {
      expect(LevelSpec.worldCount, 10);
      expect(LevelSpec.levelsPerWorld, 100);
      expect(LevelSpec.totalLevels, 1000);
      expect(LevelSpec.forLevel(1).world, 0);
      expect(LevelSpec.forLevel(101).world, 1);
      expect(LevelSpec.forLevel(1000).world, 9);
      expect(LevelSpec.forLevel(1000).indexInWorld, 100);
    });

    test('sizes stay between 4 and 9 and grow inside each world', () {
      for (var world = 0; world < LevelSpec.worldCount; world++) {
        final first = LevelSpec.sizeFor(world: world, indexInWorld: 1);
        final last = LevelSpec.sizeFor(world: world, indexInWorld: 100);
        expect(first, inInclusiveRange(4, 9));
        expect(last, inInclusiveRange(4, 9));
        expect(last, greaterThanOrEqualTo(first));
      }
      for (var level = 1; level <= 1000; level += 7) {
        expect(LevelSpec.forLevel(level).size, inInclusiveRange(4, 9));
      }
    });

    test('only level one is a square board', () {
      expect(LevelSpec.forLevel(1).isShaped, isFalse);
      expect(LevelSpec.forLevel(1).size, 4);
      for (var level = 2; level <= 1000; level++) {
        final spec = LevelSpec.forLevel(level);
        expect(
          spec.isShaped,
          isTrue,
          reason: 'level $level should not be a square board',
        );
        expect(spec.mask.count, greaterThanOrEqualTo(12));
        expect(spec.mask.count, lessThan(spec.size * spec.size));
      }
    });

    test('every tenth level wears its world silhouette', () {
      for (var world = 0; world < LevelSpec.worldCount; world++) {
        for (var index = 20; index <= 100; index += 10) {
          final level = world * LevelSpec.levelsPerWorld + index;
          final spec = LevelSpec.forLevel(level);
          expect(spec.shape, LevelSpec.worlds[world].shape);
          expect(spec.mask.count, lessThan(spec.size * spec.size));
        }
      }
    });

    test('a shaped level generates exactly its mask cells', () {
      final spec = LevelSpec.forLevel(20);
      final game = GameController(spec);
      expect(spec.shape, BoardShape.diamond);
      expect(game.total, spec.mask.count);
      expect(
        PuzzleGenerator.isSolvable(game.puzzle.arrows, game.size),
        isTrue,
      );
    });
  });

  group('game controller', () {
    test('a legal tap removes the arrow and counts a move', () {
      final game = GameController(const LevelSpec(number: 1, size: 4, seed: 7));
      final safe = game.arrows.where(game.canEscape).first;
      final before = game.remaining;
      expect(game.tap(safe), isTrue);
      expect(game.remaining, before - 1);
      expect(game.moves, 1);
      expect(game.lives, 3);
    });

    test('a blocked tap costs a life', () {
      final game = GameController(const LevelSpec(number: 1, size: 4, seed: 7));
      final blocked = game.arrows.where((a) => !game.canEscape(a));
      expect(blocked, isNotEmpty);
      expect(game.tap(blocked.first), isFalse);
      expect(game.lives, 2);
      expect(game.mistakes, 1);
      expect(game.remaining, 16);
    });

    test('clearing every arrow wins the level', () {
      final game = GameController(const LevelSpec(number: 1, size: 4, seed: 7));
      var guard = 0;
      while (game.remaining > 0 && guard++ < 200) {
        final safe = game.arrows.where(game.canEscape).toList();
        expect(safe, isNotEmpty, reason: 'a solvable board always has a move');
        final arrow = safe.first;
        game.tap(arrow);
        game.finishFlight(arrow);
      }
      expect(game.status, GameStatus.won);
      expect(game.stars, 3);
    });

    test('three blocked taps end the run', () {
      final game = GameController(const LevelSpec(number: 1, size: 4, seed: 7));
      final blocked = game.arrows.where((a) => !game.canEscape(a)).toList();
      game.tap(blocked[0]);
      game.tap(blocked[1]);
      game.tap(blocked[2]);
      game.lose();
      expect(game.status, GameStatus.lost);
      expect(game.lives, 0);
    });

    test('hints point at a safe arrow and run out', () {
      final game = GameController(
        const LevelSpec(number: 12, size: 5, seed: 99, hints: 2),
      );
      expect(game.useHint(), isTrue);
      expect(game.hints, 1);
      final hinted = game.arrowById(game.hintId!)!;
      expect(game.canEscape(hinted), isTrue);
      expect(game.useHint(), isTrue);
      expect(game.hints, 0);
      expect(game.useHint(), isFalse);
    });

    test('a paid hint can be revealed without a free hint', () {
      final game = GameController(
        const LevelSpec(number: 12, size: 5, seed: 99, hints: 0),
      );
      expect(game.useHint(), isFalse);
      expect(game.revealHint(), isTrue);
      expect(game.hints, 0);
      expect(game.hintId, isNotNull);
      expect(game.canEscape(game.arrowById(game.hintId!)!), isTrue);
    });

    test('undo restores the board, hearts and mistakes', () {
      final game = GameController(const LevelSpec(number: 1, size: 4, seed: 7));
      final safe = game.arrows.firstWhere(game.canEscape);
      final before = game.remaining;
      game.tap(safe);
      game.finishFlight(safe);
      expect(game.remaining, before - 1);
      expect(game.canUndo, isTrue);

      expect(game.undo(), isTrue);
      expect(game.remaining, before);
      expect(game.moves, 0);
      expect(game.undosLeft, 2);
      expect(game.canEscape(game.arrows.firstWhere((a) => a.id == safe.id)), isTrue);
    });

    test('only three undos are allowed per attempt', () {
      final game = GameController(const LevelSpec(number: 1, size: 4, seed: 7));
      for (var i = 0; i < 4; i++) {
        final safe = game.arrows.firstWhere(game.canEscape);
        game.tap(safe);
        game.finishFlight(safe);
      }
      expect(game.undosLeft, 3);
      expect(game.undo(), isTrue);
      expect(game.undo(), isTrue);
      expect(game.undo(), isTrue);
      expect(game.undosLeft, 0);
      expect(game.undo(), isFalse);
      expect(game.canUndo, isFalse);
    });

    test('a lost run can be revived with one heart', () {
      final game = GameController(const LevelSpec(number: 1, size: 4, seed: 7));
      game.lose();
      expect(game.status, GameStatus.lost);
      game.revive();
      expect(game.status, GameStatus.playing);
      expect(game.lives, 1);
    });

    test('restart restores hearts, hints, undos and the board', () {
      final game = GameController(
        const LevelSpec(number: 1, size: 4, seed: 7, hints: 3),
      );
      final blocked = game.arrows.where((a) => !game.canEscape(a)).first;
      game.tap(blocked);
      game.useHint();
      final safe = game.arrows.firstWhere(game.canEscape);
      game.tap(safe);
      game.restart();
      expect(game.lives, 3);
      expect(game.hints, 3);
      expect(game.moves, 0);
      expect(game.remaining, 16);
      expect(game.undosLeft, 3);
      expect(game.canUndo, isFalse);
    });
  });
}
