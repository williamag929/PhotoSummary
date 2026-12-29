import 'package:flutter/material.dart';

abstract final class AppColors {
  /// Only for what comes next or is still pending. Nothing else may use it.
  static const next = Color(0xFFFF6A13);
  static const ink = Color(0xFF1E2725);
  static const muted = Color(0xFF55605C);
  static const surface = Color(0xFFE8ECEA);
}

const _title = TextStyle(
  fontFamily: 'BarlowSemiCondensed',
  fontWeight: FontWeight.w700,
  height: 1.05,
  color: AppColors.ink,
);

ThemeData buildTheme() => ThemeData(
  fontFamily: 'Barlow',
  scaffoldBackgroundColor: Colors.white,
  colorScheme: const ColorScheme.light(
    primary: AppColors.ink,
    onPrimary: Colors.white,
    secondary: AppColors.ink,
    surface: Colors.white,
    onSurface: AppColors.ink,
  ),
  textTheme: TextTheme(
    displayLarge: _title.copyWith(fontSize: 48),
    displayMedium: _title.copyWith(fontSize: 40),
    headlineLarge: _title.copyWith(fontSize: 32),
    titleLarge: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: AppColors.ink),
    bodyLarge: const TextStyle(fontSize: 19, height: 1.35, letterSpacing: 0, color: AppColors.ink),
    bodyMedium: const TextStyle(fontSize: 17, height: 1.35, letterSpacing: 0, color: AppColors.muted),
    labelLarge: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: AppColors.ink),
  ),
);
