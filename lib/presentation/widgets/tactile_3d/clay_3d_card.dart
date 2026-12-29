import 'dart:math' as math;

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
    this.borderRadius = 22.0,
    this.color = PlantixTheme.surface,
    this.borderColor,
    this.gradient,
    this.elevated = false,
    this.showTopBevel = true,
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
  double _normX = 0.0;
  double _normY = 0.0;

  void _handleTapDown(TapDownDetails details) {
    if (widget.onTap == null) return;
    final renderBox = context.findRenderObject();
    if (renderBox is RenderBox &&
        renderBox.hasSize &&
        renderBox.size.width > 0 &&
        renderBox.size.height > 0) {
      final pos = details.localPosition;
      _normX = ((pos.dx / renderBox.size.width) * 2.0 - 1.0).clamp(-1.0, 1.0);
      _normY = ((pos.dy / renderBox.size.height) * 2.0 - 1.0).clamp(-1.0, 1.0);
    } else {
      _normX = 0.0;
      _normY = 0.0;
    }
    HapticFeedback.selectionClick();
    setState(() => _isPressed = true);
  }

  void _release() {
    if (!_isPressed) return;
    setState(() => _isPressed = false);
  }

  Widget _buildSurface(double pressT) {
    if (widget.isLiquidGreen) {
      return LiquidGlassSurface(
        width: widget.width,
        height: widget.height,
        margin: widget.margin,
        padding: widget.padding,
        borderRadius: widget.borderRadius,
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
      radius: widget.borderRadius,
      color: widget.color,
      borderColor: widget.borderColor,
      elevated: widget.elevated,
      gradient: widget.gradient,
      shadows: shadows,
    );

    final Widget paddedChild = Padding(
      padding: widget.padding,
      child: widget.child,
    );

    final Widget body = widget.showTopBevel
        ? Stack(
            children: [
              paddedChild,
              Positioned(
                top: 0.5,
                left: widget.borderRadius * 0.75,
                right: widget.borderRadius * 0.75,
                child: IgnorePointer(
                  child: Container(
                    height: 1.5,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      gradient: LinearGradient(
                        colors: [
                          Colors.white.withValues(alpha: 0.0),
                          Colors.white.withValues(alpha: 0.85),
                          Colors.white.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          )
        : paddedChild;

    return Container(
      width: widget.width,
      height: widget.height,
      margin: widget.margin,
      decoration: decoration,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: body,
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
            final scale = 1.0 - (0.015 * t);
            final tiltMatrix = Matrix4.identity()
              ..setEntry(3, 2, 0.0011)
              ..rotateX(-_normY * 0.032 * t)
              ..rotateY(_normX * 0.032 * t);

            return Transform(
              alignment: Alignment.center,
              transform: tiltMatrix,
              child: Transform.scale(
                scale: scale,
                child: _buildSurface(t),
              ),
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

class _Clay3DIconState extends State<Clay3DIcon>
    with SingleTickerProviderStateMixin {
  AnimationController? _floatController;

  String get _resolvedAssetPath {
    if (widget.assetName.startsWith('assets/')) return widget.assetName;
    final fileName = widget.assetName.endsWith('.png')
        ? widget.assetName
        : '${widget.assetName}.png';
    return 'assets/images/3d/$fileName';
  }

  (IconData, Color) _defaultFallback() {
    final lower = widget.assetName.toLowerCase();
    if (lower.contains('weather_sun') || lower.contains('sun')) {
      return (Icons.wb_sunny_rounded, PlantixTheme.amber);
    }
    if (lower.contains('weather_rain') || lower.contains('rain')) {
      return (Icons.water_drop_rounded, PlantixTheme.skyBlue);
    }
    if (lower.contains('ai_sprout') || lower.contains('sprout')) {
      return (Icons.auto_awesome_rounded, PlantixTheme.emeraldGlow);
    }
    if (lower.contains('fertilizer') || lower.contains('npk')) {
      return (Icons.science_rounded, PlantixTheme.primary);
    }
    if (lower.contains('sprayer')) {
      return (Icons.opacity_rounded, const Color(0xFF0E7490));
    }
    if (lower.contains('economics') || lower.contains('coin')) {
      return (Icons.payments_rounded, PlantixTheme.amber);
    }
    if (lower.contains('leaf_scan') || lower.contains('scan')) {
      return (Icons.document_scanner_rounded, PlantixTheme.coral);
    }
    if (lower.contains('care_book') || lower.contains('book')) {
      return (Icons.menu_book_rounded, PlantixTheme.primary);
    }
    if (lower.contains('farm_plot') || lower.contains('plot')) {
      return (Icons.landscape_rounded, PlantixTheme.emeraldGlow);
    }
    return (Icons.eco_rounded, PlantixTheme.primary);
  }

  @override
  void initState() {
    super.initState();
    _syncFloatController();
  }

  @override
  void didUpdateWidget(covariant Clay3DIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.float != widget.float) {
      _syncFloatController();
    }
  }

  void _syncFloatController() {
    if (widget.float) {
      _floatController ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 2400),
      )..repeat();
    } else {
      _floatController?.dispose();
      _floatController = null;
    }
  }

  @override
  void dispose() {
    _floatController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (defaultIcon, defaultColor) = _defaultFallback();
    final effectiveFallbackIcon = widget.fallbackIcon ?? defaultIcon;
    final effectiveFallbackColor = widget.fallbackColor ?? defaultColor;
    final resolvedRadius = widget.circular
        ? widget.size / 2
        : (widget.borderRadius ?? (widget.size * 0.28).clamp(10.0, 20.0));
    final resolvedPadding =
        widget.padding ?? EdgeInsets.all((widget.size * 0.08).clamp(2.5, 8.0));

    final imageWidget = Image.asset(
      _resolvedAssetPath,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          decoration: BoxDecoration(
            color: effectiveFallbackColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(
              (resolvedRadius - 3).clamp(6.0, 999.0),
            ),
          ),
          alignment: Alignment.center,
          child: Icon(
            effectiveFallbackIcon,
            size: widget.size * 0.50,
            color: effectiveFallbackColor,
          ),
        );
      },
    );

    final Widget framed = widget.showFrame
        ? Container(
            width: widget.size,
            height: widget.size,
            padding: resolvedPadding,
            decoration: BoxDecoration(
              color: widget.backgroundColor ?? Colors.white,
              borderRadius: BorderRadius.circular(resolvedRadius),
              border: Border.all(
                color: widget.backgroundColor != null
                    ? PlantixTheme.border
                    : const Color(0xFFE4ECE6),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF12261A).withValues(alpha: 0.065),
                  blurRadius: 12,
                  spreadRadius: -2,
                  offset: const Offset(0, 5),
                ),
                BoxShadow(
                  color: const Color(0xFFD5E0D8).withValues(alpha: 0.55),
                  blurRadius: 0,
                  offset: const Offset(0, 1.5),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(
                (resolvedRadius - 3).clamp(6.0, 999.0),
              ),
              child: ColoredBox(
                color: Colors.white,
                child: imageWidget,
              ),
            ),
          )
        : SizedBox(
            width: widget.size,
            height: widget.size,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(resolvedRadius),
              child: imageWidget,
            ),
          );

    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final controller = _floatController;
    if (!widget.float || controller == null || disableAnimations) {
      return framed;
    }

    return AnimatedBuilder(
      animation: controller,
      child: framed,
      builder: (context, child) {
        final dy = math.sin(controller.value * math.pi * 2.0) * 2.6;
        return Transform.translate(
          offset: Offset(0, dy),
          child: child,
        );
      },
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
