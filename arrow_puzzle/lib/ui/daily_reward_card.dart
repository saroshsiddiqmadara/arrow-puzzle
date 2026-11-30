import 'package:flutter/material.dart';

import '../services/app_state.dart';
import 'theme.dart';

/// The seven-day login ladder: what today pays and where you are in the cycle.
class DailyRewardCard extends StatelessWidget {
  const DailyRewardCard({
    super.key,
    required this.day,
    required this.claimed,
    required this.coins,
    required this.hints,
    required this.onCollect,
  });

  /// The rung today's Collect button pays out, 1 to 7.
  final int day;
  final bool claimed;
  final int coins;
  final int hints;
  final VoidCallback onCollect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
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
              const Icon(
                Icons.card_giftcard_rounded,
                size: 17,
                color: AppColors.accent,
              ),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'DAILY REWARD',
                  style: kLabelStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (claimed)
                const Row(
                  children: [
                    Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: AppColors.success,
                    ),
                    SizedBox(width: 5),
                    Text(
                      'Collected',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.success,
                      ),
                    ),
                  ],
                )
              else
                _CollectButton(onTap: onCollect),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            claimed ? 'Come back tomorrow' : 'Day $day of 7',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            claimed
                ? 'Collected today · +${_amountLabel()}'
                : 'Collect +${_amountLabel()}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < AppState.dailyRewardCoins.length; i++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      right: i == AppState.dailyRewardCoins.length - 1 ? 0 : 5,
                    ),
                    child: _DayChip(
                      day: i + 1,
                      coins: AppState.dailyRewardCoins[i],
                      current: i + 1 == day,
                      done: claimed
                          ? i + 1 <= day
                          : i + 1 < day && day > 1,
                      last: i + 1 == AppState.dailyRewardCoins.length,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _amountLabel() {
    final parts = <String>[];
    if (coins > 0) parts.add('$coins coins');
    if (hints > 0) parts.add(hints == 1 ? '1 hint' : '$hints hints');
    return parts.join(' + ');
  }
}

class _CollectButton extends StatelessWidget {
  const _CollectButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        minimumSize: const Size(0, 34),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      child: const Text(
        'Collect',
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.day,
    required this.coins,
    required this.current,
    required this.done,
    required this.last,
  });

  final int day;
  final int coins;
  final bool current;
  final bool done;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final background = current
        ? AppColors.accent
        : done
        ? AppColors.accentSoft
        : AppColors.paperDeep;
    final color = current
        ? Colors.white
        : done
        ? AppColors.accent
        : AppColors.inkSoft;

    return Container(
      height: 38,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(11),
        border: last && !current
            ? Border.all(color: AppColors.gold.withValues(alpha: 0.55))
            : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$coins',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: color,
              height: 1.05,
            ),
          ),
          Text(
            'D$day',
            style: TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
              color: current
                  ? Colors.white.withValues(alpha: 0.9)
                  : AppColors.muted,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}
