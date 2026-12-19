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
          decoration: BoxDecoration(
            color: PlantixTheme.surfaceSubtle,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: PlantixTheme.border, width: 1),
          ),
          padding: const EdgeInsets.fromLTRB(6, 8, 8, 6),
          child: SizedBox(
            height: 236,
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
          spacing: 12,
          runSpacing: 8,
          children: [
            _LegendChip(
              color: PlantixTheme.primary,
              label: 'Luống cây (xᵢ, yᵢ)',
            ),
            _LegendChip(
              color: PlantixTheme.emerald,
              label: 'Tâm tối ưu (x*, y*)',
              outlined: true,
            ),
            _LegendChip(
              color: PlantixTheme.coral,
              label: 'TB Euclidean (rủi ro cháy rễ)',
            ),
            _LegendChip(
              color: PlantixTheme.amber,
              label: 'Quỹ đạo Nelder-Mead',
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
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isLine)
          Container(
            width: 12,
            height: 2.5,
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
                        color: color.withValues(alpha: 0.25),
                        spreadRadius: 2.5,
                      ),
                    ]
                  : null,
            ),
          ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: PlantixTheme.textSecondary,
          ),
        ),
      ],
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
    const padRight = 14.0;
    const padTop = 20.0;
    const padBottom = 30.0;

    final plotRect = Rect.fromLTWH(
      padLeft,
      padTop,
      math.max(10.0, size.width - padLeft - padRight),
      math.max(10.0, size.height - padTop - padBottom),
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(plotRect, const Radius.circular(12)),
      Paint()..color = PlantixTheme.surface,
    );

    if (beds.isEmpty) {
      return;
    }

    final minPh =
        (beds.map((b) => b.targetPh).reduce(math.min) - 0.3).clamp(4.0, 6.5);
    final maxPh =
        (beds.map((b) => b.targetPh).reduce(math.max) + 0.3).clamp(6.0, 8.5);
    final minEc =
        (beds.map((b) => b.targetEc).reduce(math.min) - 0.3).clamp(0.2, 2.0);
    final maxEc =
        (beds.map((b) => b.targetEc).reduce(math.max) + 0.3).clamp(1.5, 4.5);

    Offset toCanvas(double ph, double ec) {
      final nx = ((ph - minPh) / math.max(0.1, maxPh - minPh)).clamp(0.0, 1.0);
      final ny = ((ec - minEc) / math.max(0.1, maxEc - minEc)).clamp(0.0, 1.0);
      return Offset(
        plotRect.left + nx * plotRect.width,
        plotRect.bottom - ny * plotRect.height,
      );
    }

    // Clip inner plot decorations cleanly inside rounded plotRect
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(plotRect, const Radius.circular(12)),
    );

    // Vùng cảnh báo cháy rễ (phía trên ngưỡng EC nhỏ nhất của cây nhạy cảm nhất)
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
        Paint()..color = PlantixTheme.coral.withValues(alpha: 0.08),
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

    // Lưới tọa độ M3 mảnh
    final gridPaint = Paint()
      ..color = PlantixTheme.border.withValues(alpha: 0.7)
      ..strokeWidth = 0.8;
    for (var i = 1; i <= 3; i++) {
      final x = plotRect.left + (plotRect.width * i / 4);
      final y = plotRect.top + (plotRect.height * i / 4);
      canvas.drawLine(
          Offset(x, plotRect.top), Offset(x, plotRect.bottom), gridPaint);
      canvas.drawLine(
          Offset(plotRect.left, y), Offset(plotRect.right, y), gridPaint);
    }

    canvas.restore();

    // Quỹ đạo Nelder-Mead Simplex
    if (!result.isNightShutdown && result.nelderMeadTrajectory.length >= 2) {
      final trajPaint = Paint()
        ..color = PlantixTheme.amber
        ..strokeWidth = 1.8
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
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      for (var i = 0; i < result.clusters.length - 1; i++) {
        final c1 = toCanvas(
            result.clusters[i].phStar, result.clusters[i].ecStar);
        final c2 = toCanvas(
            result.clusters[i + 1].phStar, result.clusters[i + 1].ecStar);
        canvas.drawLine(c1, c2, vectorPaint);
      }
    }

    // Điểm các luống cây
    final bedPaint = Paint()..color = PlantixTheme.primary;
    final bedRingPaint = Paint()
      ..color = PlantixTheme.surface
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    for (final bed in beds) {
      final pos = toCanvas(bed.targetPh, bed.targetEc);
      canvas.drawCircle(pos, 5.5, bedPaint);
      canvas.drawCircle(pos, 5.5, bedRingPaint);
      _drawBoundedLabel(
        canvas,
        size,
        '${bed.code} (${bed.targetPh}; ${bed.targetEc})',
        pos,
        PlantixTheme.textPrimary,
        9.8,
        yOffset: -13,
      );
    }

    if (!result.isNightShutdown) {
      // Điểm Trung bình cộng Euclidean
      final euclidPos =
          toCanvas(result.euclideanMean.ph, result.euclideanMean.ec);
      canvas.drawCircle(euclidPos, 6.0, Paint()..color = PlantixTheme.coral);
      canvas.drawCircle(euclidPos, 6.0, bedRingPaint);
      _drawBoundedLabel(
        canvas,
        size,
        'TB (${result.euclideanMean.ph.toStringAsFixed(2)}; ${result.euclideanMean.ec.toStringAsFixed(2)})',
        euclidPos,
        PlantixTheme.coral,
        10.0,
        bold: true,
        yOffset: -14,
      );

      // Các tâm cụm hoặc Đơn tâm Vận tải tối ưu (x*, y*)
      final otPaint = Paint()..color = PlantixTheme.emerald;
      for (final cluster in result.clusters) {
        final starPos = toCanvas(cluster.phStar, cluster.ecStar);
        canvas.drawCircle(
          starPos,
          12.0,
          Paint()..color = PlantixTheme.emerald.withValues(alpha: 0.18),
        );
        canvas.drawCircle(starPos, 7.5, otPaint);
        canvas.drawCircle(starPos, 7.5, bedRingPaint);

        final label = result.isMultiBarycenterActive
            ? 'Cụm ${cluster.clusterId} (${cluster.phStar.toStringAsFixed(2)}; ${cluster.ecStar.toStringAsFixed(2)})'
            : 'OT (x*=${cluster.phStar.toStringAsFixed(2)}; y*=${cluster.ecStar.toStringAsFixed(2)})';
        _drawBoundedLabel(
          canvas,
          size,
          label,
          starPos,
          PlantixTheme.emerald,
          10.5,
          bold: true,
          yOffset: 10,
          pillBg: PlantixTheme.emeraldTint.withValues(alpha: 0.94),
        );
      }
    }

    // Nhãn trục tung (EC)
    _drawText(
      canvas,
      'EC (mS/cm)',
      const Offset(4, 2),
      PlantixTheme.textSecondary,
      10,
      bold: true,
    );
    _drawText(
      canvas,
      maxEc.toStringAsFixed(1),
      Offset(6, plotRect.top - 2),
      PlantixTheme.textMuted,
      9.5,
    );
    _drawText(
      canvas,
      minEc.toStringAsFixed(1),
      Offset(6, plotRect.bottom - 10),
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
    Size canvasSize,
    String text,
    Offset anchor,
    Color color,
    double fontSize, {
    bool bold = false,
    double yOffset = 0,
    Color? pillBg,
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

    var dx = anchor.dx + 8;
    if (dx + tp.width > canvasSize.width - 4) {
      dx = math.max(4.0, anchor.dx - tp.width - 8);
    }
    var dy = anchor.dy + yOffset;
    if (dy < 2) {
      dy = anchor.dy + 8;
    } else if (dy + tp.height > canvasSize.height - 2) {
      dy = canvasSize.height - tp.height - 2;
    }

    if (pillBg != null) {
      final pillRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(dx - 5, dy - 2, tp.width + 10, tp.height + 4),
        const Radius.circular(6),
      );
      canvas.drawRRect(pillRect, Paint()..color = pillBg);
    }

    tp.paint(canvas, Offset(dx, dy));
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
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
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
