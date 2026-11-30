import 'package:arrow_puzzle/services/notification_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

/// The notification plugin talks to Android over this channel; intercepting it
/// proves the calls we make without needing a device.
const _channel = MethodChannel('dexterous.com/flutter/local_notifications');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<MethodCall> calls;

  void mockPlugin({required bool permission}) {
    calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          calls.add(call);
          switch (call.method) {
            case 'initialize':
            case 'requestNotificationsPermission':
              return call.method == 'requestNotificationsPermission'
                  ? permission
                  : true;
          }
          return null;
        });
  }

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    // In a unit test no plugin registration runs, so wire the Android
    // implementation up by hand; otherwise the platform lookups return null.
    AndroidFlutterLocalNotificationsPlugin.registerWith();
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  test('enabling books two weeks of reminders, one per day', () async {
    mockPlugin(permission: true);

    final enabled = await NotificationService.instance.enableDaily();
    expect(enabled, isTrue);

    final scheduled = calls.where((c) => c.method == 'zonedSchedule').toList();
    expect(scheduled.length, 14);

    final ids = scheduled
        .map((c) => (c.arguments as Map)['id'] as int)
        .toList();
    expect(ids.first, 4101);
    expect(ids.last, 4114);
    expect(ids.toSet().length, 14);

    for (final call in scheduled) {
      final args = call.arguments as Map;
      expect(args['title'], contains('daily board'));
      expect(args['body'], isNotNull);
    }
  });

  test('the horizon is one reminder per day, at 19:00 local', () {
    final now = DateTime(2026, 6, 10, 8, 30);
    final times = NotificationService.horizon(now);

    expect(times.length, 14);
    expect(times.first, DateTime(2026, 6, 11, 19));
    expect(times.last, DateTime(2026, 6, 24, 19));
    for (final time in times) {
      expect(time.hour, NotificationService.defaultHour);
      expect(time.minute, 0);
      expect(time.isAfter(now), isTrue);
    }
  });

  test('a denied permission schedules nothing', () async {
    mockPlugin(permission: false);

    final enabled = await NotificationService.instance.enableDaily();
    expect(enabled, isFalse);
    expect(calls.any((c) => c.method == 'zonedSchedule'), isFalse);
  });

  test('disabling clears the whole horizon', () async {
    mockPlugin(permission: true);
    await NotificationService.instance.enableDaily();
    calls.clear();

    await NotificationService.instance.disable();

    final cancelled = calls.where((c) => c.method == 'cancel').toList();
    expect(cancelled.length, 14);
    final ids = cancelled
        .map((c) => (c.arguments as Map)['id'] as int)
        .toSet();
    expect(ids.length, 14);
  });

  test('sync re-arms only when the toggle is on', () async {
    mockPlugin(permission: true);

    await NotificationService.instance.sync(enabled: false);
    expect(calls.any((c) => c.method == 'zonedSchedule'), isFalse);

    await NotificationService.instance.sync(enabled: true);
    expect(
      calls.where((c) => c.method == 'zonedSchedule').length,
      14,
    );
  });
}
