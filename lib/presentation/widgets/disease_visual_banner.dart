import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../data/models/agri_models.dart';

/// Hiển thị ảnh sâu bệnh (từ nguồn ảnh mở Wikimedia Commons) kèm minh họa triệu chứng
/// thực vật học (CustomPainter) siêu nét làm nền tải và dự phòng ngoại tuyến 100%.
class DiseaseVisualCard extends StatelessWidget {
  final AgriDisease disease;
  final double width;
  final double height;
  final double borderRadius;
  final bool showLabelOverlay;

  const DiseaseVisualCard({
    super.key,
    required this.disease,
    required this.width,
    required this.height,
    this.borderRadius = 14,
    this.showLabelOverlay = false,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = CustomPaint(
      size: Size(width, height),
      painter: _BotanicalSymptomPainter(
        pattern: disease.visualPattern,
        tintColor: disease.tintColor,
        accentColor: disease.accentColor,
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            fallback,
            if (disease.imageUrl.isNotEmpty)
              Image.network(
                disease.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return const SizedBox.shrink();
                },
              ),
            if (showLabelOverlay)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Color(0xB8000000), Colors.transparent],
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          disease.affectedParts.isNotEmpty
                              ? 'Bộ phận hại: ${disease.affectedParts.join(', ')}'
                              : disease.agentType,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          disease.agentType,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BotanicalSymptomPainter extends CustomPainter {
  final String pattern;
  final Color tintColor;
  final Color accentColor;

  _BotanicalSymptomPainter({
    required this.pattern,
    required this.tintColor,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final cy = h * 0.5;
    final minSide = math.min(w, h);

    // Nền pastel dịu + gradient tự nhiên
    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          tintColor,
          Color.lerp(tintColor, const Color(0xFFDDF3E4), 0.55)!,
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bgPaint);

    if (pattern == 'blossom_end_rot' ||
        pattern == 'anthracnose' ||
        pattern == 'fruit_borer' ||
        pattern == 'gray_mold') {
      _drawFruitSymptom(canvas, cx, cy, minSide);
      return;
    }

    if (pattern == 'root_rot' || pattern == 'root_knot' || pattern == 'scab') {
      _drawRootOrTuberSymptom(canvas, cx, cy, minSide);
      return;
    }

    if (pattern == 'gummy_stem' || pattern == 'soft_rot') {
      _drawStemSymptom(canvas, cx, cy, minSide);
      return;
    }

    _drawLeafSymptom(canvas, cx, cy, minSide);
  }

  void _drawLeafSymptom(Canvas canvas, double cx, double cy, double s) {
    final leafColor = pattern == 'yellow_leaf'
        ? const Color(0xFFD9C94A)
        : pattern == 'iron_chlorosis'
            ? const Color(0xFFE7DF6B)
            : pattern == 'wilt'
                ? const Color(0xFF7FA36B)
                : const Color(0xFF3E9B56);

    final leafPath = Path()
      ..moveTo(cx, cy - s * 0.36)
      ..cubicTo(cx + s * 0.34, cy - s * 0.22, cx + s * 0.32, cy + s * 0.24, cx,
          cy + s * 0.34)
      ..cubicTo(cx - s * 0.32, cy + s * 0.24, cx - s * 0.34, cy - s * 0.22, cx,
          cy - s * 0.36)
      ..close();

    // Cuống lá
    canvas.drawLine(
      Offset(cx, cy + s * 0.30),
      Offset(cx, cy + s * 0.43),
      Paint()
        ..color = const Color(0xFF286B3A)
        ..strokeWidth = s * 0.045
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawPath(leafPath, Paint()..color = leafColor);

    // Gân lá
    final veinColor = pattern == 'iron_chlorosis'
        ? const Color(0xFF1F7A38)
        : pattern == 'v_lesion'
            ? const Color(0xFF241A15)
            : const Color(0xFF2B7A41).withValues(alpha: 0.65);
    final veinPaint = Paint()
      ..color = veinColor
      ..strokeWidth = s * 0.024
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
        Offset(cx, cy - s * 0.28), Offset(cx, cy + s * 0.30), veinPaint);
    for (final dy in [-0.14, 0.0, 0.14]) {
      canvas.drawLine(Offset(cx, cy + s * dy),
          Offset(cx - s * 0.17, cy + s * (dy - 0.08)), veinPaint);
      canvas.drawLine(Offset(cx, cy + s * dy),
          Offset(cx + s * 0.17, cy + s * (dy - 0.08)), veinPaint);
    }

    canvas.save();
    canvas.clipPath(leafPath);

    switch (pattern) {
      case 'spots_halo':
        for (final pt in [
          Offset(cx - s * 0.10, cy - s * 0.08),
          Offset(cx + s * 0.11, cy + s * 0.02),
          Offset(cx - s * 0.06, cy + s * 0.14),
          Offset(cx + s * 0.04, cy - s * 0.16),
        ]) {
          canvas.drawCircle(pt, s * 0.068,
              Paint()..color = const Color(0xFFF3D24F));
          canvas.drawCircle(pt, s * 0.042,
              Paint()..color = const Color(0xFF5A2B1D));
        }
        break;
      case 'late_blight':
      case 'downy_mildew':
        canvas.drawCircle(
          Offset(cx + s * 0.15, cy - s * 0.06),
          s * 0.19,
          Paint()..color = const Color(0xFF3A3528).withValues(alpha: 0.85),
        );
        canvas.drawCircle(
          Offset(cx - s * 0.13, cy + s * 0.12),
          s * 0.14,
          Paint()..color = const Color(0xFF4D4231).withValues(alpha: 0.82),
        );
        canvas.drawCircle(
          Offset(cx + s * 0.12, cy - s * 0.04),
          s * 0.11,
          Paint()..color = Colors.white.withValues(alpha: 0.38),
        );
        break;
      case 'concentric_rings':
        final center = Offset(cx + s * 0.06, cy - s * 0.02);
        canvas.drawCircle(
            center, s * 0.12, Paint()..color = const Color(0xFF7C4A22));
        canvas.drawCircle(
          center,
          s * 0.085,
          Paint()
            ..color = const Color(0xFF3E2212)
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.018,
        );
        canvas.drawCircle(
            center, s * 0.04, Paint()..color = const Color(0xFF3E2212));
        break;
      case 'powdery_mildew':
        for (final pt in [
          Offset(cx - s * 0.09, cy - s * 0.06),
          Offset(cx + s * 0.09, cy + s * 0.05),
          Offset(cx - s * 0.04, cy + s * 0.13),
        ]) {
          canvas.drawCircle(
            pt,
            s * 0.11,
            Paint()..color = Colors.white.withValues(alpha: 0.82),
          );
        }
        break;
      case 'tipburn':
      case 'potassium_edge':
        final borderPaint = Paint()
          ..color = const Color(0xFF8A4B1C)
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.095;
        canvas.drawPath(leafPath, borderPaint);
        break;
      case 'v_lesion':
        final vPath = Path()
          ..moveTo(cx + s * 0.28, cy - s * 0.18)
          ..lineTo(cx + s * 0.02, cy + s * 0.02)
          ..lineTo(cx + s * 0.28, cy + s * 0.16)
          ..close();
        canvas.drawPath(vPath, Paint()..color = const Color(0xFFE7C74B));
        break;
      case 'whitefly':
      case 'aphids':
      case 'spider_mites':
        final speckColor = pattern == 'whitefly'
            ? Colors.white
            : pattern == 'spider_mites'
                ? const Color(0xFFEA580C)
                : const Color(0xFF1F2937);
        for (final pt in [
          Offset(cx - s * 0.10, cy - s * 0.08),
          Offset(cx + s * 0.07, cy - s * 0.12),
          Offset(cx - s * 0.03, cy + s * 0.02),
          Offset(cx + s * 0.12, cy + s * 0.08),
          Offset(cx - s * 0.09, cy + s * 0.12),
          Offset(cx + s * 0.02, cy + s * 0.16),
        ]) {
          canvas.drawCircle(pt, s * 0.026, Paint()..color = speckColor);
        }
        break;
      case 'leaf_holes':
        for (final pt in [
          Offset(cx - s * 0.09, cy - s * 0.04),
          Offset(cx + s * 0.08, cy + s * 0.06),
          Offset(cx + s * 0.02, cy - s * 0.14),
          Offset(cx - s * 0.04, cy + s * 0.14),
        ]) {
          canvas.drawCircle(pt, s * 0.042, Paint()..color = tintColor);
          canvas.drawCircle(
            pt,
            s * 0.044,
            Paint()
              ..color = const Color(0xFF6B4E23)
              ..style = PaintingStyle.stroke
              ..strokeWidth = s * 0.012,
          );
        }
        break;
      case 'leaf_miner':
        final trail = Path()
          ..moveTo(cx - s * 0.14, cy - s * 0.10)
          ..quadraticBezierTo(cx, cy - s * 0.18, cx + s * 0.10, cy - s * 0.02)
          ..quadraticBezierTo(
              cx - s * 0.08, cy + s * 0.06, cx + s * 0.08, cy + s * 0.18);
        canvas.drawPath(
          trail,
          Paint()
            ..color = const Color(0xFFF3F4F6)
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.032
            ..strokeCap = StrokeCap.round,
        );
        break;
      case 'virus_mosaic':
      case 'thrips_curl':
        for (final pt in [
          Offset(cx - s * 0.08, cy - s * 0.09),
          Offset(cx + s * 0.09, cy + s * 0.02),
          Offset(cx - s * 0.06, cy + s * 0.12),
        ]) {
          canvas.drawCircle(
            pt,
            s * 0.085,
            Paint()..color = const Color(0xFFF0E454).withValues(alpha: 0.78),
          );
        }
        break;
      case 'rust':
        for (final pt in [
          Offset(cx - s * 0.09, cy - s * 0.08),
          Offset(cx + s * 0.09, cy - s * 0.04),
          Offset(cx - s * 0.03, cy + s * 0.06),
          Offset(cx + s * 0.06, cy + s * 0.14),
        ]) {
          canvas.drawCircle(
              pt, s * 0.04, Paint()..color = const Color(0xFFB45309));
        }
        break;
    }

    canvas.restore();
  }

  void _drawFruitSymptom(Canvas canvas, double cx, double cy, double s) {
    // Quả cà chua / dâu tây cách điệu
    final fruitColor = pattern == 'gray_mold'
        ? const Color(0xFFE11D48)
        : const Color(0xFFDC3522);
    canvas.drawCircle(Offset(cx, cy + s * 0.04), s * 0.27, Paint()..color = fruitColor);

    // Đài lá xanh
    final calyx = Path()
      ..moveTo(cx, cy - s * 0.25)
      ..lineTo(cx - s * 0.11, cy - s * 0.18)
      ..lineTo(cx, cy - s * 0.20)
      ..lineTo(cx + s * 0.11, cy - s * 0.18)
      ..close();
    canvas.drawPath(calyx, Paint()..color = const Color(0xFF237A3D));

    if (pattern == 'blossom_end_rot') {
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset(cx, cy + s * 0.23), width: s * 0.26, height: s * 0.13),
        Paint()..color = const Color(0xFF2D1E17),
      );
    } else if (pattern == 'gray_mold') {
      canvas.drawCircle(
        Offset(cx + s * 0.08, cy + s * 0.08),
        s * 0.14,
        Paint()..color = const Color(0xFF9CA3AF).withValues(alpha: 0.92),
      );
    } else if (pattern == 'fruit_borer') {
      canvas.drawCircle(
        Offset(cx + s * 0.07, cy + s * 0.05),
        s * 0.06,
        Paint()..color = const Color(0xFF2C1810),
      );
    } else {
      // Thán thư vết lõm đồng tâm
      canvas.drawCircle(
        Offset(cx - s * 0.05, cy + s * 0.06),
        s * 0.10,
        Paint()..color = const Color(0xFF4A2511),
      );
      canvas.drawCircle(
        Offset(cx - s * 0.05, cy + s * 0.06),
        s * 0.045,
        Paint()..color = const Color(0xFFF59E0B),
      );
    }
  }

  void _drawRootOrTuberSymptom(Canvas canvas, double cx, double cy, double s) {
    if (pattern == 'scab') {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, cy), width: s * 0.54, height: s * 0.38),
        Paint()..color = const Color(0xFFD6B17A),
      );
      for (final pt in [
        Offset(cx - s * 0.09, cy - s * 0.03),
        Offset(cx + s * 0.08, cy + s * 0.04),
        Offset(cx, cy - s * 0.07),
      ]) {
        canvas.drawCircle(pt, s * 0.06, Paint()..color = const Color(0xFF784421));
      }
      return;
    }

    final rootPaint = Paint()
      ..color = pattern == 'root_rot'
          ? const Color(0xFF5C3A21)
          : const Color(0xFFC29B61)
      ..strokeWidth = s * 0.042
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawLine(Offset(cx, cy - s * 0.28), Offset(cx, cy + s * 0.26), rootPaint);
    canvas.drawLine(
        Offset(cx, cy - s * 0.08), Offset(cx - s * 0.18, cy + s * 0.16), rootPaint);
    canvas.drawLine(
        Offset(cx, cy - s * 0.04), Offset(cx + s * 0.18, cy + s * 0.20), rootPaint);

    if (pattern == 'root_knot') {
      for (final pt in [
        Offset(cx - s * 0.11, cy + s * 0.06),
        Offset(cx + s * 0.11, cy + s * 0.10),
        Offset(cx, cy + s * 0.14),
      ]) {
        canvas.drawCircle(pt, s * 0.055, Paint()..color = const Color(0xFFB47B3D));
      }
    }
  }

  void _drawStemSymptom(Canvas canvas, double cx, double cy, double s) {
    final stemRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, cy), width: s * 0.18, height: s * 0.62),
      Radius.circular(s * 0.06),
    );
    canvas.drawRRect(stemRect, Paint()..color = const Color(0xFF3E8E52));
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(cx, cy + s * 0.06), width: s * 0.14, height: s * 0.22),
      Paint()..color = const Color(0xFF7C2D12),
    );
  }

  @override
  bool shouldRepaint(covariant _BotanicalSymptomPainter oldDelegate) {
    return oldDelegate.pattern != pattern ||
        oldDelegate.accentColor != accentColor;
  }
}
