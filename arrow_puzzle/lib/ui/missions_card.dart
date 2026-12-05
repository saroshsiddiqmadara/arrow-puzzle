import 'package:flutter/material.dart';

import '../game/missions.dart';
import '../services/app_state.dart';
import '../services/feedback_service.dart';
import '../services/sound_service.dart';
import 'controls.dart';
import 'theme.dart';

/// Three rotating goals on the home screen. Claiming one pays coins, which is
/// the faucet that keeps the cast album affordable.
class MissionsCard extends StatelessWidget {
  const MissionsCard({super.key, required this.state, this.onClaimed});

  final AppState state;
  final VoidCallback? onClaimed;

  IconData _icon(MissionKind kind) => switch (kind) {
    MissionKind.clearLevels => Icons.grid_view_rounded,
    MissionKind.earnStars => Icons.star_rounded,
    MissionKind.winDuels => Icons.sports_martial_arts_rounded,
    MissionKind.threeStar => Icons.auto_awesome_rounded,
    MissionKind.daily => Icons.today_rounded,
  };

  Future<void> _claim(int index) async {
    final reward = await state.claimMission(index);
    if (reward == null) return;
    FeedbackService.win();
    SoundService.play(Sfx.coin);
    onClaimed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final missions = state.todayMissions;
    final done = [
      for (var i = 0; i < missions.length; i++)
        state.missionComplete(i) && !state.missionClaimedAt(i),
    ].where((v) => v).length;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  "TODAY'S MISSIONS",
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  softWrap: false,
                  style: kLabelStyle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                done > 0 ? '$done ready' : 'Resets daily',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: done > 0 ? AppColors.success : AppColors.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < missions.length; i++)
            _MissionRow(
              mission: missions[i],
              icon: _icon(missions[i].kind),
              progress: state.missionProgressFor(i),
              claimed: state.missionClaimedAt(i),
              onClaim: () => _claim(i),
            ),
        ],
      ),
    );
  }
}

class _MissionRow extends StatelessWidget {
  const _MissionRow({
    required this.mission,
    required this.icon,
    required this.progress,
    required this.claimed,
    required this.onClaim,
  });

  final Mission mission;
  final IconData icon;
  final int progress;
  final bool claimed;
  final VoidCallback onClaim;

  @override
  Widget build(BuildContext context) {
    final complete = progress >= mission.target;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: complete
                  ? AppColors.success.withValues(alpha: 0.14)
                  : AppColors.paperDeep,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              size: 16,
              color: complete ? AppColors.success : AppColors.inkSoft,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mission.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: ProgressTrack(
                        value: progress / mission.target,
                        height: 5,
                        color: AppColors.success,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$progress/${mission.target}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (claimed)
            const Icon(
              Icons.check_circle_rounded,
              size: 20,
              color: AppColors.success,
            )
          else if (complete)
            GestureDetector(
              onTap: onClaim,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.success,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.monetization_on_rounded,
                      size: 13,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Claim ${mission.reward}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.monetization_on_rounded,
                  size: 13,
                  color: AppColors.gold,
                ),
                const SizedBox(width: 3),
                Text(
                  '${mission.reward}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
