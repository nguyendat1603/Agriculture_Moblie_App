import 'package:flutter/material.dart';

import '../../core/theme/plantix_theme.dart';
import '../../data/models/agri_models.dart';
import '../screens/tools/cultivation_tips_screen.dart';
import '../state/agri_library_controller.dart';

/// Khối thông tin nông học chi tiết trong trang Chi tiết cây trồng:
/// - Điều kiện canh tác (Nhiệt độ, Ánh sáng, Lượng mưa, Độ ẩm, Tưới nước)
/// - Khoảng cách trồng & sơ đồ minh họa
/// - Cây trồng đồng hành & Luân canh cây trồng
/// - Lối tắt mở nhanh Mẹo canh tác & Lộ trình tuần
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
        // Band 1: Điều kiện canh tác (phẳng, dễ quét theo hàng key-value)
        _editorialBand(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle('Điều kiện canh tác'),
              const SizedBox(height: 6),
              _infoRow(
                icon: Icons.thermostat_rounded,
                label: 'Nhiệt độ thích hợp',
                value: cond.tempRangeC,
              ),
              const Divider(height: 1),
              _infoRow(
                icon: Icons.wb_sunny_outlined,
                label: 'Hướng phơi sáng',
                value: cond.sunExposure,
              ),
              const Divider(height: 1),
              _infoRow(
                icon: Icons.water_rounded,
                label: 'Lượng mưa yêu cầu',
                value: cond.rainfallMm,
              ),
              const Divider(height: 1),
              _infoRow(
                icon: Icons.water_drop_outlined,
                label: 'Độ ẩm tương đối',
                value: cond.humidityPct,
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  children: [
                    const Icon(
                      Icons.opacity_rounded,
                      size: 18,
                      color: PlantixTheme.primary,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Mức tưới nước',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: PlantixTheme.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    _wateringLevelBadge(cond.wateringLevel),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 8),

        // Band 2: Cách trồng & Khoảng cách (sơ đồ + dải chỉ số phẳng)
        _editorialBand(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle('Cách trồng & Khoảng cách'),
              const SizedBox(height: 12),
              Container(
                height: 136,
                width: double.infinity,
                clipBehavior: Clip.antiAlias,
                decoration: PlantixTheme.sageCardDecoration(radius: 14),
                child: CustomPaint(
                  painter: _PlantingSpacingDiagramPainter(
                    rowLabel: guide.rowSpacingM,
                    plantLabel: guide.plantSpacingCm,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
                decoration: BoxDecoration(
                  color: PlantixTheme.surfaceSubtle,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: PlantixTheme.border, width: 1),
                ),
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(
                        child: _spacingMetric(
                          'Hàng cách hàng',
                          guide.rowSpacingM,
                        ),
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(
                        child: _spacingMetric(
                          'Cây sang cây',
                          guide.plantSpacingCm,
                        ),
                      ),
                      if (guide.sowingDepthCm.isNotEmpty) ...[
                        const VerticalDivider(width: 1),
                        Expanded(
                          child: _spacingMetric(
                            'Độ sâu gieo',
                            guide.sowingDepthCm,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 8),

        // Band 3: Cây trồng đồng hành & Luân canh (inline chips phẳng)
        _editorialBand(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle('Cây trồng đồng hành'),
              const SizedBox(height: 10),
              _pairChipGroup(
                goodLabel: 'Đồng hành tốt (Hỗ trợ nhau)',
                goodItems: comp.good,
                badLabel: 'Đồng hành xấu / Kỵ nhau',
                badItems: comp.bad,
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Divider(height: 1),
              ),
              _sectionTitle('Luân canh cây trồng'),
              const SizedBox(height: 10),
              _pairChipGroup(
                goodLabel: 'Luân canh tốt (Nên trồng vụ sau)',
                goodItems: rot.good,
                badLabel: 'Luân canh xấu (Tránh trồng nối tiếp)',
                badItems: rot.bad,
              ),
              if (library != null) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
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
                    icon: const Icon(Icons.menu_book_rounded, size: 18),
                    label: Text(
                      'Mẹo canh tác & Lộ trình tuần (${crop.nameVi})',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _editorialBand({required Widget child}) {
    return Container(
      width: double.infinity,
      color: PlantixTheme.surface,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      child: child,
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.2,
        color: PlantixTheme.textPrimary,
      ),
    );
  }

  Widget _infoRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 18, color: PlantixTheme.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 5,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13.5,
                color: PlantixTheme.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: PlantixTheme.textPrimary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _wateringLevelBadge(String level) {
    Color bg = PlantixTheme.emeraldTint;
    Color fg = PlantixTheme.emerald;
    Color bd = PlantixTheme.emeraldBorder;
    if (level == 'Cao') {
      bg = PlantixTheme.skyTint;
      fg = PlantixTheme.skyBlue;
      bd = PlantixTheme.skyBlue.withValues(alpha: 0.22);
    } else if (level == 'Thấp') {
      bg = PlantixTheme.amberTint;
      fg = PlantixTheme.amberText;
      bd = PlantixTheme.amber.withValues(alpha: 0.28);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: bd, width: 1),
      ),
      child: Text(
        level,
        style: PlantixTheme.pillTextStyle(color: fg),
      ),
    );
  }

  Widget _spacingMetric(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11.5,
              color: PlantixTheme.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: PlantixTheme.textPrimary,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pairChipGroup({
    required String goodLabel,
    required List<String> goodItems,
    required String badLabel,
    required List<String> badItems,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.check_circle_outline_rounded,
              size: 16,
              color: PlantixTheme.primary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                goodLabel,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: PlantixTheme.primaryDark,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: goodItems
              .map((e) => _tagChip(
                    e,
                    PlantixTheme.primaryTint,
                    PlantixTheme.primaryDark,
                  ))
              .toList(),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Icon(
              Icons.cancel_outlined,
              size: 16,
              color: PlantixTheme.coral,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                badLabel,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: PlantixTheme.coral,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: badItems
              .map((e) => _tagChip(
                    e,
                    PlantixTheme.coralTint,
                    PlantixTheme.coral,
                  ))
              .toList(),
        ),
      ],
    );
  }

  Widget _tagChip(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.18), width: 1),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: fg),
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
    final bedPaint = Paint()..color = PlantixTheme.primaryTint;
    final linePaint = Paint()
      ..color = PlantixTheme.primary
      ..strokeWidth = 1.5;
    final stemPaint = Paint()..color = PlantixTheme.primaryDark;
    final leafPaint = Paint()..color = PlantixTheme.primaryLight;

    final row1Y = size.height * 0.34;
    final row2Y = size.height * 0.76;

    // 2 luống đất ngang
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(16, row1Y - 11, size.width - 32, 22),
        const Radius.circular(11),
      ),
      bedPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(16, row2Y - 11, size.width - 32, 22),
        const Radius.circular(11),
      ),
      bedPaint,
    );

    // 3 cây trên mỗi hàng
    final xs = [size.width * 0.20, size.width * 0.48, size.width * 0.76];
    for (final y in [row1Y, row2Y]) {
      for (final x in xs) {
        canvas.drawCircle(Offset(x, y), 6.5, stemPaint);
        canvas.drawCircle(Offset(x - 5, y - 3), 3.8, leafPaint);
        canvas.drawCircle(Offset(x + 5, y - 3), 3.8, leafPaint);
      }
    }

    // Mũi tên ngang: Cây sang cây (cm) trên hàng 1
    final arrowY = row1Y - 22;
    canvas.drawLine(Offset(xs[0], arrowY), Offset(xs[1], arrowY), linePaint);
    canvas.drawLine(
      Offset(xs[0], arrowY - 4),
      Offset(xs[0], arrowY + 4),
      linePaint,
    );
    canvas.drawLine(
      Offset(xs[1], arrowY - 4),
      Offset(xs[1], arrowY + 4),
      linePaint,
    );

    _drawCenteredText(
      canvas,
      'Cây: $plantLabel',
      Offset((xs[0] + xs[1]) / 2, arrowY - 12),
    );

    // Mũi tên dọc: Hàng cách hàng (m) ở bên phải
    final arrowX = size.width * 0.89;
    canvas.drawLine(Offset(arrowX, row1Y), Offset(arrowX, row2Y), linePaint);
    canvas.drawLine(
      Offset(arrowX - 4, row1Y),
      Offset(arrowX + 4, row1Y),
      linePaint,
    );
    canvas.drawLine(
      Offset(arrowX - 4, row2Y),
      Offset(arrowX + 4, row2Y),
      linePaint,
    );

    _drawCenteredText(
      canvas,
      'Hàng: $rowLabel',
      Offset(size.width * 0.48, (row1Y + row2Y) / 2),
    );
  }

  void _drawCenteredText(Canvas canvas, String text, Offset center) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: PlantixTheme.primaryDark,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(center.dx - tp.width / 2, center.dy - tp.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant _PlantingSpacingDiagramPainter oldDelegate) =>
      oldDelegate.rowLabel != rowLabel || oldDelegate.plantLabel != plantLabel;
}
