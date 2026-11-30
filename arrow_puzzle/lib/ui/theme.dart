import 'package:flutter/material.dart';

/// Warm paper, ink arrows, one coral accent. Everything stays quiet so the
/// board is the loudest thing on screen.
class AppColors {
  static const paper = Color(0xFFF7F3EB);
  static const paperDeep = Color(0xFFEFE8DB);
  static const surface = Color(0xFFFFFDF9);
  static const ink = Color(0xFF1F2A44);
  static const inkSoft = Color(0xFF48536B);
  static const muted = Color(0xFF9AA0AE);
  static const line = Color(0xFFE4DDD0);
  static const accent = Color(0xFFE0663F);
  static const accentSoft = Color(0xFFF6DDD3);
  static const gold = Color(0xFFE8B23C);
  static const success = Color(0xFF4F8A6D);
}

ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.accent,
      brightness: Brightness.light,
      surface: AppColors.surface,
    ),
    scaffoldBackgroundColor: AppColors.paper,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.ink,
      contentTextStyle: TextStyle(color: Colors.white, fontSize: 14),
      behavior: SnackBarBehavior.floating,
      elevation: 0,
    ),
  );
}

const kTitleStyle = TextStyle(
  fontSize: 32,
  fontWeight: FontWeight.w800,
  letterSpacing: -1.0,
  height: 1.05,
);

const kLabelStyle = TextStyle(
  fontSize: 11,
  fontWeight: FontWeight.w700,
  letterSpacing: 1.6,
  color: AppColors.muted,
);
