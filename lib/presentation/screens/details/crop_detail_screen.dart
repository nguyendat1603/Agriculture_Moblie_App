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
      final idx =
          widget.crop.stages.indexWhere((s) => s.stageCode == st.stageCode);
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
            padding: const EdgeInsets.only(bottom: 36),
            children: [
              // Dải tiêu đề biên tập full-bleed nền trắng + dải chỉ số ngang gọn
              Container(
                width: double.infinity,
                color: PlantixTheme.surface,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: PlantixTheme.iconBadgeDecoration(
                            fill: PlantixTheme.primaryTint,
                            borderColor: PlantixTheme.primaryBorder,
                            radius: 16,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            crop.emoji,
                            style: const TextStyle(fontSize: 30),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                crop.nameVi,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                  color: PlantixTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${crop.scientificName} · ${crop.category}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontStyle: FontStyle.italic,
                                  fontWeight: FontWeight.w500,
                                  color: PlantixTheme.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      crop.shortSummary,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: PlantixTheme.textSecondary,
                        height: 1.48,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 11,
                        horizontal: 8,
                      ),
                      decoration: BoxDecoration(
                        color: PlantixTheme.surfaceSubtle,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: PlantixTheme.border,
                          width: 1,
                        ),
                      ),
                      child: IntrinsicHeight(
                        child: Row(
                          children: [
                            _metricColumn('Chu kỳ', crop.cycleText),
                            const VerticalDivider(width: 1),
                            _metricColumn('pH chuẩn', crop.phRange),
                            const VerticalDivider(width: 1),
                            _metricColumn('EC (mS/cm)', crop.ecRange),
                          ],
                        ),
                      ),
                    ),
                    // Nếu đang theo dõi: tuổi cây + chỉnh nhanh ±1 cây
                    if (tracked != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: PlantixTheme.sageCardDecoration(radius: 14),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.calendar_today_rounded,
                              size: 16,
                              color: PlantixTheme.emerald,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Ngày tuổi ${tracked.ageDays} · ${crop.stageForAgeDays(tracked.ageDays).title}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: PlantixTheme.primaryDark,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Đang trồng ${tracked.plantCount} cây',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: PlantixTheme.textSecondary,
                                      fontFeatures: [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              decoration: BoxDecoration(
                                color: PlantixTheme.surface,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: PlantixTheme.sageBorder,
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    constraints: const BoxConstraints(
                                      minWidth: 32,
                                      minHeight: 32,
                                    ),
                                    padding: EdgeInsets.zero,
                                    onPressed: () => lib.updateTrackedCrop(
                                      cropId: crop.id,
                                      plantCount: (tracked.plantCount - 1)
                                          .clamp(1, 100000),
                                    ),
                                    icon: const Icon(
                                      Icons.remove_rounded,
                                      size: 16,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: Text(
                                      '${tracked.plantCount}',
                                      style: PlantixTheme.tabularValueStyle(
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    constraints: const BoxConstraints(
                                      minWidth: 32,
                                      minHeight: 32,
                                    ),
                                    padding: EdgeInsets.zero,
                                    onPressed: () => lib.updateTrackedCrop(
                                      cropId: crop.id,
                                      plantCount: (tracked.plantCount + 1)
                                          .clamp(1, 100000),
                                    ),
                                    icon: const Icon(
                                      Icons.add_rounded,
                                      size: 16,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 8),

              // Điều kiện canh tác, Cách trồng (sơ đồ), Đồng hành & Luân canh
              CropAgronomySections(crop: crop, library: lib),

              const SizedBox(height: 8),

              // Dải chăm sóc & Công thức NPK theo 4 giai đoạn
              Container(
                width: double.infinity,
                color: PlantixTheme.surface,
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Chăm sóc & Bón phân NPK theo giai đoạn',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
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
                              showCheckmark: false,
                              onSelected: (_) =>
                                  setState(() => _selectedStageIndex = i),
                              selectedColor: PlantixTheme.primary,
                              backgroundColor: PlantixTheme.surfaceSubtle,
                              labelStyle: TextStyle(
                                color: isSelected
                                    ? Colors.white
                                    : PlantixTheme.textSecondary,
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                              side: isSelected
                                  ? BorderSide.none
                                  : const BorderSide(
                                      color: PlantixTheme.inputBorder,
                                    ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                    if (activeStage != null) ...[
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${activeStage.title} · ${activeStage.duration}',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: PlantixTheme.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: PlantixTheme.emeraldTint,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: PlantixTheme.emeraldBorder,
                                width: 1,
                              ),
                            ),
                            child: Text(
                              'NPK ${activeStage.npkRatio}',
                              style: PlantixTheme.pillTextStyle(
                                color: PlantixTheme.emerald,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: PlantixTheme.surfaceSubtle,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: PlantixTheme.border,
                            width: 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Định mức / cây · pH ${activeStage.idealPh.toStringAsFixed(1)} · EC ${activeStage.idealEc.toStringAsFixed(1)}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: PlantixTheme.textSecondary,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(height: 10),
                            IntrinsicHeight(
                              child: Row(
                                children: [
                                  _npkCell(
                                    'Đạm (N)',
                                    '${activeStage.nGramPerPlant} g',
                                    PlantixTheme.primary,
                                  ),
                                  const VerticalDivider(width: 1),
                                  _npkCell(
                                    'Lân (P)',
                                    '${activeStage.pGramPerPlant} g',
                                    PlantixTheme.amber,
                                  ),
                                  const VerticalDivider(width: 1),
                                  _npkCell(
                                    'Kali (K)',
                                    '${activeStage.kGramPerPlant} g',
                                    PlantixTheme.skyBlue,
                                  ),
                                  const VerticalDivider(width: 1),
                                  _npkCell(
                                    'Hữu cơ',
                                    '${activeStage.organicGramPerPlant.toStringAsFixed(0)} g',
                                    PlantixTheme.soilOlive,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      ...activeStage.tips.map(
                        (tip) => Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 2),
                                child: Icon(
                                  Icons.check_circle_rounded,
                                  size: 16,
                                  color: PlantixTheme.emerald,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  tip,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    color: PlantixTheme.textSecondary,
                                    height: 1.45,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (stageFerts.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1),
                        ),
                        const Text(
                          'Phân bón khuyên dùng',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: PlantixTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        for (var i = 0; i < stageFerts.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        stageFerts[i].name,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: PlantixTheme.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${stageFerts[i].brand} · ${stageFerts[i].priceRangeVnd}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: PlantixTheme.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: PlantixTheme.emeraldSurface,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: PlantixTheme.emeraldBorder,
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    stageFerts[i].fertilizerType,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: PlantixTheme.emerald,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 8),

              // Dải Sâu bệnh thường gặp (phẳng, phân tách bằng đường kẻ mảnh)
              Container(
                width: double.infinity,
                color: PlantixTheme.surface,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Sâu bệnh thường gặp (${relatedDiseases.length})',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                              color: PlantixTheme.textPrimary,
                            ),
                          ),
                        ),
                        TextButton.icon(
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
                          icon: const Icon(Icons.biotech_rounded, size: 17),
                          label: const Text('Chẩn đoán'),
                        ),
                      ],
                    ),
                    if (relatedDiseases.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      for (var i = 0; i < relatedDiseases.length; i++) ...[
                        if (i > 0)
                          const Divider(
                            height: 1,
                            indent: 66,
                          ),
                        InkWell(
                          onTap: () => showDiseaseDetailSheet(
                            context,
                            disease: relatedDiseases[i],
                            library: lib,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Row(
                              children: [
                                DiseaseVisualCard(
                                  disease: relatedDiseases[i],
                                  width: 54,
                                  height: 54,
                                  borderRadius: 12,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        relatedDiseases[i].nameVi,
                                        style: const TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          color: PlantixTheme.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        relatedDiseases[i].shortSymptom,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: PlantixTheme.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  color: PlantixTheme.textMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Text(
                  'Nguồn dữ liệu mở: ${crop.sourceRef}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: PlantixTheme.textMuted,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _npkCell(String label, String value, Color color) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 10.5,
                color: PlantixTheme.textSecondary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 3),
            Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metricColumn(String label, String value) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              textAlign: TextAlign.center,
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
                fontWeight: FontWeight.w800,
                color: PlantixTheme.textPrimary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom Sheet chi tiết 1 bệnh hại có Ảnh thực tế sạch + 4 phần chuẩn Plantix + Bookmark.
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
            initialChildSize: 0.82,
            minChildSize: 0.5,
            maxChildSize: 0.94,
            builder: (_, scrollController) {
              return Container(
                decoration: const BoxDecoration(
                  color: PlantixTheme.surface,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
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
                    // Ảnh thực tế bệnh hại hiển thị sạch, không che phủ overlay
                    DiseaseVisualCard(
                      disease: disease,
                      width: double.infinity,
                      height: 185,
                      borderRadius: 18,
                      showLabelOverlay: false,
                    ),
                    const SizedBox(height: 16),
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
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                  color: PlantixTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                disease.eppoCode != null
                                    ? '${disease.scientificName} · EPPO: ${disease.eppoCode}'
                                    : disease.scientificName,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontStyle: FontStyle.italic,
                                  color: PlantixTheme.textMuted,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  _pill(
                                    disease.agentType,
                                    disease.tintColor,
                                    disease.accentColor,
                                  ),
                                  _pill(
                                    'Mức độ: ${disease.severity}',
                                    PlantixTheme.surfaceSubtle,
                                    PlantixTheme.textSecondary,
                                  ),
                                  if (disease.affectedParts.isNotEmpty)
                                    _pill(
                                      'Bộ phận: ${disease.affectedParts.join(', ')}',
                                      PlantixTheme.surfaceSubtle,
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
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Divider(height: 1),
                    ),
                    _editorialSection(
                      title: 'Dấu hiệu nhận biết',
                      icon: Icons.visibility_outlined,
                      color: disease.accentColor,
                      items: disease.symptoms,
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: PlantixTheme.sageCardDecoration(radius: 18),
                      child: _editorialSection(
                        title: 'Xử lý sinh học (Ưu tiên)',
                        icon: Icons.eco_outlined,
                        color: PlantixTheme.primaryDark,
                        items: disease.bioTreatments,
                      ),
                    ),
                    const SizedBox(height: 18),
                    _editorialSection(
                      title: 'Xử lý hóa học (Hoạt chất tham khảo)',
                      icon: Icons.medication_outlined,
                      color: PlantixTheme.skyBlue,
                      items: disease.chemTreatments,
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 18),
                      child: Divider(height: 1),
                    ),
                    _editorialSection(
                      title: 'Cách phòng ngừa',
                      icon: Icons.shield_outlined,
                      color: PlantixTheme.amberText,
                      items: disease.preventions,
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: PlantixTheme.primaryDark,
                          side: const BorderSide(color: PlantixTheme.primary),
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
                        label: const Text('Tính liều lượng pha bình phun'),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Nguồn tham khảo: ${disease.sourceRef}'
                      '${disease.imageAttribution.isNotEmpty ? ' · Ảnh: ${disease.imageAttribution}' : ''}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11.5,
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
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg),
    ),
  );
}

Widget _editorialSection({
  required String title,
  required IconData icon,
  required Color color,
  required List<String> items,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      ...items.map(
        (item) => Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.7),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: PlantixTheme.textPrimary,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}
