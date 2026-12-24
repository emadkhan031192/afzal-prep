import 'package:flutter/material.dart';

abstract final class PrepColors {
  static const cream = Color(0xFFF6F1E3);
  static const creamDark = Color(0xFFEDE3CC);
  static const green = Color(0xFF14532D);
  static const greenBright = Color(0xFF1B6B3A);
  static const greenSoft = Color(0xFFDCEFE0);
  static const navy = Color(0xFF1C1B2E);
  static const navyBright = Color(0xFF2B3A9E);
  static const teal = Color(0xFF0F4C5C);
  static const gold = Color(0xFFCAA84B);
  static const goldSoft = Color(0xFFFFF3C4);
  static const ink = Color(0xFF231F20);
  static const mint = Color(0xFF5ABF93);
  static const muted = Color(0xFF6B7268);
  static const border = Color(0xFFE4DCC4);
  static const red = Color(0xFFC0392B);
  static const redSoft = Color(0xFFFDECEA);
  static const purple = Color(0xFF6D28A8);
  // Exact OMR reference palette (user flowchart D2 جوابی شیٹ).
  static const omrNavy = Color(0xFF252B8F);
  static const omrNavyDark = Color(0xFF1E2478);
  static const omrBackground = Color(0xFFE7E9F6);
  static const omrBorder = Color(0xFFB9BEE6);
  static const omrGold = Color(0xFFCAA84B);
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
        secondary: PrepColors.gold,
        surface: Colors.white,
        onSurface: PrepColors.ink,
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: PrepColors.cream,
    textTheme: const TextTheme(
      titleLarge: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
      titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      titleSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      bodyLarge: TextStyle(fontSize: 15, height: 1.45),
      bodyMedium: TextStyle(fontSize: 13.5, height: 1.4),
      bodySmall: TextStyle(fontSize: 12, height: 1.35),
      labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
    ),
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
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: PrepColors.border),
      ),
      margin: EdgeInsets.zero,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: PrepColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: PrepColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: PrepColors.green, width: 1.6),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: PrepColors.green,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: PrepColors.green,
        minimumSize: const Size(0, 46),
        side: const BorderSide(color: PrepColors.green),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: PrepColors.greenSoft,
      disabledColor: const Color(0xFFF1EAD8),
      checkmarkColor: PrepColors.green,
      side: const BorderSide(color: PrepColors.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      // Explicit ink: Material defaults rendered chip labels white-on-white
      // on the user's phone (Custom Test screenshot, 2026-12-22).
      labelStyle: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: PrepColors.ink,
      ),
      secondaryLabelStyle: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w800,
        color: PrepColors.ink,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: PrepColors.greenSoft,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 11.5,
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
