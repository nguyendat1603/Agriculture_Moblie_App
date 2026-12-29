import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';

/// Biến thể màu sắc Soft 3D Clay cho nút bấm vật lý.
enum TactileButtonVariant {
  primary,
  tonal,
  surface,
  danger,
}

/// Tham số vật lý lò xo cho cảm giác nhấn êm, nén sâu mượt và bật đàn hồi tự nhiên.
class _TactileSpringConfig {
  static const SpringDescription pressDown = SpringDescription(
    mass: 1.0,
    stiffness: 540.0,
    damping: 32.0,
  );

  static const SpringDescription elasticRelease = SpringDescription(
    mass: 1.0,
    stiffness: 420.0,
    damping: 22.0,
  );

  static const Tolerance tolerance = Tolerance(
    distance: 0.002,
    velocity: 0.01,
  );
}

class _TactilePalette {
  final Color faceTop;
  final Color faceBottom;
  final Color lip;
  final Color foreground;
  final Color border;
  final Color shadow;
  final double sheenStrength;

  const _TactilePalette({
    required this.faceTop,
    required this.faceBottom,
    required this.lip,
    required this.foreground,
    required this.border,
    required this.shadow,
    required this.sheenStrength,
  });

  static _TactilePalette resolve({
    required TactileButtonVariant variant,
    required bool enabled,
    Color? customFaceColor,
    Color? customLipColor,
    Color? customForegroundColor,
  }) {
    if (!enabled) {
      return const _TactilePalette(
        faceTop: Color(0xFFEDF1EE),
        faceBottom: Color(0xFFE5EBE6),
        lip: Color(0xFFD0DBD3),
        foreground: Color(0xFF8C9C92),
        border: Color(0xFFDCE4DE),
        shadow: Color(0xFF16221B),
        sheenStrength: 0.0,
      );
    }

    if (customFaceColor != null) {
      final lip =
          customLipColor ?? PlantixTheme.clayButtonLipColor(customFaceColor);
      final luminance = customFaceColor.computeLuminance();
      final fg = customForegroundColor ??
          (luminance > 0.55 ? PlantixTheme.textPrimary : Colors.white);
      final topLight = Color.lerp(customFaceColor, Colors.white, 0.10)!;
      return _TactilePalette(
        faceTop: topLight,
        faceBottom: customFaceColor,
        lip: lip,
        foreground: fg,
        border: luminance > 0.55
            ? Color.lerp(lip, Colors.white, 0.35)!
            : Colors.white.withValues(alpha: 0.20),
        shadow: lip,
        sheenStrength: luminance > 0.55 ? 0.28 : 0.34,
      );
    }

    switch (variant) {
      case TactileButtonVariant.primary:
        return _TactilePalette(
          faceTop: const Color(0xFF28794B),
          faceBottom: PlantixTheme.primary,
          lip: PlantixTheme.primaryLip,
          foreground: customForegroundColor ?? Colors.white,
          border: Colors.white.withValues(alpha: 0.18),
          shadow: PlantixTheme.primaryLip,
          sheenStrength: 0.34,
        );
      case TactileButtonVariant.tonal:
        return _TactilePalette(
          faceTop: const Color(0xFFF5FBF7),
          faceBottom: PlantixTheme.primaryTint,
          lip: PlantixTheme.tonalLip,
          foreground: customForegroundColor ?? PlantixTheme.primary,
          border: const Color(0xFFD2E5D9),
          shadow: const Color(0xFF1F5E3B),
          sheenStrength: 0.36,
        );
      case TactileButtonVariant.surface:
        return _TactilePalette(
          faceTop: const Color(0xFFFFFFFF),
          faceBottom: const Color(0xFFF7FAF7),
          lip: PlantixTheme.surfaceLip,
          foreground: customForegroundColor ?? PlantixTheme.textPrimary,
          border: PlantixTheme.border,
          shadow: const Color(0xFF16221B),
          sheenStrength: 0.26,
        );
      case TactileButtonVariant.danger:
        return _TactilePalette(
          faceTop: const Color(0xFFDC3A3A),
          faceBottom: PlantixTheme.coral,
          lip: PlantixTheme.dangerLip,
          foreground: customForegroundColor ?? Colors.white,
          border: Colors.white.withValues(alpha: 0.18),
          shadow: PlantixTheme.dangerLip,
          sheenStrength: 0.32,
        );
    }
  }
}

/// Mixin cung cấp bộ điều khiển lò xo đàn hồi + ánh bóng lỏng (liquid sheen)
/// dùng chung cho mọi nút 3D vật lý trong bộ tactile_3d.
mixin _TactileSpringMixin<T extends StatefulWidget>
    on State<T>, TickerProviderStateMixin<T> {
  late final AnimationController _pressSpring;
  late final AnimationController _sheenController;
  bool _isPressed = false;
  bool _isHovered = false;

  void initTactileSprings() {
    _pressSpring = AnimationController.unbounded(
      vsync: this,
      value: 0.0,
    );
    _sheenController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
  }

  void disposeTactileSprings() {
    _pressSpring.dispose();
    _sheenController.dispose();
  }

  bool get _reduceMotion =>
      mounted && (MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  void pressDownSpring({required bool triggerSheen}) {
    if (_isPressed) return;
    _isPressed = true;
    if (_reduceMotion) {
      _pressSpring.value = 1.0;
      return;
    }
    final double startVelocity = math.max(_pressSpring.velocity, 2.2);
    final simulation = SpringSimulation(
      _TactileSpringConfig.pressDown,
      _pressSpring.value,
      1.0,
      startVelocity,
      tolerance: _TactileSpringConfig.tolerance,
    );
    _pressSpring.animateWith(simulation);
    if (triggerSheen) {
      _sheenController.forward(from: 0.0);
    }
  }

  void releaseSpring({required bool fromTapUp}) {
    if (!_isPressed) return;
    _isPressed = false;
    if (_reduceMotion) {
      _pressSpring.value = 0.0;
      return;
    }
    // Cho cả cú chạm rất nhanh một xung bật đàn hồi nhẹ tự nhiên.
    final double baseVelocity = _pressSpring.velocity;
    final double releaseVelocity =
        fromTapUp ? math.min(baseVelocity, -2.0) : math.min(baseVelocity, -0.6);
    final simulation = SpringSimulation(
      _TactileSpringConfig.elasticRelease,
      _pressSpring.value,
      0.0,
      releaseVelocity,
      tolerance: _TactileSpringConfig.tolerance,
    );
    _pressSpring.animateWith(simulation);
  }

  void setHovered(bool hovered) {
    if (_isHovered == hovered) return;
    setState(() => _isHovered = hovered);
  }
}

/// Vẽ viền bóng kính phía trên và dải ánh bóng lỏng (liquid sheen sweep)
/// lướt chéo mượt mà trên mặt nút khi nhấn mà không ảnh hưởng bố cục.
class _TactileLiquidSheenPainter extends CustomPainter {
  final double sheenProgress;
  final double pressT;
  final double borderRadius;
  final double sheenStrength;
  final bool hovered;
  final bool enabled;

  const _TactileLiquidSheenPainter({
    required this.sheenProgress,
    required this.pressT,
    required this.borderRadius,
    required this.sheenStrength,
    required this.hovered,
    required this.enabled,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (!enabled || size.isEmpty || sheenStrength <= 0.001) return;

    // 1. Đường viền sáng bóng nhẹ dọc mép trên mặt nút.
    final double inset = (borderRadius * 0.48).clamp(6.0, size.width * 0.32);
    final double topGlossAlpha =
        (sheenStrength * (0.72 - 0.25 * pressT + (hovered ? 0.16 : 0.0)))
            .clamp(0.0, 0.65);
    if (size.width > inset * 2.0 + 4.0) {
      final Rect topRim = Rect.fromLTWH(
        inset,
        1.0,
        size.width - inset * 2.0,
        1.6,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(topRim, const Radius.circular(999)),
        Paint()
          ..shader = LinearGradient(
            colors: [
              Colors.white.withValues(alpha: 0.0),
              Colors.white.withValues(alpha: topGlossAlpha),
              Colors.white.withValues(alpha: 0.0),
            ],
          ).createShader(topRim),
      );
    }

    // 2. Ánh phủ lỏng lướt chéo mềm khi nhấn hoặc thả.
    if (sheenProgress > 0.001 && sheenProgress < 0.999) {
      final double eased = Curves.easeInOutCubic.transform(sheenProgress);
      final double envelope = math.sin(sheenProgress * math.pi);
      final double sweepAlpha = (sheenStrength * 0.92 * envelope).clamp(0.0, 0.45);
      final double bandWidth = math.max(size.width * 0.44, 28.0);
      final double travel = size.width + bandWidth * 2.0;
      final double centerX = -bandWidth + travel * eased;

      canvas.save();
      canvas.translate(centerX, size.height * 0.5);
      canvas.rotate(-0.34);
      final Rect bandRect = Rect.fromCenter(
        center: Offset.zero,
        width: bandWidth,
        height: size.height * 2.6,
      );
      canvas.drawRect(
        bandRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              Colors.white.withValues(alpha: 0.0),
              Colors.white.withValues(alpha: sweepAlpha * 0.65),
              Colors.white.withValues(alpha: sweepAlpha),
              Colors.white.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.35, 0.55, 1.0],
          ).createShader(bandRect),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _TactileLiquidSheenPainter oldDelegate) {
    return oldDelegate.sheenProgress != sheenProgress ||
        oldDelegate.pressT != pressT ||
        oldDelegate.borderRadius != borderRadius ||
        oldDelegate.sheenStrength != sheenStrength ||
        oldDelegate.hovered != hovered ||
        oldDelegate.enabled != enabled;
  }
}

/// Nút bấm 3D vật lý kiểu Duolingo/Planta có gờ đáy thật (lipHeight: 4.0).
/// Sử dụng mô phỏng lò xo vật lý (SpringSimulation) cho hiệu ứng nén êm,
/// nén bóng đổ chiều sâu, ánh bóng lỏng lướt nhẹ và bật đàn hồi mượt mà.
class Tactile3DButton extends StatefulWidget {
  final String? label;
  final Widget? child;
  final IconData? icon;
  final IconData? trailingIcon;
  final VoidCallback? onPressed;
  final TactileButtonVariant variant;
  final bool compact;
  final bool fullWidth;
  final bool enabled;
  final bool isLoading;
  final double lipHeight;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? customFaceColor;
  final Color? customLipColor;
  final Color? customForegroundColor;
  final bool enableHaptics;
  final bool enableSheen;

  const Tactile3DButton({
    super.key,
    this.label,
    this.child,
    this.icon,
    this.trailingIcon,
    required this.onPressed,
    this.variant = TactileButtonVariant.primary,
    this.compact = false,
    this.fullWidth = false,
    this.enabled = true,
    this.isLoading = false,
    this.lipHeight = 4.0,
    this.borderRadius = 16.0,
    this.padding,
    this.customFaceColor,
    this.customLipColor,
    this.customForegroundColor,
    this.enableHaptics = true,
    this.enableSheen = true,
  }) : assert(
          label != null || child != null,
          'Either label or child must be provided.',
        );

  @override
  State<Tactile3DButton> createState() => _Tactile3DButtonState();
}

class _Tactile3DButtonState extends State<Tactile3DButton>
    with TickerProviderStateMixin, _TactileSpringMixin<Tactile3DButton> {
  late final Listenable _combinedAnimation;

  bool get _isInteractive =>
      widget.enabled && !widget.isLoading && widget.onPressed != null;

  @override
  void initState() {
    super.initState();
    initTactileSprings();
    _combinedAnimation = Listenable.merge([_pressSpring, _sheenController]);
  }

  @override
  void didUpdateWidget(covariant Tactile3DButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isInteractive && _isPressed) {
      releaseSpring(fromTapUp: false);
    }
  }

  @override
  void dispose() {
    disposeTactileSprings();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails _) {
    if (!_isInteractive) return;
    if (widget.enableHaptics) {
      HapticFeedback.lightImpact();
    }
    pressDownSpring(triggerSheen: widget.enableSheen);
  }

  void _handleTapUp(TapUpDetails _) {
    releaseSpring(fromTapUp: true);
  }

  void _handleTapCancel() {
    releaseSpring(fromTapUp: false);
  }

  void _handleTap() {
    if (!_isInteractive) return;
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final palette = _TactilePalette.resolve(
      variant: widget.variant,
      enabled: _isInteractive || widget.isLoading,
      customFaceColor: widget.customFaceColor,
      customLipColor: widget.customLipColor,
      customForegroundColor: widget.customForegroundColor,
    );

    final effectiveLip = widget.compact
        ? (widget.lipHeight * 0.75).clamp(2.5, 4.0)
        : widget.lipHeight;
    final depressTravel = (effectiveLip - 0.45).clamp(0.0, effectiveLip);
    final resolvedPadding = widget.padding ??
        (widget.compact
            ? const EdgeInsets.symmetric(horizontal: 13, vertical: 8.5)
            : const EdgeInsets.symmetric(horizontal: 18, vertical: 12.5));
    final radius = widget.compact
        ? (widget.borderRadius - 2).clamp(10.0, 24.0)
        : widget.borderRadius;

    final Widget faceContent = widget.child ??
        Row(
          mainAxisSize:
              widget.fullWidth ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (widget.isLoading) ...[
              SizedBox(
                width: widget.compact ? 14 : 16,
                height: widget.compact ? 14 : 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  valueColor: AlwaysStoppedAnimation<Color>(palette.foreground),
                ),
              ),
              if (widget.label != null) const SizedBox(width: 8),
            ] else if (widget.icon != null) ...[
              Icon(
                widget.icon,
                size: widget.compact ? 16 : 18,
                color: palette.foreground,
              ),
              if (widget.label != null) SizedBox(width: widget.compact ? 6 : 8),
            ],
            if (widget.label != null)
              Flexible(
                child: Text(
                  widget.label!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: widget.compact ? 12.5 : 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.1,
                    color: palette.foreground,
                    height: 1.15,
                  ),
                ),
              ),
            if (widget.trailingIcon != null) ...[
              SizedBox(width: widget.compact ? 5 : 7),
              Icon(
                widget.trailingIcon,
                size: widget.compact ? 15 : 17,
                color: palette.foreground,
              ),
            ],
          ],
        );

    final buttonWidget = Semantics(
      button: true,
      enabled: _isInteractive,
      label: widget.label,
      child: MouseRegion(
        cursor: _isInteractive
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onEnter: (_) {
          if (_isInteractive) setHovered(true);
        },
        onExit: (_) => setHovered(false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: _handleTapDown,
          onTapUp: _handleTapUp,
          onTapCancel: _handleTapCancel,
          onTap: _handleTap,
          child: AnimatedBuilder(
            animation: _combinedAnimation,
            child: faceContent,
            builder: (context, child) {
              final double rawT = _pressSpring.value;
              final double pressT = rawT.clamp(0.0, 1.12);
              final double rebound = (-rawT).clamp(0.0, 0.25);

              final double topOffset =
                  (depressTravel * rawT).clamp(0.0, effectiveLip);
              final double remainingLip =
                  (effectiveLip - topOffset).clamp(0.0, effectiveLip);

              // Squash-and-stretch đàn hồi tinh tế không gây nhảy bố cục.
              final double scaleX =
                  1.0 + (0.015 * pressT) - (0.014 * rebound);
              final double scaleY =
                  1.0 - (0.026 * pressT) + (0.028 * rebound);
              final double hoverLift =
                  (_isHovered && !_isPressed && _isInteractive) ? -0.9 : 0.0;
              final double liftY = (-rebound * 3.8) + hoverLift;

              final double ambientAlpha = _isInteractive
                  ? (0.17 * (1.0 - 0.62 * pressT + 0.25 * rebound) +
                          (_isHovered ? 0.03 : 0.0))
                      .clamp(0.03, 0.28)
                  : 0.04;
              final double contactAlpha = _isInteractive
                  ? (0.09 * (1.0 - 0.55 * pressT)).clamp(0.02, 0.14)
                  : 0.02;
              final double blurRadius =
                  (14.0 - (9.2 * pressT) + (3.6 * rebound)).clamp(2.5, 22.0);
              final double shadowOffsetY =
                  (5.5 - (4.4 * pressT) + (1.6 * rebound)).clamp(0.5, 10.0);

              final Color resolvedFaceTop = _isHovered && _isInteractive
                  ? Color.lerp(palette.faceTop, Colors.white, 0.06)!
                  : palette.faceTop;

              return Transform.translate(
                offset: Offset(0, liftY),
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.diagonal3Values(scaleX, scaleY, 1.0),
                  child: Padding(
                    padding: EdgeInsets.only(top: topOffset),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.lip,
                        borderRadius: BorderRadius.circular(radius),
                        boxShadow: [
                          BoxShadow(
                            color:
                                palette.shadow.withValues(alpha: ambientAlpha),
                            blurRadius: blurRadius,
                            spreadRadius: -2,
                            offset: Offset(0, shadowOffsetY),
                          ),
                          BoxShadow(
                            color:
                                palette.shadow.withValues(alpha: contactAlpha),
                            blurRadius: (4.0 - 2.5 * pressT).clamp(1.0, 5.0),
                            offset: Offset(
                              0,
                              (2.0 - 1.5 * pressT).clamp(0.3, 3.0),
                            ),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: EdgeInsets.only(bottom: remainingLip),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(radius),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [resolvedFaceTop, palette.faceBottom],
                              ),
                              borderRadius: BorderRadius.circular(radius),
                              border: Border.all(
                                color: palette.border,
                                width: 1,
                              ),
                            ),
                            child: CustomPaint(
                              foregroundPainter: _TactileLiquidSheenPainter(
                                sheenProgress: widget.enableSheen
                                    ? _sheenController.value
                                    : 0.0,
                                pressT: pressT,
                                borderRadius: radius,
                                sheenStrength: palette.sheenStrength,
                                hovered: _isHovered && _isInteractive,
                                enabled: _isInteractive,
                              ),
                              child: Padding(
                                padding: resolvedPadding,
                                child: child,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    if (widget.fullWidth) {
      return SizedBox(width: double.infinity, child: buttonWidget);
    }
    return buttonWidget;
  }
}

/// Nút icon 3D vật lý dạng tròn hoặc squircle có gờ đáy + nhấn lún đàn hồi lò xo.
/// Lý tưởng cho nút Mic, Loa đọc TTS, stepper ±1, Quay lại, điều khiển bản đồ.
class Tactile3DIconButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final TactileButtonVariant variant;
  final double size;
  final double? iconSize;
  final bool circular;
  final double lipHeight;
  final bool enabled;
  final bool isActive;
  final String? tooltip;
  final Color? customFaceColor;
  final Color? customLipColor;
  final Color? customIconColor;
  final bool enableHaptics;
  final bool enableSheen;

  const Tactile3DIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.variant = TactileButtonVariant.surface,
    this.size = 42.0,
    this.iconSize,
    this.circular = false,
    this.lipHeight = 3.5,
    this.enabled = true,
    this.isActive = false,
    this.tooltip,
    this.customFaceColor,
    this.customLipColor,
    this.customIconColor,
    this.enableHaptics = true,
    this.enableSheen = true,
  });

  @override
  State<Tactile3DIconButton> createState() => _Tactile3DIconButtonState();
}

class _Tactile3DIconButtonState extends State<Tactile3DIconButton>
    with TickerProviderStateMixin, _TactileSpringMixin<Tactile3DIconButton> {
  late final Listenable _combinedAnimation;

  bool get _isInteractive => widget.enabled && widget.onPressed != null;

  @override
  void initState() {
    super.initState();
    initTactileSprings();
    _combinedAnimation = Listenable.merge([_pressSpring, _sheenController]);
  }

  @override
  void didUpdateWidget(covariant Tactile3DIconButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isInteractive && _isPressed) {
      releaseSpring(fromTapUp: false);
    }
  }

  @override
  void dispose() {
    disposeTactileSprings();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final resolvedVariant = widget.isActive && widget.customFaceColor == null
        ? TactileButtonVariant.primary
        : widget.variant;
    final palette = _TactilePalette.resolve(
      variant: resolvedVariant,
      enabled: _isInteractive,
      customFaceColor: widget.customFaceColor,
      customLipColor: widget.customLipColor,
      customForegroundColor: widget.customIconColor,
    );

    final radius = widget.circular ? widget.size : widget.size * 0.32;
    final depressTravel =
        (widget.lipHeight - 0.45).clamp(0.0, widget.lipHeight);
    final resolvedIconSize = widget.iconSize ?? (widget.size * 0.46);

    Widget button = Semantics(
      button: true,
      enabled: _isInteractive,
      label: widget.tooltip,
      child: MouseRegion(
        cursor: _isInteractive
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onEnter: (_) {
          if (_isInteractive) setHovered(true);
        },
        onExit: (_) => setHovered(false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) {
            if (!_isInteractive) return;
            if (widget.enableHaptics) {
              HapticFeedback.lightImpact();
            }
            pressDownSpring(triggerSheen: widget.enableSheen);
          },
          onTapUp: (_) => releaseSpring(fromTapUp: true),
          onTapCancel: () => releaseSpring(fromTapUp: false),
          onTap: () {
            if (!_isInteractive) return;
            widget.onPressed?.call();
          },
          child: SizedBox(
            width: widget.size,
            height: widget.size + widget.lipHeight,
            child: AnimatedBuilder(
              animation: _combinedAnimation,
              child: Icon(
                widget.icon,
                size: resolvedIconSize,
                color: palette.foreground,
              ),
              builder: (context, child) {
                final double rawT = _pressSpring.value;
                final double pressT = rawT.clamp(0.0, 1.12);
                final double rebound = (-rawT).clamp(0.0, 0.25);

                final double topOffset =
                    (depressTravel * rawT).clamp(0.0, widget.lipHeight);
                final double remainingLip =
                    (widget.lipHeight - topOffset).clamp(0.0, widget.lipHeight);

                final double scaleX =
                    1.0 + (0.022 * pressT) - (0.018 * rebound);
                final double scaleY =
                    1.0 - (0.032 * pressT) + (0.032 * rebound);
                final double liftY = (-rebound * 3.2) +
                    ((_isHovered && !_isPressed && _isInteractive) ? -0.8 : 0.0);

                final double shadowAlpha = _isInteractive
                    ? (0.15 * (1.0 - 0.62 * pressT + 0.24 * rebound))
                        .clamp(0.03, 0.22)
                    : 0.03;

                return Transform.translate(
                  offset: Offset(0, liftY),
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.diagonal3Values(scaleX, scaleY, 1.0),
                    child: Padding(
                      padding: EdgeInsets.only(top: topOffset),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: palette.lip,
                          borderRadius: BorderRadius.circular(radius),
                          boxShadow: [
                            BoxShadow(
                              color:
                                  palette.shadow.withValues(alpha: shadowAlpha),
                              blurRadius:
                                  (11.0 - (6.8 * pressT) + (3.0 * rebound))
                                      .clamp(2.0, 18.0),
                              spreadRadius: -1,
                              offset: Offset(
                                0,
                                (4.2 - (3.2 * pressT) + (1.2 * rebound))
                                    .clamp(0.5, 8.0),
                              ),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: EdgeInsets.only(bottom: remainingLip),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(radius),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [palette.faceTop, palette.faceBottom],
                                ),
                                borderRadius: BorderRadius.circular(radius),
                                border: Border.all(
                                  color: palette.border,
                                  width: 1,
                                ),
                              ),
                              child: CustomPaint(
                                foregroundPainter: _TactileLiquidSheenPainter(
                                  sheenProgress: widget.enableSheen
                                      ? _sheenController.value
                                      : 0.0,
                                  pressT: pressT,
                                  borderRadius: radius,
                                  sheenStrength: palette.sheenStrength,
                                  hovered: _isHovered && _isInteractive,
                                  enabled: _isInteractive,
                                ),
                                child: Center(child: child),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );

    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      button = Tooltip(message: widget.tooltip!, child: button);
    }
    return button;
  }
}

/// Chip chọn / bộ lọc dạng viên thuốc 3D vật lý có độ nảy lò xo và gờ nổi khi được chọn.
class Tactile3DPillChip extends StatefulWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final String? emoji;
  final Widget? leading;
  final Color? selectedColor;
  final Color? selectedLipColor;
  final bool compact;
  final bool enableHaptics;
  final bool enableSheen;

  const Tactile3DPillChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.icon,
    this.emoji,
    this.leading,
    this.selectedColor,
    this.selectedLipColor,
    this.compact = false,
    this.enableHaptics = true,
    this.enableSheen = true,
  });

  @override
  State<Tactile3DPillChip> createState() => _Tactile3DPillChipState();
}

class _Tactile3DPillChipState extends State<Tactile3DPillChip>
    with TickerProviderStateMixin, _TactileSpringMixin<Tactile3DPillChip> {
  late final Listenable _combinedAnimation;

  @override
  void initState() {
    super.initState();
    initTactileSprings();
    _combinedAnimation = Listenable.merge([_pressSpring, _sheenController]);
  }

  @override
  void didUpdateWidget(covariant Tactile3DPillChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onTap == null && _isPressed) {
      releaseSpring(fromTapUp: false);
    }
    if (!oldWidget.selected && widget.selected && widget.enableSheen && !_reduceMotion) {
      _sheenController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    disposeTactileSprings();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeFace = widget.selectedColor ?? PlantixTheme.primary;
    final activeLip = widget.selectedLipColor ??
        PlantixTheme.clayButtonLipColor(activeFace);

    final faceTop = widget.selected
        ? Color.lerp(activeFace, Colors.white, 0.10)!
        : const Color(0xFFFFFFFF);
    final faceBottom =
        widget.selected ? activeFace : const Color(0xFFF8FAF8);
    final lipColor = widget.selected ? activeLip : PlantixTheme.surfaceLip;
    final fgColor =
        widget.selected ? Colors.white : PlantixTheme.textSecondary;
    final borderColor = widget.selected
        ? Colors.white.withValues(alpha: 0.18)
        : PlantixTheme.border;

    final maxLip = widget.selected ? 3.0 : 2.0;
    const totalSlotLip = 3.0;
    final depressTravel = (maxLip - 0.45).clamp(0.0, maxLip);

    final padH = widget.compact ? 11.0 : 14.0;
    final padV = widget.compact ? 6.5 : 8.5;
    final isInteractive = widget.onTap != null;

    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      child: MouseRegion(
        cursor:
            isInteractive ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) {
          if (isInteractive) setHovered(true);
        },
        onExit: (_) => setHovered(false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) {
            if (!isInteractive) return;
            if (widget.enableHaptics) {
              HapticFeedback.selectionClick();
            }
            pressDownSpring(triggerSheen: widget.enableSheen);
          },
          onTapUp: (_) => releaseSpring(fromTapUp: true),
          onTapCancel: () => releaseSpring(fromTapUp: false),
          onTap: widget.onTap,
          child: AnimatedBuilder(
            animation: _combinedAnimation,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.leading != null) ...[
                  widget.leading!,
                  const SizedBox(width: 6),
                ] else if (widget.emoji != null &&
                    widget.emoji!.isNotEmpty) ...[
                  Text(
                    widget.emoji!,
                    style: TextStyle(fontSize: widget.compact ? 13 : 14),
                  ),
                  const SizedBox(width: 5),
                ] else if (widget.icon != null) ...[
                  Icon(
                    widget.icon,
                    size: widget.compact ? 14 : 15.5,
                    color: fgColor,
                  ),
                  const SizedBox(width: 5),
                ],
                Flexible(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: widget.compact ? 12 : 12.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.1,
                      color: fgColor,
                      height: 1.15,
                    ),
                  ),
                ),
              ],
            ),
            builder: (context, child) {
              final double rawT = _pressSpring.value;
              final double pressT = rawT.clamp(0.0, 1.12);
              final double rebound = (-rawT).clamp(0.0, 0.24);

              final double restTopSpacer = totalSlotLip - maxLip;
              final double depressed = (depressTravel * rawT).clamp(0.0, maxLip);
              final double topOffset = restTopSpacer + depressed;
              final double remainingLip = (maxLip - depressed).clamp(0.0, maxLip);

              final double scaleX =
                  1.0 + (0.015 * pressT) - (0.014 * rebound);
              final double scaleY =
                  1.0 - (0.024 * pressT) + (0.026 * rebound);
              final double liftY = (-rebound * 2.8) +
                  ((_isHovered && !_isPressed && isInteractive) ? -0.6 : 0.0);

              return Transform.translate(
                offset: Offset(0, liftY),
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.diagonal3Values(scaleX, scaleY, 1.0),
                  child: Padding(
                    padding: EdgeInsets.only(top: topOffset),
                    child: AnimatedContainer(
                      duration: PlantixTheme.fastSpringDuration,
                      curve: PlantixTheme.smoothCurve,
                      decoration: BoxDecoration(
                        color: lipColor,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: [
                          BoxShadow(
                            color: (widget.selected
                                    ? activeFace
                                    : const Color(0xFF16221B))
                                .withValues(
                              alpha: widget.selected
                                  ? (0.19 *
                                          (1.0 -
                                              0.58 * pressT +
                                              0.22 * rebound))
                                      .clamp(0.04, 0.28)
                                  : (0.05 * (1.0 - 0.50 * pressT))
                                      .clamp(0.01, 0.10),
                            ),
                            blurRadius: widget.selected
                                ? (10.5 - 5.5 * pressT + 2.5 * rebound)
                                    .clamp(3.0, 16.0)
                                : (6.0 - 3.0 * pressT).clamp(2.0, 10.0),
                            offset: Offset(
                              0,
                              widget.selected
                                  ? (3.5 - 2.5 * pressT + 1.0 * rebound)
                                      .clamp(0.5, 6.0)
                                  : (2.0 - 1.2 * pressT).clamp(0.4, 4.0),
                            ),
                          ),
                        ],
                      ),
                      padding: EdgeInsets.only(bottom: remainingLip),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: AnimatedContainer(
                          duration: PlantixTheme.fastSpringDuration,
                          curve: PlantixTheme.smoothCurve,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [faceTop, faceBottom],
                            ),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: borderColor, width: 1),
                          ),
                          child: CustomPaint(
                            foregroundPainter: _TactileLiquidSheenPainter(
                              sheenProgress: widget.enableSheen
                                  ? _sheenController.value
                                  : 0.0,
                              pressT: pressT,
                              borderRadius: 18.0,
                              sheenStrength: widget.selected ? 0.34 : 0.22,
                              hovered: _isHovered && isInteractive,
                              enabled: isInteractive,
                            ),
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: padH,
                                vertical: padV,
                              ),
                              child: child,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
