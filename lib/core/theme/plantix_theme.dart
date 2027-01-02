import 'package:flutter/material.dart';

/// Hệ thống thiết kế Precision AgriTech & Architectural Digital Twin — AgriLib (Material Design 3):
/// - 5 Tầng Xanh Thực vật: Forest Dark (#164A2E), Canopy Deep (#1F6A40), Pandan Green (#2EA854),
///   Chlorophyll (#4F9D3A), Moss Earth (#4E6235)
/// - Canvas & Surface: Architectural Off-White (#F4F6F4) -> Crisp White (#FFFFFF) -> Slate Subtle (#EDF1EE)
/// - Hairline Borders: Precision (#D6E0D9) & Input (#C5D2C9)
/// - Crisp Radii: Card 12px, Control/Input 8px, Badge/Tag 6px, Sheet 16px
class PlantixTheme {
  PlantixTheme._();

  // Precision Architectural Radii Tokens
  static const double radiusCard = 12.0;
  static const double radiusControl = 8.0;
  static const double radiusBadge = 6.0;
  static const double radiusSheet = 16.0;

  /// Chuẩn hóa bo góc về hệ kiến trúc sắc nét (tránh bo quá tròn 22-28px giống game),
  /// vẫn giữ nguyên giá trị nhỏ (<= 12) hoặc khung tròn avatar có chủ đích (>= 900).
  static double sharpenCardRadius(double radius) {
    if (radius >= 900.0) return 10.0;
    if (radius <= radiusCard) return radius.clamp(4.0, radiusCard);
    return radiusCard;
  }

  static double sharpenControlRadius(double radius) {
    if (radius >= 900.0) return radiusControl;
    if (radius <= radiusControl) return radius.clamp(4.0, radiusControl);
    return radiusControl;
  }

  // Tier 1: Forest Dark (Brand Primary & Deep Structural Ink)
  static const Color primary = Color(0xFF164A2E);
  static const Color primaryDark = Color(0xFF0E331F);
  static const Color primaryLip = Color(0xFF0E331F);

  // Tier 2: Canopy Deep (Botanical Mid-Tone, Scientific Badges & Secondary Accents)
  static const Color canopyGreen = Color(0xFF1F6A40);
  static const Color canopyTint = Color(0xFFE8F4EC);
  static const Color canopyBorder = Color(0xFFBDD8C7);

  // Tier 3: Pandan Green — Xanh lá dứa (Active Progress, Growth & Fresh Vitality)
  static const Color pandanGreen = Color(0xFF2EA854);
  static const Color pandanLight = Color(0xFF69CE7E);
  static const Color pandanDeep = Color(0xFF1B7A3B);
  static const Color pandanTint = Color(0xFFE7F7EC);
  static const Color pandanBorder = Color(0xFFA7DFB8);
  static const Color pandanInk = Color(0xFF125429);

  // Tier 4: Chlorophyll (Photosynthesis, Canopy Growth & Bed Density Accents)
  static const Color chlorophyllGreen = Color(0xFF4F9D3A);
  static const Color chlorophyllTint = Color(0xFFEFF8EA);
  static const Color chlorophyllBorder = Color(0xFFC2E1B4);

  // Tier 5: Moss / Agronomy Earth (Soil Context, Subtle Tints & Grounding Surfaces)
  static const Color mossGreen = Color(0xFF4E6235);
  static const Color mossTint = Color(0xFFF2F5EB);
  static const Color sageBg = Color(0xFFEBF4EE);
  static const Color sageBorder = Color(0xFFCDE1D5);

  // Derived Brand Compatibility Tokens
  static const Color emeraldGlow = canopyGreen;
  static const Color primaryLeaf = pandanGreen;
  static const Color primaryLight = pandanGreen;
  static const Color primaryTint = canopyTint;
  static const Color primaryBorder = canopyBorder;
  static const Color onPrimaryContainer = Color(0xFF0A2617);

  // Subtle Edge Tokens (hairline borders replacing thick cartoon clay lips)
  static const Color tonalLip = Color(0xFFBCD5C5);
  static const Color surfaceLip = Color(0xFFD2DDD6);
  static const Color dangerLip = Color(0xFF8E1B1B);
  static const Color amberLip = Color(0xFFA35504);

  // Unified Botanical Accent
  static const Color emerald = canopyGreen;
  static const Color emeraldTint = canopyTint;
  static const Color emeraldSurface = Color(0xFFF3F8F5);
  static const Color emeraldBorder = canopyBorder;

  // Translucent Watery Liquid-Green Glass Tokens
  static const Color liquidEmerald = pandanGreen;
  static const Color liquidJade = pandanLight;
  static const Color liquidAqua = Color(0xFF2DD4BF);
  static const Color liquidDeep = pandanDeep;
  static const Color liquidSurfaceTint = pandanTint;
  static const Color liquidFoam = Color(0xFFE9FFF3);
  static const Color liquidGlassBorder = Color(0x88FFFFFF);
  static const Color liquidGreenBorder = pandanBorder;

  static const LinearGradient liquidPandanTubeGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xD97CE08F),
      Color(0xEB2EA854),
      Color(0xF21B7A3B),
    ],
    stops: [0.0, 0.48, 1.0],
  );

  // Translucent Watery Liquid-Green Gradients (WCAG contrast-safe)
  static const LinearGradient liquidGreenHeroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xEB0E331F),
      Color(0xE6164A2E),
      Color(0xE01F6A40),
    ],
    stops: [0.0, 0.52, 1.0],
  );

  static const LinearGradient liquidGreenGlassGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xDDF1FBF5),
      Color(0xD1E7F7EC),
      Color(0xCAE8F4EC),
    ],
    stops: [0.0, 0.55, 1.0],
  );

  static const LinearGradient liquidWaterTubeGradient = liquidPandanTubeGradient;

  // Sky / Ocean Blue Gentle-Wave Progress Tokens (retained for rain-mode telemetry)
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

  // Hero Gradients (sculpted deep forest tones with canopy & pandan lift)
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF164A2E),
      Color(0xFF1F6A40),
      Color(0xFF2EA854),
    ],
  );

  static const LinearGradient emeraldHeroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF164A2E),
      Color(0xFF1F6A40),
      Color(0xFF2EA854),
    ],
  );

  // Precision Surface Hierarchy (Crisp Architectural Slate-Botanical)
  static const Color background = Color(0xFFF4F6F4);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFEDF1EE);
  static const Color surfaceMuted = Color(0xFFE4EAE5);
  static const Color surfaceContainer = Color(0xFFDFE6E1);
  static const Color border = Color(0xFFD6E0D9);
  static const Color inputBorder = Color(0xFFC5D2C9);

  // Text Hierarchy (Crisp Charcoal Ink)
  static const Color textPrimary = Color(0xFF111C16);
  static const Color textSecondary = Color(0xFF43534A);
  static const Color textMuted = Color(0xFF6B7C72);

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

  /// Bóng đổ phẳng sắc nét Precision AgriTech (loại bỏ gờ đáy đất sét dày kiểu game)
  static List<BoxShadow> clayCardShadows({
    Color tint = const Color(0xFF102017),
  }) {
    return [
      BoxShadow(
        color: tint.withValues(alpha: 0.04),
        blurRadius: 8,
        offset: const Offset(0, 2),
      ),
    ];
  }

  /// Bóng đổ nổi sắc gọn cho thanh điều hướng / hộp nổi kỹ thuật
  static List<BoxShadow> clayElevatedShadows({
    Color tint = const Color(0xFF102017),
  }) {
    return [
      BoxShadow(
        color: tint.withValues(alpha: 0.075),
        blurRadius: 16,
        spreadRadius: -2,
        offset: const Offset(0, 6),
      ),
      BoxShadow(
        color: tint.withValues(alpha: 0.035),
        blurRadius: 3,
        offset: const Offset(0, 1),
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

  /// Trang trí thẻ phẳng sắc nét Precision AgriTech: nền trắng tinh + viền hairline 1px + bóng mảnh
  static BoxDecoration soft3DDecoration({
    double radius = radiusCard,
    Color color = surface,
    Color? borderColor,
    bool elevated = false,
    Gradient? gradient,
    List<BoxShadow>? shadows,
  }) {
    final crispRadius = sharpenCardRadius(radius);
    return BoxDecoration(
      color: gradient == null ? color : null,
      gradient: gradient,
      borderRadius: BorderRadius.circular(crispRadius),
      border: Border.all(
        color: borderColor ?? border,
        width: 1,
      ),
      boxShadow: shadows ??
          (elevated ? clayElevatedShadows() : clayCardShadows()),
    );
  }

  /// Bóng đổ chuẩn AgriLib cho thẻ nổi (tương thích ngược)
  static List<BoxShadow> get cardShadow => clayCardShadows();

  /// Thẻ trắng viền hairline 1px sắc gọn (radius 12 mặc định)
  static BoxDecoration cardDecoration({
    double radius = radiusCard,
    Color color = surface,
    Color borderColor = border,
    bool elevated = true,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(sharpenCardRadius(radius)),
      border: Border.all(color: borderColor, width: 1),
      boxShadow: elevated ? clayCardShadows() : null,
    );
  }

  /// Thẻ nông học nổi bật nền sage (#ECF4EF) + viền sắc #C5DACD
  static BoxDecoration sageCardDecoration({double radius = 10}) {
    return BoxDecoration(
      color: sageBg,
      borderRadius: BorderRadius.circular(sharpenCardRadius(radius)),
      border: Border.all(color: sageBorder, width: 1),
    );
  }

  /// Nhãn kính mờ sắc gọn đặt trên nền hero
  static BoxDecoration glassPillDecoration({double radius = radiusBadge}) {
    return BoxDecoration(
      color: Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(sharpenControlRadius(radius)),
      border: Border.all(
        color: Colors.white.withValues(alpha: 0.26),
        width: 1,
      ),
    );
  }

  /// Bóng đổ sắc gọn cho thẻ telemetry kính mờ
  static List<BoxShadow> liquidGreenShadows({
    bool elevated = false,
    bool dark = false,
    Color? tint,
  }) {
    final glowColor = tint ?? (dark ? const Color(0xFF0B2518) : primaryDark);
    return [
      BoxShadow(
        color: glowColor.withValues(
            alpha: dark ? (elevated ? 0.18 : 0.12) : (elevated ? 0.08 : 0.045)),
        blurRadius: elevated ? 16 : 10,
        spreadRadius: -2,
        offset: Offset(0, elevated ? 6 : 3),
      ),
    ];
  }

  /// Trang trí tĩnh cho bề mặt kính kỹ thuật (Architectural Matte Glass)
  static BoxDecoration liquidGreenDecoration({
    double radius = radiusCard,
    bool dark = false,
    bool elevated = false,
    Color? borderColor,
    Gradient? gradient,
  }) {
    return BoxDecoration(
      gradient: gradient ??
          (dark ? liquidGreenHeroGradient : liquidGreenGlassGradient),
      borderRadius: BorderRadius.circular(sharpenCardRadius(radius)),
      border: Border.all(
        color: borderColor ??
            (dark
                ? Colors.white.withValues(alpha: 0.22)
                : primaryBorder),
        width: 1,
      ),
      boxShadow: liquidGreenShadows(elevated: elevated, dark: dark),
    );
  }

  /// Khung biểu tượng vuông bo sắc (8px) có viền đồng màu
  static BoxDecoration iconBadgeDecoration({
    Color fill = emeraldTint,
    Color borderColor = emeraldBorder,
    double radius = radiusControl,
  }) {
    return BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(sharpenControlRadius(radius)),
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
          borderRadius: BorderRadius.circular(radiusControl),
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
          borderRadius: BorderRadius.circular(radiusCard),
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
            borderRadius: BorderRadius.circular(radiusControl),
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
            borderRadius: BorderRadius.circular(radiusControl),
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
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusBadge),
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
              borderRadius: BorderRadius.circular(radiusControl),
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
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: const BorderSide(color: inputBorder, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: const BorderSide(color: inputBorder, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: const BorderSide(color: emeraldGlow, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: const BorderSide(color: coral, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusControl),
          borderSide: const BorderSide(color: coral, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: emeraldGlow,
        inactiveTrackColor: surfaceMuted,
        thumbColor: primary,
        overlayColor: emeraldGlow.withValues(alpha: 0.14),
        trackHeight: 4.0,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radiusSheet)),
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
