import 'package:arrow_puzzle/game/arrow.dart';
import 'package:arrow_puzzle/game/cast.dart';
import 'package:arrow_puzzle/game/game_controller.dart';
import 'package:arrow_puzzle/game/levels.dart';
import 'package:arrow_puzzle/game/missions.dart';
import 'package:arrow_puzzle/game/puzzle_generator.dart';
import 'package:arrow_puzzle/services/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

DateTime day(int daysAgo) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day - daysAgo);
}

LevelSpec _spec({int size = 5}) =>
    LevelSpec(number: 1, size: size, seed: 42, lives: 3, hints: 2);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppState.instance.resetForTest(coins: 5000);
  });

  group('cast album', () {
    test('the starter is owned and equipping is immediate', () async {
      final state = AppState.instance;
      expect(state.ownsCast(0), isTrue);

      await state.equipCast(0);
      expect(state.equippedCast, 0);
      expect(state.equippedMember?.name, 'Navy Vanguard');

      await state.equipCast(-1);
      expect(state.equippedCast, -1);
    });

    test('buying spends coins once and cannot be repeated', () async {
      final state = AppState.instance;
      final member = Cast.byId(1)!;
      final before = state.coins;

      expect(await state.unlockCast(1), isTrue);
      expect(state.ownsCast(1), isTrue);
      expect(state.coins, before - member.cost);

      expect(await state.unlockCast(1), isTrue);
      expect(state.coins, before - member.cost);
    });

    test('a gated member stays locked until its gate is met', () async {
      final state = AppState.instance;
      final gated = Cast.byId(8)!; // needs World 3
      expect(gated.gateLabel, 'Reach World 3');
      expect(state.castGateMet(gated), isFalse);
      expect(await state.unlockCast(8), isFalse);
      expect(state.ownsCast(8), isFalse);
    });

    test('equipping something unowned is ignored', () async {
      final state = AppState.instance;
      await state.equipCast(12);
      expect(state.equippedCast, -1);
    });
  });

  group('daily missions', () {
    test('three missions, stable for a given date', () {
      final date = DateTime(2026, 5, 4);
      final a = Missions.forDate(date);
      final b = Missions.forDate(date);
      expect(a.length, 3);
      expect(a.map((m) => m.kind).toList(), b.map((m) => m.kind).toList());
      expect(a[1].kind == a[2].kind, isFalse);
    });

    test('clearing a level advances the clear-levels mission', () async {
      final state = AppState.instance;
      final missions = state.todayMissions;
      final clearIndex = missions.indexWhere(
        (m) => m.kind == MissionKind.clearLevels,
      );
      expect(clearIndex, isNot(-1));
      expect(state.missionProgressFor(clearIndex), 0);

      await state.completeLevel(
        spec: LevelSpec.forLevel(1),
        stars: 3,
        mistakes: 0,
        timeMs: 10000,
      );
      expect(state.missionProgressFor(clearIndex), 1);
    });

    test('a finished mission can be claimed for coins only once', () async {
      final state = AppState.instance;
      final missions = state.todayMissions;
      final clearIndex = missions.indexWhere(
        (m) => m.kind == MissionKind.clearLevels,
      );
      final target = missions[clearIndex].target;
      for (var i = 0; i < target; i++) {
        await state.completeLevel(
          spec: LevelSpec.forLevel(i + 1),
          stars: 1,
          mistakes: 2,
          timeMs: 10000,
        );
      }
      expect(state.missionComplete(clearIndex), isTrue);

      final before = state.coins;
      final reward = await state.claimMission(clearIndex);
      expect(reward?.coins, missions[clearIndex].reward);
      expect(state.coins, before + missions[clearIndex].reward);

      expect(await state.claimMission(clearIndex), isNull);
      expect(state.coins, before + missions[clearIndex].reward);
    });
  });

  group('streak freeze', () {
    test('a frozen day keeps the run alive', () {
      final state = AppState.instance;
      state.dailyDone
        ..clear()
        ..add(LevelSpec.dailyKey(day(2)))
        ..add(LevelSpec.dailyKey(day(0)));
      expect(state.streak, 1);

      state.frozenDays.add(LevelSpec.dailyKey(day(1)));
      expect(state.streak, 3);
    });
  });

  group('special arrows', () {
    test('a cracked arrow chips first and leaves on the second tap', () {
      final puzzle = Puzzle(
        size: 5,
        arrows: const [
          Arrow(id: 1, row: 2, col: 2, dir: ArrowDir.up, kind: ArrowKind.cracked),
        ],
      );
      final game = GameController(_spec(), overridePuzzle: puzzle);

      expect(game.tapArrow(game.arrows.first), TapResult.chipped);
      expect(game.arrows.length, 1);
      expect(game.lives, 3);
      expect(game.isChipped(game.arrows.first), isTrue);

      expect(game.tapArrow(game.arrows.first), TapResult.escaped);
      expect(game.arrows, isEmpty);
    });

    test('a blocked cracked arrow costs a heart, not a chip', () {
      final puzzle = Puzzle(
        size: 5,
        arrows: const [
          Arrow(id: 1, row: 0, col: 2, dir: ArrowDir.down, kind: ArrowKind.cracked),
          Arrow(id: 2, row: 2, col: 2, dir: ArrowDir.up),
        ],
      );
      final game = GameController(_spec(), overridePuzzle: puzzle);
      final first = game.arrowById(1)!;
      expect(game.tapArrow(first), TapResult.blocked);
      expect(game.lives, 2);
      expect(game.isChipped(first), isFalse);
    });

    test('a double-headed arrow can leave through the back', () {
      // Facing down into another arrow, but the lane above is open.
      final puzzle = Puzzle(
        size: 5,
        arrows: const [
          Arrow(
            id: 1,
            row: 0,
            col: 2,
            dir: ArrowDir.down,
            kind: ArrowKind.doubleHeaded,
          ),
          Arrow(id: 2, row: 1, col: 2, dir: ArrowDir.up),
        ],
      );
      final game = GameController(_spec(), overridePuzzle: puzzle);
      final back = game.arrowById(1)!;

      expect(game.canEscape(back), isTrue);
      expect(game.tapArrow(back), TapResult.escaped);
      // It flies out the way it actually can, not into the arrow below.
      expect(game.flying.first.dir, ArrowDir.up);
    });

    test('stones never leave and block the lane through them', () {
      final puzzle = Puzzle(
        size: 5,
        arrows: const [Arrow(id: 1, row: 0, col: 0, dir: ArrowDir.right)],
        stones: const [Stone(0, 2)],
      );
      final game = GameController(_spec(), overridePuzzle: puzzle);
      expect(game.canEscape(game.arrows.first), isFalse);
      expect(game.stones.length, 1);
    });

    test('generated stone boards stay solvable', () {
      for (var seed = 1; seed <= 12; seed++) {
        final puzzle = PuzzleGenerator.generate(
          size: 7,
          seed: seed,
          stones: 2,
          cracked: true,
          doubleHeaded: true,
        );
        expect(puzzle.stones, isNotEmpty);
        expect(
          PuzzleGenerator.isSolvable(
            puzzle.arrows,
            puzzle.size,
            stones: puzzle.stones,
          ),
          isTrue,
          reason: 'seed $seed',
        );
        expect(puzzle.arrows.any((a) => a.isCracked), isTrue);
        expect(puzzle.arrows.any((a) => a.isDoubleHeaded), isTrue);
      }
    });

    test('the mechanics switch on at the right levels', () {
      expect(LevelSpec.forLevel(14).hasSpecialArrows, isFalse);
      expect(LevelSpec.forLevel(15).cracked, isTrue);
      expect(LevelSpec.forLevel(44).doubleHeaded, isFalse);
      expect(LevelSpec.forLevel(45).doubleHeaded, isTrue);
      expect(LevelSpec.forLevel(104).stones, 0);
      expect(LevelSpec.forLevel(105).stones, greaterThan(0));
    });
  });
}
