import 'dart:convert';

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
import 'nutrition_deviation_engine.dart';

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
    this.providerLabel = 'Trợ lý Nội bộ (0đ)',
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
  static const String localProviderLabel = 'Trợ lý Nội bộ (0đ)';
  static const int _maxHistoryTurns = 6;
  static const int _maxHistoryTextChars = 320;

  static const String _directGeminiApiKey =
      String.fromEnvironment('GEMINI_API_KEY');
  static const String _directGeminiModel = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-4-hydrogen',
  );
  static const String _directGeminiFallbackModel = String.fromEnvironment(
    'GEMINI_FALLBACK_MODEL',
    defaultValue: 'gemini-3.5-flash-lite',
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
    DirectHttpJsonRequester? directHttpRequester,
    @visibleForTesting String? directApiKeyOverride,
    @visibleForTesting String? directPrimaryModelOverride,
    @visibleForTesting String? directFallbackModelOverride,
    @visibleForTesting DateTime Function()? clock,
  })  : _nutritionUseCase = nutritionUseCase,
        _apiClient = apiClient,
        _aiChatInvoker = aiChatInvoker,
        _deviationEngine = deviationEngine,
        _directHttpRequester = directHttpRequester,
        _directApiKeyOverride = directApiKeyOverride,
        _directPrimaryModelOverride = directPrimaryModelOverride,
        _directFallbackModelOverride = directFallbackModelOverride,
        _clock = clock;

  String get _effectiveDirectGeminiApiKey =>
      (_directApiKeyOverride ?? _directGeminiApiKey).trim();

  String get _effectiveDirectPrimaryModel {
    final model = (_directPrimaryModelOverride ?? _directGeminiModel).trim();
    return model.isNotEmpty ? model : 'gemini-4-hydrogen';
  }

  String get _effectiveDirectFallbackModel {
    final model =
        (_directFallbackModelOverride ?? _directGeminiFallbackModel).trim();
    return model.isNotEmpty ? model : 'gemini-3.5-flash-lite';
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
            '📊 Nhu cầu dinh dưỡng ước tính cho ${plot.name} (${report.totalPlants} cây):')
        ..writeln(
            '• Đạm (N): ${report.totalNGrams.toStringAsFixed(0)} g | Lân (P₂O₅): ${report.totalPGrams.toStringAsFixed(0)} g | Kali (K₂O): ${report.totalKGrams.toStringAsFixed(0)} g')
        ..writeln(
            '• Hữu cơ cải tạo đất: ${(report.totalOrganicGrams / 1000).toStringAsFixed(1)} kg');
      if (report.fertilizerRecommendations.isNotEmpty) {
        buf.writeln('\n🌿 Top phân bón gợi ý tại Việt Nam:');
        for (final rec in report.fertilizerRecommendations) {
          final kg = (rec.recommendedGrams / 1000).toStringAsFixed(2);
          buf.writeln(
              '• ${rec.fertilizer.name} (${rec.fertilizer.npkLabel}): khoảng $kg kg — ${rec.reason}');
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
        return '🌙 Đang ở Khối 4 (${report.timeBlock.timeRange}): Hệ thống đưa trọng số phạt (w_low, w_high) về (0, 0), ngắt hoàn toàn các van 107–110 và xả sạch đường ống để tránh ngập úng rễ và nấm bệnh ban đêm.';
      }
      final modeText = opt.isMultiBarycenterActive
          ? 'Đa tâm động Wasserstein (${opt.clusters.length} cụm cuốn chiếu & bơm bù vi phân)'
          : 'Đơn tâm toàn cục (1 lần pha duy nhất)';
      final clusterLines = opt.clusters
          .map((c) =>
              '• Cụm ${c.clusterId}: pH ${c.phStar.toStringAsFixed(2)}, EC ${c.ecStar.toStringAsFixed(2)} mS/cm (${c.beds.length} luống)')
          .join('\n');
      return '💧 Phối trộn tối ưu (${report.timeBlock.name} — ${report.timeBlock.timeRange}):\n'
          '• Chế độ: $modeText\n'
          '• Hàng rào bảo vệ rễ: w_high = ${opt.effectiveWHigh.toStringAsFixed(1)} >> w_low = ${opt.effectiveWLow.toStringAsFixed(1)} (kịch bản: ${report.climate.scenario.label})\n'
          '$clusterLines\n'
          '• Tiết kiệm ước tính: ${opt.costSavings.savedCleanWaterLiters.toStringAsFixed(0)} L nước & ${opt.costSavings.savedElectricityWh.toStringAsFixed(0)} Wh điện.';
    }

    // 3. Câu hỏi về thời tiết / mưa / nắng / phun thuốc
    if (q.contains('thoi tiet') ||
        q.contains('mua') ||
        q.contains('nang') ||
        q.contains('phun') ||
        q.contains('gio')) {
      return '🌦️ Thời tiết thực địa tại ${weather.locationName}:\n'
          '• Nhiệt độ: ${weather.temperatureC.toStringAsFixed(1)}°C | Ẩm độ: ${weather.humidityPct}% | Gió: ${weather.windSpeedKmh.toStringAsFixed(1)} km/h | Xác suất mưa: ${weather.rainProbabilityPct}% (${weather.conditionVi})\n'
          '• Cửa sổ phun tưới: ${weather.sprayStatus} — ${weather.sprayAdvice}\n'
          '• Cảnh báo nấm bệnh (${weather.fungalRiskLevel}): ${weather.fungalAlert}';
    }

    // 4. Câu hỏi về xen canh / luân canh / trồng chung / tương thích
    if (q.contains('xen canh') ||
        q.contains('luan canh') ||
        q.contains('trong chung') ||
        q.contains('tuong thich') ||
        q.contains('xung dot')) {
      if (report.compatibilityAlerts.isEmpty) {
        return '🌱 Mảnh vườn ${plot.name} hiện chưa phát hiện xung đột xen canh hoặc luân canh nào. Bạn nên duy trì luân canh với cây họ Đậu sau mỗi vụ cây ăn quả để phục hồi đạm tự nhiên cho đất.';
      }
      final lines = report.compatibilityAlerts
          .map((a) => '${a.severity == 'warning' ? '⚠️' : '✅'} ${a.title}: ${a.detail}')
          .join('\n');
      return '🔄 Đánh giá Xen canh & Luân canh (${plot.cultivationMode.labelVi}):\n$lines';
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
            relatedDiseases.add('• ${d.nameVi} (${d.agentType}): ${d.shortSymptom}');
          }
        }
      }
      final diseaseText = relatedDiseases.isNotEmpty
          ? relatedDiseases.take(4).join('\n')
          : '• Hiện chưa có cảnh báo dịch hại đặc thù; duy trì kiểm tra mặt dưới lá vào sáng sớm.';
      return '🛡️ Phòng trừ sâu bệnh cho ${plot.name} (Nguy cơ nấm: ${weather.fungalRiskLevel}):\n'
          '$diseaseText\n'
          '👉 Khuyến nghị: ${weather.fungalAlert}';
    }

    // Mặc định: Tóm tắt toàn cảnh mảnh vườn
    return '🤖 Tóm tắt nhanh cho ${plot.name} (${plot.areaM2.toStringAsFixed(0)} m², ${report.totalPlants} cây, ${plot.cultivationMode.labelVi}):\n'
        '• Dinh dưỡng tối ưu: ${report.summaryHeadline}\n'
        '• Tổng NPK ước tính: N ${report.totalNGrams.toStringAsFixed(0)}g · P ${report.totalPGrams.toStringAsFixed(0)}g · K ${report.totalKGrams.toStringAsFixed(0)}g\n'
        '• Thời tiết: ${weather.temperatureC.toStringAsFixed(1)}°C, ẩm ${weather.humidityPct}%, phun tưới ${weather.sprayStatus}.\n'
        'Bạn có thể hỏi sâu hơn về: liều lượng phân bón, pH & EC theo khối giờ, xen canh/luân canh, thời tiết phun thuốc, hoặc phòng sâu bệnh.';
  }

  /// Xử lý tin nhắn người dùng theo kiến trúc **Hybrid Local-First (3 Tầng, tối ưu quota 0đ)**:
  /// 1. Chuẩn hóa lỗi giọng nói tiếng Việt (`VoiceAssistantHelper.normalizeVietnameseSpeech`)
  ///    và phát hiện sự cố lệch dinh dưỡng bằng [NutritionDeviationEngine].
  /// 2. **Tầng 1 (Local-First — 0 gọi Gemini API):** Lệnh đơn ý định rõ ràng (tick checklist,
  ///    hỏi việc hôm nay, mở màn hình, thêm cây đơn giản, đổi chế độ/khối giờ, xác nhận xóa)
  ///    được thực thi cục bộ tức thì với `providerLabel: 'Trợ lý Nội bộ (0đ)'`.
  /// 3. **Tầng 2 (Gemini AI qua Backend/Direct):** Sự cố lệch dinh dưỡng (kèm số liệu đã tính
  ///    trước `appContext['nutritionDeviation']`), lệnh đa ý định hoặc câu hỏi tư vấn mở;
  ///    hỗ trợ đầy đủ 9 function tools bao gồm `log_nutrition_deviation`.
  /// 4. **Tầng 3 (Offline Fallback — 0đ):** Khi Gemini lỗi hoặc `requiresLocalFallback`, tự động
  ///    chạy phác đồ phục hồi định lượng của [NutritionDeviationEngine] (có ghi chú + Hoàn tác)
  ///    hoặc bộ trả lời nội bộ.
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

    // TẦNG 1: Hybrid Local-First — thực thi ngay cục bộ (0 Gemini API calls) cho lệnh đơn ý định rõ ràng
    if (deviation == null &&
        _isClearSingleIntentLocalCommand(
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

    // 3B. Thử chạy lệnh nội bộ (nếu câu đa ý định/phức tạp bị rơi về ngoại tuyến)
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

    // 3C. Fallback về hỏi đáp nông học chuyên sâu nội bộ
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
  /// hay cần đẩy lên Gemini AI (lệch dinh dưỡng, đa ý định, hoặc câu hỏi tư vấn mở).
  bool _isClearSingleIntentLocalCommand({
    required String q,
    required String effectiveMessage,
    required AgriLibraryController library,
    required void Function(int blockIndex)? onChangeTimeBlock,
  }) {
    if (q.isEmpty || effectiveMessage.length > 96) return false;

    final hasDelete = _isDeleteCommand(q);
    final hasAddCrop = _detectSimpleAddCrop(q, library) != null;
    final hasModeSwitch = _detectCultivationModeSwitch(q) != null;
    final hasTimeBlock =
        onChangeTimeBlock != null && _detectTimeBlockSwitch(q) != null;
    final hasCareUpdate = _detectCareTaskUpdates(q).isNotEmpty;
    final hasChecklistQuery = _isDailyChecklistQuery(q);
    final hasNav = _detectNavigationIntent(q, effectiveMessage, library) != null;

    final matchedCount = (hasDelete ? 1 : 0) +
        (hasAddCrop ? 1 : 0) +
        (hasModeSwitch ? 1 : 0) +
        (hasTimeBlock ? 1 : 0) +
        (hasCareUpdate ? 1 : 0) +
        (hasChecklistQuery ? 1 : 0) +
        (hasNav ? 1 : 0);

    // 0 lệnh khớp (câu hỏi mở / đổi ruộng / xen canh) hoặc >= 2 lệnh (đa ý định) -> gửi Gemini
    if (matchedCount != 1) return false;

    // Câu hỏi tư vấn mở đi kèm từ khóa lệnh (ngoại trừ câu hỏi checklist hôm nay) -> gửi Gemini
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

  (int, AgriCrop)? _detectSimpleAddCrop(
    String q,
    AgriLibraryController library,
  ) {
    // Lệnh xen canh vào luống cụ thể để Gemini gọi `add_intercrop_to_bed`
    if (_matchesAny(q, ['xen canh', 'trong xen', 'xen vao'])) {
      return null;
    }
    final addMatch = RegExp(
      r'(?:them|trong them|bo sung)\s+(\d+)\s*(?:cay|goc|bui|hat)?\s*(.+)',
    ).firstMatch(q);
    if (addMatch == null) return null;
    final count = int.tryParse(addMatch.group(1) ?? '') ?? 0;
    final cropQuery = (addMatch.group(2) ?? '').trim();
    final matchedCrop = _findCropByQuery(cropQuery, library.crops);
    if (count > 0 && matchedCrop != null) {
      return (count, matchedCrop);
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
        final bedTitle = targetBed.bedName.trim().isNotEmpty
            ? targetBed.bedName.trim()
            : '${targetBed.emoji} ${targetBed.cropNameVi}';
        return AiAgentResponse(
          replyText:
              '⚠️ Bạn yêu cầu xóa luống $bedTitle (${targetBed.totalPlantsInBed} cây) khỏi ${plot.name}. Vui lòng bấm xác nhận bên dưới để thực hiện an toàn.',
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
            '⚠️ Thao tác xóa mảnh vườn ${plot.name} sẽ xóa toàn bộ luống cây và nhật ký chăm sóc của vườn này. Vui lòng bấm xác nhận bên dưới nếu bạn chắc chắn.',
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

    // 2. Thêm cây / thêm luống ("thêm 20 cây cà chua", "them 15 cay xa lach")
    final simpleAdd = _detectSimpleAddCrop(q, library);
    if (simpleAdd != null) {
      final count = simpleAdd.$1;
      final matchedCrop = simpleAdd.$2;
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
              '✅ Đã cộng thêm $count cây ${matchedCrop.nameVi} (${matchedCrop.emoji}) vào luống hiện có trên ${plot.name} (tổng luống: ${updatedBed.totalPlantsInBed} cây).',
          executedActions: [action],
          providerLabel: localProviderLabel,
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
              '✅ Đã tạo luống mới với $count cây ${matchedCrop.nameVi} (${matchedCrop.emoji}, ước tính ${suggestedArea.toStringAsFixed(1)} m²) trong ${plot.name}.',
          executedActions: [action],
          providerLabel: localProviderLabel,
        );
      }
    }

    // 3. Chuyển chế độ canh tác (Đơn canh / Xen canh / Luân canh)
    final targetMode = _detectCultivationModeSwitch(q);
    if (targetMode != null) {
      final previousMode = plot.cultivationMode;
      await farmController.setCultivationMode(targetMode);
      final action = AiExecutedAction(
        actionId:
            'mode_${targetMode.code}_${DateTime.now().millisecondsSinceEpoch}',
        label: 'Chuyển sang ${targetMode.labelVi}',
        undo: () => farmController.setCultivationMode(previousMode),
      );
      return AiAgentResponse(
        replyText:
            '🔄 Đã chuyển chế độ canh tác của ${plot.name} sang ${targetMode.labelVi} (${targetMode.descriptionVi}).',
        executedActions: [action],
        providerLabel: localProviderLabel,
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
            '⏱️ Đã chuyển sang ${blockConfig.name} (${blockConfig.timeRange}) để tính toán lại độ đo dinh dưỡng tối ưu cho ${plot.name}.',
        executedActions: [action],
        providerLabel: localProviderLabel,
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
            label: '${nextDone ? 'Đã xong' : 'Bỏ tích'} ${task.shortLabelVi}',
            undo: () => farmController.setCareTaskDone(task, prevDone),
          ),
        );
        updatedDescriptions.add(
          '${nextDone ? '✅' : '↩️'} ${task.labelVi}: ${nextDone ? 'Đã hoàn thành' : 'Chưa làm'}',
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
            '📝 Đã cập nhật nhật ký chăm sóc hôm nay cho ${activePlotNow.name}:')
        ..writeln(updatedDescriptions.join('\n'));

      if (remaining.isEmpty) {
        buf.writeln(
            '\n🎉 Tuyệt vời! Bạn đã hoàn thành đủ 4/4 hạng mục chăm sóc hôm nay.');
      } else {
        buf.writeln(
            '\n📋 Còn ${remaining.length} việc chưa làm hôm nay: ${remaining.map((t) => t.shortLabelVi).join(', ')}.');
        buf.writeln(
            '👉 Gợi ý tiếp theo: ${_adviceForCareTask(remaining.first, freshReport, weather)}');
      }

      return AiAgentResponse(
        replyText: buf.toString().trim(),
        executedActions: executed,
        providerLabel: localProviderLabel,
      );
    }

    // 6. Hỏi việc hôm nay cần làm gì / chưa làm gì
    if (_isDailyChecklistQuery(q)) {
      final log = farmController.todayCareLog;
      final remaining = log.remainingTasks;
      final buf = StringBuffer()
        ..writeln(
            '📋 Tiến độ chăm sóc hôm nay (${log.completedCount}/4 việc) — ${plot.name}:');
      for (final task in CareTaskType.values) {
        final done = log.isDone(task);
        buf.writeln(
            '${done ? '✅' : '⬜'} ${task.labelVi}${done ? ' (Đã xong)' : ''}');
      }
      if (remaining.isEmpty) {
        buf.writeln(
            '\n🎉 Mảnh vườn đã hoàn tất toàn bộ hạng mục hôm nay! Bạn chỉ cần theo dõi thời tiết (${weather.temperatureC.toStringAsFixed(1)}°C, ẩm ${weather.humidityPct}%).');
      } else {
        buf.writeln('\n💡 Giải pháp gợi ý cho các việc còn lại:');
        for (final task in remaining) {
          buf.writeln(
              '• ${task.shortLabelVi}: ${_adviceForCareTask(task, report, weather)}');
        }
      }
      return AiAgentResponse(
        replyText: buf.toString().trim(),
        providerLabel: localProviderLabel,
      );
    }

    // 6.5. Điều hướng màn hình ("mở bản đồ", "tính kinh tế", "tính liều lượng"...)
    final navIntent = _detectNavigationIntent(q, effectiveMessage, library);
    if (navIntent != null) {
      final screenId = navIntent.$1;
      final screenQuery = navIntent.$2;
      final screenLabel = availableAppScreens[screenId] ?? screenId;
      onNavigateScreen?.call(screenId, query: screenQuery);
      final action = AiExecutedAction(
        actionId: 'nav_${screenId}_${DateTime.now().millisecondsSinceEpoch}',
        label: 'Đã mở $screenLabel',
        actionButtonLabel: 'Mở lại',
        isNavigation: true,
        undo: () async => onNavigateScreen?.call(screenId, query: screenQuery),
      );
      return AiAgentResponse(
        replyText:
            '🧭 Đang mở $screenLabel cho bạn ngay bây giờ. Bạn có thể bấm Mở lại bên dưới bất cứ lúc nào.',
        executedActions: [action],
        providerLabel: localProviderLabel,
        navigatedScreenLabel: screenLabel,
      );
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
        'Bạn là Trợ lý AI Nông học chuyên sâu về Quản lý Độ lệch Chu trình Dinh dưỡng của ứng dụng Mầm Xanh. '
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
        'description': 'Thêm số lượng cây vào luống hiện có hoặc tạo luống mới trên mảnh vườn đang chọn.',
        'parameters': {
          'type': 'OBJECT',
          'properties': {
            'crop_name_or_id': {'type': 'STRING'},
            'plant_count': {'type': 'INTEGER'},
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
        'description': 'Mở một màn hình hoặc công cụ cụ thể trong ứng dụng Mầm Xanh.',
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
                );
                await farmController.updateBedInActivePlot(updated);
                executedActions.add(
                  AiExecutedAction(
                    actionId: 'gemini_add_plants_${nowMs}_$seq',
                    label: 'Đã thêm $count cây ${matchedCrop.nameVi}',
                    undo: () => farmController.updateBedInActivePlot(prevBed),
                  ),
                );
              } else {
                final bedId = 'bed_ai_${nowMs}_$seq';
                final suggestedArea = FarmPlotBed.suggestAreaM2(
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
                  bedAreaM2: suggestedArea,
                  plantCount: count,
                  notes: 'Tạo tự động bởi Gemini AI',
                );
                await farmController.addBedToActivePlot(newBed);
                executedActions.add(
                  AiExecutedAction(
                    actionId: 'gemini_add_bed_${nowMs}_$seq',
                    label: 'Đã tạo luống $count cây ${matchedCrop.nameVi}',
                    undo: () => farmController.removeBedFromActivePlot(bedId),
                  ),
                );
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
    if (replyText.isEmpty) {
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
            '⚠️ ${pendingConfirmation.title}: ${pendingConfirmation.detail} Vui lòng bấm xác nhận bên dưới.';
      } else if (executedActions.isNotEmpty) {
        final summary = executedActions.map((a) => '• ${a.label}').join('\n');
        replyText = '✅ Tôi đã thực hiện yêu cầu của bạn:\n$summary';
      } else {
        replyText =
            'Tôi đã nhận được yêu cầu của bạn. Bạn có thể hỏi thêm về chăm sóc vườn, dinh dưỡng NPK hoặc mở nhanh các công cụ trong Mầm Xanh.';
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

    if (_matchesAny(q, [
      'mo ban do',
      'ban do do ruong',
      'ban do ve tinh',
      'do dien tich',
      'khoanh vung',
    ])) {
      return ('map_picker', null);
    }
    if (_matchesAny(q, [
      'tinh kinh te',
      'cong cu kinh te',
      'mo kinh te',
      'tinh loi nhuan',
      'gia hoa von',
      'ngan sach toi da',
    ])) {
      return ('economics_calc', null);
    }
    if (_matchesAny(q, [
      'tinh lieu luong',
      'lieu luong binh phun',
      'pha binh phun',
      'tinh binh phun',
      'mo binh phun',
    ])) {
      return ('dosage_calc', null);
    }
    if (_matchesAny(q, [
      'quy doi phan',
      'thay the phan',
      'doi phan bon',
      'doi phan o nha',
      'phan san co',
      'phan o nha',
      'phan co san',
      'tinh thay the phan',
    ])) {
      return ('fertilizer_sub', null);
    }
    if (_matchesAny(q, [
      'kiem tra tuong ky',
      'tuong ky',
      'ket tua',
      'pha chung',
      'tron chung',
      'tach bon a',
      'bon a bon b',
      'kiem tra pha phan',
      'pha canxi',
    ])) {
      return ('tank_mix', null);
    }
    if (_matchesAny(q, [
      'lich bon phan',
      'lich bon co gian',
      'xem lich bon',
      'mo lich bon',
      'lich dinh duong',
      'lich bon 14 ngay',
      'lich bon',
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
    if (_matchesAny(q, [
      'chan doan benh',
      'chan doan trieu chung',
      'kiem tra trieu chung',
      'kham benh cay',
      'mo chan doan',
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
