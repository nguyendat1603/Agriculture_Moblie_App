import 'dart:math' as math;

import '../../core/utils/vietnamese_text.dart';
import '../../data/models/agri_models.dart';
import '../../data/models/farm_plot_models.dart';
import '../../presentation/state/agri_library_controller.dart';
import 'agri_ai_agent_service.dart';

/// Loại sự kiện trên lịch bón phân tự co giãn 14 ngày.
enum FeedingEventType {
  fertilize('fertilize', 'Bón thúc'),
  flushRecovery('flushRecovery', 'Tưới xả phục hồi'),
  phEcCheck('phEcCheck', 'Đo kiểm pH/EC'),
  deferredRain('deferredRain', 'Dời do mưa');

  final String code;
  final String labelVi;

  const FeedingEventType(this.code, this.labelVi);
}

/// Trạng thái thực thi & điều chỉnh của một sự kiện lịch bón.
enum FeedingEventStatus {
  scheduled('scheduled', 'Theo lịch'),
  deferred('deferred', 'Dời do mưa'),
  adjusted('adjusted', 'Điều chỉnh nắng'),
  recovery('recovery', 'Phục hồi rễ'),
  completed('completed', 'Đã hoàn thành');

  final String code;
  final String labelVi;

  const FeedingEventStatus(this.code, this.labelVi);
}

/// Mức độ tác động của thời tiết lên kế hoạch bón phân hiện tại.
enum WeatherImpactLevel {
  favorable('favorable', 'Thuận lợi'),
  extremeHeat('extremeHeat', 'Nắng gắt'),
  heavyRain('heavyRain', 'Mưa lớn');

  final String code;
  final String labelVi;

  const WeatherImpactLevel(this.code, this.labelVi);
}

/// Cửa sổ tạm ngưng bón phân đang còn hiệu lực được trích xuất từ `bed.notes`
/// (thẻ cảnh báo do `NutritionDeviationEngine` ghi lại hoặc ghi chú thủ công)
/// hoặc từ chế độ mô phỏng quá liều.
class ActivePauseWindow {
  final int originalPauseDays;
  final int remainingPauseDays;
  final DateTime loggedDate;
  final DateTime resumeDate;
  final String reason;
  final String sourceTag;
  final List<String> affectedBedNames;
  final bool isManualOverride;

  const ActivePauseWindow({
    required this.originalPauseDays,
    required this.remainingPauseDays,
    required this.loggedDate,
    required this.resumeDate,
    required this.reason,
    required this.sourceTag,
    required this.affectedBedNames,
    this.isManualOverride = false,
  });

  bool get isActive => remainingPauseDays > 0;
}

/// Một sự kiện cụ thể trong lịch bón phân & chăm sóc dinh dưỡng 14 ngày.
class FeedingScheduleEvent {
  final DateTime date;
  final int dayOffset;
  final String title;
  final String detail;
  final String recommendedTimeWindow;
  final FeedingEventType eventType;
  final FeedingEventStatus status;
  final List<String> bedNames;
  final String estimatedNpkSummary;
  final String? ecAdjustmentNote;
  final String? recommendedFertilizerName;
  final double? recommendedFertilizerGrams;
  final CareTaskType? linkedCareTask;
  final int? shiftedFromDayOffset;
  final String? weatherImpactReason;

  const FeedingScheduleEvent({
    required this.date,
    required this.dayOffset,
    required this.title,
    required this.detail,
    required this.recommendedTimeWindow,
    required this.eventType,
    required this.status,
    required this.bedNames,
    required this.estimatedNpkSummary,
    this.ecAdjustmentNote,
    this.recommendedFertilizerName,
    this.recommendedFertilizerGrams,
    this.linkedCareTask,
    this.shiftedFromDayOffset,
    this.weatherImpactReason,
  });

  bool get isToday => dayOffset == 0;
  bool get isCompleted => status == FeedingEventStatus.completed;
}

/// Kế hoạch bón phân tự co giãn 14 ngày theo thời tiết, giai đoạn cây & sự cố quá liều.
class AdaptiveFeedingPlan {
  final String plotId;
  final String plotName;
  final DateTime referenceDate;
  final int horizonDays;
  final WeatherAdvisory effectiveWeather;
  final WeatherImpactLevel weatherImpact;
  final String weatherSummary;
  final bool isWeatherSimulated;
  final ActivePauseWindow? activePause;
  final ActivePauseWindow? detectedPauseFromNotes;
  final double targetPh;
  final double targetEc;
  final double effectiveTargetEc;
  final String? ecAdjustmentNote;
  final String primaryFertilizerName;
  final String primaryFertilizerNpk;
  final double totalCycleNGrams;
  final double totalCyclePGrams;
  final double totalCycleKGrams;
  final List<FeedingScheduleEvent> events;

  const AdaptiveFeedingPlan({
    required this.plotId,
    required this.plotName,
    required this.referenceDate,
    required this.horizonDays,
    required this.effectiveWeather,
    required this.weatherImpact,
    required this.weatherSummary,
    required this.isWeatherSimulated,
    required this.activePause,
    required this.detectedPauseFromNotes,
    required this.targetPh,
    required this.targetEc,
    required this.effectiveTargetEc,
    required this.ecAdjustmentNote,
    required this.primaryFertilizerName,
    required this.primaryFertilizerNpk,
    required this.totalCycleNGrams,
    required this.totalCyclePGrams,
    required this.totalCycleKGrams,
    required this.events,
  });

  String get weatherImpactBadge => weatherImpact.labelVi;

  bool get hasActivePause => activePause != null && activePause!.isActive;

  int get remainingPauseDays => activePause?.remainingPauseDays ?? 0;

  List<FeedingScheduleEvent> get todayEvents =>
      events.where((e) => e.dayOffset == 0).toList(growable: false);

  List<FeedingScheduleEvent> get fertilizeEvents => events
      .where((e) => e.eventType == FeedingEventType.fertilize)
      .toList(growable: false);

  List<FeedingScheduleEvent> get recoveryEvents => events
      .where(
        (e) =>
            e.eventType == FeedingEventType.flushRecovery ||
            e.eventType == FeedingEventType.phEcCheck,
      )
      .toList(growable: false);

  FeedingScheduleEvent? get nextFertilizeEvent {
    for (final e in events) {
      if (e.eventType == FeedingEventType.fertilize) return e;
    }
    return null;
  }
}

class _ParsedPauseHit {
  final int originalPauseDays;
  final int remainingPauseDays;
  final DateTime loggedDate;
  final String reason;
  final String sourceTag;
  final String bedName;

  const _ParsedPauseHit({
    required this.originalPauseDays,
    required this.remainingPauseDays,
    required this.loggedDate,
    required this.reason,
    required this.sourceTag,
    required this.bedName,
  });
}

class _BedScheduleProfile {
  final FarmPlotBed bed;
  final String displayName;
  final String stageCode;
  final int intervalDays;
  final double doseMultiplier;
  final double perFeedingNGrams;
  final double perFeedingPGrams;
  final double perFeedingKGrams;

  const _BedScheduleProfile({
    required this.bed,
    required this.displayName,
    required this.stageCode,
    required this.intervalDays,
    required this.doseMultiplier,
    required this.perFeedingNGrams,
    required this.perFeedingPGrams,
    required this.perFeedingKGrams,
  });
}

class _FertilizerChoice {
  final String name;
  final String npkLabel;
  final double totalNpkPct;

  const _FertilizerChoice({
    required this.name,
    required this.npkLabel,
    required this.totalNpkPct,
  });
}

/// Dịch vụ thuần Dart (0đ, 100% offline deterministic) tạo Lịch bón phân tự co giãn 14 ngày
/// dựa trên:
/// - Giai đoạn từng luống cây (`seedling` / `vegetative` / `flowering` / `fruiting`)
/// - Định mức NPK & phân bón thị trường Việt Nam từ `AgriLibraryController` + `AgriAiAgentService.analyzePlot`
/// - Sự cố quá liều / sốc phân được `NutritionDeviationEngine` ghi vào `bed.notes` (tự động giảm dần ngày ngưng theo thời gian)
/// - Điều kiện thời tiết (mưa lớn >= 70% tự động dời lịch; nắng gắt >= 35°C dời khung giờ Khối 1/3 & pha loãng EC 10–15%)
/// - Đồng bộ trực tiếp với nhật ký chăm sóc trong ngày (`DailyCareLog`).
class AdaptiveFeedingScheduleService {
  static const int defaultHorizonDays = 14;
  static const String scenarioReal = 'real';
  static const String scenarioMild = 'mild';
  static const String scenarioHeavyRain = 'heavyRain';
  static const String scenarioExtremeSunny = 'extremeSunny';

  static const String coolWindowText =
      'Khối 1 (05:30–08:30) hoặc Khối 3 (16:00–17:30)';
  static const String standardWindowText =
      'Khối 1: Sáng sớm (06:00–08:00) hoặc Khối 3: Chiều mát (15:00–17:00)';

  static final RegExp _primaryPauseRegex = RegExp(
    r'(?:ngung\s*bon|tam\s*ngung(?:\s*bon)?|tam\s*dung(?:\s*bon)?|nghi\s*bon|ngung\s*phan|ngung\s*tuoi\s*phan)\s*(?:phan(?:\s*hoa\s*hoc)?\s*)?(?:toi\s*thieu\s*)?(?:trong\s*)?(\d{1,2})\s*ngay',
  );
  static final RegExp _bracketPauseFallbackRegex = RegExp(
    r'\[[^\]]*(?:su\s*co|qua\s*lieu|soc\s*phan|ngung)[^\]]*ngung\s*(\d{1,2})\s*ngay[^\]]*\]',
  );
  static final RegExp _isoDateRegex = RegExp(r'\b(20\d{2})-(\d{1,2})-(\d{1,2})\b');
  static final RegExp _fullVnDateRegex =
      RegExp(r'\b(\d{1,2})[/-](\d{1,2})[/-](20\d{2})\b');
  static final RegExp _shortVnDateRegex =
      RegExp(r'(?:^|[\[\s(•|,-])(\d{1,2})/(\d{1,2})(?=$|[\]\s)•|,:-])');
  static final RegExp _bracketContentRegex = RegExp(r'\[([^\]]+)\]');

  final AgriAiAgentService _aiAgentService;

  const AdaptiveFeedingScheduleService({
    AgriAiAgentService aiAgentService = const AgriAiAgentService(),
  }) : _aiAgentService = aiAgentService;

  /// Phân tích tất cả các ghi chú `bed.notes` trong mảnh vườn để tìm cửa sổ
  /// tạm ngưng bón phân đang còn hiệu lực tại [referenceDate].
  ///
  /// Hỗ trợ chính xác định dạng do `NutritionDeviationEngine.applyDeviationIncident` ghi:
  /// `⚠️ [26/12 • Bón quá liều / Sốc phân (Cao) • Ngưng bón 5 ngày] ...`
  /// cũng như các thẻ `[SỰ CỐ ... | Ngưng bón N ngày]` hoặc ghi chú tự do
  /// `ngưng bón X ngày` / `tạm ngưng X ngày`.
  ActivePauseWindow? parseActivePauseFromPlot(
    FarmPlot plot, {
    DateTime? referenceDate,
  }) {
    final refDay = _dateOnly(referenceDate ?? DateTime.now());
    final activeHits = <_ParsedPauseHit>[];

    for (var i = 0; i < plot.beds.length; i++) {
      final bed = plot.beds[i];
      if (bed.notes.trim().isEmpty) continue;
      final bedLabel = _bedDisplayName(bed, index: i);
      final lines = bed.notes.split(RegExp(r'\r?\n'));

      for (final rawLine in lines) {
        final line = rawLine.trim();
        if (line.isEmpty) continue;
        final hit = _parsePauseLine(
          line: line,
          bedName: bedLabel,
          refDay: refDay,
        );
        if (hit != null && hit.remainingPauseDays > 0) {
          activeHits.add(hit);
        }
      }
    }

    if (activeHits.isEmpty) return null;

    // Ưu tiên sự cố có số ngày tạm ngưng còn lại lớn nhất (nếu bằng nhau thì ưu tiên sự cố mới hơn).
    activeHits.sort((a, b) {
      final cmpRemain = b.remainingPauseDays.compareTo(a.remainingPauseDays);
      if (cmpRemain != 0) return cmpRemain;
      return b.loggedDate.compareTo(a.loggedDate);
    });

    final primary = activeHits.first;
    final affectedBeds = <String>[];
    for (final hit in activeHits) {
      if (!affectedBeds.contains(hit.bedName)) {
        affectedBeds.add(hit.bedName);
      }
    }

    return ActivePauseWindow(
      originalPauseDays: primary.originalPauseDays,
      remainingPauseDays: primary.remainingPauseDays,
      loggedDate: primary.loggedDate,
      resumeDate: refDay.add(Duration(days: primary.remainingPauseDays)),
      reason: primary.reason,
      sourceTag: primary.sourceTag,
      affectedBedNames: List.unmodifiable(affectedBeds),
      isManualOverride: false,
    );
  }

  /// Tạo lịch bón phân tự co giãn 14 ngày cho [plot].
  AdaptiveFeedingPlan generatePlan({
    required FarmPlot plot,
    required AgriLibraryController library,
    required WeatherAdvisory weather,
    DailyCareLog? todayCareLog,
    DateTime? referenceDate,
    int? overridePauseDays,
    String? simulatedWeatherScenario,
    int horizonDays = defaultHorizonDays,
  }) {
    final refDay = _dateOnly(referenceDate ?? DateTime.now());
    final safeHorizon = horizonDays.clamp(7, 30);
    final effectiveTodayLog =
        todayCareLog ?? plot.careLogForDate(FarmPlot.todayDateKey(refDay));

    // 1. Áp dụng thời tiết thực tế hoặc thời tiết giả lập để xem trước độ co giãn
    final (effectiveWeather, isWeatherSimulated) = _resolveWeather(
      actualWeather: weather,
      simulatedScenario: simulatedWeatherScenario,
    );

    final bool isHeavyRain = effectiveWeather.rainProbabilityPct >= 70 ||
        effectiveWeather.recommendedWeatherScenario == scenarioHeavyRain;
    final bool isExtremeHeat = !isHeavyRain &&
        (effectiveWeather.recommendedWeatherScenario == scenarioExtremeSunny ||
            effectiveWeather.temperatureC >= 35.0);

    final WeatherImpactLevel weatherImpact = isHeavyRain
        ? WeatherImpactLevel.heavyRain
        : (isExtremeHeat
            ? WeatherImpactLevel.extremeHeat
            : WeatherImpactLevel.favorable);

    // 2. Phân tích cửa sổ tạm ngưng từ bed.notes + hỗ trợ overridePauseDays
    final detectedPause = parseActivePauseFromPlot(
      plot,
      referenceDate: refDay,
    );
    final ActivePauseWindow? activePause = _resolveActivePause(
      plot: plot,
      refDay: refDay,
      detectedPause: detectedPause,
      overridePauseDays: overridePauseDays,
    );
    final int pauseDays = activePause?.remainingPauseDays ?? 0;

    // 3. Phân tích nông học toàn vườn bằng AgriAiAgentService (luôn dùng Khối 1 ban ngày để lấy pH*/EC* mục tiêu)
    final report = _aiAgentService.analyzePlot(
      plot: plot,
      library: library,
      weather: effectiveWeather,
      timeBlockIndex: 1,
    );
    final opt = report.optimizationResult;
    final double targetPh = _round2(
      opt.singleBarycenter.ph > 0
          ? opt.singleBarycenter.ph
          : (opt.euclideanMean.ph > 0 ? opt.euclideanMean.ph : 6.0),
    );
    final double targetEc = _round2(
      opt.singleBarycenter.ec > 0
          ? opt.singleBarycenter.ec
          : (opt.euclideanMean.ec > 0 ? opt.euclideanMean.ec : 1.5),
    );
    final double effectiveTargetEc = isExtremeHeat
        ? _round2((targetEc * 0.88).clamp(0.4, targetEc))
        : targetEc;
    final String? planEcNote = isExtremeHeat
        ? 'Nắng gắt ${effectiveWeather.temperatureC.toStringAsFixed(1)}°C: pha loãng EC giảm 12% '
            '(từ ${targetEc.toStringAsFixed(2)} xuống ${effectiveTargetEc.toStringAsFixed(2)} mS/cm) '
            'và chỉ tưới phân vào $coolWindowText.'
        : null;

    final primaryFert = _pickPrimaryFertilizer(
      report: report,
      library: library,
      stageCodes: plot.beds.map((b) => b.stageCode).toSet(),
    );

    final String weatherSummary = _buildWeatherSummary(
      weather: effectiveWeather,
      impact: weatherImpact,
      isSimulated: isWeatherSimulated,
    );

    if (plot.beds.isEmpty) {
      return AdaptiveFeedingPlan(
        plotId: plot.id,
        plotName: plot.name,
        referenceDate: refDay,
        horizonDays: safeHorizon,
        effectiveWeather: effectiveWeather,
        weatherImpact: weatherImpact,
        weatherSummary: weatherSummary,
        isWeatherSimulated: isWeatherSimulated,
        activePause: activePause,
        detectedPauseFromNotes: detectedPause,
        targetPh: targetPh,
        targetEc: targetEc,
        effectiveTargetEc: effectiveTargetEc,
        ecAdjustmentNote: planEcNote,
        primaryFertilizerName: primaryFert.name,
        primaryFertilizerNpk: primaryFert.npkLabel,
        totalCycleNGrams: report.totalNGrams,
        totalCyclePGrams: report.totalPGrams,
        totalCycleKGrams: report.totalKGrams,
        events: const [],
      );
    }

    // 4. Lập hồ sơ chu kỳ bón cơ sở cho từng luống theo giai đoạn sinh trưởng
    final bedProfiles = _buildBedProfiles(
      plot: plot,
      library: library,
    );
    final allBedNames =
        bedProfiles.map((p) => p.displayName).toList(growable: false);

    final int rainDeferDays =
        isHeavyRain ? (effectiveWeather.rainProbabilityPct >= 80 ? 2 : 1) : 0;
    final int firstFertilizeOffset = pauseDays > 0
        ? math.max(pauseDays, rainDeferDays)
        : (isHeavyRain ? rainDeferDays : 0);

    final events = <FeedingScheduleEvent>[];

    // 5A. Giai đoạn tạm ngưng do sự cố quá liều / lệch dinh dưỡng
    if (pauseDays > 0 && activePause != null) {
      final int visiblePauseEnd = math.min(pauseDays, safeHorizon);
      final affectedNames = activePause.affectedBedNames.isNotEmpty
          ? activePause.affectedBedNames
          : allBedNames;
      final resumeStr = _formatDayMonth(activePause.resumeDate);

      for (int d = 0; d < visiblePauseEnd; d++) {
        final date = refDay.add(Duration(days: d));
        final daysLeft = pauseDays - d;
        final isLastPauseDay = d == visiblePauseEnd - 1;

        if (d == 0) {
          events.add(
            FeedingScheduleEvent(
              date: date,
              dayOffset: d,
              title: isHeavyRain
                  ? 'Khơi rãnh thoát nước & xả loãng muối phân'
                  : 'Tưới xả loãng nước sạch lần 1 (Phục hồi sốc phân)',
              detail:
                  'Đang tạm ngưng bón phân (còn $daysLeft ngày — dự kiến bón lại $resumeStr) do: '
                  '${activePause.reason}. '
                  '${isHeavyRain ? 'Mưa lớn (${effectiveWeather.rainProbabilityPct}%) hỗ trợ rửa muối tự nhiên — ưu tiên thoát nước chống úng và tuyệt đối không bón thêm phân.' : 'Tưới nước sạch gấp 1,5–2 lần bình thường để đẩy muối dư khỏi vùng rễ, đưa EC về ≤ ${targetEc.toStringAsFixed(2)} mS/cm.'}',
              recommendedTimeWindow: isExtremeHeat
                  ? coolWindowText
                  : 'Khối 1: Sáng sớm (05:30–08:30)',
              eventType: FeedingEventType.flushRecovery,
              status: effectiveTodayLog.wateringDone
                  ? FeedingEventStatus.completed
                  : FeedingEventStatus.recovery,
              bedNames: affectedNames,
              estimatedNpkSummary:
                  '0 g NPK • Ngưng hoàn toàn phân hóa học (Còn $daysLeft ngày)',
              ecAdjustmentNote:
                  'Không châm phân — chỉ xả nước sạch (EC nước nguồn < 0.5 mS/cm).',
              linkedCareTask: CareTaskType.watering,
            ),
          );

          events.add(
            FeedingScheduleEvent(
              date: date,
              dayOffset: d,
              title: 'Đo kiểm pH & EC vùng rễ sau xả',
              detail:
                  'Kiểm tra lại pH và EC đất/giá thể sau khi xả nước 2–3 giờ. '
                  'Ngưỡng phục hồi an toàn của vườn là pH* ${targetPh.toStringAsFixed(2)} và EC* ≤ ${targetEc.toStringAsFixed(2)} mS/cm.',
              recommendedTimeWindow: 'Sau tưới xả 2–3 giờ (Khối 1 hoặc Khối 3)',
              eventType: FeedingEventType.phEcCheck,
              status: effectiveTodayLog.phEcCheckDone
                  ? FeedingEventStatus.completed
                  : FeedingEventStatus.recovery,
              bedNames: affectedNames,
              estimatedNpkSummary:
                  'Mục tiêu an toàn: pH* ${targetPh.toStringAsFixed(2)} · EC* ≤ ${targetEc.toStringAsFixed(2)} mS/cm',
              linkedCareTask: CareTaskType.phEcCheck,
            ),
          );
        } else if (isLastPauseDay) {
          events.add(
            FeedingScheduleEvent(
              date: date,
              dayOffset: d,
              title: 'Đo kiểm pH/EC xác nhận an toàn trước khi bón lại',
              detail:
                  'Ngày cuối cùng của chu kỳ tạm ngưng. Đo lại EC ≤ ${targetEc.toStringAsFixed(2)} mS/cm '
                  'và quan sát lá non không còn cháy mép để mở lại lịch bón phục hồi vào ngày mai ($resumeStr).',
              recommendedTimeWindow: 'Khối 1: Sáng sớm (06:00–08:00)',
              eventType: FeedingEventType.phEcCheck,
              status: FeedingEventStatus.recovery,
              bedNames: affectedNames,
              estimatedNpkSummary:
                  'Xác nhận EC ≤ ${targetEc.toStringAsFixed(2)} mS/cm trước khi bón lại',
              linkedCareTask: CareTaskType.phEcCheck,
            ),
          );
        } else if (d.isOdd) {
          events.add(
            FeedingScheduleEvent(
              date: date,
              dayOffset: d,
              title: 'Tưới xả loãng duy trì & theo dõi đầu rễ',
              detail:
                  'Tiếp tục tưới nước sạch nhẹ đều để rửa tồn dư muối khoáng trong vùng rễ (còn $daysLeft ngày ngưng phân). '
                  'Quan sát đầu rễ tơ và mép lá non vào sáng sớm.',
              recommendedTimeWindow: isExtremeHeat
                  ? coolWindowText
                  : 'Khối 1: Sáng sớm (05:30–08:30)',
              eventType: FeedingEventType.flushRecovery,
              status: FeedingEventStatus.recovery,
              bedNames: affectedNames,
              estimatedNpkSummary:
                  '0 g NPK • Tưới nước sạch xả muối (Còn $daysLeft ngày)',
              linkedCareTask: CareTaskType.watering,
            ),
          );
        } else {
          events.add(
            FeedingScheduleEvent(
              date: date,
              dayOffset: d,
              title: 'Đo theo dõi pH & EC giữa kỳ tạm ngưng',
              detail:
                  'Đánh giá tốc độ hạ EC vùng rễ sau các đợt tưới xả (còn $daysLeft ngày ngưng phân). '
                  'Giữ ẩm đều, không để đất khô kiệt làm tăng áp suất thẩm thấu.',
              recommendedTimeWindow: 'Khối 3: Chiều mát (15:30–17:00)',
              eventType: FeedingEventType.phEcCheck,
              status: FeedingEventStatus.recovery,
              bedNames: affectedNames,
              estimatedNpkSummary:
                  'Ngưỡng đích: pH* ${targetPh.toStringAsFixed(2)} · EC* ≤ ${targetEc.toStringAsFixed(2)} mS/cm',
              linkedCareTask: CareTaskType.phEcCheck,
            ),
          );
        }
      }
    } else if (isHeavyRain) {
      // 5B. Không có tạm ngưng quá liều nhưng mưa lớn >= 70% -> Dời đợt bón hôm nay sang +1/+2 ngày
      final totalDay0N =
          bedProfiles.fold<double>(0.0, (s, b) => s + b.perFeedingNGrams);
      final totalDay0P =
          bedProfiles.fold<double>(0.0, (s, b) => s + b.perFeedingPGrams);
      final totalDay0K =
          bedProfiles.fold<double>(0.0, (s, b) => s + b.perFeedingKGrams);
      final targetDateStr =
          _formatDayMonth(refDay.add(Duration(days: rainDeferDays)));

      events.add(
        FeedingScheduleEvent(
          date: refDay,
          dayOffset: 0,
          title:
              'Tạm hoãn bón phân do mưa lớn (${effectiveWeather.rainProbabilityPct}%)',
          detail:
              'Dời lịch tránh mưa lớn rửa trôi phân — đã tự động đẩy đợt bón thúc sang +$rainDeferDays ngày ($targetDateStr) '
              'để tránh thất thoát Đạm (N), Kali (K) và nguy cơ ngập úng rễ.',
          recommendedTimeWindow: 'Tạm ngưng bón phân • Khơi rãnh thoát nước',
          eventType: FeedingEventType.deferredRain,
          status: FeedingEventStatus.deferred,
          bedNames: allBedNames,
          estimatedNpkSummary:
              'Bảo toàn định mức (dời sang $targetDateStr): ${_formatNpkBrief(totalDay0N, totalDay0P, totalDay0K)}',
          shiftedFromDayOffset: 0,
          weatherImpactReason:
              'Mưa lớn (${effectiveWeather.rainProbabilityPct}%) — tự động dời lịch +$rainDeferDays ngày.',
        ),
      );

      events.add(
        FeedingScheduleEvent(
          date: refDay,
          dayOffset: 0,
          title: 'Đo kiểm pH & EC sau mưa lớn',
          detail:
              'Nước mưa có tính axit nhẹ và dễ làm loãng dinh dưỡng vùng rễ. '
              'Kiểm tra nhanh pH/EC sau mưa để hiệu chỉnh chính xác cho đợt bón ngày $targetDateStr.',
          recommendedTimeWindow: 'Sau khi tạnh mưa (Khối 1 hoặc Khối 3)',
          eventType: FeedingEventType.phEcCheck,
          status: effectiveTodayLog.phEcCheckDone
              ? FeedingEventStatus.completed
              : FeedingEventStatus.scheduled,
          bedNames: allBedNames,
          estimatedNpkSummary:
              'Ngưỡng chuẩn vườn: pH* ${targetPh.toStringAsFixed(2)} · EC* ${targetEc.toStringAsFixed(2)} mS/cm',
          linkedCareTask: CareTaskType.phEcCheck,
        ),
      );
    }

    // 6. Gom nhóm các mốc bón thúc toàn vườn theo chu kỳ giai đoạn từng luống
    final Map<int, List<_BedScheduleProfile>> fertilizeBuckets = {};
    if (firstFertilizeOffset < safeHorizon) {
      for (final profile in bedProfiles) {
        for (int offset = firstFertilizeOffset;
            offset < safeHorizon;
            offset += profile.intervalDays) {
          fertilizeBuckets.putIfAbsent(offset, () => []).add(profile);
        }
      }
    }

    final sortedFertOffsets = fertilizeBuckets.keys.toList()..sort();
    for (final offset in sortedFertOffsets) {
      final bedsDue = fertilizeBuckets[offset]!;
      final bool isPostPauseResume =
          pauseDays > 0 && offset == firstFertilizeOffset;
      final bool isRainRescheduled =
          pauseDays == 0 && isHeavyRain && offset == firstFertilizeOffset;
      final double recoveryScale = isPostPauseResume ? 0.80 : 1.0;

      final double doseN =
          bedsDue.fold<double>(0.0, (s, b) => s + b.perFeedingNGrams) *
              recoveryScale;
      final double doseP =
          bedsDue.fold<double>(0.0, (s, b) => s + b.perFeedingPGrams) *
              recoveryScale;
      final double doseK =
          bedsDue.fold<double>(0.0, (s, b) => s + b.perFeedingKGrams) *
              recoveryScale;

      final stageSet = bedsDue.map((b) => b.stageCode).toSet();
      final fertChoice = _pickPrimaryFertilizer(
        report: report,
        library: library,
        stageCodes: stageSet,
      );
      final double productGrams = _estimateProductGrams(
        nGrams: doseN,
        pGrams: doseP,
        kGrams: doseK,
        totalNpkPct: fertChoice.totalNpkPct,
      );

      final bool applyHeatAdjust =
          isExtremeHeat && (offset <= 4 || isWeatherSimulated);
      final bool isDoneToday =
          offset == 0 && effectiveTodayLog.fertilizingDone;

      final FeedingEventStatus status;
      if (isDoneToday) {
        status = FeedingEventStatus.completed;
      } else if (applyHeatAdjust) {
        status = FeedingEventStatus.adjusted;
      } else {
        status = FeedingEventStatus.scheduled;
      }

      final String timeWindow =
          applyHeatAdjust ? coolWindowText : standardWindowText;

      final String? eventEcNote;
      if (applyHeatAdjust) {
        eventEcNote =
            'Pha loãng EC giảm 12% (còn ${effectiveTargetEc.toStringAsFixed(2)} mS/cm '
            'thay vì ${targetEc.toStringAsFixed(2)} mS/cm) để chống cháy rễ khi nắng ${effectiveWeather.temperatureC.toStringAsFixed(0)}°C.';
      } else if (isPostPauseResume) {
        eventEcNote =
            'Mở lại lịch bón sau tạm ngưng với 80% liều chuẩn, kiểm soát EC ≤ ${targetEc.toStringAsFixed(2)} mS/cm.';
      } else {
        eventEcNote = null;
      }

      final String title = _buildFertilizeTitle(
        bedsDue: bedsDue,
        totalBedCount: bedProfiles.length,
        isPostPauseResume: isPostPauseResume,
        isRainRescheduled: isRainRescheduled,
        isHeatAdjusted: applyHeatAdjust,
      );

      final String detail = _buildFertilizeDetail(
        bedsDue: bedsDue,
        fertChoice: fertChoice,
        productGrams: productGrams,
        targetPh: targetPh,
        effectiveEc: applyHeatAdjust ? effectiveTargetEc : targetEc,
        isPostPauseResume: isPostPauseResume,
        isRainRescheduled: isRainRescheduled,
        rainDeferDays: rainDeferDays,
        isHeatAdjusted: applyHeatAdjust,
        temperatureC: effectiveWeather.temperatureC,
      );

      final npkSummary =
          '${_formatNpkBrief(doseN, doseP, doseK)} • ~${_formatMass(productGrams)} ${fertChoice.name}';

      events.add(
        FeedingScheduleEvent(
          date: refDay.add(Duration(days: offset)),
          dayOffset: offset,
          title: title,
          detail: detail,
          recommendedTimeWindow: timeWindow,
          eventType: FeedingEventType.fertilize,
          status: status,
          bedNames: bedsDue.map((b) => b.displayName).toList(growable: false),
          estimatedNpkSummary: npkSummary,
          ecAdjustmentNote: eventEcNote,
          recommendedFertilizerName: fertChoice.name,
          recommendedFertilizerGrams: _round1(productGrams),
          linkedCareTask: CareTaskType.fertilizing,
          shiftedFromDayOffset:
              (isPostPauseResume || isRainRescheduled) ? 0 : null,
          weatherImpactReason: applyHeatAdjust
              ? 'Nắng gắt ${effectiveWeather.temperatureC.toStringAsFixed(0)}°C — ưu tiên Khối 1/Khối 3 & hạ EC 12%.'
              : (isRainRescheduled
                  ? 'Đợt bón được tự động dời +$rainDeferDays ngày sau mưa lớn.'
                  : null),
        ),
      );
    }

    // 7. Bổ sung mốc đo kiểm pH/EC định kỳ (hôm nay nếu chưa có sự kiện pH/EC + mỗi ~5 ngày trên ngày trống)
    final hasTodayPhEc = events.any(
      (e) => e.dayOffset == 0 && e.eventType == FeedingEventType.phEcCheck,
    );
    if (!hasTodayPhEc) {
      events.add(
        FeedingScheduleEvent(
          date: refDay,
          dayOffset: 0,
          title: 'Kiểm tra pH & EC bể pha trước khi tưới phân',
          detail:
              'Đo nhanh dung dịch tại bể trung tâm 100 để đảm bảo khớp mục tiêu '
              'pH* ${targetPh.toStringAsFixed(2)} và EC* ${effectiveTargetEc.toStringAsFixed(2)} mS/cm trước khi mở van.',
          recommendedTimeWindow: isExtremeHeat
              ? coolWindowText
              : 'Trước khi pha bón (Khối 1 hoặc Khối 3)',
          eventType: FeedingEventType.phEcCheck,
          status: effectiveTodayLog.phEcCheckDone
              ? FeedingEventStatus.completed
              : FeedingEventStatus.scheduled,
          bedNames: allBedNames,
          estimatedNpkSummary:
              'Mục tiêu bể pha: pH* ${targetPh.toStringAsFixed(2)} · EC* ${effectiveTargetEc.toStringAsFixed(2)} mS/cm',
          ecAdjustmentNote: planEcNote,
          linkedCareTask: CareTaskType.phEcCheck,
        ),
      );
    }

    final occupiedDays = events.map((e) => e.dayOffset).toSet();
    int lastCheckDay = 0;
    for (final e in events) {
      if (e.eventType == FeedingEventType.phEcCheck &&
          e.dayOffset > lastCheckDay) {
        lastCheckDay = e.dayOffset;
      }
    }
    for (int d = math.max(pauseDays + 1, 2); d < safeHorizon; d++) {
      if (occupiedDays.contains(d)) continue;
      if (d - lastCheckDay >= 5) {
        events.add(
          FeedingScheduleEvent(
            date: refDay.add(Duration(days: d)),
            dayOffset: d,
            title: 'Đo kiểm pH & EC định kỳ giữa chu kỳ',
            detail:
                'Kiểm tra độ ổn định vùng rễ giữa các kỳ bón thúc, tránh tích tụ muối vượt ngưỡng '
                'EC* ${targetEc.toStringAsFixed(2)} mS/cm trên các luống nhạy cảm.',
            recommendedTimeWindow: 'Khối 1: Sáng sớm (06:00–08:00)',
            eventType: FeedingEventType.phEcCheck,
            status: FeedingEventStatus.scheduled,
            bedNames: allBedNames,
            estimatedNpkSummary:
                'Mục tiêu vườn: pH* ${targetPh.toStringAsFixed(2)} · EC* ${targetEc.toStringAsFixed(2)} mS/cm',
            linkedCareTask: CareTaskType.phEcCheck,
          ),
        );
        occupiedDays.add(d);
        lastCheckDay = d;
      }
    }

    // 8. Sắp xếp theo thứ tự ngày và độ ưu tiên trong ngày
    events.sort((a, b) {
      final cmpDay = a.dayOffset.compareTo(b.dayOffset);
      if (cmpDay != 0) return cmpDay;
      return _eventTypePriority(a.eventType)
          .compareTo(_eventTypePriority(b.eventType));
    });

    return AdaptiveFeedingPlan(
      plotId: plot.id,
      plotName: plot.name,
      referenceDate: refDay,
      horizonDays: safeHorizon,
      effectiveWeather: effectiveWeather,
      weatherImpact: weatherImpact,
      weatherSummary: weatherSummary,
      isWeatherSimulated: isWeatherSimulated,
      activePause: activePause,
      detectedPauseFromNotes: detectedPause,
      targetPh: targetPh,
      targetEc: targetEc,
      effectiveTargetEc: effectiveTargetEc,
      ecAdjustmentNote: planEcNote,
      primaryFertilizerName: primaryFert.name,
      primaryFertilizerNpk: primaryFert.npkLabel,
      totalCycleNGrams: report.totalNGrams,
      totalCyclePGrams: report.totalPGrams,
      totalCycleKGrams: report.totalKGrams,
      events: List.unmodifiable(events),
    );
  }

  // ---------------------------------------------------------------------------
  // Internal helpers
  // ---------------------------------------------------------------------------

  _ParsedPauseHit? _parsePauseLine({
    required String line,
    required String bedName,
    required DateTime refDay,
  }) {
    final normalized = normalizeVietnamese(line);
    final match = _primaryPauseRegex.firstMatch(normalized) ??
        _bracketPauseFallbackRegex.firstMatch(normalized);
    if (match == null) return null;

    final pauseDays = int.tryParse(match.group(1) ?? '');
    if (pauseDays == null || pauseDays <= 0) return null;
    final safePause = pauseDays.clamp(1, 30);

    final loggedDate = _extractLoggedDate(line, refDay) ?? refDay;
    final elapsed = refDay.difference(loggedDate).inDays;
    final effectiveElapsed = elapsed < 0 ? 0 : elapsed;
    final remaining = safePause - effectiveElapsed;
    if (remaining <= 0) return null;

    return _ParsedPauseHit(
      originalPauseDays: safePause,
      remainingPauseDays: remaining,
      loggedDate: loggedDate,
      reason: _extractCleanReason(line),
      sourceTag: line,
      bedName: bedName,
    );
  }

  DateTime? _extractLoggedDate(String line, DateTime refDay) {
    final iso = _isoDateRegex.firstMatch(line);
    if (iso != null) {
      return _validDate(
        int.parse(iso.group(1)!),
        int.parse(iso.group(2)!),
        int.parse(iso.group(3)!),
      );
    }

    final fullVn = _fullVnDateRegex.firstMatch(line);
    if (fullVn != null) {
      return _validDate(
        int.parse(fullVn.group(3)!),
        int.parse(fullVn.group(2)!),
        int.parse(fullVn.group(1)!),
      );
    }

    // Ưu tiên trích xuất dd/MM trong khung [...] chuẩn của NutritionDeviationEngine
    final bracket = _bracketContentRegex.firstMatch(line);
    final shortTarget = bracket?.group(1) ?? line;
    final shortMatch = _shortVnDateRegex.firstMatch(shortTarget) ??
        _shortVnDateRegex.firstMatch(line);
    if (shortMatch != null) {
      final day = int.tryParse(shortMatch.group(1) ?? '');
      final month = int.tryParse(shortMatch.group(2) ?? '');
      if (day != null && month != null) {
        final thisYear = _validDate(refDay.year, month, day);
        if (thisYear != null) {
          if (thisYear.isAfter(refDay.add(const Duration(days: 7)))) {
            return _validDate(refDay.year - 1, month, day) ?? thisYear;
          }
          return thisYear;
        }
      }
    }

    return null;
  }

  DateTime? _validDate(int year, int month, int day) {
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final dt = DateTime(year, month, day);
    if (dt.year != year || dt.month != month || dt.day != day) return null;
    return dt;
  }

  String _extractCleanReason(String rawLine) {
    var cleaned = rawLine
        .replaceAll('⚠️', '')
        .replaceAll('🚨', '')
        .replaceAll('⏸️', '')
        .trim();
    if (cleaned.startsWith('[') && cleaned.contains(']')) {
      final endIdx = cleaned.indexOf(']');
      final inside = cleaned.substring(1, endIdx).trim();
      final after = cleaned.substring(endIdx + 1).trim();
      final parts = inside
          .split(RegExp(r'[•|]'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .where((e) => !RegExp(r'^\d{1,2}/\d{1,2}(?:/\d{4})?$').hasMatch(e))
          .where((e) => !RegExp(r'^20\d{2}-\d{1,2}-\d{1,2}$').hasMatch(e))
          .toList();
      final header = parts.join(' • ');
      if (header.isNotEmpty && after.isNotEmpty) {
        cleaned = '$header — $after';
      } else if (header.isNotEmpty) {
        cleaned = header;
      } else if (after.isNotEmpty) {
        cleaned = after;
      }
    }
    if (cleaned.length > 140) {
      return '${cleaned.substring(0, 137)}...';
    }
    return cleaned.isNotEmpty ? cleaned : 'Sự cố quá liều / sốc phân bón';
  }

  ActivePauseWindow? _resolveActivePause({
    required FarmPlot plot,
    required DateTime refDay,
    required ActivePauseWindow? detectedPause,
    required int? overridePauseDays,
  }) {
    if (overridePauseDays == null) {
      return detectedPause;
    }
    if (overridePauseDays <= 0) {
      return null;
    }
    final safeDays = overridePauseDays.clamp(1, 30);
    final affected = detectedPause != null &&
            detectedPause.affectedBedNames.isNotEmpty
        ? detectedPause.affectedBedNames
        : [
            for (var i = 0; i < plot.beds.length; i++)
              _bedDisplayName(plot.beds[i], index: i),
          ];
    return ActivePauseWindow(
      originalPauseDays: safeDays,
      remainingPauseDays: safeDays,
      loggedDate: refDay,
      resumeDate: refDay.add(Duration(days: safeDays)),
      reason: detectedPause != null
          ? '${detectedPause.reason} (Đang xem trước tạm ngưng $safeDays ngày)'
          : 'Xem trước tạm ngưng bón phân do sự cố quá liều / sốc EC ($safeDays ngày)',
      sourceTag: detectedPause?.sourceTag ??
          '[MÔ PHỎNG | Ngưng bón $safeDays ngày]',
      affectedBedNames: List.unmodifiable(affected),
      isManualOverride: true,
    );
  }

  (WeatherAdvisory, bool) _resolveWeather({
    required WeatherAdvisory actualWeather,
    required String? simulatedScenario,
  }) {
    final normalized = simulatedScenario?.trim() ?? '';
    if (normalized.isEmpty || normalized == scenarioReal) {
      return (actualWeather, false);
    }

    switch (normalized) {
      case scenarioHeavyRain:
        return (
          WeatherAdvisory(
            locationName: actualWeather.locationName,
            temperatureC: 24.0,
            humidityPct: 92,
            windSpeedKmh: 18.5,
            rainProbabilityPct: 85,
            conditionVi: 'Mưa lớn kéo dài (Giả lập)',
            sprayStatus: 'Không nên phun',
            sprayLevel: 'bad',
            sprayAdvice:
                'Mưa lớn >80% dễ rửa trôi phân bón — tự động dời lịch bón thúc.',
            fungalRiskLevel: 'Cao',
            fungalAlert:
                'Ẩm độ cao sau mưa, cần khơi rãnh thoát nước và theo dõi nấm bệnh.',
            recommendedWeatherScenario: scenarioHeavyRain,
            isLiveOpenMeteo: false,
          ),
          true,
        );
      case scenarioExtremeSunny:
        return (
          WeatherAdvisory(
            locationName: actualWeather.locationName,
            temperatureC: 37.0,
            humidityPct: 45,
            windSpeedKmh: 11.0,
            rainProbabilityPct: 10,
            conditionVi: 'Nắng nóng gay gắt 37°C (Giả lập)',
            sprayStatus: 'Cân nhắc',
            sprayLevel: 'caution',
            sprayAdvice:
                'Nắng gắt 37°C — chỉ tưới phân vào Khối 1 (05:30–08:30) hoặc Khối 3 (16:00–17:30) và hạ EC 10–15%.',
            fungalRiskLevel: 'Thấp',
            fungalAlert:
                'Trời khô nóng, ưu tiên giữ ẩm vùng rễ và chống sốc nhiệt.',
            recommendedWeatherScenario: scenarioExtremeSunny,
            isLiveOpenMeteo: false,
          ),
          true,
        );
      case scenarioMild:
        return (
          WeatherAdvisory(
            locationName: actualWeather.locationName,
            temperatureC: 25.0,
            humidityPct: 68,
            windSpeedKmh: 7.5,
            rainProbabilityPct: 15,
            conditionVi: 'Thời tiết thuận lợi, nắng dịu (Giả lập)',
            sprayStatus: 'Thuận lợi',
            sprayLevel: 'good',
            sprayAdvice:
                'Thời tiết êm dịu, thích hợp để bón thúc và tưới dinh dưỡng đúng lịch.',
            fungalRiskLevel: 'Thấp',
            fungalAlert: 'Nguy cơ nấm thấp, duy trì kiểm tra ẩm độ sáng sớm.',
            recommendedWeatherScenario: scenarioMild,
            isLiveOpenMeteo: false,
          ),
          true,
        );
      default:
        return (actualWeather, false);
    }
  }

  List<_BedScheduleProfile> _buildBedProfiles({
    required FarmPlot plot,
    required AgriLibraryController library,
  }) {
    final profiles = <_BedScheduleProfile>[];
    for (var i = 0; i < plot.beds.length; i++) {
      final bed = plot.beds[i];
      final intervalDays = _intervalForStage(bed.stageCode);
      final doseMultiplier = bed.stageCode == 'seedling' ? 0.75 : 1.0;

      double cycleN = 0.0;
      double cycleP = 0.0;
      double cycleK = 0.0;

      for (final entry in bed.allCrops) {
        final crop = library.findCropById(entry.cropId);
        final stage = _findCropStage(crop, entry.stageCode);
        cycleN += (stage?.nGramPerPlant ?? 1.2) * entry.plantCount;
        cycleP += (stage?.pGramPerPlant ?? 0.8) * entry.plantCount;
        cycleK += (stage?.kGramPerPlant ?? 1.0) * entry.plantCount;
      }

      final double feedingsIn14Days = 14.0 / intervalDays;
      profiles.add(
        _BedScheduleProfile(
          bed: bed,
          displayName: _bedDisplayName(bed, index: i),
          stageCode: bed.stageCode,
          intervalDays: intervalDays,
          doseMultiplier: doseMultiplier,
          perFeedingNGrams: (cycleN / feedingsIn14Days) * doseMultiplier,
          perFeedingPGrams: (cycleP / feedingsIn14Days) * doseMultiplier,
          perFeedingKGrams: (cycleK / feedingsIn14Days) * doseMultiplier,
        ),
      );
    }
    return profiles;
  }

  int _intervalForStage(String stageCode) {
    switch (stageCode) {
      case 'flowering':
      case 'fruiting':
        return 4;
      case 'seedling':
      case 'vegetative':
      default:
        return 5;
    }
  }

  AgriCropStage? _findCropStage(AgriCrop? crop, String stageCode) {
    if (crop == null || crop.stages.isEmpty) return null;
    for (final s in crop.stages) {
      if (s.stageCode == stageCode) return s;
    }
    return crop.stages.first;
  }

  _FertilizerChoice _pickPrimaryFertilizer({
    required AiFarmReport report,
    required AgriLibraryController library,
    required Set<String> stageCodes,
  }) {
    // 1. Ưu tiên phân bón từ báo cáo AI khớp giai đoạn các luống đến kỳ bón
    for (final rec in report.fertilizerRecommendations) {
      final f = rec.fertilizer;
      final sumPct = f.nPct + f.pPct + f.kPct;
      if (sumPct <= 0) continue;
      if (stageCodes.isEmpty ||
          f.suitableStages.any((s) => stageCodes.contains(s))) {
        return _FertilizerChoice(
          name: f.name,
          npkLabel: f.npkLabel,
          totalNpkPct: sumPct,
        );
      }
    }

    // 2. Lấy phân bón phù hợp từ thư viện VN
    for (final stage in stageCodes) {
      final matches = library.fertilizersForStage(stage);
      for (final f in matches) {
        final sumPct = f.nPct + f.pPct + f.kPct;
        if (sumPct > 0) {
          return _FertilizerChoice(
            name: f.name,
            npkLabel: f.npkLabel,
            totalNpkPct: sumPct,
          );
        }
      }
    }

    if (report.fertilizerRecommendations.isNotEmpty) {
      final f = report.fertilizerRecommendations.first.fertilizer;
      final sumPct = f.nPct + f.pPct + f.kPct;
      return _FertilizerChoice(
        name: f.name,
        npkLabel: f.npkLabel,
        totalNpkPct: sumPct > 0 ? sumPct : 45.0,
      );
    }

    // 3. Fallback chuẩn thị trường Việt Nam khi thư viện chưa tải xong
    if (stageCodes.contains('fruiting')) {
      return const _FertilizerChoice(
        name: 'YaraMila Complex 12-11-18 + TE',
        npkLabel: '12-11-18 + TE',
        totalNpkPct: 41.0,
      );
    }
    if (stageCodes.contains('flowering')) {
      return const _FertilizerChoice(
        name: 'Đầu Trâu NPK 20-20-15 + TE',
        npkLabel: '20-20-15 + TE',
        totalNpkPct: 55.0,
      );
    }
    if (stageCodes.contains('seedling') && stageCodes.length == 1) {
      return const _FertilizerChoice(
        name: 'Đầu Trâu NPK 16-16-8 + 13S (pha loãng)',
        npkLabel: '16-16-8',
        totalNpkPct: 40.0,
      );
    }
    return const _FertilizerChoice(
      name: 'Đầu Trâu NPK 30-10-10 + TE',
      npkLabel: '30-10-10 + TE',
      totalNpkPct: 50.0,
    );
  }

  double _estimateProductGrams({
    required double nGrams,
    required double pGrams,
    required double kGrams,
    required double totalNpkPct,
  }) {
    final totalPureNpk = nGrams + pGrams + kGrams;
    if (totalPureNpk <= 0) return 0.0;
    final pct = totalNpkPct > 0 ? totalNpkPct : 45.0;
    return (totalPureNpk / (pct / 100.0)).clamp(10.0, 500000.0);
  }

  String _buildWeatherSummary({
    required WeatherAdvisory weather,
    required WeatherImpactLevel impact,
    required bool isSimulated,
  }) {
    final simPrefix = isSimulated ? '[Giả lập] ' : '';
    switch (impact) {
      case WeatherImpactLevel.heavyRain:
        return '${simPrefix}Mưa lớn (${weather.rainProbabilityPct}%, ${weather.temperatureC.toStringAsFixed(0)}°C) — tự động dời lịch bón để tránh rửa trôi phân.';
      case WeatherImpactLevel.extremeHeat:
        return '${simPrefix}Nắng nóng ${weather.temperatureC.toStringAsFixed(1)}°C — giữ ngày bón nhưng chuyển về Khối 1/Khối 3 và pha loãng EC 10–15%.';
      case WeatherImpactLevel.favorable:
        return '$simPrefix${weather.temperatureC.toStringAsFixed(1)}°C · Ẩm ${weather.humidityPct}% · Mưa ${weather.rainProbabilityPct}% — thuận lợi bón phân đúng chu kỳ.';
    }
  }

  String _buildFertilizeTitle({
    required List<_BedScheduleProfile> bedsDue,
    required int totalBedCount,
    required bool isPostPauseResume,
    required bool isRainRescheduled,
    required bool isHeatAdjusted,
  }) {
    if (isPostPauseResume) {
      return 'Bón lại phục hồi sau tạm ngưng (80% liều)';
    }
    if (isRainRescheduled) {
      return 'Bón thúc (Đã dời lịch sau mưa lớn)';
    }
    if (isHeatAdjusted) {
      return 'Bón thúc điều chỉnh nắng gắt (Hạ EC 12%)';
    }
    final stages = bedsDue.map((b) => b.stageCode).toSet();
    if (stages.length == 1 && stages.first == 'seedling') {
      return 'Bón thúc liều nhẹ giai đoạn cây con';
    }
    if (stages.every((s) => s == 'flowering' || s == 'fruiting') &&
        bedsDue.length < totalBedCount) {
      return 'Bón thúc chuyên biệt nuôi hoa / nuôi quả';
    }
    if (bedsDue.length >= totalBedCount) {
      return 'Bón thúc định kỳ toàn vườn';
    }
    return 'Bón thúc theo chu kỳ (${bedsDue.length} luống)';
  }

  String _buildFertilizeDetail({
    required List<_BedScheduleProfile> bedsDue,
    required _FertilizerChoice fertChoice,
    required double productGrams,
    required double targetPh,
    required double effectiveEc,
    required bool isPostPauseResume,
    required bool isRainRescheduled,
    required int rainDeferDays,
    required bool isHeatAdjusted,
    required double temperatureC,
  }) {
    final massText = _formatMass(productGrams);
    final stageLabels = bedsDue
        .map((b) => shortStageLabelVi(parseStageCode(b.stageCode)))
        .toSet()
        .join(', ');

    final buf = StringBuffer()
      ..write(
        'Khuyến nghị dùng $massText ${fertChoice.name} (${fertChoice.npkLabel}) '
        'cho nhóm luống giai đoạn $stageLabels. '
        'Giữ dung dịch tưới tại pH* ${targetPh.toStringAsFixed(2)} và EC* ${effectiveEc.toStringAsFixed(2)} mS/cm.',
      );

    if (isPostPauseResume) {
      buf.write(
        ' Khởi động lại ở mức 80% liều chuẩn sau khi kết thúc cửa sổ tạm ngưng quá liều.',
      );
    } else if (isRainRescheduled) {
      buf.write(
        ' Đợt bón đã được tự động dời +$rainDeferDays ngày sau đợt mưa lớn để tránh rửa trôi phân.',
      );
    } else if (isHeatAdjusted) {
      buf.write(
        ' Do nắng nóng ${temperatureC.toStringAsFixed(0)}°C, chỉ bón vào sáng sớm (Khối 1) hoặc chiều mát (Khối 3) và pha loãng EC 10–15%.',
      );
    }

    return buf.toString();
  }

  int _eventTypePriority(FeedingEventType type) {
    switch (type) {
      case FeedingEventType.deferredRain:
        return 0;
      case FeedingEventType.flushRecovery:
        return 1;
      case FeedingEventType.fertilize:
        return 2;
      case FeedingEventType.phEcCheck:
        return 3;
    }
  }

  static String _bedDisplayName(FarmPlotBed bed, {int index = 0}) {
    final trimmed = bed.bedName.trim();
    if (trimmed.isNotEmpty) return trimmed;
    if (bed.cropNameVi.trim().isNotEmpty) return bed.cropNameVi.trim();
    return 'Luống ${index + 1}';
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static String _formatDayMonth(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd/$mm';
  }

  static String _formatNpkBrief(double n, double p, double k) {
    return 'N ${n.round()}g · P₂O₅ ${p.round()}g · K₂O ${k.round()}g';
  }

  static String _formatMass(double grams) {
    if (grams >= 1000) {
      return '${(grams / 1000.0).toStringAsFixed(2)} kg';
    }
    return '${grams.round()} g';
  }

  static double _round1(double v) => double.parse(v.toStringAsFixed(1));
  static double _round2(double v) => double.parse(v.toStringAsFixed(2));
}
