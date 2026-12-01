import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/datasources/local/plantix_library_database.dart';

/// Màn hình chi tiết 1 loại cây trồng (chỉ mở khi người dùng bấm vào cây).
class CropDetailScreen extends StatefulWidget {
  final LibraryCrop crop;
  final void Function(LibraryDisease disease) onOpenDisease;

  const CropDetailScreen({
    super.key,
    required this.crop,
    required this.onOpenDisease,
  });

  @override
  State<CropDetailScreen> createState() => _CropDetailScreenState();
}

class _CropDetailScreenState extends State<CropDetailScreen> {
  int _selectedStageIndex = 0;

  @override
  Widget build(BuildContext context) {
    final crop = widget.crop;
    final activeStage = crop.stages[_selectedStageIndex];
    final relatedDiseases = PlantixLibraryDatabase.diseases
        .where((d) => d.affectedCrops.contains(crop.name))
        .toList();

    return Scaffold(
      backgroundColor: PlantixTheme.background,
      appBar: AppBar(
        title: Text(crop.name),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          // Thẻ tổng quan cây trồng
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: PlantixTheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: PlantixTheme.border),
            ),
            child: Column(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: crop.tintColor,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(crop.emoji, style: const TextStyle(fontSize: 38)),
                ),
                const SizedBox(height: 12),
                Text(
                  crop.name,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  crop.shortSummary,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: PlantixTheme.textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _metricBox('Chu kỳ', crop.cycleText),
                    const SizedBox(width: 8),
                    _metricBox('pH chuẩn', crop.phRange),
                    const SizedBox(width: 8),
                    _metricBox('EC (mS/cm)', crop.ecRange),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Hướng dẫn theo giai đoạn
          const Text(
            'Hướng dẫn theo giai đoạn',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: PlantixTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(crop.stages.length, (i) {
                final stage = crop.stages[i];
                final isSelected = i == _selectedStageIndex;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(stage.title),
                    selected: isSelected,
                    onSelected: (_) => setState(() => _selectedStageIndex = i),
                    selectedColor: PlantixTheme.primary,
                    backgroundColor: PlantixTheme.surface,
                    labelStyle: TextStyle(
                      color: isSelected
                          ? Colors.white
                          : PlantixTheme.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                    side: BorderSide(
                      color: isSelected
                          ? PlantixTheme.primary
                          : PlantixTheme.border,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: PlantixTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: PlantixTheme.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${activeStage.title} • ${activeStage.duration}',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: PlantixTheme.primaryTint,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'pH ${activeStage.idealPh.toStringAsFixed(1)} · EC ${activeStage.idealEc.toStringAsFixed(1)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: PlantixTheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...activeStage.tips.map(
                  (tip) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.check_circle_rounded,
                            size: 16,
                            color: PlantixTheme.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            tip,
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: PlantixTheme.textPrimary,
                              height: 1.4,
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

          if (relatedDiseases.isNotEmpty) ...[
            const SizedBox(height: 22),
            const Text(
              'Sâu bệnh thường gặp',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: PlantixTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            ...relatedDiseases.map(
              (disease) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => widget.onOpenDisease(disease),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: PlantixTheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: PlantixTheme.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: disease.tintColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(disease.icon,
                              color: disease.accentColor, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                disease.name,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: PlantixTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                disease.shortSymptom,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: PlantixTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded,
                            color: PlantixTheme.textMuted),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _metricBox(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: PlantixTheme.background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: PlantixTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: PlantixTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hiển thị Bottom Sheet chi tiết 1 loại bệnh hại (tối giản, phân tab gọn).
void showDiseaseDetailSheet(BuildContext context, LibraryDisease disease) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return DraggableScrollableSheet(
        initialChildSize: 0.72,
        minChildSize: 0.5,
        maxChildSize: 0.92,
        builder: (_, scrollController) {
          return Container(
            decoration: const BoxDecoration(
              color: PlantixTheme.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                Center(
                  child: Container(
                    width: 40,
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
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: disease.tintColor,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(disease.icon,
                          color: disease.accentColor, size: 28),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            disease.name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: PlantixTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            children: [
                              _pill(disease.category, disease.tintColor,
                                  disease.accentColor),
                              _pill('Mức độ: ${disease.severity}',
                                  PlantixTheme.background,
                                  PlantixTheme.textSecondary),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _sectionCard(
                  title: 'Dấu hiệu nhận biết',
                  icon: Icons.visibility_outlined,
                  color: disease.accentColor,
                  items: disease.symptoms,
                ),
                const SizedBox(height: 12),
                _sectionCard(
                  title: 'Xử lý sinh học (Khuyên dùng)',
                  icon: Icons.eco_outlined,
                  color: PlantixTheme.primary,
                  items: disease.bioTreatments,
                ),
                const SizedBox(height: 12),
                _sectionCard(
                  title: 'Xử lý hóa học (Khi nặng)',
                  icon: Icons.medication_outlined,
                  color: PlantixTheme.skyBlue,
                  items: disease.chemTreatments,
                ),
                const SizedBox(height: 12),
                _sectionCard(
                  title: 'Cách phòng ngừa',
                  icon: Icons.shield_outlined,
                  color: PlantixTheme.amber,
                  items: disease.preventions,
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

Widget _pill(String text, Color bg, Color fg) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg),
    ),
  );
}

Widget _sectionCard({
  required String title,
  required IconData icon,
  required Color color,
  required List<String> items,
}) {
  return Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: PlantixTheme.background,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...items.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('• ',
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: PlantixTheme.textSecondary)),
                Expanded(
                  child: Text(
                    item,
                    style: const TextStyle(
                      fontSize: 13,
                      color: PlantixTheme.textPrimary,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
