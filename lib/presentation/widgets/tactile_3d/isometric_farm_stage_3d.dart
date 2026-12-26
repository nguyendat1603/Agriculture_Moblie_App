import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/farm_plot_models.dart';

/// Sân khấu vườn 3D Isometric tương tác trực quan cho mảnh vườn đang chọn.
/// Hỗ trợ nghiêng 3D mượt khi chạm/kéo, hiển thị 1–6 luống đất nổi, cây đơn canh/xen canh,
/// bóng đổ mềm và giọt nước nổi khi đã hoàn thành tưới nước.
class IsometricFarmStage3D extends StatefulWidget {
  final FarmPlot? plot;
  final bool wateringDone;
  final bool fertilizingDone;
  final bool isRaining;
  final double height;
  final VoidCallback? onTap;

  const IsometricFarmStage3D({
    super.key,
    required this.plot,
    this.wateringDone = false,
    this.fertilizingDone = false,
    this.isRaining = false,
    this.height = 196.0,
    this.onTap,
  });

  @override
  State<IsometricFarmStage3D> createState() => _IsometricFarmStage3DState();
}

class _IsometricFarmStage3DState extends State<IsometricFarmStage3D>
    with SingleTickerProviderStateMixin {
  late final AnimationController _returnController;
  double _tiltX = 0.0;
  double _tiltY = 0.0;
  double _startTiltX = 0.0;
  double _startTiltY = 0.0;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _returnController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    )..addListener(_onReturnTick);
  }

  void _onReturnTick() {
    final t = Curves.easeOutBack.transform(_returnController.value);
    setState(() {
      _tiltX = _startTiltX * (1.0 - t);
      _tiltY = _startTiltY * (1.0 - t);
    });
  }

  void _animateBackToRest() {
    _startTiltX = _tiltX;
    _startTiltY = _tiltY;
    _returnController
      ..reset()
      ..forward();
  }

  void _updateTiltFromLocalPosition(Offset localPos) {
    final renderBox = context.findRenderObject();
    if (renderBox is! RenderBox ||
        !renderBox.hasSize ||
        renderBox.size.width <= 0 ||
        renderBox.size.height <= 0) {
      return;
    }
    final nx =
        ((localPos.dx / renderBox.size.width) * 2.0 - 1.0).clamp(-1.0, 1.0);
    final ny =
        ((localPos.dy / renderBox.size.height) * 2.0 - 1.0).clamp(-1.0, 1.0);
    if (_returnController.isAnimating) {
      _returnController.stop();
    }
    setState(() {
      _tiltX = (-ny * 0.14).clamp(-0.16, 0.16);
      _tiltY = (nx * 0.16).clamp(-0.18, 0.18);
    });
  }

  @override
  void dispose() {
    _returnController.removeListener(_onReturnTick);
    _returnController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final beds = widget.plot?.beds ?? const <FarmPlotBed>[];

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.grab,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: (details) {
          setState(() => _isPressed = true);
          _updateTiltFromLocalPosition(details.localPosition);
        },
        onPanUpdate: (details) =>
            _updateTiltFromLocalPosition(details.localPosition),
        onPanEnd: (_) {
          setState(() => _isPressed = false);
          _animateBackToRest();
        },
        onPanCancel: () {
          setState(() => _isPressed = false);
          _animateBackToRest();
        },
        onTapDown: (details) {
          HapticFeedback.selectionClick();
          setState(() => _isPressed = true);
          _updateTiltFromLocalPosition(details.localPosition);
        },
        onTapUp: (_) {
          setState(() => _isPressed = false);
          _animateBackToRest();
        },
        onTapCancel: () {
          setState(() => _isPressed = false);
          _animateBackToRest();
        },
        onTap: widget.onTap,
        child: SizedBox(
          width: double.infinity,
          height: widget.height,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: _isPressed ? 0.985 : 1.0),
            duration: PlantixTheme.pressDuration,
            curve: PlantixTheme.smoothCurve,
            builder: (context, scale, child) {
              final matrix = Matrix4.identity()
                ..setEntry(3, 2, 0.0014)
                ..rotateX(_tiltX)
                ..rotateY(_tiltY);
              return Transform(
                alignment: Alignment.center,
                transform: matrix,
                child: Transform.scale(
                  scale: scale,
                  child: child,
                ),
              );
            },
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _IsometricGardenPainter(
                  beds: beds,
                  wateringDone: widget.wateringDone,
                  fertilizingDone: widget.fertilizingDone,
                  isRaining: widget.isRaining,
                  tiltY: _tiltY,
                ),
                size: Size.infinite,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BedRectIso {
  final double u0;
  final double u1;
  final double v0;
  final double v1;
  final FarmPlotBed? bed;

  const _BedRectIso({
    required this.u0,
    required this.u1,
    required this.v0,
    required this.v1,
    this.bed,
  });

  double get depthKey => (u0 + u1) * 0.5 + (v0 + v1) * 0.5;
}

class _CropStyle {
  final Color canopyLight;
  final Color canopyBase;
  final Color canopyShadow;
  final Color? accentDot;
  final bool isRosette;
  final bool isTall;

  const _CropStyle({
    required this.canopyLight,
    required this.canopyBase,
    required this.canopyShadow,
    this.accentDot,
    this.isRosette = false,
    this.isTall = false,
  });

  static _CropStyle fromCropId(String cropId, {int variantSeed = 0}) {
    final id = cropId.toLowerCase();
    if (id.contains('tomato') || id.contains('ca_chua')) {
      return const _CropStyle(
        canopyLight: Color(0xFF4CA85E),
        canopyBase: Color(0xFF287846),
        canopyShadow: Color(0xFF1A5431),
        accentDot: Color(0xFFE53935),
      );
    }
    if (id.contains('chili') || id.contains('ot') || id.contains('pepper')) {
      return const _CropStyle(
        canopyLight: Color(0xFF53AD5A),
        canopyBase: Color(0xFF2E7E43),
        canopyShadow: Color(0xFF1D582E),
        accentDot: Color(0xFFEF5350),
      );
    }
    if (id.contains('lettuce') ||
        id.contains('cabbage') ||
        id.contains('xa_lach') ||
        id.contains('bap_cai') ||
        id.contains('spinach')) {
      return const _CropStyle(
        canopyLight: Color(0xFF9EE067),
        canopyBase: Color(0xFF69B946),
        canopyShadow: Color(0xFF448B2D),
        isRosette: true,
      );
    }
    if (id.contains('basil') ||
        id.contains('hung') ||
        id.contains('mint') ||
        id.contains('herb') ||
        id.contains('coriander')) {
      return const _CropStyle(
        canopyLight: Color(0xFF5CE09B),
        canopyBase: Color(0xFF27A56B),
        canopyShadow: Color(0xFF19754B),
      );
    }
    if (id.contains('corn') || id.contains('ngo') || id.contains('rice')) {
      return const _CropStyle(
        canopyLight: Color(0xFF8BD055),
        canopyBase: Color(0xFF519837),
        canopyShadow: Color(0xFF346C22),
        accentDot: Color(0xFFF6C644),
        isTall: true,
      );
    }
    if (id.contains('bean') || id.contains('dau') || id.contains('pea')) {
      return const _CropStyle(
        canopyLight: Color(0xFF72C95A),
        canopyBase: Color(0xFF3E933D),
        canopyShadow: Color(0xFF26652A),
        accentDot: Color(0xFFFFF3C4),
      );
    }
    if (id.contains('strawberry') || id.contains('dau_tay')) {
      return const _CropStyle(
        canopyLight: Color(0xFF50B262),
        canopyBase: Color(0xFF2A7E45),
        canopyShadow: Color(0xFF1A572E),
        accentDot: Color(0xFFEC407A),
      );
    }
    if (id.contains('cucumber') ||
        id.contains('melon') ||
        id.contains('dua') ||
        id.contains('pumpkin')) {
      return const _CropStyle(
        canopyLight: Color(0xFF6BC056),
        canopyBase: Color(0xFF388D3B),
        canopyShadow: Color(0xFF225F28),
        accentDot: Color(0xFFFBC02D),
      );
    }

    const fallbacks = [
      _CropStyle(
        canopyLight: Color(0xFF66C76B),
        canopyBase: Color(0xFF328D49),
        canopyShadow: Color(0xFF1E6131),
      ),
      _CropStyle(
        canopyLight: Color(0xFF8FD965),
        canopyBase: Color(0xFF56A841),
        canopyShadow: Color(0xFF377829),
      ),
      _CropStyle(
        canopyLight: Color(0xFF56D292),
        canopyBase: Color(0xFF249763),
        canopyShadow: Color(0xFF166944),
      ),
    ];
    final hash = (id.hashCode.abs() + variantSeed) % fallbacks.length;
    return fallbacks[hash];
  }
}

class _IsometricGardenPainter extends CustomPainter {
  final List<FarmPlotBed> beds;
  final bool wateringDone;
  final bool fertilizingDone;
  final bool isRaining;
  final double tiltY;

  const _IsometricGardenPainter({
    required this.beds,
    required this.wateringDone,
    required this.fertilizingDone,
    required this.isRaining,
    required this.tiltY,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final cx = w * 0.5;
    final cy = h * 0.50;
    final scaleX = math.min(w * 0.225, h * 0.43);
    final scaleY = scaleX * 0.51;
    final scaleZ = scaleX * 0.56;

    Offset project(double u, double v, [double z = 0.0]) {
      return Offset(
        cx + (u - v) * scaleX,
        cy + (u + v) * scaleY - z * scaleZ,
      );
    }

    // 1. Subtle morning sunbeam halo in top-left corner
    final sunGlowPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.72, -0.78),
        radius: 0.95,
        colors: [
          (isRaining ? const Color(0xFFB3E5FC) : const Color(0xFFFFF3C4))
              .withValues(alpha: isRaining ? 0.26 : 0.34),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), sunGlowPaint);

    // 2. Soft floating island cast shadow beneath the diorama
    final shadowCenter = project(0.0, 0.0, -0.44);
    final shadowRect = Rect.fromCenter(
      center: Offset(shadowCenter.dx + tiltY * 14, shadowCenter.dy + 4),
      width: scaleX * 3.85,
      height: scaleY * 3.55,
    );
    final groundShadowPaint = Paint()
      ..color = const Color(0xFF123C25).withValues(alpha: 0.13)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
    canvas.drawOval(shadowRect, groundShadowPaint);

    // 3. Isometric floating garden island slab (earth bevel sides + grass deck)
    _drawIslandSlab(canvas, project, scaleX);

    // 4. Compute 1..6 raised soil beds layout
    final bedRects = _computeBedLayout(beds);
    bedRects.sort((a, b) => a.depthKey.compareTo(b.depthKey));

    for (var i = 0; i < bedRects.length; i++) {
      _drawRaisedSoilBed(
        canvas: canvas,
        rect: bedRects[i],
        bedIndex: i,
        project: project,
        scaleX: scaleX,
      );
    }

    // 5. Floating glossy water droplets when wateringDone (or light rain sheen)
    if (wateringDone || isRaining) {
      _drawWaterDroplets(canvas, project, scaleX);
    }
  }

  void _drawIslandSlab(
    Canvas canvas,
    Offset Function(double u, double v, [double z]) project,
    double scaleX,
  ) {
    const slabThickness = 0.34;
    const grassRimThickness = 0.09;

    final pTop = project(-1.0, -1.0, 0.0);
    final pRight = project(1.0, -1.0, 0.0);
    final pBottom = project(1.0, 1.0, 0.0);
    final pLeft = project(-1.0, 1.0, 0.0);

    final pLeftGrass = project(-1.0, 1.0, -grassRimThickness);
    final pBottomGrass = project(1.0, 1.0, -grassRimThickness);
    final pRightGrass = project(1.0, -1.0, -grassRimThickness);

    final pLeftBot = project(-1.0, 1.0, -slabThickness);
    final pBottomBot = project(1.0, 1.0, -slabThickness);
    final pRightBot = project(1.0, -1.0, -slabThickness);

    // Left lower earth cliff (warm lit clay loam)
    final leftEarthPath = Path()
      ..moveTo(pLeftGrass.dx, pLeftGrass.dy)
      ..lineTo(pBottomGrass.dx, pBottomGrass.dy)
      ..lineTo(pBottomBot.dx, pBottomBot.dy)
      ..lineTo(pLeftBot.dx, pLeftBot.dy)
      ..close();
    final leftEarthPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF9C7654), Color(0xFF7B593C)],
      ).createShader(leftEarthPath.getBounds());
    canvas.drawPath(leftEarthPath, leftEarthPaint);

    // Right lower earth cliff (shaded rich soil)
    final rightEarthPath = Path()
      ..moveTo(pBottomGrass.dx, pBottomGrass.dy)
      ..lineTo(pRightGrass.dx, pRightGrass.dy)
      ..lineTo(pRightBot.dx, pRightBot.dy)
      ..lineTo(pBottomBot.dx, pBottomBot.dy)
      ..close();
    final rightEarthPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF755438), Color(0xFF563C27)],
      ).createShader(rightEarthPath.getBounds());
    canvas.drawPath(rightEarthPath, rightEarthPaint);

    // Left grass lip edge
    final leftGrassLip = Path()
      ..moveTo(pLeft.dx, pLeft.dy)
      ..lineTo(pBottom.dx, pBottom.dy)
      ..lineTo(pBottomGrass.dx, pBottomGrass.dy)
      ..lineTo(pLeftGrass.dx, pLeftGrass.dy)
      ..close();
    canvas.drawPath(
      leftGrassLip,
      Paint()..color = const Color(0xFF5AA44C),
    );

    // Right grass lip edge
    final rightGrassLip = Path()
      ..moveTo(pBottom.dx, pBottom.dy)
      ..lineTo(pRight.dx, pRight.dy)
      ..lineTo(pRightGrass.dx, pRightGrass.dy)
      ..lineTo(pBottomGrass.dx, pBottomGrass.dy)
      ..close();
    canvas.drawPath(
      rightGrassLip,
      Paint()..color = const Color(0xFF42823A),
    );

    // Top sunlit meadow grass diamond
    final topGrassPath = Path()
      ..moveTo(pTop.dx, pTop.dy)
      ..lineTo(pRight.dx, pRight.dy)
      ..lineTo(pBottom.dx, pBottom.dy)
      ..lineTo(pLeft.dx, pLeft.dy)
      ..close();
    final topGrassPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: wateringDone
            ? const [
                Color(0xFF93D474),
                Color(0xFF6AB855),
                Color(0xFF4F9A44),
              ]
            : const [
                Color(0xFFA0DC7D),
                Color(0xFF76C15D),
                Color(0xFF5AA54B),
              ],
      ).createShader(topGrassPath.getBounds());
    canvas.drawPath(topGrassPath, topGrassPaint);

    // Crisp sunlit rim highlight along top-left & top-right edges
    final rimHighlightPaint = Paint()
      ..color = const Color(0xFFCFF2B2).withValues(alpha: 0.78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (scaleX * 0.025).clamp(1.2, 2.2)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(pLeft, pTop, rimHighlightPaint);
    canvas.drawLine(pTop, pRight, rimHighlightPaint);

    // Subtle stone stepping accents near front corner
    final stonePaint = Paint()..color = const Color(0xFFE7EFE3).withValues(alpha: 0.72);
    final stoneCenter = project(0.84, 0.84, 0.01);
    canvas.drawOval(
      Rect.fromCenter(
        center: stoneCenter,
        width: scaleX * 0.16,
        height: scaleX * 0.085,
      ),
      stonePaint,
    );
  }

  List<_BedRectIso> _computeBedLayout(List<FarmPlotBed> sourceBeds) {
    final visible = sourceBeds.take(6).toList();
    final count = visible.isEmpty ? 2 : visible.length;
    FarmPlotBed? bedAt(int index) => index < visible.length ? visible[index] : null;

    switch (count) {
      case 1:
        return [
          _BedRectIso(u0: -0.62, u1: 0.62, v0: -0.50, v1: 0.50, bed: bedAt(0)),
        ];
      case 2:
        return [
          _BedRectIso(u0: -0.68, u1: 0.68, v0: -0.66, v1: -0.10, bed: bedAt(0)),
          _BedRectIso(u0: -0.68, u1: 0.68, v0: 0.10, v1: 0.66, bed: bedAt(1)),
        ];
      case 3:
        return [
          _BedRectIso(u0: -0.72, u1: 0.72, v0: -0.76, v1: -0.34, bed: bedAt(0)),
          _BedRectIso(u0: -0.72, u1: 0.72, v0: -0.21, v1: 0.21, bed: bedAt(1)),
          _BedRectIso(u0: -0.72, u1: 0.72, v0: 0.34, v1: 0.76, bed: bedAt(2)),
        ];
      case 4:
        return [
          _BedRectIso(u0: -0.72, u1: -0.09, v0: -0.72, v1: -0.09, bed: bedAt(0)),
          _BedRectIso(u0: 0.09, u1: 0.72, v0: -0.72, v1: -0.09, bed: bedAt(1)),
          _BedRectIso(u0: -0.72, u1: -0.09, v0: 0.09, v1: 0.72, bed: bedAt(2)),
          _BedRectIso(u0: 0.09, u1: 0.72, v0: 0.09, v1: 0.72, bed: bedAt(3)),
        ];
      default:
        // 5 or 6 beds in clean 2x3 grid
        final slots = <_BedRectIso>[
          _BedRectIso(u0: -0.74, u1: -0.08, v0: -0.76, v1: -0.33, bed: bedAt(0)),
          _BedRectIso(u0: 0.08, u1: 0.74, v0: -0.76, v1: -0.33, bed: bedAt(1)),
          _BedRectIso(u0: -0.74, u1: -0.08, v0: -0.21, v1: 0.21, bed: bedAt(2)),
          _BedRectIso(u0: 0.08, u1: 0.74, v0: -0.21, v1: 0.21, bed: bedAt(3)),
          _BedRectIso(u0: -0.74, u1: -0.08, v0: 0.33, v1: 0.76, bed: bedAt(4)),
          if (count >= 6)
            _BedRectIso(u0: 0.08, u1: 0.74, v0: 0.33, v1: 0.76, bed: bedAt(5)),
        ];
        return slots;
    }
  }

  void _drawRaisedSoilBed({
    required Canvas canvas,
    required _BedRectIso rect,
    required int bedIndex,
    required Offset Function(double u, double v, [double z]) project,
    required double scaleX,
  }) {
    const bedHeight = 0.145;
    final u0 = rect.u0;
    final u1 = rect.u1;
    final v0 = rect.v0;
    final v1 = rect.v1;

    // Soft cast shadow on meadow beneath raised bed
    final shPath = Path()
      ..moveTo(project(u0 + 0.03, v0 + 0.04, 0.0).dx,
          project(u0 + 0.03, v0 + 0.04, 0.0).dy)
      ..lineTo(project(u1 + 0.06, v0 + 0.04, 0.0).dx,
          project(u1 + 0.06, v0 + 0.04, 0.0).dy)
      ..lineTo(project(u1 + 0.06, v1 + 0.06, 0.0).dx,
          project(u1 + 0.06, v1 + 0.06, 0.0).dy)
      ..lineTo(project(u0 + 0.03, v1 + 0.06, 0.0).dx,
          project(u0 + 0.03, v1 + 0.06, 0.0).dy)
      ..close();
    canvas.drawPath(
      shPath,
      Paint()..color = const Color(0xFF1F4C24).withValues(alpha: 0.24),
    );

    // 3D raised bed corners (base + top)
    final bLeft = project(u0, v1, 0.0);
    final bBottom = project(u1, v1, 0.0);
    final bRight = project(u1, v0, 0.0);

    final tTop = project(u0, v0, bedHeight);
    final tRight = project(u1, v0, bedHeight);
    final tBottom = project(u1, v1, bedHeight);
    final tLeft = project(u0, v1, bedHeight);

    // Raised timber/soil left side wall
    final leftWall = Path()
      ..moveTo(tLeft.dx, tLeft.dy)
      ..lineTo(tBottom.dx, tBottom.dy)
      ..lineTo(bBottom.dx, bBottom.dy)
      ..lineTo(bLeft.dx, bLeft.dy)
      ..close();
    canvas.drawPath(
      leftWall,
      Paint()
        ..color = wateringDone
            ? const Color(0xFF6B4C33)
            : const Color(0xFF8B6544),
    );

    // Raised timber/soil right side wall (darker)
    final rightWall = Path()
      ..moveTo(tBottom.dx, tBottom.dy)
      ..lineTo(tRight.dx, tRight.dy)
      ..lineTo(bRight.dx, bRight.dy)
      ..lineTo(bBottom.dx, bBottom.dy)
      ..close();
    canvas.drawPath(
      rightWall,
      Paint()
        ..color = wateringDone
            ? const Color(0xFF4F3623)
            : const Color(0xFF694B31),
    );

    // Top soil loam face
    final topSoil = Path()
      ..moveTo(tTop.dx, tTop.dy)
      ..lineTo(tRight.dx, tRight.dy)
      ..lineTo(tBottom.dx, tBottom.dy)
      ..lineTo(tLeft.dx, tLeft.dy)
      ..close();
    final soilPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: wateringDone
            ? const [Color(0xFF64452C), Color(0xFF4D3420)]
            : const [Color(0xFF835E3F), Color(0xFF694A30)],
      ).createShader(topSoil.getBounds());
    canvas.drawPath(topSoil, soilPaint);

    // Subtle tilled soil furrow lines
    final furrowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.10)
      ..strokeWidth = 1.0;
    final vMid = (v0 + v1) * 0.5;
    canvas.drawLine(
      project(u0 + 0.06, vMid, bedHeight + 0.005),
      project(u1 - 0.06, vMid, bedHeight + 0.005),
      furrowPaint,
    );

    // Subtle soil top rim highlight
    final rimPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    canvas.drawLine(tLeft, tTop, rimPaint);
    canvas.drawLine(tTop, tRight, rimPaint);

    // Optional golden mineral granules if fertilizing done
    if (fertilizingDone) {
      final mineralPaint = Paint()..color = const Color(0xFFF6D265);
      for (var m = 0; m < 3; m++) {
        final mu = u0 + (u1 - u0) * (0.22 + m * 0.28);
        final mv = v0 + (v1 - v0) * (m.isEven ? 0.30 : 0.72);
        canvas.drawCircle(
          project(mu, mv, bedHeight + 0.015),
          (scaleX * 0.022).clamp(1.2, 2.0),
          mineralPaint,
        );
      }
    }

    // Plant domes & sprouts on top of this soil bed!
    final bed = rect.bed;
    final uSpan = u1 - u0;
    final vSpan = v1 - v0;
    final cols = uSpan > 0.9 ? 4 : 3;
    final rows = vSpan > 0.52 ? 2 : 1;

    final primaryStyle = bed != null
        ? _CropStyle.fromCropId(bed.cropId, variantSeed: bedIndex)
        : _CropStyle.fromCropId('sprout', variantSeed: bedIndex);

    final companionStyle = (bed != null && bed.isIntercroppedBed)
        ? _CropStyle.fromCropId(
            bed.companionCrops.first.cropId,
            variantSeed: bedIndex + 2,
          )
        : null;

    final stageScale = _stageScaleFor(bed?.stageCode);

    // Build plant points and draw back-to-front
    final points = <(double u, double v, _CropStyle style, double scale)>[];
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final uFrac = (c + 0.5) / cols;
        final vFrac = (r + 0.5) / rows;
        final pu = u0 + uSpan * (0.12 + 0.76 * uFrac);
        final pv = v0 + vSpan * (0.18 + 0.64 * vFrac);
        final isCompanionSlot =
            companionStyle != null && ((c + r).isOdd);
        final style = isCompanionSlot ? companionStyle : primaryStyle;
        final microVar = 0.92 + ((c * 7 + r * 3 + bedIndex) % 3) * 0.07;
        final plantScale =
            (bed == null ? 0.64 : stageScale) * (isCompanionSlot ? 0.86 : 1.0) * microVar;
        points.add((pu, pv, style, plantScale));
      }
    }

    points.sort((a, b) => (a.$1 + a.$2).compareTo(b.$1 + b.$2));

    for (final p in points) {
      _drawPlantDome3D(
        canvas: canvas,
        anchor: project(p.$1, p.$2, bedHeight),
        style: p.$3,
        radius: (scaleX * 0.145 * p.$4).clamp(5.5, 14.5),
      );
    }
  }

  double _stageScaleFor(String? stageCode) {
    switch (stageCode) {
      case 'seedling':
        return 0.68;
      case 'vegetative':
        return 0.92;
      case 'flowering':
        return 1.02;
      case 'fruiting':
        return 1.12;
      default:
        return 0.94;
    }
  }

  void _drawPlantDome3D({
    required Canvas canvas,
    required Offset anchor,
    required _CropStyle style,
    required double radius,
  }) {
    // 1. Soft elliptical cast shadow on the soil
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(anchor.dx + radius * 0.12, anchor.dy + radius * 0.08),
        width: radius * 1.95,
        height: radius * 0.95,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.22),
    );

    if (style.isRosette) {
      // Layered leafy rosette dome (lettuce / cabbage)
      final outerCenter = Offset(anchor.dx, anchor.dy - radius * 0.42);
      canvas.drawCircle(
        Offset(outerCenter.dx - radius * 0.34, outerCenter.dy + radius * 0.08),
        radius * 0.56,
        Paint()..color = style.canopyShadow,
      );
      canvas.drawCircle(
        Offset(outerCenter.dx + radius * 0.34, outerCenter.dy + radius * 0.08),
        radius * 0.56,
        Paint()..color = style.canopyBase,
      );
      final domePaint = Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.45),
          radius: 0.9,
          colors: [style.canopyLight, style.canopyBase, style.canopyShadow],
        ).createShader(Rect.fromCircle(center: outerCenter, radius: radius * 0.72));
      canvas.drawCircle(outerCenter, radius * 0.70, domePaint);
      // Inner heart highlight
      canvas.drawCircle(
        Offset(outerCenter.dx - radius * 0.12, outerCenter.dy - radius * 0.16),
        radius * 0.28,
        Paint()..color = const Color(0xFFDFF8BC).withValues(alpha: 0.65),
      );
      return;
    }

    // 2. Short clay stem
    final stemHeight = style.isTall ? radius * 0.95 : radius * 0.48;
    canvas.drawLine(
      anchor,
      Offset(anchor.dx, anchor.dy - stemHeight),
      Paint()
        ..color = style.canopyShadow
        ..strokeWidth = (radius * 0.22).clamp(1.6, 3.0)
        ..strokeCap = StrokeCap.round,
    );

    // 3. Multi-lobe 3D botanical clay canopy
    final crown = Offset(anchor.dx, anchor.dy - stemHeight - radius * 0.32);

    // Back-left & front-right clay puffs
    canvas.drawCircle(
      Offset(crown.dx - radius * 0.38, crown.dy + radius * 0.14),
      radius * 0.55,
      Paint()..color = style.canopyBase,
    );
    canvas.drawCircle(
      Offset(crown.dx + radius * 0.38, crown.dy + radius * 0.18),
      radius * 0.52,
      Paint()..color = style.canopyShadow,
    );

    // Primary sunlit clay dome
    final crownRadius = style.isTall ? radius * 0.68 : radius * 0.74;
    final crownRect = Rect.fromCircle(center: crown, radius: crownRadius);
    canvas.drawCircle(
      crown,
      crownRadius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.38, -0.45),
          radius: 0.92,
          colors: [style.canopyLight, style.canopyBase, style.canopyShadow],
        ).createShader(crownRect),
    );

    // Top-left glossy clay specular highlight
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(crown.dx - crownRadius * 0.26, crown.dy - crownRadius * 0.28),
        width: crownRadius * 0.56,
        height: crownRadius * 0.32,
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.30),
    );

    // 4. Optional fruit / blossom 3D accent dots (tomato, chili, bean, corn, etc.)
    if (style.accentDot != null) {
      final dotR = (radius * 0.22).clamp(1.8, 3.2);
      final dot1 = Offset(crown.dx + crownRadius * 0.26, crown.dy + crownRadius * 0.14);
      final dot2 = Offset(crown.dx - crownRadius * 0.24, crown.dy + crownRadius * 0.22);
      final dotPaint = Paint()..color = style.accentDot!;
      canvas.drawCircle(dot1, dotR, dotPaint);
      canvas.drawCircle(dot2, dotR * 0.82, dotPaint);
      // Pinpoint gloss on fruit dot
      canvas.drawCircle(
        Offset(dot1.dx - dotR * 0.3, dot1.dy - dotR * 0.3),
        dotR * 0.34,
        Paint()..color = Colors.white.withValues(alpha: 0.72),
      );
    }
  }

  void _drawWaterDroplets(
    Canvas canvas,
    Offset Function(double u, double v, [double z]) project,
    double scaleX,
  ) {
    const dropletCoords = [
      (-0.52, -0.42, 0.72),
      (0.05, -0.55, 0.86),
      (0.54, -0.18, 0.68),
      (-0.28, 0.36, 0.76),
      (0.38, 0.44, 0.82),
    ];

    final dropR = (scaleX * 0.065).clamp(3.6, 6.0);
    for (final (u, v, z) in dropletCoords) {
      final pos = project(u, v, z);

      // Soft aqua halo
      canvas.drawCircle(
        pos,
        dropR * 1.45,
        Paint()..color = const Color(0xFF38BDF8).withValues(alpha: 0.18),
      );

      // Glossy 3D teardrop shape
      final dropPath = Path()
        ..moveTo(pos.dx, pos.dy - dropR * 1.45)
        ..quadraticBezierTo(
          pos.dx + dropR * 1.05,
          pos.dy + dropR * 0.1,
          pos.dx,
          pos.dy + dropR * 0.95,
        )
        ..quadraticBezierTo(
          pos.dx - dropR * 1.05,
          pos.dy + dropR * 0.1,
          pos.dx,
          pos.dy - dropR * 1.45,
        )
        ..close();

      final dropPaint = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF7DD3FC), Color(0xFF0284C7)],
        ).createShader(dropPath.getBounds());
      canvas.drawPath(dropPath, dropPaint);

      // Crisp white specular dot
      canvas.drawCircle(
        Offset(pos.dx - dropR * 0.24, pos.dy - dropR * 0.08),
        dropR * 0.26,
        Paint()..color = Colors.white.withValues(alpha: 0.85),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _IsometricGardenPainter oldDelegate) {
    return oldDelegate.beds != beds ||
        oldDelegate.wateringDone != wateringDone ||
        oldDelegate.fertilizingDone != fertilizingDone ||
        oldDelegate.isRaining != isRaining ||
        oldDelegate.tiltY != tiltY;
  }
}
