import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../domain/entities/crop_bed.dart';
import '../../../domain/entities/optimization_result.dart';

/// Biểu đồ mặt phẳng tọa độ 2D (Trục hoành: Độ pH, Trục tung: Nồng độ EC mS/cm)
/// Trực quan hóa N luống cây, Tâm Vận tải tối ưu (x*, y*), Tâm Euclidean và Quỹ đạo Nelder-Mead.
class Nutrition2DChart extends StatelessWidget {
  final List<CropBed> beds;
  final OptimizationResult result;

  const Nutrition2DChart({
    super.key,
    required this.beds,
    required this.result,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: PlantixTheme.soft3DDecoration(
            radius: 18,
            color: PlantixTheme.surfaceSubtle,
            borderColor: PlantixTheme.border,
          ),
          padding: const EdgeInsets.fromLTRB(8, 10, 10, 8),
          child: SizedBox(
            height: 244,
            width: double.infinity,
            child: CustomPaint(
              painter: _Nutrition2DPainter(
                beds: beds,
                result: result,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        const Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _LegendChip(
              color: PlantixTheme.primary,
              label: 'Luống cây (xᵢ, yᵢ)',
            ),
            _LegendChip(
              color: PlantixTheme.emeraldGlow,
              label: 'Tâm tối ưu (x*, y*)',
              outlined: true,
            ),
            _LegendChip(
              color: PlantixTheme.coral,
              label: 'TB Euclidean',
            ),
            _LegendChip(
              color: PlantixTheme.amber,
              label: 'Quỹ đạo NM',
              isLine: true,
            ),
          ],
        ),
      ],
    );
  }
}

class _LegendChip extends StatelessWidget {
  final Color color;
  final String label;
  final bool outlined;
  final bool isLine;

  const _LegendChip({
    required this.color,
    required this.label,
    this.outlined = false,
    this.isLine = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: PlantixTheme.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: PlantixTheme.border, width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF12261A).withValues(alpha: 0.035),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLine)
            Container(
              width: 12,
              height: 2.8,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            )
          else
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: outlined
                    ? [
                        BoxShadow(
                          color: color.withValues(alpha: 0.28),
                          spreadRadius: 2.2,
                        ),
                      ]
                    : null,
              ),
            ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: PlantixTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _Nutrition2DPainter extends CustomPainter {
  final List<CropBed> beds;
  final OptimizationResult result;

  _Nutrition2DPainter({
    required this.beds,
    required this.result,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const padLeft = 42.0;
    const padRight = 12.0;
    const padTop = 22.0;
    const padBottom = 28.0;

    final plotRect = Rect.fromLTWH(
      padLeft,
      padTop,
      math.max(10.0, size.width - padLeft - padRight),
      math.max(10.0, size.height - padTop - padBottom),
    );
    final plotRRect =
        RRect.fromRectAndRadius(plotRect, const Radius.circular(14));

    // Soft 3D Clay shadow beneath the white plot canvas
    canvas.drawRRect(
      plotRRect.shift(const Offset(0, 3)),
      Paint()
        ..color = const Color(0xFF12261A).withValues(alpha: 0.05)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    // Subtle glossy white botanical surface
    canvas.drawRRect(
      plotRRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0xFFF9FCF9)],
        ).createShader(plotRect),
    );

    if (beds.isEmpty) {
      canvas.drawRRect(
        plotRRect,
        Paint()
          ..color = PlantixTheme.border
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
      return;
    }

    final minPh =
        (beds.map((b) => b.targetPh).reduce(math.min) - 0.35).clamp(4.0, 6.5);
    final maxPh =
        (beds.map((b) => b.targetPh).reduce(math.max) + 0.35).clamp(6.0, 8.5);
    final minEc =
        (beds.map((b) => b.targetEc).reduce(math.min) - 0.35).clamp(0.2, 2.0);
    final maxEc =
        (beds.map((b) => b.targetEc).reduce(math.max) + 0.35).clamp(1.5, 4.5);

    Offset toCanvas(double ph, double ec) {
      final nx = ((ph - minPh) / math.max(0.1, maxPh - minPh)).clamp(0.0, 1.0);
      final ny = ((ec - minEc) / math.max(0.1, maxEc - minEc)).clamp(0.0, 1.0);
      return Offset(
        plotRect.left + nx * plotRect.width,
        plotRect.bottom - ny * plotRect.height,
      );
    }

    // Clip inner decorations cleanly inside rounded plotRect
    canvas.save();
    canvas.clipRRect(plotRRect);

    // Vùng cảnh báo cháy rễ (phía trên ngưỡng EC của cây nhạy cảm nhất)
    final mostSensitiveEc = beds.map((b) => b.targetEc).reduce(math.min);
    final safeLineY = toCanvas(minPh, mostSensitiveEc).dy;
    if (safeLineY > plotRect.top) {
      final dangerRect = Rect.fromLTRB(
        plotRect.left,
        plotRect.top,
        plotRect.right,
        safeLineY,
      );
      canvas.drawRect(
        dangerRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              PlantixTheme.coral.withValues(alpha: 0.10),
              PlantixTheme.coral.withValues(alpha: 0.03),
            ],
          ).createShader(dangerRect),
      );
      _drawDashedLine(
        canvas,
        Offset(plotRect.left, safeLineY),
        Offset(plotRect.right, safeLineY),
        Paint()
          ..color = PlantixTheme.coral.withValues(alpha: 0.45)
          ..strokeWidth = 1.2,
      );
    }

    // Lưới tọa độ mảnh Soft Clay
    final gridPaint = Paint()
      ..color = PlantixTheme.border.withValues(alpha: 0.85)
      ..strokeWidth = 0.85;
    for (var i = 1; i <= 3; i++) {
      final x = plotRect.left + (plotRect.width * i / 4);
      final y = plotRect.top + (plotRect.height * i / 4);
      canvas.drawLine(
          Offset(x, plotRect.top), Offset(x, plotRect.bottom), gridPaint);
      canvas.drawLine(
          Offset(plotRect.left, y), Offset(plotRect.right, y), gridPaint);
    }

    // Quỹ đạo Nelder-Mead Simplex (bên trong clip để không tràn biên)
    if (!result.isNightShutdown && result.nelderMeadTrajectory.length >= 2) {
      final trajPaint = Paint()
        ..color = PlantixTheme.amber
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final path = Path();
      for (var i = 0; i < result.nelderMeadTrajectory.length; i++) {
        final pt = result.nelderMeadTrajectory[i];
        final pos = toCanvas(pt.ph, pt.ec);
        if (i == 0) {
          path.moveTo(pos.dx, pos.dy);
        } else {
          path.lineTo(pos.dx, pos.dy);
        }
      }
      canvas.drawPath(path, trajPaint);
    }

    // Vector bơm bù vi phân nối giữa các tâm cụm khi Đa tâm động
    if (!result.isNightShutdown && result.clusters.length >= 2) {
      final vectorPaint = Paint()
        ..color = PlantixTheme.skyBlue
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      for (var i = 0; i < result.clusters.length - 1; i++) {
        final c1 =
            toCanvas(result.clusters[i].phStar, result.clusters[i].ecStar);
        final c2 = toCanvas(
            result.clusters[i + 1].phStar, result.clusters[i + 1].ecStar);
        canvas.drawLine(c1, c2, vectorPaint);
      }
    }

    canvas.restore();

    // Crisp hairline border on plot canvas
    canvas.drawRRect(
      plotRRect,
      Paint()
        ..color = PlantixTheme.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    final occupiedLabels = <Rect>[];

    // Điểm các luống cây với bóng 3D mềm & điểm sáng specular
    for (final bed in beds) {
      final pos = toCanvas(bed.targetPh, bed.targetEc);
      _drawClayDot(canvas, pos, 5.5, PlantixTheme.primary);
      _drawBoundedLabel(
        canvas,
        plotRect,
        size,
        '${bed.code} (${bed.targetPh.toStringAsFixed(1)}; ${bed.targetEc.toStringAsFixed(1)})',
        pos,
        PlantixTheme.textPrimary,
        9.5,
        yOffset: -18,
        pillBg: Colors.white.withValues(alpha: 0.92),
        pillBorder: PlantixTheme.border,
        occupied: occupiedLabels,
      );
    }

    if (!result.isNightShutdown) {
      // Điểm Trung bình cộng Euclidean
      final euclidPos =
          toCanvas(result.euclideanMean.ph, result.euclideanMean.ec);
      _drawClayDot(canvas, euclidPos, 6.0, PlantixTheme.coral);
      _drawBoundedLabel(
        canvas,
        plotRect,
        size,
        'TB (${result.euclideanMean.ph.toStringAsFixed(2)}; ${result.euclideanMean.ec.toStringAsFixed(2)})',
        euclidPos,
        PlantixTheme.coralText,
        9.5,
        bold: true,
        yOffset: -20,
        pillBg: PlantixTheme.coralTint.withValues(alpha: 0.94),
        pillBorder: PlantixTheme.coral.withValues(alpha: 0.25),
        occupied: occupiedLabels,
      );

      // Các tâm cụm hoặc Đơn tâm Vận tải tối ưu (x*, y*)
      for (final cluster in result.clusters) {
        final starPos = toCanvas(cluster.phStar, cluster.ecStar);
        canvas.drawCircle(
          starPos,
          13.0,
          Paint()..color = PlantixTheme.emeraldGlow.withValues(alpha: 0.18),
        );
        _drawClayDot(canvas, starPos, 7.5, PlantixTheme.emeraldGlow);

        final label = result.isMultiBarycenterActive
            ? 'Cụm ${cluster.clusterId} (${cluster.phStar.toStringAsFixed(2)}; ${cluster.ecStar.toStringAsFixed(2)})'
            : 'OT (${cluster.phStar.toStringAsFixed(2)}; ${cluster.ecStar.toStringAsFixed(2)})';
        _drawBoundedLabel(
          canvas,
          plotRect,
          size,
          label,
          starPos,
          PlantixTheme.primaryDark,
          10.0,
          bold: true,
          yOffset: 11,
          pillBg: PlantixTheme.emeraldTint.withValues(alpha: 0.96),
          pillBorder: PlantixTheme.emeraldBorder,
          occupied: occupiedLabels,
        );
      }
    }

    // Nhãn trục tung (EC)
    _drawText(
      canvas,
      'EC (mS/cm)',
      const Offset(2, 3),
      PlantixTheme.textSecondary,
      10,
      bold: true,
    );
    _drawText(
      canvas,
      maxEc.toStringAsFixed(1),
      Offset(6, plotRect.top + 1),
      PlantixTheme.textMuted,
      9.5,
    );
    _drawText(
      canvas,
      ((maxEc + minEc) / 2).toStringAsFixed(1),
      Offset(6, plotRect.center.dy - 5),
      PlantixTheme.textMuted,
      9.5,
    );
    _drawText(
      canvas,
      minEc.toStringAsFixed(1),
      Offset(6, plotRect.bottom - 11),
      PlantixTheme.textMuted,
      9.5,
    );

    // Nhãn trục hoành (pH)
    _drawText(
      canvas,
      minPh.toStringAsFixed(1),
      Offset(plotRect.left, plotRect.bottom + 7),
      PlantixTheme.textMuted,
      9.5,
    );
    _drawText(
      canvas,
      'Độ pH',
      Offset(plotRect.center.dx - 16, plotRect.bottom + 7),
      PlantixTheme.textSecondary,
      10,
      bold: true,
    );
    _drawText(
      canvas,
      maxPh.toStringAsFixed(1),
      Offset(plotRect.right - 22, plotRect.bottom + 7),
      PlantixTheme.textMuted,
      9.5,
    );
  }

  void _drawClayDot(Canvas canvas, Offset center, double radius, Color color) {
    // Contact shadow
    canvas.drawCircle(
      center.translate(0, 2.2),
      radius,
      Paint()
        ..color = color.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0),
    );
    // Main clay sphere
    canvas.drawCircle(center, radius, Paint()..color = color);
    // Crisp white ring
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
    // Specular highlight dot
    canvas.drawCircle(
      center.translate(-radius * 0.28, -radius * 0.28),
      radius * 0.24,
      Paint()..color = Colors.white.withValues(alpha: 0.55),
    );
  }

  void _drawDashedLine(
    Canvas canvas,
    Offset start,
    Offset end,
    Paint paint,
  ) {
    const dashWidth = 5.0;
    const dashSpace = 4.0;
    var currentX = start.dx;
    while (currentX < end.dx) {
      final nextX = math.min(currentX + dashWidth, end.dx);
      canvas.drawLine(
        Offset(currentX, start.dy),
        Offset(nextX, start.dy),
        paint,
      );
      currentX += dashWidth + dashSpace;
    }
  }

  void _drawBoundedLabel(
    Canvas canvas,
    Rect plotRect,
    Size canvasSize,
    String text,
    Offset anchor,
    Color color,
    double fontSize, {
    bool bold = false,
    double yOffset = 0,
    Color? pillBg,
    Color? pillBorder,
    required List<Rect> occupied,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: math.max(40.0, plotRect.width - 12));

    const padX = 5.0;
    const padY = 2.0;
    final boxW = tp.width + padX * 2;
    final boxH = tp.height + padY * 2;

    final minLeft = plotRect.left + 3;
    final maxLeft = math.max(minLeft, canvasSize.width - boxW - 4);
    final minTop = plotRect.top + 3;
    final maxTop = math.max(minTop, plotRect.bottom - boxH - 3);

    var dx = (anchor.dx + 8).clamp(minLeft, maxLeft);
    if (anchor.dx + 8 + boxW > canvasSize.width - 4) {
      dx = (anchor.dx - boxW - 8).clamp(minLeft, maxLeft);
    }
    final dy = (anchor.dy + yOffset).clamp(minTop, maxTop);

    Rect candidate = Rect.fromLTWH(dx, dy, boxW, boxH);
    for (var attempt = 0; attempt < 4; attempt++) {
      final overlaps = occupied.any((r) => r.overlaps(candidate));
      if (!overlaps) break;
      final shift = (attempt.isEven ? 1 : -1) * (boxH + 3) * ((attempt ~/ 2) + 1);
      final nextDy = (dy + shift).clamp(minTop, maxTop);
      candidate = Rect.fromLTWH(dx, nextDy, boxW, boxH);
    }
    occupied.add(candidate);

    if (pillBg != null) {
      final pillRRect = RRect.fromRectAndRadius(
        candidate,
        const Radius.circular(7),
      );
      canvas.drawRRect(pillRRect, Paint()..color = pillBg);
      if (pillBorder != null) {
        canvas.drawRRect(
          pillRRect,
          Paint()
            ..color = pillBorder
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8,
        );
      }
    }

    tp.paint(canvas, Offset(candidate.left + padX, candidate.top + padY));
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset position,
    Color color,
    double fontSize, {
    bool bold = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, position);
  }

  @override
  bool shouldRepaint(covariant _Nutrition2DPainter oldDelegate) => true;
}
