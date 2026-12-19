import 'package:flutter/material.dart';

abstract final class PrepColors {
  static const cream = Color(0xFFF8F3E7);
  static const creamDark = Color(0xFFEEE3CB);
  static const green = Color(0xFF14532D);
  static const greenDark = Color(0xFF0B3D24);
  static const greenSoft = Color(0xFFDCFCE7);
  static const amber = Color(0xFFF59E0B);
  static const amberSoft = Color(0xFFFEF3C7);
  static const ink = Color(0xFF1C2420);
  static const muted = Color(0xFF68736B);
  static const border = Color(0xFFE2D8BE);
  static const red = Color(0xFFDC2626);
  static const redSoft = Color(0xFFFEE2E2);
}

Color colorFromHex(String hex) {
  final value = hex.replaceFirst('#', '');
  return Color(int.parse('FF$value', radix: 16));
}

ThemeData prepTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: PrepColors.green,
        brightness: Brightness.light,
      ).copyWith(
        primary: PrepColors.green,
        onPrimary: Colors.white,
        secondary: PrepColors.amber,
        surface: Colors.white,
        onSurface: PrepColors.ink,
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: PrepColors.cream,
    appBarTheme: const AppBarTheme(
      backgroundColor: PrepColors.cream,
      foregroundColor: PrepColors.ink,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: PrepColors.border),
      ),
      margin: EdgeInsets.zero,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: PrepColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: PrepColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: PrepColors.green, width: 1.6),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: PrepColors.green,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: PrepColors.green,
        minimumSize: const Size(0, 52),
        side: const BorderSide(color: PrepColors.green),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: PrepColors.greenSoft,
      side: const BorderSide(color: PrepColors.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      labelStyle: const TextStyle(fontWeight: FontWeight.w700),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: PrepColors.greenSoft,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w600,
          color: states.contains(WidgetState.selected)
              ? PrepColors.green
              : PrepColors.muted,
        ),
      ),
    ),
  );
}
