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
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
            children: [
              // Bước 1: Chọn loại cây trồng (từ đủ 25 cây trong thư viện mở)
              const Text(
                '1. Chọn loại cây trồng',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: PlantixTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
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
                              selectedColor: PlantixTheme.primaryTint,
                              backgroundColor: PlantixTheme.surface,
                              side: BorderSide(
                                color: isSelected
                                    ? PlantixTheme.primary
                                    : PlantixTheme.border,
                                width: isSelected ? 1.5 : 1,
                              ),
                              labelStyle: TextStyle(
                                fontSize: 13,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isSelected
                                    ? PlantixTheme.primaryDark
                                    : PlantixTheme.textPrimary,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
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
                                      .where((b) => b.cropType == crop.nameVi)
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
                              selectedColor: PlantixTheme.primaryTint,
                              backgroundColor: PlantixTheme.surface,
                              onSelected: (checked) {
                                if (checked) {
                                  ctrl.addCropBedFromPreset(
                                    preset: preset,
                                    stage: GrowthStage.vegetative,
                                    plantCount: 10,
                                  );
                                } else {
                                  final target = ctrl.beds
                                      .where(
                                          (b) => b.cropType == preset.cropType)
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

              const SizedBox(height: 18),

              // Bước 2: Nhập số lượng từng loại cây (±1 hoặc gõ trực tiếp)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '2. Số lượng cây & Giai đoạn',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: PlantixTheme.textPrimary,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: PlantixTheme.primaryTint,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Tổng: ${ctrl.totalPlantCount} cây',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: PlantixTheme.primaryDark,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              ...ctrl.beds.asMap().entries.map((entry) {
                final idx = entry.key;
                final bed = entry.value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _PlantCountInputCard(
                    key: ValueKey(bed.id),
                    index: idx + 1,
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
                        ctrl.setWeightingMode(WeightingMode.areaAndSensitivity);
                      }
                    },
                    onStageChanged: (stage) {
                      ctrl.updateBedGrowthStage(bed.id, stage);
                    },
                    onDelete: () => ctrl.removeCropBed(bed.id),
                  ),
                );
              }),

              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: PlantixTheme.primary,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  ),
                  onPressed: () => _showAddGroupSheet(context, ctrl),
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                  label: const Text(
                    'Thêm nhóm cây',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Chuyển nhanh 2 chế độ kết quả: Phân bón NPK (Plantix) | Pha tưới pH & EC
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: PlantixTheme.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: PlantixTheme.border),
                ),
                child: Row(
                  children: [
                    _resultSegment(0, 'Phân bón NPK (Plantix)'),
                    _resultSegment(1, 'Pha tưới pH & EC'),
                  ],
                ),
              ),

              const SizedBox(height: 14),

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

  Widget _resultSegment(int index, String label) {
    final active = _resultTab == index;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _resultTab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? PlantixTheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: active ? Colors.white : PlantixTheme.textSecondary,
            ),
          ),
        ),
      ),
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

    // Sắp xếp đưa phân NPK bón gốc + phân bón lá + hữu cơ rõ ràng
    final suggestedList = marketFerts.take(4).toList();
    final totalPureNpk = totalN + totalP + totalK;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Thẻ Tổng lượng dinh dưỡng NPK nguyên chất cần bón (giống Plantix Fertilizer Calculator)
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: PlantixTheme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: PlantixTheme.primary, width: 1.4),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Công thức NPK khuyến nghị',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: PlantixTheme.textPrimary,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: PlantixTheme.primaryTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Cho ${ctrl.totalPlantCount} cây',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: PlantixTheme.primaryDark,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _npkTotalBox('Đạm (N)', _fmtWeight(totalN),
                      PlantixTheme.primary, PlantixTheme.primaryTint),
                  const SizedBox(width: 8),
                  _npkTotalBox('Lân (P₂O₅)', _fmtWeight(totalP),
                      PlantixTheme.amber, PlantixTheme.amberTint),
                  const SizedBox(width: 8),
                  _npkTotalBox('Kali (K₂O)', _fmtWeight(totalK),
                      PlantixTheme.skyBlue, PlantixTheme.skyTint),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: PlantixTheme.background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.compost_rounded,
                        size: 18, color: PlantixTheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Phân hữu cơ bón lót / bổ sung: ${_fmtWeight(totalOrganic)} (chia đều quanh gốc).',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: PlantixTheme.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        // Gợi ý Phân bón thật trên thị trường Việt Nam kèm lượng quy đổi thực tế
        const Text(
          'Gợi ý phân bón trên thị trường Việt Nam',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: PlantixTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Khối lượng quy đổi thực tế theo tổng số cây và giai đoạn bạn đã chọn:',
          style: TextStyle(fontSize: 12, color: PlantixTheme.textSecondary),
        ),
        const SizedBox(height: 10),

        ...suggestedList.map((f) {
          final doseText = _estimateProductDose(
            f,
            totalN: totalN,
            totalP: totalP,
            totalK: totalK,
            totalOrganic: totalOrganic,
            totalPureNpk: totalPureNpk,
            totalPlants: ctrl.totalPlantCount,
          );
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f.name,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w800,
                              color: PlantixTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${f.brand} · ${f.fertilizerType}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: PlantixTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: PlantixTheme.primaryTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        doseText,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: PlantixTheme.primaryDark,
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
                    color: PlantixTheme.textPrimary,
                    height: 1.38,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Thành phần: ${f.npkLabel}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: PlantixTheme.primary,
                      ),
                    ),
                    Text(
                      'Giá TK: ${f.priceRangeVnd}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: PlantixTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }),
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
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                  fontSize: 11.5, fontWeight: FontWeight.w600, color: fg),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                  fontSize: 17, fontWeight: FontWeight.w800, color: fg),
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
        const Text(
          'Thời điểm tưới & thời tiết',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: PlantixTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Row(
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
            const SizedBox(width: 8),
            _timeOption(
              label: 'Trưa nắng',
              icon: Icons.wb_sunny_rounded,
              selected: ctrl.selectedBlockIndex == 2,
              onTap: () {
                ctrl.selectTimeBlock(2);
                ctrl.selectWeatherScenario(WeatherScenario.extremeSunny);
              },
            ),
            const SizedBox(width: 8),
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
        const SizedBox(height: 16),
        _buildResultCard(result, ctrl, isPlantCountWeighted),
        if (widget.library != null) ...[
          const SizedBox(height: 12),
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
              icon: const Icon(Icons.bookmark_add_outlined, size: 19),
              label: const Text(
                'Lưu công thức này',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => _showChart = !_showChart),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: PlantixTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: PlantixTheme.border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.analytics_outlined,
                        size: 18, color: PlantixTheme.primary),
                    SizedBox(width: 8),
                    Text(
                      'Xem biểu đồ & đối chiếu từng loại cây',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
                Icon(
                  _showChart
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: PlantixTheme.textSecondary,
                ),
              ],
            ),
          ),
        ),
        if (_showChart) ...[
          const SizedBox(height: 12),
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
                Nutrition2DChart(beds: ctrl.beds, result: result),
                const SizedBox(height: 14),
                ...result.bedEvaluations.map((ev) {
                  final weightPct =
                      (ev.normalizedWeight * 100).toStringAsFixed(0);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Text(ev.bed.icon, style: const TextStyle(fontSize: 18)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${ev.bed.cropType} (${ev.bed.plantCount} cây · $weightPct%)',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: PlantixTheme.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          'pH ${ev.bed.targetPh.toStringAsFixed(1)} · EC ${ev.bed.targetEc.toStringAsFixed(1)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: PlantixTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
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
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? PlantixTheme.primary : PlantixTheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? PlantixTheme.primary : PlantixTheme.border,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 20,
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

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: PlantixTheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isMulti ? PlantixTheme.amber : PlantixTheme.primary,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isMulti
                      ? PlantixTheme.amberTint
                      : PlantixTheme.primaryTint,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isMulti
                      ? 'Gợi ý chia ${result.clusters.length} nhóm pha'
                      : 'Pha chung 1 công thức',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color:
                        isMulti ? PlantixTheme.amber : PlantixTheme.primaryDark,
                  ),
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  ctrl.setWeightingMode(
                    isPlantCountWeighted
                        ? WeightingMode.equalWeights
                        : WeightingMode.areaAndSensitivity,
                  );
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: PlantixTheme.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: PlantixTheme.border),
                  ),
                  child: Text(
                    isPlantCountWeighted ? '⚖️ Theo số cây' : '⚖️ Chia đều',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: PlantixTheme.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (!isMulti) ...[
            Row(
              children: [
                _bigMetric(
                  label: 'pH tối ưu',
                  value: result.singleBarycenter.ph.toStringAsFixed(2),
                  unit: 'pH',
                  color: PlantixTheme.primary,
                  tint: PlantixTheme.primaryTint,
                ),
                const SizedBox(width: 12),
                _bigMetric(
                  label: 'EC tối ưu',
                  value: result.singleBarycenter.ec.toStringAsFixed(2),
                  unit: 'mS/cm',
                  color: PlantixTheme.skyBlue,
                  tint: PlantixTheme.skyTint,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Áp dụng cho tổng ${ctrl.totalPlantCount} cây (${ctrl.beds.length} nhóm), đã ưu tiên bảo vệ các giống cây rễ nhạy cảm.',
              style: const TextStyle(
                fontSize: 13,
                color: PlantixTheme.textSecondary,
                height: 1.45,
              ),
            ),
          ] else ...[
            const Text(
              'Nhu cầu dinh dưỡng giữa các loại cây đang chênh lệch cao dưới thời tiết này. Nên pha riêng:',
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
                decoration: BoxDecoration(
                  color: PlantixTheme.background,
                  borderRadius: BorderRadius.circular(14),
                ),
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
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'pH ${cluster.phStar.toStringAsFixed(1)}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: PlantixTheme.primary,
                          ),
                        ),
                        Text(
                          'EC ${cluster.ecStar.toStringAsFixed(1)}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: PlantixTheme.skyBlue,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _bigMetric({
    required String label,
    required String value,
    required String unit,
    required Color color,
    required Color tint,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
        decoration: BoxDecoration(
          color: tint,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: color,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  unit,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: color.withValues(alpha: 0.8),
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
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
                          decoration: InputDecoration(
                            labelText: 'Số lượng',
                            suffixText: 'cây',
                            filled: true,
                            fillColor: PlantixTheme.background,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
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
                            fillColor: PlantixTheme.background,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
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
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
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
                      child: const Text('Thêm vào danh sách tính'),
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

/// Thẻ nhập số lượng cây (±1 hoặc gõ số trực tiếp) & giai đoạn sinh trưởng.
class _PlantCountInputCard extends StatefulWidget {
  final int index;
  final CropBed bed;
  final int totalPlantCount;
  final bool canDelete;
  final ValueChanged<int> onCountChanged;
  final ValueChanged<GrowthStage> onStageChanged;
  final VoidCallback onDelete;

  const _PlantCountInputCard({
    super.key,
    required this.index,
    required this.bed,
    required this.totalPlantCount,
    required this.canDelete,
    required this.onCountChanged,
    required this.onStageChanged,
    required this.onDelete,
  });

  @override
  State<_PlantCountInputCard> createState() => _PlantCountInputCardState();
}

class _PlantCountInputCardState extends State<_PlantCountInputCard> {
  late final TextEditingController _countCtrl;

  @override
  void initState() {
    super.initState();
    _countCtrl = TextEditingController(
      text: widget.bed.plantCount.toString(),
    );
  }

  @override
  void didUpdateWidget(covariant _PlantCountInputCard oldWidget) {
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

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: PlantixTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PlantixTheme.border),
      ),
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
                      'Chiếm $pct% · pH ${bed.targetPh.toStringAsFixed(1)} · EC ${bed.targetEc.toStringAsFixed(1)}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: PlantixTheme.textSecondary,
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
                  color: PlantixTheme.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: PlantixTheme.border),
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
                      width: 58,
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
                        ),
                        decoration: const InputDecoration(
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 6),
                          border: InputBorder.none,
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
                          color: PlantixTheme.textSecondary,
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
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: PlantixTheme.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: PlantixTheme.border),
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
