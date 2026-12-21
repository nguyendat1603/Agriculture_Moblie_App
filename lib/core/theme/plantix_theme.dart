import 'package:flutter/material.dart';

/// Hệ thống thiết kế Organic Editorial — Mầm Xanh (Material Design 3):
/// - Primary: Deep Organic Green (#1F5E3B) & Leaf (#2E7D52)
/// - Canvas & Surface: Warm Crisp Off-White (#FAFBF9) -> Card (#FFFFFF) -> Subtle (#F2F5F2)
/// - Hairline Borders: Whisper-thin (#E6EBE7) & Input (#DCE3DE)
/// - Typography: Crisp Charcoal Ink (#18221D / #4D5B53 / #7D8B83)
class PlantixTheme {
  PlantixTheme._();

  // Brand Greens (Organic Editorial — restrained, timeless)
  static const Color primary = Color(0xFF1F5E3B);
  static const Color primaryDark = Color(0xFF133E26);
  static const Color primaryLeaf = Color(0xFF2E7D52);
  static const Color primaryLight = primaryLeaf;
  static const Color primaryTint = Color(0xFFECF4EF);
  static const Color primaryBorder = Color(0xFFCFE2D6);
  static const Color onPrimaryContainer = Color(0xFF0F2D1C);

  // Highlighted Agronomy Sage Surface
  static const Color sageBg = Color(0xFFECF4EF);
  static const Color sageBorder = Color(0xFFCFE2D6);

  // Unified Botanical Accent (no clashing neon teal)
  static const Color emerald = Color(0xFF1F5E3B);
  static const Color emeraldTint = Color(0xFFECF4EF);
  static const Color emeraldSurface = Color(0xFFF3F8F5);
  static const Color emeraldBorder = Color(0xFFCFE2D6);

  // Hero Gradients (restrained, elegant forest tones)
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF17472C),
      Color(0xFF1F5E3B),
    ],
  );

  static const LinearGradient emeraldHeroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF17472C),
      Color(0xFF1F5E3B),
    ],
  );

  // Material 3 Surface Hierarchy
  static const Color background = Color(0xFFFAFBF9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF2F5F2);
  static const Color surfaceMuted = Color(0xFFEBF0EC);
  static const Color surfaceContainer = Color(0xFFE6ECE7);
  static const Color border = Color(0xFFE6EBE7);
  static const Color inputBorder = Color(0xFFDCE3DE);

  // Text Hierarchy (Crisp Charcoal Ink)
  static const Color textPrimary = Color(0xFF18221D);
  static const Color textSecondary = Color(0xFF4D5B53);
  static const Color textMuted = Color(0xFF7D8B83);

  // Semantic & Earthy Status Pairs
  static const Color healthy = Color(0xFF1F7A47);
  static const Color healthyText = Color(0xFF134E2E);
  static const Color healthyTint = Color(0xFFECF4EF);

  static const Color skyBlue = Color(0xFF1D4ED8);
  static const Color skyTint = Color(0xFFEFF6FF);

  static const Color amber = Color(0xFFB45309);
  static const Color amberText = Color(0xFF78350F);
  static const Color amberTint = Color(0xFFFEF6E7);
  static const Color amberAccent = Color(0xFFF5C869);

  static const Color coral = Color(0xFFB91C1C);
  static const Color coralText = Color(0xFF7F1D1D);
  static const Color coralTint = Color(0xFFFEF2F2);

  static const Color soilOlive = Color(0xFF556134);
  static const Color soilOliveTint = Color(0xFFF3F5EC);

  /// Bóng đổ mềm chuẩn Organic Editorial cho thẻ nổi
  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: const Color(0xFF122118).withValues(alpha: 0.035),
          blurRadius: 12,
          offset: const Offset(0, 2),
        ),
      ];

  /// Thẻ trắng viền hairline 1px + bóng đổ nhẹ (radius 20 mặc định)
  static BoxDecoration cardDecoration({
    double radius = 20,
    Color color = surface,
    Color borderColor = border,
    bool elevated = true,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor, width: 1),
      boxShadow: elevated ? cardShadow : null,
    );
  }

  /// Thẻ nông học nổi bật nền sage (#ECF4EF) + viền #CFE2D6
  static BoxDecoration sageCardDecoration({double radius = 18}) {
    return BoxDecoration(
      color: sageBg,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: sageBorder, width: 1),
    );
  }

  /// Viên thuốc kính mờ (Enfarm liquid-glass grammar) đặt trên nền hero gradient
  static BoxDecoration glassPillDecoration({double radius = 999}) {
    return BoxDecoration(
      color: Colors.white.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: Colors.white.withValues(alpha: 0.28),
        width: 1,
      ),
    );
  }

  /// Khung biểu tượng squircle/circle 40-44px có viền đồng màu
  static BoxDecoration iconBadgeDecoration({
    Color fill = emeraldTint,
    Color borderColor = emeraldBorder,
    double radius = 14,
  }) {
    return BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor, width: 1),
    );
  }

  /// Kiểu chữ nhỏ gọn, đậm nét cho status pill / badge
  static TextStyle pillTextStyle({Color color = textPrimary}) {
    return TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: color,
      height: 1.2,
    );
  }

  /// Kiểu chữ số thẳng hàng (tabular figures) cho chỉ số pH/EC, NPK, chi phí
  static TextStyle tabularValueStyle({
    double fontSize = 16,
    Color color = textPrimary,
    FontWeight fontWeight = FontWeight.w800,
  }) {
    return TextStyle(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static ThemeData lightTheme() {
    const colorScheme = ColorScheme.light(
      primary: primary,
      onPrimary: Colors.white,
      primaryContainer: primaryTint,
      onPrimaryContainer: onPrimaryContainer,
      secondary: emerald,
      onSecondary: Colors.white,
      secondaryContainer: emeraldTint,
      onSecondaryContainer: onPrimaryContainer,
      tertiary: amber,
      onTertiary: Colors.white,
      tertiaryContainer: amberTint,
      onTertiaryContainer: amberText,
      surface: background,
      onSurface: textPrimary,
      onSurfaceVariant: textSecondary,
      surfaceContainerLowest: surface,
      surfaceContainerLow: surfaceSubtle,
      surfaceContainer: surfaceContainer,
      outline: textMuted,
      outlineVariant: border,
      error: coral,
      onError: Colors.white,
    );

    const textTheme = TextTheme(
      headlineSmall: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.4,
        color: textPrimary,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
        color: textPrimary,
      ),
      titleMedium: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.2,
        color: textPrimary,
      ),
      titleSmall: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: textPrimary,
      ),
      bodyLarge: TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
        height: 1.45,
        color: textSecondary,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        height: 1.45,
        color: textSecondary,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: textMuted,
      ),
      labelLarge: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        color: textPrimary,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: textSecondary,
      ),
      labelSmall: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: textMuted,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      textTheme: textTheme,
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
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: primaryTint,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            letterSpacing: -0.1,
            color: selected ? primary : textMuted,
            overflow: TextOverflow.ellipsis,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? primary : textMuted,
          );
        }),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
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
            borderRadius: BorderRadius.circular(16),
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
          backgroundColor: surface,
          side: const BorderSide(color: inputBorder, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceSubtle,
        selectedColor: emerald,
        secondarySelectedColor: primary,
        checkmarkColor: Colors.white,
        side: const BorderSide(color: inputBorder, width: 1),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        labelStyle: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: textSecondary,
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return primary;
            }
            return surfaceSubtle;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return Colors.white;
            }
            return textSecondary;
          }),
          side: WidgetStateProperty.all(
            const BorderSide(color: inputBorder, width: 1),
          ),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          textStyle: WidgetStateProperty.all(
            const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceSubtle,
        hintStyle: const TextStyle(
          color: textMuted,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: inputBorder, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: inputBorder, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: emerald, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: coral, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: coral, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: emerald,
        inactiveTrackColor: surfaceMuted,
        thumbColor: primary,
        overlayColor: emerald.withValues(alpha: 0.14),
        trackHeight: 4,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
