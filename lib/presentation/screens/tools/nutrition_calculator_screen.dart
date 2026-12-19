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

/// Công cụ Tính Phân bón NPK (chuẩn Plantix + gợi ý phân bón thị trường Việt Nam)
/// kết hợp Công thức pha tưới chung pH & EC (Vận tải tối ưu) theo đúng số lượng cây (±1 hoặc gõ trực tiếp).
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
  int _resultTab = 0; // 0: Phân bón NPK & Thị trường VN | 1: Pha tưới pH & EC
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
            title: const Text('Tính phân bón NPK & pH/EC'),
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 36),
            children: [
              // 1. Chọn loại cây trồng trên nền trắng phẳng edge-to-edge
              Container(
                color: PlantixTheme.surface,
                padding: const EdgeInsets.fromLTRB(16, 12, 0, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Chọn loại cây trồng',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 40,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.only(right: 16),
                        children: (widget.library != null &&
                                widget.library!.crops.isNotEmpty)
                            ? widget.library!.crops.map((crop) {
                                final isSelected =
                                    selectedTypes.contains(crop.nameVi);
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: FilterChip(
                                    avatar: Text(crop.emoji,
                                        style: const TextStyle(fontSize: 15)),
                                    label: Text(crop.nameVi),
                                    selected: isSelected,
                                    showCheckmark: false,
                                    selectedColor: PlantixTheme.emerald,
                                    backgroundColor: PlantixTheme.surfaceSubtle,
                                    side: isSelected
                                        ? BorderSide.none
                                        : const BorderSide(
                                            color: PlantixTheme.inputBorder,
                                          ),
                                    labelStyle: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: isSelected
                                          ? Colors.white
                                          : PlantixTheme.textSecondary,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    onSelected: (checked) {
                                      if (checked) {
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
                                  child: FilterChip(
                                    avatar: Text(preset.icon,
                                        style: const TextStyle(fontSize: 15)),
                                    label: Text(preset.cropType),
                                    selected: isSelected,
                                    showCheckmark: false,
                                    selectedColor: PlantixTheme.emerald,
                                    backgroundColor: PlantixTheme.surfaceSubtle,
                                    side: isSelected
                                        ? BorderSide.none
                                        : const BorderSide(
                                            color: PlantixTheme.inputBorder,
                                          ),
                                    labelStyle: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: isSelected
                                          ? Colors.white
                                          : PlantixTheme.textSecondary,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    onSelected: (checked) {
                                      if (checked) {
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
              const Divider(height: 1),

              // 2. Danh sách số lượng cây & giai đoạn phẳng edge-to-edge
              Container(
                color: PlantixTheme.surface,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Expanded(
                            child: Text(
                              'Số lượng cây & giai đoạn',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: PlantixTheme.textPrimary,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: PlantixTheme.emeraldTint,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: PlantixTheme.emeraldBorder,
                                width: 1,
                              ),
                            ),
                            child: Text(
                              'Tổng: ${ctrl.totalPlantCount} cây',
                              style: PlantixTheme.tabularValueStyle(
                                fontSize: 12,
                                color: PlantixTheme.emerald,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ...ctrl.beds.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final bed = entry.value;
                      return Column(
                        children: [
                          if (idx > 0)
                            const Divider(
                                height: 1, indent: 16, endIndent: 16),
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
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => _showAddGroupSheet(context, ctrl),
                          icon: const Icon(Icons.add_circle_outline_rounded,
                              size: 18),
                          label: const Text('Thêm nhóm cây'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              // 3. Bộ chuyển 2 chế độ kết quả chuẩn Material 3 SegmentedButton
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment<int>(
                        value: 0,
                        label: Text(
                          'Phân bón NPK (Plantix)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ButtonSegment<int>(
                        value: 1,
                        label: Text(
                          'Pha tưới pH & EC',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    selected: {_resultTab},
                    onSelectionChanged: (selection) {
                      if (selection.isNotEmpty) {
                        setState(() => _resultTab = selection.first);
                      }
                    },
                  ),
                ),
              ),

              if (_resultTab == 0)
                _buildNpkAndMarketFertilizerSection(ctrl)
              else
                _buildPhEcSection(result, ctrl, isPlantCountWeighted),
            ],
          ),
        );
      },
    );
  }

  /// Tính tổng định lượng NPK (N - P2O5 - K2O + Hữu cơ) & gợi ý Phân bón thị trường Việt Nam.
  Widget _buildNpkAndMarketFertilizerSection(FarmNutritionController ctrl) {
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

    final suggestedList = marketFerts.take(4).toList();
    final totalPureNpk = totalN + totalP + totalK;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Thẻ Tổng lượng dinh dưỡng NPK nguyên chất cần bón
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: PlantixTheme.cardDecoration(radius: 18, elevated: false),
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
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Công thức NPK khuyến nghị',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: PlantixTheme.glassPillDecoration(),
                        child: Text(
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
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _npkTotalBox('Đạm (N)', _fmtWeight(totalN),
                              PlantixTheme.primary, PlantixTheme.primaryTint),
                          const SizedBox(width: 8),
                          _npkTotalBox('Lân (P₂O₅)', _fmtWeight(totalP),
                              PlantixTheme.amberText, PlantixTheme.amberTint),
                          const SizedBox(width: 8),
                          _npkTotalBox('Kali (K₂O)', _fmtWeight(totalK),
                              PlantixTheme.skyBlue, PlantixTheme.skyTint),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(Icons.compost_rounded,
                              size: 18, color: PlantixTheme.soilOlive),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Hữu cơ bổ sung: ${_fmtWeight(totalOrganic)} (bón đều quanh gốc)',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: PlantixTheme.textPrimary,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        if (suggestedList.isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            color: PlantixTheme.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(height: 1),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Text(
                    'Gợi ý phân bón thị trường Việt Nam',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: PlantixTheme.textPrimary,
                    ),
                  ),
                ),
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
                      if (idx > 0)
                        const Divider(height: 1, indent: 16, endIndent: 16),
                      Padding(
                        padding: const EdgeInsets.all(16),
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
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: PlantixTheme.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${f.brand} · ${f.fertilizerType}',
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
                                      horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: PlantixTheme.emeraldTint,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: PlantixTheme.emeraldBorder,
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    doseText,
                                    style: PlantixTheme.tabularValueStyle(
                                      fontSize: 12,
                                      color: PlantixTheme.emerald,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              f.usageGuide,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: PlantixTheme.textSecondary,
                                height: 1.42,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    'Thành phần: ${f.npkLabel}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: PlantixTheme.primary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Giá TK: ${f.priceRangeVnd}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: PlantixTheme.textMuted,
                                    fontFeatures: [
                                      FontFeature.tabularFigures()
                                    ],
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
                const Divider(height: 1),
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
    // NPK Bón gốc: quy đổi từ tổng % N+P+K thực tế của sản phẩm
    final sumPct = (f.nPct + f.pPct + f.kPct).clamp(15.0, 70.0);
    final productGrams = (totalPureNpk / (sumPct / 100.0)).clamp(10.0, 500000.0);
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
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: fg,
                fontFeatures: const [FontFeature.tabularFigures()],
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Thời điểm tưới & thời tiết',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: PlantixTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: PlantixTheme.surfaceMuted,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: PlantixTheme.border, width: 1),
                ),
                child: Row(
                  children: [
                    _timeOption(
                      label: 'Sáng mát',
                      icon: Icons.wb_twilight_rounded,
                      selected: ctrl.selectedBlockIndex == 1,
                      onTap: () {
                        ctrl.selectTimeBlock(1);
                        ctrl.selectWeatherScenario(WeatherScenario.mild);
                      },
                    ),
                    _timeOption(
                      label: 'Trưa nắng',
                      icon: Icons.wb_sunny_rounded,
                      selected: ctrl.selectedBlockIndex == 2,
                      onTap: () {
                        ctrl.selectTimeBlock(2);
                        ctrl.selectWeatherScenario(
                            WeatherScenario.extremeSunny);
                      },
                    ),
                    _timeOption(
                      label: 'Chiều dịu',
                      icon: Icons.wb_cloudy_rounded,
                      selected: ctrl.selectedBlockIndex == 3,
                      onTap: () {
                        ctrl.selectTimeBlock(3);
                        ctrl.selectWeatherScenario(WeatherScenario.mild);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _buildResultCard(result, ctrl, isPlantCountWeighted),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  TextButton.icon(
                    onPressed: () => setState(() => _showChart = !_showChart),
                    icon: Icon(
                      _showChart
                          ? Icons.analytics_rounded
                          : Icons.analytics_outlined,
                      size: 18,
                    ),
                    label: Text(_showChart ? 'Ẩn biểu đồ' : 'Xem biểu đồ'),
                  ),
                  if (widget.library != null)
                    TextButton.icon(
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
                            content:
                                Text('Đã lưu công thức pH & EC vào mục Cá nhân.'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                      label: const Text('Lưu công thức này'),
                    ),
                ],
              ),
            ],
          ),
        ),
        if (_showChart) ...[
          const SizedBox(height: 8),
          Container(
            color: PlantixTheme.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Biểu đồ & đối chiếu từng loại cây',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: PlantixTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Nutrition2DChart(beds: ctrl.beds, result: result),
                      const SizedBox(height: 14),
                      ...result.bedEvaluations.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final ev = entry.value;
                        final weightPct =
                            (ev.normalizedWeight * 100).toStringAsFixed(0);
                        return Column(
                          children: [
                            if (idx > 0) const Divider(height: 1),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              child: Row(
                                children: [
                                  Text(ev.bed.icon,
                                      style: const TextStyle(fontSize: 18)),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      '${ev.bed.cropType} (${ev.bed.plantCount} cây · $weightPct%)',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: PlantixTheme.textPrimary,
                                        fontFeatures: [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                  ),
                                  Text(
                                    'pH ${ev.bed.targetPh.toStringAsFixed(1)} · EC ${ev.bed.targetEc.toStringAsFixed(1)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: PlantixTheme.textSecondary,
                                      fontFeatures: [
                                        FontFeature.tabularFigures()
                                      ],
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
                const Divider(height: 1),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _timeOption({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? PlantixTheme.emerald : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 19,
                color: selected ? Colors.white : PlantixTheme.textSecondary,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : PlantixTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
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
      return Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: PlantixTheme.emeraldHeroGradient,
          borderRadius: BorderRadius.circular(20),
          boxShadow: PlantixTheme.cardShadow,
        ),
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: PlantixTheme.glassPillDecoration(),
                  child: const Text(
                    'Pha chung 1 công thức',
                    style: TextStyle(
                      fontSize: 12,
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
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: PlantixTheme.glassPillDecoration(),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.balance_rounded,
                            size: 14, color: Colors.white),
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
            const SizedBox(height: 16),
            Row(
              children: [
                _heroMetric(
                  label: 'pH tối ưu (x*)',
                  value: result.singleBarycenter.ph.toStringAsFixed(2),
                  unit: 'pH',
                ),
                const SizedBox(width: 12),
                _heroMetric(
                  label: 'EC tối ưu (y*)',
                  value: result.singleBarycenter.ec.toStringAsFixed(2),
                  unit: 'mS/cm',
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Áp dụng cho ${ctrl.totalPlantCount} cây (${ctrl.beds.length} nhóm), ưu tiên bảo vệ rễ cây nhạy cảm.',
              style: TextStyle(
                fontSize: 12.5,
                color: Colors.white.withValues(alpha: 0.9),
                height: 1.4,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: PlantixTheme.cardDecoration(radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: PlantixTheme.amberTint,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: PlantixTheme.amber.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Text(
                  'Gợi ý chia ${result.clusters.length} nhóm pha',
                  style: PlantixTheme.pillTextStyle(
                    color: PlantixTheme.amberText,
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
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: PlantixTheme.surfaceSubtle,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: PlantixTheme.border, width: 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.balance_rounded,
                          size: 14, color: PlantixTheme.textSecondary),
                      const SizedBox(width: 5),
                      Text(
                        isPlantCountWeighted ? 'Theo số cây' : 'Chia đều',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: PlantixTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Nhu cầu giữa các cây đang chênh lệch cao dưới thời tiết này, nên pha riêng theo nhóm:',
            style: TextStyle(
              fontSize: 13,
              color: PlantixTheme.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          ...result.clusters.asMap().entries.map((entry) {
            final idx = entry.key;
            final cluster = entry.value;
            final names = cluster.beds.map((b) => b.cropType).join(', ');
            final groupPlants =
                cluster.beds.fold<int>(0, (s, b) => s + b.plantCount);
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: PlantixTheme.sageCardDecoration(radius: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Nhóm ${idx + 1} ($groupPlants cây): $names',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: PlantixTheme.textPrimary,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          idx == 0
                              ? 'Pha loãng trước để bảo vệ rễ'
                              : 'Pha đậm hơn cho cây ăn quả / khỏe',
                          style: const TextStyle(
                            fontSize: 12,
                            color: PlantixTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'pH ${cluster.phStar.toStringAsFixed(1)}',
                        style: PlantixTheme.tabularValueStyle(
                          fontSize: 14,
                          color: PlantixTheme.emerald,
                        ),
                      ),
                      Text(
                        'EC ${cluster.ecStar.toStringAsFixed(1)}',
                        style: PlantixTheme.tabularValueStyle(
                          fontSize: 13,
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
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
        decoration: PlantixTheme.glassPillDecoration(radius: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white.withValues(alpha: 0.88),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 28,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  unit,
                  style: TextStyle(
                    fontSize: 12,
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
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 120,
                    child: SingleChildScrollView(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: openCrops.isNotEmpty
                            ? openCrops.map((c) {
                                final active = selectedOpenCrop?.id == c.id;
                                return ChoiceChip(
                                  avatar: Text(c.emoji),
                                  label: Text(c.nameVi),
                                  selected: active,
                                  showCheckmark: false,
                                  side: BorderSide.none,
                                  backgroundColor: PlantixTheme.surfaceSubtle,
                                  selectedColor: PlantixTheme.primaryTint,
                                  onSelected: (_) => setModalState(
                                      () => selectedOpenCrop = c),
                                );
                              }).toList()
                            : PlantixCropLibrary.presets.map((p) {
                                final active =
                                    p.cropType == selectedPreset.cropType;
                                return ChoiceChip(
                                  avatar: Text(p.icon),
                                  label: Text(p.cropType),
                                  selected: active,
                                  showCheckmark: false,
                                  side: BorderSide.none,
                                  backgroundColor: PlantixTheme.surfaceSubtle,
                                  selectedColor: PlantixTheme.primaryTint,
                                  onSelected: (_) =>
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
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<GrowthStage>(
                          initialValue: selectedStage,
                          decoration: InputDecoration(
                            labelText: 'Giai đoạn',
                            filled: true,
                            fillColor: PlantixTheme.surfaceSubtle,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          items: GrowthStage.values
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(
                                    _shortStageLabel(s),
                                    style: const TextStyle(fontSize: 13),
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
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: PlantixTheme.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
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
                      child: const Text(
                        'Thêm vào danh sách tính',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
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

/// Dòng nhập số lượng cây (±1 hoặc gõ số trực tiếp) & giai đoạn sinh trưởng.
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
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      child: Column(
        children: [
          Row(
            children: [
              Text(bed.icon, style: const TextStyle(fontSize: 22)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bed.cropType,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    Text(
                      'Tỷ trọng $pct% · pH ${bed.targetPh.toStringAsFixed(1)} · EC ${bed.targetEc.toStringAsFixed(1)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: PlantixTheme.textSecondary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.canDelete)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Xóa nhóm cây này',
                  onPressed: widget.onDelete,
                  icon: const Icon(Icons.close_rounded,
                      size: 18, color: PlantixTheme.textMuted),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              // Tăng/giảm từng ±1 cây hoặc gõ số trực tiếp
              Container(
                decoration: BoxDecoration(
                  color: PlantixTheme.surfaceSubtle,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: PlantixTheme.inputBorder, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Giảm 1 cây',
                      onPressed: () => _stepCount(-1),
                      icon: const Icon(Icons.remove_rounded, size: 17),
                    ),
                    SizedBox(
                      width: 54,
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
                    const Padding(
                      padding: EdgeInsets.only(right: 4),
                      child: Text(
                        'cây',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: PlantixTheme.textMuted,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Thêm 1 cây',
                      onPressed: () => _stepCount(1),
                      icon: const Icon(Icons.add_rounded, size: 17),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              // Chọn giai đoạn sinh trưởng gọn
              Expanded(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: PlantixTheme.surfaceSubtle,
                    borderRadius: BorderRadius.circular(14),
                    border:
                        Border.all(color: PlantixTheme.inputBorder, width: 1),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<GrowthStage>(
                      value: bed.growthStage,
                      isExpanded: true,
                      isDense: true,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: PlantixTheme.textPrimary,
                      ),
                      items: GrowthStage.values
                          .map(
                            (s) => DropdownMenuItem(
                              value: s,
                              child: Text(_shortStageLabel(s)),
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
