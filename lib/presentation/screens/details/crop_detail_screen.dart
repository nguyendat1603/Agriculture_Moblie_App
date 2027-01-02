import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../../widgets/crop_agronomy_sections.dart';
import '../../widgets/crop_real_photo_gallery.dart';
import '../../widgets/disease_visual_banner.dart';
import '../../widgets/expandable_text.dart';
import '../../widgets/scientific_source_badge.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';
import '../tools/dosage_sprayer_calculator_screen.dart';
import '../tools/symptom_checker_screen.dart';

/// Màn hình chi tiết 1 loại cây trồng (Soft 3D Clay):
/// Chỉ số pH/EC/Chu kỳ, Điều kiện canh tác, Sơ đồ khoảng cách,
/// Đồng hành/Luân canh, 4 giai đoạn NPK + phân bón VN và Sâu bệnh thường gặp.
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
  static const List<String> _turntableStageLabels = <String>[
    'Cây con',
    'Sinh trưởng',
    'Ra hoa',
    'Thu hoạch',
  ];

  int _selectedStageIndex = 3;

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
      if (idx >= 0) {
        _selectedStageIndex = idx;
      }
    } else if (widget.crop.stages.isNotEmpty) {
      // Mặc định hiển thị cây trưởng thành đầy đặn khớp mượt với Hero từ Thư viện 3D
      _selectedStageIndex = widget.crop.stages.length - 1;
    }
  }

  void _selectStage(int index) {
    final maxIdx =
        widget.crop.stages.isNotEmpty ? widget.crop.stages.length - 1 : 3;
    final next = index.clamp(0, maxIdx);
    if (_selectedStageIndex == next) return;
    setState(() => _selectedStageIndex = next);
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
        final maxStageIdx = crop.stages.isNotEmpty ? crop.stages.length - 1 : 3;
        final clampedStageIndex = _selectedStageIndex.clamp(0, maxStageIdx);
        final activeStage =
            crop.stages.isNotEmpty ? crop.stages[clampedStageIndex] : null;
        final activeStageShortLabel = _turntableStageLabels[
            clampedStageIndex.clamp(0, _turntableStageLabels.length - 1)];
        final relatedDiseases = lib.diseasesForCrop(crop.id);
        final stageFerts = activeStage != null
            ? lib.fertilizersForIds(activeStage.recommendedFertilizerIds)
            : const <MarketFertilizer>[];

        return Scaffold(
          backgroundColor: PlantixTheme.background,
          appBar: AppBar(
            title: PressToExpandText(
              crop.nameVi,
              maxLines: 1,
              expandOnTap: true,
              sheetTitle: 'Tên cây trồng',
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: Tactile3DIconButton(
                    tooltip: isTracked ? 'Đang theo dõi' : 'Lưu cây',
                    size: 38,
                    iconSize: 19,
                    lipHeight: 2.5,
                    isActive: isTracked,
                    icon: isTracked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    onPressed: () => lib.toggleTrackCrop(crop.id),
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
            children: [
              // 1. Hero Card + Interactive 3D Single-Crop Turntable + Chu kỳ / pH / EC
              Clay3DCard(
                elevated: true,
                borderRadius: PlantixTheme.radiusCard,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Hero(
                      tag: 'crop-3d-${crop.id}',
                      child: Material(
                        type: MaterialType.transparency,
                        child: CropRealPhotoGallery(
                          crop: crop,
                          stageIndex: clampedStageIndex,
                          stageLabels: _turntableStageLabels,
                          height: 172,
                          borderRadius: PlantixTheme.radiusControl,
                          onStageChanged: _selectStage,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              PressToExpandText(
                                crop.nameVi,
                                maxLines: 1,
                                expandOnTap: true,
                                sheetTitle: 'Tên cây trồng',
                                style: const TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                  color: PlantixTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  PressToExpandText(
                                    '${crop.scientificName} · ${crop.category}',
                                    maxLines: 1,
                                    expandOnTap: true,
                                    sheetTitle: 'Tên khoa học & Nhóm cây',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontStyle: FontStyle.italic,
                                      fontWeight: FontWeight.w500,
                                      color: PlantixTheme.textMuted,
                                    ),
                                  ),
                                  ScientificSourceBadge(source: crop.sourceRef),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        LiquidGlassSurface.badge(
                          borderRadius: PlantixTheme.radiusBadge,
                          animate: false,
                          showWaves: false,
                          tone: LiquidGlassTone.light,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.eco_rounded,
                                size: 13.5,
                                color: PlantixTheme.primary,
                              ),
                              const SizedBox(width: 4),
                              PressToExpandText(
                                activeStageShortLabel,
                                maxLines: 1,
                                expandOnTap: true,
                                sheetTitle: 'Giai đoạn hiển thị',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: PlantixTheme.primaryDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    PressToExpandText(
                      crop.shortSummary,
                      maxLines: 3,
                      expandOnTap: true,
                      sheetTitle: 'Mô tả cây trồng',
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: PlantixTheme.textSecondary,
                        height: 1.44,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 11,
                        horizontal: 6,
                      ),
                      decoration: BoxDecoration(
                        color: PlantixTheme.surfaceSubtle,
                        borderRadius: BorderRadius.circular(
                          PlantixTheme.radiusControl,
                        ),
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
                            _metricColumn('pH', crop.phRange),
                            const VerticalDivider(width: 1),
                            _metricColumn('EC', crop.ecRange),
                          ],
                        ),
                      ),
                    ),

                    // Nếu đang theo dõi: tuổi cây + ống nước tiến độ mùa vụ + chỉnh nhanh ±1 cây
                    if (tracked != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(13),
                        decoration: PlantixTheme.sageCardDecoration(
                          radius: PlantixTheme.radiusControl,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.calendar_today_rounded,
                                  size: 16,
                                  color: PlantixTheme.emerald,
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      PressToExpandText(
                                        'Ngày ${tracked.ageDays} · ${crop.stageForAgeDays(tracked.ageDays).title}',
                                        maxLines: 1,
                                        expandOnTap: true,
                                        sheetTitle: 'Giai đoạn theo dõi',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: PlantixTheme.primaryDark,
                                        ),
                                      ),
                                      const SizedBox(height: 1),
                                      SmoothMetricText(
                                        '${tracked.plantCount} cây đang trồng',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: PlantixTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Tactile3DIconButton(
                                      tooltip: 'Giảm 1 cây',
                                      circular: true,
                                      size: 32,
                                      iconSize: 16,
                                      lipHeight: 2.5,
                                      icon: Icons.remove_rounded,
                                      onPressed: () => lib.updateTrackedCrop(
                                        cropId: crop.id,
                                        plantCount: (tracked.plantCount - 1)
                                            .clamp(1, 100000),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      child: SmoothMetricText(
                                        '${tracked.plantCount}',
                                        textAlign: TextAlign.center,
                                        style: PlantixTheme.tabularValueStyle(
                                          fontSize: 13.5,
                                          color: PlantixTheme.primaryDark,
                                        ),
                                      ),
                                    ),
                                    Tactile3DIconButton(
                                      tooltip: 'Tăng 1 cây',
                                      circular: true,
                                      size: 32,
                                      iconSize: 16,
                                      lipHeight: 2.5,
                                      variant: TactileButtonVariant.primary,
                                      icon: Icons.add_rounded,
                                      onPressed: () => lib.updateTrackedCrop(
                                        cropId: crop.id,
                                        plantCount: (tracked.plantCount + 1)
                                            .clamp(1, 100000),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 11),
                            Builder(
                              builder: (_) {
                                final maxDays =
                                    math.max(1, crop.cycleDaysMax);
                                final totalWeeks =
                                    math.max(1, (maxDays / 7).ceil());
                                final currentWeek =
                                    (((tracked.ageDays - 1) ~/ 7) + 1)
                                        .clamp(1, totalWeeks);
                                final ageProgress =
                                    (tracked.ageDays / maxDays)
                                        .clamp(0.05, 1.0);
                                final pct = (ageProgress * 100).round();
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    _waterTubeHeader(
                                      leading:
                                          'Tuần $currentWeek / $totalWeeks',
                                      trailing:
                                          '${tracked.ageDays}/$maxDays ngày',
                                      percent: pct,
                                    ),
                                    const SizedBox(height: 6),
                                    LiquidGlassProgressBar(
                                      progress: ageProgress,
                                      height: 18,
                                      showPercentage: false,
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // 2. Tiến trình các tuần, Điều kiện canh tác, Khoảng cách trồng, Đồng hành & Luân canh
              CropAgronomySections(
                crop: crop,
                library: lib,
                currentAgeDays: tracked?.ageDays,
              ),

              const SizedBox(height: 12),

              // 3. Chăm sóc & NPK theo 4 giai đoạn
              Clay3DCard(
                borderRadius: PlantixTheme.radiusCard,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Bón phân NPK theo giai đoạn',
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        itemCount: crop.stages.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final stage = crop.stages[i];
                          return GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onLongPress: () =>
                                PressToExpandText.showFullTextSheet(
                              context,
                              text: stage.title,
                              title: 'Giai đoạn sinh trưởng',
                            ),
                            child: Tactile3DPillChip(
                              label: stage.title,
                              selected: i == clampedStageIndex,
                              compact: true,
                              onTap: () => _selectStage(i),
                            ),
                          );
                        },
                      ),
                    ),
                    if (crop.stages.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Builder(
                        builder: (_) {
                          final stageProgress = ((clampedStageIndex + 1) /
                                  crop.stages.length)
                              .clamp(0.1, 1.0);
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _waterTubeHeader(
                                leading: 'Tiến độ giai đoạn',
                                trailing: activeStage?.duration,
                                percent: (stageProgress * 100).round(),
                              ),
                              const SizedBox(height: 6),
                              LiquidGlassProgressBar(
                                progress: stageProgress,
                                height: 18,
                                showPercentage: false,
                                labels: crop.stages
                                    .map((s) => s.title.split('/').first.trim())
                                    .toList(growable: false),
                                currentStep: clampedStageIndex,
                                totalSteps: crop.stages.length,
                                onStepTap: _selectStage,
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                    if (activeStage != null) ...[
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: PressToExpandText(
                              '${activeStage.title} · ${activeStage.duration}',
                              maxLines: 1,
                              expandOnTap: true,
                              sheetTitle: 'Giai đoạn & Thời gian',
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: PlantixTheme.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          LiquidGlassSurface.badge(
                            borderRadius: PlantixTheme.radiusBadge,
                            animate: false,
                            showWaves: false,
                            tone: LiquidGlassTone.light,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            child: SmoothMetricText(
                              'NPK ${activeStage.npkRatio}',
                              style: PlantixTheme.pillTextStyle(
                                color: PlantixTheme.primaryDark,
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
                          borderRadius: BorderRadius.circular(
                            PlantixTheme.radiusControl,
                          ),
                          border: Border.all(
                            color: PlantixTheme.border,
                            width: 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SmoothMetricText(
                              'Định mức / cây · pH ${activeStage.idealPh.toStringAsFixed(1)} · EC ${activeStage.idealEc.toStringAsFixed(1)}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: PlantixTheme.textSecondary,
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
                          padding: const EdgeInsets.only(bottom: 8),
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
                                child: PressToExpandText(
                                  tip,
                                  maxLines: null,
                                  overflow: TextOverflow.visible,
                                  expandOnTap: true,
                                  sheetTitle: 'Hướng dẫn chăm sóc giai đoạn',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    color: PlantixTheme.textSecondary,
                                    height: 1.42,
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
                            fontWeight: FontWeight.w800,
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
                                      PressToExpandText(
                                        stageFerts[i].name,
                                        maxLines: 1,
                                        expandOnTap: true,
                                        sheetTitle: 'Phân bón khuyên dùng',
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: PlantixTheme.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      PressToExpandText(
                                        '${stageFerts[i].brand} · ${stageFerts[i].priceRangeVnd}',
                                        maxLines: 1,
                                        expandOnTap: true,
                                        sheetTitle: 'Thương hiệu & Giá tham khảo',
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
                                    borderRadius: BorderRadius.circular(
                                      PlantixTheme.radiusBadge,
                                    ),
                                    border: Border.all(
                                      color: PlantixTheme.emeraldBorder,
                                      width: 1,
                                    ),
                                  ),
                                  child: PressToExpandText(
                                    stageFerts[i].fertilizerType,
                                    maxLines: 1,
                                    expandOnTap: true,
                                    sheetTitle: 'Loại phân bón',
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

              const SizedBox(height: 12),

              // 4. Sâu bệnh thường gặp
              Clay3DCard(
                borderRadius: PlantixTheme.radiusCard,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: PressToExpandText(
                            'Sâu bệnh (${relatedDiseases.length})',
                            maxLines: 1,
                            expandOnTap: true,
                            sheetTitle: 'Sâu bệnh thường gặp',
                            style: const TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                              color: PlantixTheme.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Tactile3DButton(
                          label: 'Chẩn đoán',
                          icon: Icons.biotech_rounded,
                          variant: TactileButtonVariant.tonal,
                          compact: true,
                          onPressed: () {
                            Navigator.of(context).push(
                              SmoothPageRoute<void>(
                                builder: (_) => SymptomCheckerScreen(
                                  library: lib,
                                  initialCropId: crop.id,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    if (relatedDiseases.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Material(
                        color: Colors.transparent,
                        child: Column(
                          children: [
                            for (var i = 0; i < relatedDiseases.length; i++) ...[
                              if (i > 0)
                                const Divider(height: 1, indent: 64),
                              InkWell(
                                borderRadius: BorderRadius.circular(
                                  PlantixTheme.radiusControl,
                                ),
                                onTap: () => showDiseaseDetailSheet(
                                  context,
                                  disease: relatedDiseases[i],
                                  library: lib,
                                ),
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 10),
                                  child: Row(
                                    children: [
                                      DiseaseVisualCard(
                                        disease: relatedDiseases[i],
                                        width: 52,
                                        height: 52,
                                        borderRadius:
                                            PlantixTheme.radiusControl,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            PressToExpandText(
                                              relatedDiseases[i].nameVi,
                                              maxLines: 1,
                                              sheetTitle: 'Tên bệnh hại',
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                                color:
                                                    PlantixTheme.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            PressToExpandText(
                                              relatedDiseases[i].shortSymptom,
                                              maxLines: 1,
                                              sheetTitle: 'Triệu chứng bệnh',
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
                                        size: 19,
                                        color: PlantixTheme.textMuted,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
                child: PressToExpandText(
                  crop.photoAttribution.isNotEmpty
                      ? 'Nguồn mở: ${crop.sourceRef} · Ảnh: ${crop.photoAttribution}'
                      : 'Nguồn mở: ${crop.sourceRef}',
                  maxLines: 2,
                  expandOnTap: true,
                  textAlign: TextAlign.center,
                  sheetTitle: 'Nguồn tham khảo & Bản quyền ảnh',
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

  Widget _waterTubeHeader({
    required String leading,
    String? trailing,
    required int percent,
  }) {
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          PressToExpandText(
            leading,
            maxLines: 1,
            expandOnTap: true,
            sheetTitle: 'Tiến độ',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: PlantixTheme.primaryDark,
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (trailing != null && trailing.isNotEmpty) ...[
                PressToExpandText(
                  trailing,
                  maxLines: 1,
                  expandOnTap: true,
                  sheetTitle: 'Thời gian giai đoạn',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: PlantixTheme.textSecondary,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: PlantixTheme.liquidOceanFoam,
                  borderRadius: BorderRadius.circular(
                    PlantixTheme.radiusBadge,
                  ),
                  border: Border.all(
                    color: PlantixTheme.liquidOceanBorder,
                    width: 1,
                  ),
                ),
                child: SmoothMetricText(
                  '$percent%',
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.liquidOceanInk,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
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
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: PlantixTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 3),
            SmoothMetricText(
              value,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: color,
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
                fontWeight: FontWeight.w600,
                color: PlantixTheme.textMuted,
              ),
            ),
            const SizedBox(height: 3),
            SmoothMetricText(
              value,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: PlantixTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom Sheet chi tiết 1 bệnh hại có Ảnh thực tế sạch + 4 phần chuẩn Plantix + Bookmark 3D.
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
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(PlantixTheme.radiusSheet),
                  ),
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
                          color: PlantixTheme.inputBorder,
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
                      borderRadius: PlantixTheme.radiusControl,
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
                              PressToExpandText(
                                disease.nameVi,
                                maxLines: null,
                                overflow: TextOverflow.visible,
                                expandOnTap: true,
                                sheetTitle: 'Tên bệnh hại',
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                  color: PlantixTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              PressToExpandText(
                                disease.eppoCode != null
                                    ? '${disease.scientificName} · EPPO: ${disease.eppoCode}'
                                    : disease.scientificName,
                                maxLines: null,
                                overflow: TextOverflow.visible,
                                expandOnTap: true,
                                sheetTitle: 'Tên khoa học & Mã EPPO',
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
                                      disease.affectedParts.join(', '),
                                      PlantixTheme.surfaceSubtle,
                                      PlantixTheme.textSecondary,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Tactile3DIconButton(
                          tooltip: bookmarked ? 'Bỏ lưu' : 'Lưu bệnh',
                          size: 38,
                          iconSize: 19,
                          lipHeight: 2.5,
                          isActive: bookmarked,
                          icon: bookmarked
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          onPressed: () =>
                              library.toggleBookmarkDisease(disease.id),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Divider(height: 1),
                    ),
                    _editorialSection(
                      title: 'Dấu hiệu nhận biết',
                      icon: Icons.visibility_outlined,
                      color: disease.accentColor,
                      items: disease.symptoms,
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(15),
                      decoration: PlantixTheme.sageCardDecoration(
                        radius: PlantixTheme.radiusControl,
                      ),
                      child: _editorialSection(
                        title: 'Xử lý sinh học (Ưu tiên)',
                        icon: Icons.eco_outlined,
                        color: PlantixTheme.primaryDark,
                        items: disease.bioTreatments,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _editorialSection(
                      title: 'Xử lý hóa học (Tham khảo)',
                      icon: Icons.medication_outlined,
                      color: PlantixTheme.skyBlue,
                      items: disease.chemTreatments,
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Divider(height: 1),
                    ),
                    _editorialSection(
                      title: 'Phòng ngừa',
                      icon: Icons.shield_outlined,
                      color: PlantixTheme.amberText,
                      items: disease.preventions,
                    ),
                    const SizedBox(height: 20),
                    Tactile3DButton(
                      label: 'Tính liều lượng pha bình phun',
                      icon: Icons.opacity_outlined,
                      variant: TactileButtonVariant.primary,
                      fullWidth: true,
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        Navigator.of(context).push(
                          SmoothPageRoute<void>(
                            builder: (_) => DosageSprayerCalculatorScreen(
                              library: library,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    PressToExpandText(
                      'Nguồn: ${disease.sourceRef}'
                      '${disease.imageAttribution.isNotEmpty ? ' · Ảnh: ${disease.imageAttribution}' : ''}',
                      maxLines: 2,
                      expandOnTap: true,
                      textAlign: TextAlign.center,
                      sheetTitle: 'Nguồn tham khảo & Bản quyền ảnh',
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
      borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
    ),
    child: PressToExpandText(
      text,
      maxLines: null,
      overflow: TextOverflow.visible,
      expandOnTap: true,
      sheetTitle: 'Chi tiết bệnh hại',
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
                    height: 1.44,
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
