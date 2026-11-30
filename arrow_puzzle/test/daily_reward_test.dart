import 'package:arrow_puzzle/game/levels.dart';
import 'package:arrow_puzzle/services/app_state.dart';
import 'package:arrow_puzzle/ui/daily_reward_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _key(DateTime day) => LevelSpec.dailyKey(day);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppState.instance.resetForTest();
  });

  test('a fresh profile collects day 1 for 20 coins', () async {
    final state = AppState.instance;
    expect(state.nextRewardDay, 1);
    expect(state.rewardClaimedToday, isFalse);

    final reward = await state.claimDailyReward();
    expect(reward, isNotNull);
    expect(reward!.coins, 20);
    expect(reward.hints, 0);
    expect(state.coins, 140);
    expect(state.rewardDay, 1);
    expect(state.rewardClaimedToday, isTrue);
  });

  test('a second claim on the same day pays nothing', () async {
    final state = AppState.instance;
    await state.claimDailyReward();
    final again = await state.claimDailyReward();
    expect(again, isNull);
    expect(state.coins, 140);
  });

  test('claims on consecutive days walk up the ladder', () async {
    final state = AppState.instance;
    state.rewardDay = 3;
    state.rewardClaimedOn = _key(
      DateTime.now().subtract(const Duration(days: 1)),
    );

    expect(state.nextRewardDay, 4);
    expect(state.rewardCoins, 50);
    final reward = await state.claimDailyReward();
    expect(reward!.coins, 50);
    expect(state.rewardDay, 4);
  });

  test('day 7 pays the jackpot, then the cycle restarts at day 1', () async {
    final state = AppState.instance;
    state.rewardDay = 7;
    state.rewardClaimedOn = _key(
      DateTime.now().subtract(const Duration(days: 1)),
    );

    expect(state.nextRewardDay, 1);
    final reward = await state.claimDailyReward();
    expect(reward!.coins, 20);
    expect(state.rewardDay, 1);
  });

  test('missing a day drops back to day 1', () async {
    final state = AppState.instance;
    state.rewardDay = 5;
    state.rewardClaimedOn = _key(
      DateTime.now().subtract(const Duration(days: 3)),
    );
    expect(state.nextRewardDay, 1);
    expect(state.rewardCoins, 20);
  });

  test('hints are paid on days 3, 6 and 7', () {
    expect(AppState.dailyRewardHints, [0, 0, 1, 0, 0, 1, 2]);
    expect(AppState.dailyRewardCoins.length, 7);
    expect(AppState.dailyRewardCoins.last, 120);
  });

  testWidgets('the card offers Collect until claimed', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DailyRewardCard(
            day: 3,
            claimed: false,
            coins: 40,
            hints: 1,
            onCollect: () => taps++,
          ),
        ),
      ),
    );

    expect(find.text('Collect'), findsOneWidget);
    expect(find.text('Day 3 of 7'), findsOneWidget);
    expect(find.text('Collect +40 coins + 1 hint'), findsOneWidget);

    await tester.tap(find.text('Collect'));
    expect(taps, 1);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DailyRewardCard(
            day: 3,
            claimed: true,
            coins: 40,
            hints: 1,
            onCollect: () {},
          ),
        ),
      ),
    );
    expect(find.text('Collect'), findsNothing);
    expect(find.text('Collected'), findsOneWidget);
    expect(find.text('Come back tomorrow'), findsOneWidget);
  });
}
