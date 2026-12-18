import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:posthog_flutter/posthog_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef AnalyticsSink =
    void Function(String event, Map<String, Object?> properties);

/// One thin door to PostHog.
///
/// Nothing in the game talks to the SDK directly: every event goes through
/// [capture], [screen] or [setPersonProperties], which:
///   * do nothing until [init] has finished, so tests and early startup
///     never touch platform channels;
///   * stay silent when the network or the SDK misbehaves — analytics must
///     never break a move;
///   * can be recorded in tests through [debugSink].
///
/// Players are identified by a random id that lives on the device, never by
/// name, email or account: the game has none.
class Analytics {
  Analytics._();

  static const String projectToken =
      'phc_qdtXwoFEKAVnD3xo3AMWrtaTgWTsgE7tRyc5bYSkhar9';
  static const String host = 'https://us.i.posthog.com';

  static const String _distinctIdKey = 'analytics_distinct_id_v1';
  static const String _openedKey = 'analytics_opened_before_v1';

  static bool _ready = false;
  static bool _enabled = true;
  static bool _firstOpen = true;
  static bool _launchTracked = false;

  /// Prints every event to the debug console when true. Set from `main` in
  /// debug builds only.
  static bool verbose = false;

  /// Tests point this at a recorder to see events without a device or network.
  @visibleForTesting
  static AnalyticsSink? debugSink;

  static bool get isReady => _ready;
  static bool get enabled => _enabled;

  /// Starts PostHog once. Safe to call more than once; never throws.
  ///
  /// Pass the player's saved choice as [enabled]; when false the SDK is not
  /// even started, so nothing leaves the device.
  static Future<void> init({bool enabled = true}) async {
    _enabled = enabled;
    if (!enabled || _ready) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      var id = prefs.getString(_distinctIdKey) ?? '';
      if (id.isEmpty) {
        id = _newId();
        await prefs.setString(_distinctIdKey, id);
      }
      _firstOpen = prefs.getBool(_openedKey) != true;
      await prefs.setBool(_openedKey, true);

      final config = PostHogConfig(projectToken);
      config.host = host;
      config.captureApplicationLifecycleEvents = true;
      config.preloadFeatureFlags = false;
      config.sendFeatureFlagEvent = false;
      config.surveys = false;
      config.sessionReplay = false;
      config.capturePushNotificationSubscriptions = false;
      config.capturePushNotificationOpened = false;
      await Posthog().setup(config);

      final platform = defaultTargetPlatform.name;
      final locale = PlatformDispatcher.instance.locale.toLanguageTag();
      await Posthog().identify(
        userId: id,
        userProperties: {
          'platform': platform,
          'locale': locale,
          'first_open': _firstOpen,
        },
        userPropertiesSetOnce: {
          'installed_at': DateTime.now().toUtc().toIso8601String(),
        },
      );
      await Posthog().register('platform', platform);
      await Posthog().register('locale', locale);
      _ready = true;
    } catch (error) {
      // No analytics is better than a game that will not start.
      debugPrint('Analytics init failed: $error');
    }
  }

  /// The once-per-launch event that opens every funnel. Call after [init].
  static void trackLaunch() {
    if (!_enabled || !_ready || _launchTracked) return;
    _launchTracked = true;
    capture('game_launched', {
      'first_open': _firstOpen,
      'platform': defaultTargetPlatform.name,
      'locale': PlatformDispatcher.instance.locale.toLanguageTag(),
      'build_mode': kReleaseMode
          ? 'release'
          : kProfileMode
          ? 'profile'
          : 'debug',
    });
  }

  /// Turns tracking on or off from Settings. Off also stops the native SDK.
  static Future<void> setEnabled(bool value) async {
    if (value == _enabled) return;
    _enabled = value;
    if (value) {
      if (debugSink == null) {
        if (!_ready) {
          await init(enabled: true);
        }
        if (_ready) {
          try {
            await Posthog().optIn();
          } catch (_) {}
        }
      }
      capture('analytics_opted_in');
      return;
    }
    capture('analytics_opted_out');
    if (_ready && debugSink == null) {
      try {
        await Posthog().flush();
        await Posthog().optOut();
      } catch (_) {}
    }
  }

  /// Records one event. Null values are dropped so PostHog never receives a
  /// property it cannot store.
  static void capture(
    String event, [
    Map<String, Object?> properties = const {},
  ]) {
    final sink = debugSink;
    if (sink != null) {
      sink(event, Map<String, Object?>.unmodifiable(properties));
      return;
    }
    if (!_enabled || !_ready) return;
    if (verbose) debugPrint('analytics: $event $properties');
    unawaited(
      Posthog()
          .capture(eventName: event, properties: _clean(properties))
          .then<void>((_) {}, onError: (Object _) {}),
    );
  }

  /// Records a screen view (`$screen` in PostHog).
  static void screen(
    String name, [
    Map<String, Object?> properties = const {},
  ]) {
    final sink = debugSink;
    if (sink != null) {
      sink(r'$screen', {r'$screen_name': name, ...properties});
      return;
    }
    if (!_enabled || !_ready) return;
    if (verbose) debugPrint('analytics: screen $name $properties');
    unawaited(
      Posthog()
          .screen(screenName: name, properties: _clean(properties))
          .then<void>((_) {}, onError: (Object _) {}),
    );
  }

  /// Updates the anonymous person profile (for "who am I dealing with"
  /// breakdowns, not for counting events).
  static void setPersonProperties(Map<String, Object?> properties) {
    if (debugSink != null || !_enabled || !_ready) return;
    final cleaned = _clean(properties);
    if (cleaned.isEmpty) return;
    unawaited(
      Posthog()
          .setPersonProperties(userPropertiesToSet: cleaned)
          .then<void>((_) {}, onError: (Object _) {}),
    );
  }

  /// Sends an uncaught error to PostHog's error tracking as `$exception`.
  static void captureException(
    Object error,
    StackTrace? stack, {
    String context = 'app',
  }) {
    if (debugSink != null) return;
    if (!_enabled || !_ready) return;
    if (verbose) debugPrint('analytics: exception [$context] $error');
    unawaited(
      Posthog()
          .captureException(
            error: error,
            stackTrace: stack,
            properties: {'handled': false, 'source': context},
          )
          .then<void>((_) {}, onError: (Object _) {}),
    );
  }

  static Map<String, Object> _clean(Map<String, Object?> properties) {
    final cleaned = <String, Object>{};
    properties.forEach((key, value) {
      if (value != null) cleaned[key] = value;
    });
    return cleaned;
  }

  static String _newId() {
    final random = Random.secure();
    final buffer = StringBuffer();
    for (var i = 0; i < 16; i++) {
      buffer.write(random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }

  @visibleForTesting
  static void resetForTest() {
    debugSink = null;
    verbose = false;
    _ready = false;
    _enabled = true;
    _firstOpen = true;
    _launchTracked = false;
  }
}
