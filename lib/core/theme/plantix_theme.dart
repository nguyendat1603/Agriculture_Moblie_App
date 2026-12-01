import 'package:flutter/material.dart';

/// Bảng màu tối giản, thoáng mắt theo nguyên mẫu Plantix.
/// Ưu tiên nền sáng sạch (#F6F8F7), thẻ trắng tinh (#FFFFFF) và màu xanh lục nhận diện (#008744).
class PlantixTheme {
  PlantixTheme._();

  // Brand Greens
  static const Color primary = Color(0xFF008744);
  static const Color primaryDark = Color(0xFF006633);
  static const Color primaryLight = Color(0xFF12A150);
  static const Color primaryTint = Color(0xFFEAF7EF);

  // Neutral Surfaces
  static const Color background = Color(0xFFF6F8F7);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF0F4F1);
  static const Color border = Color(0xFFE5ECE7);

  // Text
  static const Color textPrimary = Color(0xFF14241B);
  static const Color textSecondary = Color(0xFF5A6B60);
  static const Color textMuted = Color(0xFF8A9A90);

  // Semantic Accents
  static const Color skyBlue = Color(0xFF1976D2);
  static const Color skyTint = Color(0xFFEBF4FF);
  static const Color amber = Color(0xFFD97706);
  static const Color amberTint = Color(0xFFFFF6E5);
  static const Color coral = Color(0xFFD32F2F);
  static const Color coralTint = Color(0xFFFDECEC);

  static ThemeData lightTheme() {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: background,
      colorScheme: const ColorScheme.light(
        primary: primary,
        onPrimary: Colors.white,
        secondary: primaryLight,
        onSecondary: Colors.white,
        surface: surface,
        onSurface: textPrimary,
        error: coral,
        outline: border,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: border, width: 1),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: border,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
