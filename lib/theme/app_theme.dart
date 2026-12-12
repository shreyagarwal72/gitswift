import 'package:flutter/material.dart';

class AppColors {
  static const Color white = Color(0xFFFFFFFF);
  static const Color obsidian = Color(0xFF121212);
  static const Color obsidianSurface = Color(0xFF1E1E1E);
  static const Color orange = Color(0xFFFF6B00);
  static const Color orangeSoft = Color(0xFFFFF0E6);
  static const Color cardSurface = Color(0xFFF5F6F8);
  static const Color border = Color(0xFFE8EAED);
  static const Color textPrimary = Color(0xFF121212);
  static const Color textSecondary = Color(0xFF6B7280);

  // Git status colors
  static const Color mergedGreen = Color(0xFF16A34A);
  static const Color issuePurple = Color(0xFF7C3AED);
  static const Color dartBlue = Color(0xFF00B4AB);
}

class AppTheme {
  static final ValueNotifier<ThemeMode> themeMode =
      ValueNotifier(ThemeMode.light);

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.white,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.orange,
        primary: AppColors.orange,
        secondary: AppColors.obsidian,
        surface: AppColors.white,
      ),
      fontFamily: 'Roboto',
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.obsidian,
        foregroundColor: AppColors.white,
        elevation: 0,
      ),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.obsidian,
      colorScheme: ColorScheme.fromSeed(
        brightness: Brightness.dark,
        seedColor: AppColors.orange,
        primary: AppColors.orange,
        surface: AppColors.obsidianSurface,
      ),
      fontFamily: 'Roboto',
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.obsidian,
        foregroundColor: AppColors.white,
        elevation: 0,
      ),
    );
  }
}
