import 'package:flutter/material.dart';

class AppColors {
  static const Color navy = Color(0xFF1E1B4B); // Deep FinTech Indigo
  static const Color royalBlue = Color(0xFF312E81); // Rich Indigo-Violet
  static const Color accentBlue = Color(0xFF2563EB); // Electric Sapphire
  static const Color violet = Color(0xFF7C3AED); // Vibrant Violet
  static const Color cyan = Color(0xFF06B6D4); // Bright Cyan
  static const Color surfaceBg = Color(0xFFF1F5FD); // Soft Cool Canvas
  static const Color cardBg = Colors.white;
  static const Color success = Color(0xFF059669); // Rich Emerald
  static const Color warning = Color(0xFFD97706); // Warm Amber
  static const Color danger = Color(0xFFE11D48); // Crisp Rose Red
  static const Color gold = Color(0xFFF59E0B); // Bright Gold
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);
  static const Color border = Color(0xFFE2E8F0);
}

class AppTheme {
  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.accentBlue,
      primary: AppColors.accentBlue,
      secondary: AppColors.violet,
      surface: AppColors.surfaceBg,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.surfaceBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: AppColors.cardBg,
        elevation: 2,
        shadowColor: const Color(0x1A1E1B4B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE5ECF8)),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.accentBlue, width: 1.8),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accentBlue,
          foregroundColor: Colors.white,
          elevation: 2,
          shadowColor: AppColors.accentBlue.withValues(alpha: 0.35),
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButtonThemeData().style ??
            OutlinedButton.styleFrom(
              foregroundColor: AppColors.navy,
              minimumSize: const Size.fromHeight(48),
              side: const BorderSide(color: AppColors.accentBlue, width: 1.3),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
      ),
    );
  }
}
