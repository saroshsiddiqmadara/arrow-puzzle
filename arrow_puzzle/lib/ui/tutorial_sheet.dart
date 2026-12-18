import 'dart:async';

import 'package:flutter/material.dart';

import '../game/game_controller.dart';
import '../game/levels.dart';
import '../services/analytics.dart';
import '../ui/board_view.dart';
import '../ui/mascot_bubble.dart';
import '../ui/mascots.dart';
import '../ui/theme.dart';

/// A hands-on "how to play": four short coach lines, each spoken by a different
/// member of the cast, on a real three-by-three board the player clears.
class TutorialSheet extends StatefulWidget {
  const TutorialSheet({super.key, required this.onClose, this.source = 'auto'});

  final VoidCallback onClose;

  /// 'auto' on first launch, 'settings' when opened from How to play.
  final String source;

  @override
  State<TutorialSheet> createState() => _TutorialSheetState();
}

class _TutorialSheetState extends State<TutorialSheet> {
  static const LevelSpec _spec = LevelSpec(
    number: 0,
    size: 3,
    seed: 12,
    lives: 3,
    hints: 0,
    difficulty: 0.45,
  );

  static const List<int> _coachCast = [4, 15, 5, 9];
  static const List<String> _stepNames = [
    'first_tap',
    'clear_board',
    'blocked_arrow',
    'finished',
  ];
  static const List<String> _lines = [
    'Tap the glowing arrow. Its lane to the edge is clear.',
    'That worked. Clear the rest the same way.',
    "That one's blocked — it cost a heart. Only tap arrows with a clear lane.",
    "That's the whole game. Clear the board, keep your hearts.",
  ];

  late GameController _game;
  Timer? _hintTimer;
  Timer? _bubbleTimer;
  int _coach = 0;
  int _bubbleKey = 0;
  bool _solved = false;
  bool _failed = false;
  int _attempt = 1;

  @override
  void initState() {
    super.initState();
    Analytics.capture('tutorial_started', {'source': widget.source});
    _newBoard();
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _bubbleTimer?.cancel();
    _game
      ..removeListener(_onBoard)
      ..dispose();
    super.dispose();
  }

  void _newBoard() {
    _game = GameController(_spec)..addListener(_onBoard);
    _coach = 0;
    _solved = false;
    _failed = false;
    _bubbleKey++;
    _hintTimer?.cancel();
    _hintTimer = Timer(const Duration(milliseconds: 1600), () {
      if (!mounted) return;
      _game.revealHint();
    });
    _trackStep(0);
  }

  void _trackStep(int step) {
    Analytics.capture('tutorial_step_viewed', {
      'step': step,
      'step_name': _stepNames[step],
      'attempt': _attempt,
    });
  }

  void _restart() {
    Analytics.capture('tutorial_restarted', {
      'attempt': _attempt,
      'reason': _failed ? 'failed' : 'manual',
    });
    _attempt++;
    _game
      ..removeListener(_onBoard)
      ..dispose();
    setState(_newBoard);
  }

  void _close() {
    Analytics.capture('tutorial_closed', {
      'outcome': _solved
          ? 'completed'
          : _failed
          ? 'failed'
          : 'skipped',
      'step': _coach,
      'attempt': _attempt,
    });
    widget.onClose();
  }

  void _onBoard() {
    if (!mounted) return;
    if (_game.status == GameStatus.won) {
      if (!_solved) {
        Analytics.capture('tutorial_completed', {
          'attempt': _attempt,
          'mistakes': _game.mistakes,
          'moves': _game.moves,
        });
        _trackStep(3);
      }
      setState(() {
        _solved = true;
        _failed = false;
        _coach = 3;
        _bubbleKey++;
      });
      return;
    }
    if (_game.status == GameStatus.lost) {
      if (!_failed) {
        Analytics.capture('tutorial_failed', {
          'attempt': _attempt,
          'mistakes': _game.mistakes,
          'moves': _game.moves,
          'arrows_remaining': _game.remaining,
        });
      }
      setState(() => _failed = true);
      return;
    }

    if (_game.mistakes > 0 && _coach < 2) {
      Analytics.capture('tutorial_mistake', {
        'step': _coach,
        'step_name': _stepNames[_coach],
        'attempt': _attempt,
        'mistakes': _game.mistakes,
      });
      setState(() {
        _coach = 2;
        _bubbleKey++;
      });
      _trackStep(2);
      _hintTimer?.cancel();
      _hintTimer = Timer(const Duration(milliseconds: 1200), () {
        if (mounted) _game.revealHint();
      });
      return;
    }

    if (_game.remaining < _game.total && _coach == 0) {
      Analytics.capture('tutorial_step_completed', {
        'step': 0,
        'step_name': _stepNames[0],
        'attempt': _attempt,
      });
      setState(() {
        _coach = 1;
        _bubbleKey++;
      });
      _trackStep(1);
      _hintTimer?.cancel();
      _bubbleTimer?.cancel();
      _bubbleTimer = Timer(const Duration(seconds: 2), () {
        if (mounted && _coach == 1) {
          setState(() {
            _coach = 2;
            _bubbleKey++;
          });
          _trackStep(2);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = LevelSpec.worlds[0].accent;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Try it yourself',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _close,
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: MascotAvatar(
                asset: Mascots.cast(_coachCast[_coach]),
                accent: accent,
                size: 52,
              ),
            ),
            const SizedBox(height: 2),
            SizedBox(
              width: double.infinity,
              child: Align(
                alignment: Alignment.centerRight,
                child: MascotBubble(
                  key: ValueKey(_bubbleKey),
                  text: _lines[_coach],
                  accent: accent,
                  autoDismiss: false,
                  maxWidth: 280,
                  onDone: () {},
                ),
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 330),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: AppColors.line, width: 1),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: BoardView(game: _game, onBlocked: () {}),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _failed
                        ? 'Out of hearts — tap Try again.'
                        : _solved
                        ? 'You cleared the board.'
                        : 'Clear every arrow. Each blocked tap costs a heart.',
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: AppColors.muted,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _restart,
                  icon: const Icon(Icons.replay_rounded, size: 18),
                  label: const Text('Again'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: _failed ? _restart : _close,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.ink,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(
                  _failed
                      ? 'Try again'
                      : _solved
                      ? 'Start playing'
                      : 'Got it',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
