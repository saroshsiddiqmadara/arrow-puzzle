import 'package:flutter/material.dart';

import '../game/levels.dart';
import '../services/analytics.dart';
import '../services/app_state.dart';
import '../ui/controls.dart';
import '../ui/mascots.dart';
import '../ui/theme.dart';
import 'game_screen.dart';

class WorldScreen extends StatefulWidget {
  const WorldScreen({super.key, required this.world});

  final int world;

  @override
  State<WorldScreen> createState() => _WorldScreenState();
}

class _WorldScreenState extends State<WorldScreen> {
  @override
  void initState() {
    super.initState();
    final info =
        LevelSpec.worlds[widget.world.clamp(0, LevelSpec.worldCount - 1)];
    Analytics.screen('world', {
      'world': info.index + 1,
      'world_name': info.name,
    });
  }

  @override
  Widget build(BuildContext context) {
    final world = widget.world;
    final info = LevelSpec.worlds[world.clamp(0, LevelSpec.worldCount - 1)];
    final state = AppState.instance;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: AnimatedBuilder(
              animation: state,
              builder: (context, _) {
                final cleared = state.clearedInWorld(world);
                final stars = state.starsInWorld(world);
                final next = state.unlocked.clamp(
                  info.firstLevel,
                  info.lastLevel,
                );
                return CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleIconButton(
                                  icon: Icons.chevron_left_rounded,
                                  onTap: () => Navigator.of(context).pop(),
                                ),
                                const Spacer(),
                                CoinPill(coins: state.coins),
                              ],
                            ),
                            const SizedBox(height: 18),
                            _WorldHero(
                              info: info,
                              cleared: cleared,
                              stars: stars,
                              nextLevel: next,
                              allCleared: cleared == 100,
                              onPlay: () => _open(context, next),
                            ),
                            const SizedBox(height: 22),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text('LEVELS', style: kLabelStyle),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    '$cleared of 100 cleared',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.star_rounded,
                                  size: 14,
                                  color: AppColors.gold,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '$stars / 300',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.muted,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Shaped boards every 10th level.',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.muted,
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
                      sliver: SliverGrid(
                        gridDelegate:
                            const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 68,
                              mainAxisSpacing: 9,
                              crossAxisSpacing: 9,
                              childAspectRatio: 0.96,
                            ),
                        delegate: SliverChildBuilderDelegate((context, index) {
                          final level = info.firstLevel + index;
                          final record = state.recordFor(level);
                          return _LevelTile(
                            level: level,
                            world: info,
                            unlocked: state.isUnlocked(level),
                            current: level == next,
                            stars: record?.stars ?? 0,
                            crown: record?.crown ?? false,
                            shaped: LevelSpec.forLevel(level).isShaped,
                            onTap: () {
                              if (!state.isUnlocked(level)) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Finish level ${level - 1} first.',
                                    ),
                                    duration: const Duration(seconds: 2),
                                  ),
                                );
                                return;
                              }
                              _open(context, level);
                            },
                          );
                        }, childCount: 100),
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

  Future<void> _open(BuildContext context, int level) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            GameScreen(spec: LevelSpec.forLevel(level), source: 'world'),
      ),
    );
  }
}

class _WorldHero extends StatelessWidget {
  const _WorldHero({
    required this.info,
    required this.cleared,
    required this.stars,
    required this.nextLevel,
    required this.allCleared,
    required this.onPlay,
  });

  final World info;
  final int cleared;
  final int stars;
  final int nextLevel;
  final bool allCleared;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: info.accent.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: info.accent.withValues(alpha: 0.22)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: info.accent.withValues(alpha: 0.12),
                  border: Border.all(
                    color: info.accent.withValues(alpha: 0.35),
                    width: 2,
                  ),
                ),
                child: ClipOval(
                  child: Image.asset(
                    Mascots.portrait(info.index),
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      info.numberLabel.toUpperCase(),
                      style: kLabelStyle.copyWith(
                        fontSize: 9,
                        color: info.accent,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      info.name,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      info.tagline,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkSoft,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ProgressTrack(value: cleared / 100, color: info.accent),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.flag_rounded, size: 14, color: info.accent),
              const SizedBox(width: 5),
              Text(
                '$cleared / 100',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.inkSoft,
                ),
              ),
              const SizedBox(width: 14),
              const Icon(Icons.star_rounded, size: 14, color: AppColors.gold),
              const SizedBox(width: 5),
              Text(
                '$stars / 300',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.inkSoft,
                ),
              ),
              Expanded(
                child: Text(
                  '${info.shape.label} milestone',
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.muted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ActionButton(
              icon: allCleared
                  ? Icons.replay_rounded
                  : Icons.play_arrow_rounded,
              label: allCleared
                  ? 'Replay level 100'
                  : 'Continue at level $nextLevel',
              filled: true,
              accent: info.accent,
              onTap: onPlay,
            ),
          ),
        ],
      ),
    );
  }
}

class _LevelTile extends StatelessWidget {
  const _LevelTile({
    required this.level,
    required this.world,
    required this.unlocked,
    required this.current,
    required this.stars,
    required this.crown,
    required this.shaped,
    required this.onTap,
  });

  final int level;
  final World world;
  final bool unlocked;
  final bool current;
  final int stars;
  final bool crown;
  final bool shaped;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final number = level - world.firstLevel + 1;
    final bg = current
        ? world.accent
        : !unlocked
        ? AppColors.paperDeep
        : shaped
        ? world.accent.withValues(alpha: 0.10)
        : AppColors.surface;
    final border = current
        ? world.accent
        : shaped && unlocked
        ? world.accent.withValues(alpha: 0.35)
        : unlocked
        ? AppColors.line
        : Colors.transparent;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border),
          ),
          child: Stack(
            children: [
              Center(
                child: unlocked
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$number',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: current ? Colors.white : AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var i = 0; i < 3; i++)
                                Icon(
                                  i < stars
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  size: 8,
                                  color: i < stars
                                      ? (current
                                            ? Colors.white.withValues(
                                                alpha: 0.9,
                                              )
                                            : AppColors.gold)
                                      : (current
                                            ? Colors.white.withValues(
                                                alpha: 0.35,
                                              )
                                            : AppColors.line),
                                ),
                            ],
                          ),
                        ],
                      )
                    : const Icon(
                        Icons.lock_rounded,
                        size: 13,
                        color: AppColors.muted,
                      ),
              ),
              if (crown && unlocked)
                const Positioned(
                  top: 3,
                  right: 3,
                  child: Icon(
                    Icons.workspace_premium_rounded,
                    size: 11,
                    color: AppColors.gold,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
