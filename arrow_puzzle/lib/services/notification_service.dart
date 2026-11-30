import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// Opt-in daily reminder.
///
/// Everything fails softly: a device that blocks notifications, an emulator
/// without the plugin, or the web build must never stop the game from running.
/// Fourteen reminders are scheduled ahead, each at the same local hour, and the
/// horizon is topped up every time the app opens.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const _channelId = 'daily_reminder';
  static const _channelName = 'Daily reminder';
  static const _firstId = 4100;
  static const _horizonDays = 14;
  static const defaultHour = 19;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _ready = false;

  /// The web build has no useful background notification, so it opts out.
  bool get supported => !kIsWeb;

  Future<void> init() async {
    if (!supported || _ready) return;
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
        macOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      );
      await _plugin.initialize(settings: settings);
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  Future<bool> requestPermission() async {
    if (!supported) return false;
    await init();
    if (!_ready) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        return await android?.requestNotificationsPermission() ?? false;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final ios = _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        return await ios?.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
      }
      if (defaultTargetPlatform == TargetPlatform.macOS) {
        final macos = _plugin
            .resolvePlatformSpecificImplementation<
              MacOSFlutterLocalNotificationsPlugin
            >();
        return await macos?.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Asks for permission and, if granted, schedules the next two weeks.
  Future<bool> enableDaily({int hour = defaultHour}) async {
    if (!supported) return false;
    await init();
    if (!_ready) return false;
    final granted = await requestPermission();
    if (!granted) return false;
    await _schedule(hour: hour);
    return true;
  }

  Future<void> disable() async {
    if (!supported) return;
    await init();
    if (!_ready) return;
    await _cancelAll();
  }

  /// Called on launch: keeps the schedule topped up while the toggle is on.
  Future<void> sync({required bool enabled, int hour = defaultHour}) async {
    if (!supported) return;
    await init();
    if (!_ready) return;
    await _cancelAll();
    if (enabled) await _schedule(hour: hour);
  }

  Future<void> _cancelAll() async {
    for (var i = 1; i <= _horizonDays; i++) {
      try {
        await _plugin.cancel(id: _firstId + i);
      } catch (_) {
        return;
      }
    }
  }

  /// The next [days] reminders, each at [hour] on the local clock.
  @visibleForTesting
  static List<DateTime> horizon(
    DateTime now, {
    int hour = defaultHour,
    int days = _horizonDays,
  }) => [for (var i = 1; i <= days; i++) DateTime(now.year, now.month, now.day + i, hour)];

  Future<void> _schedule({required int hour}) async {
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: 'A nudge when a new daily board is ready.',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
      iOS: DarwinNotificationDetails(),
      macOS: DarwinNotificationDetails(),
    );

    final times = horizon(DateTime.now(), hour: hour);
    for (var i = 0; i < times.length; i++) {
      final when = times[i];
      try {
        await _plugin.zonedSchedule(
          id: _firstId + i + 1,
          scheduledDate: tz.TZDateTime.from(when, tz.UTC),
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: 'Your daily board is ready',
          body: "A fresh 6×6 puzzle and today's reward are waiting.",
        );
      } catch (_) {
        return;
      }
    }
  }
}
