import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';

/// Biến thể màu sắc Soft 3D Clay cho nút bấm vật lý.
enum TactileButtonVariant {
  primary,
  tonal,
  surface,
  danger,
}

class _TactilePalette {
  final Color faceTop;
  final Color faceBottom;
  final Color lip;
  final Color foreground;
  final Color border;
  final Color shadow;

  const _TactilePalette({
    required this.faceTop,
    required this.faceBottom,
    required this.lip,
    required this.foreground,
    required this.border,
    required this.shadow,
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
      );
    }

    if (customFaceColor != null) {
      final lip =
          customLipColor ?? PlantixTheme.clayButtonLipColor(customFaceColor);
      final luminance = customFaceColor.computeLuminance();
      final fg = customForegroundColor ??
          (luminance > 0.55 ? PlantixTheme.textPrimary : Colors.white);
      final topLight = Color.lerp(customFaceColor, Colors.white, 0.08)!;
      return _TactilePalette(
        faceTop: topLight,
        faceBottom: customFaceColor,
        lip: lip,
        foreground: fg,
        border: luminance > 0.55
            ? Color.lerp(lip, Colors.white, 0.35)!
            : Colors.white.withValues(alpha: 0.18),
        shadow: lip,
      );
    }

    switch (variant) {
      case TactileButtonVariant.primary:
        return _TactilePalette(
          faceTop: const Color(0xFF267247),
          faceBottom: PlantixTheme.primary,
          lip: PlantixTheme.primaryLip,
          foreground: customForegroundColor ?? Colors.white,
          border: Colors.white.withValues(alpha: 0.16),
          shadow: PlantixTheme.primaryLip,
        );
      case TactileButtonVariant.tonal:
        return _TactilePalette(
          faceTop: const Color(0xFFF3F9F5),
          faceBottom: PlantixTheme.primaryTint,
          lip: PlantixTheme.tonalLip,
          foreground: customForegroundColor ?? PlantixTheme.primary,
          border: const Color(0xFFD2E5D9),
          shadow: const Color(0xFF1F5E3B),
        );
      case TactileButtonVariant.surface:
        return _TactilePalette(
          faceTop: const Color(0xFFFFFFFF),
          faceBottom: const Color(0xFFF8FAF8),
          lip: PlantixTheme.surfaceLip,
          foreground: customForegroundColor ?? PlantixTheme.textPrimary,
          border: PlantixTheme.border,
          shadow: const Color(0xFF16221B),
        );
      case TactileButtonVariant.danger:
        return _TactilePalette(
          faceTop: const Color(0xFFD83636),
          faceBottom: PlantixTheme.coral,
          lip: PlantixTheme.dangerLip,
          foreground: customForegroundColor ?? Colors.white,
          border: Colors.white.withValues(alpha: 0.15),
          shadow: PlantixTheme.dangerLip,
        );
    }
  }
}

/// Nút bấm 3D vật lý kiểu Duolingo/Planta có gờ đáy thật (lipHeight: 4.0).
/// Khi nhấn xuống, mặt nút lún mượt 3.5px (110ms) kèm rung phản hồi nhẹ và bật trở lại khi thả.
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
  }) : assert(
          label != null || child != null,
          'Either label or child must be provided.',
        );

  @override
  State<Tactile3DButton> createState() => _Tactile3DButtonState();
}

class _Tactile3DButtonState extends State<Tactile3DButton> {
  bool _isPressed = false;

  bool get _isInteractive =>
      widget.enabled && !widget.isLoading && widget.onPressed != null;

  void _setPressed(bool down) {
    if (_isPressed == down) return;
    setState(() => _isPressed = down);
  }

  void _handleTapDown(TapDownDetails _) {
    if (!_isInteractive) return;
    HapticFeedback.lightImpact();
    _setPressed(true);
  }

  void _handleTapUp(TapUpDetails _) {
    _setPressed(false);
  }

  void _handleTapCancel() {
    _setPressed(false);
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
    final depressTravel = (effectiveLip - 0.5).clamp(0.0, effectiveLip);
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
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: _handleTapDown,
          onTapUp: _handleTapUp,
          onTapCancel: _handleTapCancel,
          onTap: _handleTap,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: _isPressed ? 1.0 : 0.0),
            duration: _isPressed
                ? PlantixTheme.pressDuration
                : PlantixTheme.fastSpringDuration,
            curve: PlantixTheme.smoothCurve,
            builder: (context, t, child) {
              final topOffset = depressTravel * t;
              final remainingLip =
                  (effectiveLip - topOffset).clamp(0.0, effectiveLip);
              final shadowOpacity = _isInteractive
                  ? (0.16 * (1.0 - 0.65 * t)).clamp(0.03, 0.2)
                  : 0.04;

              return Padding(
                padding: EdgeInsets.only(top: topOffset),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.lip,
                    borderRadius: BorderRadius.circular(radius),
                    boxShadow: [
                      BoxShadow(
                        color: palette.shadow.withValues(alpha: shadowOpacity),
                        blurRadius: 12 - (8 * t),
                        spreadRadius: -2,
                        offset: Offset(0, 5 - (4 * t)),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: EdgeInsets.only(bottom: remainingLip),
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
                      child: Padding(
                        padding: resolvedPadding,
                        child: child,
                      ),
                    ),
                  ),
                ),
              );
            },
            child: faceContent,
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

/// Nút icon 3D vật lý dạng tròn hoặc squircle có gờ đáy + nhấn lún đàn hồi.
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
  });

  @override
  State<Tactile3DIconButton> createState() => _Tactile3DIconButtonState();
}

class _Tactile3DIconButtonState extends State<Tactile3DIconButton> {
  bool _isPressed = false;

  bool get _isInteractive => widget.enabled && widget.onPressed != null;

  void _setPressed(bool down) {
    if (_isPressed == down) return;
    setState(() => _isPressed = down);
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
        (widget.lipHeight - 0.5).clamp(0.0, widget.lipHeight);
    final resolvedIconSize = widget.iconSize ?? (widget.size * 0.46);

    Widget button = Semantics(
      button: true,
      enabled: _isInteractive,
      label: widget.tooltip,
      child: MouseRegion(
        cursor: _isInteractive
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) {
            if (!_isInteractive) return;
            HapticFeedback.lightImpact();
            _setPressed(true);
          },
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          onTap: () {
            if (!_isInteractive) return;
            widget.onPressed?.call();
          },
          child: SizedBox(
            width: widget.size,
            height: widget.size + widget.lipHeight,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: _isPressed ? 1.0 : 0.0),
              duration: _isPressed
                  ? PlantixTheme.pressDuration
                  : PlantixTheme.fastSpringDuration,
              curve: PlantixTheme.smoothCurve,
              builder: (context, t, child) {
                final topOffset = depressTravel * t;
                final remainingLip =
                    (widget.lipHeight - topOffset).clamp(0.0, widget.lipHeight);
                final shadowAlpha = _isInteractive
                    ? (0.14 * (1.0 - 0.6 * t)).clamp(0.03, 0.18)
                    : 0.03;

                return Padding(
                  padding: EdgeInsets.only(top: topOffset),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.lip,
                      borderRadius: BorderRadius.circular(radius),
                      boxShadow: [
                        BoxShadow(
                          color: palette.shadow.withValues(alpha: shadowAlpha),
                          blurRadius: 10 - (6 * t),
                          spreadRadius: -1,
                          offset: Offset(0, 4 - (3 * t)),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: EdgeInsets.only(bottom: remainingLip),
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
                        child: Center(child: child),
                      ),
                    ),
                  ),
                );
              },
              child: Icon(
                widget.icon,
                size: resolvedIconSize,
                color: palette.foreground,
              ),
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

/// Chip chọn / bộ lọc dạng viên thuốc 3D vật lý có độ nảy và gờ nổi khi được chọn.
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
  });

  @override
  State<Tactile3DPillChip> createState() => _Tactile3DPillChipState();
}

class _Tactile3DPillChipState extends State<Tactile3DPillChip> {
  bool _isPressed = false;

  void _setPressed(bool down) {
    if (_isPressed == down) return;
    setState(() => _isPressed = down);
  }

  @override
  Widget build(BuildContext context) {
    final activeFace = widget.selectedColor ?? PlantixTheme.primary;
    final activeLip = widget.selectedLipColor ??
        PlantixTheme.clayButtonLipColor(activeFace);

    final faceTop = widget.selected
        ? Color.lerp(activeFace, Colors.white, 0.08)!
        : const Color(0xFFFFFFFF);
    final faceBottom =
        widget.selected ? activeFace : const Color(0xFFF8FAF8);
    final lipColor = widget.selected ? activeLip : PlantixTheme.surfaceLip;
    final fgColor =
        widget.selected ? Colors.white : PlantixTheme.textSecondary;
    final borderColor = widget.selected
        ? Colors.white.withValues(alpha: 0.16)
        : PlantixTheme.border;

    final maxLip = widget.selected ? 3.0 : 2.0;
    const totalSlotLip = 3.0;
    final depressTravel = (maxLip - 0.5).clamp(0.0, maxLip);

    final padH = widget.compact ? 11.0 : 14.0;
    final padV = widget.compact ? 6.5 : 8.5;

    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      child: MouseRegion(
        cursor: widget.onTap != null
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) {
            if (widget.onTap == null) return;
            HapticFeedback.selectionClick();
            _setPressed(true);
          },
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          onTap: widget.onTap,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: _isPressed ? 1.0 : 0.0),
            duration: PlantixTheme.pressDuration,
            curve: PlantixTheme.smoothCurve,
            builder: (context, t, child) {
              final restTopSpacer = totalSlotLip - maxLip;
              final topOffset = restTopSpacer + depressTravel * t;
              final remainingLip =
                  (maxLip - depressTravel * t).clamp(0.0, maxLip);

              return Padding(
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
                              ? (0.18 * (1.0 - 0.55 * t))
                              : (0.045 * (1.0 - 0.5 * t)),
                        ),
                        blurRadius: widget.selected ? 10 : 6,
                        offset: Offset(0, widget.selected ? 3.5 : 2),
                      ),
                    ],
                  ),
                  padding: EdgeInsets.only(bottom: remainingLip),
                  child: AnimatedContainer(
                    duration: PlantixTheme.fastSpringDuration,
                    curve: PlantixTheme.smoothCurve,
                    padding: EdgeInsets.symmetric(
                      horizontal: padH,
                      vertical: padV,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [faceTop, faceBottom],
                      ),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: borderColor, width: 1),
                    ),
                    child: child,
                  ),
                ),
              );
            },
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
          ),
        ),
      ),
    );
  }
}
