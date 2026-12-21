import '../../core/utils/vietnamese_text.dart';
import '../../data/models/agri_models.dart';
import '../../data/models/farm_plot_models.dart';
import '../../presentation/state/agri_library_controller.dart';
import '../../presentation/state/farm_plot_controller.dart';
import '../entities/climate_condition.dart';
import '../entities/crop_bed.dart';
import '../entities/optimization_result.dart';
import '../entities/time_block_config.dart';
import '../usecases/calculate_farm_nutrition_usecase.dart';

/// Hành động tự động đã được Trợ lý AI thực thi trực tiếp trên dữ liệu vườn (có nút Hoàn tác).
class AiExecutedAction {
  final String actionId;
  final String label;
  final Future<void> Function() undo;

  const AiExecutedAction({
    required this.actionId,
    required this.label,
    required this.undo,
  });
}

/// Yêu cầu xác nhận từ người dùng trước khi AI thực hiện thao tác nguy hiểm (xóa ruộng / xóa luống).
class AiPendingConfirmation {
  final String title;
  final String detail;
  final String confirmLabel;
  final Future<void> Function() onConfirm;

  const AiPendingConfirmation({
    required this.title,
    required this.detail,
    required this.confirmLabel,
    required this.onConfirm,
  });
}

/// Kết quả phản hồi đa năng từ Trợ lý AI Nông học (văn bản + hành động đã chạy + xác nhận chờ duyệt).
class AiAgentResponse {
  final String replyText;
  final List<AiExecutedAction> executedActions;
  final AiPendingConfirmation? pendingConfirmation;

  const AiAgentResponse({
    required this.replyText,
    this.executedActions = const [],
    this.pendingConfirmation,
  });
}

/// Khuyến nghị liều lượng một loại phân bón thực tế tại thị trường Việt Nam.
class FertilizerDoseRecommendation {
  final MarketFertilizer fertilizer;
  final double recommendedGrams;
  final String reason;

  const FertilizerDoseRecommendation({
    required this.fertilizer,
    required this.recommendedGrams,
    required this.reason,
  });
}

/// Cảnh báo hoặc nhận xét tương thích xen canh / luân canh.
class CompatibilityAlert {
  final String severity; // 'warning' | 'good'
  final String title;
  final String detail;

  const CompatibilityAlert({
    required this.severity,
    required this.title,
    required this.detail,
  });
}

/// Báo cáo tổng hợp từ Trợ lý AI Nông học cho một mảnh vườn cụ thể.
class AiFarmReport {
  final String plotName;
  final TimeBlockConfig timeBlock;
  final ClimateCondition climate;
  final OptimizationResult optimizationResult;
  final int totalPlants;
  final double totalNGrams;
  final double totalPGrams;
  final double totalKGrams;
  final double totalOrganicGrams;
  final List<FertilizerDoseRecommendation> fertilizerRecommendations;
  final List<CompatibilityAlert> compatibilityAlerts;
  final List<String> weatherAlerts;
  final String summaryHeadline;
  final List<String> actionChecklist;

  const AiFarmReport({
    required this.plotName,
    required this.timeBlock,
    required this.climate,
    required this.optimizationResult,
    required this.totalPlants,
    required this.totalNGrams,
    required this.totalPGrams,
    required this.totalKGrams,
    required this.totalOrganicGrams,
    required this.fertilizerRecommendations,
    required this.compatibilityAlerts,
    required this.weatherAlerts,
    required this.summaryHeadline,
    required this.actionChecklist,
  });
}

/// Dịch vụ Trợ lý AI Nông học tích hợp chặt với:
/// - Thuật toán Vận tải tối ưu (Optimal Transport) & Đa tâm động Wasserstein K-Means
/// - 4 Khối giờ sinh học (bao gồm Khối 4 ngắt van ban đêm) & hàng rào phạt w_high >= k_t * w_low
/// - Dữ liệu thời tiết thực địa Open-Meteo
/// - Cơ sở dữ liệu NPK, phân bón VN, xen canh và luân canh của AgriLibraryController.
class AgriAiAgentService {
  final CalculateFarmNutritionUseCase _nutritionUseCase;

  const AgriAiAgentService({
    CalculateFarmNutritionUseCase nutritionUseCase =
        const CalculateFarmNutritionUseCase(),
  }) : _nutritionUseCase = nutritionUseCase;

  /// Xác định khối giờ sinh học hiện tại (1..4) theo đồng hồ thực tế.
  static int detectCurrentTimeBlock([DateTime? now]) {
    final hour = (now ?? DateTime.now()).hour;
    if (hour >= 18 || hour < 5) return 4; // Ban đêm - Ngắt cấp dịch
    if (hour >= 15) return 3; // Chiều mát (15:00 - 17:59)
    if (hour >= 10) return 2; // Trưa nắng gắt (10:00 - 14:59)
    return 1; // Sáng sớm (05:00 - 09:59)
  }

  /// Quy đổi WeatherAdvisory sang ClimateCondition (Tầng 1 hiệu chỉnh trọng số).
  static ClimateCondition mapWeatherToClimate(WeatherAdvisory weather) {
    switch (weather.recommendedWeatherScenario) {
      case 'extremeSunny':
        return ClimateCondition.extremeSunny;
      case 'heavyRain':
        return ClimateCondition.heavyRain;
      default:
        return ClimateCondition.mild;
    }
  }

  /// Phân tích toàn diện mảnh vườn: Độ đo tổng thể (x*, y*), NPK thực tế, tương thích xen/luân canh & thời tiết.
  AiFarmReport analyzePlot({
    required FarmPlot plot,
    required AgriLibraryController library,
    required WeatherAdvisory weather,
    int? timeBlockIndex,
  }) {
    final resolvedBlockIndex =
        (timeBlockIndex ?? detectCurrentTimeBlock()).clamp(0, 4);
    final timeBlock = TimeBlockConfig.getBlock(resolvedBlockIndex);
    final climate = mapWeatherToClimate(weather);

    // 1. Ánh xạ FarmPlotBed (kể cả cây trồng xen trong bed.allCrops) -> CropBed và tính tổng nhu cầu NPK
    final cropBeds = <CropBed>[];
    double totalN = 0.0;
    double totalP = 0.0;
    double totalK = 0.0;
    double totalOrganic = 0.0;
    final preferredFertilizerIds = <String>{};
    final activeStageCodes = <String>{};

    for (int i = 0; i < plot.beds.length; i++) {
      final bed = plot.beds[i];
      final bedLabel =
          bed.bedName.trim().isNotEmpty ? bed.bedName.trim() : 'Luống ${i + 1}';
      final totalBedPlants = bed.totalPlantsInBed > 0 ? bed.totalPlantsInBed : 1;
      final cropsInBed = bed.allCrops;

      for (int j = 0; j < cropsInBed.length; j++) {
        final entry = cropsInBed[j];
        final crop = library.findCropById(entry.cropId);
        final stage = _findStage(crop, entry.stageCode);
        final growthStage = parseStageCode(entry.stageCode);
        activeStageCodes.add(entry.stageCode);

        final targetPh = stage?.idealPh ??
            (crop != null ? (crop.phMin + crop.phMax) / 2.0 : 6.0);
        final targetEc = stage?.idealEc ??
            (crop != null ? (crop.ecMin + crop.ecMax) / 2.0 : 1.5);
        final areaShare = cropsInBed.length == 1
            ? bed.bedAreaM2
            : (bed.bedAreaM2 * (entry.plantCount / totalBedPlants))
                .clamp(1.0, bed.bedAreaM2);

        cropBeds.add(
          CropBed(
            id: j == 0 ? bed.id : '${bed.id}_${entry.cropId}',
            code: j == 0 ? '117_${i + 1}' : '117_${i + 1}_${j + 1}',
            name: j == 0
                ? '$bedLabel - ${entry.cropNameVi}'
                : '$bedLabel (Xen ${entry.cropNameVi})',
            cropType: entry.cropNameVi,
            icon: entry.emoji,
            growthStage: growthStage,
            targetPh: targetPh,
            targetEc: targetEc,
            plantCount: entry.plantCount,
            areaM2: double.parse(areaShare.toStringAsFixed(1)),
            sensitivityFactor: crop?.sensitivityFactor ?? 1.2,
            expertPhHighPenalty: crop?.expertPhHighPenalty ?? 0.0,
            agronomicNote: bed.notes,
          ),
        );

        final nPerPlant = stage?.nGramPerPlant ?? 1.2;
        final pPerPlant = stage?.pGramPerPlant ?? 0.8;
        final kPerPlant = stage?.kGramPerPlant ?? 1.0;
        final orgPerPlant = stage?.organicGramPerPlant ?? 25.0;

        totalN += nPerPlant * entry.plantCount;
        totalP += pPerPlant * entry.plantCount;
        totalK += kPerPlant * entry.plantCount;
        totalOrganic += orgPerPlant * entry.plantCount;

        if (stage != null) {
          preferredFertilizerIds.addAll(stage.recommendedFertilizerIds);
        }
      }
    }

    // 2. Chạy UseCase Vận tải tối ưu (Optimal Transport + Wasserstein K-Means + Bơm bù vi phân)
    final optResult = _nutritionUseCase.execute(
      beds: cropBeds,
      timeBlock: timeBlock,
      climate: climate,
      weightingMode: WeightingMode.areaAndSensitivity,
      clusteringMode: ClusteringControlMode.autoDetect,
    );

    // 3. Quy đổi NPK tổng sang Top 3 phân bón thị trường Việt Nam
    final fertRecs = _recommendFertilizers(
      library: library,
      preferredIds: preferredFertilizerIds.toList(),
      stageCodes: activeStageCodes,
      totalN: totalN,
      totalP: totalP,
      totalK: totalK,
      totalOrganic: totalOrganic,
    );

    // 4. Kiểm tra xung đột xen canh & luân canh
    final compatAlerts = _checkCompatibility(plot: plot, library: library);

    // 5. Cảnh báo thời tiết thực địa
    final weatherAlerts = <String>[
      '${weather.locationName}: ${weather.temperatureC.toStringAsFixed(1)}°C, ẩm độ ${weather.humidityPct}%, mưa ${weather.rainProbabilityPct}%, gió ${weather.windSpeedKmh.toStringAsFixed(1)} km/h (${weather.conditionVi}).',
      'Cửa sổ phun tưới: ${weather.sprayStatus} — ${weather.sprayAdvice}',
      'Nguy cơ nấm bệnh (${weather.fungalRiskLevel}): ${weather.fungalAlert}',
    ];

    // 6. Tóm tắt & Checklist hành động
    final summaryHeadline = optResult.isNightShutdown
        ? 'Đang ở Khối 4 (Ban đêm) — Ngắt hoàn toàn van cấp dịch để bảo vệ rễ.'
        : optResult.isMultiBarycenterActive
            ? 'Phân hóa cao: Tách ${optResult.clusters.length} cụm Đa tâm động & bơm bù vi phân.'
            : 'An toàn tối ưu: Pha 1 kỳ duy nhất tại pH ${optResult.singleBarycenter.ph.toStringAsFixed(2)} – EC ${optResult.singleBarycenter.ec.toStringAsFixed(2)} mS/cm.';

    final checklist = <String>[
      if (optResult.isNightShutdown)
        'Đóng van 107–110, xả sạch đường ống trung tâm 100 để tránh ngập úng rễ ban đêm.'
      else if (optResult.isMultiBarycenterActive)
        'Pha cuốn chiếu ${optResult.clusters.length} cụm theo thứ tự EC tăng dần để tận dụng 100% dung dịch tồn lưu.'
      else
        'Cài đặt bể trung tâm 100 ở pH ${optResult.singleBarycenter.ph.toStringAsFixed(2)} và EC ${optResult.singleBarycenter.ec.toStringAsFixed(2)} mS/cm (tiết kiệm ${optResult.costSavings.savedCleanWaterLiters.toStringAsFixed(0)} L nước).',
      if (fertRecs.isNotEmpty)
        'Phân bón ưu tiên: ${fertRecs.first.fertilizer.name} khoảng ${(fertRecs.first.recommendedGrams / 1000).toStringAsFixed(2)} kg cho ${plot.totalPlants} cây.',
      if (weather.sprayLevel == 'bad')
        'Tạm hoãn phun phân bón lá do ${weather.sprayAdvice.toLowerCase()}'
      else
        'Thời tiết ${weather.sprayStatus.toLowerCase()}, có thể thực hiện tưới gốc và chăm sóc đúng khung giờ.',
    ];

    return AiFarmReport(
      plotName: plot.name,
      timeBlock: timeBlock,
      climate: climate,
      optimizationResult: optResult,
      totalPlants: plot.totalPlants,
      totalNGrams: double.parse(totalN.toStringAsFixed(1)),
      totalPGrams: double.parse(totalP.toStringAsFixed(1)),
      totalKGrams: double.parse(totalK.toStringAsFixed(1)),
      totalOrganicGrams: double.parse(totalOrganic.toStringAsFixed(1)),
      fertilizerRecommendations: fertRecs,
      compatibilityAlerts: compatAlerts,
      weatherAlerts: weatherAlerts,
      summaryHeadline: summaryHeadline,
      actionChecklist: checklist,
    );
  }

  /// Trả lời câu hỏi nông học bằng tiếng Việt dựa trên ngữ cảnh mảnh vườn + báo cáo AI + thời tiết thật.
  String answerQuestion({
    required String question,
    required FarmPlot plot,
    required AiFarmReport report,
    required AgriLibraryController library,
    required WeatherAdvisory weather,
  }) {
    final q = normalizeVietnamese(question);
    final opt = report.optimizationResult;

    // 1. Câu hỏi về phân bón / NPK / liều lượng
    if (q.contains('phan') ||
        q.contains('npk') ||
        q.contains('bon') ||
        q.contains('lieu')) {
      final buf = StringBuffer()
        ..writeln(
            '📊 **Nhu cầu dinh dưỡng ước tính cho ${plot.name}** (${report.totalPlants} cây):')
        ..writeln(
            '- Đạm (N): **${report.totalNGrams.toStringAsFixed(0)} g** | Lân (P₂O₅): **${report.totalPGrams.toStringAsFixed(0)} g** | Kali (K₂O): **${report.totalKGrams.toStringAsFixed(0)} g**')
        ..writeln(
            '- Hữu cơ cải tạo đất: **${(report.totalOrganicGrams / 1000).toStringAsFixed(1)} kg**');
      if (report.fertilizerRecommendations.isNotEmpty) {
        buf.writeln('\n🌿 **Top phân bón gợi ý tại Việt Nam:**');
        for (final rec in report.fertilizerRecommendations) {
          final kg = (rec.recommendedGrams / 1000).toStringAsFixed(2);
          buf.writeln(
              '• **${rec.fertilizer.name}** (${rec.fertilizer.npkLabel}): khoảng **$kg kg** — ${rec.reason}');
        }
      }
      return buf.toString().trim();
    }

    // 2. Câu hỏi về pH / EC / tưới / khối giờ / vận tải tối ưu
    if (RegExp(r'\b(ph|ec)\b').hasMatch(q) ||
        q.contains('tuoi') ||
        q.contains('khoi gio') ||
        q.contains('chay re')) {
      if (opt.isNightShutdown) {
        return '🌙 **Đang ở Khối 4 (${report.timeBlock.timeRange}):** Hệ thống đưa trọng số phạt `(w_low, w_high)` về `(0, 0)`, **ngắt hoàn toàn các van 107–110** và xả sạch đường ống để tránh ngập úng rễ và nấm bệnh ban đêm.';
      }
      final modeText = opt.isMultiBarycenterActive
          ? 'Đa tâm động Wasserstein (${opt.clusters.length} cụm cuốn chiếu & bơm bù vi phân)'
          : 'Đơn tâm toàn cục (1 lần pha duy nhất)';
      final clusterLines = opt.clusters
          .map((c) =>
              '• Cụm ${c.clusterId}: pH **${c.phStar.toStringAsFixed(2)}**, EC **${c.ecStar.toStringAsFixed(2)} mS/cm** (${c.beds.length} luống)')
          .join('\n');
      return '💧 **Phối trộn tối ưu (${report.timeBlock.name} — ${report.timeBlock.timeRange}):**\n'
          '- Chế độ: **$modeText**\n'
          '- Hàng rào bảo vệ rễ: `w_high = ${opt.effectiveWHigh.toStringAsFixed(1)}` >> `w_low = ${opt.effectiveWLow.toStringAsFixed(1)}` (kịch bản: ${report.climate.scenario.label})\n'
          '$clusterLines\n'
          '- Tiết kiệm ước tính: **${opt.costSavings.savedCleanWaterLiters.toStringAsFixed(0)} L nước** & **${opt.costSavings.savedElectricityWh.toStringAsFixed(0)} Wh điện**.';
    }

    // 3. Câu hỏi về thời tiết / mưa / nắng / phun thuốc
    if (q.contains('thoi tiet') ||
        q.contains('mua') ||
        q.contains('nang') ||
        q.contains('phun') ||
        q.contains('gio')) {
      return '🌦️ **Thời tiết thực địa tại ${weather.locationName}:**\n'
          '- Nhiệt độ: **${weather.temperatureC.toStringAsFixed(1)}°C** | Ẩm độ: **${weather.humidityPct}%** | Gió: **${weather.windSpeedKmh.toStringAsFixed(1)} km/h** | Xác suất mưa: **${weather.rainProbabilityPct}%** (${weather.conditionVi})\n'
          '- Cửa sổ phun tưới: **${weather.sprayStatus}** — ${weather.sprayAdvice}\n'
          '- Cảnh báo nấm bệnh (**${weather.fungalRiskLevel}**): ${weather.fungalAlert}';
    }

    // 4. Câu hỏi về xen canh / luân canh / trồng chung / tương thích
    if (q.contains('xen canh') ||
        q.contains('luan canh') ||
        q.contains('trong chung') ||
        q.contains('tuong thich') ||
        q.contains('xung dot')) {
      if (report.compatibilityAlerts.isEmpty) {
        return '🌱 Mảnh vườn **${plot.name}** hiện chưa phát hiện xung đột xen canh hoặc luân canh nào. Bạn nên duy trì luân canh với cây họ Đậu sau mỗi vụ cây ăn quả để phục hồi đạm tự nhiên cho đất.';
      }
      final lines = report.compatibilityAlerts
          .map((a) => '${a.severity == 'warning' ? '⚠️' : '✅'} **${a.title}:** ${a.detail}')
          .join('\n');
      return '🔄 **Đánh giá Xen canh & Luân canh (${plot.cultivationMode.labelVi}):**\n$lines';
    }

    // 5. Câu hỏi về sâu bệnh / phòng bệnh
    if (q.contains('sau') ||
        q.contains('benh') ||
        q.contains('nam') ||
        q.contains('la vang')) {
      final relatedDiseases = <String>{};
      for (final bed in plot.beds) {
        for (final entry in bed.allCrops) {
          for (final d in library.diseasesForCrop(entry.cropId).take(2)) {
            relatedDiseases.add('• **${d.nameVi}** (${d.agentType}): ${d.shortSymptom}');
          }
        }
      }
      final diseaseText = relatedDiseases.isNotEmpty
          ? relatedDiseases.take(4).join('\n')
          : '• Hiện chưa có cảnh báo dịch hại đặc thù; duy trì kiểm tra mặt dưới lá vào sáng sớm.';
      return '🛡️ **Phòng trừ sâu bệnh cho ${plot.name}** (Nguy cơ nấm: **${weather.fungalRiskLevel}**):\n'
          '$diseaseText\n'
          '👉 Khuyến nghị: ${weather.fungalAlert}';
    }

    // Mặc định: Tóm tắt toàn cảnh mảnh vườn
    return '🤖 **Tóm tắt nhanh cho ${plot.name}** (${plot.areaM2.toStringAsFixed(0)} m², ${report.totalPlants} cây, ${plot.cultivationMode.labelVi}):\n'
        '- **Dinh dưỡng tối ưu:** ${report.summaryHeadline}\n'
        '- **Tổng NPK ước tính:** N ${report.totalNGrams.toStringAsFixed(0)}g • P ${report.totalPGrams.toStringAsFixed(0)}g • K ${report.totalKGrams.toStringAsFixed(0)}g\n'
        '- **Thời tiết:** ${weather.temperatureC.toStringAsFixed(1)}°C, ẩm ${weather.humidityPct}%, phun tưới **${weather.sprayStatus}**.\n'
        'Bạn có thể hỏi sâu hơn về: *liều lượng phân bón*, *pH & EC theo khối giờ*, *xen canh/luân canh*, *thời tiết phun thuốc*, hoặc *phòng sâu bệnh*.';
  }

  /// Xử lý tin nhắn người dùng dạng Actionable Tool-Calling AI Agent:
  /// Tự động phân tích ý định tiếng Việt (có dấu & không dấu), thực thi cập nhật trạng thái
  /// kèm nút Hoàn tác (Undo), hoặc yêu cầu xác nhận trước thao tác xóa nguy hiểm.
  Future<AiAgentResponse> processUserMessage({
    required String message,
    required FarmPlot plot,
    required FarmPlotController farmController,
    required AgriLibraryController library,
    required WeatherAdvisory weather,
    int? timeBlockIndex,
    void Function(int blockIndex)? onChangeTimeBlock,
  }) async {
    final q = normalizeVietnamese(message);
    final resolvedBlock =
        (timeBlockIndex ?? detectCurrentTimeBlock()).clamp(0, 4);

    // 1. Bảo vệ thao tác xóa nguy hiểm: xóa ruộng / xóa luống -> KHÔNG xóa ngay, trả về AiPendingConfirmation
    if (_matchesAny(q, [
      'xoa ruong',
      'xoa vuon',
      'xoa manh',
      'xoa luong',
      'huy ruong',
      'huy luong',
    ])) {
      if (q.contains('luong') && plot.beds.isNotEmpty) {
        final targetBed = _findTargetBedForDeletion(q, plot.beds);
        final bedTitle = targetBed.bedName.trim().isNotEmpty
            ? targetBed.bedName.trim()
            : '${targetBed.emoji} ${targetBed.cropNameVi}';
        return AiAgentResponse(
          replyText:
              '⚠️ Bạn yêu cầu xóa luống **$bedTitle** (${targetBed.totalPlantsInBed} cây) khỏi **${plot.name}**. Vui lòng bấm xác nhận bên dưới để thực hiện an toàn.',
          pendingConfirmation: AiPendingConfirmation(
            title: 'Xác nhận xóa luống',
            detail:
                'Xóa luống "$bedTitle" (${targetBed.bedAreaM2.toStringAsFixed(0)} m², ${targetBed.totalPlantsInBed} cây) khỏi mảnh vườn "${plot.name}".',
            confirmLabel: 'Xóa luống',
            onConfirm: () => farmController.removeBedFromActivePlot(targetBed.id),
          ),
        );
      }

      return AiAgentResponse(
        replyText:
            '⚠️ Thao tác xóa mảnh vườn **${plot.name}** sẽ xóa toàn bộ luống cây và nhật ký chăm sóc của vườn này. Vui lòng bấm xác nhận bên dưới nếu bạn chắc chắn.',
        pendingConfirmation: AiPendingConfirmation(
          title: 'Xác nhận xóa mảnh vườn',
          detail:
              'Bạn có chắc muốn xóa mảnh vườn "${plot.name}" (${plot.areaM2.toStringAsFixed(0)} m², ${plot.totalPlants} cây)?',
          confirmLabel: 'Xóa mảnh vườn',
          onConfirm: () => farmController.deletePlot(plot.id),
        ),
      );
    }

    // 2. Thêm cây / thêm luống ("thêm 20 cây cà chua", "them 15 cay xa lach")
    final addMatch = RegExp(
      r'(?:them|trong them|bo sung)\s+(\d+)\s*(?:cay|goc|bui|hat)?\s*(.+)',
    ).firstMatch(q);
    if (addMatch != null) {
      final count = int.tryParse(addMatch.group(1) ?? '') ?? 0;
      final cropQuery = (addMatch.group(2) ?? '').trim();
      final matchedCrop = _findCropByQuery(cropQuery, library.crops);
      if (count > 0 && matchedCrop != null) {
        FarmPlotBed? existingBed;
        for (final bed in plot.beds) {
          if (bed.cropId == matchedCrop.id) {
            existingBed = bed;
            break;
          }
        }

        if (existingBed != null) {
          final previousBed = existingBed;
          final updatedBed = previousBed.copyWith(
            plantCount: previousBed.plantCount + count,
          );
          await farmController.updateBedInActivePlot(updatedBed);
          final action = AiExecutedAction(
            actionId: 'add_plants_${DateTime.now().millisecondsSinceEpoch}',
            label: 'Đã thêm $count cây ${matchedCrop.nameVi}',
            undo: () => farmController.updateBedInActivePlot(previousBed),
          );
          return AiAgentResponse(
            replyText:
                '✅ Đã cộng thêm **$count cây ${matchedCrop.nameVi}** (${matchedCrop.emoji}) vào luống hiện có trên **${plot.name}** (tổng luống: **${updatedBed.totalPlantsInBed} cây**).',
            executedActions: [action],
          );
        } else {
          final bedId = 'bed_ai_${DateTime.now().millisecondsSinceEpoch}';
          final suggestedArea = FarmPlotBed.suggestAreaM2(
            plantCount: count,
            rowSpacingM: 0.6,
            plantSpacingCm: 35.0,
          );
          final newBed = FarmPlotBed(
            id: bedId,
            bedName: 'Luống ${plot.beds.length + 1} - ${matchedCrop.nameVi}',
            cropId: matchedCrop.id,
            cropNameVi: matchedCrop.nameVi,
            emoji: matchedCrop.emoji,
            stageCode: 'vegetative',
            bedAreaM2: suggestedArea,
            plantCount: count,
            notes: 'Tạo tự động bởi Trợ lý AI',
          );
          await farmController.addBedToActivePlot(newBed);
          final action = AiExecutedAction(
            actionId: 'add_bed_${DateTime.now().millisecondsSinceEpoch}',
            label: 'Đã tạo luống $count cây ${matchedCrop.nameVi}',
            undo: () => farmController.removeBedFromActivePlot(bedId),
          );
          return AiAgentResponse(
            replyText:
                '✅ Đã tạo luống mới với **$count cây ${matchedCrop.nameVi}** (${matchedCrop.emoji}, ước tính ${suggestedArea.toStringAsFixed(1)} m²) trong **${plot.name}**.',
            executedActions: [action],
          );
        }
      }
    }

    // 3. Chuyển chế độ canh tác (Đơn canh / Xen canh / Luân canh)
    final targetMode = _detectCultivationModeSwitch(q);
    if (targetMode != null) {
      final previousMode = plot.cultivationMode;
      await farmController.setCultivationMode(targetMode);
      final action = AiExecutedAction(
        actionId: 'mode_${targetMode.code}_${DateTime.now().millisecondsSinceEpoch}',
        label: 'Chuyển sang ${targetMode.labelVi}',
        undo: () => farmController.setCultivationMode(previousMode),
      );
      return AiAgentResponse(
        replyText:
            '🔄 Đã chuyển chế độ canh tác của **${plot.name}** sang **${targetMode.labelVi}** (${targetMode.descriptionVi}).',
        executedActions: [action],
      );
    }

    // 4. Chuyển khối giờ sinh học (Khối sáng / trưa / chiều / đêm)
    final targetBlock = _detectTimeBlockSwitch(q);
    if (targetBlock != null && onChangeTimeBlock != null) {
      final previousBlock = resolvedBlock;
      onChangeTimeBlock(targetBlock);
      final blockConfig = TimeBlockConfig.getBlock(targetBlock);
      final action = AiExecutedAction(
        actionId: 'block_${targetBlock}_${DateTime.now().millisecondsSinceEpoch}',
        label: 'Chuyển sang ${blockConfig.name}',
        undo: () async => onChangeTimeBlock(previousBlock),
      );
      return AiAgentResponse(
        replyText:
            '⏱️ Đã chuyển sang **${blockConfig.name}** (${blockConfig.timeRange}) để tính toán lại độ đo dinh dưỡng tối ưu cho **${plot.name}**.',
        executedActions: [action],
      );
    }

    // 5. Đánh dấu / bỏ đánh dấu công việc chăm sóc hôm nay (hỗ trợ nhiều việc trong 1 câu)
    final careUpdates = _detectCareTaskUpdates(q);
    if (careUpdates.isNotEmpty) {
      final executed = <AiExecutedAction>[];
      final updatedDescriptions = <String>[];

      for (final entry in careUpdates.entries) {
        final task = entry.key;
        final nextDone = entry.value;
        final prevDone = farmController.isCareTaskDoneToday(task);
        await farmController.setCareTaskDone(task, nextDone);
        executed.add(
          AiExecutedAction(
            actionId:
                'care_${task.code}_${DateTime.now().millisecondsSinceEpoch}',
            label:
                '${nextDone ? 'Đã xong' : 'Bỏ tích'} ${task.shortLabelVi}',
            undo: () => farmController.setCareTaskDone(task, prevDone),
          ),
        );
        updatedDescriptions.add(
          '${nextDone ? '✅' : '↩️'} **${task.labelVi}**: ${nextDone ? 'Đã hoàn thành' : 'Chưa làm'}',
        );
      }

      final activePlotNow = farmController.activePlot ?? plot;
      final log = farmController.todayCareLog;
      final remaining = log.remainingTasks;
      final report = analyzePlot(
        plot: activePlotNow,
        library: library,
        weather: weather,
        timeBlockIndex: resolvedBlock,
      );

      final buf = StringBuffer()
        ..writeln('📝 Đã cập nhật nhật ký chăm sóc hôm nay cho **${activePlotNow.name}**:')
        ..writeln(updatedDescriptions.join('\n'));

      if (remaining.isEmpty) {
        buf.writeln(
            '\n🎉 Tuyệt vời! Bạn đã hoàn thành đủ **4/4 hạng mục** chăm sóc hôm nay.');
      } else {
        buf.writeln(
            '\n📋 **Còn ${remaining.length} việc chưa làm hôm nay:** ${remaining.map((t) => t.shortLabelVi).join(', ')}.');
        buf.writeln(
            '👉 Gợi ý tiếp theo: ${_adviceForCareTask(remaining.first, report, weather)}');
      }

      return AiAgentResponse(
        replyText: buf.toString().trim(),
        executedActions: executed,
      );
    }

    // 6. Hỏi việc hôm nay cần làm gì / chưa làm gì
    if (_matchesAny(q, [
      'hom nay can lam gi',
      'chua lam gi',
      'viec hom nay',
      'con viec gi',
      'can lam gi',
      'nhat ky',
      'checklist',
    ])) {
      final report = analyzePlot(
        plot: plot,
        library: library,
        weather: weather,
        timeBlockIndex: resolvedBlock,
      );
      final log = farmController.todayCareLog;
      final remaining = log.remainingTasks;
      final buf = StringBuffer()
        ..writeln(
            '📋 **Tiến độ chăm sóc hôm nay (${log.completedCount}/4 việc) — ${plot.name}:**');
      for (final task in CareTaskType.values) {
        final done = log.isDone(task);
        buf.writeln(
            '${done ? '✅' : '⬜'} **${task.labelVi}**${done ? ' (Đã xong)' : ''}');
      }
      if (remaining.isEmpty) {
        buf.writeln(
            '\n🎉 Mảnh vườn đã hoàn tất toàn bộ hạng mục hôm nay! Bạn chỉ cần theo dõi thời tiết (${weather.temperatureC.toStringAsFixed(1)}°C, ẩm ${weather.humidityPct}%).');
      } else {
        buf.writeln('\n💡 **Giải pháp gợi ý cho các việc còn lại:**');
        for (final task in remaining) {
          buf.writeln(
              '• **${task.shortLabelVi}:** ${_adviceForCareTask(task, report, weather)}');
        }
      }
      return AiAgentResponse(replyText: buf.toString().trim());
    }

    // 7. Fallback về hỏi đáp nông học chuyên sâu
    final report = analyzePlot(
      plot: plot,
      library: library,
      weather: weather,
      timeBlockIndex: resolvedBlock,
    );
    final answer = answerQuestion(
      question: message,
      plot: plot,
      report: report,
      library: library,
      weather: weather,
    );
    return AiAgentResponse(replyText: answer);
  }

  bool _matchesAny(String normalized, List<String> keywords) {
    for (final kw in keywords) {
      if (normalized.contains(kw)) return true;
    }
    return false;
  }

  FarmPlotBed _findTargetBedForDeletion(String q, List<FarmPlotBed> beds) {
    final indexMatch = RegExp(r'luong\s*(\d+)').firstMatch(q);
    if (indexMatch != null) {
      final idx = (int.tryParse(indexMatch.group(1) ?? '') ?? 1) - 1;
      if (idx >= 0 && idx < beds.length) {
        return beds[idx];
      }
    }
    for (final bed in beds) {
      final nameNorm = normalizeVietnamese(bed.cropNameVi);
      final bedNameNorm = normalizeVietnamese(bed.bedName);
      if ((nameNorm.isNotEmpty && q.contains(nameNorm)) ||
          (bedNameNorm.isNotEmpty && q.contains(bedNameNorm))) {
        return bed;
      }
    }
    return beds.last;
  }

  AgriCrop? _findCropByQuery(String normalizedQuery, List<AgriCrop> crops) {
    if (normalizedQuery.isEmpty) return null;
    AgriCrop? bestMatch;
    int bestLen = 0;
    for (final crop in crops) {
      final nameNorm = normalizeVietnamese(crop.nameVi);
      final idNorm = normalizeVietnamese(crop.id.replaceAll('_', ' '));
      if (nameNorm.isNotEmpty &&
          (normalizedQuery.contains(nameNorm) ||
              nameNorm.contains(normalizedQuery))) {
        if (nameNorm.length > bestLen) {
          bestLen = nameNorm.length;
          bestMatch = crop;
        }
      } else if (idNorm.isNotEmpty && normalizedQuery.contains(idNorm)) {
        if (idNorm.length > bestLen) {
          bestLen = idNorm.length;
          bestMatch = crop;
        }
      }
    }
    return bestMatch;
  }

  CultivationMode? _detectCultivationModeSwitch(String q) {
    final isAction = _matchesAny(q, [
      'chuyen',
      'doi',
      'chon',
      'dat',
      'sang',
      'bat',
      'che do',
    ]);
    if (q == 'xen canh' || (isAction && q.contains('xen canh'))) {
      return CultivationMode.intercropping;
    }
    if (q == 'luan canh' || (isAction && q.contains('luan canh'))) {
      return CultivationMode.rotation;
    }
    if (q == 'don canh' || (isAction && q.contains('don canh'))) {
      return CultivationMode.monoculture;
    }
    return null;
  }

  int? _detectTimeBlockSwitch(String q) {
    if (_matchesAny(q, ['khoi sang', 'khoi 1', 'sang som'])) return 1;
    if (_matchesAny(q, ['khoi trua', 'khoi 2', 'trua nang'])) return 2;
    if (_matchesAny(q, ['khoi chieu', 'khoi 3', 'chieu mat'])) return 3;
    if (_matchesAny(q, ['khoi dem', 'khoi 4', 'ban dem'])) return 4;
    return null;
  }

  Map<CareTaskType, bool> _detectCareTaskUpdates(String q) {
    final result = <CareTaskType, bool>{};

    // Kiểm tra bỏ đánh dấu (false) trước
    if (_matchesAny(q, ['chua tuoi', 'huy tuoi', 'bo tuoi', 'khong tuoi'])) {
      result[CareTaskType.watering] = false;
    }
    if (_matchesAny(q, ['chua bon', 'huy bon', 'bo bon'])) {
      result[CareTaskType.fertilizing] = false;
    }
    if (_matchesAny(q, [
      'chua xit',
      'chua phun',
      'chua lam co',
      'huy xit',
      'huy phun',
    ])) {
      result[CareTaskType.pestControl] = false;
    }
    if (_matchesAny(q, [
      'chua do ph',
      'chua do ec',
      'chua kiem tra ph',
      'chua kiem tra ec',
      'huy do ph',
    ])) {
      result[CareTaskType.phEcCheck] = false;
    }

    // Kiểm tra hoàn thành (true) nếu chưa bị gắn false
    if (!result.containsKey(CareTaskType.watering) &&
        _matchesAny(q, [
          'tuoi roi',
          'da tuoi',
          'vua tuoi',
          'moi tuoi',
          'tuoi xong',
          'tuoi nuoc roi',
        ])) {
      result[CareTaskType.watering] = true;
    }

    if (!result.containsKey(CareTaskType.fertilizing) &&
        _matchesAny(q, [
          'bon phan roi',
          'da bon',
          'vua bon',
          'moi bon',
          'bon xong',
          'bon roi',
        ])) {
      result[CareTaskType.fertilizing] = true;
    }

    if (!result.containsKey(CareTaskType.pestControl) &&
        _matchesAny(q, [
          'xit thuoc roi',
          'phun thuoc roi',
          'lam co roi',
          'da xit',
          'da phun',
          'da lam co',
          'vua xit',
          'vua phun',
          'xit thuoc',
          'phun sau',
          'phun thuoc xong',
          'lam co xong',
        ])) {
      result[CareTaskType.pestControl] = true;
    }

    if (!result.containsKey(CareTaskType.phEcCheck) &&
        _matchesAny(q, [
          'do ph roi',
          'do ec roi',
          'kiem tra ec roi',
          'kiem tra ph roi',
          'da do ph',
          'da do ec',
          'da kiem tra ph',
          'da kiem tra ec',
          'vua do ph',
          'vua do ec',
        ])) {
      result[CareTaskType.phEcCheck] = true;
    }

    return result;
  }

  String _adviceForCareTask(
    CareTaskType task,
    AiFarmReport report,
    WeatherAdvisory weather,
  ) {
    final opt = report.optimizationResult;
    switch (task) {
      case CareTaskType.watering:
        if (opt.isNightShutdown) {
          return 'Đang ở Khối 4 (Ban đêm), nên ngắt van cấp dịch để tránh ngập úng rễ; hẹn tưới lại vào sáng sớm 06:00.';
        }
        return 'Tưới theo chế độ tối ưu tại pH ${opt.singleBarycenter.ph.toStringAsFixed(2)}, EC ${opt.singleBarycenter.ec.toStringAsFixed(2)} mS/cm (${weather.sprayStatus.toLowerCase()}).';
      case CareTaskType.fertilizing:
        if (report.fertilizerRecommendations.isNotEmpty) {
          final top = report.fertilizerRecommendations.first;
          final kg = (top.recommendedGrams / 1000).toStringAsFixed(2);
          return 'Ưu tiên ${top.fertilizer.name} khoảng $kg kg cho ${report.totalPlants} cây.';
        }
        return 'Cân đối NPK (N ${report.totalNGrams.toStringAsFixed(0)}g • P ${report.totalPGrams.toStringAsFixed(0)}g • K ${report.totalKGrams.toStringAsFixed(0)}g).';
      case CareTaskType.pestControl:
        return 'Nguy cơ nấm bệnh ${weather.fungalRiskLevel}: ${weather.fungalAlert}';
      case CareTaskType.phEcCheck:
        return 'Kiểm tra cảm biến bể 100 đảm bảo pH ~${opt.singleBarycenter.ph.toStringAsFixed(2)} và EC không vượt ngưỡng an toàn rễ (${opt.singleBarycenter.ec.toStringAsFixed(2)} mS/cm).';
    }
  }

  AgriCropStage? _findStage(AgriCrop? crop, String stageCode) {
    if (crop == null || crop.stages.isEmpty) return null;
    for (final s in crop.stages) {
      if (s.stageCode == stageCode) return s;
    }
    return crop.stages.first;
  }

  List<FertilizerDoseRecommendation> _recommendFertilizers({
    required AgriLibraryController library,
    required List<String> preferredIds,
    required Set<String> stageCodes,
    required double totalN,
    required double totalP,
    required double totalK,
    required double totalOrganic,
  }) {
    final candidates = <MarketFertilizer>[];
    if (preferredIds.isNotEmpty) {
      candidates.addAll(library.fertilizersForIds(preferredIds));
    }
    for (final code in stageCodes) {
      for (final f in library.fertilizersForStage(code)) {
        if (!candidates.any((c) => c.id == f.id)) {
          candidates.add(f);
        }
      }
    }
    if (candidates.isEmpty) {
      candidates.addAll(library.fertilizers.take(3));
    }

    final totalNpkNeeded = totalN + totalP + totalK;
    return candidates.take(3).map((f) {
      final pctSum = f.nPct + f.pPct + f.kPct;
      double grams;
      String reason;
      if (pctSum <= 0.1) {
        grams = totalOrganic > 0 ? totalOrganic * 0.5 : 500.0;
        reason = 'Bổ sung hữu cơ & cải tạo hệ vi sinh vùng rễ.';
      } else {
        grams = (totalNpkNeeded / (pctSum / 100.0)) * 0.45;
        reason =
            'Cân đối tỷ lệ ${f.npkLabel} phù hợp giai đoạn sinh trưởng hiện tại.';
      }
      return FertilizerDoseRecommendation(
        fertilizer: f,
        recommendedGrams: double.parse(grams.clamp(50.0, 500000.0).toStringAsFixed(0)),
        reason: reason,
      );
    }).toList();
  }

  List<CompatibilityAlert> _checkCompatibility({
    required FarmPlot plot,
    required AgriLibraryController library,
  }) {
    final alerts = <CompatibilityAlert>[];
    final seenPairs = <String>{};

    // Thu thập toàn bộ cây trồng (gồm cả cây chủ lực và cây xen trên cùng luống)
    final allEntries = <(String bedId, String bedLabel, IntercropEntry entry)>[];
    for (int i = 0; i < plot.beds.length; i++) {
      final bed = plot.beds[i];
      final label =
          bed.bedName.trim().isNotEmpty ? bed.bedName.trim() : 'Luống ${i + 1}';
      for (final entry in bed.allCrops) {
        allEntries.add((bed.id, label, entry));
      }
    }

    // Kiểm tra xen canh (cả trên cùng 1 luống và giữa các luống hiện tại)
    for (int i = 0; i < allEntries.length; i++) {
      final itemA = allEntries[i];
      final entryA = itemA.$3;
      final cropA = library.findCropById(entryA.cropId);
      if (cropA == null) continue;
      final badCompNorm =
          cropA.companionCrops.bad.map(normalizeVietnamese).toList();
      final goodCompNorm =
          cropA.companionCrops.good.map(normalizeVietnamese).toList();

      for (int j = i + 1; j < allEntries.length; j++) {
        final itemB = allEntries[j];
        final entryB = itemB.$3;
        if (entryA.cropId == entryB.cropId) continue;

        final sameBed = itemA.$1 == itemB.$1;
        final pairIds = [entryA.cropId, entryB.cropId]..sort();
        final pairKey = '${pairIds[0]}_${pairIds[1]}_${sameBed ? 'same' : 'diff'}';
        if (seenPairs.contains(pairKey)) continue;
        seenPairs.add(pairKey);

        final nameBNorm = normalizeVietnamese(entryB.cropNameVi);
        final isBad = badCompNorm.any(
          (b) => b.isNotEmpty && (b.contains(nameBNorm) || nameBNorm.contains(b)),
        );
        if (isBad) {
          alerts.add(
            CompatibilityAlert(
              severity: 'warning',
              title: sameBed
                  ? 'Xung đột xen canh chung luống (${itemA.$2}): ${entryA.cropNameVi} × ${entryB.cropNameVi}'
                  : 'Xung đột xen canh: ${entryA.cropNameVi} × ${entryB.cropNameVi}',
              detail: sameBed
                  ? 'Hai loại cây này trồng trực tiếp trên cùng một luống dễ cạnh tranh rễ và lây chéo sâu bệnh. Nên tách riêng luống hoặc thay bằng cây tương hỗ.'
                  : 'Hai loại cây này dễ cạnh tranh dinh dưỡng hoặc lây chéo sâu bệnh khi trồng sát nhau. Nên tách luống hoặc luân canh khác vụ.',
            ),
          );
          continue;
        }

        final isGood = goodCompNorm.any(
          (g) => g.isNotEmpty && (g.contains(nameBNorm) || nameBNorm.contains(g)),
        );
        if (isGood) {
          alerts.add(
            CompatibilityAlert(
              severity: 'good',
              title: sameBed
                  ? 'Xen canh chung luống rất tốt (${itemA.$2}): ${entryA.cropNameVi} + ${entryB.cropNameVi}'
                  : 'Xen canh hỗ trợ tốt: ${entryA.cropNameVi} + ${entryB.cropNameVi}',
              detail: sameBed
                  ? 'Cặp cây trồng xen trên cùng luống hỗ trợ nhau xua đuổi sâu bệnh và tận dụng không gian tầng tán.'
                  : 'Cặp cây tương hỗ giúp xua đuổi côn trùng và tối ưu không gian tán lá.',
            ),
          );
        }
      }
    }

    // Kiểm tra xung đột luân canh giữa 2 vụ liên tiếp
    for (int i = 0; i < plot.rotationPlan.length - 1; i++) {
      final cur = plot.rotationPlan[i];
      final next = plot.rotationPlan[i + 1];
      final cropCur = library.findCropById(cur.cropId);
      if (cropCur == null) continue;
      final badRotNorm =
          cropCur.cropRotation.bad.map(normalizeVietnamese).toList();
      final nextNameNorm = normalizeVietnamese(next.cropNameVi);

      final isBadRot = cur.cropId == next.cropId ||
          badRotNorm.any(
            (b) =>
                b.isNotEmpty &&
                (b.contains(nextNameNorm) || nextNameNorm.contains(b)),
          );
      if (isBadRot) {
        alerts.add(
          CompatibilityAlert(
            severity: 'warning',
            title:
                'Xung đột luân canh: ${cur.seasonName} (${cur.cropNameVi}) → ${next.seasonName} (${next.cropNameVi})',
            detail:
                'Trồng nối tiếp cây cùng họ dễ tích tụ nấm bệnh và tuyến trùng trong đất. Nên chèn 1 vụ cây họ Đậu ở giữa.',
          ),
        );
      }
    }

    return alerts;
  }
}
