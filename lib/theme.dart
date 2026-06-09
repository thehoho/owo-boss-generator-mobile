// lib/theme.dart
import 'package:flutter/material.dart';

class AppTheme {
  // Core colours
  static const bg      = Color(0xFF0D1117);
  static const panel   = Color(0xFF161B22);
  static const panel2  = Color(0xFF1C2230);
  static const accent  = Color(0xFF7C5CFF);
  static const acc2    = Color(0xFF58A6FF);
  static const green   = Color(0xFF3FB950);
  static const danger  = Color(0xFFF85149);
  static const border  = Color(0xFF30363D);
  static const textPri = Color(0xFFE6EDF3);
  static const textMut = Color(0xFF7D8590);
  static const gold    = Color(0xFFD4A017);

  static ThemeData get dark => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: bg,
    colorScheme: const ColorScheme.dark(
      primary:   accent,
      secondary: acc2,
      surface:   panel,
      error:     danger,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: bg,
      foregroundColor: textPri,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: textPri,
        fontSize: 18,
        fontWeight: FontWeight.bold,
      ),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: Color(0xFFFFFFFF),
      unselectedLabelColor: textMut,
      indicatorColor: accent,
      dividerColor: border,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: panel2,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: accent, width: 1.5),
      ),
      labelStyle: const TextStyle(color: textMut),
      hintStyle:  const TextStyle(color: textMut),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
      ),
    ),
    cardTheme: CardThemeData(
      color: panel,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: border),
      ),
      margin: const EdgeInsets.symmetric(vertical: 6),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: panel2,
      selectedColor: accent.withValues(alpha: 0.3),
      labelStyle: const TextStyle(color: textPri, fontSize: 12),
      side: const BorderSide(color: border),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    ),
    textTheme: const TextTheme(
      headlineMedium: TextStyle(color: textPri, fontWeight: FontWeight.bold),
      titleMedium: TextStyle(color: textPri, fontWeight: FontWeight.w600),
      bodyMedium: TextStyle(color: textPri),
      bodySmall: TextStyle(color: textMut),
      labelMedium: TextStyle(color: textMut),
    ),
    dividerTheme: const DividerThemeData(color: border, thickness: 1),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: panel2,
      contentTextStyle: const TextStyle(color: textPri),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
