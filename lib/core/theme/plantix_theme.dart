import 'package:flutter/material.dart';

/// Hệ thống thiết kế chuẩn Material Design 3 (https://m3.material.io/)
/// kết hợp bảng màu & thẩm mỹ ứng dụng nông nghiệp thông minh Enfarm Việt Nam:
/// - Primary: Enfarm Deep Forest Green (#1B6B3A)
/// - Surface Hierarchy M3: #F4F7F4 (canvas) -> #FFFFFF (cards) -> #EDF2ED (tonal)
/// - Tertiary: Warm Harvest Amber (#C87A19)
class PlantixTheme {
  PlantixTheme._();

  // Brand Greens (Enfarm Forest Green + M3 Tonal Roles)
  static const Color primary = Color(0xFF1B6B3A);
  static const Color primaryDark = Color(0xFF0E4725);
  static const Color primaryLight = Color(0xFF2E8B57);
  static const Color primaryTint = Color(0xFFD9F3E1);
  static const Color onPrimaryContainer = Color(0xFF052411);

  // Enfarm Hero Gradient
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF104926),
      Color(0xFF1B6B3A),
      Color(0xFF29854D),
    ],
  );

  // Material 3 Surface Hierarchy
  static const Color background = Color(0xFFF4F7F4);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFEDF2ED);
  static const Color surfaceContainer = Color(0xFFE4ECE5);
  static const Color border = Color(0xFFD8E3DA);

  // Text Hierarchy
  static const Color textPrimary = Color(0xFF122118);
  static const Color textSecondary = Color(0xFF4F6256);
  static const Color textMuted = Color(0xFF7E9185);

  // Semantic Accents (M3 Tonal Pairs)
  static const Color skyBlue = Color(0xFF1565C0);
  static const Color skyTint = Color(0xFFE6F2FF);
  static const Color amber = Color(0xFFC87A19);
  static const Color amberTint = Color(0xFFFFF3DF);
  static const Color coral = Color(0xFFC62828);
  static const Color coralTint = Color(0xFFFDECEC);

  /// Bóng đổ mềm chuẩn M3 Level 1 cho thẻ Enfarm
  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: const Color(0xFF0E3B20).withValues(alpha: 0.05),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ];

  static ThemeData lightTheme() {
    const colorScheme = ColorScheme.light(
      primary: primary,
      onPrimary: Colors.white,
      primaryContainer: primaryTint,
      onPrimaryContainer: onPrimaryContainer,
      secondary: Color(0xFF3E6850),
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFDCEEE2),
      onSecondaryContainer: Color(0xFF0E291A),
      tertiary: amber,
      onTertiary: Colors.white,
      tertiaryContainer: amberTint,
      onTertiaryContainer: Color(0xFF3D2200),
      surface: background,
      onSurface: textPrimary,
      surfaceContainerLowest: surface,
      surfaceContainerLow: surfaceSubtle,
      surfaceContainer: surfaceContainer,
      outline: Color(0xFF718378),
      outlineVariant: border,
      error: coral,
      onError: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 21,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: primaryTint,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            color: selected ? primaryDark : textSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 23,
            color: selected ? primaryDark : textSecondary,
          );
        }),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: border, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          side: const BorderSide(color: border, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: primaryTint,
        side: const BorderSide(color: border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        labelStyle: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceSubtle,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: primary, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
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
