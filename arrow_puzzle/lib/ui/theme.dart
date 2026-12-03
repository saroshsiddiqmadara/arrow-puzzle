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
  static const danger = Color(0xFFD2372B);
}

/// Vivid, mutually distinct arrow colours. Every arrow gets one so the board
/// reads as a handful of playful pieces instead of one navy mass, while the
/// whole set still sits comfortably on warm paper.
const List<Color> kArrowColors = [
  Color(0xFFE0663F), // coral
  Color(0xFF3B6FD8), // cobalt
  Color(0xFF2E9A6B), // emerald
  Color(0xFFD98A1F), // amber
  Color(0xFF8A4DA8), // plum
  Color(0xFF2B8E9E), // teal
  Color(0xFFC9496F), // rose
  Color(0xFF6B6ED6), // periwinkle
];

/// Stable colour for one arrow: the same piece keeps its colour across
/// rebuilds, taps and the exit animation, and neighbours rarely match.
Color arrowColorFor({required int id, required int row, required int col}) {
  final n = kArrowColors.length;
  return kArrowColors[(id * 5 + row * 3 + col * 7).abs() % n];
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

/// Per-world colour theme so each of the 10 worlds feels distinct while
/// preserving the warm, high-contrast editorial aesthetic.
class WorldPalette {
  const WorldPalette({
    required this.paper,
    required this.paperDeep,
    required this.surface,
    required this.accent,
    required this.accentSoft,
    required this.line,
  });

  final Color paper;
  final Color paperDeep;
  final Color surface;
  final Color accent;
  final Color accentSoft;
  final Color line;
}

const List<WorldPalette> kWorldPalettes = [
  // 0: Warm Paper + Coral
  WorldPalette(
    paper: Color(0xFFF7F3EB),
    paperDeep: Color(0xFFEFE8DB),
    surface: Color(0xFFFFFDF9),
    accent: Color(0xFFE0663F),
    accentSoft: Color(0xFFF6DDD3),
    line: Color(0xFFE4DDD0),
  ),
  // 1: Sage + Forest
  WorldPalette(
    paper: Color(0xFFF1F5F0),
    paperDeep: Color(0xFFE4ECE2),
    surface: Color(0xFFFAFDF9),
    accent: Color(0xFF3D7A5A),
    accentSoft: Color(0xFFD6E9DF),
    line: Color(0xFFD9E3D7),
  ),
  // 2: Sand + Amber
  WorldPalette(
    paper: Color(0xFFF9F3E6),
    paperDeep: Color(0xFFF0E5CE),
    surface: Color(0xFFFFFCF5),
    accent: Color(0xFFD4882A),
    accentSoft: Color(0xFFF7E4C8),
    line: Color(0xFFE8DCC4),
  ),
  // 3: Mist + Cobalt
  WorldPalette(
    paper: Color(0xFFEFF3F8),
    paperDeep: Color(0xFFE0E8F2),
    surface: Color(0xFFFAFCFF),
    accent: Color(0xFF3B6FD8),
    accentSoft: Color(0xFFD6E2F8),
    line: Color(0xFFD5DFEC),
  ),
  // 4: Lavender + Plum
  WorldPalette(
    paper: Color(0xFFF4EFF7),
    paperDeep: Color(0xFFE8DFF0),
    surface: Color(0xFFFCF9FE),
    accent: Color(0xFF854D9E),
    accentSoft: Color(0xFFE8D8F0),
    line: Color(0xFFE0D5E8),
  ),
  // 5: Clay + Terracotta
  WorldPalette(
    paper: Color(0xFFF7EFEA),
    paperDeep: Color(0xFFEDE0D8),
    surface: Color(0xFFFFFAF7),
    accent: Color(0xFFC9523B),
    accentSoft: Color(0xFFF4D8D2),
    line: Color(0xFFE6D6CD),
  ),
  // 6: Seafoam + Deep Teal
  WorldPalette(
    paper: Color(0xFFEEF5F4),
    paperDeep: Color(0xFFDFECEA),
    surface: Color(0xFFF9FDFC),
    accent: Color(0xFF2B7A78),
    accentSoft: Color(0xFFD1EAE8),
    line: Color(0xFFD3E3E1),
  ),
  // 7: Blush + Rose
  WorldPalette(
    paper: Color(0xFFF8EFF2),
    paperDeep: Color(0xFFEFE0E5),
    surface: Color(0xFFFFFAFC),
    accent: Color(0xFFC44D6E),
    accentSoft: Color(0xFFF5D6DF),
    line: Color(0xFFE8D5DC),
  ),
  // 8: Slate + Indigo
  WorldPalette(
    paper: Color(0xFFEEF0F7),
    paperDeep: Color(0xFFE0E4F0),
    surface: Color(0xFFFAFBFD),
    accent: Color(0xFF4A55A2),
    accentSoft: Color(0xFFD8DCF2),
    line: Color(0xFFD5DAE8),
  ),
  // 9: Parchment + Royal Bronze
  WorldPalette(
    paper: Color(0xFFF5F1E6),
    paperDeep: Color(0xFFEAE3CF),
    surface: Color(0xFFFFFDF7),
    accent: Color(0xFFB8862D),
    accentSoft: Color(0xFFF2E5C9),
    line: Color(0xFFE3DAC3),
  ),
];

WorldPalette worldPaletteFor(int worldIndex) =>
    kWorldPalettes[worldIndex.clamp(0, kWorldPalettes.length - 1)];
