import 'dart:math' as math;

import '../../core/utils/vietnamese_text.dart';
import '../../data/models/agri_models.dart';
import '../../data/models/farm_plot_models.dart';
import '../../presentation/state/agri_library_controller.dart';
import '../../presentation/state/farm_plot_controller.dart';
import '../entities/time_block_config.dart';
import 'agri_ai_agent_service.dart';

/// Các nhóm sự cố lệch kịch bản dinh dưỡng được hỗ trợ bởi hệ thống Mầm Xanh.
/// Khớp chính xác enum `deviation_type` của function tool `log_nutrition_deviation`.
enum NutritionDeviationType {
  overdose('overdose', 'Bón quá liều / Sốc phân'),
  underdose('underdose', 'Bón thiếu / Rửa trôi phân'),
  missedSchedule('missed_schedule', 'Quên lịch / Trễ lịch bón'),
  wrongTiming('wrong_timing', 'Bón sai khung giờ sinh học'),
  phEcImbalance('ph_ec_imbalance', 'Lệch ngưỡng pH / EC');

  final String code;
  final String labelVi;

  const NutritionDeviationType(this.code, this.labelVi);

  static NutritionDeviationType? fromCode(String code) {
    for (final item in values) {
      if (item.code == code) return item;
    }
    return null;
  }
}

/// Mức độ nghiêm trọng của sự cố dinh dưỡng.
/// Khớp chính xác enum `severity` của function tool `log_nutrition_deviation`.
enum NutritionDeviationSeverity {
  low('low', 'Nhẹ'),
  moderate('moderate', 'Trung bình'),
  high('high', 'Cao'),
  critical('critical', 'Khẩn cấp');

  final String code;
  final String labelVi;

  const NutritionDeviationSeverity(this.code, this.labelVi);

  static NutritionDeviationSeverity fromCode(String code) {
    for (final item in values) {
      if (item.code == code) return item;
    }
    return NutritionDeviationSeverity.moderate;
  }
}

/// Thông tin loại phân bón & tỷ lệ N-P-K đã phân tích từ tin nhắn nông dân.
class ParsedFertilizerSpec {
  final String label;
  final double nPct;
  final double pPct;
  final double kPct;
  final bool isDefaultFormula;
  final MarketFertilizer? matchedMarketFertilizer;

  const ParsedFertilizerSpec({
    required this.label,
    required this.nPct,
    required this.pPct,
    required this.kPct,
    this.isDefaultFormula = false,
    this.matchedMarketFertilizer,
  });

  String get npkRatioText {
    String fmt(double v) =>
        v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
    return '${fmt(nPct)}-${fmt(pPct)}-${fmt(kPct)}';
  }
}

/// Kết quả phân tích định lượng (pure deterministic) cho một sự cố lệch dinh dưỡng.
class NutritionDeviationAnalysis {
  final NutritionDeviationType type;
  final NutritionDeviationSeverity severity;
  final String plotName;
  final String targetBedName;
  final String? targetBedId;

  final ParsedFertilizerSpec? fertilizerSpec;
  final double? appliedProductGrams;
  final bool quantityInterpretedAsExcess;
  final double? appliedNGrams;
  final double? appliedPGrams;
  final double? appliedKGrams;

  /// Định mức N/P/K cả giai đoạn (từ `AiFarmReport`, hoặc theo luống nếu có chỉ định luống).
  final double targetStageNGrams;
  final double targetStagePGrams;
  final double targetStageKGrams;

  /// Định mức N/P/K quy đổi cho 1 ngày / 1 kỳ tưới chuẩn (~1/14 giai đoạn).
  final double targetDailyNGrams;
  final double targetDailyPGrams;
  final double targetDailyKGrams;

  /// `% vượt định mức` (dành cho `overdose`, so với định mức kỳ bón chuẩn).
  final double? overdosePct;

  /// `% vượt định mức cả giai đoạn` nếu lượng bón vượt luôn tổng nhu cầu cả đợt.
  final double? stageOverdosePct;

  /// Nguyên tố vượt định mức mạnh nhất (vd: 'P2O5', 'N', 'K2O').
  final String? peakExcessElement;
  final double? peakElementOverdosePct;
  final double? equivalentDaysOfDose;

  /// Dành cho `underdose` / mưa rửa trôi.
  final bool isRainWashout;
  final double? deficitPct;
  final double? deficitNGrams;
  final double? deficitPGrams;
  final double? deficitKGrams;

  /// Dành cho `missed_schedule`.
  final int? missedDays;

  /// Dành cho `wrong_timing`: `'midday_block2'` | `'night_block4'` | `'rainy_window'`.
  final String? wrongTimingWindow;

  /// Dành cho `ph_ec_imbalance`.
  final double? measuredPh;
  final double? measuredEc;
  final double? deltaPh;
  final double? deltaEc;

  /// Tham số mục tiêu Optimal Transport của mảnh vườn.
  final double targetPhStar;
  final double targetEcStar;
  final bool isNightShutdown;
  final bool hasHighSensitivityCrops;

  /// Khuyến nghị hành động & ghi nhật ký.
  final int recommendedPauseDays;
  final bool recommendPhEcCheck;
  final bool noDoubleDosingRule;
  final String incidentSummary;
  final List<String> recoverySteps;
  final List<String> safetyWarnings;

  const NutritionDeviationAnalysis({
    required this.type,
    required this.severity,
    required this.plotName,
    this.targetBedName = '',
    this.targetBedId,
    this.fertilizerSpec,
    this.appliedProductGrams,
    this.quantityInterpretedAsExcess = false,
    this.appliedNGrams,
    this.appliedPGrams,
    this.appliedKGrams,
    required this.targetStageNGrams,
    required this.targetStagePGrams,
    required this.targetStageKGrams,
    required this.targetDailyNGrams,
    required this.targetDailyPGrams,
    required this.targetDailyKGrams,
    this.overdosePct,
    this.stageOverdosePct,
    this.peakExcessElement,
    this.peakElementOverdosePct,
    this.equivalentDaysOfDose,
    this.isRainWashout = false,
    this.deficitPct,
    this.deficitNGrams,
    this.deficitPGrams,
    this.deficitKGrams,
    this.missedDays,
    this.wrongTimingWindow,
    this.measuredPh,
    this.measuredEc,
    this.deltaPh,
    this.deltaEc,
    required this.targetPhStar,
    required this.targetEcStar,
    required this.isNightShutdown,
    required this.hasHighSensitivityCrops,
    required this.recommendedPauseDays,
    required this.recommendPhEcCheck,
    required this.noDoubleDosingRule,
    required this.incidentSummary,
    required this.recoverySteps,
    required this.safetyWarnings,
  });

  double get targetStageTotalNpk =>
      targetStageNGrams + targetStagePGrams + targetStageKGrams;

  double get targetDailyTotalNpk =>
      targetDailyNGrams + targetDailyPGrams + targetDailyKGrams;

  double? get appliedTotalNpk =>
      appliedNGrams != null && appliedPGrams != null && appliedKGrams != null
          ? appliedNGrams! + appliedPGrams! + appliedKGrams!
          : null;

  /// Đóng gói số liệu đã tính toán chính xác thành JSON gọn nhẹ cho `appContext['nutritionDeviation']`
  /// để Gemini không phải tự nhẩm toán và tiết kiệm tối đa token quota.
  Map<String, dynamic> toCompactContextMap() {
    final map = <String, dynamic>{
      'type': type.code,
      'typeVi': type.labelVi,
      'severity': severity.code,
      'targetBed': targetBedName.isNotEmpty ? targetBedName : 'toan_vuon',
      'targetPhStar': _round2(targetPhStar),
      'targetEcStar': _round2(targetEcStar),
      'recommendedPauseDays': recommendedPauseDays,
      'recommendPhEcCheck': recommendPhEcCheck,
      'summary': incidentSummary,
    };

    if (noDoubleDosingRule) {
      map['noDoubleDosingRule'] = true;
    }
    if (hasHighSensitivityCrops) {
      map['sensitiveRootAlert'] = true;
    }

    switch (type) {
      case NutritionDeviationType.overdose:
        if (fertilizerSpec != null) {
          map['fertilizer'] = fertilizerSpec!.label;
          map['npkRatio'] = fertilizerSpec!.npkRatioText;
        }
        if (appliedProductGrams != null) {
          map['appliedProductGrams'] = _round1(appliedProductGrams!);
        }
        if (appliedNGrams != null &&
            appliedPGrams != null &&
            appliedKGrams != null) {
          map['appliedNpkGrams'] = {
            'n': _round1(appliedNGrams!),
            'p': _round1(appliedPGrams!),
            'k': _round1(appliedKGrams!),
          };
        }
        map['targetStageNpkGrams'] = {
          'n': _round1(targetStageNGrams),
          'p': _round1(targetStagePGrams),
          'k': _round1(targetStageKGrams),
        };
        map['targetDailyNpkGrams'] = {
          'n': _round1(targetDailyNGrams),
          'p': _round1(targetDailyPGrams),
          'k': _round1(targetDailyKGrams),
        };
        if (overdosePct != null) {
          map['overdosePct'] = _round1(overdosePct!);
        }
        if (stageOverdosePct != null && stageOverdosePct! > 0) {
          map['stageOverdosePct'] = _round1(stageOverdosePct!);
        }
        if (peakExcessElement != null && peakElementOverdosePct != null) {
          map['peakElement'] = peakExcessElement;
          map['peakElementOverdosePct'] = _round1(peakElementOverdosePct!);
        }
        if (equivalentDaysOfDose != null) {
          map['equivalentDaysOfDose'] = _round1(equivalentDaysOfDose!);
        }
        break;

      case NutritionDeviationType.underdose:
        map['isRainWashout'] = isRainWashout;
        if (fertilizerSpec != null) {
          map['fertilizer'] = fertilizerSpec!.label;
          map['npkRatio'] = fertilizerSpec!.npkRatioText;
        }
        if (deficitPct != null) {
          map['deficitPct'] = _round1(deficitPct!);
        }
        if (deficitNGrams != null &&
            deficitPGrams != null &&
            deficitKGrams != null) {
          map['deficitNpkGrams'] = {
            'n': _round1(deficitNGrams!),
            'p': _round1(deficitPGrams!),
            'k': _round1(deficitKGrams!),
          };
        }
        map['safeSplitPlan'] = 'Chia 2 dot (50% + 50%), cach nhau 3-4 ngay';
        break;

      case NutritionDeviationType.missedSchedule:
        map['missedDays'] = missedDays ?? 3;
        map['targetDailyNpkGrams'] = {
          'n': _round1(targetDailyNGrams),
          'p': _round1(targetDailyPGrams),
          'k': _round1(targetDailyKGrams),
        };
        break;

      case NutritionDeviationType.wrongTiming:
        map['wrongWindow'] = wrongTimingWindow ?? 'midday_block2';
        break;

      case NutritionDeviationType.phEcImbalance:
        if (measuredPh != null) {
          map['measuredPh'] = _round2(measuredPh!);
          if (deltaPh != null) map['deltaPh'] = _round2(deltaPh!);
        }
        if (measuredEc != null) {
          map['measuredEc'] = _round2(measuredEc!);
          if (deltaEc != null) map['deltaEc'] = _round2(deltaEc!);
        }
        break;
    }

    map['recoverySteps'] = recoverySteps.take(4).toList();
    return map;
  }

  static double _round1(double v) => double.parse(v.toStringAsFixed(1));
  static double _round2(double v) => double.parse(v.toStringAsFixed(2));
}

/// Bộ máy phân tích & phục hồi sự cố lệch dinh dưỡng hoàn toàn thuần Dart (0đ, deterministic).
/// - Dùng chung cho cả Tier 2 (tiền xử lý số liệu chính xác gửi vào `appContext['nutritionDeviation']`)
///   và Tier 3 Offline Fallback (phác đồ phục hồi tiếng Việt + hành động ghi nhật ký có Hoàn tác).
class NutritionDeviationEngine {
  static const double _defaultStageDays = 14.0;

  const NutritionDeviationEngine();

  /// Phát hiện và tính toán chi tiết sự cố lệch dinh dưỡng từ tin nhắn người dùng.
  /// Trả về `null` nếu tin nhắn KHÔNG phải sự cố dinh dưỡng (lệnh đơn giản, hỏi đáp chung, hoặc sâu bệnh).
  NutritionDeviationAnalysis? analyze({
    required String message,
    required FarmPlot plot,
    required AiFarmReport report,
    required AgriLibraryController library,
    required WeatherAdvisory weather,
    required TimeBlockConfig timeBlock,
  }) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) return null;

    final q = normalizeVietnamese(trimmed);
    final opt = report.optimizationResult;
    final targetPhStar = opt.isNightShutdown
        ? (opt.euclideanMean.ph > 0 ? opt.euclideanMean.ph : 6.0)
        : opt.singleBarycenter.ph;
    final targetEcStar = opt.isNightShutdown
        ? (opt.euclideanMean.ec > 0 ? opt.euclideanMean.ec : 1.4)
        : opt.singleBarycenter.ec;

    final hasHighSensitivity = plot.beds.any((bed) {
      for (final entry in bed.allCrops) {
        final crop = library.findCropById(entry.cropId);
        if (crop != null && crop.sensitivityFactor >= 1.6) {
          return true;
        }
        if (entry.cropId == 'lettuce' || entry.cropId == 'strawberry') {
          return true;
        }
      }
      return false;
    });

    final matchedBed = _detectMentionedBed(q, plot.beds);
    final baseline = _computeScopeBaseline(
      plot: plot,
      report: report,
      targetBed: matchedBed,
    );

    // 1. Ưu tiên cao nhất: Bón quá liều / Sốc phân (`overdose`)
    if (_isOverdoseQuery(q)) {
      return _analyzeOverdose(
        q: q,
        plot: plot,
        targetBed: matchedBed,
        baseline: baseline,
        library: library,
        weather: weather,
        timeBlock: timeBlock,
        targetPhStar: targetPhStar,
        targetEcStar: targetEcStar,
        isNightShutdown: opt.isNightShutdown,
        hasHighSensitivity: hasHighSensitivity,
      );
    }

    // 2. Bón thiếu / Mưa lớn rửa trôi phân (`underdose`)
    if (_isUnderdoseOrWashoutQuery(q)) {
      return _analyzeUnderdose(
        q: q,
        plot: plot,
        targetBed: matchedBed,
        baseline: baseline,
        library: library,
        weather: weather,
        timeBlock: timeBlock,
        targetPhStar: targetPhStar,
        targetEcStar: targetEcStar,
        isNightShutdown: opt.isNightShutdown,
        hasHighSensitivity: hasHighSensitivity,
      );
    }

    // 3. Quên bón phân / Trễ lịch bón (`missed_schedule`)
    if (_isMissedScheduleQuery(q)) {
      return _analyzeMissedSchedule(
        q: q,
        plot: plot,
        targetBed: matchedBed,
        baseline: baseline,
        weather: weather,
        timeBlock: timeBlock,
        targetPhStar: targetPhStar,
        targetEcStar: targetEcStar,
        isNightShutdown: opt.isNightShutdown,
        hasHighSensitivity: hasHighSensitivity,
      );
    }

    // 4. Bón sai khung giờ sinh học (trưa nắng Khối 2 / ban đêm Khối 4) (`wrong_timing`)
    if (_isWrongTimingQuery(q)) {
      return _analyzeWrongTiming(
        q: q,
        plot: plot,
        targetBed: matchedBed,
        baseline: baseline,
        weather: weather,
        timeBlock: timeBlock,
        targetPhStar: targetPhStar,
        targetEcStar: targetEcStar,
        isNightShutdown: opt.isNightShutdown,
        hasHighSensitivity: hasHighSensitivity,
      );
    }

    // 5. Lệch ngưỡng pH / EC đo thực tế (`ph_ec_imbalance`)
    if (_isPhEcImbalanceQuery(q)) {
      return _analyzePhEcImbalance(
        q: q,
        plot: plot,
        targetBed: matchedBed,
        baseline: baseline,
        weather: weather,
        timeBlock: timeBlock,
        targetPhStar: targetPhStar,
        targetEcStar: targetEcStar,
        isNightShutdown: opt.isNightShutdown,
        hasHighSensitivity: hasHighSensitivity,
      );
    }

    return null;
  }

  /// Thực thi ghi nhật ký sự cố dinh dưỡng lên `bed.notes` & nhắc đo lại pH/EC kèm Hoàn tác đầy đủ.
  /// Dùng chung cho cả Tier 2 (tool `log_nutrition_deviation`) và Tier 3 Offline Fallback.
  static Future<AiExecutedAction?> applyDeviationIncident({
    required FarmPlot plot,
    required FarmPlotController farmController,
    required String deviationTypeCode,
    required String severityCode,
    required String summary,
    int pauseFertilizingDays = 0,
    String targetBedName = '',
    bool recommendPhEcCheck = true,
    String actionIdPrefix = 'deviation',
  }) async {
    final currentPlot = farmController.activePlot ?? plot;
    final devType = NutritionDeviationType.fromCode(deviationTypeCode);
    final devSev = NutritionDeviationSeverity.fromCode(severityCode);
    final safePause = pauseFertilizingDays.clamp(0, 30);

    final targetBed = _resolveBedForLogging(targetBedName, currentPlot.beds);
    final prevNotes = targetBed?.notes;
    final targetBedId = targetBed?.id;

    final now = DateTime.now();
    final dd = now.day.toString().padLeft(2, '0');
    final mm = now.month.toString().padLeft(2, '0');
    final typeLabel = devType?.labelVi ?? 'Sự cố dinh dưỡng';
    final pauseTag = safePause > 0 ? ' • Ngưng bón $safePause ngày' : '';
    final cleanSummary = summary.trim().isNotEmpty
        ? summary.trim()
        : 'Theo dõi rễ & cân bằng lại pH/EC.';
    final alertTag =
        '[$dd/$mm • $typeLabel (${devSev.labelVi})$pauseTag] $cleanSummary';

    if (targetBed != null) {
      final existingNotes = targetBed.notes.trim();
      final nextNotes =
          existingNotes.isNotEmpty ? '$alertTag\n$existingNotes' : alertTag;
      await farmController.updateBedInActivePlot(
        targetBed.copyWith(notes: nextNotes),
      );
    }

    bool didResetPhEc = false;
    if (recommendPhEcCheck &&
        farmController.isCareTaskDoneToday(CareTaskType.phEcCheck)) {
      await farmController.setCareTaskDone(CareTaskType.phEcCheck, false);
      didResetPhEc = true;
    }

    if (targetBed == null && !didResetPhEc) {
      return null;
    }

    final bedSuffix = targetBed != null
        ? ' (${targetBed.bedName.trim().isNotEmpty ? targetBed.bedName.trim() : targetBed.cropNameVi})'
        : '';
    final phEcSuffix = didResetPhEc ? ' • Nhắc đo lại pH/EC' : '';
    final pauseLabel = safePause > 0 ? ' · Ngưng $safePause ngày' : '';

    return AiExecutedAction(
      actionId:
          '${actionIdPrefix}_${deviationTypeCode}_${now.millisecondsSinceEpoch}',
      label: 'Ghi nhận $typeLabel$bedSuffix$pauseLabel$phEcSuffix',
      undo: () async {
        if (targetBedId != null && prevNotes != null) {
          final latestPlot = farmController.activePlot;
          FarmPlotBed? latestBed;
          if (latestPlot != null) {
            for (final b in latestPlot.beds) {
              if (b.id == targetBedId) {
                latestBed = b;
                break;
              }
            }
          }
          if (latestBed != null) {
            await farmController.updateBedInActivePlot(
              latestBed.copyWith(notes: prevNotes),
            );
          }
        }
        if (didResetPhEc) {
          await farmController.setCareTaskDone(CareTaskType.phEcCheck, true);
        }
      },
    );
  }

  /// **Tier 3 Offline Fallback (0đ)**: tạo phản hồi phục hồi tiếng Việt giàu số liệu định lượng
  /// kèm hành động ghi nhật ký sự cố & nhắc đo lại pH/EC có Hoàn tác khi Gemini/backend không khả dụng.
  Future<AiAgentResponse> buildOfflineRecoveryResponse({
    required NutritionDeviationAnalysis analysis,
    required FarmPlot plot,
    required FarmPlotController farmController,
    required WeatherAdvisory weather,
    required TimeBlockConfig timeBlock,
  }) async {
    final action = await applyDeviationIncident(
      plot: plot,
      farmController: farmController,
      deviationTypeCode: analysis.type.code,
      severityCode: analysis.severity.code,
      summary: analysis.incidentSummary,
      pauseFertilizingDays: analysis.recommendedPauseDays,
      targetBedName: analysis.targetBedName,
      recommendPhEcCheck: analysis.recommendPhEcCheck,
      actionIdPrefix: 'offline_deviation',
    );

    final replyText = formatRecoveryGuide(
      analysis: analysis,
      plot: plot,
      weather: weather,
      timeBlock: timeBlock,
    );

    return AiAgentResponse(
      replyText: replyText,
      executedActions: action != null ? [action] : const [],
      providerLabel: AgriAiAgentService.localProviderLabel,
    );
  }

  /// Tạo văn bản hướng dẫn phục hồi tiếng Việt giàu số liệu từ kết quả [NutritionDeviationAnalysis].
  /// Dùng cho cả Tier 3 Offline Fallback và trường hợp Gemini trả về `functionCall` kèm `replyText` rỗng.
  String formatRecoveryGuide({
    required NutritionDeviationAnalysis analysis,
    required FarmPlot plot,
    required WeatherAdvisory weather,
    required TimeBlockConfig timeBlock,
    String? geminiSummary,
    String? severityCodeOverride,
    int? pauseDaysOverride,
    String? targetBedNameOverride,
  }) {
    final effectiveSeverity = severityCodeOverride != null &&
            severityCodeOverride.trim().isNotEmpty
        ? NutritionDeviationSeverity.fromCode(severityCodeOverride.trim())
        : analysis.severity;
    final effectivePauseDays = pauseDaysOverride ?? analysis.recommendedPauseDays;
    final effectiveBedName = targetBedNameOverride != null &&
            targetBedNameOverride.trim().isNotEmpty
        ? targetBedNameOverride.trim()
        : analysis.targetBedName;

    final scopeLabel = effectiveBedName.isNotEmpty
        ? '$effectiveBedName (${plot.name})'
        : plot.name;
    final sevTag = switch (effectiveSeverity) {
      NutritionDeviationSeverity.critical => '[KHẨN CẤP]',
      NutritionDeviationSeverity.high => '[CẢNH BÁO CAO]',
      NutritionDeviationSeverity.moderate => '[CẢNH BÁO]',
      NutritionDeviationSeverity.low => '[THEO DÕI]',
    };

    final buf = StringBuffer()
      ..writeln(
          '$sevTag Phác đồ xử lý ${analysis.type.labelVi} — $scopeLabel')
      ..writeln(
          '- Mức độ: ${effectiveSeverity.labelVi} (${effectiveSeverity.code.toUpperCase()}) | Ngưỡng mục tiêu vườn: pH ${analysis.targetPhStar.toStringAsFixed(2)}, EC ${analysis.targetEcStar.toStringAsFixed(2)} mS/cm')
      ..writeln(
          '- Bối cảnh thực địa: ${timeBlock.name} (${timeBlock.timeRange}) · ${weather.temperatureC.toStringAsFixed(1)}°C, ẩm ${weather.humidityPct}%, mưa ${weather.rainProbabilityPct}%');

    if (geminiSummary != null && geminiSummary.trim().isNotEmpty) {
      buf.writeln('- Ghi nhận AI: ${geminiSummary.trim()}');
    }

    switch (analysis.type) {
      case NutritionDeviationType.overdose:
        buf.writeln('\n[NHU CẦU NPK] Định lượng thực tế đã bón vs Định mức:');
        if (analysis.fertilizerSpec != null &&
            analysis.appliedProductGrams != null &&
            analysis.appliedNGrams != null &&
            analysis.appliedPGrams != null &&
            analysis.appliedKGrams != null) {
          final qtyLabel = _formatMass(analysis.appliedProductGrams!);
          final qtyPrefix = analysis.quantityInterpretedAsExcess
              ? 'Phần bón dư ước tính'
              : 'Lượng đã bón';
          buf.writeln(
              '- $qtyPrefix: $qtyLabel ${analysis.fertilizerSpec!.label} (${analysis.fertilizerSpec!.npkRatioText}) -> N: ${analysis.appliedNGrams!.toStringAsFixed(0)}g · P₂O₅: ${analysis.appliedPGrams!.toStringAsFixed(0)}g · K₂O: ${analysis.appliedKGrams!.toStringAsFixed(0)}g');
        }
        buf.writeln(
            '- Định mức 1 kỳ bón/ngày: N ${analysis.targetDailyNGrams.toStringAsFixed(0)}g · P₂O₅ ${analysis.targetDailyPGrams.toStringAsFixed(0)}g · K₂O ${analysis.targetDailyKGrams.toStringAsFixed(0)}g (Cả đợt ~14 ngày: N ${analysis.targetStageNGrams.toStringAsFixed(0)}g · P ${analysis.targetStagePGrams.toStringAsFixed(0)}g · K ${analysis.targetStageKGrams.toStringAsFixed(0)}g)');
        if (analysis.overdosePct != null) {
          final peakNote = analysis.peakExcessElement != null &&
                  analysis.peakElementOverdosePct != null
              ? ' (mạnh nhất ở ${analysis.peakExcessElement}: +${analysis.peakElementOverdosePct!.toStringAsFixed(1)}%)'
              : '';
          buf.writeln(
              '- Mức vượt định mức: +${analysis.overdosePct!.toStringAsFixed(1)}%$peakNote');
        }
        if (analysis.stageOverdosePct != null &&
            analysis.stageOverdosePct! > 0) {
          buf.writeln(
              '- Cảnh báo nặng: Đã vượt +${analysis.stageOverdosePct!.toStringAsFixed(1)}% so với tổng định mức cả đợt sinh trưởng.');
        }
        if (effectivePauseDays > 0) {
          buf.writeln(
              '- Thời gian ngưng bón hóa học: Tối thiểu $effectivePauseDays ngày.');
        }
        break;

      case NutritionDeviationType.underdose:
        buf.writeln('\n[NHU CẦU NPK] Đánh giá thiếu hụt dinh dưỡng:');
        if (analysis.deficitPct != null) {
          buf.writeln(
              '- Ước tính mức hao hụt/thiếu: ~${analysis.deficitPct!.toStringAsFixed(0)}% định mức đợt bón${analysis.isRainWashout ? ' do mưa rửa trôi (đặc biệt Đạm N và Kali K dễ tan)' : ''}.');
        }
        if (analysis.deficitNGrams != null &&
            analysis.deficitPGrams != null &&
            analysis.deficitKGrams != null) {
          buf.writeln(
              '- Lượng cần bù an toàn: N ${analysis.deficitNGrams!.toStringAsFixed(0)}g · P₂O₅ ${analysis.deficitPGrams!.toStringAsFixed(0)}g · K₂O ${analysis.deficitKGrams!.toStringAsFixed(0)}g (chia nhỏ 2 đợt 50% + 50%, cách nhau 3–4 ngày).');
        }
        break;

      case NutritionDeviationType.missedSchedule:
        buf.writeln(
            '\n[LỊCH BÓN CO GIÃN] Đánh giá trễ lịch bón (${analysis.missedDays ?? 3} ngày):');
        buf.writeln(
            '- Định mức ngày chuẩn của vườn: N ${analysis.targetDailyNGrams.toStringAsFixed(0)}g · P₂O₅ ${analysis.targetDailyPGrams.toStringAsFixed(0)}g · K₂O ${analysis.targetDailyKGrams.toStringAsFixed(0)}g.');
        buf.writeln(
            '- NGUYÊN TẮC CỨNG: Tuyệt đối KHÔNG bón gấp đôi / bón dồn để bù cho ${analysis.missedDays ?? 3} ngày đã quên vì sẽ làm EC tăng đột ngột gây sốc và cháy rễ.');
        break;

      case NutritionDeviationType.wrongTiming:
        final windowLabel = switch (analysis.wrongTimingWindow) {
          'night_block4' => 'Ban đêm (Khối 4 — hệ thống chuẩn phải ngắt van 107–110)',
          'rainy_window' => 'Lúc trời mưa lớn / sắp mưa',
          _ => 'Trưa nắng gắt (Khối 2 — hệ số phạt cháy rễ cực đoan k₂ = 15)',
        };
        buf.writeln('\n[TỐI ƯU pH/EC] Đánh giá sai khung giờ sinh học:');
        buf.writeln('- Thời điểm phát hiện: $windowLabel.');
        if (effectivePauseDays > 0) {
          buf.writeln(
              '- Tạm ngưng phân hóa học $effectivePauseDays ngày để ổn định áp suất thẩm thấu vùng rễ.');
        }
        break;

      case NutritionDeviationType.phEcImbalance:
        buf.writeln('\n[TỐI ƯU pH/EC] So sánh kết quả đo thực tế với ngưỡng tối ưu:');
        if (analysis.measuredPh != null && analysis.deltaPh != null) {
          final sign = analysis.deltaPh! >= 0 ? '+' : '';
          buf.writeln(
              '- pH đo được: ${analysis.measuredPh!.toStringAsFixed(2)} vs mục tiêu ${analysis.targetPhStar.toStringAsFixed(2)} (lệch $sign${analysis.deltaPh!.toStringAsFixed(2)})');
        }
        if (analysis.measuredEc != null && analysis.deltaEc != null) {
          final sign = analysis.deltaEc! >= 0 ? '+' : '';
          buf.writeln(
              '- EC đo được: ${analysis.measuredEc!.toStringAsFixed(2)} mS/cm vs mục tiêu ${analysis.targetEcStar.toStringAsFixed(2)} mS/cm (lệch $sign${analysis.deltaEc!.toStringAsFixed(2)} mS/cm)');
        }
        break;
    }

    buf.writeln('\n[PHÁC ĐỒ XỬ LÝ] Các bước xử lý ngay:');
    for (int i = 0; i < analysis.recoverySteps.length; i++) {
      buf.writeln('${i + 1}. ${analysis.recoverySteps[i]}');
    }

    if (analysis.safetyWarnings.isNotEmpty) {
      buf.writeln('\n[AN TOÀN BỘ RỄ] Lưu ý an toàn bộ rễ:');
      for (final w in analysis.safetyWarnings) {
        buf.writeln('- $w');
      }
    }

    buf.writeln('\nNguồn: Optimal Transport · Open-Meteo · FAO EcoCrop');
    return buf.toString().trim();
  }

  /// Tạo phản hồi tiếng Việt đầy đủ khi Gemini trả về `log_nutrition_deviation` với `replyText` rỗng
  /// nhưng local detector không khớp trước đó.
  String formatGeminiToolOnlyReply({
    required String deviationTypeCode,
    required String severityCode,
    required String summary,
    required int pauseFertilizingDays,
    required String targetBedName,
    required bool recommendPhEcCheck,
    required FarmPlot plot,
    required AiFarmReport report,
    required WeatherAdvisory weather,
  }) {
    final devType = NutritionDeviationType.fromCode(deviationTypeCode);
    final devSev = NutritionDeviationSeverity.fromCode(severityCode);
    final opt = report.optimizationResult;
    final targetPh = opt.isNightShutdown
        ? (opt.euclideanMean.ph > 0 ? opt.euclideanMean.ph : 6.0)
        : opt.singleBarycenter.ph;
    final targetEc = opt.isNightShutdown
        ? (opt.euclideanMean.ec > 0 ? opt.euclideanMean.ec : 1.4)
        : opt.singleBarycenter.ec;

    final scope = targetBedName.trim().isNotEmpty
        ? '${targetBedName.trim()} (${plot.name})'
        : plot.name;
    final sevTag = switch (devSev) {
      NutritionDeviationSeverity.critical => '[KHẨN CẤP]',
      NutritionDeviationSeverity.high => '[CẢNH BÁO CAO]',
      NutritionDeviationSeverity.moderate => '[CẢNH BÁO]',
      NutritionDeviationSeverity.low => '[THEO DÕI]',
    };

    final buf = StringBuffer()
      ..writeln(
          '$sevTag Đã ghi nhận ${devType?.labelVi ?? 'sự cố dinh dưỡng'} — $scope')
      ..writeln(
          '- Mức độ: ${devSev.labelVi} | Mục tiêu vườn: pH ${targetPh.toStringAsFixed(2)}, EC ${targetEc.toStringAsFixed(2)} mS/cm')
      ..writeln(
          '- Thời tiết: ${weather.temperatureC.toStringAsFixed(1)}°C, ẩm ${weather.humidityPct}%, mưa ${weather.rainProbabilityPct}%');

    if (summary.trim().isNotEmpty) {
      buf.writeln('\n[PHÁC ĐỒ XỬ LÝ] Tóm tắt và khuyến nghị:\n${summary.trim()}');
    }
    if (pauseFertilizingDays > 0) {
      buf.writeln(
          '\n[TẠM NGƯNG BÓN PHÂN] Tạm ngưng phân hóa học tối thiểu $pauseFertilizingDays ngày để ổn định vùng rễ.');
    }
    if (recommendPhEcCheck) {
      buf.writeln(
          '[TỐI ƯU pH/EC] Kiểm tra pH/EC: Đã nhắc đo lại pH/EC hôm nay (đảm bảo EC <= ${targetEc.toStringAsFixed(2)} mS/cm).');
    }
    buf.writeln('\nNguồn: Optimal Transport · Open-Meteo');
    return buf.toString().trim();
  }

  // ---------------------------------------------------------------------------
  // Detectors
  // ---------------------------------------------------------------------------

  bool _isOverdoseQuery(String q) {
    if (_matchesAny(q, [
      'qua lieu',
      'soc phan',
      'bon qua tay',
      'qua tay bon',
      'lo tay bon',
      'bon lo tay',
      'bon nhieu qua',
      'nhieu phan qua',
      'bon du phan',
      'du phan',
      'thua phan',
      'bon thua',
      'bon gap doi',
      'gap doi phan',
      'bon gap 2',
      'bon gap 3',
      'chay re do phan',
      'chay re do bon',
      'pha dam qua',
      'bon dam dac',
      'bon nham lieu',
      'lo bon qua',
      'bon qua lieu',
    ])) {
      return true;
    }

    // Pattern "bón quá <số> kg/g/lạng" (nhưng không phải "quá 3 ngày chưa bón")
    final hasOverdoseQty = RegExp(
      r'(?:lo\s+)?(?:bon|rai|tuoi|pha)\s+(?:qua|du|thua|nham)\s*(?:\d|nua)',
    ).hasMatch(q);
    if (hasOverdoseQty && !_containsTimeDurationUnit(q)) {
      return true;
    }

    // Pattern "lỡ bón <số> kg/g/lạng NPK/phân/ure/dap/kali" mà không phải sai giờ / thiếu
    final hasAccidentalQty = RegExp(
      r'(?:lo|nham)\s+(?:bon|rai|pha)\s+(?:\d+(?:[.,]\d+)?|nua)\s*(?:kg|ky|ki|lang|g|gr|gam|gram|bao)\b',
    ).hasMatch(q);
    if (hasAccidentalQty &&
        !q.contains('thieu') &&
        !q.contains('it qua') &&
        !_hasWrongTimingCue(q)) {
      return true;
    }

    return false;
  }

  bool _isUnderdoseOrWashoutQuery(String q) {
    if (_matchesAny(q, [
      'bon thieu',
      'thieu phan',
      'bon it qua',
      'bon chua du',
      'chua du phan',
      'bon thieu lieu',
      'troi het phan',
      'rua troi phan',
      'mua troi phan',
      'mua lon troi',
      'mua to troi',
      'bi rua troi',
      'troi phan',
      'troi mat phan',
      'mua cuon troi',
      'vua bon xong thi mua',
      'bon xong gap mua',
      'bon xong troi mua',
      'bon xong thi mua',
      'mua xoi xa sau khi bon',
    ])) {
      return true;
    }
    return false;
  }

  bool _isMissedScheduleQuery(String q) {
    if (_matchesAny(q, [
      'quen bon',
      'bo quen bon',
      'bo lo bon',
      'tre lich bon',
      'cham bon phan',
      'qua lich bon',
      'lech lich bon',
      'bo qua dot bon',
      'quen tuoi phan',
      'bo quen tuoi phan',
      'lech lich phan',
    ])) {
      return true;
    }

    // "4 ngày chưa bón", "1 tuần không bón phân", "mấy ngày chưa bón phân"
    final missedDaysPattern = RegExp(
      r'(?:\d+|may|vai|ca|mot|hai|ba|bon|nam)\s*(?:ngay|hom|tuan)\s*(?:roi\s*)?(?:chua|khong|quen)\s*(?:bon|tuoi phan)',
    ).hasMatch(q);
    if (missedDaysPattern) return true;

    // "lệch lịch" kèm phân/bón
    if (q.contains('lech lich') &&
        (q.contains('phan') || q.contains('bon') || q.contains('dinh duong'))) {
      return true;
    }
    return false;
  }

  bool _isWrongTimingQuery(String q) {
    final hasFertAction = _matchesAny(q, [
      'bon phan',
      'lo bon',
      'bon luc',
      'bon buoi',
      'bon trua',
      'bon giua trua',
      'bon ban dem',
      'bon dem',
      'bon toi',
      'bon khi',
      'bon sai',
      'tuoi phan',
      'bon npk',
      'bon ure',
      'bon dap',
      'bon kali',
    ]);
    if (!hasFertAction) return false;
    return _hasWrongTimingCue(q);
  }

  bool _hasWrongTimingCue(String q) {
    return _matchesAny(q, [
      'trua nang',
      'giua trua',
      'buoi trua',
      'luc trua',
      'nang gat',
      'nang to',
      'ban dem',
      'buoi toi',
      'luc toi',
      'toi muoi',
      'dem khuya',
      'khuya',
      'sau 18h',
      'sau 18 gio',
      'sai gio',
      'sai khung gio',
      'sai thoi diem',
      'lech gio',
      'bon dem',
      'bon toi',
      'luc 11h',
      'luc 12h',
      'luc 13h',
      '12 gio trua',
      '11 gio trua',
      '19h',
      '20h',
      '21h',
      '22h',
    ]);
  }

  bool _isPhEcImbalanceQuery(String q) {
    final hasPhWord = RegExp(r'\bph\b').hasMatch(q);
    final hasEcWord = RegExp(r'\bec\b').hasMatch(q);

    if (!hasPhWord && !hasEcWord) {
      return _matchesAny(q, [
        'dat bi chua',
        'dat chua qua',
        'nhiem man',
        'bo re do ph',
        'ec tang cao',
        'ph tang cao',
      ]);
    }

    // KHÔNG nhầm với câu tick checklist ("đã đo pH rồi", "chưa đo EC", "đo pH/EC xong")
    // hoặc câu hỏi chung ("pha pH/EC chung?", "nên tưới pH và EC bao nhiêu?").
    final measuredPh = _extractMeasuredPh(q);
    final measuredEc = _extractMeasuredEc(q);
    if (measuredPh != null || measuredEc != null) {
      return true;
    }

    if (RegExp(r'\b(tang|ha|giam|lech)\s+(ph|ec)\b').hasMatch(q)) {
      return true;
    }

    return _matchesAny(q, [
      'ph cao',
      'ph thap',
      'ph chua',
      'ph kiem',
      'ph tang',
      'ph giam',
      'ph lech',
      'ph vuot',
      'ph bat thuong',
      'bi chua',
      'ec cao',
      'ec thap',
      'ec tang',
      'ec giam',
      'ec lech',
      'ec vuot',
      'ec bat thuong',
      'mat can bang ph',
      'mat can bang ec',
    ]);
  }

  // ---------------------------------------------------------------------------
  // Analyzers
  // ---------------------------------------------------------------------------

  NutritionDeviationAnalysis _analyzeOverdose({
    required String q,
    required FarmPlot plot,
    required FarmPlotBed? targetBed,
    required _ScopeNpkBaseline baseline,
    required AgriLibraryController library,
    required WeatherAdvisory weather,
    required TimeBlockConfig timeBlock,
    required double targetPhStar,
    required double targetEcStar,
    required bool isNightShutdown,
    required bool hasHighSensitivity,
  }) {
    final fert = _parseFertilizerSpec(q, library.fertilizers);
    double? appliedGrams = _parseMassGrams(q);
    bool interpretedAsExcess = false;

    // Xử lý cụm "bón gấp đôi / gấp 3" khi người dùng không nêu kg/g cụ thể
    final multiplier = _parseOverdoseMultiplier(q);
    if (appliedGrams == null && multiplier != null) {
      final pctSum = math.max(1.0, fert.nPct + fert.pPct + fert.kPct);
      appliedGrams = (baseline.dailyTotal / (pctSum / 100.0)) * multiplier;
    }

    double? appliedN;
    double? appliedP;
    double? appliedK;
    double? overdosePct;
    double? stageOverdosePct;
    String? peakElement;
    double? peakElementPct;
    double? equivalentDays;

    final hasExplicitExcessCue = _matchesAny(q, [
      'bon qua',
      'lo bon qua',
      'bon du',
      'bon thua',
      'du them',
      'thua them',
      'vuot ',
    ]);

    if (appliedGrams != null && appliedGrams > 0) {
      appliedN = appliedGrams * (fert.nPct / 100.0);
      appliedP = appliedGrams * (fert.pPct / 100.0);
      appliedK = appliedGrams * (fert.kPct / 100.0);
      final appliedTotal = appliedN + appliedP + appliedK;

      final safeDailyTotal = math.max(1.0, baseline.dailyTotal);
      final safeStageTotal = math.max(1.0, baseline.stageTotal);
      final safeDailyN = math.max(1.0, baseline.dailyN);
      final safeDailyP = math.max(1.0, baseline.dailyP);
      final safeDailyK = math.max(1.0, baseline.dailyK);

      if (appliedTotal > safeDailyTotal) {
        overdosePct = ((appliedTotal - safeDailyTotal) / safeDailyTotal) * 100.0;
        equivalentDays = appliedTotal / safeDailyTotal;
      } else if (hasExplicitExcessCue) {
        // Trên vườn diện tích lớn, "bón quá X kg" mang nghĩa bón DƯ THÊM X kg vượt định mức chuẩn.
        interpretedAsExcess = true;
        overdosePct = (appliedTotal / safeDailyTotal) * 100.0;
        equivalentDays = 1.0 + (appliedTotal / safeDailyTotal);
      } else {
        // Nếu lượng tuyệt đối nhỏ hơn tổng ngày nhưng 1 nguyên tố vượt mạnh (vd: Ure 46% N hoặc P cao)
        final elemPctN = ((appliedN - safeDailyN) / safeDailyN) * 100.0;
        final elemPctP = ((appliedP - safeDailyP) / safeDailyP) * 100.0;
        final elemPctK = ((appliedK - safeDailyK) / safeDailyK) * 100.0;
        final maxElem = math.max(elemPctN, math.max(elemPctP, elemPctK));
        overdosePct = maxElem > 0
            ? maxElem
            : (appliedTotal / safeDailyTotal) * 100.0;
        equivalentDays = math.max(1.0, appliedTotal / safeDailyTotal);
      }

      if (appliedTotal > safeStageTotal) {
        stageOverdosePct =
            ((appliedTotal - safeStageTotal) / safeStageTotal) * 100.0;
      }

      // Tìm nguyên tố vượt ngưỡng lớn nhất
      final elemExcess = <String, double>{
        'Đạm (N)': interpretedAsExcess
            ? (appliedN / safeDailyN) * 100.0
            : ((appliedN - safeDailyN) / safeDailyN) * 100.0,
        'Lân (P₂O₅)': interpretedAsExcess
            ? (appliedP / safeDailyP) * 100.0
            : ((appliedP - safeDailyP) / safeDailyP) * 100.0,
        'Kali (K₂O)': interpretedAsExcess
            ? (appliedK / safeDailyK) * 100.0
            : ((appliedK - safeDailyK) / safeDailyK) * 100.0,
      };
      String bestElem = 'Đạm (N)';
      double bestVal = -9999.0;
      for (final e in elemExcess.entries) {
        if (e.value > bestVal) {
          bestVal = e.value;
          bestElem = e.key;
        }
      }
      if (bestVal > 0) {
        peakElement = bestElem;
        peakElementPct = bestVal;
      }
    }

    final mentionsShockOrBurn = _matchesAny(q, [
      'soc phan',
      'chay re',
      'heo ru',
      'chay la',
      'chet cay',
    ]);

    final effectiveScorePct = math.max(
      overdosePct ?? 0.0,
      (peakElementPct ?? 0.0) * 0.75,
    );

    final NutritionDeviationSeverity severity;
    if (mentionsShockOrBurn ||
        (stageOverdosePct != null && stageOverdosePct > 0) ||
        effectiveScorePct >= 200.0 ||
        (hasHighSensitivity && effectiveScorePct >= 140.0)) {
      severity = NutritionDeviationSeverity.critical;
    } else if (appliedGrams == null || effectiveScorePct >= 80.0) {
      severity = NutritionDeviationSeverity.high;
    } else if (effectiveScorePct >= 30.0) {
      severity = NutritionDeviationSeverity.moderate;
    } else {
      severity = NutritionDeviationSeverity.low;
    }

    final int pauseDays;
    switch (severity) {
      case NutritionDeviationSeverity.critical:
        pauseDays = ((equivalentDays ?? 5.0).ceil()).clamp(5, 10);
        break;
      case NutritionDeviationSeverity.high:
        pauseDays = ((equivalentDays ?? 4.0).ceil()).clamp(3, 6);
        break;
      case NutritionDeviationSeverity.moderate:
        pauseDays = ((equivalentDays ?? 2.0).ceil()).clamp(2, 4);
        break;
      case NutritionDeviationSeverity.low:
        pauseDays = 1;
        break;
    }

    final steps = _buildOverdoseFlushingSteps(
      severity: severity,
      pauseDays: pauseDays,
      weather: weather,
      timeBlock: timeBlock,
      targetPhStar: targetPhStar,
      targetEcStar: targetEcStar,
      isNightShutdown: isNightShutdown,
    );

    final warnings = <String>[
      'Ngưng hoàn toàn phân bón hóa học & phân bón lá trong ít nhất $pauseDays ngày tới.',
      if (hasHighSensitivity)
        'Vườn có cây nhạy cảm EC cao (như Xà lách/Dâu tây) — ưu tiên rửa mặn cho luống nhạy cảm trước.',
      if (timeBlock.blockIndex == 2 || weather.temperatureC >= 32.0)
        'Trời đang nắng nóng (${weather.temperatureC.toStringAsFixed(1)}°C): KHÔNG phun nước lạnh lên tán lá, chỉ xả chậm trực tiếp vào vùng gốc.',
      if (isNightShutdown || timeBlock.blockIndex == 4)
        'Đang ở Khối 4 (Ban đêm): KHÔNG tưới xả ngập ban đêm để tránh ngập úng rễ và bùng phát nấm ${weather.fungalRiskLevel}.',
    ];

    final qtySummary = appliedGrams != null
        ? '${_formatMass(appliedGrams)} ${fert.npkRatioText}'
        : fert.npkRatioText;
    final pctSummary = overdosePct != null
        ? ' (+${overdosePct.toStringAsFixed(0)}% vượt mức)'
        : '';
    final summary =
        'Quá liều $qtySummary$pctSummary; xả nước sạch đưa EC về ≤ ${targetEcStar.toStringAsFixed(2)} mS/cm, ngưng phân $pauseDays ngày.';

    return NutritionDeviationAnalysis(
      type: NutritionDeviationType.overdose,
      severity: severity,
      plotName: plot.name,
      targetBedName: _bedDisplayLabel(targetBed),
      targetBedId: targetBed?.id,
      fertilizerSpec: fert,
      appliedProductGrams: appliedGrams,
      quantityInterpretedAsExcess: interpretedAsExcess,
      appliedNGrams: appliedN,
      appliedPGrams: appliedP,
      appliedKGrams: appliedK,
      targetStageNGrams: baseline.stageN,
      targetStagePGrams: baseline.stageP,
      targetStageKGrams: baseline.stageK,
      targetDailyNGrams: baseline.dailyN,
      targetDailyPGrams: baseline.dailyP,
      targetDailyKGrams: baseline.dailyK,
      overdosePct: overdosePct,
      stageOverdosePct: stageOverdosePct,
      peakExcessElement: peakElement,
      peakElementOverdosePct: peakElementPct,
      equivalentDaysOfDose: equivalentDays,
      targetPhStar: targetPhStar,
      targetEcStar: targetEcStar,
      isNightShutdown: isNightShutdown,
      hasHighSensitivityCrops: hasHighSensitivity,
      recommendedPauseDays: pauseDays,
      recommendPhEcCheck: true,
      noDoubleDosingRule: false,
      incidentSummary: summary,
      recoverySteps: steps,
      safetyWarnings: warnings,
    );
  }

  NutritionDeviationAnalysis _analyzeUnderdose({
    required String q,
    required FarmPlot plot,
    required FarmPlotBed? targetBed,
    required _ScopeNpkBaseline baseline,
    required AgriLibraryController library,
    required WeatherAdvisory weather,
    required TimeBlockConfig timeBlock,
    required double targetPhStar,
    required double targetEcStar,
    required bool isNightShutdown,
    required bool hasHighSensitivity,
  }) {
    final isRainWashout = _matchesAny(q, [
      'mua',
      'rua troi',
      'troi het',
      'troi phan',
      'troi mat',
      'cuon troi',
    ]);
    final isHeavyRain = isRainWashout &&
        (_matchesAny(q, ['mua lon', 'mua to', 'troi het', 'xoi xa']) ||
            weather.recommendedWeatherScenario == 'heavyRain' ||
            weather.rainProbabilityPct >= 65);

    final fert = _parseFertilizerSpec(q, library.fertilizers);
    final mentionedGrams = _parseMassGrams(q);

    // Chuẩn 1 đợt bón bổ sung (~2 ngày nhu cầu) khi không nêu số lượng cụ thể
    final standardSessionN = baseline.dailyN * 2.0;
    final standardSessionP = baseline.dailyP * 2.0;
    final standardSessionK = baseline.dailyK * 2.0;

    double deficitN;
    double deficitP;
    double deficitK;
    double deficitPct;

    if (isRainWashout) {
      // Mưa rửa trôi mạnh Đạm (N) & Kali (K) dễ tan, Lân (P) giữ chặt trong đất hơn.
      final nLossRate = isHeavyRain ? 0.65 : 0.40;
      final pLossRate = isHeavyRain ? 0.20 : 0.12;
      final kLossRate = isHeavyRain ? 0.50 : 0.30;

      if (mentionedGrams != null && mentionedGrams > 0) {
        final baseN = mentionedGrams * (fert.nPct / 100.0);
        final baseP = mentionedGrams * (fert.pPct / 100.0);
        final baseK = mentionedGrams * (fert.kPct / 100.0);
        deficitN = baseN * nLossRate;
        deficitP = baseP * pLossRate;
        deficitK = baseK * kLossRate;
        final totalBase = math.max(1.0, baseN + baseP + baseK);
        deficitPct = ((deficitN + deficitP + deficitK) / totalBase) * 100.0;
      } else {
        deficitN = standardSessionN * nLossRate;
        deficitP = standardSessionP * pLossRate;
        deficitK = standardSessionK * kLossRate;
        deficitPct = isHeavyRain ? 55.0 : 35.0;
      }
    } else if (mentionedGrams != null && mentionedGrams > 0) {
      // "bón thiếu 1kg NPK" -> thiếu trực tiếp lượng đó
      deficitN = mentionedGrams * (fert.nPct / 100.0);
      deficitP = mentionedGrams * (fert.pPct / 100.0);
      deficitK = mentionedGrams * (fert.kPct / 100.0);
      final totalDeficit = deficitN + deficitP + deficitK;
      final refTotal = math.max(1.0, baseline.dailyTotal * 2.0);
      deficitPct = ((totalDeficit / refTotal) * 100.0).clamp(10.0, 95.0);
    } else {
      deficitPct = 40.0;
      deficitN = standardSessionN * 0.40;
      deficitP = standardSessionP * 0.40;
      deficitK = standardSessionK * 0.40;
    }

    final severity = isHeavyRain || deficitPct >= 55.0
        ? NutritionDeviationSeverity.high
        : (deficitPct >= 25.0
            ? NutritionDeviationSeverity.moderate
            : NutritionDeviationSeverity.low);

    final waitRainClear = isRainWashout &&
        (weather.rainProbabilityPct >= 60 ||
            weather.recommendedWeatherScenario == 'heavyRain');
    final pauseDays = waitRainClear ? 1 : 0;

    final halfN = (deficitN / 2.0).toStringAsFixed(0);
    final halfP = (deficitP / 2.0).toStringAsFixed(0);
    final halfK = (deficitK / 2.0).toStringAsFixed(0);

    final steps = <String>[
      if (isRainWashout)
        'Khơi thông rãnh thoát nước ngay để rễ không bị ngạt oxy; ${waitRainClear ? 'chờ tạnh mưa 24–48 giờ (xác suất mưa hiện tại ${weather.rainProbabilityPct}%) mới bón bù.' : 'kiểm tra độ ẩm đất ráo mặt rồi mới bón bù.'}',
      'Đo lại pH/EC đất hoặc dịch thoát nước (mục tiêu pH* ${targetPhStar.toStringAsFixed(2)}, EC* ${targetEcStar.toStringAsFixed(2)} mS/cm) trước khi bổ sung phân.',
      'Chia lượng bù thành 2 đợt an toàn (50% + 50% cách nhau 3–4 ngày): mỗi đợt khoảng N ${halfN}g · P₂O₅ ${halfP}g · K₂O ${halfK}g, bón vào Khối 1 sáng sớm (06:00–08:00) hoặc Khối 3 chiều mát (15:00–17:00).',
      if (isRainWashout)
        'Ưu tiên bổ sung thêm Humic/hữu cơ vi sinh nhẹ giúp phục hồi rễ tơ và giữ phân tốt hơn, kết hợp kiểm soát nấm bệnh (nguy cơ hiện tại: ${weather.fungalRiskLevel}).'
      else
        'Giữ nồng độ dung dịch không vượt EC* ${targetEcStar.toStringAsFixed(2)} mS/cm để tránh sốc rễ khi bù phân.',
    ];

    final warnings = <String>[
      'KHÔNG bón dồn 100% lượng phân bị trôi/thiếu trong 1 lần ngay sau mưa vì rễ đang yếu dễ bị sốc thẩm thấu.',
      if (isNightShutdown || timeBlock.blockIndex == 4)
        'Đang ở Khối 4 (Ban đêm) — hẹn thực hiện đợt bón bù đầu tiên vào sáng mai (06:00–08:00).',
    ];

    final summary = isRainWashout
        ? 'Mưa rửa trôi ~${deficitPct.toStringAsFixed(0)}% dinh dưỡng; thoát nước & bón bù chia 2 đợt (50% + 50%, cách 3-4 ngày).'
        : 'Bón thiếu ~${deficitPct.toStringAsFixed(0)}% định mức; bổ sung chia 2 đợt (50% + 50%), giữ EC ≤ ${targetEcStar.toStringAsFixed(2)} mS/cm.';

    return NutritionDeviationAnalysis(
      type: NutritionDeviationType.underdose,
      severity: severity,
      plotName: plot.name,
      targetBedName: _bedDisplayLabel(targetBed),
      targetBedId: targetBed?.id,
      fertilizerSpec: fert,
      targetStageNGrams: baseline.stageN,
      targetStagePGrams: baseline.stageP,
      targetStageKGrams: baseline.stageK,
      targetDailyNGrams: baseline.dailyN,
      targetDailyPGrams: baseline.dailyP,
      targetDailyKGrams: baseline.dailyK,
      isRainWashout: isRainWashout,
      deficitPct: deficitPct,
      deficitNGrams: deficitN,
      deficitPGrams: deficitP,
      deficitKGrams: deficitK,
      targetPhStar: targetPhStar,
      targetEcStar: targetEcStar,
      isNightShutdown: isNightShutdown,
      hasHighSensitivityCrops: hasHighSensitivity,
      recommendedPauseDays: pauseDays,
      recommendPhEcCheck: true,
      noDoubleDosingRule: true,
      incidentSummary: summary,
      recoverySteps: steps,
      safetyWarnings: warnings,
    );
  }

  NutritionDeviationAnalysis _analyzeMissedSchedule({
    required String q,
    required FarmPlot plot,
    required FarmPlotBed? targetBed,
    required _ScopeNpkBaseline baseline,
    required WeatherAdvisory weather,
    required TimeBlockConfig timeBlock,
    required double targetPhStar,
    required double targetEcStar,
    required bool isNightShutdown,
    required bool hasHighSensitivity,
  }) {
    final missedDays = _parseMissedDays(q);
    final NutritionDeviationSeverity severity;
    if (missedDays > 10) {
      severity = NutritionDeviationSeverity.critical;
    } else if (missedDays >= 6) {
      severity = NutritionDeviationSeverity.high;
    } else if (missedDays >= 3) {
      severity = NutritionDeviationSeverity.moderate;
    } else {
      severity = NutritionDeviationSeverity.low;
    }

    final nextSafeWindow = _recommendNextSafeWindow(timeBlock, weather);
    final waitForNextWindow = isNightShutdown ||
        timeBlock.blockIndex == 4 ||
        timeBlock.blockIndex == 2 ||
        weather.rainProbabilityPct >= 65;

    final firstDosePct = missedDays >= 6 ? '80–90%' : '100%';
    final steps = <String>[
      'TUYỆT ĐỐI KHÔNG bón gấp đôi hoặc bón gộp $missedDays ngày vào 1 lần (tránh EC vọt ngưỡng gây cháy rễ thẩm thấu).',
      'Bón lại đúng $firstDosePct liều chuẩn 1 kỳ (N ${baseline.dailyN.toStringAsFixed(0)}g · P₂O₅ ${baseline.dailyP.toStringAsFixed(0)}g · K₂O ${baseline.dailyK.toStringAsFixed(0)}g/ngày, pH* ${targetPhStar.toStringAsFixed(2)}, EC* ${targetEcStar.toStringAsFixed(2)} mS/cm) vào khung giờ an toàn gần nhất: $nextSafeWindow.',
      if (missedDays >= 3)
        'Nếu cây hơi vàng lá chân, chỉ bổ sung thêm tối đa 20–25% liều nhẹ chia đều trong 2–3 kỳ kế tiếp (cách nhau 2–3 ngày), không vượt EC* ${targetEcStar.toStringAsFixed(2)} mS/cm.'
      else
        'Duy trì lại đúng nhịp bón bình thường, không cần bón bù thêm vì cây hấp thu ổn định sau 1–2 ngày.',
      'Đặt lại mốc tính chu kỳ bón phân mới bắt đầu từ ngày bón lại và kiểm tra pH/EC sau 24 giờ.',
    ];

    final warnings = <String>[
      'Quy tắc bắt buộc: Quên bón $missedDays ngày tuyệt đối không nhân đôi liều.',
      if (hasHighSensitivity)
        'Vườn có cây rễ nhạy cảm: chỉ giữ EC ở mức an toàn ≤ ${targetEcStar.toStringAsFixed(2)} mS/cm khi khởi động lại.',
    ];

    final summary =
        'Trễ lịch bón $missedDays ngày; KHÔNG bón gấp đôi, bón lại 1 liều chuẩn vào $nextSafeWindow và đặt lại chu kỳ.';

    return NutritionDeviationAnalysis(
      type: NutritionDeviationType.missedSchedule,
      severity: severity,
      plotName: plot.name,
      targetBedName: _bedDisplayLabel(targetBed),
      targetBedId: targetBed?.id,
      targetStageNGrams: baseline.stageN,
      targetStagePGrams: baseline.stageP,
      targetStageKGrams: baseline.stageK,
      targetDailyNGrams: baseline.dailyN,
      targetDailyPGrams: baseline.dailyP,
      targetDailyKGrams: baseline.dailyK,
      missedDays: missedDays,
      targetPhStar: targetPhStar,
      targetEcStar: targetEcStar,
      isNightShutdown: isNightShutdown,
      hasHighSensitivityCrops: hasHighSensitivity,
      recommendedPauseDays: waitForNextWindow ? 1 : 0,
      recommendPhEcCheck: true,
      noDoubleDosingRule: true,
      incidentSummary: summary,
      recoverySteps: steps,
      safetyWarnings: warnings,
    );
  }

  NutritionDeviationAnalysis _analyzeWrongTiming({
    required String q,
    required FarmPlot plot,
    required FarmPlotBed? targetBed,
    required _ScopeNpkBaseline baseline,
    required WeatherAdvisory weather,
    required TimeBlockConfig timeBlock,
    required double targetPhStar,
    required double targetEcStar,
    required bool isNightShutdown,
    required bool hasHighSensitivity,
  }) {
    final isNight = _matchesAny(q, [
      'ban dem',
      'buoi toi',
      'luc toi',
      'bon dem',
      'bon toi',
      'khuya',
      'sau 18',
      '19h',
      '20h',
      '21h',
      '22h',
    ]);
    final isRainWindow = _matchesAny(q, ['truoc mua', 'luc mua', 'troi mua']);
    final windowCode = isNight
        ? 'night_block4'
        : (isRainWindow ? 'rainy_window' : 'midday_block2');

    final NutritionDeviationSeverity severity;
    if (windowCode == 'midday_block2' &&
        (weather.temperatureC >= 32.0 || hasHighSensitivity)) {
      severity = NutritionDeviationSeverity.high;
    } else if (windowCode == 'night_block4' &&
        (weather.humidityPct >= 80 || weather.fungalRiskLevel == 'Cao')) {
      severity = NutritionDeviationSeverity.high;
    } else {
      severity = NutritionDeviationSeverity.moderate;
    }

    final pauseDays = windowCode == 'midday_block2' ? 2 : 1;

    final List<String> steps;
    final List<String> warnings;
    final String summary;

    if (windowCode == 'night_block4') {
      steps = [
        'NGƯNG TƯỚI THÊM ngay lập tức trong đêm nay (Khối 4 ban đêm chuẩn phải đóng van 107–110, đưa w_low = w_high = 0 để tránh ngập úng rễ).',
        'Giữ vườn thông thoáng, tránh để nước đọng trên tán lá vì độ ẩm hiện tại ${weather.humidityPct}% (nguy cơ nấm: ${weather.fungalRiskLevel}).',
        'Sáng mai vào Khối 1 (06:00–08:00), đo lại EC/pH vùng rễ; chỉ xả nhẹ bằng nước sạch nếu EC vượt ${targetEcStar.toStringAsFixed(2)} mS/cm.',
        'Chuyển toàn bộ lịch bón phân sắp tới sang Khối 1 (06:00–08:00) hoặc Khối 3 (15:00–17:00), tạm bỏ 1 kỳ phân kế tiếp.',
      ];
      warnings = [
        'Không tưới xả vào ban đêm vì cây không quang hợp, rễ dễ ngạt oxy và sinh bệnh thối rễ/sương mai.',
        'Không bón bù lại vào sáng hôm sau.',
      ];
      summary =
          'Lỡ bón phân ban đêm (Khối 4); ngắt tưới ngay trong đêm, kiểm tra EC/pH sáng mai và chuyển lịch về Khối 1/Khối 3.';
    } else if (windowCode == 'rainy_window') {
      steps = [
        'Khơi rãnh thoát nước ngay, KHÔNG rải thêm phân trong lúc mưa (xác suất mưa ${weather.rainProbabilityPct}%).',
        'Chờ tạnh mưa hoàn toàn 24 giờ rồi đo lại EC/pH đất so với mục tiêu pH* ${targetPhStar.toStringAsFixed(2)} – EC* ${targetEcStar.toStringAsFixed(2)} mS/cm.',
        'Nếu EC tụt rõ rệt mới bổ sung nhẹ 50% liều chuẩn vào Khối 1 sáng sớm hôm sau.',
      ];
      warnings = [
        'Tuyệt đối không bón dồn lại ngay sau mưa.',
      ];
      summary =
          'Bón phân lúc mưa; thoát nước trước, đo lại pH/EC sau mưa 24h rồi mới quyết định bổ sung nhẹ.';
    } else {
      // Midday Block 2
      steps = [
        'Tưới bổ sung nước sạch (EC < 0.3 mS/cm) thật nhẹ trực tiếp vào vùng GỐC / ống nhỏ giọt để pha loãng muối phân dưới ngưỡng EC* ${targetEcStar.toStringAsFixed(2)} mS/cm (TUYỆT ĐỐI không phun lên tán lá dưới nắng gắt).',
        'Che lưới giảm nắng tạm thời cho các luống nhạy cảm nếu nhiệt độ cao (${weather.temperatureC.toStringAsFixed(1)}°C) để hạn chế héo rũ do thoát hơi nước mạnh.',
        'Đợi đến Khối 3 chiều mát (15:30–17:00) kiểm tra lại độ ẩm đất, đo EC và xả nhẹ lần 2 nếu bề mặt đất còn muối phân.',
        'Ngưng bón phân hóa học $pauseDays ngày và dời toàn bộ lịch bón sang Khối 1 (06:00–08:00) hoặc Khối 3 (15:00–17:00).',
      ];
      warnings = [
        'Khối 2 (10:00–14:00) có hệ số phạt cháy rễ cực đoan k₂ = 15 — tuyệt đối tránh bón phân giữa trưa nắng.',
        'Không bón bù thêm phân trong $pauseDays ngày tới.',
      ];
      summary =
          'Lỡ bón phân lúc trưa nắng (Khối 2); tưới loãng gốc nhẹ bằng nước sạch, kiểm tra EC chiều mát và ngưng phân $pauseDays ngày.';
    }

    return NutritionDeviationAnalysis(
      type: NutritionDeviationType.wrongTiming,
      severity: severity,
      plotName: plot.name,
      targetBedName: _bedDisplayLabel(targetBed),
      targetBedId: targetBed?.id,
      targetStageNGrams: baseline.stageN,
      targetStagePGrams: baseline.stageP,
      targetStageKGrams: baseline.stageK,
      targetDailyNGrams: baseline.dailyN,
      targetDailyPGrams: baseline.dailyP,
      targetDailyKGrams: baseline.dailyK,
      wrongTimingWindow: windowCode,
      targetPhStar: targetPhStar,
      targetEcStar: targetEcStar,
      isNightShutdown: isNightShutdown,
      hasHighSensitivityCrops: hasHighSensitivity,
      recommendedPauseDays: pauseDays,
      recommendPhEcCheck: true,
      noDoubleDosingRule: true,
      incidentSummary: summary,
      recoverySteps: steps,
      safetyWarnings: warnings,
    );
  }

  NutritionDeviationAnalysis _analyzePhEcImbalance({
    required String q,
    required FarmPlot plot,
    required FarmPlotBed? targetBed,
    required _ScopeNpkBaseline baseline,
    required WeatherAdvisory weather,
    required TimeBlockConfig timeBlock,
    required double targetPhStar,
    required double targetEcStar,
    required bool isNightShutdown,
    required bool hasHighSensitivity,
  }) {
    final measuredPh = _extractMeasuredPh(q);
    final measuredEc = _extractMeasuredEc(q);
    final deltaPh = measuredPh != null ? measuredPh - targetPhStar : null;
    final deltaEc = measuredEc != null ? measuredEc - targetEcStar : null;

    final qualitativePhHigh =
        _matchesAny(q, ['ph cao', 'ph kiem', 'ph tang', 'ph vuot', 'ha ph']);
    final qualitativePhLow =
        _matchesAny(q, ['ph thap', 'ph chua', 'dat chua', 'bi chua', 'ph giam', 'tang ph']);
    final qualitativeEcHigh =
        _matchesAny(q, ['ec cao', 'ec tang', 'ec vuot', 'ha ec', 'giam ec', 'nhiem man']);
    final qualitativeEcLow = _matchesAny(q, ['ec thap', 'ec giam']);

    final isPhHigh = (deltaPh != null && deltaPh > 0.3) ||
        (deltaPh == null && qualitativePhHigh);
    final isPhLow = (deltaPh != null && deltaPh < -0.3) ||
        (deltaPh == null && qualitativePhLow);
    final isEcHigh = (deltaEc != null && deltaEc > 0.25) ||
        (deltaEc == null && qualitativeEcHigh);
    final isEcLow = (deltaEc != null && deltaEc < -0.35) ||
        (deltaEc == null && qualitativeEcLow);

    // Đánh giá severity với quy tắc phạt bất đối xứng (EC cao nguy hiểm hơn EC thấp rất nhiều)
    NutritionDeviationSeverity severity = NutritionDeviationSeverity.moderate;
    if ((deltaEc != null && deltaEc >= 1.0) ||
        (measuredEc != null && measuredEc >= targetEcStar * 1.8) ||
        (deltaPh != null && deltaPh.abs() >= 1.2)) {
      severity = NutritionDeviationSeverity.critical;
    } else if ((deltaEc != null && deltaEc >= 0.45) ||
        (deltaPh != null && deltaPh.abs() >= 0.7) ||
        (isEcHigh && hasHighSensitivity)) {
      severity = NutritionDeviationSeverity.high;
    } else if ((deltaEc != null && deltaEc.abs() < 0.25) &&
        (deltaPh != null && deltaPh.abs() < 0.3)) {
      severity = NutritionDeviationSeverity.low;
    }

    int pauseDays = 0;
    if (isEcHigh) {
      pauseDays = severity == NutritionDeviationSeverity.critical
          ? 4
          : (severity == NutritionDeviationSeverity.high ? 2 : 1);
    }

    final steps = <String>[];
    if (isEcHigh) {
      final ecInfo = measuredEc != null
          ? '${measuredEc.toStringAsFixed(2)} mS/cm'
          : 'vượt ngưỡng';
      steps.add(
          'EC đang cao ($ecInfo vs mục tiêu ${targetEcStar.toStringAsFixed(2)} mS/cm): Ngưng cấp phân hóa học $pauseDays ngày và pha loãng/xả nhẹ bằng nước lọc sạch (bể 102, EC < 0.3 mS/cm) vào ${isNightShutdown ? 'sáng mai Khối 1 (06:00–08:00)' : 'khung giờ mát'} cho đến khi EC hạ về ≤ ${targetEcStar.toStringAsFixed(2)} mS/cm.');
    } else if (isEcLow) {
      final ecInfo = measuredEc != null
          ? '${measuredEc.toStringAsFixed(2)} mS/cm'
          : 'thấp hơn mức chuẩn';
      steps.add(
          'EC đang thấp ($ecInfo vs mục tiêu ${targetEcStar.toStringAsFixed(2)} mS/cm): Bổ sung dinh dưỡng từ từ qua bơm định lượng (tăng tối đa 0.3–0.4 mS/cm mỗi ngày) để đạt ngưỡng mục tiêu mà không gây sốc rễ.');
    }

    if (isPhHigh) {
      final phInfo =
          measuredPh != null ? measuredPh.toStringAsFixed(2) : 'cao/kiềm';
      steps.add(
          'pH đang cao ($phInfo vs mục tiêu ${targetPhStar.toStringAsFixed(2)} — nguy cơ bó rễ, khóa vi lượng Fe/Mn): Hạ pH từ từ (mỗi lần giảm tối đa 0.3–0.5 đơn vị pH) bằng pH Down (van 109 / axit citric hoặc photphoric loãng) hoặc tăng phân hữu cơ vi sinh.');
    } else if (isPhLow) {
      final phInfo =
          measuredPh != null ? measuredPh.toStringAsFixed(2) : 'thấp/chua';
      steps.add(
          'pH đang thấp/chua ($phInfo vs mục tiêu ${targetPhStar.toStringAsFixed(2)} — dễ thiếu Ca/Mg và độc nhôm): Nâng pH từ từ (mỗi lần 0.3–0.5 đơn vị) bằng pH Up (van 110) hoặc rải nhẹ vôi nông nghiệp/Dolomite 50–80 g/m² rồi tưới ẩm.');
    }

    if (steps.isEmpty) {
      steps.add(
          'Chỉ số pH/EC đang khá gần ngưỡng tối ưu (pH* ${targetPhStar.toStringAsFixed(2)}, EC* ${targetEcStar.toStringAsFixed(2)} mS/cm); tiếp tục duy trì chế độ phối trộn hiện tại và đo kiểm tra lại sau 24 giờ.');
    } else {
      steps.add(
          'Đo kiểm tra lại cả pH và EC sau 12–24 giờ để xác nhận vùng rễ đã ổn định quanh pH* ${targetPhStar.toStringAsFixed(2)} – EC* ${targetEcStar.toStringAsFixed(2)} mS/cm.');
    }

    final warnings = <String>[
      'Không chỉnh pH giật cục quá 0.5 đơn vị/lần để tránh sốc hệ vi sinh và lông hút rễ.',
      if (isNightShutdown || timeBlock.blockIndex == 4)
        'Đang ở Khối 4 (Ban đêm) — chỉ điều chỉnh dung dịch bể 100, không mở van tưới đẫm vào ban đêm.',
    ];

    final parts = <String>[];
    if (measuredPh != null) {
      parts.add('pH ${measuredPh.toStringAsFixed(2)} (chuẩn ${targetPhStar.toStringAsFixed(2)})');
    } else if (isPhHigh) {
      parts.add('pH cao');
    } else if (isPhLow) {
      parts.add('pH thấp/chua');
    }
    if (measuredEc != null) {
      parts.add('EC ${measuredEc.toStringAsFixed(2)} (chuẩn ${targetEcStar.toStringAsFixed(2)})');
    } else if (isEcHigh) {
      parts.add('EC cao');
    } else if (isEcLow) {
      parts.add('EC thấp');
    }
    final summary =
        'Lệch ${parts.isNotEmpty ? parts.join(', ') : 'pH/EC'}; hiệu chỉnh từng bước về ngưỡng tối ưu và đo lại sau 24h.';

    return NutritionDeviationAnalysis(
      type: NutritionDeviationType.phEcImbalance,
      severity: severity,
      plotName: plot.name,
      targetBedName: _bedDisplayLabel(targetBed),
      targetBedId: targetBed?.id,
      targetStageNGrams: baseline.stageN,
      targetStagePGrams: baseline.stageP,
      targetStageKGrams: baseline.stageK,
      targetDailyNGrams: baseline.dailyN,
      targetDailyPGrams: baseline.dailyP,
      targetDailyKGrams: baseline.dailyK,
      measuredPh: measuredPh,
      measuredEc: measuredEc,
      deltaPh: deltaPh,
      deltaEc: deltaEc,
      targetPhStar: targetPhStar,
      targetEcStar: targetEcStar,
      isNightShutdown: isNightShutdown,
      hasHighSensitivityCrops: hasHighSensitivity,
      recommendedPauseDays: pauseDays,
      recommendPhEcCheck: true,
      noDoubleDosingRule: false,
      incidentSummary: summary,
      recoverySteps: steps,
      safetyWarnings: warnings,
    );
  }

  // ---------------------------------------------------------------------------
  // Parsers & Helpers
  // ---------------------------------------------------------------------------

  List<String> _buildOverdoseFlushingSteps({
    required NutritionDeviationSeverity severity,
    required int pauseDays,
    required WeatherAdvisory weather,
    required TimeBlockConfig timeBlock,
    required double targetPhStar,
    required double targetEcStar,
    required bool isNightShutdown,
  }) {
    final litersPerM2 = switch (severity) {
      NutritionDeviationSeverity.critical => '15–20 L/m² (chia 2–3 lượt xả cách nhau 30–45 phút)',
      NutritionDeviationSeverity.high => '10–15 L/m² (chia 2 lượt xả cách nhau 30–45 phút)',
      NutritionDeviationSeverity.moderate => 'tăng thêm 30–50% lượng nước sạch trong 2 ngày',
      NutritionDeviationSeverity.low => 'tăng nhẹ 20–30% lượng nước sạch vào kỳ tưới kế tiếp',
    };

    final steps = <String>[
      'Nếu là phân hạt còn thấy trên mặt luống, cào gạt bớt hạt phân dư ra khỏi vùng cách gốc 5–10 cm ngay trước khi xả nước.',
    ];

    if (isNightShutdown || timeBlock.blockIndex == 4) {
      steps.add(
          'Đang ở Khối 4 (Ban đêm): Đóng van định lượng 107–110, KHÔNG tưới xả ngập ban đêm để tránh ngập úng rễ & nấm bệnh (${weather.fungalRiskLevel}). Hẹn xả rửa muối bằng nước sạch $litersPerM2 vào sáng sớm Khối 1 (05:30–07:30).');
    } else if (weather.recommendedWeatherScenario == 'heavyRain' ||
        weather.rainProbabilityPct >= 60) {
      steps.add(
          'Trời có khả năng mưa cao (${weather.rainProbabilityPct}%): Khai thông rãnh thoát nước để nước mưa hỗ trợ rửa trôi muối thừa tự nhiên mà không gây úng rễ; chỉ xả bổ sung nước sạch nhẹ nếu sau 3 giờ trời không mưa.');
    } else if (timeBlock.blockIndex == 2 || weather.temperatureC >= 32.0) {
      steps.add(
          'Đang nắng nóng (${weather.temperatureC.toStringAsFixed(1)}°C — Khối 2): Xả chậm nước sạch (EC < 0.3 mS/cm, pH ~${targetPhStar.toStringAsFixed(2)}) trực tiếp vào vùng gốc/nhỏ giọt (tuyệt đối không phun lên lá), sau đó thực hiện lượt xả chính $litersPerM2 vào Khối 3 chiều mát (15:30–17:00).');
    } else {
      steps.add(
          'Xả rửa muối ngay bằng nước sạch (EC < 0.3 mS/cm, pH ~${targetPhStar.toStringAsFixed(2)}): mức $litersPerM2 để đẩy muối thừa xuống dưới tầng rễ chính mà không gây úng.');
    }

    steps.add(
        'Ngưng toàn bộ phân hóa học trong $pauseDays ngày; sau 24 giờ đo lại pH/EC vùng rễ và chỉ bón lại khi EC ≤ ${targetEcStar.toStringAsFixed(2)} mS/cm.');

    if (severity == NutritionDeviationSeverity.critical ||
        severity == NutritionDeviationSeverity.high) {
      steps.add(
          'Sau 24–48 giờ khi EC đã hạ, có thể tưới nhẹ nước sạch pha Humic/Fulvic loãng hoặc Vitamin B1 nồng độ thấp để kích phục hồi rễ tơ (không pha thêm NPK).');
    }

    return steps;
  }

  String _recommendNextSafeWindow(
    TimeBlockConfig timeBlock,
    WeatherAdvisory weather,
  ) {
    if (weather.rainProbabilityPct >= 65 ||
        weather.recommendedWeatherScenario == 'heavyRain') {
      return 'sáng sớm sau khi tạnh mưa (Khối 1: 06:00–08:00)';
    }
    switch (timeBlock.blockIndex) {
      case 1:
        return 'ngay sáng nay (Khối 1: 06:00–08:00)';
      case 2:
        return 'chiều mát hôm nay (Khối 3: 15:00–17:00)';
      case 3:
        return 'ngay chiều mát hôm nay (Khối 3: 15:00–17:00)';
      default:
        return 'sáng mai (Khối 1: 06:00–08:00)';
    }
  }

  /// Phân tích tỷ lệ N-P-K từ tin nhắn, kết hợp dữ liệu `library.fertilizers` và mặc định `16-16-8`.
  ParsedFertilizerSpec _parseFertilizerSpec(
    String q,
    List<MarketFertilizer> fertilizers,
  ) {
    // 1. Bắt chuỗi tỷ lệ N-P-K trực tiếp trong câu (vd: 20-20-15, 30-10-10, 16/16/8)
    final ratioMatch = RegExp(
      r'\b(\d{1,2}(?:\.\d+)?)\s*[-/:]\s*(\d{1,2}(?:\.\d+)?)\s*[-/:]\s*(\d{1,2}(?:\.\d+)?)\b',
    ).firstMatch(q);

    if (ratioMatch != null) {
      final n = double.tryParse(ratioMatch.group(1)!) ?? 16.0;
      final p = double.tryParse(ratioMatch.group(2)!) ?? 16.0;
      final k = double.tryParse(ratioMatch.group(3)!) ?? 8.0;
      if (n + p + k > 0 && n <= 85 && p <= 85 && k <= 85) {
        MarketFertilizer? matched;
        for (final f in fertilizers) {
          final sameRatio = (f.nPct - n).abs() < 0.5 &&
              (f.pPct - p).abs() < 0.5 &&
              (f.kPct - k).abs() < 0.5;
          if (!sameRatio) continue;
          final brandNorm = normalizeVietnamese(f.brand);
          final nameNorm = normalizeVietnamese(f.name);
          if (q.contains('phu my') &&
              (brandNorm.contains('phu my') || nameNorm.contains('phu my'))) {
            matched = f;
            break;
          }
          if (q.contains('dau trau') && nameNorm.contains('dau trau')) {
            matched = f;
            break;
          }
          if (q.contains('yara') && nameNorm.contains('yara')) {
            matched = f;
            break;
          }
          matched ??= f;
        }
        return ParsedFertilizerSpec(
          label: matched?.name ??
              'NPK ${n.toStringAsFixed(0)}-${p.toStringAsFixed(0)}-${k.toStringAsFixed(0)}',
          nPct: matched?.nPct ?? n,
          pPct: matched?.pPct ?? p,
          kPct: matched?.kPct ?? k,
          matchedMarketFertilizer: matched,
        );
      }
    }

    // 2. Đối chiếu theo tên sản phẩm cụ thể trong `library.fertilizers`
    MarketFertilizer? bestFert;
    int bestScore = 0;
    for (final f in fertilizers) {
      final nameNorm = normalizeVietnamese(f.name);
      final idTokens = f.id.split('_').where((t) => t.length >= 3).toList();
      int score = 0;
      if (q.contains('mk 501') || q.contains('mk501')) {
        if (f.id.contains('mk501')) score += 10;
      }
      if (q.contains('mk 701') || q.contains('mk701')) {
        if (f.id.contains('mk701')) score += 10;
      }
      if (q.contains('mk 901') || q.contains('mk901')) {
        if (f.id.contains('mk901')) score += 10;
      }
      if (q.contains('yaramila complex') || q.contains('yara complex')) {
        if (f.id.contains('complex')) score += 10;
      }
      if (q.contains('yaramila winner') || q.contains('yara winner')) {
        if (f.id.contains('winner')) score += 10;
      }
      if (q.contains('calcinit') || q.contains('canxi bo')) {
        if (f.id.contains('calcinit')) score += 10;
      }
      if (q.contains('song gianh') ||
          q.contains('que lam') ||
          q.contains('huu co')) {
        if (f.id.contains('huu_co')) score += 8;
      }
      if (nameNorm.isNotEmpty && q.contains(nameNorm)) {
        score += 12;
      }
      if (score == 0) {
        int hits = 0;
        for (final tok in idTokens) {
          if (q.contains(tok)) hits++;
        }
        if (hits >= 2) score += hits * 2;
      }
      if (score > bestScore) {
        bestScore = score;
        bestFert = f;
      }
    }
    if (bestFert != null && bestScore > 0) {
      return ParsedFertilizerSpec(
        label: bestFert.name,
        nPct: bestFert.nPct,
        pPct: bestFert.pPct,
        kPct: bestFert.kPct,
        matchedMarketFertilizer: bestFert,
      );
    }

    // 3. Phân đơn phổ biến tại VN (Ure, DAP, Kali, Lân)
    if (_matchesAny(q, ['ure', 'phan dam', 'dam ure'])) {
      return const ParsedFertilizerSpec(
        label: 'Đạm Ure (46-0-0)',
        nPct: 46.0,
        pPct: 0.0,
        kPct: 0.0,
      );
    }
    if (RegExp(r'\bdap\b').hasMatch(q)) {
      return const ParsedFertilizerSpec(
        label: 'Phân DAP (18-46-0)',
        nPct: 18.0,
        pPct: 46.0,
        kPct: 0.0,
      );
    }
    if (_matchesAny(q, ['kali', 'kcl', 'mop'])) {
      return const ParsedFertilizerSpec(
        label: 'Kali đơn (0-0-60)',
        nPct: 0.0,
        pPct: 0.0,
        kPct: 60.0,
      );
    }
    if (_matchesAny(q, ['supe lan', 'super lan', 'phan lan'])) {
      return const ParsedFertilizerSpec(
        label: 'Supe Lân (0-16-0)',
        nPct: 0.0,
        pPct: 16.0,
        kPct: 0.0,
      );
    }

    // 4. Mặc định NPK 16-16-8 (ưu tiên bản ghi trong thư viện nếu có)
    MarketFertilizer? default16168;
    for (final f in fertilizers) {
      if ((f.nPct - 16.0).abs() < 0.5 &&
          (f.pPct - 16.0).abs() < 0.5 &&
          (f.kPct - 8.0).abs() < 0.5) {
        default16168 = f;
        break;
      }
    }
    return ParsedFertilizerSpec(
      label: default16168?.name ?? 'NPK 16-16-8 (mặc định)',
      nPct: default16168?.nPct ?? 16.0,
      pPct: default16168?.pPct ?? 16.0,
      kPct: default16168?.kPct ?? 8.0,
      isDefaultFormula: true,
      matchedMarketFertilizer: default16168,
    );
  }

  /// Trích xuất khối lượng phân bón (đổi chuẩn về gram) hỗ trợ `kg`, `ký`, `g/gram`, `lạng` (100g), `bao` (50kg), `nửa kg`.
  double? _parseMassGrams(String q) {
    // "nửa kg / nửa ký / nửa bao / nửa lạng"
    if (RegExp(r'\bnua\s*(?:kg|ky|ki|can)\b').hasMatch(q)) {
      return 500.0;
    }
    if (RegExp(r'\bnua\s*bao\b').hasMatch(q)) {
      return 25000.0;
    }
    if (RegExp(r'\bnua\s*lang\b').hasMatch(q)) {
      return 50.0;
    }

    final match = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(kilogam|kilogram|kg|ky|ki|lang|gram|gam|gr|g|bao|can(?=\s+(?:phan|npk|ure|dap|kali|lan)))(?![a-z0-9])',
    ).firstMatch(q);
    if (match == null) return null;

    final rawNum = match.group(1)!.replaceAll(',', '.');
    final value = double.tryParse(rawNum);
    if (value == null || value <= 0) return null;

    final unit = match.group(2)!;
    switch (unit) {
      case 'kg':
      case 'ky':
      case 'ki':
      case 'kilogam':
      case 'kilogram':
      case 'can':
        return value * 1000.0;
      case 'lang':
        return value * 100.0;
      case 'bao':
        return value * 50000.0;
      case 'g':
      case 'gr':
      case 'gam':
      case 'gram':
        return value;
      default:
        return null;
    }
  }

  double? _parseOverdoseMultiplier(String q) {
    if (_matchesAny(q, ['gap doi', 'gap 2', 'x2', 'hai lan'])) return 2.0;
    if (_matchesAny(q, ['gap ba', 'gap 3', 'x3', 'ba lan'])) return 3.0;
    final m = RegExp(r'gap\s*(\d+(?:[.,]\d+)?)').firstMatch(q);
    if (m != null) {
      final val = double.tryParse(m.group(1)!.replaceAll(',', '.'));
      if (val != null && val >= 1.2 && val <= 10.0) return val;
    }
    return null;
  }

  int _parseMissedDays(String q) {
    final weekMatch = RegExp(r'(\d+)\s*tuan').firstMatch(q);
    if (weekMatch != null) {
      final w = int.tryParse(weekMatch.group(1)!) ?? 1;
      return (w * 7).clamp(1, 60);
    }
    if (q.contains('nua tuan')) return 3;
    if (q.contains('mot tuan') || q.contains('ca tuan')) return 7;
    if (q.contains('hai tuan')) return 14;

    final dayMatch = RegExp(r'(\d+)\s*(?:ngay|hom)').firstMatch(q);
    if (dayMatch != null) {
      final d = int.tryParse(dayMatch.group(1)!) ?? 3;
      return d.clamp(1, 60);
    }

    if (q.contains('hai ngay') || q.contains('2 hom')) return 2;
    if (q.contains('ba ngay')) return 3;
    if (q.contains('bon ngay')) return 4;
    if (q.contains('nam ngay')) return 5;
    return 3;
  }

  double? _extractMeasuredPh(String q) {
    final match = RegExp(
      r'\bph\b(?:(?!\bec\b)[^\d.,;?!]){0,30}?(?<!\b(?:luong|khoi|binh|dot|lan|buoc|ngay|thang|nam)\s)(\d+(?:[.,]\d+)?)(?!\s*(?:kg|ky|ki|lang|g|gr|gam|gram|ngay|hom|tuan|cay|luong|phut|gio|ms)\b)',
    ).firstMatch(q);
    if (match == null) return null;
    final val = double.tryParse(match.group(1)!.replaceAll(',', '.'));
    if (val == null || val < 2.0 || val > 11.5) return null;
    return val;
  }

  double? _extractMeasuredEc(String q) {
    final match = RegExp(
      r'\bec\b(?:(?!\bph\b)[^\d.,;?!]){0,30}?(?<!\b(?:luong|khoi|binh|dot|lan|buoc|ngay|thang|nam)\s)(\d+(?:[.,]\d+)?)(?!\s*(?:kg|ky|ki|lang|g|gr|gam|gram|ngay|hom|tuan|cay|luong|phut|gio)\b)',
    ).firstMatch(q);
    if (match == null) return null;
    final val = double.tryParse(match.group(1)!.replaceAll(',', '.'));
    if (val == null || val < 0.05 || val > 15.0) return null;
    return val;
  }

  bool _containsTimeDurationUnit(String q) {
    return RegExp(
      r'(?:qua|hon)\s*\d+\s*(?:ngay|hom|tuan)\b',
    ).hasMatch(q);
  }

  FarmPlotBed? _detectMentionedBed(String q, List<FarmPlotBed> beds) {
    if (beds.isEmpty) return null;
    final idxMatch = RegExp(r'luong\s*(\d+)').firstMatch(q);
    if (idxMatch != null) {
      final idx = (int.tryParse(idxMatch.group(1)!) ?? 1) - 1;
      if (idx >= 0 && idx < beds.length) return beds[idx];
    }
    for (final bed in beds) {
      final bedNameNorm = normalizeVietnamese(bed.bedName);
      final cropNorm = normalizeVietnamese(bed.cropNameVi);
      if (bedNameNorm.isNotEmpty && q.contains(bedNameNorm)) return bed;
      if (cropNorm.isNotEmpty &&
          (q.contains('luong $cropNorm') ||
              q.contains('cho $cropNorm') ||
              q.contains('cay $cropNorm'))) {
        return bed;
      }
    }
    return null;
  }

  static FarmPlotBed? _resolveBedForLogging(
    String targetBedName,
    List<FarmPlotBed> beds,
  ) {
    if (beds.isEmpty) return null;
    final norm = normalizeVietnamese(targetBedName);
    if (norm.isEmpty ||
        norm == 'toan vuon' ||
        norm == 'toan_vuon' ||
        norm == 'all' ||
        norm == 'whole plot') {
      return beds.first;
    }
    final idxMatch = RegExp(r'luong\s*(\d+)').firstMatch(norm);
    if (idxMatch != null) {
      final idx = (int.tryParse(idxMatch.group(1)!) ?? 1) - 1;
      if (idx >= 0 && idx < beds.length) return beds[idx];
    }
    for (final bed in beds) {
      final bName = normalizeVietnamese(bed.bedName);
      final cName = normalizeVietnamese(bed.cropNameVi);
      if (bed.id == targetBedName ||
          (bName.isNotEmpty && (bName.contains(norm) || norm.contains(bName))) ||
          (cName.isNotEmpty && (cName.contains(norm) || norm.contains(cName)))) {
        return bed;
      }
      for (final comp in bed.companionCrops) {
        final compName = normalizeVietnamese(comp.cropNameVi);
        if (compName.isNotEmpty &&
            (compName.contains(norm) || norm.contains(compName))) {
          return bed;
        }
      }
    }
    return beds.first;
  }

  _ScopeNpkBaseline _computeScopeBaseline({
    required FarmPlot plot,
    required AiFarmReport report,
    required FarmPlotBed? targetBed,
  }) {
    final totalPlants = math.max(1, plot.totalPlants);
    final share = targetBed != null
        ? (targetBed.totalPlantsInBed / totalPlants).clamp(0.05, 1.0)
        : 1.0;

    final stageN = math.max(1.0, report.totalNGrams * share);
    final stageP = math.max(1.0, report.totalPGrams * share);
    final stageK = math.max(1.0, report.totalKGrams * share);

    return _ScopeNpkBaseline(
      stageN: stageN,
      stageP: stageP,
      stageK: stageK,
      dailyN: stageN / _defaultStageDays,
      dailyP: stageP / _defaultStageDays,
      dailyK: stageK / _defaultStageDays,
    );
  }

  String _bedDisplayLabel(FarmPlotBed? bed) {
    if (bed == null) return '';
    if (bed.bedName.trim().isNotEmpty) return bed.bedName.trim();
    return bed.cropNameVi;
  }

  static String _formatMass(double grams) {
    if (grams >= 1000.0) {
      final kg = grams / 1000.0;
      return kg == kg.roundToDouble()
          ? '${kg.toInt()} kg'
          : '${kg.toStringAsFixed(2)} kg';
    }
    return '${grams.toStringAsFixed(0)} g';
  }

  bool _matchesAny(String normalized, List<String> keywords) {
    for (final kw in keywords) {
      if (normalized.contains(kw)) return true;
    }
    return false;
  }
}

class _ScopeNpkBaseline {
  final double stageN;
  final double stageP;
  final double stageK;
  final double dailyN;
  final double dailyP;
  final double dailyK;

  const _ScopeNpkBaseline({
    required this.stageN,
    required this.stageP,
    required this.stageK,
    required this.dailyN,
    required this.dailyP,
    required this.dailyK,
  });

  double get stageTotal => stageN + stageP + stageK;
  double get dailyTotal => dailyN + dailyP + dailyK;
}
