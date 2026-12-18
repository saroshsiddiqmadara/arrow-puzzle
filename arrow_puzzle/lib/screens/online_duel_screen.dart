import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/game_controller.dart';
import '../game/levels.dart';
import '../services/analytics.dart';
import '../services/app_state.dart';
import '../services/feedback_service.dart';
import '../services/online/duel_transport.dart';
import '../services/online/online_config.dart';
import '../services/online/ws_duel_transport.dart';
import '../services/sound_service.dart';
import '../ui/board_view.dart';
import '../ui/controls.dart';
import '../ui/theme.dart';
import 'duel_screen.dart';

/// Real 1v1 over the network: quick match against a stranger, or a private
/// room shared with a six-digit code.
///
/// The server owns the room: the board seed, who joined, who finished first.
/// Each client only renders its own board and reports progress.
class OnlineDuelScreen extends StatefulWidget {
  const OnlineDuelScreen({super.key, this.transport});

  /// Injected by tests; production builds use the duel server.
  final DuelTransport? transport;

  @override
  State<OnlineDuelScreen> createState() => _OnlineDuelScreenState();
}

enum _Phase { menu, searching, waiting, racing, done, error }

class _OnlineDuelScreenState extends State<OnlineDuelScreen>
    with WidgetsBindingObserver {
  late final DuelTransport _transport;
  StreamSubscription<DuelRoom>? _sub;
  Timer? _clock;
  Timer? _flush;
  Timer? _countdownTimer;
  final Stopwatch _watch = Stopwatch();

  _Phase _phase = _Phase.menu;
  String? _myId;
  DuelRoom? _room;
  GameController? _game;
  String? _error;

  int _countdown = 3;
  int _elapsedMs = 0;
  int _finalMs = 0;
  int _lastSentCleared = -1;
  int _lastSentHearts = -1;
  bool _claimed = false;
  bool _won = false;
  LevelReward? _reward;
  String _lastAction = 'quick';

  AppState get _state => AppState.instance;

  @override
  void initState() {
    super.initState();
    Analytics.screen('duel_online');
    WidgetsBinding.instance.addObserver(this);
    _transport =
        widget.transport ??
        (OnlineConfig.configured
            ? WsDuelTransport(OnlineConfig.url)
            : const OfflineDuelTransport());
    _state.load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopRaceTimers();
    _sub?.cancel();
    _game
      ?..removeListener(_onGameChanged)
      ..dispose();
    _transport.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_phase != _Phase.racing) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _watch.stop();
      _clock?.cancel();
      _clock = null;
    } else if (state == AppLifecycleState.resumed) {
      _startClock();
    }
  }

  void _stopRaceTimers() {
    _clock?.cancel();
    _clock = null;
    _flush?.cancel();
    _flush = null;
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _watch.stop();
  }

  // ---------------------------------------------------------------- lobby

  Future<void> _quickMatch() async {
    _lastAction = 'quick';
    Analytics.capture('duel_matchmaking_started', {'action': 'quick'});
    await _withConnection(() async {
      setState(() {
        _phase = _Phase.searching;
        _error = null;
      });
      final room = await _transport.quickMatch();
      await _enterRoom(room);
    });
  }

  Future<void> _createRoom() async {
    _lastAction = 'create';
    Analytics.capture('duel_matchmaking_started', {'action': 'create'});
    await _withConnection(() async {
      setState(() {
        _phase = _Phase.searching;
        _error = null;
      });
      final room = await _transport.createRoom();
      await _enterRoom(room);
    });
  }

  Future<void> _joinRoom(String code) async {
    _lastAction = 'join';
    Analytics.capture('duel_matchmaking_started', {'action': 'join'});
    await _withConnection(() async {
      setState(() {
        _phase = _Phase.searching;
        _error = null;
      });
      final room = await _transport.joinRoom(code);
      if (room == null) {
        Analytics.capture('duel_error', {
          'action': 'join',
          'error': 'room_not_found',
        });
        setState(() {
          _phase = _Phase.menu;
          _error =
              'No waiting room with code $code. Check the digits, or the '
              'other player may have left.';
        });
        return;
      }
      await _enterRoom(room);
    });
  }

  /// Signs in first, then runs [body], turning failures into the error phase.
  Future<void> _withConnection(Future<void> Function() body) async {
    try {
      _myId ??= await _transport.signIn();
      await body();
    } on DuelTransportException catch (error) {
      Analytics.capture('duel_error', {
        'action': _lastAction,
        'error': _short(error.message),
      });
      if (!mounted) return;
      setState(() {
        _phase = _Phase.error;
        _error = error.message;
      });
    } catch (error) {
      Analytics.capture('duel_error', {
        'action': _lastAction,
        'error': _short('$error'),
      });
      if (!mounted) return;
      setState(() {
        _phase = _Phase.error;
        _error = '$error';
      });
    }
  }

  static String _short(String text, [int max = 160]) =>
      text.length <= max ? text : '${text.substring(0, max)}...';

  Future<void> _enterRoom(DuelRoom room) async {
    if (!mounted) return;
    Analytics.capture('duel_matched', {
      'action': _lastAction,
      'opponent_ready': room.isPlaying,
    });
    setState(() {
      _room = room;
      _phase = room.isPlaying ? _Phase.racing : _Phase.waiting;
    });
    _subscribe(room.id);
    if (room.isPlaying) _beginRace();
  }

  void _subscribe(String roomId) {
    _sub?.cancel();
    _sub = _transport
        .watch(roomId)
        .listen(
          _onRoom,
          onError: (Object error) {
            Analytics.capture('duel_error', {
              'action': 'watch_room',
              'error': _short('$error'),
            });
            if (!mounted) return;
            setState(() {
              _phase = _Phase.error;
              _error = 'Lost the connection to the room: $error';
            });
          },
        );
  }

  void _onRoom(DuelRoom room) {
    if (!mounted) return;
    final wasPlaying = _room?.isPlaying ?? false;
    setState(() => _room = room);

    if (room.isFinished) {
      _settle(room);
      return;
    }
    if (room.isPlaying && !wasPlaying && _phase != _Phase.racing) {
      setState(() => _phase = _Phase.racing);
      _beginRace();
    }
  }

  // ---------------------------------------------------------------- race

  void _beginRace() {
    final room = _room;
    if (room == null || _game != null) return;
    _game = GameController(LevelSpec.duel(seed: room.seed))
      ..addListener(_onGameChanged);
    Analytics.capture('duel_started', {
      'mode': 'online',
      'action': _lastAction,
      'arrows_total': _game!.total,
    });
    _countdown = 3;
    _claimed = false;
    _won = false;
    _reward = null;
    _elapsedMs = 0;
    _finalMs = 0;
    _lastSentCleared = -1;
    _lastSentHearts = -1;

    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        _countdown--;
        if (_countdown <= 0) {
          timer.cancel();
          _startClock();
          _flush = Timer.periodic(
            const Duration(milliseconds: 450),
            (_) => _flushProgress(),
          );
        }
      });
    });
    setState(() {});
  }

  void _startClock() {
    if (_clock != null) return;
    if (!_watch.isRunning) _watch.start();
    _clock = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      setState(() => _elapsedMs = _watch.elapsedMilliseconds);
    });
  }

  void _onGameChanged() {
    final game = _game;
    if (game == null) return;
    if (game.status == GameStatus.won && !_claimed) {
      _claimed = true;
      _watch.stop();
      _finalMs = _watch.elapsedMilliseconds;
      _clock?.cancel();
      _clock = null;
      _flushProgress();
      final room = _room;
      if (room != null) {
        unawaited(_transport.finish(room.id, timeMs: _finalMs));
      }
      FeedbackService.win();
      SoundService.play(Sfx.win);
      setState(() {});
      return;
    }
    if (game.status == GameStatus.lost && !_claimed) {
      _claimed = true;
      _stopRaceTimers();
      final room = _room;
      if (room != null) unawaited(_transport.resign(room.id));
      SoundService.play(Sfx.bump);
      setState(() {});
      return;
    }
    setState(() {});
  }

  void _flushProgress() {
    final game = _game;
    final room = _room;
    if (game == null || room == null) return;
    final cleared = game.total - game.remaining;
    if (cleared == _lastSentCleared && game.lives == _lastSentHearts) return;
    _lastSentCleared = cleared;
    _lastSentHearts = game.lives;
    unawaited(
      _transport.reportProgress(room.id, cleared: cleared, hearts: game.lives),
    );
  }

  /// The server said the room is over: work out which side won and pay out.
  Future<void> _settle(DuelRoom room) async {
    if (_phase == _Phase.done) return;
    _stopRaceTimers();
    _sub?.cancel();
    _sub = null;
    final won = room.winnerId != null && room.winnerId == _myId;
    _won = won;
    _finalMs = _finalMs > 0
        ? _finalMs
        : (_watch.elapsedMilliseconds > 0 ? _watch.elapsedMilliseconds : 0);
    if (!mounted) return;
    setState(() => _phase = _Phase.done);
    if (won) {
      FeedbackService.win();
      SoundService.play(Sfx.win);
    }
    final reward = await _state.recordOnlineDuel(won: won, timeMs: _finalMs);
    if (!mounted) return;
    setState(() => _reward = reward);
  }

  Future<void> _leaveMatch() async {
    final room = _room;
    if (room != null && room.isPlaying) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Leave the race?'),
          content: const Text(
            'Your opponent takes the win. This counts as a loss.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Stay'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text(
                'Leave',
                style: TextStyle(color: AppColors.accent),
              ),
            ),
          ],
        ),
      );
      if (leave != true) return;
      Analytics.capture('duel_abandoned', {'mode': 'online'});
      await _transport.resign(room.id);
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  void _resetToMenu() {
    _stopRaceTimers();
    _sub?.cancel();
    _sub = null;
    _game
      ?..removeListener(_onGameChanged)
      ..dispose();
    _game = null;
    setState(() {
      _phase = _Phase.menu;
      _room = null;
      _error = null;
      _reward = null;
      _claimed = false;
      _countdown = 3;
    });
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: AnimatedBuilder(
              animation: _state,
              builder: (context, _) => switch (_phase) {
                _Phase.menu => _buildMenu(),
                _Phase.searching => _buildSearching(),
                _Phase.waiting => _buildWaiting(),
                _Phase.error => _buildError(),
                _Phase.done => _buildResult(),
                _Phase.racing => _buildRace(),
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _header({String chip = 'ONLINE', VoidCallback? onBack}) {
    return Row(
      children: [
        CircleIconButton(
          icon: Icons.chevron_left_rounded,
          onTap: onBack ?? _leaveMatch,
        ),
        const Spacer(),
        Text(chip, style: kLabelStyle.copyWith(fontSize: 9)),
        const SizedBox(width: 10),
        CoinPill(coins: _state.coins),
      ],
    );
  }

  Widget _buildMenu() {
    final available = _transport.available;
    return Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header(onBack: () => Navigator.of(context).pop()),
            const SizedBox(height: 20),
            const Text('DUEL', style: kLabelStyle),
            const SizedBox(height: 6),
            const Text('Two boards.\nOne winner.', style: kTitleStyle),
            const SizedBox(height: 10),
            const Text(
              'Both players get the same board at the same moment. Clear every '
              'arrow first to win. A blocked tap costs a heart.',
              style: TextStyle(
                fontSize: 14,
                height: 1.45,
                color: AppColors.inkSoft,
              ),
            ),
            const SizedBox(height: 22),
            if (!available) const _OnlineUnavailableNotice(),
            if (!available) const SizedBox(height: 12),
            _ModeCard(
              icon: Icons.bolt_rounded,
              label: 'QUICK MATCH',
              title: 'Find an opponent',
              detail: 'Paired with the next player in the queue.',
              accent: AppColors.accent,
              enabled: available,
              onTap: _quickMatch,
            ),
            const SizedBox(height: 10),
            _ModeCard(
              icon: Icons.tag_rounded,
              label: 'FRIEND ROOM',
              title: 'Create a room',
              detail: 'You get a six-digit code to share.',
              accent: AppColors.success,
              enabled: available,
              onTap: _createRoom,
            ),
            const SizedBox(height: 10),
            _ModeCard(
              icon: Icons.keyboard_rounded,
              label: 'JOIN A FRIEND',
              title: 'Enter a code',
              detail: 'Type the six digits your friend sent you.',
              accent: AppColors.inkSoft,
              enabled: available,
              onTap: _askForCode,
            ),
            const SizedBox(height: 16),
            _RecordStrip(
              wins: _state.onlineWins,
              losses: _state.onlineLosses,
              bestMs: _state.bestOnlineMs,
            ),
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const DuelScreen()),
              ),
              icon: const Icon(Icons.smart_toy_outlined, size: 18),
              label: const Text('Practice against the bot instead'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearching() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
      child: Column(
        children: [
          _header(),
          const Spacer(),
          const SizedBox(
            width: 42,
            height: 42,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
          const SizedBox(height: 20),
          const Text(
            'Finding an opponent…',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Usually a few seconds. Leave and come back if nobody is online.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppColors.muted, height: 1.4),
          ),
          const Spacer(),
          ActionButton(
            icon: Icons.close_rounded,
            label: 'Cancel',
            onTap: _cancelLobby,
          ),
        ],
      ),
    );
  }

  Future<void> _cancelLobby() async {
    final room = _room;
    if (room != null && room.isPlaying) {
      await _transport.resign(room.id);
    }
    _resetToMenu();
  }

  Widget _buildWaiting() {
    final code = _room?.code ?? '······';
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
      child: Column(
        children: [
          _header(onBack: _cancelLobby),
          const Spacer(),
          const Text('FRIEND ROOM', style: kLabelStyle),
          const SizedBox(height: 10),
          const Text(
            'Share this code',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
            decoration: BoxDecoration(
              color: AppColors.ink,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Text(
              code,
              style: const TextStyle(
                color: AppColors.paper,
                fontSize: 40,
                fontWeight: FontWeight.w800,
                letterSpacing: 10,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'They tap “Join a friend” and type these digits.',
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: () => _copyCode(code),
            icon: const Icon(Icons.copy_rounded, size: 17),
            label: const Text('Copy code'),
          ),
          const Spacer(),
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
          const SizedBox(height: 10),
          const Text(
            'Waiting for a player…',
            style: TextStyle(fontSize: 12.5, color: AppColors.muted),
          ),
          const Spacer(),
          ActionButton(
            icon: Icons.close_rounded,
            label: 'Close room',
            onTap: _cancelLobby,
          ),
        ],
      ),
    );
  }

  void _copyCode(String code) {
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Code $code copied'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _buildError() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
      child: Column(
        children: [
          _header(onBack: _resetToMenu),
          const Spacer(),
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: AppColors.accentSoft,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.wifi_off_rounded,
              color: AppColors.accent,
              size: 26,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Online is not reachable',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _error ?? 'Something went wrong.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.inkSoft,
              height: 1.45,
            ),
          ),
          const Spacer(),
          ActionButton(
            icon: Icons.refresh_rounded,
            label: 'Try again',
            filled: true,
            onTap: _resetToMenu,
          ),
        ],
      ),
    );
  }

  Widget _buildRace() {
    final game = _game;
    final room = _room;
    if (game == null || room == null) return const SizedBox.shrink();
    final myCleared = game.total - game.remaining;
    final theirCleared = room.clearedBy(room.opponentOf(_myId ?? '') ?? '');
    final theirHearts = room.heartsOf(room.opponentOf(_myId ?? '') ?? '');
    final started = _countdown <= 0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        children: [
          _header(onBack: _leaveMatch),
          const SizedBox(height: 12),
          _VersusCard(
            myCleared: myCleared,
            theirCleared: theirCleared,
            total: game.total,
            myHearts: game.lives,
            theirHearts: theirHearts,
            clock: _clockLabel(_elapsedMs),
          ),
          Expanded(
            child: Center(
              child: Stack(
                children: [
                  BoardView(
                    game: game,
                    onBlocked: () {},
                    interactive: started && game.status == GameStatus.playing,
                  ),
                  if (!started)
                    Positioned.fill(
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.paper.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$_countdown',
                          style: const TextStyle(
                            fontSize: 66,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -2,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            game.status == GameStatus.lost
                ? 'Out of hearts. Waiting for the result…'
                : started
                ? 'First to clear ${game.total} arrows wins.'
                : 'Get ready…',
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ],
      ),
    );
  }

  Widget _buildResult() {
    final room = _room;
    final game = _game;
    final cleared = game == null ? 0 : game.total - game.remaining;
    final total = game?.total ?? 0;
    final theirCleared = room == null
        ? 0
        : room.clearedBy(room.opponentOf(_myId ?? '') ?? '');

    return Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(onBack: () => Navigator.of(context).pop()),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: AppColors.line),
              ),
              child: Column(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: _won
                          ? AppColors.gold.withValues(alpha: 0.16)
                          : AppColors.paperDeep,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(
                      _won ? Icons.emoji_events_rounded : Icons.flag_outlined,
                      color: _won ? AppColors.gold : AppColors.inkSoft,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    _won ? 'You win the race' : 'Opponent got there first',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _won
                        ? 'Board cleared before your opponent.'
                        : 'Same board again next time. Your move count is on the '
                              'right track.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.inkSoft,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      StatColumn(value: '$cleared/$total', label: 'YOU'),
                      StatColumn(value: '$theirCleared/$total', label: 'THEM'),
                      StatColumn(value: _clockLabel(_finalMs), label: 'TIME'),
                      if (_won)
                        StatColumn(
                          value: '+${_reward?.coins ?? 0}',
                          label: 'COINS',
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  ActionButton(
                    icon: Icons.bolt_rounded,
                    label: 'New match',
                    filled: true,
                    onTap: _resetToMenu,
                  ),
                  const SizedBox(height: 8),
                  ActionButton(
                    icon: Icons.home_outlined,
                    label: 'Back home',
                    onTap: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _askForCode() async {
    final controller = TextEditingController();
    // A quick double tap must not pop the dialog and then the screen behind it.
    var submitted = false;
    final code = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Join a friend'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          maxLength: 6,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: '123456',
            counterText: '',
          ),
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: 8,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              if (submitted) return;
              submitted = true;
              Navigator.of(context).pop(controller.text.trim());
            },
            child: const Text('Join'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (code == null || code.length != 6) return;
    await _joinRoom(code);
  }

  String _clockLabel(int ms) {
    final total = ms ~/ 1000;
    final minutes = (total ~/ 60).toString().padLeft(2, '0');
    final seconds = (total % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.icon,
    required this.label,
    required this.title,
    required this.detail,
    required this.accent,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final String title;
  final String detail;
  final Color accent;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: accent, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: kLabelStyle.copyWith(
                          fontSize: 8.5,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        detail,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  enabled ? Icons.chevron_right_rounded : Icons.lock_rounded,
                  color: AppColors.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OnlineUnavailableNotice extends StatelessWidget {
  const _OnlineUnavailableNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.accentSoft,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            color: AppColors.accent,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              OnlineConfig.missingHint,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.45,
                color: AppColors.inkSoft,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VersusCard extends StatelessWidget {
  const _VersusCard({
    required this.myCleared,
    required this.theirCleared,
    required this.total,
    required this.myHearts,
    required this.theirHearts,
    required this.clock,
  });

  final int myCleared;
  final int theirCleared;
  final int total;
  final int myHearts;
  final int theirHearts;
  final String clock;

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
              name: 'You',
              cleared: myCleared,
              total: total,
              color: AppColors.accent,
              hearts: myHearts,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              clock,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppColors.muted,
                letterSpacing: 0.4,
              ),
            ),
          ),
          Expanded(
            child: _Racer(
              name: 'Them',
              cleared: theirCleared,
              total: total,
              color: AppColors.inkSoft,
              hearts: theirHearts,
            ),
          ),
        ],
      ),
    );
  }
}

class _Racer extends StatelessWidget {
  const _Racer({
    required this.name,
    required this.cleared,
    required this.total,
    required this.color,
    required this.hearts,
  });

  final String name;
  final int cleared;
  final int total;
  final Color color;
  final int hearts;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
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
        ProgressTrack(
          value: total == 0 ? 0 : cleared / total,
          color: color,
          height: 7,
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 0; i < 3; i++)
              Icon(
                i < hearts
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                size: 11,
                color: i < hearts ? color : AppColors.line,
              ),
          ],
        ),
      ],
    );
  }
}

class _RecordStrip extends StatelessWidget {
  const _RecordStrip({
    required this.wins,
    required this.losses,
    required this.bestMs,
  });

  final int wins;
  final int losses;
  final int bestMs;

  @override
  Widget build(BuildContext context) {
    final best = bestMs <= 0
        ? '—'
        : '${(bestMs ~/ 60000).toString().padLeft(2, '0')}:'
              '${((bestMs ~/ 1000) % 60).toString().padLeft(2, '0')}';
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: StatColumn(value: '$wins', label: 'WINS'),
          ),
          Container(width: 1, height: 26, color: AppColors.line),
          Expanded(
            child: StatColumn(value: '$losses', label: 'LOSSES'),
          ),
          Container(width: 1, height: 26, color: AppColors.line),
          Expanded(
            child: StatColumn(value: best, label: 'BEST'),
          ),
        ],
      ),
    );
  }
}
