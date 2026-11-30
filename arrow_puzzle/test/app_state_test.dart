import 'dart:convert';

import 'package:arrow_puzzle/game/levels.dart';
import 'package:arrow_puzzle/services/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

DateTime day(int daysAgo) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day - daysAgo);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppState.instance.resetForTest();
  });

  test('first clear pays coins, a crown and unlocks the next level', () async {
    final state = AppState.instance;
    final spec = LevelSpec.forLevel(1);
    final reward = await state.completeLevel(
      spec: spec,
      stars: 3,
      mistakes: 0,
      timeMs: 40000,
    );

    expect(reward.firstClear, isTrue);
    expect(reward.crown, isTrue);
    expect(reward.coins, 30); // 5 + 3*5 + 10
    expect(state.coins, 150);
    expect(state.unlocked, 2);
    expect(state.isUnlocked(2), isTrue);
    final record = state.recordFor(1)!;
    expect(record.stars, 3);
    expect(record.crown, isTrue);
    expect(record.bestMs, 40000);
  });

  test('a replay keeps the best stars and time but pays nothing', () async {
    final state = AppState.instance;
    final spec = LevelSpec.forLevel(1);
    await state.completeLevel(
      spec: spec,
      stars: 3,
      mistakes: 0,
      timeMs: 40000,
    );
    final coins = state.coins;

    final reward = await state.completeLevel(
      spec: spec,
      stars: 2,
      mistakes: 1,
      timeMs: 35000,
    );

    expect(reward.firstClear, isFalse);
    expect(reward.coins, 0);
    expect(reward.newBest, isTrue);
    expect(state.coins, coins);
    final record = state.recordFor(1)!;
    expect(record.stars, 3, reason: 'stars never go down');
    expect(record.crown, isTrue, reason: 'a crown is never taken away');
    expect(record.bestMs, 35000);
  });

  test('a first clear with a mistake earns stars but no crown', () async {
    final state = AppState.instance;
    final reward = await state.completeLevel(
      spec: LevelSpec.forLevel(2),
      stars: 2,
      mistakes: 1,
      timeMs: 30000,
    );
    expect(reward.crown, isFalse);
    expect(reward.coins, 15); // 5 + 2*5
    expect(state.recordFor(2)!.crown, isFalse);
  });

  test('the daily pays once and adds a wallet hint', () async {
    final state = AppState.instance;
    final key = LevelSpec.dailyKey(DateTime.now());
    final first = await state.completeDaily(
      dateKey: key,
      stars: 3,
      timeMs: 50000,
    );
    expect(first.coins, 20);
    expect(first.hints, 1);
    expect(state.coins, 140);
    expect(state.hintWallet, 1);
    expect(state.dailyDoneToday, isTrue);

    final second = await state.completeDaily(
      dateKey: key,
      stars: 3,
      timeMs: 40000,
    );
    expect(second.coins, 0);
    expect(second.hints, 0);
    expect(state.coins, 140);
    expect(state.hintWallet, 1);
  });

  test('consecutive dailies build a streak', () async {
    final state = AppState.instance;
    for (final daysAgo in [2, 1, 0]) {
      await state.completeDaily(
        dateKey: LevelSpec.dailyKey(day(daysAgo)),
        stars: 3,
        timeMs: 30000,
      );
    }
    expect(state.streak, 3);
    expect(state.bestStreak, 3);
    expect(state.dailySolved, 3);
  });

  test('a missed day resets the current streak but not the best', () async {
    final state = AppState.instance;
    for (final daysAgo in [5, 4, 3]) {
      await state.completeDaily(
        dateKey: LevelSpec.dailyKey(day(daysAgo)),
        stars: 3,
        timeMs: 30000,
      );
    }
    expect(state.streak, 0);
    expect(state.bestStreak, 3);
  });

  test('coins and wallet hints are spent, never overdrawn', () async {
    final state = AppState.instance;
    expect(await state.spendCoins(40), isTrue);
    expect(state.coins, 80);
    expect(await state.spendCoins(100), isFalse);
    expect(state.coins, 80);

    expect(state.hintWallet, 0);
    expect(await state.useWalletHint(), isFalse);
    await state.completeDaily(
      dateKey: LevelSpec.dailyKey(DateTime.now()),
      stars: 1,
      timeMs: 60000,
    );
    expect(state.hintWallet, 1);
    expect(await state.useWalletHint(), isTrue);
    expect(state.hintWallet, 0);
  });

  test('duel wins pay thirty coins and track the best time', () async {
    final state = AppState.instance;
    final reward = await state.recordDuel(won: true, timeMs: 21000);
    expect(reward.coins, 30);
    expect(state.coins, 150);
    expect(state.duelWins, 1);
    expect(state.bestDuelMs, 21000);

    await state.recordDuel(won: true, timeMs: 18000);
    expect(state.bestDuelMs, 18000);

    final loss = await state.recordDuel(won: false, timeMs: 12000);
    expect(loss.coins, 0);
    expect(state.duelWins, 2);
    expect(state.coins, 180);
  });

  test('progress is written to device storage as JSON', () async {
    final state = AppState.instance;
    await state.completeLevel(
      spec: LevelSpec.forLevel(1),
      stars: 2,
      mistakes: 1,
      timeMs: 30000,
    );
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('arrow_puzzle_state_v1');
    expect(raw, isNotNull);
    final decoded = jsonDecode(raw!) as Map<String, dynamic>;
    expect(decoded['unlocked'], 2);
    expect((decoded['records'] as Map)['1']['s'], 2);
  });

  test('reset progress clears levels, coins and dailies', () async {
    final state = AppState.instance;
    await state.completeLevel(
      spec: LevelSpec.forLevel(1),
      stars: 3,
      mistakes: 0,
      timeMs: 30000,
    );
    await state.completeDaily(
      dateKey: LevelSpec.dailyKey(DateTime.now()),
      stars: 3,
      timeMs: 30000,
    );
    await state.resetProgress();

    expect(state.unlocked, 1);
    expect(state.coins, AppState.startingCoins);
    expect(state.hintWallet, 0);
    expect(state.records, isEmpty);
    expect(state.dailyDone, isEmpty);
    expect(state.totalStars, 0);
  });

  test('world stars and cleared counts are scoped to their world', () async {
    final state = AppState.instance;
    await state.completeLevel(
      spec: LevelSpec.forLevel(1),
      stars: 3,
      mistakes: 0,
      timeMs: 30000,
    );
    await state.completeLevel(
      spec: LevelSpec.forLevel(2),
      stars: 1,
      mistakes: 2,
      timeMs: 30000,
    );
    expect(state.clearedInWorld(0), 2);
    expect(state.starsInWorld(0), 4);
    expect(state.starsInWorld(1), 0);
    expect(state.totalStars, 4);
    expect(state.crowns, 1);
  });
}
