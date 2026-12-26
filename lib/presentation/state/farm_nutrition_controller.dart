import 'package:flutter/foundation.dart';

import '../../data/datasources/presets/plantix_crop_library.dart';
import '../../data/models/agri_models.dart';
import '../../domain/entities/climate_condition.dart';
import '../../domain/entities/crop_bed.dart';
import '../../domain/entities/optimization_result.dart';
import '../../domain/entities/time_block_config.dart';
import '../../domain/usecases/calculate_farm_nutrition_usecase.dart';

/// Bộ điều khiển trạng thái trung tâm của ứng dụng điều phối dinh dưỡng trang trại.
class FarmNutritionController extends ChangeNotifier {
  final CalculateFarmNutritionUseCase _useCase;

  List<CropBed> _beds = CropBed.patentScenarioBeds();
  final Map<String, AgriCrop> _bedAgriCrops = {};
  int _selectedBlockIndex = 1; // Mặc định Khối 1 (Sáng sớm 06:00 - 08:00)
  ClimateCondition _climate = ClimateCondition.mild;
  WeightingMode _weightingMode = WeightingMode.areaAndSensitivity;
  ClusteringControlMode _clusteringMode = ClusteringControlMode.autoDetect;
  int _manualClusterCount = 2;
  double _tankVolumeLiters = 500.0;
  bool _showLaptopPhoneFrame = true;

  late OptimizationResult _result;

  FarmNutritionController({
    CalculateFarmNutritionUseCase useCase =
        const CalculateFarmNutritionUseCase(),
  }) : _useCase = useCase {
    _recalculate();
  }

  List<CropBed> get beds => List<CropBed>.unmodifiable(_beds);
  int get totalPlantCount => _beds.fold(0, (sum, b) => sum + b.plantCount);
  double get totalAreaM2 => _beds.fold(0.0, (sum, b) => sum + b.areaM2);
  int get selectedBlockIndex => _selectedBlockIndex;
  TimeBlockConfig get activeTimeBlock =>
      TimeBlockConfig.getBlock(_selectedBlockIndex);
  ClimateCondition get climate => _climate;
  WeightingMode get weightingMode => _weightingMode;
  ClusteringControlMode get clusteringMode => _clusteringMode;
  int get manualClusterCount => _manualClusterCount;
  double get tankVolumeLiters => _tankVolumeLiters;
  bool get showLaptopPhoneFrame => _showLaptopPhoneFrame;
  OptimizationResult get result => _result;

  void toggleLaptopPhoneFrame() {
    _showLaptopPhoneFrame = !_showLaptopPhoneFrame;
    notifyListeners();
  }

  /// Nạp nhanh Kịch bản 1 trong Tài liệu sáng chế (N=2, Khối 1 Sáng sớm ôn hòa -> Đơn tâm 6.1 pH, 1.2 mS/cm).
  void loadPatentScenario1() {
    _bedAgriCrops.clear();
    _beds = CropBed.patentScenarioBeds();
    _selectedBlockIndex = 1;
    _climate = ClimateCondition.mild;
    _weightingMode = WeightingMode.equalWeights;
    _clusteringMode = ClusteringControlMode.autoDetect;
    _recalculate();
  }

  /// Nạp nhanh Kịch bản 2 trong Tài liệu sáng chế (N=2, Khối 2 Trưa nắng gắt -> Đa tâm 2 cụm & Bơm bù vi phân).
  void loadPatentScenario2() {
    _bedAgriCrops.clear();
    _beds = CropBed.patentScenarioBeds();
    _selectedBlockIndex = 2;
    _climate = ClimateCondition.extremeSunny;
    _weightingMode = WeightingMode.equalWeights;
    _clusteringMode = ClusteringControlMode.autoDetect;
    _recalculate();
  }

  /// Nạp nhanh Kịch bản Trang trại Đa canh N = 6 loại cây trồng.
  void loadMultiCropFarmScenario() {
    _bedAgriCrops.clear();
    _beds = CropBed.multiCropFarmBeds();
    _recalculate();
  }

  void selectTimeBlock(int blockIndex) {
    _selectedBlockIndex = blockIndex;
    if (blockIndex == 2 && _climate.scenario == WeatherScenario.mild) {
      // Ở Khối 2 trưa nắng gắt, tự động gợi ý kịch bản nắng gắt
      _climate = ClimateCondition.extremeSunny;
    } else if (blockIndex == 1 &&
        _climate.scenario == WeatherScenario.extremeSunny) {
      _climate = ClimateCondition.mild;
    }
    _recalculate();
  }

  void selectWeatherScenario(WeatherScenario scenario) {
    switch (scenario) {
      case WeatherScenario.mild:
        _climate = ClimateCondition.mild;
        break;
      case WeatherScenario.extremeSunny:
        _climate = ClimateCondition.extremeSunny;
        break;
      case WeatherScenario.heavyRain:
        _climate = ClimateCondition.heavyRain;
        break;
    }
    _recalculate();
  }

  void setWeightingMode(WeightingMode mode) {
    _weightingMode = mode;
    _recalculate();
  }

  void setClusteringMode(ClusteringControlMode mode, {int? clusterCount}) {
    _clusteringMode = mode;
    if (clusterCount != null) {
      _manualClusterCount = clusterCount;
    }
    _recalculate();
  }

  void setTankVolumeLiters(double liters) {
    _tankVolumeLiters = liters.clamp(50.0, 5000.0);
    _recalculate();
  }

  void updateBedGrowthStage(String bedId, GrowthStage newStage) {
    _beds = _beds.map((bed) {
      if (bed.id != bedId) {
        return bed;
      }
      final agriCrop = _bedAgriCrops[bed.id];
      if (agriCrop != null) {
        final targets = agriCrop.targetForStage(newStage);
        return bed.copyWith(
          growthStage: newStage,
          targetPh: targets.$1,
          targetEc: targets.$2,
        );
      }
      final preset = PlantixCropLibrary.tryFindByType(bed.cropType);
      if (preset != null) {
        final targets = preset.targetForStage(newStage);
        return bed.copyWith(
          growthStage: newStage,
          targetPh: targets.$1,
          targetEc: targets.$2,
        );
      }
      return bed.copyWith(growthStage: newStage);
    }).toList();
    _recalculate();
  }

  void updateBedTargets({
    required String bedId,
    double? targetPh,
    double? targetEc,
    int? plantCount,
    double? areaM2,
    double? expertPhHighPenalty,
  }) {
    _beds = _beds.map((bed) {
      if (bed.id != bedId) {
        return bed;
      }
      return bed.copyWith(
        targetPh: targetPh ?? bed.targetPh,
        targetEc: targetEc ?? bed.targetEc,
        plantCount: plantCount ?? bed.plantCount,
        areaM2: areaM2 ?? bed.areaM2,
        expertPhHighPenalty: expertPhHighPenalty ?? bed.expertPhHighPenalty,
      );
    }).toList();
    _recalculate();
  }

  void addCropBedFromPreset({
    required CropPresetTemplate preset,
    required GrowthStage stage,
    int plantCount = 20,
    double areaM2 = 100.0,
  }) {
    final nextIndex = _beds.length + 1;
    final targets = preset.targetForStage(stage);
    final newBed = CropBed(
      id: 'bed_117_${DateTime.now().millisecondsSinceEpoch}',
      code: '117_$nextIndex',
      name: 'Nhóm $nextIndex - ${preset.cropType}',
      cropType: preset.cropType,
      icon: preset.icon,
      growthStage: stage,
      targetPh: targets.$1,
      targetEc: targets.$2,
      plantCount: plantCount,
      areaM2: areaM2,
      sensitivityFactor: preset.sensitivityFactor,
      expertPhHighPenalty: preset.expertPhHighPenalty,
      agronomicNote: preset.agronomicNote,
    );
    _beds = [..._beds, newBed];
    _recalculate();
  }

  /// Thêm nhóm cây trực tiếp từ bộ Thư viện Mở 25 loại cây (`AgriCrop`).
  void addCropBedFromAgriCrop({
    required AgriCrop crop,
    required GrowthStage stage,
    int plantCount = 20,
  }) {
    final nextIndex = _beds.length + 1;
    final targets = crop.targetForStage(stage);
    final newBed = CropBed(
      id: 'bed_open_${crop.id}_${DateTime.now().millisecondsSinceEpoch}',
      code: '117_$nextIndex',
      name: 'Nhóm $nextIndex - ${crop.nameVi}',
      cropType: crop.nameVi,
      icon: crop.emoji,
      growthStage: stage,
      targetPh: targets.$1,
      targetEc: targets.$2,
      plantCount: plantCount,
      sensitivityFactor: crop.sensitivityFactor,
      expertPhHighPenalty: crop.expertPhHighPenalty,
      agronomicNote: crop.shortSummary,
    );
    _bedAgriCrops[newBed.id] = crop;
    _beds = [..._beds, newBed];
    _recalculate();
  }

  void removeCropBed(String bedId) {
    if (_beds.length <= 1) {
      return;
    }
    _bedAgriCrops.remove(bedId);
    _beds = _beds.where((b) => b.id != bedId).toList();
    _recalculate();
  }

  void _recalculate() {
    _result = _useCase.execute(
      beds: _beds,
      timeBlock: activeTimeBlock,
      climate: _climate,
      weightingMode: _weightingMode,
      clusteringMode: _clusteringMode,
      manualClusterCount: _manualClusterCount,
      tankVolumeLiters: _tankVolumeLiters,
    );
    notifyListeners();
  }
}
