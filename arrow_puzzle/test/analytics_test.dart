import 'package:arrow_puzzle/game/game_controller.dart';
import 'package:arrow_puzzle/game/levels.dart';
import 'package:arrow_puzzle/screens/game_screen.dart';
import 'package:arrow_puzzle/services/analytics.dart';
import 'package:arrow_puzzle/services/app_state.dart';
import 'package:arrow_puzzle/services/sound_service.dart';
import 'package:arrow_puzzle/ui/board_view.dart';
import 'package:arrow_puzzle/ui/tutorial_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _LoggedEvent {
  _LoggedEvent(this.name, this.props);
  final String name;
  final Map<String, Object?> props;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<_LoggedEvent> events;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppState.instance.resetForTest(coins: 5000);
    SoundService.muted = true;
    events = [];
    Analytics.resetForTest();
    Analytics.debugSink = (name, props) =>
        events.add(_LoggedEvent(name, Map<String, Object?>.of(props)));
  });

  tearDown(() {
    SoundService.muted = false;
    Analytics.resetForTest();
  });

  List<_LoggedEvent> named(String name) =>
      events.where((e) => e.name == name).toList();

  test('cast purchase, equip and settings are logged', () async {
    final state = AppState.instance;
    await state.unlockCast(1);
    await state.equipCast(1);
    await state.setSound(false);
    await state.setSound(false); // unchanged, no duplicate event

    final purchased = named('character_purchased');
    expect(purchased, hasLength(1));
    expect(purchased.single.props['cast_id'], 1);
    expect(purchased.single.props['cost'], 300);
    expect(purchased.single.props['coins_before'], 5000);
    expect(purchased.single.props['coins_after'], 4700);
    expect(purchased.single.props['owned_count'], 2);

    final equipped = named('character_equipped');
    expect(equipped, hasLength(1));
    expect(equipped.single.props['cast_id'], 1);
    expect(equipped.single.props['is_default_mascot'], isFalse);

    final settings = named('setting_changed');
    expect(settings, hasLength(1));
    expect(settings.single.props['setting'], 'sound');
    expect(settings.single.props['value'], false);
  });

  test('turning usage analytics off is saved and logged', () async {
    final state = AppState.instance;
    await state.setAnalytics(false);
    expect(state.analyticsOn, isFalse);
    expect(named('analytics_opted_out'), hasLength(1));
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getString('arrow_puzzle_state_v1'),
      contains('"analytics":false'),
    );

    await state.setAnalytics(true);
    expect(state.analyticsOn, isTrue);
    expect(named('analytics_opted_in'), hasLength(1));
  });

  test('daily reward, online duel and reset are logged', () async {
    final state = AppState.instance;
    final reward = await state.claimDailyReward();
    expect(reward, isNotNull);
    final claimed = named('login_reward_claimed').single;
    expect(claimed.props['day'], 1);
    expect(claimed.props['coins'], 20);
    expect(claimed.props['streak'], 0);

    await state.recordOnlineDuel(won: true, timeMs: 12000);
    final duel = named('duel_finished').single;
    expect(duel.props['mode'], 'online');
    expect(duel.props['won'], isTrue);
    expect(duel.props['time_ms'], 12000);
    expect(duel.props['coins_earned'], 30);
    expect(duel.props['online_wins'], 1);

    await state.recordDuel(won: false, timeMs: 8000);
    final bot = named('duel_finished').last;
    expect(bot.props['mode'], 'bot');
    expect(bot.props['won'], isFalse);

    await state.resetProgress();
    final reset = named('progress_reset').single;
    expect(reset.props['coins'], 5050); // captured before the wipe
    expect(state.coins, AppState.startingCoins);
  });

  testWidgets('a won level logs the full funnel with board facts', (
    tester,
  ) async {
    final spec = LevelSpec.forLevel(1);
    final mirror = GameController(spec);

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(spec: spec, source: 'test'),
      ),
    );
    await tester.pump();

    expect(named(r'$screen').single.props[r'$screen_name'], 'game');
    final started = named('level_started').single;
    expect(started.props['level'], 1);
    expect(started.props['entry'], 'test');
    expect(started.props['mode'], 'level');
    expect(started.props['board_size'], spec.size);
    expect(started.props['board_shape'], spec.shape.name);
    expect(started.props['arrows_total'], mirror.total);
    expect(started.props['has_cracked'], isFalse);

    // Spend one hint first.
    await tester.tap(find.textContaining('Hint').first);
    await tester.pump();
    final hint = named('hint_used').single;
    expect(hint.props['source'], 'free');
    expect(hint.props['hints_left'], 2);
    expect(hint.props['arrows_remaining'], mirror.total);

    final boardRect = tester.getRect(find.byType(BoardView));
    final cell = boardRect.width / mirror.size;
    var guard = 0;
    var undid = false;
    while (mirror.remaining > 0 && guard++ < 80) {
      final safe = mirror.arrows.firstWhere(mirror.canEscape);
      final pos = Offset(
        boardRect.left + (safe.col + 0.5) * cell,
        boardRect.top + (safe.row + 0.5) * cell,
      );
      await tester.tapAt(pos);
      await tester.pump(const Duration(milliseconds: 400));
      mirror.tap(safe);
      if (!undid && mirror.remaining == mirror.total - 2) {
        undid = true;
        // One undo after two clears; keep the mirror in step.
        await tester.tap(find.textContaining('Undo').first);
        await tester.pump(const Duration(milliseconds: 400));
        expect(mirror.undo(), isTrue);
      }
    }
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    final completed = named('level_completed').single;
    expect(completed.props['level'], 1);
    expect(completed.props['stars'], 3);
    expect(completed.props['mistakes'], 0);
    expect(completed.props['crown'], isTrue);
    expect(completed.props['first_clear'], isTrue);
    expect(completed.props['coins_earned'], greaterThan(0));
    expect(completed.props['hints_used'], 1);
    expect(completed.props['entry'], 'test');
    expect(completed.props['levels_cleared_total'], 1);
    expect(named('undo_used'), hasLength(1));
    expect(named('level_started'), hasLength(1));
    expect(named('level_abandoned'), isEmpty);

    // Dispose the screen, then let the win coin-sound delay finish so no
    // timer outlives the test.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 700));
  });

  testWidgets('leaving a level mid-board logs level_abandoned', (tester) async {
    final spec = LevelSpec.forLevel(1);
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(spec: spec, source: 'test'),
      ),
    );
    await tester.pump();
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pump();

    final abandoned = named('level_abandoned').single;
    expect(abandoned.props['level'], 1);
    expect(abandoned.props['moves'], 0);
    expect(abandoned.props['progress_pct'], 0);
    expect(abandoned.props['entry'], 'test');
  });

  testWidgets('running out of hearts logs level_failed with progress', (
    tester,
  ) async {
    final spec = LevelSpec.forLevel(1);
    final mirror = GameController(spec);
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(spec: spec, source: 'test'),
      ),
    );
    await tester.pump();

    final boardRect = tester.getRect(find.byType(BoardView));
    final cell = boardRect.width / mirror.size;
    final blocked = mirror.arrows.firstWhere((a) => !mirror.canEscape(a));
    final pos = Offset(
      boardRect.left + (blocked.col + 0.5) * cell,
      boardRect.top + (blocked.row + 0.5) * cell,
    );
    for (var i = 0; i < spec.lives; i++) {
      await tester.tapAt(pos);
      await tester.pump(const Duration(milliseconds: 150));
    }
    // BoardView waits 620ms after the last heart before calling lose().
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 500));

    final failed = named('level_failed').single;
    expect(failed.props['level'], 1);
    expect(failed.props['entry'], 'test');
    expect(failed.props['mistakes'], spec.lives);
    expect(failed.props['progress_pct'], 0);
    expect(failed.props['arrows_remaining'], mirror.total);
    expect(failed.props['revived'], isFalse);
    expect(named('level_completed'), isEmpty);
    expect(named('ad_rewarded_shown'), isEmpty);
  });

  testWidgets('tutorial logs steps, completion and close', (tester) async {
    const spec = LevelSpec(
      number: 0,
      size: 3,
      seed: 12,
      lives: 3,
      hints: 0,
      difficulty: 0.45,
    );
    final mirror = GameController(spec);
    var closed = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TutorialSheet(source: 'test', onClose: () => closed = true),
        ),
      ),
    );
    await tester.pump();

    final started = named('tutorial_started').single;
    expect(started.props['source'], 'test');
    expect(named('tutorial_step_viewed').first.props['step'], 0);

    final boardRect = tester.getRect(find.byType(BoardView));
    final cell = boardRect.width / mirror.size;
    var guard = 0;
    while (mirror.remaining > 0 && guard++ < 40) {
      final safe = mirror.arrows.firstWhere(mirror.canEscape);
      await tester.tapAt(
        Offset(
          boardRect.left + (safe.col + 0.5) * cell,
          boardRect.top + (safe.row + 0.5) * cell,
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      mirror.tap(safe);
    }
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(named('tutorial_step_completed'), hasLength(1));
    expect(named('tutorial_completed'), hasLength(1));
    expect(named('tutorial_failed'), isEmpty);

    await tester.tap(find.text('Start playing'));
    await tester.pump();
    expect(closed, isTrue);
    final done = named('tutorial_closed').single;
    expect(done.props['outcome'], 'completed');
    expect(done.props['step'], 3);
  });
}
