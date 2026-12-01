import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/datasources/local/plantix_library_database.dart';
import '../../state/farm_nutrition_controller.dart';
import '../details/crop_detail_screen.dart';
import '../tools/nutrition_calculator_screen.dart';

/// Tab 1: Cây trồng của bạn (Home) — thiết kế tối giản chuẩn nguyên mẫu Plantix.
class YourCropsTab extends StatelessWidget {
  final FarmNutritionController controller;
  final List<String> savedCropIds;
  final ValueChanged<String> onToggleSaveCrop;
  final VoidCallback onOpenLibraryTab;

  const YourCropsTab({
    super.key,
    required this.controller,
    required this.savedCropIds,
    required this.onToggleSaveCrop,
    required this.onOpenLibraryTab,
  });

  @override
  Widget build(BuildContext context) {
    final myCrops = PlantixLibraryDatabase.crops
        .where((c) => savedCropIds.contains(c.id))
        .toList();

    return Scaffold(
      backgroundColor: PlantixTheme.background,
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.eco_rounded, color: PlantixTheme.primary, size: 24),
            SizedBox(width: 8),
            Text('Plantix'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Chọn cây trồng của bạn',
            onPressed: () => _showPickCropsSheet(context),
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          // 1. Dải tròn chọn cây của bạn (đặc trưng số 1 của Plantix)
          SizedBox(
            height: 88,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                ...myCrops.map((crop) => _cropAvatar(context, crop)),
                _addCropAvatar(context),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 2. Thẻ "Chữa lành cây trồng" (Heal your crop — chuẩn Plantix)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: PlantixTheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: PlantixTheme.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Chẩn đoán cây trồng',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _StepIcon(
                      icon: Icons.photo_camera_outlined,
                      label: 'Chụp ảnh',
                    ),
                    Icon(Icons.arrow_forward_ios_rounded,
                        size: 14, color: PlantixTheme.textMuted),
                    _StepIcon(
                      icon: Icons.fact_check_outlined,
                      label: 'Chẩn đoán',
                    ),
                    Icon(Icons.arrow_forward_ios_rounded,
                        size: 14, color: PlantixTheme.textMuted),
                    _StepIcon(
                      icon: Icons.healing_outlined,
                      label: 'Cách xử lý',
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: PlantixTheme.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                    ),
                    onPressed: () => _showQuickDiagnosisDemo(context),
                    icon: const Icon(Icons.camera_alt_rounded, size: 20),
                    label: const Text(
                      'Chụp ảnh lá cây',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // 3. Thẻ công cụ nổi bật: Tính dinh dưỡng chung (pH & EC)
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      NutritionCalculatorScreen(controller: controller),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: PlantixTheme.primaryTint,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: PlantixTheme.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: PlantixTheme.primary,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.science_rounded,
                        color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Tính pH & EC chung',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: PlantixTheme.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${controller.beds.length} nhóm · Tổng ${controller.totalPlantCount} cây — Nhập số lượng & tính',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: PlantixTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded,
                      color: PlantixTheme.primaryDark),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // 4. Lưới công cụ nhanh 2x2 (ít chữ, trực quan)
          Row(
            children: [
              Expanded(
                child: _quickToolTile(
                  icon: Icons.bug_report_outlined,
                  iconColor: PlantixTheme.coral,
                  tint: PlantixTheme.coralTint,
                  title: 'Sâu bệnh hại',
                  subtitle: '${PlantixLibraryDatabase.diseases.length} bệnh phổ biến',
                  onTap: onOpenLibraryTab,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _quickToolTile(
                  icon: Icons.menu_book_outlined,
                  iconColor: PlantixTheme.skyBlue,
                  tint: PlantixTheme.skyTint,
                  title: 'Mẹo canh tác',
                  subtitle: '${PlantixLibraryDatabase.careTips.length} hướng dẫn nhanh',
                  onTap: () => _showCareTipsSheet(context),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // 5. Thẻ thời tiết tối giản (1 dòng gọn)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: PlantixTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: PlantixTheme.border),
            ),
            child: const Row(
              children: [
                Icon(Icons.wb_sunny_rounded,
                    color: PlantixTheme.amber, size: 28),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hôm nay · 27°C Nắng nhẹ',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: PlantixTheme.textPrimary,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Thời tiết thuận lợi để tưới và bón phân sáng sớm',
                        style: TextStyle(
                          fontSize: 12,
                          color: PlantixTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _cropAvatar(BuildContext context, LibraryCrop crop) {
    return Padding(
      padding: const EdgeInsets.only(right: 14),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => CropDetailScreen(
                crop: crop,
                onOpenDisease: (d) => showDiseaseDetailSheet(context, d),
              ),
            ),
          );
        },
        child: SizedBox(
          width: 68,
          child: Column(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: PlantixTheme.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: PlantixTheme.border, width: 1.5),
                ),
                alignment: Alignment.center,
                child: Text(crop.emoji, style: const TextStyle(fontSize: 28)),
              ),
              const SizedBox(height: 6),
              Text(
                crop.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: PlantixTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _addCropAvatar(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _showPickCropsSheet(context),
      child: SizedBox(
        width: 68,
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: PlantixTheme.primaryTint,
                shape: BoxShape.circle,
                border: Border.all(
                  color: PlantixTheme.primary.withValues(alpha: 0.35),
                ),
              ),
              child: const Icon(Icons.add_rounded,
                  color: PlantixTheme.primary, size: 28),
            ),
            const SizedBox(height: 6),
            const Text(
              'Thêm cây',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: PlantixTheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickToolTile({
    required IconData icon,
    required Color iconColor,
    required Color tint,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: PlantixTheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: PlantixTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: PlantixTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 12,
                color: PlantixTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showPickCropsSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PlantixTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: PlantixTheme.border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Chọn cây trồng của bạn',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: PlantixTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: PlantixLibraryDatabase.crops.map((crop) {
                      final selected = savedCropIds.contains(crop.id);
                      return FilterChip(
                        avatar: Text(crop.emoji),
                        label: Text(crop.name),
                        selected: selected,
                        selectedColor: PlantixTheme.primaryTint,
                        checkmarkColor: PlantixTheme.primary,
                        onSelected: (_) {
                          onToggleSaveCrop(crop.id);
                          setModalState(() {});
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showQuickDiagnosisDemo(BuildContext context) {
    // Mở mẫu kết quả chẩn đoán gọn gàng từ thư viện bệnh
    final sampleDisease = PlantixLibraryDatabase.diseases.first;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PlantixTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: PlantixTheme.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: PlantixTheme.primaryTint,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.document_scanner_outlined,
                        color: PlantixTheme.primary, size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Chẩn đoán nhanh (Dữ liệu mẫu)',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: PlantixTheme.textPrimary,
                          ),
                        ),
                        Text(
                          'Chọn mẫu triệu chứng hoặc tra trong thư viện',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: PlantixTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: PlantixTheme.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    showDiseaseDetailSheet(context, sampleDisease);
                  },
                  child: Text('Xem mẫu: ${sampleDisease.name}'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    onOpenLibraryTab();
                  },
                  child: const Text('Tự tra cứu trong Thư viện sâu bệnh'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showCareTipsSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PlantixTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: PlantixTheme.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Mẹo canh tác nhanh',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: PlantixTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            ...PlantixLibraryDatabase.careTips.map(
              (tip) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: PlantixTheme.background,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: tip.tint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(tip.icon, color: tip.color, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tip.title,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: PlantixTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            tip.details.first,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: PlantixTheme.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StepIcon extends StatelessWidget {
  final IconData icon;
  final String label;

  const _StepIcon({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: const BoxDecoration(
            color: PlantixTheme.primaryTint,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: PlantixTheme.primary, size: 22),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: PlantixTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}
