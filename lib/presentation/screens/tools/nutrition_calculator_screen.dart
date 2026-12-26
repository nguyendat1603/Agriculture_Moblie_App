import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/datasources/presets/plantix_crop_library.dart';
import '../../../data/models/agri_models.dart';
import '../../../domain/entities/climate_condition.dart';
import '../../../domain/entities/crop_bed.dart';
import '../../../domain/entities/optimization_result.dart';
import '../../state/agri_library_controller.dart';
import '../../state/farm_nutrition_controller.dart';
import '../../widgets/charts/nutrition_2d_chart.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';
import 'fertilizer_substitution_screen.dart';
import 'tank_mix_checker_screen.dart';

/// Công cụ Tính Phân bón NPK (thị trường VN) & Pha tưới pH/EC (Vận tải tối ưu)
/// theo phong cách Soft 3D Clay với stepper ±1 đàn hồi và chỉ số động SmoothMetricText.
class NutritionCalculatorScreen extends StatefulWidget {
  final FarmNutritionController controller;
  final AgriLibraryController? library;

  const NutritionCalculatorScreen({
    super.key,
    required this.controller,
    this.library,
  });

  @override
  State<NutritionCalculatorScreen> createState() =>
      _NutritionCalculatorScreenState();
}

class _NutritionCalculatorScreenState extends State<NutritionCalculatorScreen> {
  int _resultTab = 0; // 0: Phân bón NPK | 1: Pha tưới pH & EC
  bool _showChart = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final result = ctrl.result;
        final selectedTypes = ctrl.beds.map((b) => b.cropType).toSet();
        final isPlantCountWeighted =
            ctrl.weightingMode == WeightingMode.areaAndSensitivity;

        return Scaffold(
          backgroundColor: PlantixTheme.background,
          appBar: AppBar(
            title: const Text('Phân bón NPK & pH/EC'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
            children: [
              // 1. Header Soft 3D Clay với fertilizer_npk_3d.png
              StaggeredFadeSlide(
                index: 0,
                child: Clay3DCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Clay3DIcon(
                        'fertilizer_npk_3d.png',
                        size: 48,
                        fallbackIcon: Icons.science_rounded,
                        fallbackColor: PlantixTheme.primary,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Dinh dưỡng vườn',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.25,
                                color: PlantixTheme.textPrimary,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'NPK · Phân thị trường · Pha pH/EC',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: PlantixTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: PlantixTheme.emeraldTint,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: PlantixTheme.emeraldBorder,
                            width: 1,
                          ),
                        ),
                        child: SmoothMetricText(
                          '${ctrl.totalPlantCount} cây',
                          style: PlantixTheme.tabularValueStyle(
                            fontSize: 12,
                            color: PlantixTheme.emerald,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 2. Chọn cây trồng bằng Tactile3DPillChip
              StaggeredFadeSlide(
                index: 1,
                child: Clay3DCard(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Chọn cây trồng',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: PlantixTheme.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            '${ctrl.beds.length} nhóm',
                            style: PlantixTheme.tabularValueStyle(
                              fontSize: 12,
                              color: PlantixTheme.textMuted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 44,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          clipBehavior: Clip.none,
                          children: (widget.library != null &&
                                  widget.library!.crops.isNotEmpty)
                              ? widget.library!.crops.map((crop) {
                                  final isSelected =
                                      selectedTypes.contains(crop.nameVi);
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: Tactile3DPillChip(
                                      emoji: crop.emoji,
                                      label: crop.nameVi,
                                      selected: isSelected,
                                      compact: true,
                                      onTap: () {
                                        if (!isSelected) {
                                          ctrl.addCropBedFromAgriCrop(
                                            crop: crop,
                                            stage: GrowthStage.vegetative,
                                            plantCount: 10,
                                          );
                                        } else {
                                          final target = ctrl.beds
                                              .where((b) =>
                                                  b.cropType == crop.nameVi)
                                              .toList();
                                          if (target.isNotEmpty &&
                                              ctrl.beds.length > 1) {
                                            ctrl.removeCropBed(target.first.id);
                                          }
                                        }
                                      },
                                    ),
                                  );
                                }).toList()
                              : PlantixCropLibrary.presets.map((preset) {
                                  final isSelected =
                                      selectedTypes.contains(preset.cropType);
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: Tactile3DPillChip(
                                      emoji: preset.icon,
                                      label: preset.cropType,
                                      selected: isSelected,
                                      compact: true,
                                      onTap: () {
                                        if (!isSelected) {
                                          ctrl.addCropBedFromPreset(
                                            preset: preset,
                                            stage: GrowthStage.vegetative,
                                            plantCount: 10,
                                          );
                                        } else {
                                          final target = ctrl.beds
                                              .where((b) =>
                                                  b.cropType == preset.cropType)
                                              .toList();
                                          if (target.isNotEmpty &&
                                              ctrl.beds.length > 1) {
                                            ctrl.removeCropBed(target.first.id);
                                          }
                                        }
                                      },
                                    ),
                                  );
                                }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 3. Danh sách số lượng cây (±1 Tactile3DIconButton) & giai đoạn
              StaggeredFadeSlide(
                index: 2,
                child: Clay3DCard(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Số lượng cây & giai đoạn',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: PlantixTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ...ctrl.beds.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final bed = entry.value;
                        return Column(
                          children: [
                            if (idx > 0) const Divider(height: 1),
                            _PlantCountInputRow(
                              key: ValueKey(bed.id),
                              bed: bed,
                              totalPlantCount: ctrl.totalPlantCount,
                              canDelete: ctrl.beds.length > 1,
                              onCountChanged: (newCount) {
                                ctrl.updateBedTargets(
                                  bedId: bed.id,
                                  plantCount: newCount,
                                );
                                if (ctrl.weightingMode !=
                                    WeightingMode.areaAndSensitivity) {
                                  ctrl.setWeightingMode(
                                      WeightingMode.areaAndSensitivity);
                                }
                              },
                              onStageChanged: (stage) {
                                ctrl.updateBedGrowthStage(bed.id, stage);
                              },
                              onDelete: () => ctrl.removeCropBed(bed.id),
                            ),
                          ],
                        );
                      }),
                      const Divider(height: 1),
                      const SizedBox(height: 10),
                      Tactile3DButton(
                        label: 'Thêm nhóm cây',
                        icon: Icons.add_rounded,
                        variant: TactileButtonVariant.tonal,
                        compact: true,
                        onPressed: () => _showAddGroupSheet(context, ctrl),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 4. Chuyển chế độ kết quả bằng Tactile3DPillChip
              StaggeredFadeSlide(
                index: 3,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Tactile3DPillChip(
                      label: 'Phân bón NPK',
                      icon: Icons.eco_rounded,
                      selected: _resultTab == 0,
                      onTap: () => setState(() => _resultTab = 0),
                    ),
                    Tactile3DPillChip(
                      label: 'Pha tưới pH & EC',
                      icon: Icons.water_drop_rounded,
                      selected: _resultTab == 1,
                      onTap: () => setState(() => _resultTab = 1),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              if (_resultTab == 0)
                _buildNpkAndMarketFertilizerSection(ctrl)
              else
                _buildPhEcSection(result, ctrl, isPlantCountWeighted),

              const SizedBox(height: 14),
              _buildAdvancedNutritionUtilitiesCard(context, ctrl),
            ],
          ),
        );
      },
    );
  }

  ({
    double totalN,
    double totalP,
    double totalK,
    double totalOrganic,
    List<MarketFertilizer> suggestedList,
  }) _computeNpkTotals(FarmNutritionController ctrl) {
    double totalN = 0;
    double totalP = 0;
    double totalK = 0;
    double totalOrganic = 0;
    final recFertIds = <String>{};

    for (final bed in ctrl.beds) {
      final crop = widget.library?.findCropByName(bed.cropType);
      AgriCropStage? st;
      if (crop != null && crop.stages.isNotEmpty) {
        final code = stageCodeOf(bed.growthStage);
        st = crop.stages.firstWhere(
          (s) => s.stageCode == code,
          orElse: () => crop.stages.first,
        );
      }

      final nPer = st?.nGramPerPlant ?? 1.5;
      final pPer = st?.pGramPerPlant ?? 1.0;
      final kPer = st?.kGramPerPlant ?? 1.2;
      final orgPer = st?.organicGramPerPlant ?? 25.0;

      totalN += nPer * bed.plantCount;
      totalP += pPer * bed.plantCount;
      totalK += kPer * bed.plantCount;
      totalOrganic += orgPer * bed.plantCount;
      if (st != null) {
        recFertIds.addAll(st.recommendedFertilizerIds);
      }
    }

    final marketFerts = widget.library != null
        ? widget.library!.fertilizersForIds(recFertIds.toList())
        : const <MarketFertilizer>[];

    return (
      totalN: totalN,
      totalP: totalP,
      totalK: totalK,
      totalOrganic: totalOrganic,
      suggestedList: marketFerts.take(4).toList(),
    );
  }

  Widget _buildAdvancedNutritionUtilitiesCard(
    BuildContext context,
    FarmNutritionController ctrl,
  ) {
    final totals = _computeNpkTotals(ctrl);
    final suggestedIds = totals.suggestedList.map((f) => f.id).toList();
    final lib = widget.library;

    void openTankMix(BuildContext ctx, List<String> itemIds) {
      Navigator.of(ctx).push(
        SmoothPageRoute<void>(
          builder: (_) => TankMixCheckerScreen(
            library: lib,
            initialItemIds: itemIds,
          ),
        ),
      );
    }

    return Clay3DCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.auto_fix_high_rounded,
                size: 18,
                color: PlantixTheme.primary,
              ),
              SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Tiện ích dinh dưỡng nâng cao',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Mang nhanh định mức ${_fmtWeight(totals.totalN)} N · ${_fmtWeight(totals.totalP)} P₂O₅ · ${_fmtWeight(totals.totalK)} K₂O sang công cụ quy đổi hoặc kiểm tra tương kỵ.',
            style: const TextStyle(
              fontSize: 12,
              color: PlantixTheme.textSecondary,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          if (lib != null) ...[
            Tactile3DButton(
              label: 'Quy đổi phân có sẵn',
              icon: Icons.swap_horiz_rounded,
              variant: TactileButtonVariant.tonal,
              compact: true,
              fullWidth: true,
              onPressed: () {
                Navigator.of(context).push(
                  SmoothPageRoute<void>(
                    builder: (routeCtx) => FertilizerSubstitutionScreen(
                      library: lib,
                      initialTargetN: totals.totalN,
                      initialTargetP: totals.totalP,
                      initialTargetK: totals.totalK,
                      onOpenTankMix: (ids) => openTankMix(routeCtx, ids),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
          ],
          Tactile3DButton(
            label: 'Kiểm tra tương kỵ bồn pha',
            icon: Icons.science_rounded,
            variant: TactileButtonVariant.surface,
            compact: true,
            fullWidth: true,
            onPressed: () => openTankMix(context, suggestedIds),
          ),
        ],
      ),
    );
  }

  /// Tính tổng định lượng NPK (N - P2O5 - K2O + Hữu cơ) & gợi ý Phân bón thị trường Việt Nam.
  Widget _buildNpkAndMarketFertilizerSection(FarmNutritionController ctrl) {
    final totals = _computeNpkTotals(ctrl);
    final totalN = totals.totalN;
    final totalP = totals.totalP;
    final totalK = totals.totalK;
    final totalOrganic = totals.totalOrganic;
    final suggestedList = totals.suggestedList;
    final totalPureNpk = totalN + totalP + totalK;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Thẻ Tổng lượng NPK nguyên chất
        Clay3DCard(
          padding: EdgeInsets.zero,
          elevated: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                decoration: const BoxDecoration(
                  gradient: PlantixTheme.heroGradient,
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Định lượng NPK khuyến nghị',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: PlantixTheme.glassPillDecoration(),
                      child: SmoothMetricText(
                        '${ctrl.totalPlantCount} cây',
                        style: PlantixTheme.tabularValueStyle(
                          fontSize: 12,
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _npkTotalBox(
                          'Đạm (N)',
                          '${_fmtWeight(totalN)} N',
                          PlantixTheme.primary,
                          PlantixTheme.primaryTint,
                        ),
                        const SizedBox(width: 8),
                        _npkTotalBox(
                          'Lân (P₂O₅)',
                          '${_fmtWeight(totalP)} P₂O₅',
                          PlantixTheme.amberText,
                          PlantixTheme.amberTint,
                        ),
                        const SizedBox(width: 8),
                        _npkTotalBox(
                          'Kali (K₂O)',
                          '${_fmtWeight(totalK)} K₂O',
                          PlantixTheme.skyBlue,
                          PlantixTheme.skyTint,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: PlantixTheme.soilOliveTint,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: PlantixTheme.soilOlive.withValues(alpha: 0.2),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.compost_rounded,
                            size: 18,
                            color: PlantixTheme.soilOlive,
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'Hữu cơ',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: PlantixTheme.textSecondary,
                            ),
                          ),
                          const Spacer(),
                          SmoothMetricText(
                            '${_fmtWeight(totalOrganic)} hữu cơ',
                            style: PlantixTheme.tabularValueStyle(
                              fontSize: 13.5,
                              color: PlantixTheme.soilOlive,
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
        ),

        if (suggestedList.isNotEmpty) ...[
          const SizedBox(height: 14),
          Clay3DCard(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Phân bón thị trường VN',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                ...suggestedList.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final f = entry.value;
                  final doseText = _estimateProductDose(
                    f,
                    totalN: totalN,
                    totalP: totalP,
                    totalK: totalK,
                    totalOrganic: totalOrganic,
                    totalPureNpk: totalPureNpk,
                    totalPlants: ctrl.totalPlantCount,
                  );
                  return Column(
                    children: [
                      if (idx > 0) const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        f.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w800,
                                          color: PlantixTheme.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${f.brand} · ${f.fertilizerType}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: PlantixTheme.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: PlantixTheme.emeraldTint,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: PlantixTheme.emeraldBorder,
                                      width: 1,
                                    ),
                                  ),
                                  child: SmoothMetricText(
                                    doseText,
                                    style: PlantixTheme.tabularValueStyle(
                                      fontSize: 12,
                                      color: PlantixTheme.emerald,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              f.usageGuide,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: PlantixTheme.textSecondary,
                                height: 1.38,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    f.npkLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: PlantixTheme.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  f.priceRangeVnd,
                                  style: PlantixTheme.tabularValueStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: PlantixTheme.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }),
              ],
            ),
          ),
        ],
      ],
    );
  }

  String _estimateProductDose(
    MarketFertilizer f, {
    required double totalN,
    required double totalP,
    required double totalK,
    required double totalOrganic,
    required double totalPureNpk,
    required int totalPlants,
  }) {
    if (f.fertilizerType == 'Hữu cơ') {
      return 'Bón ${_fmtWeight(totalOrganic)}';
    }
    if (f.fertilizerType == 'Phân bón lá') {
      final liters = (totalPlants * 0.12).clamp(1.0, 200.0);
      final grams = (liters * 1.5).round();
      return 'Pha ${grams}g / ${liters.toStringAsFixed(0)}L';
    }
    if (f.fertilizerType == 'Trung vi lượng') {
      final grams = (totalPlants * 1.2).clamp(5.0, 5000.0);
      return 'Dùng ${_fmtWeight(grams)}';
    }
    final sumPct = (f.nPct + f.pPct + f.kPct).clamp(15.0, 70.0);
    final productGrams =
        (totalPureNpk / (sumPct / 100.0)).clamp(10.0, 500000.0);
    return 'Cần ${_fmtWeight(productGrams)}';
  }

  String _fmtWeight(double grams) {
    if (grams >= 1000) {
      return '${(grams / 1000).toStringAsFixed(2)} kg';
    }
    return '${grams.toStringAsFixed(0)} g';
  }

  Widget _npkTotalBox(String label, String value, Color fg, Color bg) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: fg.withValues(alpha: 0.14),
            width: 1,
          ),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: SmoothMetricText(
                value,
                textAlign: TextAlign.center,
                style: PlantixTheme.tabularValueStyle(
                  fontSize: 15,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhEcSection(
    OptimizationResult result,
    FarmNutritionController ctrl,
    bool isPlantCountWeighted,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Thời điểm tưới bằng Tactile3DPillChip
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Tactile3DPillChip(
              label: 'Sáng mát',
              icon: Icons.wb_twilight_rounded,
              selected: ctrl.selectedBlockIndex == 1,
              compact: true,
              onTap: () {
                ctrl.selectTimeBlock(1);
                ctrl.selectWeatherScenario(WeatherScenario.mild);
              },
            ),
            Tactile3DPillChip(
              label: 'Trưa nắng',
              icon: Icons.wb_sunny_rounded,
              selected: ctrl.selectedBlockIndex == 2,
              compact: true,
              onTap: () {
                ctrl.selectTimeBlock(2);
                ctrl.selectWeatherScenario(WeatherScenario.extremeSunny);
              },
            ),
            Tactile3DPillChip(
              label: 'Chiều dịu',
              icon: Icons.wb_cloudy_rounded,
              selected: ctrl.selectedBlockIndex == 3,
              compact: true,
              onTap: () {
                ctrl.selectTimeBlock(3);
                ctrl.selectWeatherScenario(WeatherScenario.mild);
              },
            ),
          ],
        ),
        const SizedBox(height: 14),

        _buildResultCard(result, ctrl, isPlantCountWeighted),
        const SizedBox(height: 12),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Tactile3DButton(
              label: _showChart ? 'Ẩn biểu đồ' : 'Xem biểu đồ',
              icon: _showChart
                  ? Icons.analytics_rounded
                  : Icons.analytics_outlined,
              variant: TactileButtonVariant.surface,
              compact: true,
              onPressed: () => setState(() => _showChart = !_showChart),
            ),
            if (widget.library != null)
              Tactile3DButton(
                label: 'Lưu công thức',
                icon: Icons.bookmark_add_outlined,
                variant: TactileButtonVariant.tonal,
                compact: true,
                onPressed: () {
                  final timeLabel = ctrl.selectedBlockIndex == 2
                      ? 'Trưa nắng'
                      : ctrl.selectedBlockIndex == 3
                          ? 'Chiều dịu'
                          : 'Sáng mát';
                  final names = ctrl.beds
                      .map((b) => '${b.plantCount} ${b.cropType}')
                      .join(' + ');
                  widget.library!.saveNutritionRecipe(
                    SavedNutritionRecipe(
                      id: 'rec_${DateTime.now().millisecondsSinceEpoch}',
                      title: names,
                      totalPlants: ctrl.totalPlantCount,
                      timeLabel: timeLabel,
                      isMultiCluster: result.isMultiBarycenterActive &&
                          result.clusters.length > 1,
                      ph: result.singleBarycenter.ph,
                      ec: result.singleBarycenter.ec,
                      summary:
                          'pH ${result.singleBarycenter.ph.toStringAsFixed(2)} · EC ${result.singleBarycenter.ec.toStringAsFixed(2)}',
                      createdAt: DateTime.now(),
                    ),
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Đã lưu công thức pH & EC vào mục Cá nhân.'),
                    ),
                  );
                },
              ),
          ],
        ),

        if (_showChart) ...[
          const SizedBox(height: 14),
          Clay3DCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Biểu đồ pH / EC & đối chiếu',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Nutrition2DChart(beds: ctrl.beds, result: result),
                const SizedBox(height: 12),
                ...result.bedEvaluations.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final ev = entry.value;
                  final weightPct =
                      (ev.normalizedWeight * 100).toStringAsFixed(0);
                  return Column(
                    children: [
                      if (idx > 0) const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Text(ev.bed.icon,
                                style: const TextStyle(fontSize: 17)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${ev.bed.cropType} (${ev.bed.plantCount} · $weightPct%)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: PlantixTheme.textPrimary,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'pH ${ev.bed.targetPh.toStringAsFixed(1)} · EC ${ev.bed.targetEc.toStringAsFixed(1)}',
                              style: PlantixTheme.tabularValueStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: PlantixTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildResultCard(
    OptimizationResult result,
    FarmNutritionController ctrl,
    bool isPlantCountWeighted,
  ) {
    final isMulti =
        result.isMultiBarycenterActive && result.clusters.length > 1;

    if (!isMulti) {
      return Clay3DCard(
        elevated: true,
        padding: const EdgeInsets.all(16),
        gradient: PlantixTheme.emeraldHeroGradient,
        borderColor: Colors.white.withValues(alpha: 0.16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: PlantixTheme.glassPillDecoration(),
                  child: const Text(
                    '1 công thức chung',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                const Spacer(),
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () {
                    ctrl.setWeightingMode(
                      isPlantCountWeighted
                          ? WeightingMode.equalWeights
                          : WeightingMode.areaAndSensitivity,
                    );
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: PlantixTheme.glassPillDecoration(),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.balance_rounded,
                            size: 13.5, color: Colors.white),
                        const SizedBox(width: 5),
                        Text(
                          isPlantCountWeighted ? 'Theo số cây' : 'Chia đều',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _heroMetric(
                  label: 'pH tối ưu (x*)',
                  value: result.singleBarycenter.ph.toStringAsFixed(2),
                  unit: 'pH',
                ),
                const SizedBox(width: 10),
                _heroMetric(
                  label: 'EC tối ưu (y*)',
                  value: result.singleBarycenter.ec.toStringAsFixed(2),
                  unit: 'mS/cm',
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '${ctrl.totalPlantCount} cây · ${ctrl.beds.length} nhóm · Bảo vệ rễ nhạy cảm',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.9),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      );
    }

    return Clay3DCard(
      elevated: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: PlantixTheme.amberTint,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: PlantixTheme.amber.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Text(
                  'Chia ${result.clusters.length} nhóm pha',
                  style: PlantixTheme.pillTextStyle(
                    color: PlantixTheme.amberText,
                  ),
                ),
              ),
              const Spacer(),
              Tactile3DPillChip(
                label: isPlantCountWeighted ? 'Theo số cây' : 'Chia đều',
                icon: Icons.balance_rounded,
                compact: true,
                selected: isPlantCountWeighted,
                onTap: () {
                  ctrl.setWeightingMode(
                    isPlantCountWeighted
                        ? WeightingMode.equalWeights
                        : WeightingMode.areaAndSensitivity,
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Chênh lệch nhu cầu cao — pha riêng theo nhóm:',
            style: TextStyle(
              fontSize: 12.5,
              color: PlantixTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          ...result.clusters.asMap().entries.map((entry) {
            final idx = entry.key;
            final cluster = entry.value;
            final names = cluster.beds.map((b) => b.cropType).join(', ');
            final groupPlants =
                cluster.beds.fold<int>(0, (s, b) => s + b.plantCount);
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: PlantixTheme.sageCardDecoration(radius: 15),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Nhóm ${idx + 1} ($groupPlants cây): $names',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: PlantixTheme.textPrimary,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          idx == 0 ? 'Pha loãng bảo vệ rễ' : 'Pha đậm hơn',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: PlantixTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      SmoothMetricText(
                        'pH* ${cluster.phStar.toStringAsFixed(2)}',
                        style: PlantixTheme.tabularValueStyle(
                          fontSize: 13.5,
                          color: PlantixTheme.emerald,
                        ),
                      ),
                      SmoothMetricText(
                        'EC* ${cluster.ecStar.toStringAsFixed(2)}',
                        style: PlantixTheme.tabularValueStyle(
                          fontSize: 12.5,
                          color: PlantixTheme.skyBlue,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _heroMetric({
    required String label,
    required String value,
    required String unit,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        decoration: PlantixTheme.glassPillDecoration(radius: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Colors.white.withValues(alpha: 0.88),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(
                  child: SmoothMetricText(
                    value,
                    style: PlantixTheme.tabularValueStyle(
                      fontSize: 26,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  unit,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showAddGroupSheet(BuildContext context, FarmNutritionController ctrl) {
    final openCrops = widget.library?.crops ?? const <AgriCrop>[];
    AgriCrop? selectedOpenCrop = openCrops.isNotEmpty ? openCrops.first : null;
    CropPresetTemplate selectedPreset = PlantixCropLibrary.presets.first;
    GrowthStage selectedStage = GrowthStage.vegetative;
    final countCtrl = TextEditingController(text: '10');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PlantixTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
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
                    'Thêm nhóm cây mới',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: PlantixTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 120,
                    child: SingleChildScrollView(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: openCrops.isNotEmpty
                            ? openCrops.map((c) {
                                final active = selectedOpenCrop?.id == c.id;
                                return Tactile3DPillChip(
                                  emoji: c.emoji,
                                  label: c.nameVi,
                                  selected: active,
                                  compact: true,
                                  onTap: () => setModalState(
                                      () => selectedOpenCrop = c),
                                );
                              }).toList()
                            : PlantixCropLibrary.presets.map((p) {
                                final active =
                                    p.cropType == selectedPreset.cropType;
                                return Tactile3DPillChip(
                                  emoji: p.icon,
                                  label: p.cropType,
                                  selected: active,
                                  compact: true,
                                  onTap: () =>
                                      setModalState(() => selectedPreset = p),
                                );
                              }).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: countCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                          decoration: InputDecoration(
                            labelText: 'Số lượng',
                            suffixText: 'cây',
                            filled: true,
                            fillColor: PlantixTheme.surfaceSubtle,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                  color: PlantixTheme.inputBorder),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<GrowthStage>(
                          initialValue: selectedStage,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: 'Giai đoạn',
                            filled: true,
                            fillColor: PlantixTheme.surfaceSubtle,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                  color: PlantixTheme.inputBorder),
                            ),
                          ),
                          items: GrowthStage.values
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(
                                    _shortStageLabel(s),
                                    style: const TextStyle(fontSize: 13),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setModalState(() => selectedStage = v);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Tactile3DButton(
                    label: 'Thêm vào danh sách',
                    icon: Icons.add_rounded,
                    fullWidth: true,
                    onPressed: () {
                      final parsed =
                          (int.tryParse(countCtrl.text.trim()) ?? 10)
                              .clamp(1, 100000);
                      if (selectedOpenCrop != null) {
                        ctrl.addCropBedFromAgriCrop(
                          crop: selectedOpenCrop!,
                          stage: selectedStage,
                          plantCount: parsed,
                        );
                      } else {
                        ctrl.addCropBedFromPreset(
                          preset: selectedPreset,
                          stage: selectedStage,
                          plantCount: parsed,
                        );
                      }
                      Navigator.of(ctx).pop();
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// Dòng nhập số lượng cây (±1 Tactile3DIconButton hoặc gõ số trực tiếp) & giai đoạn.
class _PlantCountInputRow extends StatefulWidget {
  final CropBed bed;
  final int totalPlantCount;
  final bool canDelete;
  final ValueChanged<int> onCountChanged;
  final ValueChanged<GrowthStage> onStageChanged;
  final VoidCallback onDelete;

  const _PlantCountInputRow({
    super.key,
    required this.bed,
    required this.totalPlantCount,
    required this.canDelete,
    required this.onCountChanged,
    required this.onStageChanged,
    required this.onDelete,
  });

  @override
  State<_PlantCountInputRow> createState() => _PlantCountInputRowState();
}

class _PlantCountInputRowState extends State<_PlantCountInputRow> {
  late final TextEditingController _countCtrl;

  @override
  void initState() {
    super.initState();
    _countCtrl = TextEditingController(
      text: widget.bed.plantCount.toString(),
    );
  }

  @override
  void didUpdateWidget(covariant _PlantCountInputRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    final currentParsed = int.tryParse(_countCtrl.text.trim());
    if (currentParsed != widget.bed.plantCount) {
      _countCtrl.text = widget.bed.plantCount.toString();
    }
  }

  @override
  void dispose() {
    _countCtrl.dispose();
    super.dispose();
  }

  void _stepCount(int delta) {
    final next = (widget.bed.plantCount + delta).clamp(1, 100000);
    _countCtrl.text = next.toString();
    widget.onCountChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final bed = widget.bed;
    final pct = widget.totalPlantCount > 0
        ? (bed.plantCount / widget.totalPlantCount * 100).round()
        : 0;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Column(
        children: [
          Row(
            children: [
              Text(bed.icon, style: const TextStyle(fontSize: 21)),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bed.cropType,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    Text(
                      '$pct% · pH ${bed.targetPh.toStringAsFixed(1)} · EC ${bed.targetEc.toStringAsFixed(1)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: PlantixTheme.textMuted,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.canDelete)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Xóa nhóm cây',
                  onPressed: widget.onDelete,
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: PlantixTheme.textMuted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              // Stepper ±1 đàn hồi bằng Tactile3DIconButton
              Tactile3DIconButton(
                icon: Icons.remove_rounded,
                size: 34,
                iconSize: 17,
                lipHeight: 2.5,
                variant: TactileButtonVariant.surface,
                tooltip: 'Giảm 1 cây',
                onPressed: () => _stepCount(-1),
              ),
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(
                  color: PlantixTheme.surfaceSubtle,
                  borderRadius: BorderRadius.circular(11),
                  border:
                      Border.all(color: PlantixTheme.inputBorder, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 48,
                      child: TextField(
                        controller: _countCtrl,
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: PlantixTheme.textPrimary,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                        decoration: const InputDecoration(
                          isDense: true,
                          filled: false,
                          contentPadding: EdgeInsets.symmetric(vertical: 6),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                        onChanged: (v) {
                          final parsed = int.tryParse(v.trim());
                          if (parsed != null && parsed >= 1) {
                            widget.onCountChanged(parsed.clamp(1, 100000));
                          }
                        },
                      ),
                    ),
                    const Text(
                      'cây',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: PlantixTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              Tactile3DIconButton(
                icon: Icons.add_rounded,
                size: 34,
                iconSize: 17,
                lipHeight: 2.5,
                variant: TactileButtonVariant.tonal,
                tooltip: 'Thêm 1 cây',
                onPressed: () => _stepCount(1),
              ),
              const SizedBox(width: 8),
              // Chọn giai đoạn sinh trưởng gọn
              Expanded(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: PlantixTheme.surfaceSubtle,
                    borderRadius: BorderRadius.circular(12),
                    border:
                        Border.all(color: PlantixTheme.inputBorder, width: 1),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<GrowthStage>(
                      value: bed.growthStage,
                      isExpanded: true,
                      isDense: true,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: PlantixTheme.textPrimary,
                      ),
                      items: GrowthStage.values
                          .map(
                            (s) => DropdownMenuItem(
                              value: s,
                              child: Text(
                                _shortStageLabel(s),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (stage) {
                        if (stage != null) {
                          widget.onStageChanged(stage);
                        }
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _shortStageLabel(GrowthStage stage) {
  switch (stage) {
    case GrowthStage.seedling:
      return 'Cây con';
    case GrowthStage.vegetative:
      return 'Sinh trưởng';
    case GrowthStage.flowering:
      return 'Ra hoa';
    case GrowthStage.fruiting:
      return 'Nuôi quả';
  }
}
