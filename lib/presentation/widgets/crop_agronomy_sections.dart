import 'package:flutter/material.dart';

import '../../core/theme/plantix_theme.dart';
import '../../data/models/agri_models.dart';
import '../screens/tools/cultivation_tips_screen.dart';
import '../state/agri_library_controller.dart';
import 'tactile_3d/tactile_3d.dart';

/// Khối thông tin nông học chi tiết trong trang Chi tiết cây trồng (Soft 3D Clay):
/// - Điều kiện canh tác (°C, mm, %, ánh sáng, tưới nước)
/// - Khoảng cách trồng & sơ đồ minh họa
/// - Cây đồng hành & Luân canh + nút 3D mở Mẹo canh tác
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
        // Card 1: Điều kiện canh tác (°C, mm, %, ánh sáng + mức tưới)
        StaggeredFadeSlide(
          index: 1,
          child: Clay3DCard(
            borderRadius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: _sectionTitle('Điều kiện canh tác')),
                    const SizedBox(width: 8),
                    _wateringLevelBadge(cond.wateringLevel),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _conditionTile(
                        icon: Icons.thermostat_rounded,
                        iconColor: PlantixTheme.amber,
                        tint: PlantixTheme.amberTint,
                        label: 'Nhiệt độ',
                        value: cond.tempRangeC,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _conditionTile(
                        icon: Icons.water_drop_outlined,
                        iconColor: PlantixTheme.emerald,
                        tint: PlantixTheme.emeraldTint,
                        label: 'Độ ẩm',
                        value: cond.humidityPct,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _conditionTile(
                  icon: Icons.water_rounded,
                  iconColor: PlantixTheme.skyBlue,
                  tint: PlantixTheme.skyTint,
                  label: 'Lượng mưa',
                  value: cond.rainfallMm,
                  maxLines: 2,
                ),
                const SizedBox(height: 10),
                _conditionTile(
                  icon: Icons.wb_sunny_outlined,
                  iconColor: PlantixTheme.soilOlive,
                  tint: PlantixTheme.soilOliveTint,
                  label: 'Ánh sáng',
                  value: cond.sunExposure,
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Card 2: Khoảng cách trồng & sơ đồ minh họa
        StaggeredFadeSlide(
          index: 2,
          child: Clay3DCard(
            borderRadius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionTitle('Khoảng cách trồng'),
                const SizedBox(height: 12),
                Container(
                  height: 136,
                  width: double.infinity,
                  clipBehavior: Clip.antiAlias,
                  decoration: PlantixTheme.sageCardDecoration(radius: 16),
                  child: CustomPaint(
                    painter: _PlantingSpacingDiagramPainter(
                      rowLabel: guide.rowSpacingM,
                      plantLabel: guide.plantSpacingCm,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 11,
                    horizontal: 6,
                  ),
                  decoration: BoxDecoration(
                    color: PlantixTheme.surfaceSubtle,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: PlantixTheme.border, width: 1),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        Expanded(
                          child: _spacingMetric('Hàng', guide.rowSpacingM),
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(
                          child: _spacingMetric('Cây', guide.plantSpacingCm),
                        ),
                        if (guide.sowingDepthCm.isNotEmpty) ...[
                          const VerticalDivider(width: 1),
                          Expanded(
                            child: _spacingMetric(
                              'Độ sâu',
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
        ),

        const SizedBox(height: 12),

        // Card 3: Đồng hành & Luân canh + nút 3D mở Mẹo canh tác
        StaggeredFadeSlide(
          index: 3,
          child: Clay3DCard(
            borderRadius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionTitle('Đồng hành & Luân canh'),
                const SizedBox(height: 12),
                _pairChipGroup(
                  goodLabel: 'Trồng cùng tốt',
                  goodItems: comp.good,
                  badLabel: 'Kỵ nhau',
                  badItems: comp.bad,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Divider(height: 1),
                ),
                _pairChipGroup(
                  goodLabel: 'Luân canh tốt',
                  goodItems: rot.good,
                  badLabel: 'Tránh nối tiếp',
                  badItems: rot.bad,
                ),
                if (library != null) ...[
                  const SizedBox(height: 16),
                  Tactile3DButton(
                    label: 'Mẹo canh tác (${crop.nameVi})',
                    icon: Icons.menu_book_rounded,
                    variant: TactileButtonVariant.tonal,
                    fullWidth: true,
                    onPressed: () {
                      Navigator.of(context).push(
                        SmoothPageRoute<void>(
                          builder: (_) => CultivationTipsScreen(
                            library: library!,
                            initialCropId: crop.id,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: 16.5,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.2,
        color: PlantixTheme.textPrimary,
      ),
    );
  }

  Widget _conditionTile({
    required IconData icon,
    required Color iconColor,
    required Color tint,
    required String label,
    required String value,
    int maxLines = 1,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: BoxDecoration(
        color: PlantixTheme.surfaceSubtle,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: PlantixTheme.border, width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 17, color: iconColor),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: PlantixTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  maxLines: maxLines,
                  overflow: TextOverflow.ellipsis,
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 12.5,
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: bd, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.opacity_rounded, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            'Tưới: $level',
            style: PlantixTheme.pillTextStyle(color: fg),
          ),
        ],
      ),
    );
  }

  Widget _spacingMetric(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              color: PlantixTheme.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          SmoothMetricText(
            value,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: PlantixTheme.textPrimary,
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
              size: 15,
              color: PlantixTheme.primary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                goodLabel,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: PlantixTheme.primaryDark,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: goodItems
              .map((e) => _tagChip(
                    e,
                    PlantixTheme.primaryTint,
                    PlantixTheme.primaryDark,
                  ))
              .toList(),
        ),
        const SizedBox(height: 11),
        Row(
          children: [
            const Icon(
              Icons.cancel_outlined,
              size: 15,
              color: PlantixTheme.coral,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                badLabel,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: PlantixTheme.coral,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 7,
          runSpacing: 7,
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.18), width: 1),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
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
    final bedPaint = Paint()..color = PlantixTheme.primaryBorder.withValues(alpha: 0.6);
    final linePaint = Paint()
      ..color = PlantixTheme.primary
      ..strokeWidth = 1.5;
    final stemPaint = Paint()..color = PlantixTheme.primaryDark;
    final leafPaint = Paint()..color = PlantixTheme.emeraldGlow;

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
