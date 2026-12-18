import 'package:flutter/material.dart';

import '../services/analytics.dart';
import '../services/app_state.dart';
import '../services/online/online_config.dart';
import '../ui/controls.dart';
import '../ui/theme.dart';
import 'duel_screen.dart';
import 'online_duel_screen.dart';

/// Chooses between the offline bot race and a real online duel.
class DuelHubScreen extends StatefulWidget {
  const DuelHubScreen({super.key});

  @override
  State<DuelHubScreen> createState() => _DuelHubScreenState();
}

class _DuelHubScreenState extends State<DuelHubScreen> {
  @override
  void initState() {
    super.initState();
    Analytics.screen('duel_hub');
  }

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;
    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: AnimatedBuilder(
              animation: state,
              builder: (context, _) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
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
                    const SizedBox(height: 20),
                    const Text('DUEL', style: kLabelStyle),
                    const SizedBox(height: 6),
                    const Text('Pick a race.', style: kTitleStyle),
                    const SizedBox(height: 10),
                    const Text(
                      'The board is the same for both players. Clear every '
                      'arrow first, and a blocked tap costs a heart.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: AppColors.inkSoft,
                      ),
                    ),
                    const SizedBox(height: 22),
                    _HubCard(
                      icon: Icons.people_alt_rounded,
                      label: 'ONLINE',
                      title: 'Play a real opponent',
                      detail: OnlineConfig.configured
                          ? 'Quick match, or a room code for a friend.'
                          : 'Needs the online build. Bot practice works now.',
                      accent: AppColors.accent,
                      badge: state.onlineWins + state.onlineLosses > 0
                          ? '${state.onlineWins} W · ${state.onlineLosses} L'
                          : null,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const OnlineDuelScreen(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _HubCard(
                      icon: Icons.smart_toy_rounded,
                      label: 'PRACTICE',
                      title: 'Race the bot',
                      detail: 'Offline, instant, +30 coins per win.',
                      accent: AppColors.success,
                      badge: state.duelWins > 0
                          ? '${state.duelWins} wins'
                          : null,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const DuelScreen()),
                      ),
                    ),
                    const SizedBox(height: 18),
                    _RecordStrip(
                      wins: state.onlineWins,
                      losses: state.onlineLosses,
                      bestMs: state.bestOnlineMs,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Online duels are casual: the board and the winner are '
                      'set by the server, but there is no ranked ladder yet.',
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.45,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HubCard extends StatelessWidget {
  const _HubCard({
    required this.icon,
    required this.label,
    required this.title,
    required this.detail,
    required this.accent,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String label;
  final String title;
  final String detail;
  final Color accent;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 18, 16, 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: accent, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: kLabelStyle.copyWith(fontSize: 8.5, color: accent),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      detail,
                      style: const TextStyle(
                        fontSize: 11.5,
                        height: 1.35,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: 8),
                Text(
                  badge!,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.muted,
                  ),
                ),
              ],
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
        ),
      ),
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
            child: StatColumn(value: '$wins', label: 'ONLINE WINS'),
          ),
          Container(width: 1, height: 26, color: AppColors.line),
          Expanded(
            child: StatColumn(value: '$losses', label: 'LOSSES'),
          ),
          Container(width: 1, height: 26, color: AppColors.line),
          Expanded(
            child: StatColumn(value: best, label: 'BEST TIME'),
          ),
        ],
      ),
    );
  }
}
