import 'package:flutter/material.dart';

import '../game/cast.dart';
import '../game/levels.dart';
import '../services/analytics.dart';
import '../services/app_state.dart';
import '../services/feedback_service.dart';
import '../services/notification_service.dart';
import '../services/sound_service.dart';
import '../ui/controls.dart';
import '../ui/daily_reward_card.dart';
import '../ui/mascots.dart';
import '../ui/missions_card.dart';
import '../ui/shape_preview.dart';
import '../ui/theme.dart';
import '../ui/tutorial_sheet.dart';
import '../ui/world_medallion.dart';
import 'cast_screen.dart';
import 'daily_screen.dart';
import 'duel_hub_screen.dart';
import 'game_screen.dart';
import 'world_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _loading = true;
  bool _tutorialScheduled = false;

  AppState get _state => AppState.instance;

  @override
  void initState() {
    super.initState();
    Analytics.screen('home');
    _load();
  }

  Future<void> _load() async {
    await _state.load();
    if (!mounted) return;
    setState(() => _loading = false);
    if (!_state.tutorialSeen && !_tutorialScheduled) {
      _tutorialScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_state.tutorialSeen) _showHelp(source: 'auto');
      });
    }
  }

  Future<void> _collectReward() async {
    final reward = await _state.claimDailyReward();
    if (reward == null || !mounted) return;
    FeedbackService.win();
    SoundService.play(Sfx.coin);
    final parts = <String>[];
    if (reward.coins > 0) parts.add('+${reward.coins} coins');
    if (reward.hints > 0) {
      parts.add(reward.hints == 1 ? '+1 hint' : '+${reward.hints} hints');
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Day ${_state.rewardDay} collected · ${parts.join('  ')}',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  int _clearedInWorld(LevelSpec spec) {
    final first = spec.worldInfo.index * LevelSpec.levelsPerWorld;
    var count = 0;
    for (var i = 1; i <= LevelSpec.levelsPerWorld; i++) {
      if (_state.isCleared(first + i)) count++;
    }
    return count;
  }

  Future<void> _openGame(LevelSpec spec) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GameScreen(spec: spec, source: 'home'),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: _loading
                ? const Center(
                    child: SizedBox(
                      width: 26,
                      height: 26,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    ),
                  )
                : AnimatedBuilder(
                    animation: _state,
                    builder: (context, _) {
                      final next = LevelSpec.forLevel(_state.nextLevel);
                      final allCleared = _state.isCleared(
                        LevelSpec.totalLevels,
                      );
                      return CustomScrollView(
                        slivers: [
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
                            sliver: SliverToBoxAdapter(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const _BrandMark(),
                                      const SizedBox(width: 10),
                                      const Text(
                                        'ARROW GIRLS',
                                        style: kLabelStyle,
                                      ),
                                      const Spacer(),
                                      CoinPill(
                                        coins: _state.coins,
                                        onTap: _showCoinInfo,
                                      ),
                                      const SizedBox(width: 8),
                                      CircleIconButton(
                                        icon: Icons.settings_outlined,
                                        onTap: _showSettings,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 18),
                                  _PlayHero(
                                    spec: next,
                                    clearedInWorld: _clearedInWorld(next),
                                    worldSize: LevelSpec.levelsPerWorld,
                                    allCleared: allCleared,
                                    onTap: () => _openGame(next),
                                  ),
                                  if (!_state.tutorialSeen ||
                                      _state.clearedLevels < 5) ...[
                                    const SizedBox(height: 10),
                                    const Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Icon(
                                          Icons.lightbulb_outline_rounded,
                                          size: 14,
                                          color: AppColors.muted,
                                        ),
                                        SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            'Tap an arrow whose path to the '
                                            'edge is open. Blocked taps cost '
                                            'a heart.',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              height: 1.35,
                                              color: AppColors.muted,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                  const SizedBox(height: 16),
                                  DailyRewardCard(
                                    day: _state.nextRewardDay,
                                    claimed: _state.rewardClaimedToday,
                                    coins: _state.rewardCoins,
                                    hints: _state.rewardHints,
                                    onCollect: _collectReward,
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _MiniCard(
                                          icon: Icons.calendar_today_rounded,
                                          label: 'Daily',
                                          title: _state.dailyDoneToday
                                              ? 'Done today'
                                              : 'Play today',
                                          subtitle: _state.streak > 0
                                              ? '${_state.streak}-day streak'
                                              : '+20 coins and a hint',
                                          accent: AppColors.accent,
                                          done: _state.dailyDoneToday,
                                          onTap: _openDaily,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: _MiniCard(
                                          icon:
                                              Icons.sports_martial_arts_rounded,
                                          label: 'Duel',
                                          title: 'Race a rival',
                                          subtitle:
                                              _state.onlineWins +
                                                      _state.onlineLosses >
                                                  0
                                              ? '${_state.onlineWins} W · '
                                                    '${_state.onlineLosses} L online'
                                              : _state.duelWins > 0
                                              ? '${_state.duelWins} bot wins'
                                              : 'Online or vs a bot',
                                          accent: AppColors.success,
                                          done: false,
                                          onTap: _openDuel,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  MissionsCard(
                                    state: _state,
                                    onClaimed: () => setState(() {}),
                                  ),
                                  const SizedBox(height: 12),
                                  _CastStrip(state: _state, onTap: _openCast),
                                  const SizedBox(height: 12),
                                  _StatsStrip(
                                    cleared: _state.clearedLevels,
                                    stars: _state.totalStars,
                                    crowns: _state.crowns,
                                  ),
                                  const SizedBox(height: 28),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      const Text('WORLDS', style: kLabelStyle),
                                      const SizedBox(width: 10),
                                      Text(
                                        '${_state.clearedLevels} of '
                                        '${LevelSpec.totalLevels} levels',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                ],
                              ),
                            ),
                          ),
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(24, 0, 24, 34),
                            sliver: SliverList.builder(
                              itemCount: LevelSpec.worlds.length,
                              itemBuilder: (context, index) {
                                final world = LevelSpec.worlds[index];
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _WorldCard(
                                    world: world,
                                    unlocked: _state.isWorldUnlocked(index),
                                    cleared: _state.clearedInWorld(index),
                                    stars: _state.starsInWorld(index),
                                    onTap: () => _openWorld(index),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }

  Future<void> _openWorld(int index) async {
    final state = _state;
    if (!state.isWorldUnlocked(index)) {
      final previous = LevelSpec.worlds[index - 1];
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Clear ${previous.name} to unlock ${LevelSpec.worlds[index].name}.',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => WorldScreen(world: index)));
    if (mounted) setState(() {});
  }

  Future<void> _openDaily() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const DailyScreen()));
    if (mounted) setState(() {});
  }

  Future<void> _openDuel() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const DuelHubScreen()));
    if (mounted) setState(() {});
  }

  Future<void> _openCast() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const CastScreen()));
    if (mounted) setState(() {});
  }

  void _showCoinInfo() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.82,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (context) => _CoinSheet(coins: _state.coins),
    );
  }

  void _showHelp({String source = 'auto'}) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (context) => TutorialSheet(
        source: source,
        onClose: () => Navigator.of(context).pop(),
      ),
    ).then((_) => _state.markTutorialSeen());
  }

  void _showRules() {
    Analytics.capture('rules_opened');
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (context) => const _HelpSheet(),
    );
  }

  void _showSettings() {
    Analytics.capture('settings_opened');
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (context) => _SettingsSheet(
        onHowToPlay: () => _showHelp(source: 'settings'),
        onRules: _showRules,
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(11),
      ),
      child: const Center(
        child: Icon(Icons.north_east_rounded, color: AppColors.paper, size: 18),
      ),
    );
  }
}

class _PlayHero extends StatelessWidget {
  const _PlayHero({
    required this.spec,
    required this.clearedInWorld,
    required this.worldSize,
    required this.allCleared,
    required this.onTap,
  });

  final LevelSpec spec;
  final int clearedInWorld;
  final int worldSize;
  final bool allCleared;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final world = spec.worldInfo;
    final progress = worldSize == 0
        ? 0.0
        : (clearedInWorld / worldSize).clamp(0.0, 1.0);
    final loading = !allCleared && spec.number == 1 && clearedInWorld == 0;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(28),
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2B3757), AppColors.ink],
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.22),
              blurRadius: 26,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(28),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Stack(
              children: [
                Positioned(
                  right: -18,
                  top: -26,
                  child: Transform.rotate(
                    angle: 0.5,
                    child: Icon(
                      Icons.north_east_rounded,
                      size: 128,
                      color: Colors.white.withValues(alpha: 0.05),
                    ),
                  ),
                ),
                Positioned(
                  left: -24,
                  bottom: -40,
                  child: Transform.rotate(
                    angle: -0.35,
                    child: Icon(
                      Icons.north_east_rounded,
                      size: 110,
                      color: Colors.white.withValues(alpha: 0.035),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 18, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: world.accent,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        'WORLD ${world.index + 1} · '
                                        '${world.name.toUpperCase()}',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: AppColors.paper.withValues(
                                            alpha: 0.58,
                                          ),
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 1.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  allCleared
                                      ? 'All 1,000 cleared'
                                      : 'Level ${spec.number}',
                                  style: const TextStyle(
                                    color: AppColors.paper,
                                    fontSize: 34,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -1.1,
                                    height: 1.05,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    _HeroChip(
                                      icon: Icons.grid_view_rounded,
                                      label: '${spec.size} × ${spec.size}',
                                    ),
                                    _HeroChip(
                                      icon: Icons.favorite_rounded,
                                      label: '${spec.lives}',
                                      tint: AppColors.accent,
                                    ),
                                    if (loading)
                                      const _HeroChip(
                                        icon: Icons.play_arrow_rounded,
                                        label: 'START',
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              color: world.accent,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.18),
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: world.accent.withValues(alpha: 0.45),
                                  blurRadius: 18,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 40,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: Stack(
                                children: [
                                  Container(
                                    height: 7,
                                    color: Colors.white.withValues(alpha: 0.12),
                                  ),
                                  FractionallySizedBox(
                                    widthFactor: progress,
                                    child: Container(
                                      height: 7,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            world.accent,
                                            AppColors.gold,
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '$clearedInWorld / $worldSize',
                            style: TextStyle(
                              color: AppColors.paper.withValues(alpha: 0.7),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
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

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.icon, required this.label, this.tint});

  final IconData icon;
  final String label;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 12,
            color: tint ?? Colors.white.withValues(alpha: 0.72),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Colors.white.withValues(alpha: 0.82),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniCard extends StatelessWidget {
  const _MiniCard({
    required this.icon,
    required this.label,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.done,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String title;
  final String subtitle;
  final Color accent;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: accent, size: 17),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label.toUpperCase(),
                    style: kLabelStyle.copyWith(fontSize: 9),
                  ),
                  const Spacer(),
                  if (done)
                    const Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.success,
                      size: 17,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsStrip extends StatelessWidget {
  const _StatsStrip({
    required this.cleared,
    required this.stars,
    required this.crowns,
  });

  final int cleared;
  final int stars;
  final int crowns;

  @override
  Widget build(BuildContext context) {
    final progress = (cleared / LevelSpec.totalLevels).clamp(0.0, 1.0);
    final percent = (progress * 100).round();

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  icon: Icons.flag_rounded,
                  value: '$cleared',
                  label: 'OF ${LevelSpec.totalLevels}',
                  tint: AppColors.success,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatTile(
                  icon: Icons.star_rounded,
                  value: '$stars',
                  label: 'STARS',
                  tint: AppColors.gold,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _StatTile(
                  icon: Icons.workspace_premium_rounded,
                  value: '$crowns',
                  label: 'CROWNS',
                  tint: AppColors.accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Stack(
                    children: [
                      Container(height: 10, color: AppColors.paperDeep),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: progress),
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.easeOutCubic,
                        builder: (context, value, _) => FractionallySizedBox(
                          widthFactor: value,
                          child: Container(
                            height: 10,
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [AppColors.success, AppColors.gold],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$percent%',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppColors.inkSoft,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.tint,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tint.withValues(alpha: 0.22)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: tint),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 1),
          Text(label, style: kLabelStyle.copyWith(fontSize: 8.5)),
        ],
      ),
    );
  }
}

class _WorldCard extends StatelessWidget {
  const _WorldCard({
    required this.world,
    required this.unlocked,
    required this.cleared,
    required this.stars,
    required this.onTap,
  });

  final World world;
  final bool unlocked;
  final int cleared;
  final int stars;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = unlocked ? world.accent : AppColors.muted;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            children: [
              ShapePreview(
                shape: world.shape,
                size: 48,
                color: accent,
                background: accent.withValues(alpha: 0.10),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'WORLD ${world.index + 1}',
                          style: kLabelStyle.copyWith(
                            fontSize: 9,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (!unlocked)
                          const Icon(
                            Icons.lock_rounded,
                            size: 12,
                            color: AppColors.muted,
                          ),
                        const Spacer(),
                        _CountChip(
                          cleared: cleared,
                          total: LevelSpec.levelsPerWorld,
                          accent: accent,
                          unlocked: unlocked,
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      world.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: unlocked ? AppColors.ink : AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ProgressTrack(value: cleared / 100, color: accent),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            unlocked ? world.tagline : 'Locked',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.star_rounded,
                          size: 13,
                          color: unlocked ? AppColors.gold : AppColors.muted,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '$stars',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              WorldMedallion(
                world: world,
                cleared: cleared,
                unlocked: unlocked,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({
    required this.cleared,
    required this.total,
    required this.accent,
    required this.unlocked,
  });

  final int cleared;
  final int total;
  final Color accent;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    final done = cleared >= total;
    final fg = !unlocked
        ? AppColors.muted
        : done
        ? AppColors.success
        : accent;
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 3, 7, 3),
      decoration: BoxDecoration(
        color: fg.withValues(alpha: unlocked ? 0.12 : 0.06),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            done ? Icons.verified_rounded : Icons.flag_rounded,
            size: 11,
            color: fg,
          ),
          const SizedBox(width: 3),
          Text(
            '$cleared/$total',
            style: TextStyle(
              fontSize: 10.5,
              height: 1.2,
              fontWeight: FontWeight.w800,
              color: fg,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsSheet extends StatelessWidget {
  const _SettingsSheet({required this.onHowToPlay, required this.onRules});

  final VoidCallback onHowToPlay;
  final VoidCallback onRules;

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;
    return SafeArea(
      child: AnimatedBuilder(
        animation: state,
        builder: (context, _) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Settings',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 10),
              _SettingSwitch(
                icon: Icons.volume_up_outlined,
                title: 'Sound effects',
                value: state.soundOn,
                onChanged: state.setSound,
              ),
              _SettingSwitch(
                icon: Icons.music_note_outlined,
                title: 'Music',
                subtitle: 'Soft ambient loop',
                value: state.musicOn,
                onChanged: (on) async {
                  await state.setMusic(on);
                  await SoundService.syncMusic();
                },
              ),
              _SettingSwitch(
                icon: Icons.vibration_rounded,
                title: 'Haptics',
                value: state.hapticsOn,
                onChanged: state.setHaptics,
              ),
              _SettingSwitch(
                icon: Icons.notifications_none_rounded,
                title: 'Daily reminder',
                subtitle: 'One reminder a day at 19:00',
                value: state.remindersOn,
                onChanged: (on) => _toggleReminders(context, on),
              ),
              _SettingSwitch(
                icon: Icons.insights_outlined,
                title: 'Usage analytics',
                subtitle: 'Anonymous level and error reports',
                value: state.analyticsOn,
                onChanged: state.setAnalytics,
              ),
              const Divider(height: 26, color: AppColors.line),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.menu_book_outlined),
                title: const Text('How to play'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.of(context).pop();
                  onHowToPlay();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.list_alt_rounded),
                title: const Text('Full rules'),
                subtitle: const Text('Stars, coins, dailies and duels'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.of(context).pop();
                  onRules();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.restart_alt_rounded,
                  color: AppColors.accent,
                ),
                title: const Text(
                  'Reset progress',
                  style: TextStyle(color: AppColors.accent),
                ),
                onTap: () => _confirmReset(context),
              ),
              const SizedBox(height: 8),
              const Text(
                'No account needed. Progress is saved on this device. '
                'Anonymous usage stats help us tune the levels.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.45,
                  color: AppColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleReminders(BuildContext context, bool on) async {
    final state = AppState.instance;
    if (on) {
      final granted = await NotificationService.instance.enableDaily();
      if (!granted) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Notifications are blocked for this app. Allow them in the '
                'system settings, then try again.',
              ),
            ),
          );
        }
        return;
      }
      await state.setReminders(true);
    } else {
      await NotificationService.instance.disable();
      await state.setReminders(false);
    }
  }

  Future<void> _confirmReset(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Reset all progress?'),
        content: const Text(
          'Levels, stars, crowns, coins and the daily streak will be cleared. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(
              'Reset',
              style: TextStyle(color: AppColors.accent),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await AppState.instance.resetProgress();
    if (context.mounted) Navigator.of(context).pop();
  }
}

class _SettingSwitch extends StatelessWidget {
  const _SettingSwitch({
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: AppColors.inkSoft),
      title: Text(title),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
            ),
      trailing: Switch(
        value: value,
        activeThumbColor: AppColors.accent,
        onChanged: onChanged,
      ),
    );
  }
}

class _CoinSheet extends StatelessWidget {
  const _CoinSheet({required this.coins});

  final int coins;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.gold.withValues(alpha: 0.35),
                    ),
                  ),
                  child: const Icon(
                    Icons.monetization_on_rounded,
                    color: AppColors.gold,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$coins coins',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const Text(
                      'Earn them, spend them on hints and hearts',
                      style: TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            const _CoinRow(
              icon: Icons.flag_rounded,
              tint: AppColors.success,
              title: 'Clear a level',
              detail: '5 per clear, 5 per star, 10 for a new crown',
              amount: '+5',
            ),
            const _CoinRow(
              icon: Icons.calendar_today_rounded,
              tint: AppColors.accent,
              title: 'Finish the daily',
              detail: 'Plus a bonus hint for your wallet',
              amount: '+20',
            ),
            const _CoinRow(
              icon: Icons.bolt_rounded,
              tint: AppColors.gold,
              title: 'Win a duel',
              detail: 'Online or against the bot',
              amount: '+30',
            ),
            const _CoinRow(
              icon: Icons.lightbulb_rounded,
              tint: AppColors.inkSoft,
              title: 'Buy a hint',
              detail: 'Or use a hint from your wallet',
              amount: '\u221240',
              spend: true,
            ),
            const _CoinRow(
              icon: Icons.favorite_rounded,
              tint: AppColors.accent,
              title: 'Extra heart',
              detail: 'Once per attempt, when you run out',
              amount: '\u221240',
              spend: true,
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 14,
                  color: AppColors.muted,
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'Replaying a cleared level pays no coins, so the economy '
                    'stays honest.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CoinRow extends StatelessWidget {
  const _CoinRow({
    required this.icon,
    required this.tint,
    required this.title,
    required this.detail,
    required this.amount,
    this.spend = false,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String detail;
  final String amount;
  final bool spend;

  @override
  Widget build(BuildContext context) {
    final chipColor = spend ? AppColors.inkSoft : AppColors.success;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.paper.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: tint),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.muted,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: chipColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.monetization_on_rounded, size: 13, color: chipColor),
                const SizedBox(width: 3),
                Text(
                  amount,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: chipColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HelpSheet extends StatelessWidget {
  const _HelpSheet();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'How to play',
              style: TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: 16),
            const _Rule(
              number: '1',
              text:
                  'Every arrow can leave the board, but only if nothing '
                  'blocks its way to the edge.',
            ),
            const _Rule(
              number: '2',
              text:
                  'Tap a clear arrow and it flies. Tap a blocked one and you '
                  'lose a heart. Three blocked taps end the attempt.',
            ),
            const _Rule(
              number: '3',
              text:
                  'Clear every arrow to finish. Fewer mistakes earn more '
                  'stars. A hint points to a safe arrow.',
            ),
            const SizedBox(height: 4),
            const _HelpBlock(
              title: 'Stars and crowns',
              body:
                  'No blocked taps gives 3 stars, one gives 2, more gives 1. '
                  'Clear a level on the first attempt with no blocked taps '
                  'for a golden crown.',
            ),
            const _HelpBlock(
              title: 'Coins',
              body:
                  'Levels pay 5 coins plus 5 per star, and 10 extra for a new '
                  'crown. The daily pays 20 and a bonus hint. A duel win pays '
                  '30. Hints and extra hearts cost 40.',
            ),
            const _HelpBlock(
              title: 'Daily streak',
              body:
                  'One board a day, seeded from the date. Solve consecutive '
                  'days to build a streak; every solved daily adds a hint to '
                  'your wallet.',
            ),
            const _HelpBlock(
              title: 'Duel',
              body:
                  'Race a real player online — quick match, or share a '
                  'six-digit room code with a friend. Both of you get the same '
                  'board and the first to clear it wins 30 coins. Offline, '
                  'practice against a bot instead.',
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ActionButton(
                icon: Icons.check_rounded,
                label: 'Got it',
                filled: true,
                onTap: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HelpBlock extends StatelessWidget {
  const _HelpBlock({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.1,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            body,
            style: const TextStyle(
              fontSize: 13,
              height: 1.45,
              color: AppColors.inkSoft,
            ),
          ),
        ],
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule({required this.number, required this.text});

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Text(
              number,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.accent,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                color: AppColors.inkSoft,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A slim shelf of owned portraits that opens the cast album.
class _CastStrip extends StatelessWidget {
  const _CastStrip({required this.state, required this.onTap});

  final AppState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final owned = Cast.members.where((m) => state.ownsCast(m.id)).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    final shown = owned.take(4).toList();
    final equipped = state.equippedMember;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 74,
                height: 34,
                child: Stack(
                  children: [
                    for (var i = 0; i < shown.length; i++)
                      Positioned(
                        left: i * 20.0,
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.surface,
                              width: 2,
                            ),
                          ),
                          child: ClipOval(
                            child: Image.asset(
                              Mascots.cast(shown[i].portrait),
                              fit: BoxFit.cover,
                              alignment: Alignment.topCenter,
                              filterQuality: FilterQuality.medium,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'The Cast',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      equipped != null
                          ? '${equipped.name} · '
                                '${state.castOwnedCount} of ${Cast.count}'
                          : '${state.castOwnedCount} of ${Cast.count} '
                                'collected',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AppColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
