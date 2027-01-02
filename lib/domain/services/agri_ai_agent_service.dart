import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../core/utils/ai_text_formatter.dart';
import '../../core/utils/vietnamese_text.dart';
import '../../core/utils/voice_assistant_helper.dart';
import '../../data/datasources/remote/agro_api_client.dart';
import '../../data/datasources/remote/http_transport.dart';
import '../../data/models/agri_models.dart';
import '../../data/models/farm_plot_models.dart';
import '../../presentation/state/agri_library_controller.dart';
import '../../presentation/state/farm_plot_controller.dart';
import '../entities/climate_condition.dart';
import '../entities/crop_bed.dart';
import '../entities/optimization_result.dart';
import '../entities/time_block_config.dart';
import '../usecases/calculate_farm_nutrition_usecase.dart';
import 'adaptive_feeding_schedule_service.dart';
import 'fertilizer_substitution_service.dart';
import 'nutrition_deviation_engine.dart';
import 'tank_mix_compatibility_service.dart';

/// Callback gọi API AI Chat (cho phép thay thế trong unit test).
typedef AiChatInvoker = Future<Map<String, dynamic>?> Function({
  required String message,
  required List<Map<String, String>> history,
  required Map<String, dynamic> appContext,
});

/// Callback gửi HTTP JSON cho chế độ gọi trực tiếp Gemini trên điện thoại
/// (cho phép inject mock HTTP trong unit test không cần mạng thật).
typedef DirectHttpJsonRequester = Future<Map<String, dynamic>?> Function({
  required String method,
  required String url,
  Map<String, dynamic>? body,
  Map<String, String>? headers,
  Duration timeout,
});

class _DirectGeminiCacheEntry {
  final DateTime expiresAt;
  final Map<String, dynamic> response;

  const _DirectGeminiCacheEntry({
    required this.expiresAt,
    required this.response,
  });
}

/// Hành động tự động đã được Trợ lý AI thực thi trực tiếp trên dữ liệu vườn
/// (có nút Hoàn tác cho thay đổi dữ liệu, hoặc Mở lại cho điều hướng màn hình).
class AiExecutedAction {
  final String actionId;
  final String label;
  final Future<void> Function() undo;
  final String actionButtonLabel;
  final bool isNavigation;

  const AiExecutedAction({
    required this.actionId,
    required this.label,
    required this.undo,
    this.actionButtonLabel = 'Hoàn tác',
    this.isNavigation = false,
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
  final String providerLabel;
  final String? navigatedScreenLabel;

  const AiAgentResponse({
    required this.replyText,
    this.executedActions = const [],
    this.pendingConfirmation,
    this.providerLabel = AgriAiAgentService.localProviderLabel,
    this.navigatedScreenLabel,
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
  static const String localProviderLabel = 'AgriLib Local Engine (Offline)';
  static const int _maxHistoryTurns = 6;
  static const int _maxHistoryTextChars = 320;

  static const String _directGeminiApiKey =
      String.fromEnvironment('GEMINI_API_KEY');
  static const String _directGeminiModel = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-2.5-flash',
  );
  static const String _directGeminiFallbackModel = String.fromEnvironment(
    'GEMINI_FALLBACK_MODEL',
    defaultValue: 'gemini-2.5-flash-lite',
  );
  static const Duration _directGeminiCacheTtl = Duration(seconds: 300);
  static const int _directGeminiCacheMaxEntries = 128;

  static final Map<String, _DirectGeminiCacheEntry> _directGeminiCache =
      <String, _DirectGeminiCacheEntry>{};

  /// Xóa toàn bộ bộ nhớ đệm TTL trong RAM của chế độ gọi trực tiếp Gemini
  /// (hữu ích cho unit test).
  @visibleForTesting
  static void clearDirectGeminiCache() {
    _directGeminiCache.clear();
  }

  static const Map<String, String> availableAppScreens = {
    'farm_tab': 'Trang trại',
    'map_picker': 'Bản đồ đo diện tích',
    'nutrition_calc': 'Tính phân bón & pH/EC',
    'fertilizer_sub': 'Quy đổi phân bón sẵn có',
    'tank_mix': 'Kiểm tra tương kỵ pha phân',
    'feeding_calendar': 'Lịch bón phân co giãn',
    'economics_calc': 'Tính kinh tế mùa vụ',
    'dosage_calc': 'Tính liều lượng bình phun',
    'symptom_checker': 'Chẩn đoán sâu bệnh',
    'library': 'Thư viện cây trồng & dịch hại',
    'cultivation_tips': 'Mẹo canh tác',
    'news': 'Tin tức nông vụ',
    'community': 'Cộng đồng nhà nông',
  };

  final CalculateFarmNutritionUseCase _nutritionUseCase;
  final AgroApiClient _apiClient;
  final AiChatInvoker? _aiChatInvoker;
  final NutritionDeviationEngine _deviationEngine;
  final TankMixCompatibilityService _tankMixService;
  final FertilizerSubstitutionService _substitutionService;
  final AdaptiveFeedingScheduleService? _feedingScheduleService;
  final DirectHttpJsonRequester? _directHttpRequester;
  final String? _directApiKeyOverride;
  final String? _directPrimaryModelOverride;
  final String? _directFallbackModelOverride;
  final DateTime Function()? _clock;

  const AgriAiAgentService({
    CalculateFarmNutritionUseCase nutritionUseCase =
        const CalculateFarmNutritionUseCase(),
    AgroApiClient apiClient = const AgroApiClient(),
    AiChatInvoker? aiChatInvoker,
    NutritionDeviationEngine deviationEngine = const NutritionDeviationEngine(),
    TankMixCompatibilityService tankMixService =
        const TankMixCompatibilityService(),
    FertilizerSubstitutionService substitutionService =
        const FertilizerSubstitutionService(),
    AdaptiveFeedingScheduleService? feedingScheduleService,
    DirectHttpJsonRequester? directHttpRequester,
    @visibleForTesting String? directApiKeyOverride,
    @visibleForTesting String? directPrimaryModelOverride,
    @visibleForTesting String? directFallbackModelOverride,
    @visibleForTesting DateTime Function()? clock,
  })  : _nutritionUseCase = nutritionUseCase,
        _apiClient = apiClient,
        _aiChatInvoker = aiChatInvoker,
        _deviationEngine = deviationEngine,
        _tankMixService = tankMixService,
        _substitutionService = substitutionService,
        _feedingScheduleService = feedingScheduleService,
        _directHttpRequester = directHttpRequester,
        _directApiKeyOverride = directApiKeyOverride,
        _directPrimaryModelOverride = directPrimaryModelOverride,
        _directFallbackModelOverride = directFallbackModelOverride,
        _clock = clock;

  AdaptiveFeedingScheduleService get _effectiveFeedingScheduleService =>
      _feedingScheduleService ??
      AdaptiveFeedingScheduleService(aiAgentService: this);

  String get _effectiveDirectGeminiApiKey =>
      (_directApiKeyOverride ?? _directGeminiApiKey).trim();

  String get _effectiveDirectPrimaryModel {
    final model = (_directPrimaryModelOverride ?? _directGeminiModel).trim();
    return model.isNotEmpty ? model : 'gemini-2.5-flash';
  }

  String get _effectiveDirectFallbackModel {
    final model =
        (_directFallbackModelOverride ?? _directGeminiFallbackModel).trim();
    return model.isNotEmpty ? model : 'gemini-2.5-flash-lite';
  }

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
    final raw = _answerQuestionRaw(
      question: question,
      plot: plot,
      report: report,
      library: library,
      weather: weather,
    );
    return AiTextFormatter.sanitizePlainText(raw);
  }

  String _answerQuestionRaw({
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
            '[NHU CẦU NPK] Ước tính cho ${plot.name} (${report.totalPlants} cây):')
        ..writeln(
            '• Đạm (N): ${report.totalNGrams.toStringAsFixed(0)} g | Lân (P₂O₅): ${report.totalPGrams.toStringAsFixed(0)} g | Kali (K₂O): ${report.totalKGrams.toStringAsFixed(0)} g')
        ..writeln(
            '• Hữu cơ cải tạo đất: ${(report.totalOrganicGrams / 1000).toStringAsFixed(1)} kg');
      if (report.fertilizerRecommendations.isNotEmpty) {
        buf.writeln('\nKhuyến nghị phân bón thị trường Việt Nam:');
        for (final rec in report.fertilizerRecommendations) {
          final kg = (rec.recommendedGrams / 1000).toStringAsFixed(2);
          buf.writeln(
              '• ${rec.fertilizer.name} (${rec.fertilizer.npkLabel}): khoảng $kg kg — ${rec.reason}');
        }
      }
      buf.writeln('\nNguồn: FAO EcoCrop · Optimal Transport');
      return buf.toString().trim();
    }

    // 2. Câu hỏi về pH / EC / tưới / khối giờ / vận tải tối ưu
    if (RegExp(r'\b(ph|ec)\b').hasMatch(q) ||
        q.contains('tuoi') ||
        q.contains('khoi gio') ||
        q.contains('chay re')) {
      if (opt.isNightShutdown) {
        return '[TỐI ƯU pH/EC] Đang ở Khối 4 (${report.timeBlock.timeRange}): Hệ thống đưa trọng số phạt (w_low, w_high) về (0, 0), ngắt hoàn toàn các van 107–110 và xả sạch đường ống để tránh ngập úng rễ và nấm bệnh ban đêm.\n\nNguồn: Optimal Transport';
      }
      final modeText = opt.isMultiBarycenterActive
          ? 'Đa tâm động Wasserstein (${opt.clusters.length} cụm cuốn chiếu & bơm bù vi phân)'
          : 'Đơn tâm toàn cục (1 lần pha duy nhất)';
      final clusterLines = opt.clusters
          .map((c) =>
              '• Cụm ${c.clusterId}: pH ${c.phStar.toStringAsFixed(2)}, EC ${c.ecStar.toStringAsFixed(2)} mS/cm (${c.beds.length} luống)')
          .join('\n');
      return '[TỐI ƯU pH/EC] Phối trộn tối ưu (${report.timeBlock.name} — ${report.timeBlock.timeRange}):\n'
          '• Chế độ: $modeText\n'
          '• Hàng rào bảo vệ rễ: w_high = ${opt.effectiveWHigh.toStringAsFixed(1)} >> w_low = ${opt.effectiveWLow.toStringAsFixed(1)} (kịch bản: ${report.climate.scenario.label})\n'
          '$clusterLines\n'
          '• Tiết kiệm ước tính: ${opt.costSavings.savedCleanWaterLiters.toStringAsFixed(0)} L nước & ${opt.costSavings.savedElectricityWh.toStringAsFixed(0)} Wh điện.\n\n'
          'Nguồn: Optimal Transport · Open-Meteo';
    }

    // 3. Câu hỏi về thời tiết / mưa / nắng / phun thuốc
    if (q.contains('thoi tiet') ||
        q.contains('mua') ||
        q.contains('nang') ||
        q.contains('phun') ||
        q.contains('gio')) {
      return '[THỜI TIẾT NÔNG VỤ] Dữ liệu thực địa tại ${weather.locationName}:\n'
          '• Nhiệt độ: ${weather.temperatureC.toStringAsFixed(1)}°C | Ẩm độ: ${weather.humidityPct}% | Gió: ${weather.windSpeedKmh.toStringAsFixed(1)} km/h | Xác suất mưa: ${weather.rainProbabilityPct}% (${weather.conditionVi})\n'
          '• Cửa sổ phun tưới: ${weather.sprayStatus} — ${weather.sprayAdvice}\n'
          '• Cảnh báo nấm bệnh (${weather.fungalRiskLevel}): ${weather.fungalAlert}\n\n'
          'Nguồn: Open-Meteo';
    }

    // 4. Câu hỏi về xen canh / luân canh / trồng chung / tương thích
    if (q.contains('xen canh') ||
        q.contains('luan canh') ||
        q.contains('trong chung') ||
        q.contains('tuong thich') ||
        q.contains('xung dot')) {
      if (report.compatibilityAlerts.isEmpty) {
        return '[SO SÁNH CÂY TRỒNG] Mảnh vườn ${plot.name} hiện chưa phát hiện xung đột xen canh hoặc luân canh. Duy trì luân canh với cây họ Đậu sau mỗi vụ cây ăn quả để phục hồi đạm sinh học.\n\nNguồn: FAO EcoCrop';
      }
      final lines = report.compatibilityAlerts
          .map((a) =>
              '${a.severity == 'warning' ? '[CẢNH BÁO]' : '[AN TOÀN]'} ${a.title}: ${a.detail}')
          .join('\n');
      return '[SO SÁNH CÂY TRỒNG] Đánh giá Xen canh & Luân canh (${plot.cultivationMode.labelVi}):\n$lines\n\nNguồn: FAO EcoCrop';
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
            final eppo = d.eppoCode != null && d.eppoCode!.isNotEmpty
                ? ' · EPPO: ${d.eppoCode}'
                : '';
            relatedDiseases.add(
                '• ${d.nameVi} (${d.agentType}$eppo): ${d.shortSymptom}');
          }
        }
      }
      final diseaseText = relatedDiseases.isNotEmpty
          ? relatedDiseases.take(4).join('\n')
          : '• Hiện chưa ghi nhận dịch hại đặc thù; duy trì kiểm tra mặt dưới lá vào sáng sớm.';
      return '[CHẨN ĐOÁN EPPO] Phòng trừ dịch hại cho ${plot.name} (Nguy cơ nấm: ${weather.fungalRiskLevel}):\n'
          '$diseaseText\n'
          '• Khuyến nghị: ${weather.fungalAlert}\n\n'
          'Nguồn: EPPO Global Database · Open-Meteo';
    }

    // Mặc định: Tóm tắt toàn cảnh mảnh vườn
    return '[HỒ SƠ FAO] Tổng quan mảnh vườn ${plot.name} (${plot.areaM2.toStringAsFixed(0)} m², ${report.totalPlants} cây, ${plot.cultivationMode.labelVi}):\n'
        '• Dinh dưỡng tối ưu: ${report.summaryHeadline}\n'
        '• Tổng NPK ước tính: N ${report.totalNGrams.toStringAsFixed(0)}g · P ${report.totalPGrams.toStringAsFixed(0)}g · K ${report.totalKGrams.toStringAsFixed(0)}g\n'
        '• Thời tiết: ${weather.temperatureC.toStringAsFixed(1)}°C, ẩm ${weather.humidityPct}%, phun tưới ${weather.sprayStatus}.\n'
        'Các tác vụ hỗ trợ ngoại tuyến: kiểm tra tương kỵ pha phân, quy đổi phân sẵn có, chẩn đoán EPPO, lịch bón co giãn, tính bình phun 16L, dự toán kinh tế, tra cứu hồ sơ FAO và so sánh cây trồng.\n\n'
        'Nguồn: FAO EcoCrop · Optimal Transport · Open-Meteo';
  }

  /// Xử lý tin nhắn người dùng theo kiến trúc **Hybrid Local-First (3 Tầng, tối ưu quota 0đ)**:
  /// 1. Chuẩn hóa lỗi giọng nói tiếng Việt (`VoiceAssistantHelper.normalizeVietnameseSpeech`)
  ///    và phát hiện sự cố lệch dinh dưỡng bằng [NutritionDeviationEngine].
  /// 2. **Tầng 1 (Local-First — 0 gọi Gemini API):** Lệnh đơn ý định và chuỗi đa ý định
  ///    (cập nhật chăm sóc, chuyển giai đoạn, sửa số cây/diện tích, trồng xen, ghi chú luống,
  ///    tạo vườn mới, đổi chế độ/khối giờ, điều hướng, xác nhận xóa) thực thi cục bộ kèm Hoàn tác.
  /// 3. **Tầng 1.5 (Offline Scientific Solvers — 0 gọi Gemini API):** Giải trực tiếp 6 bài toán
  ///    nông học (Tương kỵ Tank-Mix, Quy đổi phân NNLS, Chẩn đoán EPPO 40 bệnh, Lịch bón co giãn,
  ///    Tính bình phun & Kinh tế, Hồ sơ FAO 25 cây & So sánh đa tâm OT).
  /// 4. **Tầng 2 (Gemini AI qua Backend/Direct):** Sự cố lệch dinh dưỡng (kèm `nutritionDeviation`)
  ///    hoặc câu hỏi tư vấn mở.
  /// 5. **Tầng 3 (Offline Fallback — 0đ):** Phác đồ phục hồi [NutritionDeviationEngine]
  ///    hoặc bộ giải khoa học / hỏi đáp nội bộ.
  Future<AiAgentResponse> processUserMessage({
    required String message,
    required FarmPlot plot,
    required FarmPlotController farmController,
    required AgriLibraryController library,
    required WeatherAdvisory weather,
    int? timeBlockIndex,
    List<Map<String, String>> history = const [],
    void Function(int blockIndex)? onChangeTimeBlock,
    void Function(String screenId, {String? query})? onNavigateScreen,
    bool useRemoteAi = true,
  }) async {
    final normalizedSpeech =
        VoiceAssistantHelper.normalizeVietnameseSpeech(message);
    final effectiveMessage =
        normalizedSpeech.isNotEmpty ? normalizedSpeech : message.trim();
    final q = normalizeVietnamese(effectiveMessage);
    final resolvedBlock =
        (timeBlockIndex ?? detectCurrentTimeBlock()).clamp(0, 4);

    final report = analyzePlot(
      plot: plot,
      library: library,
      weather: weather,
      timeBlockIndex: resolvedBlock,
    );

    final deviation = _deviationEngine.analyze(
      message: effectiveMessage,
      plot: plot,
      report: report,
      library: library,
      weather: weather,
      timeBlock: report.timeBlock,
    );

    // TẦNG 1: Hybrid Local-First — thực thi ngay cục bộ (0 Gemini API calls)
    if (deviation == null) {
      if (!q.contains('tu van')) {
        final multiResp = await _tryExecuteMultiIntentLocalCommands(
          effectiveMessage: effectiveMessage,
          plot: plot,
          farmController: farmController,
          library: library,
          weather: weather,
          report: report,
          resolvedBlock: resolvedBlock,
          onChangeTimeBlock: onChangeTimeBlock,
          onNavigateScreen: onNavigateScreen,
        );
        if (multiResp != null) {
          return _sanitizeResponse(multiResp);
        }
      }

      if (_isClearSingleIntentLocalCommand(
        q: q,
        effectiveMessage: effectiveMessage,
        library: library,
        onChangeTimeBlock: onChangeTimeBlock,
      )) {
        final localResp = await _tryExecuteLocalCommand(
          q: q,
          effectiveMessage: effectiveMessage,
          plot: plot,
          farmController: farmController,
          library: library,
          weather: weather,
          report: report,
          resolvedBlock: resolvedBlock,
          onChangeTimeBlock: onChangeTimeBlock,
          onNavigateScreen: onNavigateScreen,
        );
        if (localResp != null) {
          return _sanitizeResponse(localResp);
        }
      }

      // TẦNG 1.5: 6 bộ giải khoa học nông học thuần Dart (0đ, 0 gọi Gemini)
      if (!q.contains('tu van')) {
        final domainResp = _tryExecuteLocalDomainQuery(
          q: q,
          effectiveMessage: effectiveMessage,
          plot: plot,
          farmController: farmController,
          library: library,
          weather: weather,
          report: report,
        );
        if (domainResp != null) {
          return _sanitizeResponse(domainResp);
        }
      }
    }

    // TẦNG 2: Điều phối qua Gemini AI (Backend proxy -> trực tiếp GEMINI_API_KEY)
    // với appContext nén gọn & history giới hạn 6 lượt gần nhất.
    if (useRemoteAi) {
      final appContext = _buildAppContext(
        plot: plot,
        farmController: farmController,
        report: report,
        weather: weather,
        deviation: deviation,
      );
      final trimmedHistory = _trimHistory(history);
      final remoteRes = await _requestGeminiResponse(
        message: effectiveMessage,
        history: trimmedHistory,
        appContext: appContext,
      );
      if (remoteRes != null &&
          remoteRes['requiresLocalFallback'] != true &&
          remoteRes['provider'] == 'gemini') {
        final geminiResp = await _executeGeminiResponse(
          remoteRes: remoteRes,
          plot: plot,
          farmController: farmController,
          library: library,
          report: report,
          weather: weather,
          resolvedBlock: resolvedBlock,
          deviationAnalysis: deviation,
          onChangeTimeBlock: onChangeTimeBlock,
          onNavigateScreen: onNavigateScreen,
        );
        return _sanitizeResponse(geminiResp);
      }
    }

    // TẦNG 3: Offline Fallback (0đ)
    // 3A. Nếu phát hiện sự cố lệch dinh dưỡng -> chạy phác đồ phục hồi định lượng + ghi chú có Hoàn tác
    if (deviation != null) {
      final recoveryResp = await _deviationEngine.buildOfflineRecoveryResponse(
        analysis: deviation,
        plot: plot,
        farmController: farmController,
        weather: weather,
        timeBlock: report.timeBlock,
      );
      return _sanitizeResponse(recoveryResp);
    }

    // 3B. Thử chạy lệnh nội bộ (đa ý định hoặc đơn ý định)
    final fallbackMultiCmd = await _tryExecuteMultiIntentLocalCommands(
      effectiveMessage: effectiveMessage,
      plot: plot,
      farmController: farmController,
      library: library,
      weather: weather,
      report: report,
      resolvedBlock: resolvedBlock,
      onChangeTimeBlock: onChangeTimeBlock,
      onNavigateScreen: onNavigateScreen,
    );
    if (fallbackMultiCmd != null) {
      return _sanitizeResponse(fallbackMultiCmd);
    }

    final fallbackLocalCmd = await _tryExecuteLocalCommand(
      q: q,
      effectiveMessage: effectiveMessage,
      plot: plot,
      farmController: farmController,
      library: library,
      weather: weather,
      report: report,
      resolvedBlock: resolvedBlock,
      onChangeTimeBlock: onChangeTimeBlock,
      onNavigateScreen: onNavigateScreen,
    );
    if (fallbackLocalCmd != null) {
      return _sanitizeResponse(fallbackLocalCmd);
    }

    // 3C. Thử chạy 6 bộ giải khoa học (kể cả khi có từ "tư vấn" ở chế độ offline)
    final fallbackDomainResp = _tryExecuteLocalDomainQuery(
      q: q,
      effectiveMessage: effectiveMessage,
      plot: plot,
      farmController: farmController,
      library: library,
      weather: weather,
      report: report,
    );
    if (fallbackDomainResp != null) {
      return _sanitizeResponse(fallbackDomainResp);
    }

    // 3D. Fallback về hỏi đáp nông học chuyên sâu nội bộ
    final answer = answerQuestion(
      question: effectiveMessage,
      plot: plot,
      report: report,
      library: library,
      weather: weather,
    );
    return AiAgentResponse(
      replyText: answer,
      providerLabel: localProviderLabel,
    );
  }

  /// Làm sạch triệt để mọi văn bản trong [AiAgentResponse] để không bao giờ
  /// xuất hiện ký tự markdown thô (`***`, `**`, `*`, `###`, `---`, `` ` ``).
  AiAgentResponse _sanitizeResponse(AiAgentResponse response) {
    final cleanReply = AiTextFormatter.sanitizePlainText(response.replyText);
    final cleanActions = response.executedActions
        .map(
          (a) => AiExecutedAction(
            actionId: a.actionId,
            label: AiTextFormatter.sanitizePlainText(a.label),
            undo: a.undo,
            actionButtonLabel: a.actionButtonLabel,
            isNavigation: a.isNavigation,
          ),
        )
        .toList(growable: false);
    final conf = response.pendingConfirmation;
    final cleanConf = conf == null
        ? null
        : AiPendingConfirmation(
            title: AiTextFormatter.sanitizePlainText(conf.title),
            detail: AiTextFormatter.sanitizePlainText(conf.detail),
            confirmLabel: conf.confirmLabel,
            onConfirm: conf.onConfirm,
          );
    return AiAgentResponse(
      replyText: cleanReply,
      executedActions: cleanActions,
      pendingConfirmation: cleanConf,
      providerLabel: response.providerLabel,
      navigatedScreenLabel: response.navigatedScreenLabel,
    );
  }

  /// Kiểm tra xem tin nhắn có phải một lệnh đơn ý định rõ ràng, an toàn để xử lý ngay ở Tầng 1 (0đ)
  /// hay cần đẩy lên Gemini AI / bộ giải khoa học.
  bool _isClearSingleIntentLocalCommand({
    required String q,
    required String effectiveMessage,
    required AgriLibraryController library,
    required void Function(int blockIndex)? onChangeTimeBlock,
  }) {
    if (q.isEmpty || effectiveMessage.length > 160) return false;

    final hasNote = _detectBedNote(effectiveMessage) != null;
    if (hasNote) return true;

    final hasCreatePlot = _detectCreatePlot(effectiveMessage) != null;
    if (hasCreatePlot) return true;

    final hasDelete = _isDeleteCommand(q);
    final hasStageSwitch = _detectStageSwitch(q) != null;
    final hasBedUpdate = _detectBedCountOrAreaUpdate(q) != null;
    final hasIntercropAdd = _detectAddIntercrop(q, library) != null;
    final hasAddCrop = _detectSimpleAddCrop(q, library) != null;
    final hasModeSwitch = _detectCultivationModeSwitch(q) != null;
    final hasTimeBlock =
        onChangeTimeBlock != null && _detectTimeBlockSwitch(q) != null;
    final hasCareUpdate = _detectCareTaskUpdates(q).isNotEmpty;
    final hasChecklistQuery = _isDailyChecklistQuery(q);
    final hasNav = _detectNavigationIntent(q, effectiveMessage, library) != null;

    final matchedCount = (hasDelete ? 1 : 0) +
        (hasStageSwitch ? 1 : 0) +
        (hasBedUpdate ? 1 : 0) +
        (hasIntercropAdd ? 1 : 0) +
        (hasAddCrop ? 1 : 0) +
        (hasModeSwitch ? 1 : 0) +
        (hasTimeBlock ? 1 : 0) +
        (hasCareUpdate ? 1 : 0) +
        (hasChecklistQuery ? 1 : 0) +
        (hasNav ? 1 : 0);

    if (matchedCount != 1) return false;

    if (!hasChecklistQuery && _hasOpenAdvisoryCue(q)) {
      return false;
    }

    return true;
  }

  bool _isDeleteCommand(String q) {
    return _matchesAny(q, [
      'xoa ruong',
      'xoa vuon',
      'xoa manh',
      'xoa luong',
      'huy ruong',
      'huy luong',
    ]);
  }

  ({int? count, double? areaM2, AgriCrop crop})? _detectSimpleAddCrop(
    String q,
    AgriLibraryController library,
  ) {
    if (_matchesAny(q, [
      'xen canh',
      'trong xen',
      'xen vao',
      'ghi chu',
      'tao vuon',
      'tao ruong',
      'tao manh',
    ])) {
      return null;
    }
    final addMatch = RegExp(
      r'(?:them|trong them|bo sung)\s+(\d+)\s*(?:cay|goc|bui|hat)?\s*(.+)',
    ).firstMatch(q);
    if (addMatch != null) {
      final count = int.tryParse(addMatch.group(1) ?? '') ?? 0;
      final rhs = (addMatch.group(2) ?? '').trim();
      final areaMatch = RegExp(
        r'(\d+(?:[.,]\d+)?)\s*(?:m2|m²|met\s*vuong)\b',
      ).firstMatch(rhs);
      final areaM2 = areaMatch != null
          ? double.tryParse((areaMatch.group(1) ?? '').replaceAll(',', '.'))
          : null;
      final matchedCrop = _findCropByQuery(rhs, library.crops);
      if (count > 0 && matchedCrop != null) {
        return (count: count, areaM2: areaM2, crop: matchedCrop);
      }
    }

    final addBedAreaMatch = RegExp(
      r'^(?:them|tao)\s+luong\s+(.+?)\s+(\d+(?:[.,]\d+)?)\s*(?:m2|m²|met\s*vuong)\s*$',
    ).firstMatch(q);
    if (addBedAreaMatch != null) {
      final cropQuery = (addBedAreaMatch.group(1) ?? '').trim();
      final areaM2 = double.tryParse(
        (addBedAreaMatch.group(2) ?? '').replaceAll(',', '.'),
      );
      final matchedCrop = _findCropByQuery(cropQuery, library.crops);
      if (matchedCrop != null && areaM2 != null) {
        return (count: null, areaM2: areaM2, crop: matchedCrop);
      }
    }
    return null;
  }

  bool _isDailyChecklistQuery(String q) {
    if (_matchesAny(q, [
      'hom nay can lam gi',
      'chua lam gi',
      'viec hom nay',
      'con viec gi',
      'nhat ky',
      'checklist',
    ])) {
      return true;
    }
    if (q == 'can lam gi' ||
        q == 'can lam gi?' ||
        (q.contains('can lam gi') &&
            _matchesAny(q, ['hom nay', 'viec', 'cham soc']))) {
      return true;
    }
    return false;
  }

  bool _hasOpenAdvisoryCue(String q) {
    return _matchesAny(q, [
      'tai sao',
      'vi sao',
      'phai lam sao',
      'lam the nao',
      'xu ly sao',
      'xu ly the nao',
      'khac phuc',
      'cuu cay',
      'co nen',
      'co duoc khong',
      'co sao khong',
      'tu van',
      'giai thich',
      'so sanh',
      'phan tich',
      'nhung ',
      'neu ',
      'thi sao',
      'bi vang',
      'bi heo',
      'bi chay',
      'bi thoi',
      'bi dom',
      'benh gi',
      'sau benh',
      'bon phan gi',
      'nen bon',
      'nen tuoi',
      'bao nhieu',
    ]);
  }

  ({String bedRef, String stageCode, String stageLabel})? _detectStageSwitch(
    String q,
  ) {
    final m = RegExp(
      r'^(?:chuyen|doi|cap nhat|dat)\s+(?:giai doan\s+)?luong\s+(.+?)\s+(?:sang|thanh|ve)\s+(?:giai doan\s+)?(.+?)\s*$',
    ).firstMatch(q) ??
        RegExp(
          r'^(?:chuyen|doi|cap nhat|dat)\s+(.+?)\s+(?:sang|thanh|ve)\s+giai doan\s+(.+?)\s*$',
        ).firstMatch(q);
    if (m == null) return null;
    final bedRef = (m.group(1) ?? '').trim();
    final stageRaw = (m.group(2) ?? '').trim();
    if (bedRef.isEmpty || stageRaw.isEmpty) return null;
    final stage = _parseStageCodeFromVi(stageRaw);
    if (stage == null) return null;
    return (bedRef: bedRef, stageCode: stage.$1, stageLabel: stage.$2);
  }

  (String, String)? _parseStageCodeFromVi(String raw) {
    final norm = normalizeVietnamese(raw);
    if (_matchesAny(norm, ['cay con', 'uom', 'seedling'])) {
      return ('seedling', 'Cây con');
    }
    if (_matchesAny(norm, ['sinh truong', 'phat trien', 'than la', 'vegetative'])) {
      return ('vegetative', 'Sinh trưởng');
    }
    if (_matchesAny(norm, ['ra hoa', 'tao tan', 'flowering'])) {
      return ('flowering', 'Ra hoa');
    }
    if (_matchesAny(
      norm,
      ['thu hoach', 'nuoi qua', 'dau qua', 'tao cu', 'chin', 'fruiting'],
    )) {
      return ('fruiting', 'Thu hoạch');
    }
    return null;
  }

  ({String bedRef, int? plantCount, double? areaM2})?
      _detectBedCountOrAreaUpdate(String q) {
    final m = RegExp(
      r'^(?:sua|dat|doi|cap nhat|chinh)\s+(?:lai\s+)?luong\s+(.+?)\s+(?:thanh|ve|len|xuong|con)\s+(.+?)\s*$',
    ).firstMatch(q);
    if (m == null) return null;
    final bedRef = (m.group(1) ?? '').trim();
    final rhs = (m.group(2) ?? '').trim();
    if (bedRef.isEmpty || rhs.isEmpty) return null;
    if (_parseStageCodeFromVi(rhs) != null) return null;

    final countMatch = RegExp(r'(\d+)\s*(?:cay|goc|bui)\b').firstMatch(rhs);
    final areaMatch = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(?:m2|m²|met\s*vuong)\b',
    ).firstMatch(rhs);

    final plantCount = countMatch != null
        ? int.tryParse(countMatch.group(1) ?? '')
        : null;
    final areaM2 = areaMatch != null
        ? double.tryParse((areaMatch.group(1) ?? '').replaceAll(',', '.'))
        : null;

    if ((plantCount == null || plantCount <= 0) && areaM2 == null) {
      return null;
    }
    return (
      bedRef: bedRef,
      plantCount: (plantCount != null && plantCount > 0) ? plantCount : null,
      areaM2: areaM2,
    );
  }

  ({int count, AgriCrop cropB, String bedRef})? _detectAddIntercrop(
    String q,
    AgriLibraryController library,
  ) {
    final m = RegExp(
      r'^(?:trong\s+)?xen(?:\s+canh)?\s+(\d+)\s*(?:cay|goc|bui)?\s*(.+?)\s+(?:vao|len|chung(?:\s+voi)?)\s+(?:luong\s+)?(.+?)\s*$',
    ).firstMatch(q);
    if (m == null) return null;
    final count = int.tryParse(m.group(1) ?? '') ?? 0;
    final cropBQuery = (m.group(2) ?? '').trim();
    final bedRef = (m.group(3) ?? '').trim();
    if (count <= 0 || cropBQuery.isEmpty || bedRef.isEmpty) return null;
    final cropB = _findCropByQuery(cropBQuery, library.crops);
    if (cropB == null) return null;
    return (count: count, cropB: cropB, bedRef: bedRef);
  }

  ({String bedRef, String noteText})? _detectBedNote(String effectiveMessage) {
    final trimmed = effectiveMessage.trim();
    if (trimmed.isEmpty) return null;
    int sepIdx = trimmed.indexOf(':');
    int sepLen = 1;
    if (sepIdx <= 0) {
      sepIdx = trimmed.indexOf(' - ');
      sepLen = 3;
    }
    if (sepIdx <= 0 || sepIdx + sepLen >= trimmed.length) return null;

    final leftNorm = normalizeVietnamese(trimmed.substring(0, sepIdx));
    final noteText = trimmed.substring(sepIdx + sepLen).trim();
    if (noteText.isEmpty) return null;

    final m = RegExp(
      r'^(?:them\s+)?ghi\s+chu\s+(?:cho\s+)?(?:luong\s+)?(.+?)\s*$',
    ).firstMatch(leftNorm);
    if (m == null) return null;
    final bedRef = (m.group(1) ?? '').trim();
    if (bedRef.isEmpty) return null;
    return (bedRef: bedRef, noteText: noteText);
  }

  ({String plotName, double areaM2})? _detectCreatePlot(
    String effectiveMessage,
  ) {
    final trimmed = effectiveMessage.trim();
    final m = RegExp(
      r'^(?:tạo|tao|thêm|them)\s+(?:mảnh\s+|manh\s+)?(?:vườn|vuon|ruộng|ruong|khu\s+đất|khu\s+dat)(?:\s+mới|\s+moi)?\s+(.+?)\s+(?:diện\s+tích\s+|dien\s+tich\s+)?(\d+(?:[.,]\d+)?)\s*(m2|m²|mét\s+vuông|met\s+vuong|ha)\s*$',
      caseSensitive: false,
      unicode: true,
    ).firstMatch(trimmed);
    if (m == null) return null;

    final rawName = (m.group(1) ?? '').trim();
    final rawNum = (m.group(2) ?? '').replaceAll(',', '.');
    final unit = (m.group(3) ?? 'm2').toLowerCase();
    final parsedNum = double.tryParse(rawNum);
    if (rawName.isEmpty || parsedNum == null || parsedNum <= 0) return null;

    final areaM2 = unit == 'ha' ? parsedNum * 10000.0 : parsedNum;
    if (areaM2 < 1.0 || areaM2 > 10000000.0) return null;
    return (plotName: rawName, areaM2: double.parse(areaM2.toStringAsFixed(1)));
  }

  FarmPlotBed? _resolveBedInPlot(
    String bedRef,
    List<FarmPlotBed> beds,
    AgriLibraryController library,
  ) {
    if (beds.isEmpty) return null;
    final normRef = normalizeVietnamese(bedRef)
        .replaceFirst(RegExp(r'^luong\s+'), '')
        .trim();
    if (normRef.isEmpty) return null;

    final numMatch = RegExp(r'^(\d+)$').firstMatch(normRef) ??
        RegExp(r'^(?:luong|so)\s*(\d+)$').firstMatch(normRef);
    if (numMatch != null) {
      final idx = (int.tryParse(numMatch.group(1) ?? '') ?? 1) - 1;
      if (idx >= 0 && idx < beds.length) return beds[idx];
    }

    for (final bed in beds) {
      final bName = normalizeVietnamese(bed.bedName);
      if (bName.isNotEmpty &&
          (bName == normRef ||
              bName.contains(normRef) ||
              normRef.contains(bName))) {
        return bed;
      }
    }

    final matchedCrop = _findCropByQuery(normRef, library.crops);
    for (final bed in beds) {
      final cName = normalizeVietnamese(bed.cropNameVi);
      if ((cName.isNotEmpty &&
              (cName == normRef ||
                  cName.contains(normRef) ||
                  normRef.contains(cName))) ||
          (matchedCrop != null && bed.cropId == matchedCrop.id)) {
        return bed;
      }
    }

    for (final bed in beds) {
      for (final comp in bed.companionCrops) {
        final compName = normalizeVietnamese(comp.cropNameVi);
        if ((compName.isNotEmpty &&
                (compName.contains(normRef) || normRef.contains(compName))) ||
            (matchedCrop != null && comp.cropId == matchedCrop.id)) {
          return bed;
        }
      }
    }
    return null;
  }

  String _bedDisplayTitle(FarmPlotBed bed, List<FarmPlotBed> beds) {
    final trimmed = bed.bedName.trim();
    if (trimmed.isNotEmpty) return trimmed;
    final idx = beds.indexWhere((b) => b.id == bed.id);
    final prefix = idx >= 0 ? 'Luống ${idx + 1}' : 'Luống';
    return '$prefix (${bed.cropNameVi})';
  }

  Future<void> _restoreBedFieldById(
    FarmPlotController farmController,
    String plotId,
    String bedId,
    FarmPlotBed Function(FarmPlotBed current) updater,
  ) async {
    FarmPlot? targetPlot;
    for (final p in farmController.plots) {
      if (p.id == plotId) {
        targetPlot = p;
        break;
      }
    }
    if (targetPlot == null) return;
    final updatedBeds = targetPlot.beds
        .map((b) => b.id == bedId ? updater(b) : b)
        .toList(growable: false);
    await farmController.updatePlot(targetPlot.copyWith(beds: updatedBeds));
  }

  List<String> _splitMultiIntentClauses(
    String effectiveMessage,
    AgriLibraryController library,
    void Function(int blockIndex)? onChangeTimeBlock,
  ) {
    final trimmed = effectiveMessage.trim();
    if (trimmed.isEmpty || trimmed.length > 320) return const [];

    // Không cắt ngay trên 'rồi' nếu ngay sau đó còn liên từ khác (vd: "Nay tưới rồi và ...").
    // Dùng lookahead (?=\s|;|$) thay cho \b vì chữ tiếng Việt có dấu (vd: "và") không thuộc \w.
    final splitter = RegExp(
      r'\s*;\s*|\s*,?\s+(?:đồng\s+thời|dong\s+thoi|và|va)\s+|\s*,?\s+(?:rồi|roi)(?!\s+(?:rồi|roi|và|va|đồng\s+thời|dong\s+thoi)(?=\s|;|$))\s+',
      caseSensitive: false,
      unicode: true,
    );
    final rawParts = trimmed
        .split(splitter)
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (rawParts.length < 2) return const [];

    // Hợp nhất lại nếu phần ghi chú bị tách nhầm giữa chừng.
    final merged = <String>[];
    for (final part in rawParts) {
      final partNorm = normalizeVietnamese(part);
      final isPartCommand = _canParseAsDeterministicLocalAction(
        q: partNorm,
        effectiveMessage: part,
        library: library,
        onChangeTimeBlock: onChangeTimeBlock,
      );
      if (!isPartCommand &&
          merged.isNotEmpty &&
          _detectBedNote(merged.last) != null) {
        merged[merged.length - 1] = '${merged.last} và $part';
      } else {
        merged.add(part);
      }
    }
    return merged.length >= 2 ? merged : const [];
  }

  bool _canParseAsDeterministicLocalAction({
    required String q,
    required String effectiveMessage,
    required AgriLibraryController library,
    required void Function(int blockIndex)? onChangeTimeBlock,
  }) {
    if (q.isEmpty || _hasOpenAdvisoryCue(q) && _detectBedNote(effectiveMessage) == null) {
      return false;
    }
    if (_isDeleteCommand(q)) return false; // Xóa luôn đi qua bước xác nhận riêng
    return _detectBedNote(effectiveMessage) != null ||
        _detectCreatePlot(effectiveMessage) != null ||
        _detectStageSwitch(q) != null ||
        _detectBedCountOrAreaUpdate(q) != null ||
        _detectAddIntercrop(q, library) != null ||
        _detectSimpleAddCrop(q, library) != null ||
        _detectCultivationModeSwitch(q) != null ||
        (onChangeTimeBlock != null && _detectTimeBlockSwitch(q) != null) ||
        _detectCareTaskUpdates(q).isNotEmpty ||
        _detectNavigationIntent(q, effectiveMessage, library) != null;
  }

  Future<AiAgentResponse?> _tryExecuteMultiIntentLocalCommands({
    required String effectiveMessage,
    required FarmPlot plot,
    required FarmPlotController farmController,
    required AgriLibraryController library,
    required WeatherAdvisory weather,
    required AiFarmReport report,
    required int resolvedBlock,
    void Function(int blockIndex)? onChangeTimeBlock,
    void Function(String screenId, {String? query})? onNavigateScreen,
  }) async {
    final clauses = _splitMultiIntentClauses(
      effectiveMessage,
      library,
      onChangeTimeBlock,
    );
    if (clauses.length < 2) return null;

    // Xác thực tất cả các vế đều là lệnh cục bộ hợp lệ trước khi thực thi.
    for (final clause in clauses) {
      final cq = normalizeVietnamese(clause);
      if (!_canParseAsDeterministicLocalAction(
        q: cq,
        effectiveMessage: clause,
        library: library,
        onChangeTimeBlock: onChangeTimeBlock,
      )) {
        return null;
      }
    }

    // Nếu cả câu chỉ là 1 care task lặp lại (vd: "đã đo pH và đo EC rồi"), nhường lệnh đơn.
    final wholeCare = _detectCareTaskUpdates(normalizeVietnamese(effectiveMessage));
    if (wholeCare.length == 1 && clauses.length == 2) {
      final c1Care = _detectCareTaskUpdates(normalizeVietnamese(clauses[0]));
      final c2Care = _detectCareTaskUpdates(normalizeVietnamese(clauses[1]));
      if (c1Care.length == 1 &&
          c2Care.length == 1 &&
          c1Care.keys.first == c2Care.keys.first) {
        return null;
      }
    }

    final combinedActions = <AiExecutedAction>[];
    final stepSummaries = <String>[];
    bool hasValidationRejection = false;
    String? navigatedLabel;
    int currentBlock = resolvedBlock;

    for (final clause in clauses) {
      final currentPlot = farmController.activePlot ?? plot;
      final cq = normalizeVietnamese(clause);
      final singleRes = await _tryExecuteSingleMutatingCommand(
        q: cq,
        effectiveMessage: clause,
        plot: currentPlot,
        farmController: farmController,
        library: library,
        weather: weather,
        resolvedBlock: currentBlock,
        onChangeTimeBlock: (b) {
          currentBlock = b;
          onChangeTimeBlock?.call(b);
        },
        onNavigateScreen: onNavigateScreen,
      );
      if (singleRes == null) {
        // Nếu 1 vế không tìm thấy luống/cây hợp lệ -> dừng sớm nếu chưa chạy gì.
        if (combinedActions.isEmpty && !hasValidationRejection) return null;
        stepSummaries.add('- Bỏ qua lệnh chưa khớp đối tượng: $clause');
        continue;
      }
      if (singleRes.executedActions.isEmpty &&
          singleRes.replyText.startsWith('[KHÔNG THỂ THỰC THI]')) {
        hasValidationRejection = true;
        stepSummaries.add('- ${singleRes.replyText}');
        continue;
      }
      combinedActions.addAll(singleRes.executedActions);
      stepSummaries.addAll(
        singleRes.executedActions.map((a) => '- ${a.label}'),
      );
      if (singleRes.navigatedScreenLabel != null) {
        navigatedLabel = singleRes.navigatedScreenLabel;
      }
    }

    if (combinedActions.isEmpty && hasValidationRejection) {
      return AiAgentResponse(
        replyText: stepSummaries.join('\n'),
        executedActions: const [],
        providerLabel: localProviderLabel,
      );
    }

    if (combinedActions.length < 2 && !hasValidationRejection) return null;

    final header = hasValidationRejection
        ? '[ĐÃ THỰC THI MỘT PHẦN] Kết quả chuỗi tác vụ (${combinedActions.length} thành công):'
        : '[ĐÃ THỰC THI] Đã hoàn tất chuỗi ${combinedActions.length} tác vụ liên tiếp:';

    final buf = StringBuffer()
      ..writeln(header)
      ..writeln(stepSummaries.join('\n'))
      ..writeln('\nNguồn: AgriLib Local Engine');

    return AiAgentResponse(
      replyText: buf.toString().trim(),
      executedActions: combinedActions,
      providerLabel: localProviderLabel,
      navigatedScreenLabel: navigatedLabel,
    );
  }

  Future<AiAgentResponse?> _tryExecuteLocalCommand({
    required String q,
    required String effectiveMessage,
    required FarmPlot plot,
    required FarmPlotController farmController,
    required AgriLibraryController library,
    required WeatherAdvisory weather,
    required AiFarmReport report,
    required int resolvedBlock,
    void Function(int blockIndex)? onChangeTimeBlock,
    void Function(String screenId, {String? query})? onNavigateScreen,
  }) async {
    // 1. Bảo vệ thao tác xóa nguy hiểm: xóa ruộng / xóa luống -> KHÔNG xóa ngay, trả về AiPendingConfirmation
    if (_isDeleteCommand(q)) {
      if (q.contains('luong') && plot.beds.isNotEmpty) {
        final targetBed = _findTargetBedForDeletion(q, plot.beds);
        final bedTitle = _bedDisplayTitle(targetBed, plot.beds);
        return AiAgentResponse(
          replyText:
              '[CẦN XÁC NHẬN] Yêu cầu xóa luống $bedTitle (${targetBed.totalPlantsInBed} cây) khỏi ${plot.name}. Vui lòng xác nhận bên dưới để thực hiện.',
          pendingConfirmation: AiPendingConfirmation(
            title: 'Xác nhận xóa luống',
            detail:
                'Xóa luống "$bedTitle" (${targetBed.bedAreaM2.toStringAsFixed(0)} m², ${targetBed.totalPlantsInBed} cây) khỏi mảnh vườn "${plot.name}".',
            confirmLabel: 'Xóa luống',
            onConfirm: () => farmController.removeBedFromActivePlot(targetBed.id),
          ),
          providerLabel: localProviderLabel,
        );
      }

      return AiAgentResponse(
        replyText:
            '[CẦN XÁC NHẬN] Thao tác xóa mảnh vườn ${plot.name} sẽ xóa toàn bộ luống cây và nhật ký chăm sóc của vườn này. Vui lòng xác nhận bên dưới nếu chắc chắn.',
        pendingConfirmation: AiPendingConfirmation(
          title: 'Xác nhận xóa mảnh vườn',
          detail:
              'Bạn có chắc muốn xóa mảnh vườn "${plot.name}" (${plot.areaM2.toStringAsFixed(0)} m², ${plot.totalPlants} cây)?',
          confirmLabel: 'Xóa mảnh vườn',
          onConfirm: () => farmController.deletePlot(plot.id),
        ),
        providerLabel: localProviderLabel,
      );
    }

    // 2. Hỏi việc hôm nay cần làm gì / chưa làm gì
    if (_isDailyChecklistQuery(q)) {
      final log = farmController.todayCareLog;
      final remaining = log.remainingTasks;
      final buf = StringBuffer()
        ..writeln(
            '[NHẬT KÝ CHĂM SÓC] Tiến độ chăm sóc hôm nay (${log.completedCount}/4 việc) — ${plot.name}:');
      for (final task in CareTaskType.values) {
        final done = log.isDone(task);
        buf.writeln(
            '- [${done ? 'XONG' : 'CHỜ'}] ${task.labelVi}${done ? ' (Đã hoàn thành)' : ''}');
      }
      if (remaining.isEmpty) {
        buf.writeln(
            '\nMảnh vườn đã hoàn tất toàn bộ hạng mục hôm nay. Tiếp tục theo dõi thời tiết (${weather.temperatureC.toStringAsFixed(1)}°C, ẩm ${weather.humidityPct}%).');
      } else {
        buf.writeln('\nKhuyến nghị xử lý cho các việc còn lại:');
        for (final task in remaining) {
          buf.writeln(
              '- ${task.shortLabelVi}: ${_adviceForCareTask(task, report, weather)}');
        }
      }
      buf.writeln('\nNguồn: Optimal Transport · Open-Meteo');
      return AiAgentResponse(
        replyText: buf.toString().trim(),
        providerLabel: localProviderLabel,
      );
    }

    // 3. Các lệnh thay đổi dữ liệu vườn hoặc điều hướng
    return _tryExecuteSingleMutatingCommand(
      q: q,
      effectiveMessage: effectiveMessage,
      plot: plot,
      farmController: farmController,
      library: library,
      weather: weather,
      resolvedBlock: resolvedBlock,
      onChangeTimeBlock: onChangeTimeBlock,
      onNavigateScreen: onNavigateScreen,
    );
  }

  Future<AiAgentResponse?> _tryExecuteSingleMutatingCommand({
    required String q,
    required String effectiveMessage,
    required FarmPlot plot,
    required FarmPlotController farmController,
    required AgriLibraryController library,
    required WeatherAdvisory weather,
    required int resolvedBlock,
    void Function(int blockIndex)? onChangeTimeBlock,
    void Function(String screenId, {String? query})? onNavigateScreen,
  }) async {
    final nowMs = DateTime.now().microsecondsSinceEpoch;

    // A. Ghi chú luống ("ghi chú luống <tên/cây/số>: <nội dung>")
    final bedNote = _detectBedNote(effectiveMessage);
    if (bedNote != null) {
      final targetBed = _resolveBedInPlot(bedNote.bedRef, plot.beds, library);
      if (targetBed != null) {
        final prevNotes = targetBed.notes;
        final bedId = targetBed.id;
        final plotId = plot.id;
        final now = DateTime.now();
        final dd = now.day.toString().padLeft(2, '0');
        final mm = now.month.toString().padLeft(2, '0');
        final noteLine = '[$dd/$mm] ${bedNote.noteText}';
        final nextNotes = prevNotes.trim().isNotEmpty
            ? '$noteLine\n${prevNotes.trim()}'
            : noteLine;
        final updated = await farmController.updateBedInActivePlot(
          targetBed.copyWith(notes: nextNotes),
        );
        if (!updated) {
          return AiAgentResponse(
            replyText:
                '[KHÔNG THỂ THỰC THI] ${farmController.lastValidationError ?? 'Không thể cập nhật ghi chú luống trên ${plot.name}.'}',
            providerLabel: localProviderLabel,
          );
        }
        final bedTitle = _bedDisplayTitle(targetBed, plot.beds);
        final action = AiExecutedAction(
          actionId: 'note_${bedId}_$nowMs',
          label: 'Ghi chú $bedTitle',
          undo: () => _restoreBedFieldById(
            farmController,
            plotId,
            bedId,
            (b) => b.copyWith(notes: prevNotes),
          ),
        );
        return AiAgentResponse(
          replyText:
              '[ĐÃ THỰC THI] Đã lưu ghi chú vào $bedTitle (${plot.name}): "${bedNote.noteText}".',
          executedActions: [action],
          providerLabel: localProviderLabel,
        );
      }
    }

    // B. Tạo vườn mới ("tạo vườn mới <tên vườn> <X> m2")
    final createPlot = _detectCreatePlot(effectiveMessage);
    if (createPlot != null) {
      final prevActivePlotId = farmController.activePlot?.id;
      final newPlotId = 'plot_ai_$nowMs';
      final centerLat = plot.centroidLat;
      final centerLng = plot.centroidLng;
      final sideM = math.sqrt(createPlot.areaM2);
      final dLat = (sideM / 2.0) / 111320.0;
      final cosLat = math.cos(centerLat * math.pi / 180.0).abs().clamp(0.1, 1.0);
      final dLng = (sideM / 2.0) / (111320.0 * cosLat);
      final poly = <LatLngPoint>[
        LatLngPoint(centerLat - dLat, centerLng - dLng),
        LatLngPoint(centerLat - dLat, centerLng + dLng),
        LatLngPoint(centerLat + dLat, centerLng + dLng),
        LatLngPoint(centerLat + dLat, centerLng - dLng),
      ];
      final newPlot = FarmPlot(
        id: newPlotId,
        name: createPlot.plotName,
        locationLabel: plot.locationLabel,
        polygon: poly,
        areaM2: createPlot.areaM2,
        centroidLat: centerLat,
        centroidLng: centerLng,
        cultivationMode: CultivationMode.intercropping,
        beds: const [],
        createdAt: DateTime.now(),
      );
      await farmController.addPlot(newPlot);
      final action = AiExecutedAction(
        actionId: 'create_plot_$nowMs',
        label: 'Tạo vườn ${createPlot.plotName} (${createPlot.areaM2.toStringAsFixed(0)} m²)',
        undo: () async {
          await farmController.deletePlot(newPlotId);
          if (prevActivePlotId != null) {
            await farmController.selectPlot(prevActivePlotId);
          }
        },
      );
      return AiAgentResponse(
        replyText:
            '[ĐÃ THỰC THI] Đã tạo và chuyển sang mảnh vườn mới "${createPlot.plotName}" (diện tích ${createPlot.areaM2.toStringAsFixed(0)} m²).',
        executedActions: [action],
        providerLabel: localProviderLabel,
      );
    }

    // C. Chuyển giai đoạn sinh trưởng luống ("chuyển luống ... sang giai đoạn ...")
    final stageSwitch = _detectStageSwitch(q);
    if (stageSwitch != null) {
      final targetBed = _resolveBedInPlot(stageSwitch.bedRef, plot.beds, library);
      if (targetBed != null) {
        final prevStage = targetBed.stageCode;
        final bedId = targetBed.id;
        final plotId = plot.id;
        final updated = await farmController.updateBedInActivePlot(
          targetBed.copyWith(stageCode: stageSwitch.stageCode),
        );
        if (!updated) {
          return AiAgentResponse(
            replyText:
                '[KHÔNG THỂ THỰC THI] ${farmController.lastValidationError ?? 'Không thể cập nhật giai đoạn luống trên ${plot.name}.'}',
            providerLabel: localProviderLabel,
          );
        }
        final bedTitle = _bedDisplayTitle(targetBed, plot.beds);
        final action = AiExecutedAction(
          actionId: 'stage_${bedId}_$nowMs',
          label: 'Chuyển $bedTitle sang giai đoạn ${stageSwitch.stageLabel}',
          undo: () => _restoreBedFieldById(
            farmController,
            plotId,
            bedId,
            (b) => b.copyWith(stageCode: prevStage),
          ),
        );
        return AiAgentResponse(
          replyText:
              '[ĐÃ THỰC THI] Đã chuyển $bedTitle sang giai đoạn ${stageSwitch.stageLabel} và cập nhật định mức pH/EC/NPK tương ứng.',
          executedActions: [action],
          providerLabel: localProviderLabel,
        );
      }
    }

    // D. Sửa/đặt/đổi số lượng cây hoặc diện tích luống ("sửa luống 1 thành 600 cây" / "80 m2")
    final bedUpdate = _detectBedCountOrAreaUpdate(q);
    if (bedUpdate != null) {
      final targetBed = _resolveBedInPlot(bedUpdate.bedRef, plot.beds, library);
      if (targetBed != null) {
        final prevCount = targetBed.plantCount;
        final prevArea = targetBed.bedAreaM2;
        final bedId = targetBed.id;
        final plotId = plot.id;
        final updated = await farmController.updateBedInActivePlot(
          targetBed.copyWith(
            plantCount: bedUpdate.plantCount ?? prevCount,
            bedAreaM2: bedUpdate.areaM2 ?? prevArea,
          ),
        );
        if (!updated) {
          return AiAgentResponse(
            replyText:
                '[KHÔNG THỂ THỰC THI] ${farmController.lastValidationError ?? 'Diện tích luống vượt quá phần đất còn trống của ${plot.name}.'}',
            providerLabel: localProviderLabel,
          );
        }
        final bedTitle = _bedDisplayTitle(targetBed, plot.beds);
        final parts = <String>[
          if (bedUpdate.plantCount != null) '${bedUpdate.plantCount} cây',
          if (bedUpdate.areaM2 != null)
            '${bedUpdate.areaM2!.toStringAsFixed(1)} m²',
        ];
        final action = AiExecutedAction(
          actionId: 'edit_bed_${bedId}_$nowMs',
          label: 'Cập nhật $bedTitle thành ${parts.join(', ')}',
          undo: () => _restoreBedFieldById(
            farmController,
            plotId,
            bedId,
            (b) => b.copyWith(plantCount: prevCount, bedAreaM2: prevArea),
          ),
        );
        return AiAgentResponse(
          replyText:
              '[ĐÃ THỰC THI] Đã cập nhật $bedTitle thành ${parts.join(' · ')} trên ${plot.name}.',
          executedActions: [action],
          providerLabel: localProviderLabel,
        );
      }
    }

    // E. Trồng xen vào luống ("xen/trồng xen <N> cây <cây B> vào luống <cây A/số>")
    final intercrop = _detectAddIntercrop(q, library);
    if (intercrop != null) {
      final targetBed = _resolveBedInPlot(intercrop.bedRef, plot.beds, library);
      if (targetBed != null) {
        final prevCompanions = List<IntercropEntry>.from(targetBed.companionCrops);
        final bedId = targetBed.id;
        final plotId = plot.id;
        await farmController.addIntercropToBed(
          bedId,
          IntercropEntry(
            cropId: intercrop.cropB.id,
            cropNameVi: intercrop.cropB.nameVi,
            emoji: intercrop.cropB.emoji,
            stageCode: 'vegetative',
            plantCount: intercrop.count,
          ),
        );
        final bedTitle = _bedDisplayTitle(targetBed, plot.beds);
        final mainCrop = library.findCropById(targetBed.cropId);
        String compatNote = '';
        if (mainCrop != null) {
          final bNorm = normalizeVietnamese(intercrop.cropB.nameVi);
          if (mainCrop.companionCrops.bad
              .map(normalizeVietnamese)
              .any((e) => e.contains(bNorm) || bNorm.contains(e))) {
            compatNote =
                ' Lưu ý tương thích: ${mainCrop.nameVi} và ${intercrop.cropB.nameVi} có cảnh báo cạnh tranh khi trồng sát nhau.';
          } else if (mainCrop.companionCrops.good
              .map(normalizeVietnamese)
              .any((e) => e.contains(bNorm) || bNorm.contains(e))) {
            compatNote =
                ' Tương thích tốt: ${mainCrop.nameVi} + ${intercrop.cropB.nameVi} là cặp xen canh hỗ trợ nhau.';
          }
        }
        final action = AiExecutedAction(
          actionId: 'intercrop_${bedId}_$nowMs',
          label:
              'Xen ${intercrop.count} cây ${intercrop.cropB.nameVi} vào $bedTitle',
          undo: () => _restoreBedFieldById(
            farmController,
            plotId,
            bedId,
            (b) => b.copyWith(companionCrops: prevCompanions),
          ),
        );
        return AiAgentResponse(
          replyText:
              '[ĐÃ THỰC THI] Đã trồng xen ${intercrop.count} cây ${intercrop.cropB.nameVi} vào $bedTitle.$compatNote',
          executedActions: [action],
          providerLabel: localProviderLabel,
        );
      }
    }

    // F. Thêm cây / thêm luống ("thêm 20 cây cà chua", "thêm luống cà rốt 50 m2")
    final simpleAdd = _detectSimpleAddCrop(q, library);
    if (simpleAdd != null) {
      final matchedCrop = simpleAdd.crop;
      final explicitArea = simpleAdd.areaM2;
      final count = simpleAdd.count ??
          FarmPlotBed.suggestPlantCount(
            areaM2: explicitArea ?? 50.0,
            rowSpacingM: 0.6,
            plantSpacingCm: 35.0,
          );
      FarmPlotBed? existingBed;
      for (final bed in plot.beds) {
        if (bed.cropId == matchedCrop.id) {
          existingBed = bed;
          break;
        }
      }

      if (existingBed != null && simpleAdd.count != null) {
        final previousBed = existingBed;
        final prevCount = previousBed.plantCount;
        final prevArea = previousBed.bedAreaM2;
        final bedId = previousBed.id;
        final plotId = plot.id;
        final updatedBed = previousBed.copyWith(
          plantCount: prevCount + count,
          bedAreaM2: explicitArea ?? prevArea,
        );
        final updated = await farmController.updateBedInActivePlot(updatedBed);
        if (!updated) {
          return AiAgentResponse(
            replyText:
                '[KHÔNG THỂ THỰC THI] ${farmController.lastValidationError ?? 'Không thể cập nhật luống ${matchedCrop.nameVi} do vượt quá diện tích thửa ruộng ${plot.name}.'}',
            providerLabel: localProviderLabel,
          );
        }
        final action = AiExecutedAction(
          actionId: 'add_plants_$nowMs',
          label: 'Đã thêm $count cây ${matchedCrop.nameVi}',
          undo: () => _restoreBedFieldById(
            farmController,
            plotId,
            bedId,
            (b) => b.copyWith(plantCount: prevCount, bedAreaM2: prevArea),
          ),
        );
        return AiAgentResponse(
          replyText:
              '[ĐÃ THỰC THI] Đã cộng thêm $count cây ${matchedCrop.nameVi} vào luống hiện có trên ${plot.name} (tổng luống: ${updatedBed.totalPlantsInBed} cây).',
          executedActions: [action],
          providerLabel: localProviderLabel,
        );
      } else {
        final bedId = 'bed_ai_$nowMs';
        final plotId = plot.id;
        final resolvedArea = explicitArea ??
            FarmPlotBed.suggestAreaM2(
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
          bedAreaM2: resolvedArea,
          plantCount: count,
          notes: 'Tạo tự động bởi AgriLib Local Engine',
        );
        final added = await farmController.addBedToActivePlot(newBed);
        if (!added) {
          return AiAgentResponse(
            replyText:
                '[KHÔNG THỂ THỰC THI] ${farmController.lastValidationError ?? 'Không thể thêm luống ${matchedCrop.nameVi} (${resolvedArea.toStringAsFixed(1)} m²) do vượt quá diện tích còn trống của ${plot.name}.'}',
            providerLabel: localProviderLabel,
          );
        }
        final action = AiExecutedAction(
          actionId: 'add_bed_$nowMs',
          label: 'Đã tạo luống $count cây ${matchedCrop.nameVi}',
          undo: () async {
            FarmPlot? targetPlot;
            for (final p in farmController.plots) {
              if (p.id == plotId) {
                targetPlot = p;
                break;
              }
            }
            if (targetPlot != null) {
              await farmController.updatePlot(
                targetPlot.copyWith(
                  beds: targetPlot.beds.where((b) => b.id != bedId).toList(),
                ),
              );
            }
          },
        );
        return AiAgentResponse(
          replyText:
              '[ĐÃ THỰC THI] Đã tạo luống mới với $count cây ${matchedCrop.nameVi} (diện tích ${resolvedArea.toStringAsFixed(1)} m²) trong ${plot.name}.',
          executedActions: [action],
          providerLabel: localProviderLabel,
        );
      }
    }

    // G. Chuyển chế độ canh tác (Đơn canh / Xen canh / Luân canh)
    final targetMode = _detectCultivationModeSwitch(q);
    if (targetMode != null) {
      final previousMode = plot.cultivationMode;
      final plotId = plot.id;
      await farmController.setCultivationMode(targetMode);
      final action = AiExecutedAction(
        actionId: 'mode_${targetMode.code}_$nowMs',
        label: 'Chuyển sang ${targetMode.labelVi}',
        undo: () async {
          for (final p in farmController.plots) {
            if (p.id == plotId) {
              await farmController.updatePlot(
                p.copyWith(cultivationMode: previousMode),
              );
              break;
            }
          }
        },
      );
      return AiAgentResponse(
        replyText:
            '[ĐÃ THỰC THI] Đã chuyển chế độ canh tác của ${plot.name} sang ${targetMode.labelVi} (${targetMode.descriptionVi}).',
        executedActions: [action],
        providerLabel: localProviderLabel,
      );
    }

    // H. Chuyển khối giờ sinh học (Khối sáng / trưa / chiều / đêm)
    final targetBlock = _detectTimeBlockSwitch(q);
    if (targetBlock != null && onChangeTimeBlock != null) {
      final previousBlock = resolvedBlock;
      onChangeTimeBlock(targetBlock);
      final blockConfig = TimeBlockConfig.getBlock(targetBlock);
      final action = AiExecutedAction(
        actionId: 'block_${targetBlock}_$nowMs',
        label: 'Chuyển sang ${blockConfig.name}',
        undo: () async => onChangeTimeBlock(previousBlock),
      );
      return AiAgentResponse(
        replyText:
            '[ĐÃ THỰC THI] Đã chuyển sang ${blockConfig.name} (${blockConfig.timeRange}) để tính toán lại độ đo dinh dưỡng tối ưu cho ${plot.name}.',
        executedActions: [action],
        providerLabel: localProviderLabel,
      );
    }

    // I. Đánh dấu / bỏ đánh dấu công việc chăm sóc hôm nay
    final careUpdates = _detectCareTaskUpdates(q);
    if (careUpdates.isNotEmpty) {
      final executed = <AiExecutedAction>[];
      final updatedDescriptions = <String>[];
      final plotId = plot.id;

      for (final entry in careUpdates.entries) {
        final task = entry.key;
        final nextDone = entry.value;
        final prevDone = farmController.isCareTaskDoneToday(task);
        await farmController.setCareTaskDone(task, nextDone);
        executed.add(
          AiExecutedAction(
            actionId: 'care_${task.code}_$nowMs',
            label: '${nextDone ? 'Đã xong' : 'Bỏ tích'} ${task.shortLabelVi}',
            undo: () async {
              if (farmController.activePlot?.id == plotId) {
                await farmController.setCareTaskDone(task, prevDone);
                return;
              }
              for (final p in farmController.plots) {
                if (p.id == plotId) {
                  final dateKey = FarmPlot.todayDateKey();
                  final updatedLog =
                      p.careLogForDate(dateKey).withTask(task, prevDone);
                  final nextLogs = Map<String, DailyCareLog>.from(p.careLogs)
                    ..[dateKey] = updatedLog;
                  await farmController.updatePlot(p.copyWith(careLogs: nextLogs));
                  break;
                }
              }
            },
          ),
        );
        updatedDescriptions.add(
          '- [${nextDone ? 'XONG' : 'CHƯA XONG'}] ${task.labelVi}: ${nextDone ? 'Đã hoàn thành' : 'Chưa làm'}',
        );
      }

      final activePlotNow = farmController.activePlot ?? plot;
      final log = farmController.todayCareLog;
      final remaining = log.remainingTasks;
      final freshReport = analyzePlot(
        plot: activePlotNow,
        library: library,
        weather: weather,
        timeBlockIndex: resolvedBlock,
      );

      final buf = StringBuffer()
        ..writeln(
            '[ĐÃ THỰC THI] Cập nhật nhật ký chăm sóc hôm nay cho ${activePlotNow.name}:')
        ..writeln(updatedDescriptions.join('\n'));

      if (remaining.isEmpty) {
        buf.writeln(
            '\nĐã hoàn thành đủ 4/4 hạng mục chăm sóc hôm nay.');
      } else {
        buf.writeln(
            '\nCòn ${remaining.length} việc chưa làm hôm nay: ${remaining.map((t) => t.shortLabelVi).join(', ')}.');
        buf.writeln(
            'Khuyến nghị tiếp theo: ${_adviceForCareTask(remaining.first, freshReport, weather)}');
      }

      return AiAgentResponse(
        replyText: buf.toString().trim(),
        executedActions: executed,
        providerLabel: localProviderLabel,
      );
    }

    // J. Điều hướng màn hình ("mở bản đồ", "mở công cụ tính kinh tế"...)
    final navIntent = _detectNavigationIntent(q, effectiveMessage, library);
    if (navIntent != null) {
      final screenId = navIntent.$1;
      final screenQuery = navIntent.$2;
      final screenLabel = availableAppScreens[screenId] ?? screenId;
      onNavigateScreen?.call(screenId, query: screenQuery);
      final action = AiExecutedAction(
        actionId: 'nav_${screenId}_$nowMs',
        label: 'Đã mở $screenLabel',
        actionButtonLabel: 'Mở lại',
        isNavigation: true,
        undo: () async => onNavigateScreen?.call(screenId, query: screenQuery),
      );
      return AiAgentResponse(
        replyText:
            '[ĐIỀU HƯỚNG] Đang mở $screenLabel. Có thể bấm Mở lại bên dưới để truy cập lại màn hình này.',
        executedActions: [action],
        providerLabel: localProviderLabel,
        navigatedScreenLabel: screenLabel,
      );
    }

    return null;
  }

  // ---------------------------------------------------------------------------
  // TẦNG 1.5 — 6 Bộ giải Khoa học Nông học Thuần Dart (0 Gemini calls)
  // ---------------------------------------------------------------------------

  AiAgentResponse? _tryExecuteLocalDomainQuery({
    required String q,
    required String effectiveMessage,
    required FarmPlot plot,
    required FarmPlotController farmController,
    required AgriLibraryController library,
    required WeatherAdvisory weather,
    required AiFarmReport report,
  }) {
    if (q.isEmpty) return null;

    // 1. Tank-Mix Compatibility (Kiểm tra tương kỵ pha phân)
    if (_isTankMixQuery(q)) {
      return _solveTankMixQuery(
        q: q,
        library: library,
        report: report,
      );
    }

    // 2. Fertilizer Substitution (Quy đổi phân bón sẵn có bằng NNLS)
    if (_isFertilizerSubstitutionQuery(q)) {
      return _solveFertilizerSubstitutionQuery(
        q: q,
        plot: plot,
        library: library,
        report: report,
      );
    }

    // 3. EPPO 40-Disease Symptom Diagnosis (Chẩn đoán triệu chứng sâu bệnh)
    if (_isEppoSymptomQuery(q)) {
      return _solveEppoDiagnosisQuery(
        q: q,
        plot: plot,
        library: library,
        weather: weather,
      );
    }

    // 4. Sprayer Dosage Calculation (Tính bình phun nông dược 40-60 ml/m²)
    if (_isSprayerDosageQuery(q)) {
      return _solveSprayerDosageQuery(
        q: q,
        plot: plot,
        library: library,
        weather: weather,
      );
    }

    // 5. Crop Economics Estimation (Dự toán kinh tế mùa vụ)
    if (_isCropEconomicsQuery(q)) {
      return _solveCropEconomicsQuery(
        plot: plot,
        library: library,
        report: report,
      );
    }

    // 6. Adaptive Feeding Schedule (Lịch bón phân co giãn theo thời tiết & tạm ngưng)
    if (_isAdaptiveFeedingQuery(q)) {
      return _solveAdaptiveFeedingQuery(
        plot: plot,
        farmController: farmController,
        library: library,
        weather: weather,
      );
    }

    // 7. FAO 25-Crop Lookup & Multi-Crop OT Comparison
    final mentionedCrops = _findCropsInQuery(q, library.crops);
    if (_isCropComparisonQuery(q, mentionedCrops)) {
      return _solveMultiCropComparisonQuery(
        mentionedCrops: mentionedCrops,
        plot: plot,
        library: library,
        report: report,
      );
    }
    if (_isSingleCropProfileQuery(q, mentionedCrops)) {
      return _solveSingleCropProfileQuery(
        crop: mentionedCrops.first,
        library: library,
      );
    }

    // 8. Hỏi đáp định lượng trực tiếp từ báo cáo Optimal Transport / Thời tiết / Luống vườn
    if (_isDeterministicFarmReportQuestion(q)) {
      final directAnswer = _answerQuestionRaw(
        question: effectiveMessage,
        plot: plot,
        report: report,
        library: library,
        weather: weather,
      );
      return AiAgentResponse(
        replyText: directAnswer,
        providerLabel: localProviderLabel,
      );
    }

    return null;
  }

  bool _isDeterministicFarmReportQuestion(String q) {
    if (_matchesAny(q, [
      'tu van',
      'tai sao',
      'vi sao',
      'nguyen nhan',
      'giai thich',
      'phai lam sao',
      'khac phuc',
      'cuu cay',
      'nen lam gi',
      'cach xu ly',
    ])) {
      return false;
    }
    return _matchesAny(q, [
      'bon phan gi',
      'lieu luong phan',
      'nhu cau npk',
      'pha ph ec',
      'pha ph/ec',
      'pha ph va ec',
      'pha chung ph',
      'ph ec toi uu',
      'thoi tiet hom nay',
      'thoi tiet vuon',
      'du bao thoi tiet',
      'chi tiet luong',
      'chi tiet tung luong',
      'trang thai luong',
    ]);
  }

  bool _isTankMixQuery(String q) {
    if (_matchesAny(q, [
      'pha chung',
      'tron chung',
      'tuong ky',
      'ket tua',
      'tach bon a',
      'bon a bon b',
    ])) {
      return true;
    }
    return RegExp(r'\bpha\b.+\bvoi\b').hasMatch(q) &&
        !q.contains('binh') &&
        !RegExp(r'\b(ph|ec)\b').hasMatch(q);
  }

  bool _isFertilizerSubstitutionQuery(String q) {
    if (_matchesAny(q, [
      'quy doi phan',
      'nha chi co',
      'thay the phan',
      'phan san co',
      'phan o nha',
      'phan co san',
      'doi phan bon',
    ])) {
      return true;
    }
    return RegExp(r'\bdung\b.+\bthay\b').hasMatch(q);
  }

  bool _isEppoSymptomQuery(String q) {
    return _matchesAny(q, [
      'chan doan',
      'trieu chung',
      'dom la',
      'dom vong',
      'dom nau',
      'dom mat cua',
      'vang la',
      'heo xanh',
      'heo ru',
      'heo vang',
      'thoi nhun',
      'thoi re',
      'thoi day qua',
      'thoi dit qua',
      'phan trang',
      'suong mai',
      'gia suong mai',
      'moc xam',
      'gi sat',
      'ri trang',
      'nhen do',
      'bo tri',
      'bo phan',
      'rep muoi',
      'rep sap',
      'ray mem',
      'xoan la',
      'kham la',
      'chay ria',
      'chay mep la',
      'tipburn',
      'sau to',
      'sau keo',
      'sau ve bua',
      'sau duc qua',
      'bo nhay',
      'ruoi vang',
      'tuyen trung',
      'nut than chay nhua',
      'ghe cu',
      'chet eo',
      'lo co re',
    ]);
  }

  bool _isSprayerDosageQuery(String q) {
    return _matchesAny(q, [
      'binh phun',
      'pha binh',
      'lieu phun',
      'bao nhieu lit nuoc phun',
      'luong nuoc phun',
      'pha thuoc phun',
    ]);
  }

  bool _isCropEconomicsQuery(String q) {
    return _matchesAny(q, [
      'kinh te',
      'du toan',
      'chi phi',
      'loi nhuan',
      'tinh lai',
      'doanh thu',
      'hoa von',
    ]);
  }

  bool _isAdaptiveFeedingQuery(String q) {
    return _matchesAny(q, [
      'lich bon',
      'ke hoach bon',
      'tuan nay bon gi',
      'lich cham phan',
      'lich tuoi phan',
      'bon phan gi hom nay',
      'bon gi hom nay',
      'lich dinh duong',
    ]);
  }

  bool _isCropComparisonQuery(String q, List<AgriCrop> mentionedCrops) {
    if (q.contains('so sanh cay trong')) return true;
    if (mentionedCrops.length >= 2 &&
        _matchesAny(q, [
          'so sanh',
          'khac nhau',
          'trong chung',
          'ghep',
          'xen canh',
          'voi ',
          'va ',
        ])) {
      return true;
    }
    return false;
  }

  bool _isSingleCropProfileQuery(String q, List<AgriCrop> mentionedCrops) {
    if (mentionedCrops.length != 1) return false;
    return _matchesAny(q, [
      'thong so',
      'ho so',
      'cach trong',
      'khoang cach',
      'chu ky',
      'giai doan',
      'thong tin',
      'dac tinh',
      'fao',
      'ph ec',
      'ph va ec',
    ]);
  }

  List<String> _extractTankMixItemIds(
    String q,
    List<MarketFertilizer> marketLibrary,
  ) {
    final found = <String>[];
    void addId(String id) {
      if (!found.contains(id)) found.add(id);
    }

    if (_matchesAny(q, [
      'canxi nitrat',
      'calcinit',
      'canxi bo',
      'ca(no3)',
      'cano3',
      'canxi',
      'calcium',
    ])) {
      addId('ca_no3');
    }
    if (_matchesAny(q, [
      'magie sunfat',
      'magie sulfat',
      'mgso4',
      'epsom',
      'magie',
    ])) {
      addId('mg_so4');
    }
    if (_matchesAny(q, [
      'kali sunfat',
      'kali trang',
      'k2so4',
      '0-0-50',
    ]) || RegExp(r'\bsop\b').hasMatch(q)) {
      addId('k2_so4');
    }
    if (_matchesAny(q, ['kh2po4', '0-52-34']) ||
        RegExp(r'\bmkp\b').hasMatch(q)) {
      addId('mkp');
    }
    if (_matchesAny(q, ['nh4h2po4', '12-61-0']) ||
        RegExp(r'\bmap\b').hasMatch(q)) {
      addId('map');
    }
    if (q.contains('18-46-0') || RegExp(r'\bdap\b').hasMatch(q)) {
      addId('dap');
    }
    if (_matchesAny(q, ['super lan', 'supe lan', 'phan lan', 'lan don', '0-16-0']) ||
        (!q.contains('mkp') &&
            !q.contains('map') &&
            !q.contains('dap') &&
            RegExp(r'\blan\b').hasMatch(q))) {
      addId('super_lan');
    }
    if (_matchesAny(q, [
      'ure',
      'urea',
      'phan dam',
      'dam ure',
      '46-0-0',
    ]) || RegExp(r'\bdam\b').hasMatch(q)) {
      addId('urea');
    }
    if (_matchesAny(q, ['kno3', 'kali nitrat', '13-0-46'])) {
      addId('kno3');
    }
    if (_matchesAny(q, ['kcl', 'kali do', 'kali clorua', '0-0-60']) ||
        RegExp(r'\bmop\b').hasMatch(q) ||
        (RegExp(r'\bkali\b').hasMatch(q) &&
            !q.contains('kno3') &&
            !q.contains('kali nitrat') &&
            !q.contains('kali trang') &&
            !q.contains('kali sunfat'))) {
      addId('kcl');
    }
    if (_matchesAny(q, ['chelate', 'edta', 'vi luong'])) {
      addId('chelate_edta');
    }
    if (_matchesAny(q, ['humic', 'fulvic', 'amino', 'huu co', 'song gianh'])) {
      addId('humic_amino');
    }
    if (_matchesAny(q, ['h3po4', 'photphoric', 'phosphoric'])) {
      addId('h3po4');
    }
    if (_matchesAny(q, ['hno3', 'nitric'])) {
      addId('hno3');
    }
    if (_matchesAny(q, ['voi bot', 'voi nong nghiep', 'dolomite', 'caco3']) ||
        RegExp(r'\bvoi\b').hasMatch(q)) {
      addId('lime');
    }
    if (_matchesAny(q, [
      '16-16-8',
      '20-20-15',
      '30-10-10',
      '12-11-18',
      '15-9-20',
      'npk',
      'dau trau',
      'phu my',
      'yaramila',
    ])) {
      addId('npk_compound');
    }

    for (final mf in marketLibrary) {
      final nameNorm = normalizeVietnamese(mf.name);
      if (nameNorm.isNotEmpty && q.contains(nameNorm)) {
        final mapped = _tankMixService.mapMarketFertilizerIds(
          [mf.id],
          marketLibrary,
        );
        for (final id in mapped) {
          addId(id);
        }
      }
    }

    return found;
  }

  AiAgentResponse _solveTankMixQuery({
    required String q,
    required AgriLibraryController library,
    required AiFarmReport report,
  }) {
    var itemIds = _extractTankMixItemIds(q, library.fertilizers);
    bool usedDefaultPlotMix = false;
    if (itemIds.length < 2) {
      final recIds = _tankMixService.mapMarketFertilizerIds(
        report.fertilizerRecommendations.map((r) => r.fertilizer.id).toList(),
        library.fertilizers,
      );
      for (final id in recIds) {
        if (!itemIds.contains(id)) itemIds.add(id);
      }
      if (itemIds.length < 2) {
        usedDefaultPlotMix = true;
        itemIds = const ['ca_no3', 'kno3', 'mkp', 'mg_so4'];
      }
    }

    final mixReport = _tankMixService.evaluateMix(
      itemIds,
      marketLibrary: library.fertilizers,
    );

    final buf = StringBuffer()
      ..writeln('[TƯƠNG KỴ PHA PHÂN] ${mixReport.summaryHeadlineVi}');

    if (usedDefaultPlotMix) {
      buf.writeln(
          '- Phạm vi: Chưa chỉ định cặp phân cụ thể; đánh giá tổ hợp Bồn A/B tiêu chuẩn.');
    }
    buf.writeln(
        '- Danh mục phân tích: ${mixReport.selectedItems.map((e) => '${e.nameVi} (${e.formula})').join(' + ')}');
    buf.writeln(
        '- Kết luận hóa học: ${mixReport.overallLevel.labelVi} — ${mixReport.summaryDetailVi}');

    for (final pair in mixReport.incompatiblePairs) {
      final tag = pair.reactionTag != null ? ' [${pair.reactionTag}]' : '';
      buf.writeln(
          '- TƯƠNG KỴ$tag: ${pair.itemA.shortName} + ${pair.itemB.shortName} — ${pair.chemicalReasonVi} Khuyến nghị: ${pair.recommendationVi}');
    }
    for (final pair in mixReport.cautionPairs) {
      final tag = pair.reactionTag != null ? ' [${pair.reactionTag}]' : '';
      buf.writeln(
          '- THẬN TRỌNG$tag: ${pair.itemA.shortName} + ${pair.itemB.shortName} — ${pair.chemicalReasonVi} Khuyến nghị: ${pair.recommendationVi}');
    }
    if (mixReport.incompatiblePairs.isEmpty && mixReport.cautionPairs.isEmpty) {
      for (final pair in mixReport.compatiblePairs.take(3)) {
        buf.writeln(
            '- AN TOÀN: ${pair.itemA.shortName} + ${pair.itemB.shortName} — ${pair.chemicalReasonVi}');
      }
    }

    if (mixReport.requiresTankSplit) {
      buf.writeln('\nSơ đồ phân tách bồn:');
      if (mixReport.tankAItems.isNotEmpty) {
        buf.writeln(
            '- Bồn A: ${mixReport.tankAItems.map((e) => e.shortName).join(' + ')}');
      }
      if (mixReport.tankBItems.isNotEmpty) {
        buf.writeln(
            '- Bồn B: ${mixReport.tankBItems.map((e) => e.shortName).join(' + ')}');
      }
      if (mixReport.separateApplicationItems.isNotEmpty) {
        buf.writeln(
            '- Bón riêng đợt: ${mixReport.separateApplicationItems.map((e) => e.shortName).join(', ')}');
      }
    }

    buf.writeln('\nThứ tự hòa tan an toàn:');
    for (int i = 0; i < mixReport.mixingOrderSteps.length; i++) {
      buf.writeln('${i + 1}. ${mixReport.mixingOrderSteps[i]}');
    }
    buf.writeln('\nNguồn: AgriLib Tank-Mix Chemistry');

    return AiAgentResponse(
      replyText: buf.toString().trim(),
      providerLabel: localProviderLabel,
    );
  }

  List<HomeFertilizerOption> _extractHomeFertilizers(
    String q,
    List<MarketFertilizer> marketLibrary,
  ) {
    final catalog = _substitutionService.buildCatalog(marketLibrary);
    final selected = <HomeFertilizerOption>[];
    final seenIds = <String>{};

    void addById(String id) {
      for (final opt in catalog) {
        if (opt.id == id && seenIds.add(opt.id)) {
          selected.add(opt);
          break;
        }
      }
    }

    if (_matchesAny(q, ['ure', 'urea', '46-0-0', 'phan dam']) ||
        RegExp(r'\bdam\b').hasMatch(q)) {
      addById('ure_46_0_0');
    }
    if (_matchesAny(q, ['super lan', 'supe lan', 'phan lan', '0-16-0']) ||
        (!q.contains('dap') &&
            !q.contains('mkp') &&
            RegExp(r'\blan\b').hasMatch(q))) {
      addById('super_lan_0_16_0');
    }
    if (_matchesAny(q, ['kali trang', '0-0-50']) ||
        RegExp(r'\bsop\b').hasMatch(q)) {
      addById('kali_trang_sop');
    }
    if (_matchesAny(q, ['kali do', 'kcl', '0-0-60']) ||
        RegExp(r'\bmop\b').hasMatch(q) ||
        (RegExp(r'\bkali\b').hasMatch(q) &&
            !q.contains('kali trang') &&
            !q.contains('sop') &&
            !q.contains('kno3') &&
            !q.contains('kali nitrat'))) {
      addById('kali_do_kcl');
    }
    if (q.contains('18-46-0') || RegExp(r'\bdap\b').hasMatch(q)) {
      addById('dap_18_46_0');
    }
    if (q.contains('16-16-8')) {
      addById('npk_16_16_8');
    }
    if (q.contains('20-20-15')) {
      addById('npk_20_20_15');
    }
    if (q.contains('30-10-10')) {
      addById('npk_30_10_10');
    }
    if (q.contains('0-52-34') || RegExp(r'\bmkp\b').hasMatch(q)) {
      addById('mkp_0_52_34');
    }
    if (_matchesAny(q, ['kno3', 'kali nitrat', '13-0-46'])) {
      addById('kno3_13_0_46');
    }

    // Bắt thêm công thức N-P-K tự do trong câu (vd: 15-15-15)
    final ratioMatches = RegExp(
      r'\b(\d{1,2}(?:\.\d+)?)\s*[-/:]\s*(\d{1,2}(?:\.\d+)?)\s*[-/:]\s*(\d{1,2}(?:\.\d+)?)\b',
    ).allMatches(q);
    for (final m in ratioMatches) {
      final n = double.tryParse(m.group(1)!) ?? 0.0;
      final p = double.tryParse(m.group(2)!) ?? 0.0;
      final k = double.tryParse(m.group(3)!) ?? 0.0;
      if (n + p + k <= 0 || n > 85 || p > 85 || k > 85) continue;
      final existing = catalog.where(
        (opt) =>
            (opt.nPct - n).abs() < 0.5 &&
            (opt.pPct - p).abs() < 0.5 &&
            (opt.kPct - k).abs() < 0.5,
      );
      if (existing.isNotEmpty) {
        final match = existing.first;
        if (seenIds.add(match.id)) selected.add(match);
      } else {
        final custom = HomeFertilizerOption.custom(
          name: 'NPK ${n.toInt()}-${p.toInt()}-${k.toInt()}',
          nPct: n,
          pPct: p,
          kPct: k,
        );
        if (seenIds.add(custom.id)) selected.add(custom);
      }
    }

    for (final opt in catalog) {
      final nameNorm = normalizeVietnamese(opt.name);
      if (nameNorm.isNotEmpty && q.contains(nameNorm) && seenIds.add(opt.id)) {
        selected.add(opt);
      }
    }

    return selected;
  }

  AiAgentResponse _solveFertilizerSubstitutionQuery({
    required String q,
    required FarmPlot plot,
    required AgriLibraryController library,
    required AiFarmReport report,
  }) {
    final targetBed = _resolveBedInPlotFromSentence(q, plot.beds, library);
    final totalPlants = math.max(1, plot.totalPlants);
    final share = targetBed != null
        ? (targetBed.totalPlantsInBed / totalPlants).clamp(0.05, 1.0)
        : 1.0;

    final targetN = math.max(1.0, report.totalNGrams * share);
    final targetP = math.max(1.0, report.totalPGrams * share);
    final targetK = math.max(1.0, report.totalKGrams * share);

    final cropIds = <String>[
      for (final b in plot.beds)
        for (final c in b.allCrops) c.cropId,
    ];
    final sensitive = _substitutionService.detectChlorideSensitiveCrops(cropIds);

    var homeFerts = _extractHomeFertilizers(q, library.fertilizers);
    bool usedDefaultPreset = false;
    if (homeFerts.isEmpty) {
      usedDefaultPreset = true;
      final presetIds = sensitive.isNotEmpty
          ? const ['ure_46_0_0', 'super_lan_0_16_0', 'kali_trang_sop']
          : const ['ure_46_0_0', 'super_lan_0_16_0', 'kali_do_kcl'];
      homeFerts = FertilizerSubstitutionService.standardHomeFertilizers
          .where((f) => presetIds.contains(f.id))
          .toList();
    }

    final plan = _substitutionService.solve(
      targetNGrams: targetN,
      targetPGrams: targetP,
      targetKGrams: targetK,
      availableFertilizers: homeFerts,
      cropNamesOrIds: cropIds,
    );

    final scopeLabel = targetBed != null
        ? '${_bedDisplayTitle(targetBed, plot.beds)} (${plot.name})'
        : '${plot.name} (${plot.totalPlants} cây)';

    final buf = StringBuffer()
      ..writeln('[QUY ĐỔI PHÂN BÓN] Phương án phối trộn NNLS cho $scopeLabel')
      ..writeln(
          '- Mục tiêu NPK: N ${plan.targetNGrams.toStringAsFixed(0)}g · P₂O₅ ${plan.targetPGrams.toStringAsFixed(0)}g · K₂O ${plan.targetKGrams.toStringAsFixed(0)}g');
    if (usedDefaultPreset) {
      buf.writeln(
          '- Bộ phân mặc định sử dụng: ${homeFerts.map((f) => f.shortLabel).join(' + ')}');
    }
    buf.writeln(
        '- Độ khớp dinh dưỡng: ${plan.overallAccuracyPct.toStringAsFixed(1)}% (N: ${plan.nMatchPct.toStringAsFixed(0)}% · P: ${plan.pMatchPct.toStringAsFixed(0)}% · K: ${plan.kMatchPct.toStringAsFixed(0)}%)');

    if (plan.items.isNotEmpty) {
      buf.writeln('\nBảng định lượng pha trộn:');
      for (final item in plan.items) {
        buf.writeln(
            '- ${item.fertilizer.name} (${item.fertilizer.npkTag}): ${FertilizerSubstitutionService.formatGrams(item.grams)} — chi phí ${FertilizerSubstitutionService.formatVnd(item.estimatedCostVnd)}');
      }
      buf.writeln(
          '- Tổng khối lượng: ${FertilizerSubstitutionService.formatGrams(plan.totalGrams)} | Tổng chi phí ước tính: ${FertilizerSubstitutionService.formatVnd(plan.totalEstimatedCostVnd)}');
    }
    buf.writeln('\nKỹ thuật phối trộn: ${plan.mixingNote}');
    for (final w in plan.warnings) {
      buf.writeln('- Cảnh báo: $w');
    }
    buf.writeln('\nNguồn: FAO EcoCrop · AgriLib Substitution Solver');

    return AiAgentResponse(
      replyText: buf.toString().trim(),
      providerLabel: localProviderLabel,
    );
  }

  AiAgentResponse _solveEppoDiagnosisQuery({
    required String q,
    required FarmPlot plot,
    required AgriLibraryController library,
    required WeatherAdvisory weather,
  }) {
    final mentionedCrops = _findCropsInQuery(q, library.crops);
    final mentionedCropIds = mentionedCrops.map((c) => c.id).toSet();
    final plotCropIds = <String>{
      for (final b in plot.beds)
        for (final c in b.allCrops) c.cropId,
    };

    // Chuẩn hóa từ đồng nghĩa triệu chứng tiếng Việt
    var expandedQ = q;
    const symptomSynonyms = <String, String>{
      'thoi dit qua': 'thoi day qua thoi den day qua',
      'ray mem': 'rep muoi',
      'moc suong': 'suong mai',
      'bo phan': 'bo phan trang',
      'xoan ngon': 'xoan la non',
      'chay ria': 'chay mep la',
    };
    symptomSynonyms.forEach((k, v) {
      if (expandedQ.contains(k)) expandedQ = '$expandedQ $v';
    });

    const stopWords = <String>{
      'cay',
      'trong',
      'bi',
      'la',
      'benh',
      'gi',
      'sao',
      'phan',
      'chan',
      'doan',
      'trieu',
      'chung',
      'va',
      'co',
      'o',
      'tren',
      'mat',
      'cua',
      'cho',
      'toi',
      'vuon',
      'luong',
    };

    final queryTokens = expandedQ
        .split(RegExp(r'[\s,.;:!?/()-]+'))
        .where((w) => w.length >= 2 && !stopWords.contains(w))
        .toSet();

    final scored = <(double, AgriDisease)>[];
    for (final d in library.diseases) {
      double score = 0.0;
      int symptomHits = 0;

      if (mentionedCropIds.isNotEmpty) {
        if (d.affectedCrops.any(mentionedCropIds.contains)) {
          score += 36.0;
        }
      } else if (plotCropIds.isNotEmpty &&
          d.affectedCrops.any(plotCropIds.contains)) {
        score += 12.0;
      }

      final nameNorm = normalizeVietnamese(d.nameVi);
      if (nameNorm.isNotEmpty && expandedQ.contains(nameNorm)) {
        score += 65.0;
        symptomHits += 2;
      }
      final eppoNorm = normalizeVietnamese(d.eppoCode ?? '');
      if (eppoNorm.isNotEmpty &&
          RegExp('\\b${RegExp.escape(eppoNorm)}\\b').hasMatch(expandedQ)) {
        score += 70.0;
        symptomHits += 2;
      }

      for (final tag in d.symptomTags) {
        final tagNorm = normalizeVietnamese(tag);
        if (tagNorm.isEmpty) continue;
        if (expandedQ.contains(tagNorm)) {
          score += 30.0;
          symptomHits += 2;
        } else {
          final tagWords = tagNorm
              .split(RegExp(r'\s+'))
              .where((w) => w.length >= 2 && !stopWords.contains(w))
              .toList();
          final hits = tagWords.where(queryTokens.contains).length;
          if (hits >= 2 || (tagWords.length == 1 && hits == 1)) {
            score += hits * 11.0;
            symptomHits += hits;
          }
        }
      }

      for (final part in d.affectedParts) {
        final partNorm = normalizeVietnamese(part);
        if (partNorm.isNotEmpty &&
            RegExp('\\b${RegExp.escape(partNorm)}\\b').hasMatch(expandedQ)) {
          score += 8.0;
        }
      }

      final bodyHay = normalizeVietnamese(
        '${d.nameVi} ${d.shortSymptom} ${d.symptoms.join(' ')}',
      );
      for (final tok in queryTokens) {
        if (bodyHay.contains(tok)) {
          score += 5.5;
          symptomHits++;
        }
      }

      if (symptomHits > 0 && score >= 15.0) {
        scored.add((score, d));
      }
    }

    scored.sort((a, b) => b.$1.compareTo(a.$1));
    var topMatches = scored.take(3).map((e) => e.$2).toList();
    bool isGeneralScreening = false;

    if (topMatches.isEmpty) {
      isGeneralScreening = true;
      final candidateIds =
          mentionedCropIds.isNotEmpty ? mentionedCropIds : plotCropIds;
      final fallbackList = library.diseases
          .where((d) =>
              candidateIds.isEmpty ||
              d.affectedCrops.any(candidateIds.contains))
          .take(3)
          .toList();
      topMatches = fallbackList.isNotEmpty
          ? fallbackList
          : library.diseases.take(3).toList();
    }

    final buf = StringBuffer()
      ..writeln(isGeneralScreening
          ? '[CHẨN ĐOÁN EPPO] Sàng lọc dịch hại trọng điểm cho ${plot.name} (Nguy cơ nấm: ${weather.fungalRiskLevel})'
          : '[CHẨN ĐOÁN EPPO] Kết quả đối chiếu 40 hồ sơ bệnh EPPO');

    if (isGeneralScreening) {
      buf.writeln(
          '- Chưa có mô tả triệu chứng cụ thể; hiển thị 3 đối tượng dịch hại rủi ro cao trên cây trồng hiện tại. Hãy mô tả thêm vị trí và dấu hiệu (vd: đốm lá viền vàng, phấn trắng, sương mai, thối nhũn, bọ trĩ) để định danh chính xác.');
    }

    for (int i = 0; i < topMatches.length; i++) {
      final d = topMatches[i];
      final eppoLabel = (d.eppoCode != null && d.eppoCode!.trim().isNotEmpty)
          ? d.eppoCode!
          : 'Không áp dụng (Sinh lý / Dinh dưỡng)';
      buf.writeln(
          '\n${i + 1}. ${d.nameVi} (${d.scientificName}) | Mã EPPO: $eppoLabel | Mức độ: ${d.severity} | Tác nhân: ${d.agentType}');
      buf.writeln('- Triệu chứng: ${d.shortSymptom}');
      if (d.bioTreatments.isNotEmpty) {
        buf.writeln(
            '- Sinh học (Ưu tiên): ${d.bioTreatments.join('; ')}');
      }
      if (d.chemTreatments.isNotEmpty) {
        buf.writeln(
            '- Hóa học (Khi vượt ngưỡng): ${d.chemTreatments.join('; ')}');
      } else {
        buf.writeln(
            '- Can thiệp: Không dùng thuốc BVTV hóa học; xử lý bằng điều chỉnh dinh dưỡng và môi trường.');
      }
      if (d.preventions.isNotEmpty) {
        buf.writeln('- Phòng ngừa: ${d.preventions.join('; ')}');
      }
    }

    buf.writeln('\nNguồn: EPPO Global Database');
    return AiAgentResponse(
      replyText: buf.toString().trim(),
      providerLabel: localProviderLabel,
    );
  }

  AiAgentResponse _solveAdaptiveFeedingQuery({
    required FarmPlot plot,
    required FarmPlotController farmController,
    required AgriLibraryController library,
    required WeatherAdvisory weather,
  }) {
    final plan = _effectiveFeedingScheduleService.generatePlan(
      plot: plot,
      library: library,
      weather: weather,
      todayCareLog: farmController.todayCareLog,
      horizonDays: 7,
    );

    final buf = StringBuffer()
      ..writeln('[LỊCH BÓN CO GIÃN] Kế hoạch 7 ngày — ${plan.plotName}')
      ..writeln('- Thời tiết: ${plan.weatherImpactBadge} — ${plan.weatherSummary}')
      ..writeln(
          '- Ngưỡng tối ưu: pH ${plan.targetPh.toStringAsFixed(2)} | EC ${plan.effectiveTargetEc.toStringAsFixed(2)} mS/cm')
      ..writeln(
          '- Phân bón chủ lực: ${plan.primaryFertilizerName} (${plan.primaryFertilizerNpk})');

    if (plan.ecAdjustmentNote != null) {
      buf.writeln('- Điều chỉnh EC: ${plan.ecAdjustmentNote}');
    }
    if (plan.hasActivePause && plan.activePause != null) {
      buf.writeln(
          '- Cửa sổ tạm ngưng đang hiệu lực: Còn ${plan.remainingPauseDays} ngày (${plan.activePause!.reason}).');
    }

    if (plan.events.isEmpty) {
      buf.writeln(
          '- Chưa có luống cây trong mảnh vườn để lập lịch định kỳ.');
    } else {
      buf.writeln('\nLịch trình chi tiết:');
      for (final e in plan.events.take(7)) {
        final dd = e.date.day.toString().padLeft(2, '0');
        final mm = e.date.month.toString().padLeft(2, '0');
        final dayLabel = e.dayOffset == 0 ? 'Hôm nay ($dd/$mm)' : '+${e.dayOffset} ngày ($dd/$mm)';
        buf.writeln(
            '- $dayLabel: ${e.title} [${e.status.labelVi}] | Khung giờ: ${e.recommendedTimeWindow} | ${e.estimatedNpkSummary}');
      }
    }
    buf.writeln('\nNguồn: Optimal Transport · Open-Meteo');

    return AiAgentResponse(
      replyText: buf.toString().trim(),
      providerLabel: localProviderLabel,
    );
  }

  AiAgentResponse _solveSprayerDosageQuery({
    required String q,
    required FarmPlot plot,
    required AgriLibraryController library,
    required WeatherAdvisory weather,
  }) {
    final tankMatch =
        RegExp(r'(\d+(?:[.,]\d+)?)\s*(?:l|lit)\b').firstMatch(q);
    final tankLiters = tankMatch != null
        ? (double.tryParse(tankMatch.group(1)!.replaceAll(',', '.')) ?? 16.0)
            .clamp(1.0, 2000.0)
        : 16.0;

    final targetBed = _resolveBedInPlotFromSentence(q, plot.beds, library);
    double areaM2;
    final areaMatchM2 = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(?:m2|m²|met\s*vuong)\b',
    ).firstMatch(q);
    final areaMatchHa = RegExp(r'(\d+(?:[.,]\d+)?)\s*ha\b').firstMatch(q);
    if (areaMatchM2 != null) {
      areaM2 = double.tryParse(areaMatchM2.group(1)!.replaceAll(',', '.')) ??
          plot.areaM2;
    } else if (areaMatchHa != null) {
      areaM2 = (double.tryParse(areaMatchHa.group(1)!.replaceAll(',', '.')) ??
              0.1) *
          10000.0;
    } else if (targetBed != null) {
      areaM2 = targetBed.bedAreaM2;
    } else {
      areaM2 = plot.usedBedAreaM2 > 0 ? plot.usedBedAreaM2 : plot.areaM2;
    }
    areaM2 = math.max(1.0, areaM2);

    // Tính định mức nước phun (40-60 ml/m²) theo cấu trúc tán cây trên luống
    final relevantBeds = targetBed != null ? [targetBed] : plot.beds;
    double weightedMlPerM2 = 50.0;
    if (relevantBeds.isNotEmpty) {
      double areaSum = 0.0;
      double weightedSum = 0.0;
      for (final b in relevantBeds) {
        final crop = library.findCropById(b.cropId);
        final rate = _sprayRateMlPerM2(crop);
        weightedSum += rate * b.bedAreaM2;
        areaSum += b.bedAreaM2;
      }
      if (areaSum > 0) {
        weightedMlPerM2 = (weightedSum / areaSum).clamp(40.0, 60.0);
      }
    }

    final totalWaterLiters = (areaM2 * weightedMlPerM2) / 1000.0;
    final exactTanks = totalWaterLiters / tankLiters;
    final fullTanks = totalWaterLiters ~/ tankLiters;
    final remainderLiters = totalWaterLiters - (fullTanks * tankLiters);
    final totalFillings = math.max(1, totalWaterLiters <= tankLiters ? 1 : exactTanks.ceil());

    // Liều pha chế phẩm chuẩn (mặc định 1.5 ml/L nếu không nhập riêng)
    final rateMatch = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(ml|g|gam)\s*/\s*(?:l|lit)\b',
    ).firstMatch(q);
    final concentratePerLiter = rateMatch != null
        ? (double.tryParse(rateMatch.group(1)!.replaceAll(',', '.')) ?? 1.5)
            .clamp(0.1, 100.0)
        : 1.5;
    final concentrateUnit =
        (rateMatch != null && rateMatch.group(2)!.startsWith('g')) ? 'g' : 'ml';
    final concentratePerFullTank = concentratePerLiter * tankLiters;
    final totalConcentrate = concentratePerLiter * totalWaterLiters;

    final scopeLabel = targetBed != null
        ? _bedDisplayTitle(targetBed, plot.beds)
        : plot.name;

    final buf = StringBuffer()
      ..writeln('[BÌNH PHUN NÔNG DƯỢC] Định mức pha phun cho $scopeLabel')
      ..writeln(
          '- Diện tích phun: ${areaM2.toStringAsFixed(0)} m² | Định mức nước: ${weightedMlPerM2.toStringAsFixed(0)} ml/m² (chuẩn 40–60 ml/m² theo tán cây)')
      ..writeln(
          '- Tổng lượng nước phun: ${totalWaterLiters.toStringAsFixed(1)} L | Dung tích bình: ${tankLiters.toStringAsFixed(0)} L')
      ..writeln(
          '- Số bình cần pha: ${exactTanks.toStringAsFixed(2)} bình (làm tròn $totalFillings lượt bình${remainderLiters > 0.2 && fullTanks > 0 ? ': $fullTanks bình đầy + 1 bình ${remainderLiters.toStringAsFixed(1)} L' : ''})')
      ..writeln(
          '- Lượng thuốc/chế phẩm gốc (${concentratePerLiter.toStringAsFixed(1)} $concentrateUnit/L): ${concentratePerFullTank.toStringAsFixed(1)} $concentrateUnit mỗi bình ${tankLiters.toStringAsFixed(0)} L (Tổng cả vườn: ${totalConcentrate.toStringAsFixed(1)} $concentrateUnit)')
      ..writeln(
          '- Điều kiện an toàn phun (Open-Meteo): ${weather.sprayStatus} (Gió ${weather.windSpeedKmh.toStringAsFixed(1)} km/h, mưa ${weather.rainProbabilityPct}%) — ${weather.sprayAdvice}')
      ..writeln('\nNguồn: Open-Meteo · AgriLib Sprayer Dosage');

    return AiAgentResponse(
      replyText: buf.toString().trim(),
      providerLabel: localProviderLabel,
    );
  }

  double _sprayRateMlPerM2(AgriCrop? crop) {
    if (crop == null) return 50.0;
    if (crop.category == 'Rau ăn lá' || crop.category == 'Củ & Gia vị') {
      return 40.0;
    }
    if (const {'tomato', 'cucumber', 'melon', 'bitter_melon', 'eggplant', 'passion_fruit', 'sweet_corn'}
        .contains(crop.id)) {
      return 60.0;
    }
    return 50.0;
  }

  AiAgentResponse _solveCropEconomicsQuery({
    required FarmPlot plot,
    required AgriLibraryController library,
    required AiFarmReport report,
  }) {
    // 1. Ước tính chi phí phân bón từ khuyến nghị NPK + hữu cơ
    double fertCostVnd = 0.0;
    if (report.fertilizerRecommendations.isNotEmpty) {
      final top = report.fertilizerRecommendations.first;
      final pricePerKg = HomeFertilizerOption.parseAveragePricePerKgVnd(
        top.fertilizer.priceRangeVnd,
        packUnit: top.fertilizer.packUnit,
      );
      fertCostVnd += (top.recommendedGrams / 1000.0) * pricePerKg;
    } else {
      fertCostVnd += ((report.totalNGrams + report.totalPGrams + report.totalKGrams) / 1000.0) * 20000.0;
    }
    fertCostVnd += (report.totalOrganicGrams / 1000.0) * 10000.0;

    final effectiveArea = math.max(10.0, plot.areaM2);
    final seedAndMaterialCostVnd = effectiveArea * 3500.0 + plot.totalPlants * 350.0;
    final protectionAndWaterCostVnd = effectiveArea * 2200.0;
    final laborCostVnd = effectiveArea * 4500.0;
    final estimatedTotalCostVnd = fertCostVnd +
        seedAndMaterialCostVnd +
        protectionAndWaterCostVnd +
        laborCostVnd;

    // 2. Ước tính sản lượng & doanh thu theo từng luống cây
    double minYieldKg = 0.0;
    double maxYieldKg = 0.0;
    double minRevenueVnd = 0.0;
    double maxRevenueVnd = 0.0;

    for (final bed in plot.beds) {
      for (final entry in bed.allCrops) {
        final crop = library.findCropById(entry.cropId);
        final band = _estimateYieldAndPriceBand(crop);
        final yLow = entry.plantCount * band.kgPerPlantLow;
        final yHigh = entry.plantCount * band.kgPerPlantHigh;
        minYieldKg += yLow;
        maxYieldKg += yHigh;
        minRevenueVnd += yLow * band.priceLowVnd;
        maxRevenueVnd += yHigh * band.priceHighVnd;
      }
    }

    if (plot.beds.isEmpty) {
      minYieldKg = effectiveArea * 2.0;
      maxYieldKg = effectiveArea * 3.0;
      minRevenueVnd = minYieldKg * 15000.0;
      maxRevenueVnd = maxYieldKg * 22000.0;
    }

    final netLowVnd = minRevenueVnd - estimatedTotalCostVnd;
    final netHighVnd = maxRevenueVnd - estimatedTotalCostVnd;
    final roiLow = estimatedTotalCostVnd > 0
        ? (netLowVnd / estimatedTotalCostVnd) * 100.0
        : 0.0;
    final roiHigh = estimatedTotalCostVnd > 0
        ? (netHighVnd / estimatedTotalCostVnd) * 100.0
        : 0.0;

    final buf = StringBuffer()
      ..writeln(
          '[DỰ TOÁN KINH TẾ] Phân tích chi phí & lợi nhuận — ${plot.name} (${effectiveArea.toStringAsFixed(0)} m², ${plot.totalPlants} cây)')
      ..writeln(
          '- Chi phí phân bón dự kiến (NPK + Hữu cơ): ${FertilizerSubstitutionService.formatVnd(fertCostVnd)}')
      ..writeln(
          '- Chi phí giống, vật tư, BVTV & công chăm sóc: ${FertilizerSubstitutionService.formatVnd(seedAndMaterialCostVnd + protectionAndWaterCostVnd + laborCostVnd)}')
      ..writeln(
          '- Tổng chi phí đầu tư ước tính: ${FertilizerSubstitutionService.formatVnd(estimatedTotalCostVnd)}')
      ..writeln(
          '- Sản lượng kỳ vọng: ${minYieldKg.toStringAsFixed(0)} – ${maxYieldKg.toStringAsFixed(0)} kg')
      ..writeln(
          '- Biên doanh thu dự kiến: ${FertilizerSubstitutionService.formatVnd(minRevenueVnd)} – ${FertilizerSubstitutionService.formatVnd(maxRevenueVnd)}')
      ..writeln(
          '- Lợi nhuận ròng dự kiến: ${FertilizerSubstitutionService.formatVnd(netLowVnd)} – ${FertilizerSubstitutionService.formatVnd(netHighVnd)} (ROI ${roiLow.toStringAsFixed(0)}% – ${roiHigh.toStringAsFixed(0)}%)');

    if (plot.expenses.isNotEmpty || plot.harvests.isNotEmpty) {
      buf.writeln(
          '- Số liệu thực tế đã ghi sổ: Chi ${FertilizerSubstitutionService.formatVnd(plot.totalExpensesVnd)} · Thu ${FertilizerSubstitutionService.formatVnd(plot.totalRevenueVnd)} · Lãi ròng ${FertilizerSubstitutionService.formatVnd(plot.netProfitVnd)}');
    }
    buf.writeln('\nNguồn: FAO EcoCrop · AgriLib Economics Estimator');

    return AiAgentResponse(
      replyText: buf.toString().trim(),
      providerLabel: localProviderLabel,
    );
  }

  ({
    double kgPerPlantLow,
    double kgPerPlantHigh,
    double priceLowVnd,
    double priceHighVnd,
  }) _estimateYieldAndPriceBand(AgriCrop? crop) {
    if (crop == null) {
      return (
        kgPerPlantLow: 0.4,
        kgPerPlantHigh: 0.7,
        priceLowVnd: 16000.0,
        priceHighVnd: 24000.0,
      );
    }
    switch (crop.id) {
      case 'tomato':
      case 'cucumber':
      case 'eggplant':
        return (
          kgPerPlantLow: 1.8,
          kgPerPlantHigh: 2.8,
          priceLowVnd: 14000.0,
          priceHighVnd: 22000.0,
        );
      case 'melon':
      case 'passion_fruit':
        return (
          kgPerPlantLow: 1.4,
          kgPerPlantHigh: 2.2,
          priceLowVnd: 28000.0,
          priceHighVnd: 45000.0,
        );
      case 'strawberry':
        return (
          kgPerPlantLow: 0.35,
          kgPerPlantHigh: 0.60,
          priceLowVnd: 95000.0,
          priceHighVnd: 160000.0,
        );
      case 'bell_pepper':
      case 'chili':
        return (
          kgPerPlantLow: 0.9,
          kgPerPlantHigh: 1.6,
          priceLowVnd: 25000.0,
          priceHighVnd: 45000.0,
        );
      default:
        if (crop.category == 'Rau ăn lá') {
          return (
            kgPerPlantLow: 0.18,
            kgPerPlantHigh: 0.30,
            priceLowVnd: 16000.0,
            priceHighVnd: 26000.0,
          );
        }
        return (
          kgPerPlantLow: 0.45,
          kgPerPlantHigh: 0.85,
          priceLowVnd: 18000.0,
          priceHighVnd: 30000.0,
        );
    }
  }

  AiAgentResponse _solveMultiCropComparisonQuery({
    required List<AgriCrop> mentionedCrops,
    required FarmPlot plot,
    required AgriLibraryController library,
    required AiFarmReport report,
  }) {
    final cropsToCompare = <AgriCrop>[...mentionedCrops];
    if (cropsToCompare.length < 2) {
      for (final bed in plot.beds) {
        for (final entry in bed.allCrops) {
          final c = library.findCropById(entry.cropId);
          if (c != null && !cropsToCompare.any((x) => x.id == c.id)) {
            cropsToCompare.add(c);
          }
          if (cropsToCompare.length >= 2) break;
        }
        if (cropsToCompare.length >= 2) break;
      }
    }
    if (cropsToCompare.length < 2) {
      for (final fallbackId in const ['tomato', 'lettuce']) {
        final c = library.findCropById(fallbackId);
        if (c != null && !cropsToCompare.any((x) => x.id == c.id)) {
          cropsToCompare.add(c);
        }
      }
    }
    if (cropsToCompare.length < 2) {
      return const AiAgentResponse(
        replyText:
            '[SO SÁNH CÂY TRỒNG] Chưa đủ dữ liệu ít nhất 2 loài cây trong thư viện để đối chiếu.\n\nNguồn: FAO EcoCrop · Optimal Transport',
        providerLabel: localProviderLabel,
      );
    }

    final a = cropsToCompare[0];
    final b = cropsToCompare[1];
    final stageA = _findStage(a, 'vegetative');
    final stageB = _findStage(b, 'vegetative');
    final activeDayBlock = report.timeBlock.blockIndex == 4
        ? TimeBlockConfig.getBlock(1)
        : report.timeBlock;

    final compareOpt = _nutritionUseCase.execute(
      beds: [
        CropBed(
          id: 'cmp_a',
          code: '117_1',
          name: a.nameVi,
          cropType: a.nameVi,
          icon: a.emoji,
          growthStage: GrowthStage.vegetative,
          targetPh: stageA?.idealPh ?? (a.phMin + a.phMax) / 2.0,
          targetEc: stageA?.idealEc ?? (a.ecMin + a.ecMax) / 2.0,
          plantCount: 100,
          areaM2: 30.0,
          sensitivityFactor: a.sensitivityFactor,
          expertPhHighPenalty: a.expertPhHighPenalty,
        ),
        CropBed(
          id: 'cmp_b',
          code: '117_2',
          name: b.nameVi,
          cropType: b.nameVi,
          icon: b.emoji,
          growthStage: GrowthStage.vegetative,
          targetPh: stageB?.idealPh ?? (b.phMin + b.phMax) / 2.0,
          targetEc: stageB?.idealEc ?? (b.ecMin + b.ecMax) / 2.0,
          plantCount: 100,
          areaM2: 30.0,
          sensitivityFactor: b.sensitivityFactor,
          expertPhHighPenalty: b.expertPhHighPenalty,
        ),
      ],
      timeBlock: activeDayBlock,
      climate: report.climate,
      weightingMode: WeightingMode.areaAndSensitivity,
      clusteringMode: ClusteringControlMode.autoDetect,
    );

    final regimeLabel = compareOpt.isMultiBarycenterActive
        ? 'Đa tâm động Wasserstein (${compareOpt.clusters.length} cụm pha riêng — độ lệch pH/EC lớn)'
        : 'Đơn tâm toàn cục (Có thể pha chung 1 kỳ tại pH ${compareOpt.singleBarycenter.ph.toStringAsFixed(2)}, EC ${compareOpt.singleBarycenter.ec.toStringAsFixed(2)} mS/cm)';

    final aNorm = normalizeVietnamese(a.nameVi);
    final bNorm = normalizeVietnamese(b.nameVi);
    final isBadComp = a.companionCrops.bad
            .map(normalizeVietnamese)
            .any((e) => e.contains(bNorm) || bNorm.contains(e)) ||
        b.companionCrops.bad
            .map(normalizeVietnamese)
            .any((e) => e.contains(aNorm) || aNorm.contains(e));
    final isGoodComp = a.companionCrops.good
            .map(normalizeVietnamese)
            .any((e) => e.contains(bNorm) || bNorm.contains(e)) ||
        b.companionCrops.good
            .map(normalizeVietnamese)
            .any((e) => e.contains(aNorm) || aNorm.contains(e));

    final compVerdict = isBadComp
        ? 'KHÔNG khuyến nghị trồng chung sát luống (xung đột xen canh / cạnh tranh rễ hoặc lây chéo bệnh).'
        : (isGoodComp
            ? 'Tương hỗ tốt: phù hợp xen canh hỗ trợ sinh học và kiểm soát sâu bệnh.'
            : 'Trung tính: có thể bố trí chung khu vườn nếu tuân thủ chế độ tưới Optimal Transport.');

    final buf = StringBuffer()
      ..writeln('[SO SÁNH CÂY TRỒNG] ${a.nameVi} (${a.scientificName}) vs ${b.nameVi} (${b.scientificName})')
      ..writeln(
          '- ${a.nameVi}: pH ${a.phRange} | EC ${a.ecRange} mS/cm | Độ nhạy rễ: ${a.sensitivityFactor.toStringAsFixed(1)} | Chu kỳ: ${a.cycleText}')
      ..writeln(
          '- ${b.nameVi}: pH ${b.phRange} | EC ${b.ecRange} mS/cm | Độ nhạy rễ: ${b.sensitivityFactor.toStringAsFixed(1)} | Chu kỳ: ${b.cycleText}')
      ..writeln('- Chế độ Optimal Transport (${activeDayBlock.name}): $regimeLabel');

    if (compareOpt.isMultiBarycenterActive) {
      for (final c in compareOpt.clusters) {
        buf.writeln(
            '- Cụm ${c.clusterId} (${c.beds.map((e) => e.name).join(', ')}): pH ${c.phStar.toStringAsFixed(2)}, EC ${c.ecStar.toStringAsFixed(2)} mS/cm');
      }
    }
    buf.writeln('- Tương thích xen canh: $compVerdict');
    buf.writeln('\nNguồn: FAO EcoCrop · Optimal Transport');

    return AiAgentResponse(
      replyText: buf.toString().trim(),
      providerLabel: localProviderLabel,
    );
  }

  AiAgentResponse _solveSingleCropProfileQuery({
    required AgriCrop crop,
    required AgriLibraryController library,
  }) {
    final buf = StringBuffer()
      ..writeln(
          '[HỒ SƠ FAO] ${crop.nameVi} (${crop.nameEn} — ${crop.scientificName})')
      ..writeln('- Nhóm cây: ${crop.category} | Chu kỳ: ${crop.cycleText}')
      ..writeln(
          '- Ngưỡng sinh lý: pH ${crop.phRange} | EC ${crop.ecRange} mS/cm | Hệ số nhạy rễ: ${crop.sensitivityFactor.toStringAsFixed(1)}')
      ..writeln(
          '- Vi khí hậu: Nhiệt độ ${crop.cultivationConditions.tempRangeC} | Ánh sáng: ${crop.sunlight} | Tưới: ${crop.watering}')
      ..writeln(
          '- Mật độ trồng chuẩn: Hàng cách hàng ${crop.plantingGuide.rowSpacingM} · Cây cách cây ${crop.plantingGuide.plantSpacingCm} · Độ sâu gieo ${crop.plantingGuide.sowingDepthCm}');

    if (crop.stages.isNotEmpty) {
      buf.writeln('\nThông số 4 giai đoạn sinh trưởng:');
      for (final s in crop.stages) {
        buf.writeln(
            '- ${s.title} (${s.duration}): pH ${s.idealPh.toStringAsFixed(1)}, EC ${s.idealEc.toStringAsFixed(1)} mS/cm | NPK ${s.npkRatio} (N ${s.nGramPerPlant}g · P ${s.pGramPerPlant}g · K ${s.kGramPerPlant}g / cây)');
      }
    }

    if (crop.companionCrops.good.isNotEmpty || crop.companionCrops.bad.isNotEmpty) {
      buf.writeln('\nXen canh & Luân canh:');
      if (crop.companionCrops.good.isNotEmpty) {
        buf.writeln('- Xen canh tốt: ${crop.companionCrops.good.join(', ')}');
      }
      if (crop.companionCrops.bad.isNotEmpty) {
        buf.writeln('- Tránh trồng sát: ${crop.companionCrops.bad.join(', ')}');
      }
    }
    if (crop.cropRotation.good.isNotEmpty) {
      buf.writeln('- Luân canh tốt: ${crop.cropRotation.good.join(', ')}');
    }
    buf.writeln('\nNguồn: FAO EcoCrop');

    return AiAgentResponse(
      replyText: buf.toString().trim(),
      providerLabel: localProviderLabel,
    );
  }

  FarmPlotBed? _resolveBedInPlotFromSentence(
    String q,
    List<FarmPlotBed> beds,
    AgriLibraryController library,
  ) {
    if (beds.isEmpty) return null;
    final idxMatch = RegExp(r'luong\s*(\d+)').firstMatch(q);
    if (idxMatch != null) {
      final idx = (int.tryParse(idxMatch.group(1) ?? '') ?? 1) - 1;
      if (idx >= 0 && idx < beds.length) return beds[idx];
    }
    for (final bed in beds) {
      final bName = normalizeVietnamese(bed.bedName);
      final cName = normalizeVietnamese(bed.cropNameVi);
      if ((bName.isNotEmpty && q.contains(bName)) ||
          (cName.isNotEmpty && q.contains(cName))) {
        return bed;
      }
    }
    return null;
  }

  List<Map<String, String>> _trimHistory(List<Map<String, String>> history) {
    if (history.isEmpty) return const [];
    final recent = history.length > _maxHistoryTurns
        ? history.sublist(history.length - _maxHistoryTurns)
        : history;
    return recent
        .map((turn) {
          final role = turn['role'] == 'model' ? 'model' : 'user';
          final rawText = (turn['text'] ?? '').trim();
          final text = rawText.length > _maxHistoryTextChars
              ? '${rawText.substring(0, _maxHistoryTextChars - 1).trimRight()}…'
              : rawText;
          return {'role': role, 'text': text};
        })
        .where((turn) => (turn['text'] ?? '').isNotEmpty)
        .toList();
  }

  /// Xây dựng ngữ cảnh trang trại nén gọn (tiết kiệm token quota Gemini),
  /// chỉ giữ lại thông tin nông học thiết yếu và đính kèm `nutritionDeviation` khi có sự cố.
  Map<String, dynamic> _buildAppContext({
    required FarmPlot plot,
    required FarmPlotController farmController,
    required AiFarmReport report,
    required WeatherAdvisory weather,
    NutritionDeviationAnalysis? deviation,
  }) {
    final opt = report.optimizationResult;
    final log = farmController.todayCareLog;

    final compactBeds = <Map<String, dynamic>>[];
    for (int i = 0; i < plot.beds.length; i++) {
      final bed = plot.beds[i];
      final bedMap = <String, dynamic>{
        'bedIndex': i + 1,
        'bedName': bed.bedName.trim().isNotEmpty
            ? bed.bedName.trim()
            : 'Luống ${i + 1}',
        'cropNameVi': bed.cropNameVi,
        'stageCode': bed.stageCode,
        'plantCount': bed.plantCount,
        'areaM2': bed.bedAreaM2,
      };
      if (bed.companionCrops.isNotEmpty) {
        bedMap['intercrops'] = bed.companionCrops
            .map(
              (c) => {
                'cropNameVi': c.cropNameVi,
                'plantCount': c.plantCount,
              },
            )
            .toList();
      }
      if (bed.notes.trim().isNotEmpty) {
        final note = bed.notes.trim();
        bedMap['notes'] =
            note.length > 120 ? '${note.substring(0, 119)}…' : note;
      }
      compactBeds.add(bedMap);
    }

    final ctx = <String, dynamic>{
      'activePlot': {
        'id': plot.id,
        'name': plot.name,
        'areaM2': plot.areaM2,
        'usedBedAreaM2': plot.usedBedAreaM2,
        'remainingAreaM2': plot.remainingAreaM2,
        'cultivationMode': plot.cultivationMode.code,
        'totalPlants': plot.totalPlants,
        'beds': compactBeds,
      },
      'todayCareChecklist': {
        'completedCount': log.completedCount,
        'watering': log.isDone(CareTaskType.watering),
        'fertilizing': log.isDone(CareTaskType.fertilizing),
        'pestControl': log.isDone(CareTaskType.pestControl),
        'phEcCheck': log.isDone(CareTaskType.phEcCheck),
      },
      'optimalTransport': {
        'timeBlockIndex': report.timeBlock.blockIndex,
        'timeBlockName': report.timeBlock.name,
        'isNightShutdown': opt.isNightShutdown,
        'isMultiBarycenterActive': opt.isMultiBarycenterActive,
        'phStar': double.parse(opt.singleBarycenter.ph.toStringAsFixed(2)),
        'ecStar': double.parse(opt.singleBarycenter.ec.toStringAsFixed(2)),
        'totalNGrams': report.totalNGrams,
        'totalPGrams': report.totalPGrams,
        'totalKGrams': report.totalKGrams,
        if (report.fertilizerRecommendations.isNotEmpty)
          'topFertilizers': report.fertilizerRecommendations
              .take(2)
              .map(
                (f) => {
                  'name': f.fertilizer.name,
                  'npkLabel': f.fertilizer.npkLabel,
                  'recommendedGrams': f.recommendedGrams,
                },
              )
              .toList(),
      },
      'weather': {
        'locationName': weather.locationName,
        'temperatureC': weather.temperatureC,
        'humidityPct': weather.humidityPct,
        'rainProbabilityPct': weather.rainProbabilityPct,
        'windSpeedKmh': weather.windSpeedKmh,
        'sprayStatus': weather.sprayStatus,
        'fungalRiskLevel': weather.fungalRiskLevel,
        'scenario': weather.recommendedWeatherScenario,
      },
      if (farmController.plots.length > 1)
        'allPlots': farmController.plots
            .map(
              (p) => {
                'id': p.id,
                'name': p.name,
              },
            )
            .toList(),
      'availableScreens': availableAppScreens,
    };

    if (deviation != null) {
      ctx['nutritionDeviation'] = deviation.toCompactContextMap();
    }

    return ctx;
  }

  Future<Map<String, dynamic>?> _requestGeminiResponse({
    required String message,
    required List<Map<String, String>> history,
    required Map<String, dynamic> appContext,
  }) async {
    final invoker = _aiChatInvoker;
    if (invoker != null) {
      return invoker(
        message: message,
        history: history,
        appContext: appContext,
      );
    }

    // Chế độ APK độc lập trên điện thoại (đã nhúng GEMINI_API_KEY lúc build):
    // gọi thẳng Gemini REST API, bỏ qua hoàn toàn bước dò http://127.0.0.1:8080.
    if (_effectiveDirectGeminiApiKey.isNotEmpty) {
      return _callDirectGemini(
        message: message,
        history: history,
        appContext: appContext,
      );
    }

    // Chế độ phát triển (không có GEMINI_API_KEY nhúng): ưu tiên backend/server.py.
    final backendRes = await _apiClient.postAiChat(
      message: message,
      history: history,
      appContext: appContext,
    );
    if (backendRes != null && backendRes['requiresLocalFallback'] != true) {
      return backendRes;
    }

    return null;
  }

  /// Điểm gọi phục vụ unit test kiểm tra trực tiếp 2-tier fallback và TTL cache
  /// mà không phụ thuộc vào mạng thật.
  @visibleForTesting
  Future<Map<String, dynamic>?> callDirectGeminiForTest({
    required String message,
    List<Map<String, String>> history = const [],
    Map<String, dynamic> appContext = const {},
  }) {
    return _callDirectGemini(
      message: message,
      history: history,
      appContext: appContext,
    );
  }

  Future<Map<String, dynamic>?> _callDirectGemini({
    required String message,
    required List<Map<String, String>> history,
    required Map<String, dynamic> appContext,
  }) async {
    final apiKey = _effectiveDirectGeminiApiKey;
    if (apiKey.isEmpty) return null;

    final primaryModel = _effectiveDirectPrimaryModel;
    final fallbackModel = _effectiveDirectFallbackModel;
    final trimmedHistory = _trimHistory(history);
    final compactCtxJson = _encodeCompactContext(appContext);
    final cacheKey = _buildDirectCacheKey(
      message: message,
      compactContextJson: compactCtxJson,
      trimmedHistory: trimmedHistory,
      primaryModel: primaryModel,
      fallbackModel: fallbackModel,
    );

    final now = (_clock ?? DateTime.now)();
    final cached = _getDirectCachedResponse(cacheKey, now);
    if (cached != null) {
      return cached;
    }

    final contents = <Map<String, dynamic>>[];
    for (final turn in trimmedHistory) {
      final role = turn['role'] == 'model' ? 'model' : 'user';
      final text = (turn['text'] ?? '').trim();
      if (text.isNotEmpty) {
        contents.add({
          'role': role,
          'parts': [
            {'text': text},
          ],
        });
      }
    }
    contents.add({
      'role': 'user',
      'parts': [
        {'text': message.trim()},
      ],
    });

    final systemPrompt = _buildDirectSystemInstruction(compactCtxJson);
    final payload = <String, dynamic>{
      'systemInstruction': {
        'parts': [
          {'text': systemPrompt},
        ],
      },
      'contents': contents,
      'tools': [
        {
          'functionDeclarations': _geminiToolDeclarations(),
        },
      ],
      'generationConfig': const {
        'temperature': 0.3,
        'maxOutputTokens': 1024,
      },
    };

    final candidateModels = <String>[
      primaryModel,
      if (fallbackModel.isNotEmpty && fallbackModel != primaryModel)
        fallbackModel,
    ];
    final requester = _directHttpRequester ?? httpRequestJson;

    for (int idx = 0; idx < candidateModels.length; idx++) {
      final model = candidateModels[idx];
      final usedFallbackModel = idx > 0;
      final url =
          'https://generativelanguage.googleapis.com/v1beta/models/${Uri.encodeComponent(model)}:generateContent?key=${Uri.encodeQueryComponent(apiKey)}';

      Map<String, dynamic>? raw;
      try {
        raw = await requester(
          method: 'POST',
          url: url,
          body: payload,
          timeout: const Duration(seconds: 20),
        );
      } catch (_) {
        continue;
      }

      final parsed = _parseDirectGeminiResponse(
        raw,
        model: model,
        usedFallbackModel: usedFallbackModel,
      );
      if (parsed == null) {
        continue;
      }

      _storeDirectCachedResponse(cacheKey, parsed, (_clock ?? DateTime.now)());
      return parsed;
    }

    return null;
  }

  String _buildDirectSystemInstruction(String compactCtxJson) {
    const baseInstruction =
        'Bạn là Trợ lý AI Nông học chuyên sâu về Quản lý Độ lệch Chu trình Dinh dưỡng của ứng dụng AgriLib. '
        'Bạn hỗ trợ đầy đủ 3 tiện ích dinh dưỡng nâng cao (có thể mở qua tool open_app_screen): '
        'Quy đổi phân bón sẵn có tại nhà (fertilizer_sub), Kiểm tra tương kỵ pha chung phân bón & tách Bồn A/B (tank_mix), '
        'và Lịch bón phân tự co giãn 14 ngày theo mưa/nắng & tạm ngưng quá liều (feeding_calendar). '
        'Tập trung xử lý bón quá liều/sốc phân (overdose), bón thiếu/mưa rửa trôi (underdose), '
        'quên bón lệch lịch (missed_schedule), bón sai khung giờ sinh học (wrong_timing) và lệch pH/EC (ph_ec_imbalance). '
        'Luôn dùng chính xác các con số đã tính sẵn trong appContext (nutritionDeviation, optimalTransport, weather), không tự nhẩm sai lệch; '
        'tuyệt đối không khuyên bón gấp đôi khi quên lịch. '
        'Khi phát hiện sự cố lệch dinh dưỡng hãy gọi tool log_nutrition_deviation và trả lời súc tích từng bước bằng tiếng Việt. '
        'Định dạng văn bản thuần gọn gàng, dùng gạch đầu dòng (-) hoặc đánh số (1., 2.), TUYỆT ĐỐI KHÔNG dùng ký tự markdown thô như ***, **, *, ###, --- hay dấu nháy ngược. '
        'Chẩn đoán bệnh qua ảnh để riêng cho giai đoạn sau; nếu hỏi sâu về bệnh lá hãy hướng dẫn mở màn hình symptom_checker.';
    if (compactCtxJson.isEmpty || compactCtxJson == '{}') {
      return baseInstruction;
    }
    return '$baseInstruction\n\nNgữ cảnh vườn hiện tại (JSON gọn):\n$compactCtxJson';
  }

  Object? _canonicalizeForCache(Object? value) {
    if (value is Map<dynamic, dynamic>) {
      final sortedKeys = value.keys.map((k) => k.toString()).toList()..sort();
      final out = <String, Object?>{};
      for (final key in sortedKeys) {
        final rawVal = value[key];
        final cleaned = _canonicalizeForCache(rawVal);
        if (cleaned == null) continue;
        if (cleaned is String && cleaned.isEmpty) continue;
        if (cleaned is List<Object?> && cleaned.isEmpty) continue;
        if (cleaned is Map<String, Object?> && cleaned.isEmpty) continue;
        out[key] = cleaned;
      }
      return out;
    }
    if (value is List<dynamic>) {
      final out = <Object?>[];
      for (final item in value) {
        if (item == null) continue;
        out.add(_canonicalizeForCache(item));
      }
      return out;
    }
    return value;
  }

  String _encodeCompactContext(Map<String, dynamic> appContext) {
    if (appContext.isEmpty) return '{}';
    final canonical = _canonicalizeForCache(appContext);
    return jsonEncode(canonical);
  }

  String _buildDirectCacheKey({
    required String message,
    required String compactContextJson,
    required List<Map<String, String>> trimmedHistory,
    required String primaryModel,
    required String fallbackModel,
  }) {
    final normMsg =
        message.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    final tail = trimmedHistory.length > 2
        ? trimmedHistory.sublist(trimmedHistory.length - 2)
        : trimmedHistory;
    final tailJson = jsonEncode(tail);
    return '$primaryModel|$fallbackModel|$normMsg|$compactContextJson|$tailJson';
  }

  Map<String, dynamic>? _getDirectCachedResponse(
    String cacheKey,
    DateTime now,
  ) {
    final entry = _directGeminiCache[cacheKey];
    if (entry == null) return null;
    if (!now.isBefore(entry.expiresAt)) {
      _directGeminiCache.remove(cacheKey);
      return null;
    }
    final cloned = _deepCloneJsonMap(entry.response);
    cloned['cached'] = true;
    return cloned;
  }

  void _storeDirectCachedResponse(
    String cacheKey,
    Map<String, dynamic> response,
    DateTime now,
  ) {
    final expiredKeys = <String>[];
    _directGeminiCache.forEach((key, entry) {
      if (!now.isBefore(entry.expiresAt)) {
        expiredKeys.add(key);
      }
    });
    for (final key in expiredKeys) {
      _directGeminiCache.remove(key);
    }

    while (_directGeminiCache.length >= _directGeminiCacheMaxEntries) {
      _directGeminiCache.remove(_directGeminiCache.keys.first);
    }

    final stored = _deepCloneJsonMap(response);
    stored['cached'] = false;
    _directGeminiCache[cacheKey] = _DirectGeminiCacheEntry(
      expiresAt: now.add(_directGeminiCacheTtl),
      response: stored,
    );
  }

  Map<String, dynamic> _deepCloneJsonMap(Map<String, dynamic> source) {
    return Map<String, dynamic>.from(
      jsonDecode(jsonEncode(source)) as Map<dynamic, dynamic>,
    );
  }

  Map<String, dynamic>? _parseDirectGeminiResponse(
    Map<String, dynamic>? raw, {
    required String model,
    required bool usedFallbackModel,
  }) {
    if (raw == null || raw['error'] != null) return null;

    final candidates = raw['candidates'];
    if (candidates is! List<dynamic> || candidates.isEmpty) return null;
    final firstCandidate = candidates.first;
    if (firstCandidate is! Map<dynamic, dynamic>) return null;
    final content = firstCandidate['content'];
    if (content is! Map<dynamic, dynamic>) return null;
    final parts = content['parts'];
    if (parts is! List<dynamic> || parts.isEmpty) return null;

    final textParts = <String>[];
    final actions = <Map<String, dynamic>>[];
    for (final part in parts) {
      if (part is! Map<dynamic, dynamic>) continue;
      final isThought = part['thought'] == true;
      if (!isThought &&
          part['text'] is String &&
          (part['text'] as String).trim().isNotEmpty) {
        textParts.add((part['text'] as String).trim());
      }
      final fc = part['functionCall'];
      if (fc is Map<dynamic, dynamic> &&
          fc['name'] is String &&
          (fc['name'] as String).trim().isNotEmpty) {
        final rawArgs = fc['args'];
        final args = rawArgs is Map<dynamic, dynamic>
            ? Map<String, dynamic>.from(rawArgs)
            : <String, dynamic>{};
        actions.add({
          'name': (fc['name'] as String).trim(),
          'args': args,
        });
      }
    }

    if (textParts.isEmpty && actions.isEmpty) return null;

    final cleanReplyText =
        AiTextFormatter.sanitizePlainText(textParts.join('\n\n').trim());

    return {
      'provider': 'gemini',
      'model': model,
      'usedFallbackModel': usedFallbackModel,
      'cached': false,
      'requiresLocalFallback': false,
      'replyText': cleanReplyText,
      'actions': actions,
    };
  }

  List<Map<String, dynamic>> _geminiToolDeclarations() {
    return [
      {
        'name': 'toggle_care_task',
        'description': 'Đánh dấu hoàn thành hoặc chưa hoàn thành một hạng mục chăm sóc hôm nay.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'task': {
              'type': 'STRING',
              'enum': ['watering', 'fertilizing', 'pestControl', 'phEcCheck'],
            },
            'done': {'type': 'BOOLEAN'},
          },
          'required': ['task', 'done'],
        },
      },
      {
        'name': 'add_or_update_bed',
        'description':
            'Thêm số lượng cây vào luống hiện có hoặc tạo luống mới trên mảnh vườn đang chọn (tuân thủ nghiêm ngặt diện tích còn trống).',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'crop_name_or_id': {'type': 'STRING'},
            'plant_count': {'type': 'INTEGER'},
            'bed_area_m2': {'type': 'NUMBER'},
            'stage_code': {'type': 'STRING'},
          },
          'required': ['crop_name_or_id', 'plant_count'],
        },
      },
      {
        'name': 'add_intercrop_to_bed',
        'description': 'Thêm cây trồng xen canh vào một luống (bed_index bắt đầu từ 1).',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'crop_name_or_id': {'type': 'STRING'},
            'plant_count': {'type': 'INTEGER'},
            'bed_index': {'type': 'INTEGER'},
          },
          'required': ['crop_name_or_id', 'plant_count'],
        },
      },
      {
        'name': 'switch_cultivation_mode',
        'description': 'Đổi chế độ canh tác của mảnh vườn hiện tại.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'mode': {
              'type': 'STRING',
              'enum': ['monoculture', 'intercropping', 'rotation'],
            },
          },
          'required': ['mode'],
        },
      },
      {
        'name': 'switch_time_block',
        'description': 'Chuyển khối giờ sinh học (1: Sáng, 2: Trưa, 3: Chiều, 4: Đêm).',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'block_index': {'type': 'INTEGER'},
          },
          'required': ['block_index'],
        },
      },
      {
        'name': 'select_farm_plot',
        'description': 'Chuyển sang mảnh vườn khác theo tên hoặc ID.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'plot_name_or_id': {'type': 'STRING'},
          },
          'required': ['plot_name_or_id'],
        },
      },
      {
        'name': 'request_delete_plot_or_bed',
        'description': 'Yêu cầu xác nhận từ người dùng trước khi xóa mảnh vườn hoặc luống cây.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'target_type': {
              'type': 'STRING',
              'enum': ['plot', 'bed'],
            },
            'target_name': {'type': 'STRING'},
          },
          'required': ['target_type'],
        },
      },
      {
        'name': 'open_app_screen',
        'description': 'Mở một màn hình hoặc công cụ cụ thể trong ứng dụng AgriLib.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'screen_id': {
              'type': 'STRING',
              'enum': availableAppScreens.keys.toList(),
            },
            'query': {'type': 'STRING'},
          },
          'required': ['screen_id'],
        },
      },
      {
        'name': 'log_nutrition_deviation',
        'description':
            'Ghi nhận sự cố lệch chu trình dinh dưỡng (bón quá liều, thiếu liều/rửa trôi, quên bón, sai khung giờ, lệch pH/EC) vào ghi chú luống và nhắc kiểm tra lại pH/EC.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'deviation_type': {
              'type': 'STRING',
              'enum': [
                'overdose',
                'underdose',
                'missed_schedule',
                'wrong_timing',
                'ph_ec_imbalance',
              ],
            },
            'severity': {
              'type': 'STRING',
              'enum': ['low', 'moderate', 'high', 'critical'],
            },
            'summary': {'type': 'STRING'},
            'pause_fertilizing_days': {'type': 'INTEGER'},
            'target_bed_name': {'type': 'STRING'},
            'recommend_ph_ec_check': {'type': 'BOOLEAN'},
          },
          'required': ['deviation_type', 'severity', 'summary'],
        },
      },
    ];
  }

  Future<AiAgentResponse> _executeGeminiResponse({
    required Map<String, dynamic> remoteRes,
    required FarmPlot plot,
    required FarmPlotController farmController,
    required AgriLibraryController library,
    required AiFarmReport report,
    required WeatherAdvisory weather,
    required int resolvedBlock,
    NutritionDeviationAnalysis? deviationAnalysis,
    void Function(int blockIndex)? onChangeTimeBlock,
    void Function(String screenId, {String? query})? onNavigateScreen,
  }) async {
    final executedActions = <AiExecutedAction>[];
    final rejectedActionMessages = <String>[];
    AiPendingConfirmation? pendingConfirmation;
    String? navigatedScreenLabel;
    Map<String, dynamic>? loggedDeviationArgs;
    final rawActions = remoteRes['actions'];
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    int seq = 0;

    if (rawActions is List) {
      for (final rawAction in rawActions) {
        if (rawAction is! Map) continue;
        final name = (rawAction['name'] ?? '').toString().trim();
        final args = rawAction['args'] is Map
            ? Map<String, dynamic>.from(rawAction['args'] as Map)
            : <String, dynamic>{};
        seq++;

        switch (name) {
          case 'toggle_care_task':
            final taskCode = (args['task'] ?? '').toString().trim();
            final done = args['done'] == true;
            final task = _parseCareTask(taskCode);
            if (task != null) {
              final prevDone = farmController.isCareTaskDoneToday(task);
              await farmController.setCareTaskDone(task, done);
              executedActions.add(
                AiExecutedAction(
                  actionId: 'gemini_care_${task.code}_${nowMs}_$seq',
                  label: '${done ? 'Đã xong' : 'Bỏ tích'} ${task.shortLabelVi}',
                  undo: () => farmController.setCareTaskDone(task, prevDone),
                ),
              );
            }
            break;

          case 'add_or_update_bed':
            final cropQuery = (args['crop_name_or_id'] ?? '').toString().trim();
            final count = (args['plant_count'] as num?)?.toInt() ?? 0;
            final hasExplicitArea = args['bed_area_m2'] is num;
            final explicitArea = (args['bed_area_m2'] as num?)?.toDouble();
            final stageCode =
                (args['stage_code'] ?? 'vegetative').toString().trim();
            final matchedCrop = _findCropByIdOrQuery(cropQuery, library.crops);
            final currentPlot = farmController.activePlot ?? plot;
            if (count > 0 && matchedCrop != null) {
              FarmPlotBed? existingBed;
              for (final bed in currentPlot.beds) {
                if (bed.cropId == matchedCrop.id) {
                  existingBed = bed;
                  break;
                }
              }
              if (existingBed != null) {
                final prevBed = existingBed;
                final updated = prevBed.copyWith(
                  plantCount: prevBed.plantCount + count,
                  bedAreaM2: hasExplicitArea ? explicitArea : prevBed.bedAreaM2,
                );
                final ok = await farmController.updateBedInActivePlot(updated);
                if (ok) {
                  executedActions.add(
                    AiExecutedAction(
                      actionId: 'gemini_add_plants_${nowMs}_$seq',
                      label: 'Đã thêm $count cây ${matchedCrop.nameVi}',
                      undo: () => farmController.updateBedInActivePlot(prevBed),
                    ),
                  );
                } else {
                  rejectedActionMessages.add(
                    farmController.lastValidationError ??
                        'Không thể cập nhật luống ${matchedCrop.nameVi} vì vượt quá diện tích thửa ruộng.',
                  );
                }
              } else {
                final bedId = 'bed_ai_${nowMs}_$seq';
                final resolvedArea = hasExplicitArea
                    ? explicitArea!
                    : FarmPlotBed.suggestAreaM2(
                        plantCount: count,
                        rowSpacingM: 0.6,
                        plantSpacingCm: 35.0,
                      );
                final newBed = FarmPlotBed(
                  id: bedId,
                  bedName:
                      'Luống ${currentPlot.beds.length + 1} - ${matchedCrop.nameVi}',
                  cropId: matchedCrop.id,
                  cropNameVi: matchedCrop.nameVi,
                  emoji: matchedCrop.emoji,
                  stageCode: stageCode.isNotEmpty ? stageCode : 'vegetative',
                  bedAreaM2: resolvedArea,
                  plantCount: count,
                  notes: 'Tạo tự động bởi Gemini AI',
                );
                final ok = await farmController.addBedToActivePlot(newBed);
                if (ok) {
                  executedActions.add(
                    AiExecutedAction(
                      actionId: 'gemini_add_bed_${nowMs}_$seq',
                      label: 'Đã tạo luống $count cây ${matchedCrop.nameVi}',
                      undo: () => farmController.removeBedFromActivePlot(bedId),
                    ),
                  );
                } else {
                  rejectedActionMessages.add(
                    farmController.lastValidationError ??
                        'Không thể tạo luống ${matchedCrop.nameVi} (${resolvedArea.toStringAsFixed(1)} m²) do vượt quá diện tích còn trống của ruộng.',
                  );
                }
              }
            }
            break;

          case 'add_intercrop_to_bed':
            final cropQuery = (args['crop_name_or_id'] ?? '').toString().trim();
            final count = (args['plant_count'] as num?)?.toInt() ?? 0;
            final bedIdxRaw = (args['bed_index'] as num?)?.toInt() ?? 1;
            final matchedCrop = _findCropByIdOrQuery(cropQuery, library.crops);
            final currentPlot = farmController.activePlot ?? plot;
            if (count > 0 &&
                matchedCrop != null &&
                currentPlot.beds.isNotEmpty) {
              final safeIdx =
                  (bedIdxRaw - 1).clamp(0, currentPlot.beds.length - 1);
              final targetBed = currentPlot.beds[safeIdx];
              final prevBed = targetBed;
              await farmController.addIntercropToBed(
                targetBed.id,
                IntercropEntry(
                  cropId: matchedCrop.id,
                  cropNameVi: matchedCrop.nameVi,
                  emoji: matchedCrop.emoji,
                  plantCount: count,
                ),
              );
              executedActions.add(
                AiExecutedAction(
                  actionId: 'gemini_intercrop_${nowMs}_$seq',
                  label:
                      'Đã xen canh $count cây ${matchedCrop.nameVi} vào luống ${safeIdx + 1}',
                  undo: () => farmController.updateBedInActivePlot(prevBed),
                ),
              );
            }
            break;

          case 'switch_cultivation_mode':
            final modeCode = (args['mode'] ?? '').toString().trim();
            final targetMode = _parseCultivationMode(modeCode);
            final currentPlot = farmController.activePlot ?? plot;
            if (targetMode != null) {
              final prevMode = currentPlot.cultivationMode;
              await farmController.setCultivationMode(targetMode);
              executedActions.add(
                AiExecutedAction(
                  actionId: 'gemini_mode_${nowMs}_$seq',
                  label: 'Chuyển sang ${targetMode.labelVi}',
                  undo: () => farmController.setCultivationMode(prevMode),
                ),
              );
            }
            break;

          case 'switch_time_block':
            final blockIdx = (args['block_index'] as num?)?.toInt();
            if (blockIdx != null &&
                blockIdx >= 1 &&
                blockIdx <= 4 &&
                onChangeTimeBlock != null) {
              final prevBlock = resolvedBlock;
              onChangeTimeBlock(blockIdx);
              final blockConfig = TimeBlockConfig.getBlock(blockIdx);
              executedActions.add(
                AiExecutedAction(
                  actionId: 'gemini_block_${blockIdx}_${nowMs}_$seq',
                  label: 'Chuyển sang ${blockConfig.name}',
                  undo: () async => onChangeTimeBlock(prevBlock),
                ),
              );
            }
            break;

          case 'select_farm_plot':
            final query = (args['plot_name_or_id'] ?? '').toString().trim();
            if (query.isNotEmpty) {
              final prevPlotId = farmController.activePlot?.id;
              final queryNorm = normalizeVietnamese(query);
              FarmPlot? matchedPlot;
              for (final p in farmController.plots) {
                if (p.id == query ||
                    normalizeVietnamese(p.name).contains(queryNorm) ||
                    queryNorm.contains(normalizeVietnamese(p.name))) {
                  matchedPlot = p;
                  break;
                }
              }
              if (matchedPlot != null) {
                final selectedPlot = matchedPlot;
                await farmController.selectPlot(selectedPlot.id);
                executedActions.add(
                  AiExecutedAction(
                    actionId: 'gemini_plot_${nowMs}_$seq',
                    label: 'Chuyển sang ${selectedPlot.name}',
                    undo: () async {
                      if (prevPlotId != null) {
                        await farmController.selectPlot(prevPlotId);
                      }
                    },
                  ),
                );
              }
            }
            break;

          case 'request_delete_plot_or_bed':
            final targetType = (args['target_type'] ?? 'plot').toString().trim();
            final targetName = (args['target_name'] ?? '').toString().trim();
            final currentPlot = farmController.activePlot ?? plot;
            if (targetType == 'bed' && currentPlot.beds.isNotEmpty) {
              final targetBed = _findTargetBedForDeletion(
                normalizeVietnamese(targetName),
                currentPlot.beds,
              );
              final bedTitle = targetBed.bedName.trim().isNotEmpty
                  ? targetBed.bedName.trim()
                  : '${targetBed.emoji} ${targetBed.cropNameVi}';
              pendingConfirmation = AiPendingConfirmation(
                title: 'Xác nhận xóa luống',
                detail:
                    'Xóa luống "$bedTitle" (${targetBed.bedAreaM2.toStringAsFixed(0)} m², ${targetBed.totalPlantsInBed} cây) khỏi mảnh vườn "${currentPlot.name}".',
                confirmLabel: 'Xóa luống',
                onConfirm: () =>
                    farmController.removeBedFromActivePlot(targetBed.id),
              );
            } else {
              pendingConfirmation = AiPendingConfirmation(
                title: 'Xác nhận xóa mảnh vườn',
                detail:
                    'Bạn có chắc muốn xóa mảnh vườn "${currentPlot.name}" (${currentPlot.areaM2.toStringAsFixed(0)} m², ${currentPlot.totalPlants} cây)?',
                confirmLabel: 'Xóa mảnh vườn',
                onConfirm: () => farmController.deletePlot(currentPlot.id),
              );
            }
            break;

          case 'open_app_screen':
            final screenId = (args['screen_id'] ?? '').toString().trim();
            final rawQuery = (args['query'] ?? '').toString().trim();
            final query = rawQuery.isNotEmpty ? rawQuery : null;
            if (availableAppScreens.containsKey(screenId)) {
              final screenLabel = availableAppScreens[screenId]!;
              navigatedScreenLabel = screenLabel;
              onNavigateScreen?.call(screenId, query: query);
              executedActions.add(
                AiExecutedAction(
                  actionId: 'gemini_nav_${screenId}_${nowMs}_$seq',
                  label: 'Đã mở $screenLabel',
                  actionButtonLabel: 'Mở lại',
                  isNavigation: true,
                  undo: () async =>
                      onNavigateScreen?.call(screenId, query: query),
                ),
              );
            }
            break;

          case 'log_nutrition_deviation':
            final devType = (args['deviation_type'] ??
                    deviationAnalysis?.type.code ??
                    'overdose')
                .toString()
                .trim();
            final severity = (args['severity'] ??
                    deviationAnalysis?.severity.code ??
                    'moderate')
                .toString()
                .trim();
            final summary = AiTextFormatter.sanitizePlainText(
              (args['summary'] ??
                      deviationAnalysis?.incidentSummary ??
                      '')
                  .toString()
                  .trim(),
            );
            final pauseDays = (args['pause_fertilizing_days'] as num?)?.toInt() ??
                deviationAnalysis?.recommendedPauseDays ??
                0;
            final targetBedName = (args['target_bed_name'] ??
                    deviationAnalysis?.targetBedName ??
                    '')
                .toString()
                .trim();
            final recommendPhEcCheck = args['recommend_ph_ec_check'] is bool
                ? args['recommend_ph_ec_check'] as bool
                : true;

            loggedDeviationArgs = {
              'deviation_type': devType,
              'severity': severity,
              'summary': summary,
              'pause_fertilizing_days': pauseDays,
              'target_bed_name': targetBedName,
              'recommend_ph_ec_check': recommendPhEcCheck,
            };

            final action = await NutritionDeviationEngine.applyDeviationIncident(
              plot: plot,
              farmController: farmController,
              deviationTypeCode: devType,
              severityCode: severity,
              summary: summary,
              pauseFertilizingDays: pauseDays,
              targetBedName: targetBedName,
              recommendPhEcCheck: recommendPhEcCheck,
              actionIdPrefix: 'gemini_deviation_${nowMs}_$seq',
            );
            if (action != null) {
              executedActions.add(action);
            }
            break;
        }
      }
    }

    var replyText = (remoteRes['replyText'] ?? '').toString().trim();
    if (rejectedActionMessages.isNotEmpty) {
      final rejectionSummary =
          '[KHÔNG THỂ THỰC THI]\n${rejectedActionMessages.map((m) => '• $m').join('\n')}';
      if (executedActions.isEmpty) {
        replyText = rejectionSummary;
      } else if (replyText.isEmpty) {
        final summary = executedActions.map((a) => '• ${a.label}').join('\n');
        replyText = '$rejectionSummary\n\n[ĐÃ THỰC THI]\n$summary';
      } else {
        replyText = '$rejectionSummary\n\n$replyText';
      }
    } else if (replyText.isEmpty) {
      if (loggedDeviationArgs != null) {
        final summaryArg = (loggedDeviationArgs['summary'] ?? '').toString();
        final severityArg = (loggedDeviationArgs['severity'] ?? '').toString();
        final pauseArg =
            (loggedDeviationArgs['pause_fertilizing_days'] as num?)?.toInt();
        final bedArg =
            (loggedDeviationArgs['target_bed_name'] ?? '').toString();
        final devTypeArg =
            (loggedDeviationArgs['deviation_type'] ?? 'overdose').toString();
        final recommendCheckArg =
            loggedDeviationArgs['recommend_ph_ec_check'] != false;

        if (deviationAnalysis != null) {
          replyText = _deviationEngine.formatRecoveryGuide(
            analysis: deviationAnalysis,
            plot: plot,
            weather: weather,
            timeBlock: report.timeBlock,
            geminiSummary: summaryArg,
            severityCodeOverride: severityArg,
            pauseDaysOverride: pauseArg,
            targetBedNameOverride: bedArg,
          );
        } else {
          replyText = _deviationEngine.formatGeminiToolOnlyReply(
            deviationTypeCode: devTypeArg,
            severityCode: severityArg,
            summary: summaryArg,
            pauseFertilizingDays: pauseArg ?? 0,
            targetBedName: bedArg,
            recommendPhEcCheck: recommendCheckArg,
            plot: plot,
            report: report,
            weather: weather,
          );
        }
      } else if (deviationAnalysis != null) {
        replyText = _deviationEngine.formatRecoveryGuide(
          analysis: deviationAnalysis,
          plot: plot,
          weather: weather,
          timeBlock: report.timeBlock,
        );
      } else if (pendingConfirmation != null) {
        replyText =
            '[CẦN XÁC NHẬN]\n${pendingConfirmation.title}: ${pendingConfirmation.detail}\nVui lòng chọn Xác nhận bên dưới để áp dụng.';
      } else if (executedActions.isNotEmpty) {
        final summary = executedActions.map((a) => '• ${a.label}').join('\n');
        replyText = '[ĐÃ THỰC THI]\n$summary';
      } else {
        replyText =
            'Tôi đã nhận được yêu cầu của bạn. Bạn có thể hỏi thêm về chăm sóc vườn, dinh dưỡng NPK hoặc mở nhanh các công cụ trong AgriLib.';
      }
    }

    final isCached = remoteRes['cached'] == true;
    final usedFallbackModel = remoteRes['usedFallbackModel'] == true;
    final String providerLabel;
    if (isCached) {
      providerLabel = 'Gemini AI (Cache)';
    } else if (usedFallbackModel) {
      providerLabel = 'Gemini AI (Lite)';
    } else {
      providerLabel = 'Gemini AI';
    }

    return AiAgentResponse(
      replyText: replyText,
      executedActions: executedActions,
      pendingConfirmation: pendingConfirmation,
      providerLabel: providerLabel,
      navigatedScreenLabel: navigatedScreenLabel,
    );
  }

  CareTaskType? _parseCareTask(String code) {
    switch (code) {
      case 'watering':
        return CareTaskType.watering;
      case 'fertilizing':
        return CareTaskType.fertilizing;
      case 'pestControl':
        return CareTaskType.pestControl;
      case 'phEcCheck':
        return CareTaskType.phEcCheck;
      default:
        return null;
    }
  }

  CultivationMode? _parseCultivationMode(String code) {
    switch (code) {
      case 'monoculture':
        return CultivationMode.monoculture;
      case 'intercropping':
        return CultivationMode.intercropping;
      case 'rotation':
        return CultivationMode.rotation;
      default:
        return null;
    }
  }

  AgriCrop? _findCropByIdOrQuery(String raw, List<AgriCrop> crops) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    for (final c in crops) {
      if (c.id == trimmed) return c;
    }
    return _findCropByQuery(normalizeVietnamese(trimmed), crops);
  }

  (String, String?)? _detectNavigationIntent(
    String q,
    String originalMessage,
    AgriLibraryController library,
  ) {
    String? matchedCropId;
    final crop = _findCropByQuery(q, library.crops);
    if (crop != null) {
      matchedCropId = crop.id;
    }

    final hasNavVerb = _matchesAny(q, [
      'mo ',
      'xem ',
      'vao ',
      'chuyen sang ',
      'cong cu ',
      'man hinh ',
    ]);

    if (_matchesAny(q, [
      'mo ban do',
      'ban do do ruong',
      'ban do ve tinh',
      'do dien tich',
      'khoanh vung',
    ])) {
      return ('map_picker', null);
    }

    const bareEconomics = <String>{'tinh kinh te', 'tinh loi nhuan'};
    if (bareEconomics.contains(q) ||
        _matchesAny(q, [
          'cong cu kinh te',
          'cong cu tinh kinh te',
          'mo kinh te',
          'mo cong cu kinh te',
          'mo tinh kinh te',
          'xem kinh te',
          'gia hoa von',
          'ngan sach toi da',
        ])) {
      return ('economics_calc', null);
    }

    const bareDosage = <String>{
      'tinh lieu luong',
      'lieu luong binh phun',
      'pha binh phun',
      'tinh binh phun',
    };
    if (bareDosage.contains(q) ||
        (hasNavVerb && _matchesAny(q, ['binh phun', 'lieu luong']))) {
      return ('dosage_calc', null);
    }

    const bareSub = <String>{
      'quy doi phan bon',
      'quy doi phan',
      'thay the phan o nha',
      'thay the phan',
      'doi phan bon',
      'doi phan o nha',
      'phan san co',
      'phan o nha',
      'phan co san',
      'tinh thay the phan',
    };
    if (bareSub.contains(q) ||
        (hasNavVerb &&
            _matchesAny(q, [
              'quy doi phan',
              'thay the phan',
              'doi phan bon',
              'doi phan o nha',
              'phan san co',
              'phan o nha',
            ]))) {
      return ('fertilizer_sub', null);
    }

    const bareTankMix = <String>{
      'kiem tra tuong ky',
      'pha chung canxi voi lan',
      'tuong ky',
      'ket tua',
      'pha chung',
      'tron chung',
      'tach bon a',
      'bon a bon b',
      'kiem tra pha phan',
      'pha canxi',
    };
    if (bareTankMix.contains(q) ||
        (hasNavVerb &&
            _matchesAny(q, [
              'tuong ky',
              'ket tua',
              'pha chung',
              'tron chung',
              'pha phan',
              'bon a',
            ]))) {
      return ('tank_mix', null);
    }

    const bareFeeding = <String>{
      'lich bon phan',
      'lich bon co gian',
      'lich dinh duong',
      'lich bon 14 ngay',
      'lich bon',
    };
    if (bareFeeding.contains(q) ||
        _matchesAny(q, [
          'xem lich bon',
          'mo lich bon',
          'vao lich bon',
          'cong cu lich bon',
          'mo lich dinh duong',
        ])) {
      return ('feeding_calendar', null);
    }

    if (_matchesAny(q, [
      'mo tinh phan bon',
      'mo cong cu dinh duong',
      'mo tinh dinh duong',
      'cong cu tinh npk',
      'bang tinh dinh duong',
    ])) {
      return ('nutrition_calc', null);
    }

    const bareSymptom = <String>{
      'chan doan benh',
      'kiem tra trieu chung',
      'kham benh cay',
    };
    if (bareSymptom.contains(q) ||
        _matchesAny(q, [
          'mo chan doan',
          'xem chan doan',
          'vao chan doan',
          'cong cu chan doan',
          'mo kham benh',
        ])) {
      return ('symptom_checker', matchedCropId);
    }

    if (_matchesAny(q, [
      'mo thu vien',
      'vao thu vien',
      'xem thu vien',
      'thu vien cay trong',
    ])) {
      return ('library', matchedCropId);
    }
    if (_matchesAny(q, [
      'meo canh tac',
      'mo meo canh tac',
      'ky thuat canh tac',
      'lo trinh canh tac',
    ])) {
      return ('cultivation_tips', matchedCropId);
    }
    if (_matchesAny(q, [
      'xem tin tuc',
      'mo tin tuc',
      'doc tin tuc',
      'tin tuc nong',
      'tin nong vu',
    ])) {
      return ('news', null);
    }
    if (_matchesAny(q, [
      'mo cong dong',
      'vao cong dong',
      'xem cong dong',
      'dien dan nong',
    ])) {
      return ('community', null);
    }
    if (_matchesAny(q, [
      'mo trang trai',
      've trang trai',
      'tab trang trai',
    ])) {
      return ('farm_tab', null);
    }
    return null;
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

  static const Map<String, List<String>> _cropAliases = {
    'lettuce': ['rau xa lach', 'xa lach', 'salad'],
    'mustard': ['rau cai ngot', 'cai ngot'],
    'water_spinach': ['rau muong'],
    'bok_choy': ['cai thia', 'cai chip'],
    'spinach': ['cai bo xoi', 'bo xoi', 'rau chan vit', 'spinach'],
    'cabbage': ['bap cai', 'cai bap'],
    'amaranth': ['rau den', 'den do', 'den xanh'],
    'basil': ['hung que', 'rau que'],
    'tomato': ['ca chua'],
    'strawberry': ['dau tay'],
    'cucumber': ['dua chuot', 'dua leo'],
    'melon': ['dua luoi', 'dua vang'],
    'bell_pepper': ['ot chuong', 'ot ngot'],
    'chili': ['ot chi thien', 'ot hiem', 'ot cay', 'ot'],
    'eggplant': ['ca tim'],
    'okra': ['dau bap', 'muop tay'],
    'bitter_melon': ['kho qua', 'muop dang'],
    'green_onion': ['hanh la', 'hanh hoa'],
    'potato': ['khoai tay'],
    'carrot': ['ca rot'],
    'radish': ['cu cai trang', 'cu cai'],
    'ginger': ['cu gung', 'gung'],
    'green_bean': ['dau co ve', 'dau cove', 'dau ve'],
    'sweet_corn': ['ngo ngot', 'bap ngot', 'ngo', 'bap'],
    'passion_fruit': ['chanh day', 'chanh leo'],
  };

  List<AgriCrop> _findCropsInQuery(
    String normalizedQuery,
    List<AgriCrop> crops,
  ) {
    if (normalizedQuery.isEmpty || crops.isEmpty) return const [];

    final candidates = <({AgriCrop crop, String alias})>[];
    for (final crop in crops) {
      final aliasSet = <String>{
        ...(_cropAliases[crop.id] ?? const []),
      };
      final nameNorm = normalizeVietnamese(crop.nameVi);
      if (nameNorm.isNotEmpty) aliasSet.add(nameNorm);
      if (crop.nameVi.contains('(')) {
        final mainPart = normalizeVietnamese(crop.nameVi.split('(').first);
        final parenPart = normalizeVietnamese(
          crop.nameVi.split('(').last.replaceAll(')', ''),
        );
        if (mainPart.isNotEmpty) aliasSet.add(mainPart);
        if (parenPart.isNotEmpty) aliasSet.add(parenPart);
      }
      final idNorm = normalizeVietnamese(crop.id.replaceAll('_', ' '));
      if (idNorm.isNotEmpty) aliasSet.add(idNorm);

      for (final alias in aliasSet) {
        if (alias.trim().isNotEmpty) {
          candidates.add((crop: crop, alias: alias.trim()));
        }
      }
    }

    // Match longest aliases first so e.g. 'ot chuong' / 'bap cai' / 'dau bap'
    // claim their spans before short aliases like 'ot' or 'bap'.
    candidates.sort((a, b) => b.alias.length.compareTo(a.alias.length));

    final claimedSpans = <(int, int)>[];
    final hits = <(int pos, AgriCrop crop)>[];
    final seenIds = <String>{};

    for (final item in candidates) {
      if (seenIds.contains(item.crop.id)) continue;
      final pattern = RegExp(
        '(?<![a-z0-9])${RegExp.escape(item.alias)}(?![a-z0-9])',
      );
      for (final m in pattern.allMatches(normalizedQuery)) {
        final overlaps = claimedSpans.any(
          (s) => m.start < s.$2 && m.end > s.$1,
        );
        if (!overlaps) {
          claimedSpans.add((m.start, m.end));
          hits.add((m.start, item.crop));
          seenIds.add(item.crop.id);
          break;
        }
      }
    }

    hits.sort((a, b) => a.$1.compareTo(b.$1));
    return hits.map((h) => h.$2).toList();
  }

  AgriCrop? _findCropByQuery(String normalizedQuery, List<AgriCrop> crops) {
    if (normalizedQuery.isEmpty) return null;
    final matches = _findCropsInQuery(normalizedQuery, crops);
    if (matches.isNotEmpty) return matches.first;

    final tokenCount = normalizedQuery.trim().split(RegExp(r'\s+')).length;
    if (tokenCount <= 2 && normalizedQuery.length >= 4) {
      for (final crop in crops) {
        final nameNorm = normalizeVietnamese(crop.nameVi);
        if (nameNorm.contains(normalizedQuery)) {
          return crop;
        }
      }
    }
    return null;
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
    final isActionOrShort = _matchesAny(q, [
          'chuyen',
          'doi',
          'chon',
          'sang',
          'bat',
          'xem',
          'khoi',
        ]) ||
        q.split(RegExp(r'\s+')).length <= 3;
    if (!isActionOrShort) return null;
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
