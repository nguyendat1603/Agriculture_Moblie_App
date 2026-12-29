import 'package:flutter/material.dart';

/// Hệ thống thiết kế Soft 3D Clay & Botanical Depth — Mầm Xanh (Material Design 3):
/// - Primary: Deep Botanical Green (#1F5E3B), Deep 3D Lip (#123C25), Emerald Glow (#2B8A57)
/// - Canvas & Surface: Clean Botanical Canvas (#F7F9F5) -> Clay Surface (#FFFFFF) -> Subtle (#EFF3EE)
/// - Hairline Borders: Crisp (#E3EAE4) & Input (#D6E0D8)
/// - Accents: Warm Amber (#D97706), Coral (#C62828), Charcoal Ink (#16221B)
class PlantixTheme {
  PlantixTheme._();

  // Brand Greens (Soft 3D Clay Botanical)
  static const Color primary = Color(0xFF1F5E3B);
  static const Color primaryDark = Color(0xFF123C25);
  static const Color primaryLip = Color(0xFF123C25);
  static const Color emeraldGlow = Color(0xFF2B8A57);
  static const Color primaryLeaf = emeraldGlow;
  static const Color primaryLight = emeraldGlow;
  static const Color primaryTint = Color(0xFFECF4EF);
  static const Color primaryBorder = Color(0xFFCDE1D5);
  static const Color onPrimaryContainer = Color(0xFF0F2D1C);

  // Tactile 3D Clay Lip Tokens
  static const Color tonalLip = Color(0xFFC6DFD0);
  static const Color surfaceLip = Color(0xFFD8E2DB);
  static const Color dangerLip = Color(0xFF8E1B1B);
  static const Color amberLip = Color(0xFFA35504);

  // Highlighted Agronomy Sage Surface
  static const Color sageBg = Color(0xFFECF4EF);
  static const Color sageBorder = Color(0xFFCDE1D5);

  // Unified Botanical Accent
  static const Color emerald = Color(0xFF1F5E3B);
  static const Color emeraldTint = Color(0xFFECF4EF);
  static const Color emeraldSurface = Color(0xFFF3F8F5);
  static const Color emeraldBorder = Color(0xFFCDE1D5);

  // Translucent Watery Liquid-Green Glass Tokens
  static const Color liquidEmerald = Color(0xFF1FAF68);
  static const Color liquidJade = Color(0xFF34D399);
  static const Color liquidAqua = Color(0xFF2DD4BF);
  static const Color liquidDeep = Color(0xFF0E6B42);
  static const Color liquidSurfaceTint = Color(0xFFDDF6E8);
  static const Color liquidFoam = Color(0xFFE9FFF3);
  static const Color liquidGlassBorder = Color(0x88FFFFFF);
  static const Color liquidGreenBorder = Color(0xFF9ADDC0);

  // Translucent Watery Liquid-Green Gradients (WCAG contrast-safe)
  static const LinearGradient liquidGreenHeroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xEB104B30),
      Color(0xE6186A42),
      Color(0xE01F8855),
    ],
    stops: [0.0, 0.52, 1.0],
  );

  static const LinearGradient liquidGreenGlassGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xDDF1FBF5),
      Color(0xD1DCF6E7),
      Color(0xCAE7F9EF),
    ],
    stops: [0.0, 0.55, 1.0],
  );

  static const LinearGradient liquidWaterTubeGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xCC5EEAD4),
      Color(0xDD22C579),
      Color(0xEC14804D),
    ],
    stops: [0.0, 0.45, 1.0],
  );

  // Sky / Ocean Blue Gentle-Wave Progress Tokens (xanh nước da trời)
  static const Color liquidOceanBlue = Color(0xFF0EA5E9);
  static const Color liquidSkyCrest = Color(0xFF7DD3FC);
  static const Color liquidOceanDeep = Color(0xFF0284C7);
  static const Color liquidOceanFoam = Color(0xFFE0F2FE);
  static const Color liquidOceanBorder = Color(0xFF93D8FA);
  static const Color liquidOceanInk = Color(0xFF075985);

  static const LinearGradient liquidOceanTubeGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xD97DD3FC),
      Color(0xEB0EA5E9),
      Color(0xF20284C7),
    ],
    stops: [0.0, 0.48, 1.0],
  );

  // Hero Gradients (sculpted deep forest tones with emerald light lift)
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF17492E),
      Color(0xFF1F5E3B),
      Color(0xFF28754B),
    ],
  );

  static const LinearGradient emeraldHeroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF17492E),
      Color(0xFF1F5E3B),
      Color(0xFF2B8A57),
    ],
  );

  // Material 3 & Clay Surface Hierarchy
  static const Color background = Color(0xFFF7F9F5);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFEFF3EE);
  static const Color surfaceMuted = Color(0xFFE7EDE6);
  static const Color surfaceContainer = Color(0xFFE3EAE4);
  static const Color border = Color(0xFFE3EAE4);
  static const Color inputBorder = Color(0xFFD6E0D8);

  // Text Hierarchy (Crisp Charcoal Ink)
  static const Color textPrimary = Color(0xFF16221B);
  static const Color textSecondary = Color(0xFF4B5B51);
  static const Color textMuted = Color(0xFF7A8A80);

  // Semantic & Earthy Status Pairs
  static const Color healthy = Color(0xFF1F7A47);
  static const Color healthyText = Color(0xFF124D2D);
  static const Color healthyTint = Color(0xFFECF4EF);

  static const Color skyBlue = Color(0xFF1D4ED8);
  static const Color skyTint = Color(0xFFEFF6FF);

  static const Color amber = Color(0xFFD97706);
  static const Color amberText = Color(0xFF8A4804);
  static const Color amberTint = Color(0xFFFEF6E7);
  static const Color amberAccent = Color(0xFFF5C869);

  static const Color coral = Color(0xFFC62828);
  static const Color coralText = Color(0xFF881818);
  static const Color coralTint = Color(0xFFFEF2F2);

  static const Color soilOlive = Color(0xFF556134);
  static const Color soilOliveTint = Color(0xFFF3F5EC);

  // Motion & Spring Tokens
  static const Duration pressDuration = Duration(milliseconds: 110);
  static const Duration fastSpringDuration = Duration(milliseconds: 140);
  static const Duration smoothDuration = Duration(milliseconds: 280);
  static const Curve springCurve = Curves.easeOutBack;
  static const Curve smoothCurve = Curves.easeOutCubic;

  /// Bóng đổ mềm Soft 3D Clay (ambient + contact + viền đáy đất sét nhẹ)
  static List<BoxShadow> clayCardShadows({
    Color tint = const Color(0xFF12261A),
  }) {
    return [
      BoxShadow(
        color: tint.withValues(alpha: 0.055),
        blurRadius: 18,
        spreadRadius: -2,
        offset: const Offset(0, 7),
      ),
      BoxShadow(
        color: tint.withValues(alpha: 0.035),
        blurRadius: 5,
        offset: const Offset(0, 2),
      ),
      BoxShadow(
        color: const Color(0xFFD5E0D8).withValues(alpha: 0.55),
        blurRadius: 0,
        offset: const Offset(0, 2),
      ),
    ];
  }

  /// Bóng đổ nổi cao Soft 3D Clay cho thanh điều hướng nổi / thanh công cụ / hộp nổi
  static List<BoxShadow> clayElevatedShadows({
    Color tint = const Color(0xFF12261A),
  }) {
    return [
      BoxShadow(
        color: tint.withValues(alpha: 0.095),
        blurRadius: 26,
        spreadRadius: -4,
        offset: const Offset(0, 12),
      ),
      BoxShadow(
        color: tint.withValues(alpha: 0.045),
        blurRadius: 8,
        offset: const Offset(0, 3),
      ),
      BoxShadow(
        color: const Color(0xFFCEDBD2).withValues(alpha: 0.65),
        blurRadius: 0,
        offset: const Offset(0, 2.5),
      ),
    ];
  }

  /// Tính màu gờ đáy 3D (physical lip) hài hòa từ màu mặt nút
  static Color clayButtonLipColor(Color faceColor) {
    if (faceColor == primary) return primaryLip;
    if (faceColor == primaryTint || faceColor == sageBg) return tonalLip;
    if (faceColor == surface || faceColor == Colors.white) return surfaceLip;
    if (faceColor == coral) return dangerLip;
    if (faceColor == amber) return amberLip;

    final hsl = HSLColor.fromColor(faceColor);
    final darkerLightness = (hsl.lightness - 0.13).clamp(0.08, 0.85);
    final richerSat = (hsl.saturation + 0.06).clamp(0.0, 1.0);
    return hsl
        .withLightness(darkerLightness)
        .withSaturation(richerSat)
        .toColor();
  }

  /// Trang trí thẻ Soft 3D Clay: mặt sáng nhẹ phía trên + viền mảnh + bóng 3D nhiều lớp
  static BoxDecoration soft3DDecoration({
    double radius = 22,
    Color color = surface,
    Color? borderColor,
    bool elevated = false,
    Gradient? gradient,
    List<BoxShadow>? shadows,
  }) {
    final resolvedGradient = gradient ??
        (color == surface
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFFFFFFF),
                  Color(0xFFFAFDFB),
                ],
              )
            : null);

    return BoxDecoration(
      color: resolvedGradient == null ? color : null,
      gradient: resolvedGradient,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ?? border,
        width: 1,
      ),
      boxShadow: shadows ??
          (elevated ? clayElevatedShadows() : clayCardShadows()),
    );
  }

  /// Bóng đổ mềm chuẩn Mầm Xanh cho thẻ nổi (tương thích ngược)
  static List<BoxShadow> get cardShadow => clayCardShadows();

  /// Thẻ trắng viền hairline 1px + bóng đổ Soft 3D nhẹ (radius 20 mặc định)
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
      boxShadow: elevated ? clayCardShadows() : null,
    );
  }

  /// Thẻ nông học nổi bật nền sage (#ECF4EF) + viền #CDE1D5 + bóng mềm nhẹ
  static BoxDecoration sageCardDecoration({double radius = 18}) {
    return BoxDecoration(
      color: sageBg,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: sageBorder, width: 1),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF1F5E3B).withValues(alpha: 0.045),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }

  /// Viên thuốc kính mờ đặt trên nền hero gradient
  static BoxDecoration glassPillDecoration({double radius = 999}) {
    return BoxDecoration(
      color: Colors.white.withValues(alpha: 0.17),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: Colors.white.withValues(alpha: 0.30),
        width: 1,
      ),
    );
  }

  /// Bóng đổ trong suốt ánh ngọc lục bảo cho bề mặt kính nước Liquid Green
  static List<BoxShadow> liquidGreenShadows({
    bool elevated = false,
    bool dark = false,
    Color? tint,
  }) {
    final glowColor = tint ?? (dark ? liquidDeep : liquidEmerald);
    return [
      BoxShadow(
        color: glowColor.withValues(alpha: dark ? (elevated ? 0.28 : 0.20) : (elevated ? 0.16 : 0.10)),
        blurRadius: elevated ? 24 : 16,
        spreadRadius: elevated ? -3 : -2,
        offset: Offset(0, elevated ? 10 : 6),
      ),
      BoxShadow(
        color: const Color(0xFF0E2B1C).withValues(alpha: dark ? 0.12 : 0.045),
        blurRadius: 6,
        offset: const Offset(0, 2),
      ),
      BoxShadow(
        color: (dark ? liquidJade : liquidGreenBorder)
            .withValues(alpha: dark ? 0.22 : 0.45),
        blurRadius: 0,
        offset: Offset(0, elevated ? 2.0 : 1.5),
      ),
    ];
  }

  /// Trang trí tĩnh cho bề mặt kính xanh lá trong suốt dạng nước (Liquid Green Glass)
  static BoxDecoration liquidGreenDecoration({
    double radius = 22,
    bool dark = false,
    bool elevated = false,
    Color? borderColor,
    Gradient? gradient,
  }) {
    return BoxDecoration(
      gradient: gradient ??
          (dark ? liquidGreenHeroGradient : liquidGreenGlassGradient),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ??
            (dark
                ? Colors.white.withValues(alpha: 0.28)
                : liquidGreenBorder.withValues(alpha: 0.85)),
        width: 1.15,
      ),
      boxShadow: liquidGreenShadows(elevated: elevated, dark: dark),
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
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF12261A).withValues(alpha: 0.04),
          blurRadius: 8,
          offset: const Offset(0, 3),
        ),
      ],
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
      secondary: emeraldGlow,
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
        height: 1.42,
        color: textSecondary,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        height: 1.42,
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
      splashFactory: InkSparkle.splashFactory,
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
        selectedColor: primary,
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
        fillColor: surface,
        hintStyle: const TextStyle(
          color: textMuted,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: inputBorder, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: inputBorder, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: emeraldGlow, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: coral, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: coral, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: emeraldGlow,
        inactiveTrackColor: surfaceMuted,
        thumbColor: primary,
        overlayColor: emeraldGlow.withValues(alpha: 0.14),
        trackHeight: 4.5,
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
