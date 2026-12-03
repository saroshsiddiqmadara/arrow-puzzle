import 'dart:async';

import 'package:flutter/material.dart';

import '../game/game_controller.dart';
import '../game/levels.dart';
import '../services/app_state.dart';
import '../services/feedback_service.dart';
import '../services/sound_service.dart';
import '../ui/board_view.dart';
import '../ui/controls.dart';
import '../ui/theme.dart';
import '../ui/win_celebration.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.spec});

  final LevelSpec spec;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  late final GameController _game;
  Timer? _hintTimer;
  Timer? _clockTimer;
  final Stopwatch _watch = Stopwatch();

  int _elapsedMs = 0;
  int _finalMs = 0;
  bool _recorded = false;
  bool _revived = false;
  LevelReward? _reward;

  AppState get _state => AppState.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _game = GameController(widget.spec)..addListener(_onChanged);
    _state.load();
    _startClock();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hintTimer?.cancel();
    _clockTimer?.cancel();
    _watch.stop();
    _game
      ..removeListener(_onChanged)
      ..dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_game.status != GameStatus.playing) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _watch.stop();
      _clockTimer?.cancel();
      _clockTimer = null;
    } else if (state == AppLifecycleState.resumed) {
      _startClock();
    }
  }

  void _startClock() {
    if (_clockTimer != null) return;
    if (!_watch.isRunning) _watch.start();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _elapsedMs = _watch.elapsedMilliseconds);
    });
  }

  void _stopClock() {
    _clockTimer?.cancel();
    _clockTimer = null;
    _watch.stop();
    _elapsedMs = _watch.elapsedMilliseconds;
    _finalMs = _elapsedMs;
  }

  void _onChanged() {
    if (_game.status == GameStatus.won && !_recorded) {
      _recorded = true;
      _stopClock();
      _recordWin();
      return;
    }
    if (_game.status == GameStatus.lost) {
      _stopClock();
    }
  }

  Future<void> _recordWin() async {
    final timeMs = _elapsedMs;
    final reward = widget.spec.isDaily
        ? await _state.completeDaily(
            dateKey: LevelSpec.dailyKey(DateTime.now()),
            stars: _game.stars,
            timeMs: timeMs,
          )
        : await _state.completeLevel(
            spec: widget.spec,
            stars: _game.stars,
            mistakes: _game.mistakes,
            timeMs: timeMs,
          );
    if (!mounted) return;
    setState(() {
      _reward = reward;
      _finalMs = timeMs;
    });
    FeedbackService.win();
    SoundService.play(Sfx.win);
    if (reward.coins > 0) {
      Future.delayed(
        const Duration(milliseconds: 520),
        () => SoundService.play(Sfx.coin),
      );
    }
  }

  Future<void> _onHint() async {
    if (_game.status != GameStatus.playing) return;
    if (!_game.arrows.any(_game.canEscape)) return;

    if (_game.hints > 0) {
      if (!_game.useHint()) return;
    } else if (_state.hintWallet > 0) {
      final ok = await _state.useWalletHint();
      if (!ok || !mounted) return;
      if (!_game.revealHint()) return;
    } else if (_state.coins >= 40) {
      final ok = await _state.spendCoins(40);
      if (!ok || !mounted) return;
      if (!_game.revealHint()) return;
    } else {
      _toast('Need 40 coins or a wallet hint. Dailies and duels pay coins.');
      return;
    }

    SoundService.play(Sfx.tap);
    _hintTimer?.cancel();
    _hintTimer = Timer(const Duration(seconds: 2), _game.clearHint);
  }

  void _onUndo() {
    if (!_game.undo()) return;
    FeedbackService.tap();
    SoundService.play(Sfx.undo);
  }

  Future<void> _onRevive() async {
    if (_revived || _game.status != GameStatus.lost) return;
    final ok = await _state.spendCoins(40);
    if (!ok || !mounted) return;
    setState(() {
      _revived = true;
      _recorded = false;
    });
    _game.revive();
    _startClock();
  }

  void _restart() {
    _hintTimer?.cancel();
    _watch
      ..stop()
      ..reset();
    _elapsedMs = 0;
    _finalMs = 0;
    _recorded = false;
    _revived = false;
    setState(() => _reward = null);
    _game.restart();
    _startClock();
  }

  void _next() {
    if (widget.spec.isDaily || widget.spec.isDuel) {
      Navigator.of(context).pop();
      return;
    }
    final next = widget.spec.number + 1;
    if (next > LevelSpec.totalLevels) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => GameScreen(spec: LevelSpec.forLevel(next)),
      ),
    );
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final world = widget.spec.worldInfo;
    final palette = worldPaletteFor(world.index);
    return Scaffold(
      backgroundColor: palette.paper,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: Listenable.merge([_game, _state]),
          builder: (context, _) {
            return Stack(
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                      child: Column(
                        children: [
                          _TopBar(
                            game: _game,
                            spec: widget.spec,
                            accent: world.accent,
                          ),
                          const SizedBox(height: 16),
                          _MetaRow(
                            game: _game,
                            elapsedMs: _elapsedMs,
                            bestMs: widget.spec.isDaily
                                ? 0
                                : _state.recordFor(widget.spec.number)?.bestMs,
                          ),
                          Expanded(
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                child: BoardView(
                                  game: _game,
                                  onBlocked: () {},
                                ),
                              ),
                            ),
                          ),
                          _Actions(
                            game: _game,
                            state: _state,
                            onHint: _onHint,
                            onUndo: _onUndo,
                            onRestart: _restart,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (_game.status == GameStatus.won)
                  Positioned.fill(
                    child: WinConfettiOverlay(accent: world.accent),
                  ),
                if (_game.status != GameStatus.playing)
                  Positioned.fill(
                    child: _ResultOverlay(
                      game: _game,
                      spec: widget.spec,
                      state: _state,
                      reward: _reward,
                      finalMs: _finalMs,
                      revived: _revived,
                      onPrimary: _game.status == GameStatus.won
                          ? _next
                          : _restart,
                      primaryLabel: _game.status == GameStatus.won
                          ? _nextLabel
                          : 'Try again',
                      onSecondary: _game.status == GameStatus.won
                          ? _restart
                          : () => Navigator.of(context).pop(),
                      secondaryLabel: _game.status == GameStatus.won
                          ? 'Replay'
                          : 'Back home',
                      onRevive: _game.status == GameStatus.lost && !_revived
                          ? _onRevive
                          : null,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  String get _nextLabel {
    if (widget.spec.isDaily) return 'Back to daily';
    if (widget.spec.number >= LevelSpec.totalLevels) return 'Back home';
    return 'Next level';
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.game,
    required this.spec,
    required this.accent,
  });

  final GameController game;
  final LevelSpec spec;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleIconButton(
          icon: Icons.chevron_left_rounded,
          onTap: () => Navigator.of(context).pop(),
        ),
        Expanded(
          child: Column(
            children: [
              Text(
                spec.label,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!spec.isDaily) ...[
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        spec.worldInfo.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    spec.isShaped
                        ? '${spec.shape.label} · ${spec.size} × ${spec.size}'
                        : spec.isDaily
                        ? LevelSpec.prettyDate(DateTime.now())
                        : '${spec.size} × ${spec.size} board',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        SizedBox(
          width: 92,
          child: Align(
            alignment: Alignment.centerRight,
            child: LivesRow(lives: game.lives, max: spec.lives),
          ),
        ),
      ],
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.game,
    required this.elapsedMs,
    required this.bestMs,
  });

  final GameController game;
  final int elapsedMs;
  final int? bestMs;

  String _format(int ms) {
    final total = ms ~/ 1000;
    final minutes = total ~/ 60;
    final seconds = (total % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SmallPill(
          icon: Icons.grid_view_rounded,
          label: '${game.remaining} left',
        ),
        const SizedBox(width: 12),
        SmallPill(
          icon: Icons.touch_app_outlined,
          label: game.moves == 1 ? '1 move' : '${game.moves} moves',
        ),
        const Spacer(),
        SmallPill(
          icon: Icons.timer_outlined,
          label: _format(elapsedMs),
          color: AppColors.inkSoft,
        ),
        if (bestMs != null && bestMs! > 0) ...[
          const SizedBox(width: 12),
          SmallPill(
            icon: Icons.emoji_events_outlined,
            label: _format(bestMs!),
            color: AppColors.gold,
          ),
        ],
      ],
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.game,
    required this.state,
    required this.onHint,
    required this.onUndo,
    required this.onRestart,
  });

  final GameController game;
  final AppState state;
  final VoidCallback onHint;
  final VoidCallback onUndo;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final canHint = game.status == GameStatus.playing;
    final hintLabel = game.hints > 0
        ? 'Hint · ${game.hints}'
        : state.hintWallet > 0
        ? 'Hint · ${state.hintWallet}'
        : 'Hint · 40';

    return Row(
      children: [
        Expanded(
          child: ActionButton(
            icon: Icons.lightbulb_outline_rounded,
            label: hintLabel,
            onTap: canHint ? onHint : null,
            filled: true,
            height: 52,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ActionButton(
            icon: Icons.undo_rounded,
            label: 'Undo · ${game.undosLeft}',
            onTap: game.canUndo ? onUndo : null,
            height: 52,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ActionButton(
            icon: Icons.refresh_rounded,
            label: 'Restart',
            onTap: onRestart,
            height: 52,
          ),
        ),
      ],
    );
  }
}

class _ResultOverlay extends StatelessWidget {
  const _ResultOverlay({
    required this.game,
    required this.spec,
    required this.state,
    required this.reward,
    required this.finalMs,
    required this.revived,
    required this.onPrimary,
    required this.primaryLabel,
    required this.onSecondary,
    required this.secondaryLabel,
    required this.onRevive,
  });

  final GameController game;
  final LevelSpec spec;
  final AppState state;
  final LevelReward? reward;
  final int finalMs;
  final bool revived;
  final VoidCallback onPrimary;
  final String primaryLabel;
  final VoidCallback onSecondary;
  final String secondaryLabel;
  final VoidCallback? onRevive;

  String _format(int ms) {
    final total = ms ~/ 1000;
    final minutes = total ~/ 60;
    final seconds = (total % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final won = game.status == GameStatus.won;
    final crown = reward?.crown ?? false;
    final coins = reward?.coins ?? 0;
    final hints = reward?.hints ?? 0;
    final newBest = reward?.newBest ?? false;
    final canRevive = onRevive != null && state.coins >= 40;

    final title = won
        ? spec.isDaily
              ? 'Daily cleared'
              : game.mistakes == 0
              ? 'Flawless'
              : 'Board cleared'
        : 'Out of hearts';

    final subtitle = won
        ? game.mistakes == 0
              ? 'Not a single blocked tap. Clean work.'
              : game.mistakes == 1
              ? 'One blocked tap. Sharp work.'
              : '${game.mistakes} blocked taps. Still cleared.'
        : revived
        ? 'One more heart is already spent on this attempt.'
        : 'A safe path is always there. Look for an open lane.';

    return Container(
      color: AppColors.ink.withValues(alpha: 0.45),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: 360,
          maxHeight: MediaQuery.of(context).size.height * 0.92,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.18),
              blurRadius: 40,
              offset: const Offset(0, 18),
            ),
          ],
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (won) ...[
                StarsRow(stars: game.stars),
                if (crown) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.workspace_premium_rounded,
                          size: 15,
                          color: AppColors.gold,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'First-try crown',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.gold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
              ] else ...[
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.favorite_border_rounded,
                    color: AppColors.accent,
                    size: 26,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.inkSoft,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  StatColumn(value: '${game.moves}', label: 'MOVES'),
                  const SizedBox(width: 26),
                  StatColumn(value: _format(finalMs), label: 'TIME'),
                  const SizedBox(width: 26),
                  StatColumn(value: '${game.total}', label: 'ARROWS'),
                ],
              ),
              if (won && (coins > 0 || hints > 0)) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (coins > 0) ...[
                        const Icon(
                          Icons.monetization_on_rounded,
                          size: 16,
                          color: AppColors.gold,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '+$coins coins',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                      if (coins > 0 && hints > 0) const SizedBox(width: 14),
                      if (hints > 0) ...[
                        const Icon(
                          Icons.lightbulb_rounded,
                          size: 16,
                          color: AppColors.accent,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '+$hints hint',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              if (won && newBest) ...[
                const SizedBox(height: 8),
                const Text(
                  'New best time',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.success,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              if (!won && onRevive != null) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ActionButton(
                    icon: Icons.favorite_rounded,
                    label: canRevive ? 'Extra heart · 40' : 'Extra heart · 40',
                    filled: true,
                    accent: AppColors.accent,
                    onTap: canRevive ? onRevive : null,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  canRevive
                      ? 'Once per attempt. Mistakes stay on the card.'
                      : 'Need 40 coins. Dailies and duels can top you up.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.muted,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ActionButton(
                  icon: won
                      ? Icons.arrow_forward_rounded
                      : Icons.refresh_rounded,
                  label: primaryLabel,
                  onTap: onPrimary,
                  filled: true,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ActionButton(
                  icon: won ? Icons.replay_rounded : Icons.home_outlined,
                  label: secondaryLabel,
                  onTap: onSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
