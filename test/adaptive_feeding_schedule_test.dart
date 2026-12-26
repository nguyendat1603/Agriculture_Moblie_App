import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:agro_ot_mobile/data/models/farm_plot_models.dart';
import 'package:agro_ot_mobile/domain/services/adaptive_feeding_schedule_service.dart';
import 'package:agro_ot_mobile/domain/services/nutrition_deviation_engine.dart';
import 'package:agro_ot_mobile/presentation/screens/tools/adaptive_feeding_calendar_screen.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_plot_controller.dart';

FarmPlot _buildTestPlot({
  String bedNotes = '',
  List<FarmPlotBed>? beds,
  Map<String, DailyCareLog> careLogs = const {},
}) {
  return FarmPlot.fromPolygon(
    id: 'plot_calendar_test',
    name: 'Vườn thử nghiệm Đà Lạt',
    locationLabel: 'Đà Lạt, Lâm Đồng',
    polygon: const [
      LatLngPoint(11.95620, 108.44210),
      LatLngPoint(11.95620, 108.44236),
      LatLngPoint(11.95605, 108.44236),
      LatLngPoint(11.95605, 108.44210),
    ],
    beds: beds ??
        [
          FarmPlotBed(
            id: 'bed_tomato',
            bedName: 'Luống 1 - Cà chua',
            cropId: 'tomato',
            cropNameVi: 'Cà chua',
            emoji: '🍅',
            stageCode: 'fruiting',
            bedAreaM2: 120.0,
            plantCount: 300,
            notes: bedNotes,
          ),
          const FarmPlotBed(
            id: 'bed_lettuce',
            bedName: 'Luống 2 - Xà lách',
            cropId: 'lettuce',
            cropNameVi: 'Xà lách',
            emoji: '🥬',
            stageCode: 'vegetative',
            bedAreaM2: 80.0,
            plantCount: 600,
          ),
        ],
    careLogs: careLogs,
  );
}

WeatherAdvisory _buildWeather({
  double temperatureC = 25.0,
  int rainProbabilityPct = 15,
  String scenario = 'mild',
}) {
  return WeatherAdvisory(
    locationName: 'Đà Lạt, Lâm Đồng',
    temperatureC: temperatureC,
    humidityPct: 70,
    windSpeedKmh: 8.0,
    rainProbabilityPct: rainProbabilityPct,
    conditionVi: 'Thử nghiệm',
    sprayStatus: rainProbabilityPct >= 70 ? 'Không nên phun' : 'Thuận lợi',
    sprayLevel: rainProbabilityPct >= 70 ? 'bad' : 'good',
    sprayAdvice: 'Khuyến nghị thử nghiệm',
    fungalRiskLevel: 'Thấp',
    fungalAlert: 'An toàn',
    recommendedWeatherScenario: scenario,
    isLiveOpenMeteo: false,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AdaptiveFeedingScheduleService — Unit Tests', () {
    const service = AdaptiveFeedingScheduleService();

    test(
      'Parses [SỰ CỐ ... Ngưng bón 5 ngày] from bed.notes, shifts fertilizing past pause & inserts recovery tasks',
      () {
        SharedPreferences.setMockInitialValues({});
        final library = AgriLibraryController();
        final refDate = DateTime(2026, 5, 10);
        final plot = _buildTestPlot(
          bedNotes:
              '[SỰ CỐ quá liều NPK | Ngưng bón 5 ngày] Bón dư 120% định mức.',
        );

        final plan = service.generatePlan(
          plot: plot,
          library: library,
          weather: _buildWeather(),
          referenceDate: refDate,
        );

        expect(plan.hasActivePause, isTrue);
        expect(plan.activePause, isNotNull);
        expect(plan.activePause!.originalPauseDays, 5);
        expect(plan.activePause!.remainingPauseDays, 5);
        expect(plan.activePause!.resumeDate, DateTime(2026, 5, 15));

        // Zero fertilizer events during the 5-day pause window (dayOffset 0..4)
        final fertDuringPause = plan.fertilizeEvents
            .where((e) => e.dayOffset < 5)
            .toList();
        expect(fertDuringPause, isEmpty);

        // First fertilize event starts at dayOffset == 5
        expect(plan.fertilizeEvents, isNotEmpty);
        expect(plan.fertilizeEvents.first.dayOffset, 5);
        expect(plan.fertilizeEvents.first.shiftedFromDayOffset, 0);

        // Flush recovery and pH/EC check events are inserted during the pause window
        final pauseRecoveryEvents = plan.events
            .where(
              (e) =>
                  e.dayOffset < 5 &&
                  (e.eventType == FeedingEventType.flushRecovery ||
                      e.eventType == FeedingEventType.phEcCheck),
            )
            .toList();
        expect(pauseRecoveryEvents, isNotEmpty);
        expect(
          pauseRecoveryEvents
              .any((e) => e.eventType == FeedingEventType.flushRecovery),
          isTrue,
        );
        expect(
          pauseRecoveryEvents
              .any((e) => e.eventType == FeedingEventType.phEcCheck),
          isTrue,
        );
        expect(
          pauseRecoveryEvents
              .every((e) => e.status == FeedingEventStatus.recovery),
          isTrue,
        );
      },
    );

    test(
      'Parses exact NutritionDeviationEngine alert tag & decays remaining pause days accurately over time',
      () async {
        SharedPreferences.setMockInitialValues({});
        final farmController = FarmPlotController(autoFetchWeather: false);
        await Future<void>.delayed(const Duration(milliseconds: 50));

        final activePlot = farmController.activePlot!;
        final action = await NutritionDeviationEngine.applyDeviationIncident(
          plot: activePlot,
          farmController: farmController,
          deviationTypeCode: 'overdose',
          severityCode: 'high',
          summary: 'Bón quá liều NPK 20-20-15 vượt +130%',
          pauseFertilizingDays: 5,
          targetBedName: activePlot.beds.first.bedName,
        );
        expect(action, isNotNull);

        final updatedPlot = farmController.activePlot!;
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);

        // Day 0 (logged today): 5 remaining pause days
        final pauseDay0 = service.parseActivePauseFromPlot(
          updatedPlot,
          referenceDate: today,
        );
        expect(pauseDay0, isNotNull);
        expect(pauseDay0!.remainingPauseDays, 5);

        // Day +2: decays accurately to 3 remaining pause days
        final pauseDay2 = service.parseActivePauseFromPlot(
          updatedPlot,
          referenceDate: today.add(const Duration(days: 2)),
        );
        expect(pauseDay2, isNotNull);
        expect(pauseDay2!.remainingPauseDays, 3);

        // Day +5: pause window expired
        final pauseDay5 = service.parseActivePauseFromPlot(
          updatedPlot,
          referenceDate: today.add(const Duration(days: 5)),
        );
        expect(pauseDay5, isNull);

        // Year rollover test: logged 30/12, reference 02/01 next year => 3 elapsed, 2 remaining
        final rolloverPlot = _buildTestPlot(
          bedNotes:
              '⚠️ [30/12 • Bón quá liều / Sốc phân (Cao) • Ngưng bón 5 ngày] Vượt ngưỡng',
        );
        final rolloverPause = service.parseActivePauseFromPlot(
          rolloverPlot,
          referenceDate: DateTime(2027, 1, 2),
        );
        expect(rolloverPause, isNotNull);
        expect(rolloverPause!.remainingPauseDays, 2);

        // Free-text Vietnamese "tạm ngưng 4 ngày" also parsed
        final freeTextPlot = _buildTestPlot(
          bedNotes: 'Tạm ngưng 4 ngày vì cây bị cháy mép lá.',
        );
        final freeTextPause = service.parseActivePauseFromPlot(
          freeTextPlot,
          referenceDate: DateTime(2026, 6, 1),
        );
        expect(freeTextPause, isNotNull);
        expect(freeTextPause!.remainingPauseDays, 4);
      },
    );

    test(
      'Heavy rain (rainProbabilityPct: 85) defers today fertilizing by +2 days with deferredRain explanation',
      () {
        SharedPreferences.setMockInitialValues({});
        final library = AgriLibraryController();
        final plot = _buildTestPlot();
        final heavyRainWeather = _buildWeather(
          temperatureC: 24.0,
          rainProbabilityPct: 85,
          scenario: 'heavyRain',
        );

        final plan = service.generatePlan(
          plot: plot,
          library: library,
          weather: heavyRainWeather,
          referenceDate: DateTime(2026, 5, 10),
        );

        expect(plan.weatherImpact, WeatherImpactLevel.heavyRain);
        expect(plan.weatherImpactBadge, 'Mưa lớn');

        // Today has deferredRain event with explanation
        final deferredToday = plan.todayEvents
            .where((e) => e.eventType == FeedingEventType.deferredRain)
            .toList();
        expect(deferredToday, hasLength(1));
        expect(deferredToday.first.status, FeedingEventStatus.deferred);
        expect(
          deferredToday.first.detail,
          contains('Dời lịch tránh mưa lớn rửa trôi phân'),
        );

        // No fertilize event on day 0 or day 1; shifted to day +2
        expect(
          plan.fertilizeEvents.where((e) => e.dayOffset < 2),
          isEmpty,
        );
        expect(plan.fertilizeEvents.first.dayOffset, 2);
        expect(plan.fertilizeEvents.first.shiftedFromDayOffset, 0);
      },
    );

    test(
      'Extreme heat (37°C) keeps date, marks adjusted, recommends Khối 1/3 and advises EC dilution',
      () {
        SharedPreferences.setMockInitialValues({});
        final library = AgriLibraryController();
        final plot = _buildTestPlot();
        final hotWeather = _buildWeather(
          temperatureC: 37.0,
          rainProbabilityPct: 10,
          scenario: 'extremeSunny',
        );

        final plan = service.generatePlan(
          plot: plot,
          library: library,
          weather: hotWeather,
          referenceDate: DateTime(2026, 5, 10),
        );

        expect(plan.weatherImpact, WeatherImpactLevel.extremeHeat);
        expect(plan.weatherImpactBadge, 'Nắng gắt');
        expect(plan.effectiveTargetEc, lessThan(plan.targetEc));
        expect(plan.ecAdjustmentNote, isNotNull);

        final todayFert = plan.todayEvents.firstWhere(
          (e) => e.eventType == FeedingEventType.fertilize,
        );
        expect(todayFert.dayOffset, 0);
        expect(todayFert.status, FeedingEventStatus.adjusted);
        expect(todayFert.recommendedTimeWindow, contains('Khối 1'));
        expect(todayFert.recommendedTimeWindow, contains('05:30–08:30'));
        expect(todayFert.recommendedTimeWindow, contains('Khối 3'));
        expect(todayFert.recommendedTimeWindow, contains('16:00–17:30'));
        expect(todayFert.ecAdjustmentNote, isNotNull);
        expect(todayFert.ecAdjustmentNote, contains('EC'));
      },
    );

    test(
      'Completed todayCareLog marks today fertilizing, phEcCheck & flushRecovery as completed',
      () {
        SharedPreferences.setMockInitialValues({});
        final library = AgriLibraryController();
        final refDate = DateTime(2026, 5, 10);
        final dateKey = FarmPlot.todayDateKey(refDate);
        final plot = _buildTestPlot();

        // Normal day with fertilizing & phEcCheck completed
        final normalPlan = service.generatePlan(
          plot: plot,
          library: library,
          weather: _buildWeather(),
          referenceDate: refDate,
          todayCareLog: DailyCareLog(
            dateKey: dateKey,
            fertilizingDone: true,
            phEcCheckDone: true,
          ),
        );

        final todayFert = normalPlan.todayEvents.firstWhere(
          (e) => e.eventType == FeedingEventType.fertilize,
        );
        final todayPhEc = normalPlan.todayEvents.firstWhere(
          (e) => e.eventType == FeedingEventType.phEcCheck,
        );
        expect(todayFert.status, FeedingEventStatus.completed);
        expect(todayPhEc.status, FeedingEventStatus.completed);

        // Overdose pause day with watering (flush) completed
        final pausePlan = service.generatePlan(
          plot: plot,
          library: library,
          weather: _buildWeather(),
          referenceDate: refDate,
          overridePauseDays: 3,
          todayCareLog: DailyCareLog(
            dateKey: dateKey,
            wateringDone: true,
            phEcCheckDone: true,
          ),
        );
        final todayFlush = pausePlan.todayEvents.firstWhere(
          (e) => e.eventType == FeedingEventType.flushRecovery,
        );
        expect(todayFlush.status, FeedingEventStatus.completed);
      },
    );

    test(
      'Stage intervals: seedling uses 5-day interval & fruiting uses 4-day interval',
      () {
        SharedPreferences.setMockInitialValues({});
        final library = AgriLibraryController();

        final seedlingPlot = _buildTestPlot(
          beds: const [
            FarmPlotBed(
              id: 'b_seed',
              bedName: 'Luống ươm cây con',
              cropId: 'tomato',
              cropNameVi: 'Cà chua',
              emoji: '🌱',
              stageCode: 'seedling',
              bedAreaM2: 30,
              plantCount: 200,
            ),
          ],
        );
        final seedlingPlan = service.generatePlan(
          plot: seedlingPlot,
          library: library,
          weather: _buildWeather(),
          referenceDate: DateTime(2026, 5, 10),
        );
        expect(
          seedlingPlan.fertilizeEvents.map((e) => e.dayOffset).toList(),
          [0, 5, 10],
        );

        final fruitingPlot = _buildTestPlot(
          beds: const [
            FarmPlotBed(
              id: 'b_fruit',
              bedName: 'Luống nuôi quả',
              cropId: 'tomato',
              cropNameVi: 'Cà chua',
              emoji: '🍅',
              stageCode: 'fruiting',
              bedAreaM2: 60,
              plantCount: 200,
            ),
          ],
        );
        final fruitingPlan = service.generatePlan(
          plot: fruitingPlot,
          library: library,
          weather: _buildWeather(),
          referenceDate: DateTime(2026, 5, 10),
        );
        expect(
          fruitingPlan.fertilizeEvents.map((e) => e.dayOffset).toList(),
          [0, 4, 8, 12],
        );
      },
    );
  });

  group('AdaptiveFeedingCalendarScreen — Widget Tests', () {
    testWidgets(
      'Renders plot summary, preview chips flex live, and one-tap today action updates FarmPlotController',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});
        final farmController = FarmPlotController(autoFetchWeather: false);
        final library = AgriLibraryController();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );

        var substitutionOpened = false;
        var aiTabOpened = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: AdaptiveFeedingCalendarScreen(
              farmController: farmController,
              library: library,
              onOpenSubstitution: () => substitutionOpened = true,
              onOpenAiTab: () => aiTabOpened = true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final verticalScrollable = find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        );

        Future<void> scrollToTop() async {
          final state = tester.state<ScrollableState>(verticalScrollable);
          state.position.jumpTo(0);
          await tester.pumpAndSettle();
        }

        // Active plot banner & 4 quick preview chips are displayed
        expect(find.text('Lịch bón phân tự co giãn'), findsOneWidget);
        expect(find.text(farmController.activePlot!.name), findsWidgets);
        expect(find.text('Thực tế hiện tại'), findsOneWidget);
        expect(find.text('Giả lập mưa to >80%'), findsOneWidget);
        expect(find.text('Giả lập nắng 37°C'), findsOneWidget);
        expect(find.text('+3 ngày tạm ngưng quá liều'), findsOneWidget);

        // Tap Heavy Rain preview -> shows "Mưa lớn" badge & "Dời do mưa" card
        await tester.tap(find.text('Giả lập mưa to >80%'));
        await tester.pumpAndSettle();
        expect(find.text('Mưa lớn'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Dời do mưa'),
          250,
          scrollable: verticalScrollable,
        );
        expect(find.text('Dời do mưa'), findsWidgets);

        // Tap Extreme Heat 37°C preview -> shows "Nắng gắt" & "Điều chỉnh nắng"
        await scrollToTop();
        await tester.tap(find.text('Giả lập nắng 37°C'));
        await tester.pumpAndSettle();
        expect(find.text('Nắng gắt'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Điều chỉnh nắng'),
          250,
          scrollable: verticalScrollable,
        );
        expect(find.text('Điều chỉnh nắng'), findsWidgets);

        // Tap +3 ngày tạm ngưng quá liều -> displays pause banner
        await scrollToTop();
        await tester.tap(find.text('+3 ngày tạm ngưng quá liều'));
        await tester.pumpAndSettle();
        expect(find.text('Mô phỏng tạm ngưng quá liều'), findsOneWidget);
        expect(find.text('3 ngày'), findsOneWidget);

        // Reset to real mode & tap today's one-tap fertilizing completion button
        await tester.scrollUntilVisible(
          find.text('Thực tế hiện tại'),
          200,
          scrollable: verticalScrollable,
        );
        await tester.tap(find.text('Thực tế hiện tại'));
        await tester.pumpAndSettle();

        final markFertBtn = find.text('Đánh dấu đã bón hôm nay');
        await tester.scrollUntilVisible(
          markFertBtn,
          250,
          scrollable: verticalScrollable,
        );
        await tester.tap(markFertBtn);
        await tester.pumpAndSettle();

        expect(
          farmController.isCareTaskDoneToday(CareTaskType.fertilizing),
          isTrue,
        );
        expect(find.text('Đã hoàn thành'), findsWidgets);

        // Verify quick shortcut callbacks
        await scrollToTop();
        final subBtn = find.text('Quy đổi phân có sẵn');
        await tester.scrollUntilVisible(
          subBtn,
          200,
          scrollable: verticalScrollable,
        );
        await tester.tap(subBtn);
        await tester.pumpAndSettle();
        expect(substitutionOpened, isTrue);

        final aiBtn = find.text('Báo sự cố / Hỏi AI');
        await tester.scrollUntilVisible(
          aiBtn,
          200,
          scrollable: verticalScrollable,
        );
        await tester.tap(aiBtn);
        await tester.pumpAndSettle();
        expect(aiTabOpened, isTrue);
      },
    );

    testWidgets(
      'Displays detected overdose pause banner automatically from bed.notes',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});
        final farmController = FarmPlotController(autoFetchWeather: false);
        final library = AgriLibraryController();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );

        await tester.runAsync(() async {
          await NutritionDeviationEngine.applyDeviationIncident(
            plot: farmController.activePlot!,
            farmController: farmController,
            deviationTypeCode: 'overdose',
            severityCode: 'critical',
            summary: 'Bón nhầm gấp đôi liều Ure cho luống 1',
            pauseFertilizingDays: 4,
            targetBedName: farmController.activePlot!.beds.first.bedName,
          );
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: AdaptiveFeedingCalendarScreen(
              farmController: farmController,
              library: library,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final verticalScrollable = find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        );

        expect(find.text('Đang tạm ngưng bón (Nhật ký sự cố)'), findsOneWidget);
        expect(find.text('4 ngày'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Tưới xả / Đo pH-EC'),
          250,
          scrollable: verticalScrollable,
        );
        expect(find.text('Tưới xả / Đo pH-EC'), findsWidgets);
      },
    );
  });
}
