import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';

/// Tông độ tương phản cho bề mặt kính nước xanh lá (`LiquidGlassSurface`).
enum LiquidGlassTone {
  /// Kính xanh ngọc nhạt trong suốt — dùng cho thẻ nông học, khung ghi chú,
  /// huy hiệu (đi kèm chữ xanh đậm `PlantixTheme.primaryDark` / `textPrimary`).
  light,

  /// Kính xanh lục bảo sâu trong suốt — dùng cho hero banner, header thời tiết,
  /// thẻ tổng quan (đi kèm chữ trắng sắc nét đạt chuẩn tương phản WCAG).
  deep,
}

/// Bề mặt kính xanh lá trong suốt hiệu năng cao (60fps trên di động):
/// - Nền kính lục bảo/ngọc bích nhiều lớp với mặc định `enableBlur: false` và
///   `showBubbles: false` để tránh tốn GPU `BackdropFilter` chồng lớp
/// - Sóng nước nhẹ mượt mà & vệt phản chiếu thủy tinh cong dọc mép trên
/// - Chỉ khởi tạo `AnimationController` khi thực sự cần chạy sóng (`animate: true`)
/// - Giữ độ tương phản chữ cao và tôn trọng `MediaQuery.disableAnimations`.
class LiquidGlassSurface extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final LiquidGlassTone tone;
  final Color? tintColor;
  final Color? secondaryTintColor;
  final Gradient? gradient;
  final Color? borderColor;
  final double blurSigma;
  final bool enableBlur;
  final bool elevated;
  final bool animate;
  final bool showWaves;
  final bool showBubbles;
  final double waveIntensity;
  final double? width;
  final double? height;
  final VoidCallback? onTap;

  /// Cho phép bật vòng lặp sóng liên tục trong `AutomatedTestWidgetsFlutterBinding`
  /// khi viết test kiểm chứng từng khung hình animation.
  @visibleForTesting
  static bool allowAmbientLoopInTests = false;

  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.borderRadius = PlantixTheme.radiusCard,
    this.tone = LiquidGlassTone.light,
    this.tintColor,
    this.secondaryTintColor,
    this.gradient,
    this.borderColor,
    this.blurSigma = 8.0,
    this.enableBlur = false,
    this.elevated = false,
    this.animate = true,
    this.showWaves = true,
    this.showBubbles = false,
    this.waveIntensity = 1.0,
    this.width,
    this.height,
    this.onTap,
  });

  /// Biến thể nhỏ gọn hình nhãn kỹ thuật bo sắc (0 Ticker).
  const LiquidGlassSurface.badge({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
    this.margin,
    this.borderRadius = PlantixTheme.radiusBadge,
    this.tone = LiquidGlassTone.light,
    this.tintColor,
    this.secondaryTintColor,
    this.gradient,
    this.borderColor,
    this.blurSigma = 6.0,
    this.enableBlur = false,
    this.elevated = false,
    this.animate = false,
    this.showWaves = false,
    this.showBubbles = false,
    this.waveIntensity = 0.85,
    this.width,
    this.height,
    this.onTap,
  });

  @override
  State<LiquidGlassSurface> createState() => _LiquidGlassSurfaceState();
}

class _LiquidGlassSurfaceState extends State<LiquidGlassSurface>
    with SingleTickerProviderStateMixin {
  static const double _staticPhase = 0.24;

  AnimationController? _ambientController;
  bool _isPressed = false;

  static bool get _isAutomatedTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('AutomatedTest');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAmbientTicker();
  }

  @override
  void didUpdateWidget(covariant LiquidGlassSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate ||
        oldWidget.showWaves != widget.showWaves ||
        oldWidget.showBubbles != widget.showBubbles) {
      _syncAmbientTicker();
    }
  }

  void _syncAmbientTicker() {
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final hasAnimatedLayer = widget.showWaves || widget.showBubbles;
    final allowLoop = widget.animate &&
        hasAnimatedLayer &&
        !disableAnimations &&
        (!_isAutomatedTestBinding || LiquidGlassSurface.allowAmbientLoopInTests);

    if (allowLoop) {
      _ambientController ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 7200),
        value: _staticPhase,
      );
      if (!_ambientController!.isAnimating) {
        _ambientController!.repeat();
      }
    } else {
      if (_ambientController != null && _ambientController!.isAnimating) {
        _ambientController!.stop();
      }
    }
  }

  @override
  void dispose() {
    _ambientController?.dispose();
    super.dispose();
  }

  Gradient _resolvedGradient() {
    if (widget.gradient != null) return widget.gradient!;
    final isDeep = widget.tone == LiquidGlassTone.deep;

    if (widget.tintColor != null) {
      final primary = widget.tintColor!;
      final secondary = widget.secondaryTintColor ??
          Color.lerp(
            primary,
            isDeep ? PlantixTheme.liquidJade : PlantixTheme.liquidAqua,
            0.35,
          )!;
      if (isDeep) {
        final deepStart = Color.lerp(primary, const Color(0xFF0A3320), 0.34)!;
        final deepEnd = Color.lerp(secondary, const Color(0xFF145C3A), 0.22)!;
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            deepStart.withValues(alpha: 0.93),
            primary.withValues(alpha: 0.89),
            deepEnd.withValues(alpha: 0.86),
          ],
          stops: const [0.0, 0.54, 1.0],
        );
      }
      return LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(Colors.white, primary, 0.14)!.withValues(alpha: 0.92),
          Color.lerp(Colors.white, primary, 0.22)!.withValues(alpha: 0.88),
          Color.lerp(Colors.white, secondary, 0.20)!.withValues(alpha: 0.86),
        ],
        stops: const [0.0, 0.55, 1.0],
      );
    }

    return isDeep
        ? PlantixTheme.liquidGreenHeroGradient
        : PlantixTheme.liquidGreenGlassGradient;
  }

  Widget _buildPainterLayer({
    required bool isDeep,
    required Color waveTint,
    required Color secondaryWaveTint,
  }) {
    final controller = _ambientController;
    final clampedIntensity = widget.waveIntensity.clamp(0.3, 2.2);

    if (controller == null || !widget.animate) {
      return CustomPaint(
        painter: _LiquidGlassSurfacePainter(
          phase: _staticPhase,
          isDeep: isDeep,
          waveTint: waveTint,
          secondaryTint: secondaryWaveTint,
          borderRadius: widget.borderRadius,
          showWaves: widget.showWaves,
          showBubbles: widget.showBubbles,
          waveIntensity: clampedIntensity,
        ),
      );
    }

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        return CustomPaint(
          painter: _LiquidGlassSurfacePainter(
            phase: controller.value,
            isDeep: isDeep,
            waveTint: waveTint,
            secondaryTint: secondaryWaveTint,
            borderRadius: widget.borderRadius,
            showWaves: widget.showWaves,
            showBubbles: widget.showBubbles,
            waveIntensity: clampedIntensity,
          ),
        );
      },
    );
  }

  Widget _buildSurface() {
    final isDeep = widget.tone == LiquidGlassTone.deep;
    final crispRadius = widget.borderRadius >= 900.0
        ? PlantixTheme.radiusControl + 2.0
        : PlantixTheme.sharpenCardRadius(widget.borderRadius);
    final radius = BorderRadius.circular(crispRadius);
    final waveTint = widget.tintColor ??
        (isDeep ? PlantixTheme.liquidJade : PlantixTheme.liquidEmerald);
    final secondaryWaveTint = widget.secondaryTintColor ??
        (isDeep ? PlantixTheme.liquidAqua : PlantixTheme.liquidJade);
    final borderColor = widget.borderColor ??
        (isDeep
            ? Colors.white.withValues(alpha: 0.24)
            : PlantixTheme.primaryBorder);

    Widget glassBody = Stack(
      children: [
        // 1. Nền kính xanh lá trong suốt nhiều lớp
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: _resolvedGradient(),
            ),
          ),
        ),
        // 2. Lớp sóng nước nhẹ & vệt sáng thủy tinh pha lê (RepaintBoundary cô lập)
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: _buildPainterLayer(
                isDeep: isDeep,
                waveTint: waveTint,
                secondaryWaveTint: secondaryWaveTint,
              ),
            ),
          ),
        ),
        // 3. Nội dung chính với độ tương phản rõ nét
        Padding(
          padding: widget.padding,
          child: widget.child,
        ),
      ],
    );

    if (widget.enableBlur && widget.blurSigma > 0.1) {
      glassBody = BackdropFilter(
        filter: ui.ImageFilter.blur(
          sigmaX: widget.blurSigma,
          sigmaY: widget.blurSigma,
        ),
        child: glassBody,
      );
    }

    return Container(
      width: widget.width,
      height: widget.height,
      margin: widget.margin,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: borderColor, width: 1.15),
        boxShadow: PlantixTheme.liquidGreenShadows(
          elevated: widget.elevated,
          dark: isDeep,
          tint: widget.tintColor,
        ),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: glassBody,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) {
      return _buildSurface();
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          HapticFeedback.selectionClick();
          setState(() => _isPressed = true);
        },
        onTapUp: (_) => setState(() => _isPressed = false),
        onTapCancel: () => setState(() => _isPressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _isPressed ? 0.985 : 1.0,
          duration: _isPressed
              ? PlantixTheme.pressDuration
              : PlantixTheme.fastSpringDuration,
          curve: PlantixTheme.smoothCurve,
          child: _buildSurface(),
        ),
      ),
    );
  }
}

class _LiquidGlassSurfacePainter extends CustomPainter {
  final double phase;
  final bool isDeep;
  final Color waveTint;
  final Color secondaryTint;
  final double borderRadius;
  final bool showWaves;
  final bool showBubbles;
  final double waveIntensity;

  const _LiquidGlassSurfacePainter({
    required this.phase,
    required this.isDeep,
    required this.waveTint,
    required this.secondaryTint,
    required this.borderRadius,
    required this.showWaves,
    required this.showBubbles,
    required this.waveIntensity,
  });

  static const List<(double x, double y, double r, double speed)> _bubbles = [
    (0.14, 0.24, 2.0, 1.0),
    (0.36, 0.72, 1.6, 1.0),
    (0.58, 0.42, 2.1, 2.0),
    (0.78, 0.80, 1.7, 1.0),
    (0.90, 0.34, 1.8, 1.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 1 || size.height <= 1) return;

    final w = size.width;
    final h = size.height;
    final theta = phase * math.pi * 2.0;

    // 1. Ánh sáng khúc xạ (chỉ vẽ khi bề mặt có sóng để badge/chip giữ chi phí tối thiểu)
    if (showWaves) {
      _paintCaustics(canvas, w, h, theta);
      _paintWaterWaves(canvas, w, h, theta);
    }

    // 2. Bỏ qua hoàn toàn bọt nước khi `showBubbles == false` (mặc định tối ưu 60fps)
    if (showBubbles && h >= 44) {
      _paintBubbles(canvas, w, h, theta);
    }

    // 3. Vệt phản chiếu thủy tinh cong dọc cạnh trên & ánh sáng phản xạ cạnh dưới
    _paintGlassSpecularRim(canvas, w, h);
  }

  void _paintCaustics(Canvas canvas, double w, double h, double theta) {
    final caustic1Center = Offset(
      w * (0.26 + 0.12 * math.sin(theta)),
      h * (0.28 + 0.10 * math.cos(theta)),
    );
    final caustic2Center = Offset(
      w * (0.76 + 0.11 * math.cos(theta + 0.8)),
      h * (0.64 + 0.12 * math.sin(theta * 2.0)),
    );

    final radius1 = math.max(w * 0.34, h * 0.68);
    final radius2 = math.max(w * 0.28, h * 0.58);

    final color1 = isDeep
        ? secondaryTint.withValues(alpha: 0.15)
        : Colors.white.withValues(alpha: 0.38);
    final color2 = isDeep
        ? waveTint.withValues(alpha: 0.13)
        : waveTint.withValues(alpha: 0.11);

    _drawSoftOrb(canvas, caustic1Center, radius1, color1);
    _drawSoftOrb(canvas, caustic2Center, radius2, color2);
  }

  void _drawSoftOrb(Canvas canvas, Offset center, double radius, Color color) {
    final paint = Paint()
      ..style = PaintingStyle.fill
      ..shader = ui.Gradient.radial(
        center,
        radius,
        [color, color.withValues(alpha: 0.0)],
        const [0.0, 1.0],
      );
    canvas.drawCircle(center, radius, paint);
  }

  void _paintWaterWaves(Canvas canvas, double w, double h, double theta) {
    final ampBack = (h * 0.06 * waveIntensity).clamp(2.2, 10.0);
    final ampFront = (h * 0.05 * waveIntensity).clamp(1.8, 8.5);
    const steps = 22;

    // Lớp sóng sau (chậm & ngược pha)
    final backPath = Path()..moveTo(0, h);
    for (int i = 0; i <= steps; i++) {
      final frac = i / steps;
      final x = w * frac;
      final y = h * 0.63 +
          math.sin(frac * math.pi * 2.0 - theta + 0.6) * ampBack +
          math.cos(frac * math.pi * 3.5 + theta) * (ampBack * 0.24);
      backPath.lineTo(x, y);
    }
    backPath
      ..lineTo(w, h)
      ..close();

    final backPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, h * 0.50),
        Offset(0, h),
        isDeep
            ? [
                secondaryTint.withValues(alpha: 0.15),
                waveTint.withValues(alpha: 0.04),
              ]
            : [
                waveTint.withValues(alpha: 0.12),
                secondaryTint.withValues(alpha: 0.04),
              ],
      );
    canvas.drawPath(backPath, backPaint);

    // Lớp sóng trước (thuận pha) + viền ánh sáng bề mặt sóng
    final frontPath = Path()..moveTo(0, h);
    final crestPath = Path();
    for (int i = 0; i <= steps; i++) {
      final frac = i / steps;
      final x = w * frac;
      final y = h * 0.75 +
          math.sin(frac * math.pi * 2.2 + theta) * ampFront +
          math.sin(frac * math.pi * 1.4 - theta + 1.1) * (ampFront * 0.30);
      frontPath.lineTo(x, y);
      if (i == 0) {
        crestPath.moveTo(x, y);
      } else {
        crestPath.lineTo(x, y);
      }
    }
    frontPath
      ..lineTo(w, h)
      ..close();

    final frontPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, h * 0.62),
        Offset(0, h),
        isDeep
            ? [
                PlantixTheme.liquidFoam.withValues(alpha: 0.12),
                secondaryTint.withValues(alpha: 0.05),
              ]
            : [
                Colors.white.withValues(alpha: 0.26),
                waveTint.withValues(alpha: 0.10),
              ],
      );
    canvas.drawPath(frontPath, frontPaint);

    final crestPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(w, 0),
        [
          Colors.white.withValues(alpha: 0.0),
          (isDeep ? PlantixTheme.liquidFoam : Colors.white)
              .withValues(alpha: isDeep ? 0.22 : 0.50),
          Colors.white.withValues(alpha: 0.0),
        ],
        const [0.05, 0.50, 0.95],
      );
    canvas.drawPath(crestPath, crestPaint);
  }

  void _paintBubbles(Canvas canvas, double w, double h, double theta) {
    final fillPaint = Paint()..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75;
    final glintPaint = Paint()..style = PaintingStyle.fill;

    for (var i = 0; i < _bubbles.length; i++) {
      final (bx, by, br, speed) = _bubbles[i];
      final yNorm = (by - phase * speed) % 1.0;
      final yPos = (yNorm < 0 ? yNorm + 1.0 : yNorm) * h;
      final xPos = w * bx + math.sin(theta + i * 1.4) * 2.5;

      final edgeFade =
          (math.sin((yPos / h).clamp(0.0, 1.0) * math.pi)).clamp(0.0, 1.0);
      final baseAlpha = (isDeep ? 0.24 : 0.38) * edgeFade;
      if (baseAlpha <= 0.02) continue;

      fillPaint.color = (isDeep ? PlantixTheme.liquidFoam : Colors.white)
          .withValues(alpha: baseAlpha * 0.42);
      strokePaint.color = (isDeep ? PlantixTheme.liquidFoam : Colors.white)
          .withValues(alpha: baseAlpha);
      glintPaint.color =
          Colors.white.withValues(alpha: (baseAlpha * 1.35).clamp(0.0, 1.0));

      final center = Offset(xPos, yPos);
      canvas.drawCircle(center, br, fillPaint);
      canvas.drawCircle(center, br, strokePaint);
      canvas.drawCircle(
        Offset(xPos - br * 0.32, yPos - br * 0.32),
        br * 0.28,
        glintPaint,
      );
    }
  }

  void _paintGlassSpecularRim(Canvas canvas, double w, double h) {
    // Vệt sáng phản chiếu thủy tinh dọc mép trên
    final inset = (borderRadius * 0.48).clamp(8.0, w * 0.24);
    final sheenHeight = (h * 0.16).clamp(3.0, 14.0);
    final topSheenRect = Rect.fromLTWH(
      inset,
      1.0,
      math.max(0.0, w - inset * 2.0),
      sheenHeight,
    );
    if (topSheenRect.width > 4) {
      final sheenPaint = Paint()
        ..shader = ui.Gradient.linear(
          topSheenRect.topCenter,
          topSheenRect.bottomCenter,
          [
            Colors.white.withValues(alpha: isDeep ? 0.24 : 0.70),
            Colors.white.withValues(alpha: 0.0),
          ],
        );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          topSheenRect,
          Radius.circular(sheenHeight),
        ),
        sheenPaint,
      );
    }

    // Dải sáng khúc xạ mảnh phía đáy bề mặt kính
    final bottomGlowRect = Rect.fromLTWH(
      inset * 1.15,
      h - 3.0,
      math.max(0.0, w - inset * 2.3),
      2.2,
    );
    if (bottomGlowRect.width > 4) {
      final bottomPaint = Paint()
        ..shader = ui.Gradient.linear(
          bottomGlowRect.centerLeft,
          bottomGlowRect.centerRight,
          [
            Colors.transparent,
            (isDeep ? PlantixTheme.liquidJade : PlantixTheme.liquidEmerald)
                .withValues(alpha: isDeep ? 0.34 : 0.22),
            Colors.transparent,
          ],
          const [0.0, 0.5, 1.0],
        );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bottomGlowRect, const Radius.circular(999)),
        bottomPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LiquidGlassSurfacePainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.isDeep != isDeep ||
        oldDelegate.waveTint != waveTint ||
        oldDelegate.secondaryTint != secondaryTint ||
        oldDelegate.showWaves != showWaves ||
        oldDelegate.showBubbles != showBubbles ||
        oldDelegate.waveIntensity != waveIntensity;
  }
}
