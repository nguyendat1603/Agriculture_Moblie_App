import 'package:flutter/material.dart';

import '../../core/theme/plantix_theme.dart';
import '../../data/models/agri_models.dart';
import '../screens/tools/cultivation_tips_screen.dart';
import '../state/agri_library_controller.dart';

/// Khối thông tin nông học chi tiết trong trang Chi tiết cây trồng:
/// 1. Điều kiện canh tác (Nhiệt độ, Hướng phơi sáng, Lượng mưa, Độ ẩm, Tưới nước)
/// 2. Cách trồng (Sơ đồ minh họa + Hàng cách hàng m + Cây sang cây cm)
/// 3. Cây trồng đồng hành (Tốt / Xấu kỵ nhau)
/// 4. Luân canh cây trồng (Tốt / Xấu)
/// 5. Nút mở nhanh Mẹo canh tác 9 chủ đề & Lộ trình theo tuần
class CropAgronomySections extends StatelessWidget {
  final AgriCrop crop;
  final AgriLibraryController? library;

  const CropAgronomySections({
    super.key,
    required this.crop,
    this.library,
  });

  @override
  Widget build(BuildContext context) {
    final cond = crop.cultivationConditions;
    final guide = crop.plantingGuide;
    final comp = crop.companionCrops;
    final rot = crop.cropRotation;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Điều kiện canh tác
        _sectionTitle('Điều kiện canh tác'),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: PlantixTheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: PlantixTheme.border),
          ),
          child: Column(
            children: [
              _infoRow(
                icon: Icons.thermostat_rounded,
                color: PlantixTheme.coral,
                label: 'Nhiệt độ thích hợp',
                value: cond.tempRangeC,
              ),
              const Divider(height: 16),
              _infoRow(
                icon: Icons.wb_sunny_outlined,
                color: PlantixTheme.amber,
                label: 'Hướng phơi sáng',
                value: cond.sunExposure,
              ),
              const Divider(height: 16),
              _infoRow(
                icon: Icons.water_rounded,
                color: PlantixTheme.skyBlue,
                label: 'Lượng mưa yêu cầu',
                value: cond.rainfallMm,
              ),
              const Divider(height: 16),
              _infoRow(
                icon: Icons.water_drop_outlined,
                color: const Color(0xFF0284C7),
                label: 'Độ ẩm tương đối',
                value: cond.humidityPct,
              ),
              const Divider(height: 16),
              Row(
                children: [
                  const Icon(Icons.opacity_rounded,
                      size: 19, color: PlantixTheme.primary),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Mức tưới nước',
                      style: TextStyle(
                        fontSize: 13,
                        color: PlantixTheme.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  _wateringLevelBadge(cond.wateringLevel),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // 2. Cách trồng + Ảnh sơ đồ minh họa khoảng cách
        _sectionTitle('Cách trồng & Khoảng cách'),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: PlantixTheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: PlantixTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Ảnh sơ đồ minh họa trực quan Hàng cách hàng & Cây sang cây
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  height: 132,
                  width: double.infinity,
                  color: const Color(0xFFF0FAF3),
                  child: CustomPaint(
                    painter: _PlantingSpacingDiagramPainter(
                      rowLabel: guide.rowSpacingM,
                      plantLabel: guide.plantSpacingCm,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _spacingBox(
                      'Hàng cách hàng',
                      guide.rowSpacingM,
                      Icons.swap_vert_rounded,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _spacingBox(
                      'Cây sang cây',
                      guide.plantSpacingCm,
                      Icons.swap_horiz_rounded,
                    ),
                  ),
                ],
              ),
              if (guide.sowingDepthCm.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Độ sâu gieo/trồng: ${guide.sowingDepthCm}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: PlantixTheme.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 18),

        // 3. Cây trồng đồng hành (Tốt / Xấu)
        _sectionTitle('Cây trồng đồng hành'),
        const SizedBox(height: 8),
        _pairListCard(
          goodLabel: 'Cây đồng hành tốt (Hỗ trợ nhau)',
          goodItems: comp.good,
          badLabel: 'Cây đồng hành xấu / Kỵ nhau',
          badItems: comp.bad,
        ),

        const SizedBox(height: 18),

        // 4. Luân canh cây trồng (Tốt / Xấu)
        _sectionTitle('Luân canh cây trồng'),
        const SizedBox(height: 8),
        _pairListCard(
          goodLabel: 'Luân canh tốt (Nên trồng vụ sau)',
          goodItems: rot.good,
          badLabel: 'Luân canh xấu (Tránh trồng nối tiếp)',
          badItems: rot.bad,
        ),

        // 5. Nút mở nhanh Mẹo canh tác 9 chủ đề & Lộ trình theo tuần cho cây này
        if (library != null) ...[
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: PlantixTheme.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CultivationTipsScreen(
                      library: library!,
                      initialCropId: crop.id,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.menu_book_rounded, size: 19),
              label: Text(
                'Xem Mẹo canh tác & Lộ trình tuần (${crop.nameVi})',
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        color: PlantixTheme.textPrimary,
      ),
    );
  }

  Widget _infoRow({
    required IconData icon,
    required Color color,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 19, color: color),
        const SizedBox(width: 10),
        Expanded(
          flex: 4,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: PlantixTheme.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 5,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: PlantixTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _wateringLevelBadge(String level) {
    Color bg = PlantixTheme.primaryTint;
    Color fg = PlantixTheme.primaryDark;
    if (level == 'Cao') {
      bg = PlantixTheme.skyTint;
      fg = PlantixTheme.skyBlue;
    } else if (level == 'Thấp') {
      bg = PlantixTheme.amberTint;
      fg = PlantixTheme.amber;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        level,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: fg),
      ),
    );
  }

  Widget _spacingBox(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: PlantixTheme.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: PlantixTheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: PlantixTheme.textSecondary,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pairListCard({
    required String goodLabel,
    required List<String> goodItems,
    required String badLabel,
    required List<String> badItems,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: PlantixTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: PlantixTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle_outline_rounded,
                  size: 16, color: PlantixTheme.primary),
              const SizedBox(width: 6),
              Text(
                goodLabel,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: PlantixTheme.primaryDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: goodItems
                .map((e) => _tagChip(e, PlantixTheme.primaryTint, PlantixTheme.primaryDark))
                .toList(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.cancel_outlined,
                  size: 16, color: PlantixTheme.coral),
              const SizedBox(width: 6),
              Text(
                badLabel,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: PlantixTheme.coral,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: badItems
                .map((e) => _tagChip(e, PlantixTheme.coralTint, PlantixTheme.coral))
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _tagChip(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}

/// Vẽ sơ đồ minh họa kỹ thuật khoảng cách Hàng cách hàng (m) & Cây sang cây (cm)
class _PlantingSpacingDiagramPainter extends CustomPainter {
  final String rowLabel;
  final String plantLabel;

  _PlantingSpacingDiagramPainter({
    required this.rowLabel,
    required this.plantLabel,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bedPaint = Paint()..color = const Color(0xFFD7EFE0);
    final linePaint = Paint()
      ..color = const Color(0xFF008744)
      ..strokeWidth = 1.6;
    final stemPaint = Paint()..color = const Color(0xFF008744);
    final leafPaint = Paint()..color = const Color(0xFF22C55E);

    final row1Y = size.height * 0.30;
    final row2Y = size.height * 0.74;

    // 2 luống đất ngang
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(16, row1Y - 12, size.width - 32, 24),
        const Radius.circular(12),
      ),
      bedPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(16, row2Y - 12, size.width - 32, 24),
        const Radius.circular(12),
      ),
      bedPaint,
    );

    // Vẽ 3 cây trên mỗi hàng
    final xs = [size.width * 0.22, size.width * 0.50, size.width * 0.78];
    for (final y in [row1Y, row2Y]) {
      for (final x in xs) {
        canvas.drawCircle(Offset(x, y), 7, stemPaint);
        canvas.drawCircle(Offset(x - 5, y - 3), 4, leafPaint);
        canvas.drawCircle(Offset(x + 5, y - 3), 4, leafPaint);
      }
    }

    // Mũi tên ngang: Cây sang cây (cm) trên hàng 1
    final arrowY = row1Y - 22;
    canvas.drawLine(Offset(xs[0], arrowY), Offset(xs[1], arrowY), linePaint);
    canvas.drawLine(
        Offset(xs[0], arrowY - 4), Offset(xs[0], arrowY + 4), linePaint);
    canvas.drawLine(
        Offset(xs[1], arrowY - 4), Offset(xs[1], arrowY + 4), linePaint);

    _drawCenteredText(
      canvas,
      'Cây: $plantLabel',
      Offset((xs[0] + xs[1]) / 2, arrowY - 12),
    );

    // Mũi tên dọc: Hàng cách hàng (m) ở bên phải
    final arrowX = size.width * 0.88;
    canvas.drawLine(Offset(arrowX, row1Y), Offset(arrowX, row2Y), linePaint);
    canvas.drawLine(
        Offset(arrowX - 4, row1Y), Offset(arrowX + 4, row1Y), linePaint);
    canvas.drawLine(
        Offset(arrowX - 4, row2Y), Offset(arrowX + 4, row2Y), linePaint);

    _drawCenteredText(
      canvas,
      'Hàng: $rowLabel',
      Offset(size.width * 0.50, (row1Y + row2Y) / 2),
    );
  }

  void _drawCenteredText(Canvas canvas, String text, Offset center) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: Color(0xFF065F46),
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _PlantingSpacingDiagramPainter oldDelegate) =>
      oldDelegate.rowLabel != rowLabel || oldDelegate.plantLabel != plantLabel;
}
