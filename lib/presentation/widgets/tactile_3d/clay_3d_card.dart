import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import 'liquid_glass_surface.dart';

/// Thẻ Soft 3D Clay với bóng nhiều lớp (ambient + contact + đáy đất sét),
/// viền sáng mảnh phía trên, tùy chọn kính nước xanh lá trong suốt (`isLiquidGreen`)
/// và hiệu ứng nhấn lún/nghiêng 3D nhẹ khi có `onTap`.
class Clay3DCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final Color color;
  final Color? borderColor;
  final Gradient? gradient;
  final bool elevated;
  final bool showTopBevel;
  final bool isLiquidGreen;
  final LiquidGlassTone liquidTone;
  final Color? liquidTintColor;
  final Color? liquidSecondaryTintColor;
  final double liquidWaveIntensity;
  final bool enableLiquidBlur;
  final double? width;
  final double? height;

  const Clay3DCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.borderRadius = PlantixTheme.radiusCard,
    this.color = PlantixTheme.surface,
    this.borderColor,
    this.gradient,
    this.elevated = false,
    this.showTopBevel = false,
    this.isLiquidGreen = false,
    this.liquidTone = LiquidGlassTone.light,
    this.liquidTintColor,
    this.liquidSecondaryTintColor,
    this.liquidWaveIntensity = 1.0,
    this.enableLiquidBlur = false,
    this.width,
    this.height,
  });

  @override
  State<Clay3DCard> createState() => _Clay3DCardState();
}

class _Clay3DCardState extends State<Clay3DCard> {
  bool _isPressed = false;

  void _handleTapDown(TapDownDetails _) {
    if (widget.onTap == null) return;
    HapticFeedback.selectionClick();
    setState(() => _isPressed = true);
  }

  void _release() {
    if (!_isPressed) return;
    setState(() => _isPressed = false);
  }

  Widget _buildSurface(double pressT) {
    final crispRadius = PlantixTheme.sharpenCardRadius(widget.borderRadius);

    if (widget.isLiquidGreen) {
      return LiquidGlassSurface(
        width: widget.width,
        height: widget.height,
        margin: widget.margin,
        padding: widget.padding,
        borderRadius: crispRadius,
        tone: widget.liquidTone,
        tintColor: widget.liquidTintColor,
        secondaryTintColor: widget.liquidSecondaryTintColor,
        gradient: widget.gradient,
        borderColor: widget.borderColor,
        elevated: widget.elevated,
        enableBlur: widget.enableLiquidBlur,
        waveIntensity: widget.liquidWaveIntensity,
        child: widget.child,
      );
    }

    final baseShadows = widget.elevated
        ? PlantixTheme.clayElevatedShadows()
        : PlantixTheme.clayCardShadows();

    final shadows = pressT <= 0.001
        ? baseShadows
        : baseShadows
            .map(
              (s) => BoxShadow(
                color: s.color.withValues(
                  alpha: (s.color.a * (1.0 - 0.35 * pressT)).clamp(0.0, 1.0),
                ),
                blurRadius: (s.blurRadius * (1.0 - 0.35 * pressT))
                    .clamp(0.0, double.infinity),
                spreadRadius: s.spreadRadius,
                offset: Offset(
                  s.offset.dx,
                  s.offset.dy * (1.0 - 0.45 * pressT),
                ),
              ),
            )
            .toList(growable: false);

    final decoration = PlantixTheme.soft3DDecoration(
      radius: crispRadius,
      color: widget.color,
      borderColor: pressT > 0.25
          ? PlantixTheme.primaryBorder
          : widget.borderColor,
      elevated: widget.elevated,
      gradient: widget.gradient,
      shadows: shadows,
    );

    return Container(
      width: widget.width,
      height: widget.height,
      margin: widget.margin,
      decoration: decoration,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(crispRadius),
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: widget.padding,
            child: widget.child,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) {
      return _buildSurface(0.0);
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _handleTapDown,
        onTapUp: (_) => _release(),
        onTapCancel: _release,
        onTap: widget.onTap,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: _isPressed ? 1.0 : 0.0),
          duration: _isPressed
              ? PlantixTheme.pressDuration
              : PlantixTheme.fastSpringDuration,
          curve: PlantixTheme.smoothCurve,
          builder: (context, t, _) {
            final scale = 1.0 - (0.012 * t);
            return Transform.scale(
              scale: scale,
              child: _buildSurface(t),
            );
          },
        ),
      ),
    );
  }
}

/// Hiển thị biểu tượng Soft 3D Clay từ `assets/images/3d/<name>.png` trong khung
/// squircle/tròn sạch sẽ, có tùy chọn bay nhẹ (`float: true`) và fallback icon an toàn.
class Clay3DIcon extends StatefulWidget {
  final String assetName;
  final double size;
  final bool circular;
  final double? borderRadius;
  final bool float;
  final bool showFrame;
  final IconData? fallbackIcon;
  final Color? fallbackColor;
  final Color? backgroundColor;
  final EdgeInsetsGeometry? padding;

  const Clay3DIcon(
    this.assetName, {
    super.key,
    this.size = 48.0,
    this.circular = false,
    this.borderRadius,
    this.float = false,
    this.showFrame = true,
    this.fallbackIcon,
    this.fallbackColor,
    this.backgroundColor,
    this.padding,
  });

  @override
  State<Clay3DIcon> createState() => _Clay3DIconState();
}

class _Clay3DIconState extends State<Clay3DIcon> {
  (IconData, Color) _resolveTechnicalIcon() {
    final lower = widget.assetName.toLowerCase();
    if (lower.contains('weather_sun') || lower.contains('sun')) {
      return (Icons.wb_sunny_outlined, PlantixTheme.amber);
    }
    if (lower.contains('weather_rain') || lower.contains('rain')) {
      return (Icons.water_drop_outlined, PlantixTheme.skyBlue);
    }
    if (lower.contains('ai_sprout') || lower.contains('sprout')) {
      return (Icons.auto_awesome_outlined, PlantixTheme.emeraldGlow);
    }
    if (lower.contains('fertilizer') || lower.contains('npk')) {
      return (Icons.science_outlined, PlantixTheme.primary);
    }
    if (lower.contains('sprayer')) {
      return (Icons.opacity_outlined, const Color(0xFF0E7490));
    }
    if (lower.contains('economics') || lower.contains('coin')) {
      return (Icons.analytics_outlined, PlantixTheme.amber);
    }
    if (lower.contains('leaf_scan') || lower.contains('scan')) {
      return (Icons.document_scanner_outlined, PlantixTheme.coral);
    }
    if (lower.contains('care_book') || lower.contains('book')) {
      return (Icons.menu_book_outlined, PlantixTheme.primary);
    }
    if (lower.contains('farm_plot') || lower.contains('plot')) {
      return (Icons.grid_view_outlined, PlantixTheme.primary);
    }
    return (Icons.eco_outlined, PlantixTheme.primary);
  }

  @override
  Widget build(BuildContext context) {
    final (defaultIcon, defaultColor) = _resolveTechnicalIcon();
    final effectiveIcon = widget.fallbackIcon ?? defaultIcon;
    final effectiveColor = widget.fallbackColor ?? defaultColor;
    final resolvedRadius = widget.circular
        ? PlantixTheme.radiusControl + 2.0
        : PlantixTheme.sharpenControlRadius(
            widget.borderRadius ?? PlantixTheme.radiusControl,
          );

    if (!widget.showFrame) {
      return SizedBox(
        width: widget.size,
        height: widget.size,
        child: Center(
          child: Icon(
            effectiveIcon,
            size: widget.size * 0.62,
            color: effectiveColor,
          ),
        ),
      );
    }

    final fill = widget.backgroundColor ??
        Color.lerp(Colors.white, effectiveColor, 0.10)!;
    final borderCol = Color.lerp(PlantixTheme.border, effectiveColor, 0.25)!;

    return Container(
      width: widget.size,
      height: widget.size,
      padding: widget.padding,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(resolvedRadius),
        border: Border.all(color: borderCol, width: 1),
      ),
      alignment: Alignment.center,
      child: Icon(
        effectiveIcon,
        size: (widget.size * 0.50).clamp(16.0, 34.0),
        color: effectiveColor,
      ),
    );
  }
}

/// Hiệu ứng xuất hiện mượt (mờ dần + trượt lên 12px) không rò rỉ Ticker.
/// Dùng `index` để tạo độ trễ so le nhẹ cho các thẻ trong danh sách.
class StaggeredFadeSlide extends StatelessWidget {
  final Widget child;
  final int index;
  final Duration duration;
  final double offsetY;
  final Curve curve;

  const StaggeredFadeSlide({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = PlantixTheme.smoothDuration,
    this.offsetY = 12.0,
    this.curve = PlantixTheme.smoothCurve,
  });

  @override
  Widget build(BuildContext context) {
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      return child;
    }

    final clampedIndex = index.clamp(0, 6);
    final delayMs = clampedIndex * 40;
    final baseMs = duration.inMilliseconds.clamp(120, 800);
    final totalMs = baseMs + delayMs;
    final startFraction = delayMs / totalMs;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: totalMs),
      child: child,
      builder: (context, rawT, builtChild) {
        final normalized = rawT <= startFraction
            ? 0.0
            : ((rawT - startFraction) / (1.0 - startFraction)).clamp(0.0, 1.0);
        final eased = curve.transform(normalized);
        return Opacity(
          opacity: eased.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, offsetY * (1.0 - eased)),
            child: builtChild,
          ),
        );
      },
    );
  }
}

/// Hiển thị chỉ số (`m²`, số cây, `°C`, `pH*`, `EC*`, gram NPK, VND)
/// chuyển đổi mượt mà bằng trượt dọc + mờ dần hoặc đếm số liên tục (`SmoothMetricText.number`).
class SmoothMetricText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow overflow;
  final Duration duration;
  final bool tabularFigures;
  final double? _animateValue;
  final String Function(double value)? _formatter;

  const SmoothMetricText(
    this.text, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
    this.duration = const Duration(milliseconds: 240),
    this.tabularFigures = true,
  })  : _animateValue = null,
        _formatter = null;

  const SmoothMetricText.number({
    super.key,
    required double value,
    required String Function(double value) formatter,
    this.style,
    this.textAlign,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
    this.duration = const Duration(milliseconds: 340),
    this.tabularFigures = true,
  })  : text = '',
        _animateValue = value,
        _formatter = formatter;

  TextStyle _resolvedStyle(BuildContext context) {
    final base = style ?? DefaultTextStyle.of(context).style;
    if (!tabularFigures) return base;
    final existing = base.fontFeatures;
    if (existing != null && existing.contains(const FontFeature.tabularFigures())) {
      return base;
    }
    return base.copyWith(
      fontFeatures: [
        ...?existing,
        const FontFeature.tabularFigures(),
      ],
    );
  }

  Alignment _alignmentForTextAlign() {
    switch (textAlign) {
      case TextAlign.center:
        return Alignment.center;
      case TextAlign.right:
      case TextAlign.end:
        return Alignment.centerRight;
      default:
        return Alignment.centerLeft;
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = _resolvedStyle(context);

    final numValue = _animateValue;
    final numFormatter = _formatter;
    if (numValue != null && numFormatter != null) {
      return TweenAnimationBuilder<double>(
        tween: Tween<double>(end: numValue),
        duration: duration,
        curve: PlantixTheme.smoothCurve,
        builder: (context, animatedVal, _) {
          return Text(
            numFormatter(animatedVal),
            style: effectiveStyle,
            textAlign: textAlign,
            maxLines: maxLines,
            overflow: overflow,
          );
        },
      );
    }

    return ClipRect(
      child: AnimatedSwitcher(
        duration: duration,
        switchInCurve: PlantixTheme.smoothCurve,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (currentChild, previousChildren) {
          return Stack(
            alignment: _alignmentForTextAlign(),
            children: [
              ...previousChildren,
              if (currentChild != null) currentChild,
            ],
          );
        },
        transitionBuilder: (child, animation) {
          final isIncoming = child.key == ValueKey<String>(text);
          final slideTween = Tween<Offset>(
            begin: Offset(0, isIncoming ? 0.30 : -0.24),
            end: Offset.zero,
          );
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: slideTween.animate(animation),
              child: child,
            ),
          );
        },
        child: Text(
          text,
          key: ValueKey<String>(text),
          style: effectiveStyle,
          textAlign: textAlign,
          maxLines: maxLines,
          overflow: overflow,
        ),
      ),
    );
  }
}
