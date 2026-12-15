import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../../widgets/crop_agronomy_sections.dart';
import '../../widgets/disease_visual_banner.dart';
import '../tools/dosage_sprayer_calculator_screen.dart';
import '../tools/symptom_checker_screen.dart';

/// Màn hình chi tiết 1 loại cây trồng:
/// 4 giai đoạn sinh trưởng, công thức NPK + gợi ý phân bón thị trường VN,
/// chỉnh số lượng cây (±1) và danh sách sâu bệnh kèm ảnh minh họa.
class CropDetailScreen extends StatefulWidget {
  final AgriCrop crop;
  final AgriLibraryController library;

  const CropDetailScreen({
    super.key,
    required this.crop,
    required this.library,
  });

  @override
  State<CropDetailScreen> createState() => _CropDetailScreenState();
}

class _CropDetailScreenState extends State<CropDetailScreen> {
  int _selectedStageIndex = 0;

  @override
  void initState() {
    super.initState();
    final tracked = widget.library.trackedCrops
        .where((t) => t.cropId == widget.crop.id)
        .toList();
    if (tracked.isNotEmpty && widget.crop.stages.isNotEmpty) {
      final st = widget.crop.stageForAgeDays(tracked.first.ageDays);
      final idx = widget.crop.stages
          .indexWhere((s) => s.stageCode == st.stageCode);
      if (idx >= 0) _selectedStageIndex = idx;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.library,
      builder: (context, _) {
        final crop = widget.crop;
        final lib = widget.library;
        final isTracked = lib.isTrackingCrop(crop.id);
        final trackedList =
            lib.trackedCrops.where((t) => t.cropId == crop.id).toList();
        final tracked = trackedList.isNotEmpty ? trackedList.first : null;
        final activeStage = crop.stages.isNotEmpty
            ? crop.stages[_selectedStageIndex.clamp(0, crop.stages.length - 1)]
            : null;
        final relatedDiseases = lib.diseasesForCrop(crop.id);
        final stageFerts = activeStage != null
            ? lib.fertilizersForIds(activeStage.recommendedFertilizerIds)
            : const <MarketFertilizer>[];

        return Scaffold(
          backgroundColor: PlantixTheme.background,
          appBar: AppBar(
            title: Text(crop.nameVi),
            actions: [
              IconButton(
                tooltip: isTracked ? 'Đang theo dõi' : 'Thêm vào cây của tôi',
                onPressed: () => lib.toggleTrackCrop(crop.id),
                icon: Icon(
                  isTracked
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: isTracked ? PlantixTheme.primary : null,
                ),
              ),
            ],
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
                      width: 70,
                      height: 70,
                      decoration: BoxDecoration(
                        color: crop.tintColor,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child:
                          Text(crop.emoji, style: const TextStyle(fontSize: 36)),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      crop.nameVi,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    Text(
                      '${crop.scientificName} · ${crop.category}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                        color: PlantixTheme.textMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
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

              // Nếu đang theo dõi: tuổi cây + chỉnh nhanh ±1 cây
              if (tracked != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: PlantixTheme.primaryTint,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today_rounded,
                          size: 18, color: PlantixTheme.primaryDark),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Ngày tuổi thứ ${tracked.ageDays} · ${crop.stageForAgeDays(tracked.ageDays).title}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: PlantixTheme.primaryDark,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Số lượng đang trồng: ${tracked.plantCount} cây',
                              style: const TextStyle(
                                fontSize: 12,
                                color: PlantixTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: PlantixTheme.surface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => lib.updateTrackedCrop(
                                cropId: crop.id,
                                plantCount:
                                    (tracked.plantCount - 1).clamp(1, 100000),
                              ),
                              icon: const Icon(Icons.remove_rounded, size: 17),
                            ),
                            Text(
                              '${tracked.plantCount}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => lib.updateTrackedCrop(
                                cropId: crop.id,
                                plantCount:
                                    (tracked.plantCount + 1).clamp(1, 100000),
                              ),
                              icon: const Icon(Icons.add_rounded, size: 17),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 18),

              // Điều kiện canh tác, Cách trồng (sơ đồ), Đồng hành & Luân canh
              CropAgronomySections(crop: crop, library: lib),

              const SizedBox(height: 20),

              // Hướng dẫn & Công thức NPK theo 4 giai đoạn
              const Text(
                'Chăm sóc & Bón phân NPK theo giai đoạn',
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
                        onSelected: (_) =>
                            setState(() => _selectedStageIndex = i),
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

              if (activeStage != null)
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
                          Expanded(
                            child: Text(
                              '${activeStage.title} · ${activeStage.duration}',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: PlantixTheme.textPrimary,
                              ),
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
                              'NPK ${activeStage.npkRatio}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: PlantixTheme.primaryDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Định mức NPK / cây giống Plantix
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: PlantixTheme.background,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Định mức khuyến nghị mỗi cây (pH ${activeStage.idealPh.toStringAsFixed(1)} · EC ${activeStage.idealEc.toStringAsFixed(1)})',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: PlantixTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                _npkChip('Đạm (N)',
                                    '${activeStage.nGramPerPlant} g', PlantixTheme.primary),
                                const SizedBox(width: 6),
                                _npkChip('Lân (P)',
                                    '${activeStage.pGramPerPlant} g', PlantixTheme.amber),
                                const SizedBox(width: 6),
                                _npkChip('Kali (K)',
                                    '${activeStage.kGramPerPlant} g', PlantixTheme.skyBlue),
                                const SizedBox(width: 6),
                                _npkChip('Hữu cơ',
                                    '${activeStage.organicGramPerPlant.toStringAsFixed(0)} g',
                                    const Color(0xFF7C3AED)),
                              ],
                            ),
                          ],
                        ),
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
                      if (stageFerts.isNotEmpty) ...[
                        const Divider(height: 20),
                        const Text(
                          'Phân bón thị trường VN khuyên dùng:',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: PlantixTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...stageFerts.map(
                          (f) => Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: PlantixTheme.background,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: PlantixTheme.primaryTint,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    f.fertilizerType,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: PlantixTheme.primaryDark,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        f.name,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: PlantixTheme.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        '${f.brand} · ${f.priceRangeVnd}',
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: PlantixTheme.textSecondary,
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
                    ],
                  ),
                ),

              const SizedBox(height: 20),

              // Sâu bệnh thường gặp kèm ảnh minh họa
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Sâu bệnh thường gặp (${relatedDiseases.length})',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: PlantixTheme.textPrimary,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => SymptomCheckerScreen(
                            library: lib,
                            initialCropId: crop.id,
                          ),
                        ),
                      );
                    },
                    child: const Text('Chẩn đoán'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ...relatedDiseases.map(
                (disease) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => showDiseaseDetailSheet(
                      context,
                      disease: disease,
                      library: lib,
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: PlantixTheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: PlantixTheme.border),
                      ),
                      child: Row(
                        children: [
                          DiseaseVisualCard(
                            disease: disease,
                            width: 52,
                            height: 52,
                            borderRadius: 12,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  disease.nameVi,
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
              const SizedBox(height: 8),
              Text(
                'Nguồn dữ liệu mở: ${crop.sourceRef}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11,
                  color: PlantixTheme.textMuted,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _npkChip(String label, String value, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
        decoration: BoxDecoration(
          color: PlantixTheme.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: PlantixTheme.border),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(
                  fontSize: 10, color: PlantixTheme.textSecondary),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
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

/// Bottom Sheet chi tiết 1 bệnh hại có Ảnh minh họa lớn + 4 phần chuẩn Plantix + Bookmark.
void showDiseaseDetailSheet(
  BuildContext context, {
  required AgriDisease disease,
  required AgriLibraryController library,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return AnimatedBuilder(
        animation: library,
        builder: (_, __) {
          final bookmarked = library.isDiseaseBookmarked(disease.id);
          return DraggableScrollableSheet(
            initialChildSize: 0.80,
            minChildSize: 0.5,
            maxChildSize: 0.94,
            builder: (_, scrollController) {
              return Container(
                decoration: const BoxDecoration(
                  color: PlantixTheme.surface,
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(24)),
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
                    const SizedBox(height: 14),
                    // Ảnh minh họa triệu chứng sâu bệnh (Wikimedia Commons + Minh họa thực vật học)
                    DiseaseVisualCard(
                      disease: disease,
                      width: double.infinity,
                      height: 170,
                      borderRadius: 18,
                      showLabelOverlay: true,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                disease.nameVi,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: PlantixTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                disease.eppoCode != null
                                    ? '${disease.scientificName} · EPPO: ${disease.eppoCode}'
                                    : disease.scientificName,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontStyle: FontStyle.italic,
                                  color: PlantixTheme.textMuted,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  _pill(disease.agentType, disease.tintColor,
                                      disease.accentColor),
                                  _pill(
                                    'Mức độ: ${disease.severity}',
                                    PlantixTheme.background,
                                    PlantixTheme.textSecondary,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: bookmarked ? 'Bỏ lưu' : 'Lưu bệnh này',
                          onPressed: () =>
                              library.toggleBookmarkDisease(disease.id),
                          icon: Icon(
                            bookmarked
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            color: bookmarked
                                ? PlantixTheme.primary
                                : PlantixTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _sectionCard(
                      title: 'Dấu hiệu nhận biết',
                      icon: Icons.visibility_outlined,
                      color: disease.accentColor,
                      items: disease.symptoms,
                    ),
                    const SizedBox(height: 12),
                    _sectionCard(
                      title: 'Xử lý sinh học (Ưu tiên)',
                      icon: Icons.eco_outlined,
                      color: PlantixTheme.primary,
                      items: disease.bioTreatments,
                    ),
                    const SizedBox(height: 12),
                    _sectionCard(
                      title: 'Xử lý hóa học (Hoạt chất tham khảo)',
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
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: PlantixTheme.primaryDark,
                          side: const BorderSide(color: PlantixTheme.primary),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => DosageSprayerCalculatorScreen(
                                library: library,
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.opacity_outlined, size: 18),
                        label: const Text(
                          'Tính liều lượng pha bình phun',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Nguồn tham khảo: ${disease.sourceRef}'
                      '${disease.imageAttribution.isNotEmpty ? ' · Ảnh: ${disease.imageAttribution}' : ''}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        color: PlantixTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              );
            },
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
