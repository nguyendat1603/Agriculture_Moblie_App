import 'dart:math' as math;
import 'package:flutter/material.dart';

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
        SizedBox(
          height: 240,
          width: double.infinity,
          child: CustomPaint(
            painter: _Nutrition2DPainter(
              beds: beds,
              result: result,
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            _LegendDot(
                color: Color(0xFF2E7D32), label: 'Luống cây (x_i, y_i)'),
            _LegendDot(
                color: Color(0xFF00897B), label: 'Tâm Vận tải tối ưu (x*, y*)'),
            _LegendDot(
                color: Color(0xFFC62828),
                label: 'Trung bình cộng Euclidean (Gây cháy rễ)'),
            _LegendDot(
                color: Color(0xFFF57F17),
                label: 'Quỹ đạo Nelder-Mead Simplex'),
          ],
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Colors.black87),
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
    const padLeft = 40.0;
    const padRight = 16.0;
    const padTop = 16.0;
    const padBottom = 28.0;

    final plotRect = Rect.fromLTWH(
      padLeft,
      padTop,
      math.max(10.0, size.width - padLeft - padRight),
      math.max(10.0, size.height - padTop - padBottom),
    );

    final bgPaint = Paint()..color = const Color(0xFFF8FBF8);
    final borderPaint = Paint()
      ..color = const Color(0xFFCFD8DC)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawRRect(
      RRect.fromRectAndRadius(plotRect, const Radius.circular(8)),
      bgPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(plotRect, const Radius.circular(8)),
      borderPaint,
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

    // Vẽ vùng cảnh báo cháy rễ (phía trên ngưỡng EC nhỏ nhất của cây nhạy cảm nhất)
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
        Paint()..color = const Color(0x18C62828),
      );
    }

    // Vẽ lưới tọa độ
    final gridPaint = Paint()
      ..color = const Color(0xFFE0E6E0)
      ..strokeWidth = 1.0;
    for (var i = 1; i <= 3; i++) {
      final x = plotRect.left + (plotRect.width * i / 4);
      final y = plotRect.top + (plotRect.height * i / 4);
      canvas.drawLine(
          Offset(x, plotRect.top), Offset(x, plotRect.bottom), gridPaint);
      canvas.drawLine(
          Offset(plotRect.left, y), Offset(plotRect.right, y), gridPaint);
    }

    // Vẽ quỹ đạo Nelder-Mead Simplex
    if (!result.isNightShutdown && result.nelderMeadTrajectory.length >= 2) {
      final trajPaint = Paint()
        ..color = const Color(0xFFF57F17)
        ..strokeWidth = 1.8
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

    // Nếu Đa tâm động: Vẽ vector bơm bù vi phân nối giữa các tâm cụm
    if (!result.isNightShutdown && result.clusters.length >= 2) {
      final vectorPaint = Paint()
        ..color = const Color(0xFF0288D1)
        ..strokeWidth = 2.2
        ..style = PaintingStyle.stroke;
      for (var i = 0; i < result.clusters.length - 1; i++) {
        final c1 = toCanvas(
            result.clusters[i].phStar, result.clusters[i].ecStar);
        final c2 = toCanvas(
            result.clusters[i + 1].phStar, result.clusters[i + 1].ecStar);
        canvas.drawLine(c1, c2, vectorPaint);
      }
    }

    // Vẽ các điểm luống cây (117_1..117_N)
    final bedPaint = Paint()..color = const Color(0xFF2E7D32);
    for (final bed in beds) {
      final pos = toCanvas(bed.targetPh, bed.targetEc);
      canvas.drawCircle(pos, 6.0, bedPaint);
      _drawText(
        canvas,
        '${bed.code} (${bed.targetPh};${bed.targetEc})',
        pos + const Offset(8, -7),
        const Color(0xFF1B5E20),
        10,
      );
    }

    if (!result.isNightShutdown) {
      // Vẽ điểm Trung bình cộng Euclidean
      final euclidPos =
          toCanvas(result.euclideanMean.ph, result.euclideanMean.ec);
      final euclidPaint = Paint()..color = const Color(0xFFC62828);
      canvas.drawCircle(euclidPos, 6.5, euclidPaint);
      _drawText(
        canvas,
        'TB Cộng (${result.euclideanMean.ph.toStringAsFixed(2)};${result.euclideanMean.ec.toStringAsFixed(2)})',
        euclidPos + const Offset(8, -6),
        const Color(0xFFC62828),
        10,
      );

      // Vẽ các tâm cụm hoặc Đơn tâm Vận tải tối ưu (x*, y*)
      final otPaint = Paint()..color = const Color(0xFF00897B);
      for (final cluster in result.clusters) {
        final starPos = toCanvas(cluster.phStar, cluster.ecStar);
        canvas.drawCircle(starPos, 8.5, otPaint);
        canvas.drawCircle(
          starPos,
          12.0,
          Paint()
            ..color = const Color(0x4400897B)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.0,
        );
        final label = result.isMultiBarycenterActive
            ? 'Tâm Cụm ${cluster.clusterId} (${cluster.phStar.toStringAsFixed(2)};${cluster.ecStar.toStringAsFixed(2)})'
            : 'Tâm OT (x*=${cluster.phStar.toStringAsFixed(2)}; y*=${cluster.ecStar.toStringAsFixed(2)})';
        _drawText(
          canvas,
          label,
          starPos + const Offset(10, 4),
          const Color(0xFF00695C),
          10.5,
          bold: true,
        );
      }
    }

    // Nhãn trục tọa độ
    _drawText(
      canvas,
      'pH: ${minPh.toStringAsFixed(1)} → ${maxPh.toStringAsFixed(1)}',
      Offset(plotRect.right - 90, plotRect.bottom + 8),
      Colors.black54,
      10,
    );
    _drawText(
      canvas,
      'EC (mS/cm)',
      Offset(4, plotRect.top),
      Colors.black54,
      10,
    );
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
          fontWeight: bold ? FontWeight.bold : FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, position);
  }

  @override
  bool shouldRepaint(covariant _Nutrition2DPainter oldDelegate) => true;
}
