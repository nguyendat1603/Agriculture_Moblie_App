import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Nền thực vật nhiệt đới chuyển động chân thực cho cổng Đăng nhập AgriLib:
/// - Gradient tán rừng đón nắng (`#0D2E1C` -> `#184D30` -> `#297349`) + vầng nắng ấm góc trên phải
///   và các tia sáng xiên xuyên tán lá.
/// - 3 lớp lá lá dứa, dương xỉ, tán cây có gân lá cong uốn lượn theo gió đa điều hòa.
/// - Hoa trắng 5 cánh tinh tế cùng cánh hoa rơi và hạt sương nắng trôi mượt vòng lặp vô tận.
class RealisticBotanicalLoginBackdrop extends StatefulWidget {
  final Widget? child;
  final bool? animateOverride;

  const RealisticBotanicalLoginBackdrop({
    super.key,
    this.child,
    this.animateOverride,
  });

  @override
  State<RealisticBotanicalLoginBackdrop> createState() =>
      _RealisticBotanicalLoginBackdropState();
}

class _RealisticBotanicalLoginBackdropState
    extends State<RealisticBotanicalLoginBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  bool get _isAutomatedTestBinding {
    final name = WidgetsBinding.instance.runtimeType.toString();
    return name.contains('AutomatedTestWidgetsFlutterBinding');
  }

  bool _shouldAnimate(BuildContext context) {
    if (widget.animateOverride != null) {
      return widget.animateOverride!;
    }
    if (_isAutomatedTestBinding) {
      return false;
    }
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return !disableAnimations;
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
      value: 0.16,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimationState();
  }

  @override
  void didUpdateWidget(covariant RealisticBotanicalLoginBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animateOverride != widget.animateOverride) {
      _syncAnimationState();
    }
  }

  void _syncAnimationState() {
    if (_shouldAnimate(context)) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      if (_controller.isAnimating) {
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                return CustomPaint(
                  painter: _RealisticBotanicalPainter(
                    phase: _controller.value,
                  ),
                  isComplex: true,
                  willChange: _controller.isAnimating,
                );
              },
            ),
          ),
        ),
        if (widget.child != null) widget.child!,
      ],
    );
  }
}

class _RealisticBotanicalPainter extends CustomPainter {
  final double phase;

  const _RealisticBotanicalPainter({required this.phase});

  double _wind(double offset, {double amplitude = 1.0}) {
    final theta = phase * 2.0 * math.pi + offset;
    final harmonic1 = math.sin(theta);
    final harmonic2 = 0.38 * math.sin(phase * 4.0 * math.pi + offset * 1.7 + 0.9);
    return (harmonic1 + harmonic2) * amplitude;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 1. Atmospheric sunlit forest canopy gradient
    const canopyGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFF0D2E1C),
        Color(0xFF184D30),
        Color(0xFF297349),
        Color(0xFF143E27),
      ],
      stops: [0.0, 0.38, 0.72, 1.0],
    );
    canvas.drawRect(rect, Paint()..shader = canopyGradient.createShader(rect));

    // Warm sun glow from top-right
    final sunCenter = Offset(size.width * 0.88, size.height * 0.08);
    final sunRadius = math.max(size.width, size.height) * 0.68;
    final sunGlow = RadialGradient(
      center: Alignment(
        (sunCenter.dx / size.width) * 2 - 1,
        (sunCenter.dy / size.height) * 2 - 1,
      ),
      radius: 0.95,
      colors: [
        const Color(0xFFFFF4C8).withValues(alpha: 0.36),
        const Color(0xFFA3E89C).withValues(alpha: 0.16),
        const Color(0xFF297349).withValues(alpha: 0.0),
      ],
      stops: const [0.0, 0.34, 1.0],
    );
    canvas.drawCircle(
      sunCenter,
      sunRadius,
      Paint()..shader = sunGlow.createShader(rect),
    );

    // 2. Volumetric diagonal light beams
    _drawLightBeams(canvas, size);

    // 3. Far background foliage layer (Layer 1)
    _drawFarCanopyLayer(canvas, size);

    // 4. Midground curved botanical stems, pandan & veined tropical leaves (Layer 2)
    _drawMidgroundFoliageLayer(canvas, size);

    // 5. Foreground sunlit leaves, fern fronds & delicate white blossoms (Layer 3)
    _drawForegroundFoliageAndBlossoms(canvas, size);

    // 6. Morning dew bokeh & gently drifting sunlit petals
    _drawDewBokehAndPetals(canvas, size);
  }

  void _drawLightBeams(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final beams = [
      (xTop: w * 0.74, widthTop: w * 0.18, xBot: w * 0.06, widthBot: w * 0.34, alpha: 0.085, off: 0.2),
      (xTop: w * 0.90, widthTop: w * 0.22, xBot: w * 0.34, widthBot: w * 0.38, alpha: 0.105, off: 1.4),
      (xTop: w * 1.02, widthTop: w * 0.16, xBot: w * 0.62, widthBot: w * 0.30, alpha: 0.075, off: 2.8),
    ];
    for (final b in beams) {
      final pulse = 0.85 + 0.15 * math.sin(phase * 2.0 * math.pi + b.off);
      final drift = _wind(b.off, amplitude: w * 0.015);
      final path = Path()
        ..moveTo(b.xTop, -20)
        ..lineTo(b.xTop + b.widthTop, -20)
        ..lineTo(b.xBot + b.widthBot + drift, h + 20)
        ..lineTo(b.xBot + drift, h + 20)
        ..close();

      final beamPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            const Color(0xFFFFF8DC).withValues(alpha: b.alpha * pulse),
            const Color(0xFFBFF4C2).withValues(alpha: b.alpha * 0.35 * pulse),
            Colors.transparent,
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Offset.zero & size);
      canvas.drawPath(path, beamPaint);
    }
  }

  void _drawFarCanopyLayer(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final farDark = Paint()..color = const Color(0xFF0A2617).withValues(alpha: 0.58);
    final farMid = Paint()..color = const Color(0xFF133E26).withValues(alpha: 0.52);

    // Top-left drooping canopy silhouettes
    _drawPandanBlade(
      canvas,
      base: Offset(-w * 0.05, h * 0.08),
      tip: Offset(
        w * 0.38 + _wind(0.3, amplitude: 12),
        h * 0.25 + _wind(0.7, amplitude: 6),
      ),
      bend: Offset(w * 0.16, h * 0.06),
      halfWidth: w * 0.075,
      fillPaint: farDark,
    );
    _drawPandanBlade(
      canvas,
      base: Offset(w * 0.04, -10),
      tip: Offset(
        w * 0.32 + _wind(1.1, amplitude: 10),
        h * 0.22 + _wind(1.3, amplitude: 5),
      ),
      bend: Offset(w * 0.22, h * 0.05),
      halfWidth: w * 0.065,
      fillPaint: farMid,
    );

    // Bottom-left and bottom-right broad silhouettes
    _drawBroadLeaf(
      canvas,
      base: Offset(-12, h * 0.92),
      tip: Offset(
        w * 0.44 + _wind(0.9, amplitude: 14),
        h * 0.62 + _wind(1.5, amplitude: 6),
      ),
      width: w * 0.18,
      fillPaint: farDark,
    );
    _drawBroadLeaf(
      canvas,
      base: Offset(w + 12, h * 0.95),
      tip: Offset(
        w * 0.58 + _wind(2.1, amplitude: 15),
        h * 0.64 + _wind(2.4, amplitude: 7),
      ),
      width: w * 0.19,
      fillPaint: farMid,
    );
  }

  void _drawMidgroundFoliageLayer(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final midEmerald = Paint()..color = const Color(0xFF1B5B37).withValues(alpha: 0.86);
    final midCanopy = Paint()..color = const Color(0xFF237246).withValues(alpha: 0.82);
    final veinPaint = Paint()
      ..color = const Color(0xFF7CE095).withValues(alpha: 0.26)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..strokeCap = StrokeCap.round;

    // Graceful arching left pandan cluster
    final leftBase = Offset(w * 0.02, h * 1.02);
    _drawPandanBlade(
      canvas,
      base: leftBase,
      tip: Offset(w * 0.28 + _wind(0.4, amplitude: 16), h * 0.52),
      bend: Offset(w * 0.04, h * 0.72),
      halfWidth: w * 0.046,
      fillPaint: midEmerald,
      veinPaint: veinPaint,
    );
    _drawPandanBlade(
      canvas,
      base: Offset(w * 0.08, h * 1.03),
      tip: Offset(w * 0.42 + _wind(1.2, amplitude: 18), h * 0.66),
      bend: Offset(w * 0.18, h * 0.77),
      halfWidth: w * 0.042,
      fillPaint: midCanopy,
      veinPaint: veinPaint,
    );

    // Graceful arching right pandan & broad tropical leaf cluster
    final rightBase = Offset(w * 0.98, h * 1.02);
    _drawPandanBlade(
      canvas,
      base: rightBase,
      tip: Offset(w * 0.70 + _wind(2.0, amplitude: 16), h * 0.50),
      bend: Offset(w * 0.95, h * 0.72),
      halfWidth: w * 0.048,
      fillPaint: midEmerald,
      veinPaint: veinPaint,
    );
    _drawBroadLeaf(
      canvas,
      base: Offset(w * 0.92, h * 0.84),
      tip: Offset(w * 0.58 + _wind(2.6, amplitude: 13), h * 0.71),
      width: w * 0.115,
      fillPaint: midCanopy,
      veinPaint: veinPaint,
    );

    // Upper-left fern frond hanging into light
    _drawFernFrond(
      canvas,
      origin: Offset(-8, h * 0.16),
      tip: Offset(w * 0.42 + _wind(0.8, amplitude: 14), h * 0.06),
      ctrl: Offset(w * 0.18, h * 0.14),
      leafColor: const Color(0xFF216C41).withValues(alpha: 0.78),
      leafletCount: 11,
      leafletSize: w * 0.055,
    );

    // Upper-right sunlit fern frond
    _drawFernFrond(
      canvas,
      origin: Offset(w + 8, h * 0.20),
      tip: Offset(w * 0.60 + _wind(2.3, amplitude: 12), h * 0.08),
      ctrl: Offset(w * 0.82, h * 0.15),
      leafColor: const Color(0xFF2D8B52).withValues(alpha: 0.68),
      leafletCount: 10,
      leafletSize: w * 0.048,
    );
  }

  void _drawForegroundFoliageAndBlossoms(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final fgLeafDark = Paint()..color = const Color(0xFF174E2F).withValues(alpha: 0.95);
    final fgLeafLit = Paint()..color = const Color(0xFF2EA854).withValues(alpha: 0.88);
    final fgVein = Paint()
      ..color = const Color(0xFFB5F5C2).withValues(alpha: 0.34)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;

    final stemPaint = Paint()
      ..color = const Color(0xFF1F6A40)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;

    // Left foreground curved stem with blossom
    final leftStemTip = Offset(w * 0.22 + _wind(0.5, amplitude: 12), h * 0.76);
    final leftStemPath = Path()
      ..moveTo(-10, h * 0.96)
      ..quadraticBezierTo(w * 0.08, h * 0.83, leftStemTip.dx, leftStemTip.dy);
    canvas.drawPath(leftStemPath, stemPaint);

    _drawBroadLeaf(
      canvas,
      base: Offset(w * 0.04, h * 0.95),
      tip: Offset(w * 0.31 + _wind(1.1, amplitude: 14), h * 0.87),
      width: w * 0.085,
      fillPaint: fgLeafDark,
      veinPaint: fgVein,
    );
    _drawPandanBlade(
      canvas,
      base: Offset(w * 0.12, h * 1.04),
      tip: Offset(w * 0.38 + _wind(1.7, amplitude: 15), h * 0.81),
      bend: Offset(w * 0.20, h * 0.90),
      halfWidth: w * 0.032,
      fillPaint: fgLeafLit,
      veinPaint: fgVein,
    );

    // Right foreground curved stem with blossoms
    final rightStemTip = Offset(w * 0.80 + _wind(2.4, amplitude: 11), h * 0.78);
    final rightStemPath = Path()
      ..moveTo(w + 10, h * 0.96)
      ..quadraticBezierTo(w * 0.90, h * 0.86, rightStemTip.dx, rightStemTip.dy);
    canvas.drawPath(rightStemPath, stemPaint);

    _drawBroadLeaf(
      canvas,
      base: Offset(w * 0.95, h * 0.96),
      tip: Offset(w * 0.68 + _wind(2.9, amplitude: 13), h * 0.88),
      width: w * 0.085,
      fillPaint: fgLeafDark,
      veinPaint: fgVein,
    );
    _drawPandanBlade(
      canvas,
      base: Offset(w * 0.86, h * 1.04),
      tip: Offset(w * 0.60 + _wind(3.4, amplitude: 14), h * 0.83),
      bend: Offset(w * 0.78, h * 0.91),
      halfWidth: w * 0.028,
      fillPaint: fgLeafLit,
      veinPaint: fgVein,
    );

    // Top-right sunlit vine stem
    final topRightTip = Offset(w * 0.76 + _wind(1.9, amplitude: 10), h * 0.14);
    final topRightStem = Path()
      ..moveTo(w * 1.02, h * 0.04)
      ..quadraticBezierTo(w * 0.88, h * 0.10, topRightTip.dx, topRightTip.dy);
    canvas.drawPath(topRightStem, stemPaint);

    // Delicate white botanical blossoms
    _drawBotanicalBlossom(
      canvas,
      center: leftStemTip,
      radius: 16.0,
      rotation: _wind(0.5, amplitude: 0.18),
    );
    _drawBotanicalBlossom(
      canvas,
      center: Offset(
        leftStemTip.dx - 24 + _wind(0.9, amplitude: 4),
        leftStemTip.dy + 28,
      ),
      radius: 11.5,
      rotation: 0.5 + _wind(0.9, amplitude: 0.16),
    );
    _drawBotanicalBlossom(
      canvas,
      center: rightStemTip,
      radius: 15.5,
      rotation: 0.3 + _wind(2.4, amplitude: 0.18),
    );
    _drawBotanicalBlossom(
      canvas,
      center: topRightTip,
      radius: 13.0,
      rotation: 0.7 + _wind(1.9, amplitude: 0.15),
    );
    _drawBotanicalBlossom(
      canvas,
      center: Offset(
        w * 0.18 + _wind(0.7, amplitude: 8),
        h * 0.12 + _wind(1.1, amplitude: 4),
      ),
      radius: 11.0,
      rotation: 0.2 + _wind(0.7, amplitude: 0.14),
    );
  }

  void _drawDewBokehAndPetals(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Morning dew & sunlit canopy bokeh
    const bokehSeeds = [
      (x: 0.14, y: 0.20, r: 5.5, a: 0.20, off: 0.2),
      (x: 0.28, y: 0.14, r: 9.0, a: 0.14, off: 1.1),
      (x: 0.72, y: 0.18, r: 12.0, a: 0.18, off: 2.0),
      (x: 0.86, y: 0.26, r: 7.0, a: 0.22, off: 2.7),
      (x: 0.10, y: 0.68, r: 8.5, a: 0.16, off: 3.4),
      (x: 0.88, y: 0.72, r: 10.5, a: 0.15, off: 4.1),
      (x: 0.54, y: 0.10, r: 6.0, a: 0.20, off: 4.9),
      (x: 0.42, y: 0.88, r: 7.5, a: 0.16, off: 5.6),
    ];

    for (final b in bokehSeeds) {
      final dx = math.sin(phase * 2.0 * math.pi + b.off) * 7.0;
      final dy = math.cos(phase * 2.0 * math.pi + b.off * 1.3) * 6.0;
      final shimmer = 0.72 + 0.28 * math.sin(phase * 4.0 * math.pi + b.off);
      final center = Offset(w * b.x + dx, h * b.y + dy);
      canvas.drawCircle(
        center,
        b.r,
        Paint()..color = const Color(0xFFE9FFF0).withValues(alpha: b.a * shimmer),
      );
      canvas.drawCircle(
        center,
        b.r * 0.45,
        Paint()..color = Colors.white.withValues(alpha: b.a * 1.4 * shimmer),
      );
    }

    // Gently drifting sunlit white petals (seamless periodic wrap)
    const petalSeeds = [
      (x: 0.20, y: 0.12, speed: 1, off: 0.1, scale: 1.0),
      (x: 0.45, y: 0.04, speed: 1, off: 1.7, scale: 0.85),
      (x: 0.78, y: 0.18, speed: 1, off: 3.1, scale: 1.05),
      (x: 0.62, y: 0.36, speed: 1, off: 4.4, scale: 0.78),
      (x: 0.15, y: 0.52, speed: 1, off: 5.2, scale: 0.90),
      (x: 0.88, y: 0.58, speed: 1, off: 2.3, scale: 0.82),
    ];

    final petalPaint = Paint()
      ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.78);

    for (final p in petalSeeds) {
      final t = (phase * p.speed + p.off / (2.0 * math.pi)) % 1.0;
      final px = (w * p.x + math.sin(t * 2.0 * math.pi + p.off) * 28.0 - t * 34.0) % (w + 40);
      final py = ((h * p.y + t * h) % (h + 40)) - 20;
      final angle = t * 2.0 * math.pi + p.off;

      canvas.save();
      canvas.translate(px, py);
      canvas.rotate(angle);
      final path = Path()
        ..moveTo(0, -6.5 * p.scale)
        ..quadraticBezierTo(5.0 * p.scale, -1.5 * p.scale, 0, 6.5 * p.scale)
        ..quadraticBezierTo(-5.0 * p.scale, -1.5 * p.scale, 0, -6.5 * p.scale)
        ..close();
      canvas.drawPath(path, petalPaint);
      canvas.restore();
    }
  }

  void _drawPandanBlade(
    Canvas canvas, {
    required Offset base,
    required Offset tip,
    required Offset bend,
    required double halfWidth,
    required Paint fillPaint,
    Paint? veinPaint,
  }) {
    final dx = tip.dx - base.dx;
    final dy = tip.dy - base.dy;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len < 1.0) return;
    final nx = -dy / len;
    final ny = dx / len;

    final leftCtrl = Offset(bend.dx + nx * halfWidth, bend.dy + ny * halfWidth);
    final rightCtrl = Offset(bend.dx - nx * halfWidth, bend.dy - ny * halfWidth);

    final path = Path()
      ..moveTo(base.dx, base.dy)
      ..quadraticBezierTo(leftCtrl.dx, leftCtrl.dy, tip.dx, tip.dy)
      ..quadraticBezierTo(rightCtrl.dx, rightCtrl.dy, base.dx, base.dy)
      ..close();
    canvas.drawPath(path, fillPaint);

    if (veinPaint != null) {
      final midrib = Path()
        ..moveTo(base.dx, base.dy)
        ..quadraticBezierTo(bend.dx, bend.dy, tip.dx, tip.dy);
      canvas.drawPath(midrib, veinPaint);
    }
  }

  void _drawBroadLeaf(
    Canvas canvas, {
    required Offset base,
    required Offset tip,
    required double width,
    required Paint fillPaint,
    Paint? veinPaint,
  }) {
    final dx = tip.dx - base.dx;
    final dy = tip.dy - base.dy;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len < 1.0) return;
    final nx = -dy / len;
    final ny = dx / len;

    final mid = Offset(base.dx + dx * 0.45, base.dy + dy * 0.45);
    final path = Path()
      ..moveTo(base.dx, base.dy)
      ..quadraticBezierTo(
        mid.dx + nx * width,
        mid.dy + ny * width,
        tip.dx,
        tip.dy,
      )
      ..quadraticBezierTo(
        mid.dx - nx * width,
        mid.dy - ny * width,
        base.dx,
        base.dy,
      )
      ..close();
    canvas.drawPath(path, fillPaint);

    if (veinPaint != null) {
      final rib = Path()
        ..moveTo(base.dx, base.dy)
        ..quadraticBezierTo(
          mid.dx + nx * width * 0.08,
          mid.dy + ny * width * 0.08,
          tip.dx,
          tip.dy,
        );
      canvas.drawPath(rib, veinPaint);

      for (final frac in const [0.28, 0.48, 0.68]) {
        final origin = Offset(base.dx + dx * frac, base.dy + dy * frac);
        final vLen = width * (1.0 - (frac - 0.45).abs()) * 0.56;
        final leftTip = Offset(
          origin.dx + dx * 0.10 + nx * vLen,
          origin.dy + dy * 0.10 + ny * vLen,
        );
        final rightTip = Offset(
          origin.dx + dx * 0.10 - nx * vLen,
          origin.dy + dy * 0.10 - ny * vLen,
        );
        canvas.drawLine(origin, leftTip, veinPaint);
        canvas.drawLine(origin, rightTip, veinPaint);
      }
    }
  }

  void _drawFernFrond(
    Canvas canvas, {
    required Offset origin,
    required Offset tip,
    required Offset ctrl,
    required Color leafColor,
    required int leafletCount,
    required double leafletSize,
  }) {
    final stemPaint = Paint()
      ..color = leafColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    final stemPath = Path()
      ..moveTo(origin.dx, origin.dy)
      ..quadraticBezierTo(ctrl.dx, ctrl.dy, tip.dx, tip.dy);
    canvas.drawPath(stemPath, stemPaint);

    final leafPaint = Paint()..color = leafColor;
    for (var i = 1; i < leafletCount; i++) {
      final t = i / leafletCount;
      final inv = 1.0 - t;
      final px = inv * inv * origin.dx + 2 * inv * t * ctrl.dx + t * t * tip.dx;
      final py = inv * inv * origin.dy + 2 * inv * t * ctrl.dy + t * t * tip.dy;
      final tx = 2 * inv * (ctrl.dx - origin.dx) + 2 * t * (tip.dx - ctrl.dx);
      final ty = 2 * inv * (ctrl.dy - origin.dy) + 2 * t * (tip.dy - ctrl.dy);
      final tLen = math.sqrt(tx * tx + ty * ty);
      if (tLen < 1.0) continue;
      final nx = -ty / tLen;
      final ny = tx / tLen;
      final scale = math.sin(t * math.pi).clamp(0.32, 1.0);
      final reach = leafletSize * scale;

      for (final side in const [-1.0, 1.0]) {
        final lTip = Offset(
          px + (tx / tLen) * reach * 0.45 + nx * side * reach,
          py + (ty / tLen) * reach * 0.45 + ny * side * reach,
        );
        final mid = Offset(
          (px + lTip.dx) * 0.5,
          (py + lTip.dy) * 0.5,
        );
        final lPath = Path()
          ..moveTo(px, py)
          ..quadraticBezierTo(
            mid.dx + (tx / tLen) * reach * 0.25,
            mid.dy + (ty / tLen) * reach * 0.25,
            lTip.dx,
            lTip.dy,
          )
          ..quadraticBezierTo(
            mid.dx - (tx / tLen) * reach * 0.16,
            mid.dy - (ty / tLen) * reach * 0.16,
            px,
            py,
          )
          ..close();
        canvas.drawPath(lPath, leafPaint);
      }
    }
  }

  void _drawBotanicalBlossom(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required double rotation,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);

    // Subtle soft glow behind blossom
    canvas.drawCircle(
      Offset.zero,
      radius * 1.15,
      Paint()..color = Colors.white.withValues(alpha: 0.14),
    );

    final outerPetalPaint = Paint()..color = const Color(0xFFFDFEFE).withValues(alpha: 0.94);
    final innerPetalPaint = Paint()..color = const Color(0xFFEBF7EF).withValues(alpha: 0.85);

    const petals = 5;
    for (var i = 0; i < petals; i++) {
      final angle = (2.0 * math.pi * i) / petals;
      canvas.save();
      canvas.rotate(angle);
      final petal = Path()
        ..moveTo(0, 0)
        ..cubicTo(
          -radius * 0.44,
          -radius * 0.34,
          -radius * 0.36,
          -radius * 0.96,
          0,
          -radius,
        )
        ..cubicTo(
          radius * 0.36,
          -radius * 0.96,
          radius * 0.44,
          -radius * 0.34,
          0,
          0,
        )
        ..close();
      canvas.drawPath(petal, outerPetalPaint);

      final inner = Path()
        ..moveTo(0, -radius * 0.12)
        ..quadraticBezierTo(-radius * 0.16, -radius * 0.46, 0, -radius * 0.72)
        ..quadraticBezierTo(radius * 0.16, -radius * 0.46, 0, -radius * 0.12)
        ..close();
      canvas.drawPath(inner, innerPetalPaint);
      canvas.restore();
    }

    // Golden-sage stamen core
    canvas.drawCircle(
      Offset.zero,
      radius * 0.23,
      Paint()..color = const Color(0xFFE7BA46),
    );
    canvas.drawCircle(
      Offset(-radius * 0.05, -radius * 0.05),
      radius * 0.10,
      Paint()..color = const Color(0xFFFFF4C2),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RealisticBotanicalPainter oldDelegate) =>
      oldDelegate.phase != phase;
}
