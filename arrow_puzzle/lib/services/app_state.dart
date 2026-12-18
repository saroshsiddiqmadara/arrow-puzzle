import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/cast.dart';
import '../game/levels.dart';
import '../game/missions.dart';
import 'analytics.dart';

@immutable
class LevelRecord {
  const LevelRecord({
    required this.stars,
    required this.crown,
    required this.bestMs,
    required this.clearedAt,
  });

  final int stars;
  final bool crown;
  final int bestMs;
  final DateTime clearedAt;

  Map<String, dynamic> toJson() => {
    's': stars,
    'c': crown,
    't': bestMs,
    'd': clearedAt.millisecondsSinceEpoch,
  };

  factory LevelRecord.fromJson(Map<String, dynamic> json) => LevelRecord(
    stars: (json['s'] as num?)?.toInt() ?? 0,
    crown: json['c'] == true,
    bestMs: (json['t'] as num?)?.toInt() ?? 0,
    clearedAt: DateTime.fromMillisecondsSinceEpoch(
      (json['d'] as num?)?.toInt() ?? 0,
    ),
  );
}

@immutable
class LevelReward {
  const LevelReward({
    this.coins = 0,
    this.hints = 0,
    this.firstClear = false,
    this.crown = false,
    this.newBest = false,
  });

  final int coins;
  final int hints;
  final bool firstClear;
  final bool crown;
  final bool newBest;

  bool get isEmpty => coins == 0 && hints == 0;
}

/// Everything the player owns, saved as one JSON blob on the device.
class AppState extends ChangeNotifier {
  AppState._();

  static final AppState instance = AppState._();

  static const _storageKey = 'arrow_puzzle_state_v1';
  static const startingCoins = 120;

  /// The seven-day login ladder. Day 7 is the payoff, then it cycles.
  static const List<int> dailyRewardCoins = [20, 30, 40, 50, 60, 70, 120];
  static const List<int> dailyRewardHints = [0, 0, 1, 0, 0, 1, 2];

  bool _loaded = false;
  Future<void>? _loading;

  int unlocked = 1;
  int coins = startingCoins;
  int hintWallet = 0;
  int duelWins = 0;
  int bestDuelMs = 0;
  int onlineWins = 0;
  int onlineLosses = 0;
  int bestOnlineMs = 0;
  int bestStreak = 0;
  bool soundOn = true;
  bool hapticsOn = true;
  bool tutorialSeen = false;

  /// Day of the login ladder claimed last (1-7), 0 when never claimed.
  int rewardDay = 0;

  /// Date key of the last ladder claim, so "today" is answerable offline.
  String? rewardClaimedOn;

  /// Opt-in daily reminder.
  bool remindersOn = false;

  /// Anonymous usage analytics. On by default; the switch in Settings turns
  /// it off and the SDK is never started on the next launch.
  bool analyticsOn = true;

  /// Music loop, separate from the effects toggle.
  bool musicOn = true;

  final Map<int, LevelRecord> records = {};
  final Set<String> dailyDone = {};

  // --------------------------------------------------------------- cast
  /// Ids the player has bought. The starter is owned from the first launch.
  final Set<int> ownedCast = {0};

  /// Portrait index of the equipped character, -1 to use the world mascot.
  int equippedCast = -1;

  // ------------------------------------------------------------ missions
  /// Date key the mission progress belongs to.
  String missionDate = '';
  List<int> missionProgress = [0, 0, 0];
  List<bool> missionClaimed = [false, false, false];

  // ------------------------------------------------------ streak freeze
  /// Days kept alive by a freeze, counted as part of the streak.
  final Set<String> frozenDays = {};

  /// Freezes left this week (0 or 1).
  int freezeTokens = 0;
  String freezeWeek = '';

  bool get loaded => _loaded;

  Future<void> load() {
    if (_loaded) return Future.value();
    return _loading ??= _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) _apply(decoded);
      }
    } catch (_) {
      // A corrupt save should never stop the game from opening.
    }
    _ensureDay();
    _loaded = true;
    notifyListeners();
  }

  void _apply(Map<String, dynamic> json) {
    unlocked = ((json['unlocked'] as num?)?.toInt() ?? 1).clamp(
      1,
      LevelSpec.totalLevels,
    );
    coins = math.max(0, (json['coins'] as num?)?.toInt() ?? startingCoins);
    hintWallet = math.max(0, (json['hints'] as num?)?.toInt() ?? 0);
    duelWins = math.max(0, (json['duelWins'] as num?)?.toInt() ?? 0);
    bestDuelMs = math.max(0, (json['duelBest'] as num?)?.toInt() ?? 0);
    onlineWins = math.max(0, (json['onlineWins'] as num?)?.toInt() ?? 0);
    onlineLosses = math.max(0, (json['onlineLosses'] as num?)?.toInt() ?? 0);
    bestOnlineMs = math.max(0, (json['onlineBest'] as num?)?.toInt() ?? 0);
    bestStreak = math.max(0, (json['bestStreak'] as num?)?.toInt() ?? 0);
    soundOn = json['sound'] != false;
    hapticsOn = json['haptics'] != false;
    tutorialSeen = json['tutorial'] == true;
    rewardDay = ((json['rewardDay'] as num?)?.toInt() ?? 0).clamp(0, 7);
    final claimed = json['rewardOn'];
    rewardClaimedOn = claimed is String && claimed.isNotEmpty ? claimed : null;
    remindersOn = json['reminders'] == true;
    analyticsOn = json['analytics'] != false;

    records.clear();
    final savedRecords = json['records'];
    if (savedRecords is Map) {
      savedRecords.forEach((key, value) {
        final level = int.tryParse('$key');
        if (level == null || value is! Map) return;
        records[level] = LevelRecord.fromJson(
          value.map((k, v) => MapEntry('$k', v)),
        );
      });
    }

    dailyDone
      ..clear()
      ..addAll(
        (json['daily'] as List?)?.whereType<String>() ?? const <String>[],
      );

    ownedCast
      ..clear()
      ..addAll(
        (json['castOwned'] as List?)?.whereType<num>().map((n) => n.toInt()) ??
            const <int>[],
      );
    ownedCast.add(0);
    equippedCast = (json['castEquipped'] as num?)?.toInt() ?? -1;
    if (!ownedCast.contains(equippedCast)) equippedCast = -1;

    missionDate = json['missionDate'] as String? ?? '';
    missionProgress = _intList(json['missionProgress'], 3);
    missionClaimed = _boolList(json['missionClaimed'], 3);

    frozenDays
      ..clear()
      ..addAll(
        (json['frozen'] as List?)?.whereType<String>() ?? const <String>[],
      );
    freezeTokens = math.max(0, (json['freezeTokens'] as num?)?.toInt() ?? 0);
    freezeWeek = json['freezeWeek'] as String? ?? '';

    musicOn = json['music'] != false;

    bestStreak = math.max(bestStreak, longestStreak);
  }

  static List<int> _intList(Object? raw, int length) {
    final list = (raw as List?)
        ?.whereType<num>()
        .map((n) => n.toInt())
        .toList();
    if (list == null || list.length != length) return List.filled(length, 0);
    return list;
  }

  static List<bool> _boolList(Object? raw, int length) {
    final list = (raw as List?)?.map((v) => v == true).toList();
    if (list == null || list.length != length) {
      return List.filled(length, false);
    }
    return list;
  }

  Map<String, dynamic> _toJson() => {
    'unlocked': unlocked,
    'coins': coins,
    'hints': hintWallet,
    'duelWins': duelWins,
    'duelBest': bestDuelMs,
    'onlineWins': onlineWins,
    'onlineLosses': onlineLosses,
    'onlineBest': bestOnlineMs,
    'bestStreak': bestStreak,
    'sound': soundOn,
    'haptics': hapticsOn,
    'tutorial': tutorialSeen,
    'rewardDay': rewardDay,
    'rewardOn': rewardClaimedOn,
    'reminders': remindersOn,
    'analytics': analyticsOn,
    'music': musicOn,
    'records': {
      for (final entry in records.entries) '${entry.key}': entry.value.toJson(),
    },
    'daily': dailyDone.toList()..sort(),
    'castOwned': ownedCast.toList()..sort(),
    'castEquipped': equippedCast,
    'missionDate': missionDate,
    'missionProgress': missionProgress,
    'missionClaimed': missionClaimed,
    'frozen': frozenDays.toList()..sort(),
    'freezeTokens': freezeTokens,
    'freezeWeek': freezeWeek,
  };

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, jsonEncode(_toJson()));
    } catch (_) {
      // Offline storage is best-effort; the session still plays on.
    }
  }

  bool isUnlocked(int level) => level <= unlocked;

  bool isCleared(int level) => records.containsKey(level);

  LevelRecord? recordFor(int level) => records[level];

  int get totalStars =>
      records.values.fold(0, (sum, record) => sum + record.stars);

  int get crowns => records.values.where((r) => r.crown).length;

  int get clearedLevels => records.length;

  int starsInWorld(int world) {
    final first = world * LevelSpec.levelsPerWorld + 1;
    final last = first + LevelSpec.levelsPerWorld - 1;
    var total = 0;
    for (var level = first; level <= last; level++) {
      total += records[level]?.stars ?? 0;
    }
    return total;
  }

  int clearedInWorld(int world) {
    final first = world * LevelSpec.levelsPerWorld + 1;
    final last = first + LevelSpec.levelsPerWorld - 1;
    var total = 0;
    for (var level = first; level <= last; level++) {
      if (records.containsKey(level)) total++;
    }
    return total;
  }

  bool isWorldUnlocked(int world) =>
      world * LevelSpec.levelsPerWorld + 1 <= unlocked;

  int get nextLevel => unlocked.clamp(1, LevelSpec.totalLevels);

  bool get dailyDoneToday =>
      dailyDone.contains(LevelSpec.dailyKey(DateTime.now()));

  /// True when the day counts toward the streak: solved or saved by a freeze.
  bool _hasDay(DateTime day) {
    final key = LevelSpec.dailyKey(day);
    return dailyDone.contains(key) || frozenDays.contains(key);
  }

  int get streak {
    var day = _dayOnly(DateTime.now());
    if (!_hasDay(day)) day = _previousDay(day);
    var count = 0;
    while (_hasDay(day)) {
      count++;
      day = _previousDay(day);
    }
    return count;
  }

  /// The streak freeze that keeps a single missed day from ending a run.
  bool get freezeReady => freezeTokens > 0;

  bool get streakSavedByFreeze => frozenDays.contains(
    LevelSpec.dailyKey(_previousDay(_dayOnly(DateTime.now()))),
  );

  int get dailySolved => dailyDone.length;

  // -------------------------------------------------------------- cast

  CastMember? get equippedMember => Cast.byId(equippedCast);

  bool ownsCast(int id) => ownedCast.contains(id);

  bool castGateMet(CastMember member) =>
      member.gateMet(unlocked: unlocked, crowns: crowns);

  bool canUnlockCast(CastMember member) =>
      !ownsCast(member.id) && castGateMet(member) && coins >= member.cost;

  int get castOwnedCount => ownedCast.length;

  Future<bool> unlockCast(int id) async {
    final member = Cast.byId(id);
    if (member == null) return false;
    if (ownsCast(id)) return true;
    if (!castGateMet(member) || coins < member.cost) return false;
    final coinsBefore = coins;
    coins -= member.cost;
    ownedCast.add(id);
    Analytics.capture('character_purchased', {
      'cast_id': id,
      'name': member.name,
      'cost': member.cost,
      'coins_before': coinsBefore,
      'coins_after': coins,
      'owned_count': ownedCast.length,
      'total_cast': Cast.count,
    });
    notifyListeners();
    await _save();
    return true;
  }

  /// Pass -1 to hand the avatar back to the current world's mascot.
  Future<void> equipCast(int id) async {
    if (id >= 0 && !ownsCast(id)) return;
    equippedCast = id;
    Analytics.capture('character_equipped', {
      'cast_id': id,
      'name': id >= 0 ? Cast.byId(id)?.name : 'world_mascot',
      'is_default_mascot': id < 0,
      'owned_count': ownedCast.length,
    });
    notifyListeners();
    await _save();
  }

  // ---------------------------------------------------------- missions

  /// Keeps the day's missions and the weekly freeze current. Safe to call
  /// often; it only changes anything when the date or week rolls over.
  void _ensureDay() {
    final key = LevelSpec.dailyKey(DateTime.now());
    if (missionDate != key) {
      missionDate = key;
      missionProgress = [0, 0, 0];
      missionClaimed = [false, false, false];
    }
    _rollFreeze();
  }

  static String _weekKey(DateTime date) {
    final days = DateTime(
      date.year,
      date.month,
      date.day,
    ).difference(DateTime(2024, 1, 1)).inDays;
    return '${days ~/ 7}';
  }

  void _rollFreeze() {
    final week = _weekKey(DateTime.now());
    if (freezeWeek != week) {
      freezeWeek = week;
      freezeTokens = 1;
    }
    _consumeFreezeIfGap();
  }

  /// One missed day is bridged automatically, once a week. It keeps a run
  /// alive instead of punishing someone who came back.
  void _consumeFreezeIfGap() {
    if (freezeTokens <= 0) return;
    final today = _dayOnly(DateTime.now());
    final yesterday = _previousDay(today);
    final dayBefore = _previousDay(yesterday);
    if (_hasDay(yesterday)) return;
    if (!_hasDay(dayBefore)) return;
    final key = LevelSpec.dailyKey(yesterday);
    frozenDays.add(key);
    freezeTokens = 0;
    Analytics.capture('streak_freeze_used', {'missed_day': key});
  }

  List<Mission> get todayMissions {
    _ensureDay();
    return Missions.forDate(DateTime.now());
  }

  int missionProgressFor(int index) {
    final missions = todayMissions;
    if (index < 0 || index >= missions.length) return 0;
    if (index >= missionProgress.length) return 0;
    return missionProgress[index].clamp(0, missions[index].target);
  }

  bool missionComplete(int index) {
    final missions = todayMissions;
    if (index < 0 || index >= missions.length) return false;
    return missionProgressFor(index) >= missions[index].target;
  }

  bool missionClaimedAt(int index) =>
      index >= 0 && index < missionClaimed.length && missionClaimed[index];

  bool get anyMissionClaimable {
    for (var i = 0; i < todayMissions.length; i++) {
      if (missionComplete(i) && !missionClaimedAt(i)) return true;
    }
    return false;
  }

  void _bumpMissions(MissionKind kind, int amount) {
    _ensureDay();
    final missions = todayMissions;
    for (var i = 0; i < missions.length; i++) {
      if (missions[i].kind != kind) continue;
      if (missionClaimedAt(i)) continue;
      final target = missions[i].target;
      final before = missionProgress[i];
      missionProgress[i] = (before + amount).clamp(0, target);
      if (before < target && missionProgress[i] >= target) {
        Analytics.capture('mission_completed', {
          'index': i,
          'kind': missions[i].kind.name,
          'target': target,
          'reward': missions[i].reward,
        });
      }
    }
  }

  Future<LevelReward?> claimMission(int index) async {
    final missions = todayMissions;
    if (index < 0 || index >= missions.length) return null;
    if (missionClaimedAt(index) || !missionComplete(index)) return null;
    missionClaimed[index] = true;
    final reward = missions[index].reward;
    coins += reward;
    Analytics.capture('mission_claimed', {
      'index': index,
      'kind': missions[index].kind.name,
      'target': missions[index].target,
      'reward': reward,
      'coins_after': coins,
    });
    notifyListeners();
    await _save();
    return LevelReward(coins: reward, firstClear: true);
  }

  // --------------------------------------------------------- login ladder

  String get _todayKey => LevelSpec.dailyKey(DateTime.now());

  String get _yesterdayKey =>
      LevelSpec.dailyKey(_previousDay(_dayOnly(DateTime.now())));

  bool get rewardClaimedToday => rewardClaimedOn == _todayKey;

  /// The ladder day the Collect button would pay out, 1 to 7.
  int get nextRewardDay {
    if (rewardDay == 0 || rewardClaimedOn == null) return 1;
    if (rewardClaimedToday) return rewardDay;
    if (rewardClaimedOn == _yesterdayKey) {
      return rewardDay >= dailyRewardCoins.length ? 1 : rewardDay + 1;
    }
    return 1; // a missed day restarts the ladder
  }

  int get rewardCoins => dailyRewardCoins[nextRewardDay - 1];

  int get rewardHints => dailyRewardHints[nextRewardDay - 1];

  /// Claims today's rung. Returns null when it was already claimed.
  Future<LevelReward?> claimDailyReward() async {
    if (rewardClaimedToday) return null;
    final day = nextRewardDay;
    final earnedCoins = dailyRewardCoins[day - 1];
    final earnedHints = dailyRewardHints[day - 1];
    coins += earnedCoins;
    hintWallet += earnedHints;
    rewardDay = day;
    rewardClaimedOn = _todayKey;
    Analytics.capture('login_reward_claimed', {
      'day': day,
      'coins': earnedCoins,
      'hints': earnedHints,
      'coins_after': coins,
      'hints_after': hintWallet,
      'streak': streak,
    });
    notifyListeners();
    await _save();
    return LevelReward(
      coins: earnedCoins,
      hints: earnedHints,
      firstClear: true,
    );
  }

  Future<void> setAnalytics(bool on) async {
    if (analyticsOn == on) return;
    analyticsOn = on;
    unawaited(Analytics.setEnabled(on));
    notifyListeners();
    await _save();
  }

  Future<void> setReminders(bool on) async {
    if (remindersOn == on) return;
    remindersOn = on;
    Analytics.capture('setting_changed', {'setting': 'reminders', 'value': on});
    notifyListeners();
    await _save();
  }

  /// Longest run of consecutive days anywhere in the history.
  int get longestStreak {
    if (dailyDone.isEmpty && frozenDays.isEmpty) return 0;
    final dates =
        {...dailyDone, ...frozenDays}
            .map((key) {
              final parsed = DateTime.tryParse(key);
              return parsed == null
                  ? null
                  : DateTime.utc(parsed.year, parsed.month, parsed.day);
            })
            .whereType<DateTime>()
            .toList()
          ..sort();
    if (dates.isEmpty) return 0;
    var best = 1;
    var run = 1;
    for (var i = 1; i < dates.length; i++) {
      final gap = dates[i].difference(dates[i - 1]).inDays;
      if (gap == 1) {
        run++;
      } else {
        run = 1;
      }
      best = math.max(best, run);
    }
    return best;
  }

  static DateTime _dayOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static DateTime _previousDay(DateTime date) =>
      DateTime(date.year, date.month, date.day - 1);

  Future<LevelReward> completeLevel({
    required LevelSpec spec,
    required int stars,
    required int mistakes,
    required int timeMs,
  }) async {
    final existing = records[spec.number];
    final firstClear = existing == null;
    final crown = firstClear && mistakes == 0;
    final newBest = existing == null || timeMs < existing.bestMs;
    final earned = firstClear ? 5 + stars * 5 + (crown ? 10 : 0) : 0;

    records[spec.number] = LevelRecord(
      stars: math.max(existing?.stars ?? 0, stars),
      crown: (existing?.crown ?? false) || crown,
      bestMs: existing == null ? timeMs : math.min(existing.bestMs, timeMs),
      clearedAt: existing?.clearedAt ?? DateTime.now(),
    );
    coins += earned;
    _bumpMissions(MissionKind.clearLevels, 1);
    _bumpMissions(MissionKind.earnStars, stars);
    if (stars == 3) _bumpMissions(MissionKind.threeStar, 1);
    if (spec.number >= unlocked) {
      unlocked = math.min(LevelSpec.totalLevels, spec.number + 1);
    }
    notifyListeners();
    await _save();
    return LevelReward(
      coins: earned,
      firstClear: firstClear,
      crown: crown,
      newBest: newBest,
    );
  }

  Future<LevelReward> completeDaily({
    required String dateKey,
    required int stars,
    required int timeMs,
  }) async {
    final first = !dailyDone.contains(dateKey);
    var earned = 0;
    if (first) {
      dailyDone.add(dateKey);
      earned = 20;
      coins += earned;
      hintWallet += 1;
      bestStreak = math.max(bestStreak, longestStreak);
    }
    _bumpMissions(MissionKind.daily, 1);
    if (first) {
      Analytics.capture('daily_challenge_completed', {
        'date': dateKey,
        'stars': stars,
        'time_ms': timeMs,
        'streak': streak,
        'coins': 20,
        'hints': 1,
        'daily_solved': dailyDone.length,
      });
    }
    notifyListeners();
    await _save();
    return LevelReward(coins: earned, hints: first ? 1 : 0, firstClear: first);
  }

  Future<LevelReward> recordDuel({
    required bool won,
    required int timeMs,
  }) async {
    var earned = 0;
    if (won) {
      earned = 30;
      coins += earned;
      duelWins++;
      if (bestDuelMs == 0 || timeMs < bestDuelMs) bestDuelMs = timeMs;
      _bumpMissions(MissionKind.winDuels, 1);
    }
    Analytics.capture('duel_finished', {
      'mode': 'bot',
      'won': won,
      'time_ms': timeMs,
      'coins_earned': earned,
      'duel_wins': duelWins,
    });
    notifyListeners();
    await _save();
    return LevelReward(coins: earned);
  }

  Future<LevelReward> recordOnlineDuel({
    required bool won,
    required int timeMs,
  }) async {
    var earned = 0;
    if (won) {
      earned = 30;
      coins += earned;
      onlineWins++;
      if (bestOnlineMs == 0 || timeMs < bestOnlineMs) bestOnlineMs = timeMs;
      _bumpMissions(MissionKind.winDuels, 1);
    } else {
      onlineLosses++;
    }
    Analytics.capture('duel_finished', {
      'mode': 'online',
      'won': won,
      'time_ms': timeMs,
      'coins_earned': earned,
      'online_wins': onlineWins,
      'online_losses': onlineLosses,
    });
    notifyListeners();
    await _save();
    return LevelReward(coins: earned);
  }

  Future<bool> spendCoins(int amount) async {
    if (amount <= 0 || coins < amount) return false;
    coins -= amount;
    Analytics.capture('coins_spent', {'amount': amount, 'coins_after': coins});
    notifyListeners();
    await _save();
    return true;
  }

  Future<bool> useWalletHint() async {
    if (hintWallet <= 0) return false;
    hintWallet--;
    notifyListeners();
    await _save();
    return true;
  }

  Future<void> setSound(bool value) async {
    if (soundOn == value) return;
    soundOn = value;
    Analytics.capture('setting_changed', {'setting': 'sound', 'value': value});
    notifyListeners();
    await _save();
  }

  Future<void> setHaptics(bool value) async {
    if (hapticsOn == value) return;
    hapticsOn = value;
    Analytics.capture('setting_changed', {
      'setting': 'haptics',
      'value': value,
    });
    notifyListeners();
    await _save();
  }

  Future<void> setMusic(bool value) async {
    if (musicOn == value) return;
    musicOn = value;
    Analytics.capture('setting_changed', {'setting': 'music', 'value': value});
    notifyListeners();
    await _save();
  }

  Future<void> markTutorialSeen() async {
    if (tutorialSeen) return;
    tutorialSeen = true;
    notifyListeners();
    await _save();
  }

  Future<void> resetProgress() async {
    Analytics.capture('progress_reset', {
      'levels_cleared': clearedLevels,
      'coins': coins,
      'cast_owned': castOwnedCount,
    });
    unlocked = 1;
    coins = startingCoins;
    hintWallet = 0;
    duelWins = 0;
    bestDuelMs = 0;
    onlineWins = 0;
    onlineLosses = 0;
    bestOnlineMs = 0;
    bestStreak = 0;
    rewardDay = 0;
    rewardClaimedOn = null;
    musicOn = true;
    records.clear();
    dailyDone.clear();
    ownedCast
      ..clear()
      ..add(0);
    equippedCast = -1;
    missionDate = '';
    missionProgress = [0, 0, 0];
    missionClaimed = [false, false, false];
    frozenDays.clear();
    freezeTokens = 0;
    freezeWeek = '';
    _ensureDay();
    notifyListeners();
    await _save();
  }

  /// Fresh in-memory profile for tests, without touching real device storage.
  @visibleForTesting
  Future<void> resetForTest({bool tutorialSeen = true, int coins = 120}) async {
    _loaded = true;
    _loading = null;
    unlocked = 1;
    this.coins = coins;
    hintWallet = 0;
    duelWins = 0;
    bestDuelMs = 0;
    onlineWins = 0;
    onlineLosses = 0;
    bestOnlineMs = 0;
    bestStreak = 0;
    soundOn = true;
    hapticsOn = true;
    this.tutorialSeen = tutorialSeen;
    rewardDay = 0;
    rewardClaimedOn = null;
    remindersOn = false;
    analyticsOn = true;
    musicOn = true;
    records.clear();
    dailyDone.clear();
    ownedCast
      ..clear()
      ..add(0);
    equippedCast = -1;
    missionDate = '';
    missionProgress = [0, 0, 0];
    missionClaimed = [false, false, false];
    frozenDays.clear();
    freezeTokens = 0;
    freezeWeek = '';
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey);
    } catch (_) {}
    _ensureDay();
    notifyListeners();
  }
}
