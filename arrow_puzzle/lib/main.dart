import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'services/ad_service.dart';
import 'services/analytics.dart';
import 'services/app_state.dart';
import 'services/notification_service.dart';
import 'services/sound_service.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Analytics.verbose = kDebugMode;
  final state = AppState.instance;
  await state.load();
  await Analytics.init(enabled: state.analyticsOn);
  Analytics.trackLaunch();

  // Uncaught errors go to PostHog error tracking (and still print as usual).
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    Analytics.captureException(
      details.exception,
      details.stack,
      context: 'flutter_framework',
    );
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    Analytics.captureException(error, stack, context: 'uncaught');
    return false;
  };

  // One profile snapshot per launch, so funnels can be filtered by progress.
  Analytics.setPersonProperties({
    'levels_cleared': state.clearedLevels,
    'total_stars': state.totalStars,
    'crowns': state.crowns,
    'coins': state.coins,
    'streak': state.streak,
    'cast_owned': state.castOwnedCount,
    'equipped_cast': state.equippedCast,
    'tutorial_seen': state.tutorialSeen,
  });
  // Topped up in the background: the daily reminder holds a two-week horizon.
  unawaited(
    NotificationService.instance.sync(enabled: AppState.instance.remindersOn),
  );
  unawaited(SoundService.syncMusic());
  AdService().bootstrap();
  runApp(const ArrowPuzzleApp());
}

class ArrowPuzzleApp extends StatelessWidget {
  const ArrowPuzzleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Arrow Girls: Beauty Puzzle',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const HomeScreen(),
    );
  }
}
