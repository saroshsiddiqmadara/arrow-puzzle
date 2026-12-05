import 'dart:async';

import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'services/app_state.dart';
import 'services/ad_service.dart';
import 'services/notification_service.dart';
import 'services/sound_service.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppState.instance.load();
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