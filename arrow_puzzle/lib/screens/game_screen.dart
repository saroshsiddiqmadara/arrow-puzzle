import 'dart:async';

import 'package:flutter/material.dart';

import '../game/game_controller.dart';
import '../game/levels.dart';
import '../services/analytics.dart';
import '../services/app_state.dart';
import '../services/ad_service.dart';
import '../services/feedback_service.dart';
import '../ui/ad_banner.dart';
import '../services/sound_service.dart';
import '../ui/board_view.dart';
import '../ui/controls.dart';
import '../ui/mascot_bubble.dart';
import '../ui/mascots.dart';
import '../ui/theme.dart';
import '../ui/win_screen.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.spec, this.source = 'direct'});

  final LevelSpec spec;

  /// Where the player came from: home, world, daily or next.
  final String source;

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
  bool _revivePending = false;
  LevelReward? _reward;

  // Analytics counters for the current attempt.
  int _attempt = 1;
  int _hintsUsed = 0;
  int _undosUsed = 0;
  bool _lossTracked = false;

  Timer? _bubbleTimer;
  Timer? _idleTimer;
  int _bubbleCount = 0;
  int _lineIndex = 0;
  String? _bubbleText;
  int _bubbleKey = 0;
  bool _saidNearlyDone = false;
  int _lastLives = 0;
  int _heartLine = 0;

  static const List<String> _heartLines = [
    'Play carefully!',
    'That one was blocked.',
    'Careful — a blocked arrow costs a heart.',
  ];

  static const List<String> _mascotLines = [
    'Help me…',
    'Save me!',
    'Release me',
    "Don't leave me here",
    'So close…',
    'I believe in you',
    'Almost free',
    'One more push',
  ];

  static const int _maxBubbles = 6;

  static const Map<int, String> _mechanicNames = {
    15: 'cracked_arrows',
    45: 'double_headed_arrows',
    105: 'stones',
  };

  /// One-time coaching the first time a mechanic shows up. Levels are fixed,
  /// so these land on the exact board that introduces each idea.
  static const Map<int, String> _mechanicLines = {
    15: 'Cracked arrows take two taps.',
    45: 'Some arrows leave backward too.',
    105: 'Stones never move. Work around them.',
  };

  AppState get _state => AppState.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _game = GameController(widget.spec)..addListener(_onChanged);
    _state.load();
    _startClock();
    _lastLives = _game.lives;
    Analytics.screen('game', {
      'level': widget.spec.number,
      'mode': _mode,
      'is_daily': widget.spec.isDaily,
      if (!widget.spec.isDaily) 'world': widget.spec.worldInfo.index + 1,
    });
    Analytics.capture('level_started', {
      ..._levelContext(),
      'entry': widget.source,
      'attempt': _attempt,
    });
    _scheduleBubble(const Duration(seconds: 8));
    final intro = _mechanicLines[widget.spec.number];
    if (intro != null) {
      Timer(const Duration(milliseconds: 1400), () {
        if (mounted) {
          _speak(intro, force: true);
          Analytics.capture('mechanic_intro_shown', {
            'mechanic': _mechanicNames[widget.spec.number],
            'level': widget.spec.number,
          });
        }
      });
    }
  }

  String get _mode => widget.spec.isDaily ? 'daily' : 'level';

  /// Board and level facts attached to every event about this attempt.
  Map<String, Object?> _levelContext() {
    final spec = widget.spec;
    final cleared = _game.total - _game.remaining;
    return {
      'level': spec.number,
      'mode': _mode,
      'is_daily': spec.isDaily,
      if (!spec.isDaily) 'world': spec.worldInfo.index + 1,
      if (!spec.isDaily) 'world_name': spec.worldInfo.name,
      if (spec.isDaily) 'daily_date': LevelSpec.dailyKey(DateTime.now()),
      'board_size': spec.size,
      'board_shape': spec.shape.name,
      'arrows_total': _game.total,
      'arrows_cleared': cleared,
      'lives_start': spec.lives,
      'hints_start': spec.hints,
      'difficulty': double.parse(spec.difficulty.toStringAsFixed(3)),
      'has_cracked': spec.cracked,
      'has_double_headed': spec.doubleHeaded,
      'stones': spec.stones,
    };
  }

  int get _progressPct {
    if (_game.total == 0) return 0;
    final cleared = _game.total - _game.remaining;
    return (cleared * 100 / _game.total).round();
  }

  @override
  void dispose() {
    if (_game.status == GameStatus.playing) {
      // Left mid-board (back arrow, system back): the drop-off point.
      Analytics.capture('level_abandoned', {
        ..._levelContext(),
        'entry': widget.source,
        'attempt': _attempt,
        'moves': _game.moves,
        'mistakes': _game.mistakes,
        'arrows_remaining': _game.remaining,
        'progress_pct': _progressPct,
        'time_ms': _watch.elapsedMilliseconds,
        'hints_used': _hintsUsed,
        'undos_used': _undosUsed,
        'revived': _revived,
      });
    }
    WidgetsBinding.instance.removeObserver(this);
    _hintTimer?.cancel();
    _clockTimer?.cancel();
    _bubbleTimer?.cancel();
    _idleTimer?.cancel();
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
      _bubbleTimer?.cancel();
      _idleTimer?.cancel();
      if (!_lossTracked) {
        _lossTracked = true;
        Analytics.capture('level_failed', {
          ..._levelContext(),
          'entry': widget.source,
          'attempt': _attempt,
          'mistakes': _game.mistakes,
          'moves': _game.moves,
          'arrows_remaining': _game.remaining,
          'progress_pct': _progressPct,
          'time_ms': _elapsedMs,
          'hints_used': _hintsUsed,
          'undos_used': _undosUsed,
          'revived': _revived,
        });
      }
      return;
    }
    _reactToBoard();
  }

  /// Context beats the clock: she speaks when something happens, not only on
  /// the timer.
  void _reactToBoard() {
    if (_game.status != GameStatus.playing) return;

    if (_game.lives < _lastLives) {
      _lastLives = _game.lives;
      final left = _game.lives;
      final tail = left <= 0
          ? ''
          : left == 1
          ? ' Last heart.'
          : ' $left hearts left.';
      final line = _heartLines[_heartLine % _heartLines.length];
      _heartLine++;
      _speak('$line$tail', force: true);
      return;
    }
    if (_game.remaining <= 1 && !_saidNearlyDone) {
      _saidNearlyDone = true;
      _speak('Release me');
      return;
    }

    _idleTimer?.cancel();
    _idleTimer = Timer(const Duration(seconds: 45), () {
      if (!mounted || _game.status != GameStatus.playing) return;
      _speak('Are you still there?');
    });
  }

  void _scheduleBubble(Duration delay) {
    _bubbleTimer?.cancel();
    _bubbleTimer = Timer(delay, () {
      if (!mounted || _game.status != GameStatus.playing) return;
      if (_bubbleCount >= _maxBubbles) return;
      _speak(_nextLine());
      _scheduleBubble(const Duration(seconds: 18));
    });
  }

  String _nextLine() {
    final line = _mascotLines[_lineIndex % _mascotLines.length];
    _lineIndex++;
    return line;
  }

  void _speak(String line, {bool force = false}) {
    if (!mounted) return;
    if (_bubbleText != null && !force) return;
    setState(() {
      _bubbleText = line;
      _bubbleKey++;
      if (!force) _bubbleCount++;
    });
  }

  void _clearBubble() {
    if (!mounted) return;
    setState(() => _bubbleText = null);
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
    final world = widget.spec.worldInfo;
    Analytics.capture('level_completed', {
      ..._levelContext(),
      'entry': widget.source,
      'attempt': _attempt,
      'stars': _game.stars,
      'mistakes': _game.mistakes,
      'moves': _game.moves,
      'arrows_remaining': _game.remaining,
      'time_ms': timeMs,
      'hints_used': _hintsUsed,
      'undos_used': _undosUsed,
      'revived': _revived,
      'coins_earned': reward.coins,
      'hints_earned': reward.hints,
      'first_clear': reward.firstClear,
      'crown': reward.crown,
      'new_best': reward.newBest,
      'streak': _state.streak,
      'levels_cleared_total': _state.clearedLevels,
    });
    if (!widget.spec.isDaily &&
        widget.spec.indexInWorld == LevelSpec.levelsPerWorld &&
        reward.firstClear) {
      Analytics.capture('world_completed', {
        'world': world.index + 1,
        'world_name': world.name,
        'levels_cleared_total': _state.clearedLevels,
        'time_ms': timeMs,
      });
    }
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

    final usedFree = _game.hints > 0;
    if (usedFree) {
      if (!_game.useHint()) return;
    } else if (_state.hintWallet > 0) {
      final ok = await _state.useWalletHint();
      if (!ok || !mounted) return;
      if (!_game.revealHint()) return;
    } else {
      return;
    }

    _hintsUsed++;
    Analytics.capture('hint_used', {
      ..._levelContext(),
      'source': usedFree ? 'free' : 'wallet',
      'hints_left': _game.hints,
      'wallet_hints_left': _state.hintWallet,
      'arrows_remaining': _game.remaining,
      'time_ms': _elapsedMs,
    });
    SoundService.play(Sfx.tap);
    _hintTimer?.cancel();
    _hintTimer = Timer(const Duration(seconds: 2), _game.clearHint);
  }

  void _onUndo() {
    if (!_game.undo()) return;
    _undosUsed++;
    Analytics.capture('undo_used', {
      ..._levelContext(),
      'undos_left': _game.undosLeft,
      'arrows_remaining': _game.remaining,
      'mistakes': _game.mistakes,
      'time_ms': _elapsedMs,
    });
    FeedbackService.tap();
    SoundService.play(Sfx.undo);
  }

  void _onRevive() {
    if (_revived || _revivePending || _game.status != GameStatus.lost) return;
    final ads = AdService();
    if (!ads.hasRewarded) {
      ads.loadRewarded();
      _toast('The video is still loading — try again in a moment.');
      return;
    }
    setState(() => _revivePending = true);
    ads.showRewarded(
      placement: 'extra_hearts',
      onEarned: () {
        if (!mounted) return;
        setState(() {
          _revivePending = false;
          _revived = true;
          _recorded = false;
          _lossTracked = false;
        });
        _game.revive(hearts: 2);
        _startClock();
        Analytics.capture('level_revived', {
          ..._levelContext(),
          'hearts': 2,
          'attempt': _attempt,
          'time_ms': _elapsedMs,
        });
      },
      onClosed: () {
        if (mounted) setState(() => _revivePending = false);
      },
      onUnavailable: () {
        if (mounted) setState(() => _revivePending = false);
      },
    );
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }

  void _restart() {
    final status = _game.status;
    final reason = status == GameStatus.won
        ? 'replay'
        : status == GameStatus.lost
        ? 'retry_after_loss'
        : 'in_game_restart';
    Analytics.capture('level_restarted', {
      ..._levelContext(),
      'reason': reason,
      'attempt': _attempt,
      'arrows_remaining': _game.remaining,
      'mistakes': _game.mistakes,
      'time_ms': status == GameStatus.playing
          ? _watch.elapsedMilliseconds
          : _elapsedMs,
      'hints_used': _hintsUsed,
    });
    _hintTimer?.cancel();
    _watch
      ..stop()
      ..reset();
    _elapsedMs = 0;
    _finalMs = 0;
    _recorded = false;
    _revived = false;
    _revivePending = false;
    _lossTracked = false;
    _attempt++;
    _hintsUsed = 0;
    _undosUsed = 0;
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
        builder: (_) =>
            GameScreen(spec: LevelSpec.forLevel(next), source: 'next'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final world = widget.spec.worldInfo;
    final palette = worldPaletteFor(world.index);
    final avatar = _state.equippedCast >= 0
        ? Mascots.cast(_state.equippedCast)
        : Mascots.portrait(world.index);
    return Scaffold(
      backgroundColor: palette.paper,
      bottomNavigationBar: const AdBanner(),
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
                            elapsedMs: _elapsedMs,
                            avatar: avatar,
                          ),
                          const SizedBox(height: 10),
                          Expanded(
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                child: BoardView(game: _game, onBlocked: () {}),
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
                if (_bubbleText != null)
                  Positioned(
                    top: 66,
                    right: 14,
                    child: MascotBubble(
                      key: ValueKey(_bubbleKey),
                      text: _bubbleText!,
                      accent: world.accent,
                      onDone: _clearBubble,
                    ),
                  ),
                if (_game.status == GameStatus.won)
                  Positioned.fill(
                    child: WinScreen(
                      game: _game,
                      accent: world.accent,
                      reward: _reward,
                      onNext: _next,
                      nextLabel: _nextLabel,
                      nextSubtitle: _nextSubtitle,
                      onReplay: _restart,
                      onMain: () => Navigator.of(context).pop(),
                    ),
                  ),
                if (_game.status == GameStatus.lost)
                  Positioned.fill(
                    child: _ResultOverlay(
                      game: _game,
                      spec: widget.spec,
                      state: _state,
                      reward: _reward,
                      finalMs: _finalMs,
                      revived: _revived,
                      onPrimary: _restart,
                      primaryLabel: 'Try again',
                      onSecondary: () => Navigator.of(context).pop(),
                      secondaryLabel: 'Back home',
                      onRevive: !_revived && !_revivePending ? _onRevive : null,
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

  String? get _nextSubtitle {
    if (widget.spec.isDaily) {
      return LevelSpec.prettyDate(DateTime.now());
    }
    if (widget.spec.number >= LevelSpec.totalLevels) return null;
    return 'Level ${widget.spec.number + 1}';
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.game,
    required this.spec,
    required this.accent,
    required this.elapsedMs,
    required this.avatar,
  });

  final GameController game;
  final LevelSpec spec;
  final Color accent;
  final int elapsedMs;
  final String avatar;

  String _format(int ms) {
    final total = ms ~/ 1000;
    final minutes = total ~/ 60;
    final seconds = (total % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 44,
          child: Align(
            alignment: Alignment.centerLeft,
            child: CircleIconButton(
              icon: Icons.chevron_left_rounded,
              onTap: () => Navigator.of(context).pop(),
            ),
          ),
        ),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                spec.label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 3),
              Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.timer_outlined,
                    size: 13,
                    color: AppColors.inkSoft,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _format(elapsedMs),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.inkSoft,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              LivesRow(lives: game.lives, max: spec.lives),
            ],
          ),
        ),
        SizedBox(
          width: 44,
          child: Align(
            alignment: Alignment.centerRight,
            child: MascotAvatar(asset: avatar, accent: accent),
          ),
        ),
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
    final available = game.hints > 0
        ? game.hints
        : (state.hintWallet > 0 ? state.hintWallet : 0);
    final canHint = game.status == GameStatus.playing && available > 0;
    final hintLabel = available > 0 ? 'Hint · $available' : 'No hints';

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
              if (won) ...[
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
              ],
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
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ActionButton(
                    icon: Icons.favorite_rounded,
                    label: 'Extra 2 hearts',
                    filled: true,
                    accent: AppColors.accent,
                    onTap: onRevive,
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
              if (won) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ActionButton(
                    icon: Icons.replay_rounded,
                    label: secondaryLabel,
                    onTap: onSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
