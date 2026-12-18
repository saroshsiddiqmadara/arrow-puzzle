import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/game_controller.dart';
import '../game/levels.dart';
import '../services/analytics.dart';
import '../services/app_state.dart';
import '../services/feedback_service.dart';
import '../services/sound_service.dart';
import '../ui/board_view.dart';
import '../ui/controls.dart';
import '../ui/theme.dart';

/// An offline race against a bot on the same board.
///
/// Real online duels need a server, so this is a practice opponent with a
/// human-ish pace: it clears one arrow every few ticks and sometimes pauses.
class DuelScreen extends StatefulWidget {
  const DuelScreen({super.key});

  @override
  State<DuelScreen> createState() => _DuelScreenState();
}

class _DuelScreenState extends State<DuelScreen> {
  GameController? _gameOrNull;
  final math.Random _random = math.Random();
  final Stopwatch _watch = Stopwatch();

  Timer? _countdownTimer;
  Timer? _botTimer;
  int _countdown = 3;
  int _botCleared = 0;
  bool _started = false;
  bool _finished = false;
  bool _won = false;
  LevelReward? _reward;
  int _races = 0;

  AppState get _state => AppState.instance;
  GameController get _game => _gameOrNull!;

  @override
  void initState() {
    super.initState();
    Analytics.screen('duel_bot');
    _state.load();
    _newRace();
  }

  @override
  void dispose() {
    _stopTimers();
    _gameOrNull
      ?..removeListener(_onGameChanged)
      ..dispose();
    super.dispose();
  }

  void _stopTimers() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _botTimer?.cancel();
    _botTimer = null;
  }

  void _newRace() {
    _races++;
    _stopTimers();
    _gameOrNull
      ?..removeListener(_onGameChanged)
      ..dispose();
    _gameOrNull = GameController(LevelSpec.duel())..addListener(_onGameChanged);
    _countdown = 3;
    _botCleared = 0;
    _started = false;
    _finished = false;
    _won = false;
    _reward = null;
    _watch
      ..stop()
      ..reset();

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        _countdown--;
        if (_countdown <= 0) {
          timer.cancel();
          _startRound();
        }
      });
    });
    if (mounted) setState(() {});
  }

  void _startRound() {
    _started = true;
    _watch
      ..reset()
      ..start();
    Analytics.capture('duel_started', {
      'mode': 'bot',
      'attempt': _races,
      'arrows_total': _game.total,
    });
    _botTimer = Timer.periodic(const Duration(milliseconds: 600), (timer) {
      if (!mounted || _finished) return;
      setState(() {
        // A short hesitation now and then keeps the pace human.
        if (_random.nextDouble() < 0.18) return;
        _botCleared = math.min(_botCleared + 1, _game.total);
      });
      if (_botCleared >= _game.total) _finish(false);
    });
  }

  void _onGameChanged() {
    if (!mounted) return;
    if (_game.status == GameStatus.won) {
      _finish(true);
      return;
    }
    if (_game.status == GameStatus.lost) {
      _finish(false);
      return;
    }
    setState(() {});
  }

  Future<void> _finish(bool won) async {
    if (_finished) return;
    _finished = true;
    _won = won;
    _watch.stop();
    _stopTimers();
    if (!won && _game.status == GameStatus.playing) {
      _game.lose();
    }
    FeedbackService.win();
    SoundService.play(won ? Sfx.win : Sfx.bump);
    if (mounted) setState(() {});
    final reward = await _state.recordDuel(
      won: won,
      timeMs: _watch.elapsedMilliseconds,
    );
    if (!mounted) return;
    setState(() => _reward = reward);
  }

  String get _clock {
    final total = _watch.elapsed.inSeconds;
    final minutes = (total ~/ 60).toString().padLeft(2, '0');
    final seconds = (total % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final playerCleared = _game.total - _game.remaining;
    final total = _game.total;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          CircleIconButton(
                            icon: Icons.chevron_left_rounded,
                            onTap: () => Navigator.of(context).pop(),
                          ),
                          const Spacer(),
                          CoinPill(coins: _state.coins),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text('DUEL', style: kLabelStyle),
                          const SizedBox(width: 10),
                          Text(
                            _finished
                                ? (_won ? 'Race won' : 'Race lost')
                                : 'First to clear wins',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _RaceCard(
                        playerCleared: playerCleared,
                        botCleared: _botCleared,
                        total: total,
                        lives: _game.lives,
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: Center(
                          child: Stack(
                            children: [
                              BoardView(
                                game: _game,
                                onBlocked: () {},
                                interactive:
                                    _started &&
                                    !_finished &&
                                    _game.status == GameStatus.playing,
                              ),
                              if (_countdown > 0)
                                Positioned.fill(
                                  child: _CountdownOverlay(count: _countdown),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _finished
                            ? ' '
                            : _started
                            ? 'Blocked taps cost a heart. Keep tapping.'
                            : 'Get ready…',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_finished)
                  Positioned.fill(
                    child: _DuelResult(
                      won: _won,
                      cleared: playerCleared,
                      total: total,
                      clock: _clock,
                      reward: _reward,
                      onRematch: _newRace,
                      onHome: () => Navigator.of(context).pop(),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RaceCard extends StatelessWidget {
  const _RaceCard({
    required this.playerCleared,
    required this.botCleared,
    required this.total,
    required this.lives,
  });

  final int playerCleared;
  final int botCleared;
  final int total;
  final int lives;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: _Racer(
              icon: Icons.person_rounded,
              name: 'You',
              cleared: playerCleared,
              total: total,
              color: AppColors.accent,
              footer: Row(
                children: [
                  for (var i = 0; i < 3; i++)
                    Icon(
                      i < lives
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 11,
                      color: i < lives ? AppColors.accent : AppColors.line,
                    ),
                ],
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              'VS',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
                color: AppColors.muted,
              ),
            ),
          ),
          Expanded(
            child: _Racer(
              icon: Icons.smart_toy_rounded,
              name: 'Bot',
              cleared: botCleared,
              total: total,
              color: AppColors.inkSoft,
              footer: Text(
                '${(total - botCleared).clamp(0, total)} left',
                style: const TextStyle(
                  fontSize: 10,
                  color: AppColors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Racer extends StatelessWidget {
  const _Racer({
    required this.icon,
    required this.name,
    required this.cleared,
    required this.total,
    required this.color,
    required this.footer,
  });

  final IconData icon;
  final String name;
  final int cleared;
  final int total;
  final Color color;
  final Widget footer;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 5),
            Text(
              name,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const Spacer(),
            Text(
              '$cleared/$total',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.muted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        ProgressTrack(value: cleared / total, color: color, height: 7),
        const SizedBox(height: 6),
        footer,
      ],
    );
  }
}

class _CountdownOverlay extends StatelessWidget {
  const _CountdownOverlay({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.paper.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(24),
        ),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$count',
              style: const TextStyle(
                fontSize: 66,
                fontWeight: FontWeight.w800,
                letterSpacing: -2,
                color: AppColors.ink,
              ),
            ),
            const Text('GET READY', style: kLabelStyle),
          ],
        ),
      ),
    );
  }
}

class _DuelResult extends StatelessWidget {
  const _DuelResult({
    required this.won,
    required this.cleared,
    required this.total,
    required this.clock,
    required this.reward,
    required this.onRematch,
    required this.onHome,
  });

  final bool won;
  final int cleared;
  final int total;
  final String clock;
  final LevelReward? reward;
  final VoidCallback onRematch;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.ink.withValues(alpha: 0.45),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 26),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 340),
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.18),
              blurRadius: 40,
              offset: const Offset(0, 18),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: won
                      ? AppColors.gold.withValues(alpha: 0.16)
                      : AppColors.paperDeep,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(
                  won ? Icons.emoji_events_rounded : Icons.smart_toy_rounded,
                  color: won ? AppColors.gold : AppColors.inkSoft,
                  size: 28,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                won ? 'You win the race' : 'The bot got there first',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                won
                    ? 'Clean taps, quick hands.'
                    : 'Same board next time. Try a steadier run.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.inkSoft,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  StatColumn(value: '$cleared/$total', label: 'CLEARED'),
                  const SizedBox(width: 30),
                  StatColumn(value: clock, label: 'TIME'),
                  if (won) ...[
                    const SizedBox(width: 30),
                    StatColumn(value: '+${reward?.coins ?? 0}', label: 'COINS'),
                  ],
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ActionButton(
                  icon: Icons.replay_rounded,
                  label: 'Rematch',
                  filled: true,
                  onTap: onRematch,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ActionButton(
                  icon: Icons.home_outlined,
                  label: 'Back home',
                  onTap: onHome,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
