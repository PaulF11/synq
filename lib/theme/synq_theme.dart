import 'package:flutter/material.dart';

class SynqTheme {
  static const primary = Color(0xFF5146D9);
  static const accent = Color(0xFF7C5CE7);
  static const ink = Color(0xFF171B35);
  static const slate = Color(0xFF687087);
  static const background = Color(0xFFF7F8FC);
  static const border = Color(0xFFE6E8F0);
  static const lightIndigo = Color(0xFFEEECFF);
  static const chartLavender = Color(0xFFCDC8FB);
  static const positive = Color(0xFF187B62);
  static const greenSurface = Color(0xFFE8F5EE);

  static ThemeData data() {
    final textTheme = Typography.material2021().black;
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        primary: primary,
        surface: Colors.white,
        onSurface: ink,
      ),
      textTheme: textTheme.apply(bodyColor: ink, displayColor: ink),
      dividerColor: border,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        hintStyle: const TextStyle(color: slate, fontSize: 13),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
          borderSide: const BorderSide(color: primary, width: 1.5),
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: border),
        ),
      ),
    );
  }
}
