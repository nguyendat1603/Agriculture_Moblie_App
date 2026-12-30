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

/// Nút bấm Precision AgriTech sắc cạnh với phản hồi lò xo mượt mà.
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

    final resolvedPadding = widget.padding ??
        (widget.compact
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
            : const EdgeInsets.symmetric(horizontal: 16, vertical: 12));
    final radius = PlantixTheme.sharpenControlRadius(
      widget.compact
          ? (widget.borderRadius - 2).clamp(6.0, 10.0)
          : widget.borderRadius,
    );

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
              final double pressT = rawT.clamp(0.0, 1.0);
              final double scale = 1.0 - (0.016 * pressT);

              final Color resolvedFace = _isHovered && _isInteractive
                  ? Color.lerp(palette.faceBottom, Colors.white, 0.06)!
                  : (pressT > 0.25 && _isInteractive
                      ? Color.lerp(palette.faceBottom, Colors.black, 0.05)!
                      : palette.faceBottom);

              return Transform.scale(
                scale: scale,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: resolvedFace,
                    borderRadius: BorderRadius.circular(radius),
                    border: Border.all(
                      color: widget.variant == TactileButtonVariant.primary ||
                              widget.variant == TactileButtonVariant.danger
                          ? Colors.black.withValues(alpha: 0.08)
                          : palette.border,
                      width: 1,
                    ),
                    boxShadow: _isInteractive &&
                            (widget.variant == TactileButtonVariant.primary ||
                                widget.variant == TactileButtonVariant.danger)
                        ? [
                            BoxShadow(
                              color: palette.shadow.withValues(
                                alpha: (0.14 * (1.0 - 0.6 * pressT))
                                    .clamp(0.02, 0.16),
                              ),
                              blurRadius: (8.0 - 4.0 * pressT).clamp(2.0, 10.0),
                              offset: Offset(
                                0,
                                (2.5 - 1.5 * pressT).clamp(0.5, 3.0),
                              ),
                            ),
                          ]
                        : null,
                  ),
                  child: Padding(
                    padding: resolvedPadding,
                    child: child,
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

    final radius =
        widget.circular ? PlantixTheme.radiusControl + 2.0 : PlantixTheme.radiusControl;
    final resolvedIconSize = widget.iconSize ?? (widget.size * 0.48);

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
            pressDownSpring(triggerSheen: false);
          },
          onTapUp: (_) => releaseSpring(fromTapUp: true),
          onTapCancel: () => releaseSpring(fromTapUp: false),
          onTap: () {
            if (!_isInteractive) return;
            widget.onPressed?.call();
          },
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: AnimatedBuilder(
              animation: _combinedAnimation,
              child: Icon(
                widget.icon,
                size: resolvedIconSize,
                color: palette.foreground,
              ),
              builder: (context, child) {
                final double pressT = _pressSpring.value.clamp(0.0, 1.0);
                final double scale = 1.0 - (0.025 * pressT);
                final Color face = _isHovered && _isInteractive
                    ? Color.lerp(palette.faceBottom, Colors.white, 0.06)!
                    : palette.faceBottom;

                return Transform.scale(
                  scale: scale,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: face,
                      borderRadius: BorderRadius.circular(radius),
                      border: Border.all(
                        color: resolvedVariant == TactileButtonVariant.primary ||
                                resolvedVariant == TactileButtonVariant.danger
                            ? Colors.black.withValues(alpha: 0.08)
                            : palette.border,
                        width: 1,
                      ),
                    ),
                    child: Center(child: child),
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
    final faceColor = widget.selected ? activeFace : PlantixTheme.surface;
    final fgColor =
        widget.selected ? Colors.white : PlantixTheme.textSecondary;
    final borderColor = widget.selected
        ? Color.lerp(activeFace, Colors.black, 0.12)!
        : PlantixTheme.inputBorder;
    const double chipRadius = 7.0;

    final padH = widget.compact ? 10.5 : 13.0;
    final padV = widget.compact ? 6.5 : 8.0;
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
            pressDownSpring(triggerSheen: false);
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
              final double pressT = _pressSpring.value.clamp(0.0, 1.0);
              final double scale = 1.0 - (0.018 * pressT);

              return Transform.scale(
                scale: scale,
                child: AnimatedContainer(
                  duration: PlantixTheme.fastSpringDuration,
                  curve: PlantixTheme.smoothCurve,
                  decoration: BoxDecoration(
                    color: _isHovered && !widget.selected && isInteractive
                        ? PlantixTheme.surfaceSubtle
                        : faceColor,
                    borderRadius: BorderRadius.circular(chipRadius),
                    border: Border.all(color: borderColor, width: 1),
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: padH,
                    vertical: padV,
                  ),
                  child: child,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
