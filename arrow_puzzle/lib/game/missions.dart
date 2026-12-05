import 'package:flutter/foundation.dart';

/// The progress hooks a mission can watch.
enum MissionKind { clearLevels, earnStars, winDuels, threeStar, daily }

/// One of the three tasks that rotate in every day.
@immutable
class Mission {
  const Mission({
    required this.kind,
    required this.target,
    required this.reward,
  });

  final MissionKind kind;
  final int target;
  final int reward;

  String get title => switch (kind) {
    MissionKind.clearLevels => 'Clear $target levels',
    MissionKind.earnStars => 'Earn $target stars',
    MissionKind.winDuels => target == 1 ? 'Win a duel' : 'Win $target duels',
    MissionKind.threeStar => target == 1
        ? '3-star a level'
        : '3-star $target levels',
    MissionKind.daily => 'Finish the daily challenge',
  };
}

/// Builds the day's missions from the date alone, so every device shows the
/// same three without a server.
class Missions {
  const Missions._();

  static final DateTime _epoch = DateTime(2024, 1, 1);

  static int dayNumber(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    return day.difference(_epoch).inDays;
  }

  static List<Mission> forDate(DateTime date) {
    final day = dayNumber(date);
    final pool = <Mission>[
      const Mission(
        kind: MissionKind.earnStars,
        target: 6,
        reward: 50,
      ),
      const Mission(
        kind: MissionKind.earnStars,
        target: 10,
        reward: 70,
      ),
      const Mission(
        kind: MissionKind.winDuels,
        target: 1,
        reward: 70,
      ),
      const Mission(
        kind: MissionKind.threeStar,
        target: 1,
        reward: 60,
      ),
      const Mission(
        kind: MissionKind.daily,
        target: 1,
        reward: 60,
      ),
      const Mission(
        kind: MissionKind.threeStar,
        target: 2,
        reward: 100,
      ),
    ];

    final clearTargets = [3, 4, 5];
    final first = Mission(
      kind: MissionKind.clearLevels,
      target: clearTargets[day % clearTargets.length],
      reward: 60 + 10 * (day % 3),
    );

    final second = pool[day % pool.length];
    var thirdIndex = (day * 3 + 2) % pool.length;
    if (pool[thirdIndex].kind == second.kind) {
      thirdIndex = (thirdIndex + 1) % pool.length;
    }
    return [first, second, pool[thirdIndex]];
  }
}
