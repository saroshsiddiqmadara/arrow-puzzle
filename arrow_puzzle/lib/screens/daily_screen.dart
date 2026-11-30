import 'package:flutter/material.dart';

import '../game/levels.dart';
import '../services/app_state.dart';
import '../ui/controls.dart';
import '../ui/theme.dart';
import 'game_screen.dart';

class DailyScreen extends StatefulWidget {
  const DailyScreen({super.key});

  @override
  State<DailyScreen> createState() => _DailyScreenState();
}

class _DailyScreenState extends State<DailyScreen> {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  AppState get _state => AppState.instance;

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _playToday() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GameScreen(spec: LevelSpec.daily(DateTime.now())),
      ),
    );
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
    });
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final doneToday = _state.dailyDoneToday;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: AnimatedBuilder(
              animation: _state,
              builder: (context, _) => CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(22, 12, 22, 30),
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
                              CoinPill(coins: _state.coins),
                            ],
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            'DAILY',
                            style: kLabelStyle,
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'One board\na day.',
                            style: kTitleStyle,
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Every daily is seeded from the date, so everyone '
                            'gets the same board. Finish it once for coins and '
                            'a bonus hint.',
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.45,
                              color: AppColors.inkSoft,
                            ),
                          ),
                          const SizedBox(height: 20),
                          _TodayCard(
                            date: today,
                            done: doneToday,
                            streak: _state.streak,
                            onPlay: _playToday,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _StatCard(
                                  icon: Icons.local_fire_department_rounded,
                                  value: '${_state.streak}',
                                  label: 'DAY STREAK',
                                  color: AppColors.accent,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _StatCard(
                                  icon: Icons.emoji_events_outlined,
                                  value: '${_state.bestStreak}',
                                  label: 'BEST STREAK',
                                  color: AppColors.gold,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _StatCard(
                                  icon: Icons.task_alt_rounded,
                                  value: '${_state.dailySolved}',
                                  label: 'DAILIES',
                                  color: AppColors.success,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 22),
                          _CalendarCard(
                            month: _month,
                            dailyDone: _state.dailyDone,
                            onPrevious: () => _shiftMonth(-1),
                            onNext: () => _shiftMonth(1),
                            isSameDay: _sameDay,
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: AppColors.line),
                            ),
                            child: const Row(
                              children: [
                                Icon(
                                  Icons.card_giftcard_rounded,
                                  size: 18,
                                  color: AppColors.accent,
                                ),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'First solve each day: +20 coins and '
                                    '+1 wallet hint.',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.inkSoft,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.date,
    required this.done,
    required this.streak,
    required this.onPlay,
  });

  final DateTime date;
  final bool done;
  final int streak;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Center(
                  child: Text(
                    '${date.day}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      LevelSpec.prettyDate(date),
                      style: const TextStyle(
                        color: AppColors.paper,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      done
                          ? 'Solved. Come back tomorrow.'
                          : '6 × 6 board · ready when you are',
                      style: TextStyle(
                        color: AppColors.paper.withValues(alpha: 0.6),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (streak > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.paper.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        size: 14,
                        color: AppColors.gold,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$streak',
                        style: const TextStyle(
                          color: AppColors.paper,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ActionButton(
              icon: done ? Icons.replay_rounded : Icons.play_arrow_rounded,
              label: done ? 'Replay today' : "Play today's board",
              filled: true,
              accent: AppColors.accent,
              onTap: onPlay,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 1),
          Text(label, style: kLabelStyle.copyWith(fontSize: 8)),
        ],
      ),
    );
  }
}

class _CalendarCard extends StatelessWidget {
  const _CalendarCard({
    required this.month,
    required this.dailyDone,
    required this.onPrevious,
    required this.onNext,
    required this.isSameDay,
  });

  final DateTime month;
  final Set<String> dailyDone;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final bool Function(DateTime a, DateTime b) isSameDay;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final first = DateTime(month.year, month.month, 1);
    final days = DateTime(month.year, month.month + 1, 0).day;
    final leading = first.weekday - 1;
    final cells = leading + days;
    final rows = ((cells + 6) / 7).floor();

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleIconButton(
                icon: Icons.chevron_left_rounded,
                size: 32,
                onTap: onPrevious,
              ),
              Expanded(
                child: Text(
                  '${LevelSpec.monthNames[month.month - 1]} ${month.year}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              CircleIconButton(
                icon: Icons.chevron_right_rounded,
                size: 32,
                onTap: onNext,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final label in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                Expanded(
                  child: Center(
                    child: Text(
                      label,
                      style: kLabelStyle.copyWith(fontSize: 9),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          for (var row = 0; row < rows; row++)
            Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: _DayCell(
                      day: row * 7 + col - leading + 1,
                      month: month,
                      today: today,
                      dailyDone: dailyDone,
                      isSameDay: isSameDay,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.month,
    required this.today,
    required this.dailyDone,
    required this.isSameDay,
  });

  final int day;
  final DateTime month;
  final DateTime today;
  final Set<String> dailyDone;
  final bool Function(DateTime a, DateTime b) isSameDay;

  @override
  Widget build(BuildContext context) {
    if (day < 1 || day > DateTime(month.year, month.month + 1, 0).day) {
      return const SizedBox(height: 38);
    }
    final date = DateTime(month.year, month.month, day);
    final done = dailyDone.contains(LevelSpec.dailyKey(date));
    final isToday = isSameDay(date, today);
    final future = date.isAfter(DateTime(today.year, today.month, today.day));

    return SizedBox(
      height: 38,
      child: Center(
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: done
                ? AppColors.accent
                : isToday
                ? AppColors.accentSoft
                : Colors.transparent,
            shape: BoxShape.circle,
            border: isToday
                ? Border.all(color: AppColors.accent, width: 1.4)
                : null,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Text(
                '$day',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: done || isToday
                      ? FontWeight.w800
                      : FontWeight.w600,
                  color: done
                      ? Colors.white
                      : future
                      ? AppColors.muted.withValues(alpha: 0.6)
                      : AppColors.ink,
                ),
              ),
              if (done)
                const Positioned(
                  right: 3,
                  bottom: 3,
                  child: Icon(
                    Icons.check_rounded,
                    size: 8,
                    color: Colors.white,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
