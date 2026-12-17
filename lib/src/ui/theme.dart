/// Gameloss look: sagebrush greens, rust and sky, readable outdoors.
library;

import 'package:material_ui/material_ui.dart';

import '../engine/deadlines.dart';

abstract final class Palette {
  static const pine = Color(0xFF3D5A40);
  static const sage = Color(0xFF8FA58A);
  static const rust = Color(0xFFB5652B);
  static const sky = Color(0xFF4F7A94);
  static const sand = Color(0xFFF6F4EC);
  static const ink = Color(0xFF1F2A1E);

  static const calm = Color(0xFF2E7D4F);
  static const soon = Color(0xFFC77C0E);
  static const urgent = Color(0xFFC0392B);
  static const overdue = Color(0xFF8E1B10);
}

/// Colour for a deadline's countdown.
Color urgencyColor(Urgency u, ColorScheme scheme) => switch (u) {
  Urgency.calm => Palette.calm,
  Urgency.soon => Palette.soon,
  Urgency.urgent => Palette.urgent,
  Urgency.overdue => Palette.overdue,
  Urgency.none => scheme.outline,
};

ThemeData gamelossTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: Palette.pine,
        brightness: brightness,
      ).copyWith(
        primary: dark ? const Color(0xFFA9C8A6) : Palette.pine,
        secondary: dark ? const Color(0xFFE9A06A) : Palette.rust,
        tertiary: dark ? const Color(0xFF9CC3DB) : Palette.sky,
        surface: dark ? const Color(0xFF151A14) : Palette.sand,
      );
  final base = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: 'Roboto',
    brightness: brightness,
  );
  return base.copyWith(
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 1,
      centerTitle: false,
      titleTextStyle: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: dark ? const Color(0xFF1E251D) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      margin: EdgeInsets.zero,
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      filled: true,
      fillColor: dark ? const Color(0xFF1E251D) : Colors.white,
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: dark ? const Color(0xFF1B2219) : Colors.white,
      indicatorColor: scheme.primaryContainer,
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant.withValues(alpha: 0.6),
      space: 1,
    ),
  );
}
