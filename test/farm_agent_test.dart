import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agro_ot_mobile/core/utils/voice_assistant_helper.dart';
import 'package:agro_ot_mobile/data/datasources/remote/agro_api_client.dart';
import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:agro_ot_mobile/data/models/farm_plot_models.dart';
import 'package:agro_ot_mobile/data/repositories/farm_plot_repository.dart';
import 'package:agro_ot_mobile/domain/services/agri_ai_agent_service.dart';
import 'package:agro_ot_mobile/domain/services/nutrition_deviation_engine.dart';
import 'package:agro_ot_mobile/presentation/screens/main_shell_screen.dart';
import 'package:agro_ot_mobile/presentation/screens/tools/adaptive_feeding_calendar_screen.dart';
import 'package:agro_ot_mobile/presentation/screens/tools/fertilizer_substitution_screen.dart';
import 'package:agro_ot_mobile/presentation/screens/tools/nutrition_calculator_screen.dart';
import 'package:agro_ot_mobile/presentation/screens/tools/tank_mix_checker_screen.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_nutrition_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_plot_controller.dart';

class _StrictNoBackendApiClient extends AgroApiClient {
  int postAiChatCalls = 0;

  _StrictNoBackendApiClient() : super(baseUrl: 'http://127.0.0.1:8080');

  @override
  Future<Map<String, dynamic>?> postAiChat({
    required String message,
    required List<Map<String, String>> history,
    required Map<String, dynamic> appContext,
  }) async {
    postAiChatCalls++;
    throw StateError(
      'Standalone direct mode must NOT probe http://127.0.0.1:8080',
    );
  }
}

class _RecordingBackendApiClient extends AgroApiClient {
  int postAiChatCalls = 0;

  _RecordingBackendApiClient() : super(baseUrl: 'http://127.0.0.1:8080');

  @override
  Future<Map<String, dynamic>?> postAiChat({
    required String message,
    required List<Map<String, String>> history,
    required Map<String, dynamic> appContext,
  }) async {
    postAiChatCalls++;
    return const {
      'provider': 'gemini',
      'model': 'gemini-2.5-flash',
      'usedFallbackModel': false,
      'cached': false,
      'requiresLocalFallback': false,
      'replyText': 'Phản hồi từ backend cục bộ.',
      'actions': <Map<String, dynamic>>[],
    };
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FarmPlotModels & Geodesic Area', () {
    test('computeGeodesicAreaM2 calculates realistic square area near Dalat', () {
      // ~100m x 100m square near lat 11.94 (~0.0009 deg lat, ~0.00092 deg lng)
      const poly = [
        LatLngPoint(11.94000, 108.45000),
        LatLngPoint(11.94000, 108.45092),
        LatLngPoint(11.94090, 108.45092),
        LatLngPoint(11.94090, 108.45000),
      ];
      final area = computeGeodesicAreaM2(poly);
      expect(area, greaterThan(9000.0));
      expect(area, lessThan(11000.0));
    });

    test('FarmPlotBed.suggestPlantCount & suggestAreaM2 are consistent', () {
      final count = FarmPlotBed.suggestPlantCount(
        areaM2: 100.0,
        rowSpacingM: 0.5,
        plantSpacingCm: 40.0,
      );
      // 0.5m * 0.4m = 0.2 m2/plant => 500 plants
      expect(count, 500);

      final area = FarmPlotBed.suggestAreaM2(
        plantCount: 500,
        rowSpacingM: 0.5,
        plantSpacingCm: 40.0,
      );
      expect(area, 100.0);
    });

    test('FarmPlot JSON round-trip & SharedPreferences persistence', () async {
      SharedPreferences.setMockInitialValues({});
      const repo = FarmPlotRepository();

      // Default sample plots on first load
      final initial = await repo.loadPlots();
      expect(initial.length, 2);

      // Save modified list and reload
      final customPlot = FarmPlot.fromPolygon(
        id: 'plot_test_1',
        name: 'Vườn thử nghiệm',
        locationLabel: 'Cần Thơ',
        polygon: const [
          LatLngPoint(10.0450, 105.7460),
          LatLngPoint(10.0450, 105.7463),
          LatLngPoint(10.0453, 105.7463),
          LatLngPoint(10.0453, 105.7460),
        ],
        cultivationMode: CultivationMode.monoculture,
        beds: const [
          FarmPlotBed(
            id: 'bed_1',
            cropId: 'tomato',
            cropNameVi: 'Cà chua',
            emoji: '🍅',
            stageCode: 'fruiting',
            bedAreaM2: 120.0,
            plantCount: 300,
          ),
        ],
      );

      await repo.savePlots([customPlot]);
      final reloaded = await repo.loadPlots();
      expect(reloaded.length, 1);
      expect(reloaded.first.id, 'plot_test_1');
      expect(reloaded.first.cultivationMode, CultivationMode.monoculture);
      expect(reloaded.first.beds.first.plantCount, 300);
      expect(reloaded.first.areaM2, greaterThan(500.0));
    });

    test('FarmPlotController manages beds and cultivation mode', () async {
      SharedPreferences.setMockInitialValues({});
      final controller = FarmPlotController(autoFetchWeather: false);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(controller.isReady, isTrue);
      expect(controller.activePlot, isNotNull);
      final initialBeds = controller.activePlot!.beds.length;

      await controller.addBedToActivePlot(
        const FarmPlotBed(
          id: 'bed_new',
          cropId: 'chili',
          cropNameVi: 'Ớt chỉ thiên',
          emoji: '🌶️',
          bedAreaM2: 40.0,
          plantCount: 120,
        ),
      );
      expect(controller.activePlot!.beds.length, initialBeds + 1);

      await controller.setCultivationMode(CultivationMode.rotation);
      expect(controller.activePlot!.cultivationMode, CultivationMode.rotation);
    });
  });

  group('AgriAiAgentService', () {
    test('analyzePlot runs Optimal Transport & NPK + handles Block 4 shutdown',
        () {
      SharedPreferences.setMockInitialValues({});
      final library = AgriLibraryController();
      const service = AgriAiAgentService();
      final plot = FarmPlot.samplePlots().first;
      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');

      // Block 2 (Midday extreme sunny protection)
      final middayReport = service.analyzePlot(
        plot: plot,
        library: library,
        weather: weather,
        timeBlockIndex: 2,
      );

      expect(middayReport.optimizationResult.isNightShutdown, isFalse);
      expect(
        middayReport.optimizationResult.effectiveWHigh,
        greaterThanOrEqualTo(
          middayReport.optimizationResult.effectiveWLow * 5.0,
        ),
      );
      expect(middayReport.totalPlants, plot.totalPlants);
      expect(middayReport.totalNGrams, greaterThan(0.0));
      expect(middayReport.actionChecklist, isNotEmpty);

      // Block 4 (Night shutdown)
      final nightReport = service.analyzePlot(
        plot: plot,
        library: library,
        weather: weather,
        timeBlockIndex: 4,
      );
      expect(nightReport.optimizationResult.isNightShutdown, isTrue);
      expect(nightReport.optimizationResult.effectiveWHigh, 0.0);
      expect(nightReport.optimizationResult.effectiveWLow, 0.0);

      // Context-aware Vietnamese Q&A
      final npkAnswer = service.answerQuestion(
        question: 'Liều lượng phân bón NPK cho vườn là bao nhiêu?',
        plot: plot,
        report: middayReport,
        library: library,
        weather: weather,
      );
      expect(npkAnswer, contains('Đạm (N)'));

      final phAnswer = service.answerQuestion(
        question: 'Nên tưới pH và EC bao nhiêu?',
        plot: plot,
        report: middayReport,
        library: library,
        weather: weather,
      );
      expect(phAnswer, contains('w_high'));

      final weatherAnswer = service.answerQuestion(
        question: 'Thời tiết hôm nay có phun thuốc được không?',
        plot: plot,
        report: middayReport,
        library: library,
        weather: weather,
      );
      expect(weatherAnswer, contains(weather.locationName));
    });

    test('Intercropped bed multi-crop totals, JSON round-trip & controller API',
        () async {
      SharedPreferences.setMockInitialValues({});
      final samplePlot = FarmPlot.samplePlots().first;
      final firstBed = samplePlot.beds.first;
      expect(firstBed.isIntercroppedBed, isTrue);
      expect(firstBed.allCrops.length, 2);
      expect(firstBed.totalPlantsInBed, firstBed.plantCount + 300);
      expect(
        samplePlot.totalPlants,
        samplePlot.beds.fold<int>(0, (s, b) => s + b.totalPlantsInBed),
      );

      // JSON round-trip preserves bedName and companionCrops
      final decoded = FarmPlot.fromJson(samplePlot.toJson());
      expect(decoded.beds.first.bedName, firstBed.bedName);
      expect(decoded.beds.first.companionCrops.length, 1);
      expect(decoded.beds.first.companionCrops.first.cropId, 'basil');
      expect(decoded.totalPlants, samplePlot.totalPlants);

      // Controller addIntercropToBed & removeIntercropFromBed
      final controller = FarmPlotController(autoFetchWeather: false);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final lettuceBed = controller.activePlot!.beds[1];
      expect(lettuceBed.isIntercroppedBed, isFalse);

      await controller.addIntercropToBed(
        lettuceBed.id,
        const IntercropEntry(
          cropId: 'basil',
          cropNameVi: 'Húng quế',
          emoji: '🌿',
          plantCount: 150,
        ),
      );
      final updatedLettuceBed = controller.activePlot!.beds
          .firstWhere((b) => b.id == lettuceBed.id);
      expect(updatedLettuceBed.isIntercroppedBed, isTrue);
      expect(updatedLettuceBed.totalPlantsInBed, lettuceBed.plantCount + 150);

      await controller.removeIntercropFromBed(lettuceBed.id, 'basil');
      final revertedBed = controller.activePlot!.beds
          .firstWhere((b) => b.id == lettuceBed.id);
      expect(revertedBed.isIntercroppedBed, isFalse);
      expect(revertedBed.totalPlantsInBed, lettuceBed.plantCount);
    });

    test('Daily care checklist persists across controller reloads & deletePlot to 0',
        () async {
      SharedPreferences.setMockInitialValues({});
      final controller = FarmPlotController(autoFetchWeather: false);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(controller.todayCareLog.completedCount, 0);
      expect(controller.isCareTaskDoneToday(CareTaskType.watering), isFalse);

      await controller.setCareTaskDone(CareTaskType.watering, true,
          note: 'Tưới sáng sớm');
      await controller.toggleCareTask(CareTaskType.phEcCheck);

      expect(controller.isCareTaskDoneToday(CareTaskType.watering), isTrue);
      expect(controller.isCareTaskDoneToday(CareTaskType.phEcCheck), isTrue);
      expect(controller.todayCareLog.completedCount, 2);
      expect(controller.todayCareLog.notes, 'Tưới sáng sớm');

      // Reload from SharedPreferences
      final reloaded = FarmPlotController(autoFetchWeather: false);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(reloaded.isCareTaskDoneToday(CareTaskType.watering), isTrue);
      expect(reloaded.isCareTaskDoneToday(CareTaskType.phEcCheck), isTrue);
      expect(reloaded.todayCareLog.completedCount, 2);

      // Delete all plots smoothly down to 0
      final ids = reloaded.plots.map((p) => p.id).toList();
      for (final id in ids) {
        await reloaded.deletePlot(id);
      }
      expect(reloaded.plots, isEmpty);
      expect(reloaded.activePlot, isNull);
      expect(reloaded.todayCareLog.completedCount, 0);
    });

    test(
        'processUserMessage auto-executes care tasks with Undo, adds plants, and guards delete',
        () async {
      SharedPreferences.setMockInitialValues({});
      final controller = FarmPlotController(autoFetchWeather: false);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final library = AgriLibraryController();
      const service = AgriAiAgentService();
      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');

      // 1. Watering done + Undo
      final waterResp = await service.processUserMessage(
        message: 'Tôi vừa tưới rồi',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(controller.isCareTaskDoneToday(CareTaskType.watering), isTrue);
      expect(waterResp.executedActions, isNotEmpty);
      expect(waterResp.pendingConfirmation, isNull);

      await waterResp.executedActions.first.undo();
      expect(controller.isCareTaskDoneToday(CareTaskType.watering), isFalse);

      // 2. Add crop plants (increments existing tomato bed) + Undo
      final tomatoBefore = controller.activePlot!.beds
          .firstWhere((b) => b.cropId == 'tomato')
          .plantCount;
      final addResp = await service.processUserMessage(
        message: 'Thêm 20 cây cà chua',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      final tomatoAfter = controller.activePlot!.beds
          .firstWhere((b) => b.cropId == 'tomato')
          .plantCount;
      expect(tomatoAfter, tomatoBefore + 20);
      expect(addResp.executedActions, isNotEmpty);

      await addResp.executedActions.first.undo();
      final tomatoReverted = controller.activePlot!.beds
          .firstWhere((b) => b.cropId == 'tomato')
          .plantCount;
      expect(tomatoReverted, tomatoBefore);

      // 3. Switch cultivation mode & time block
      int currentBlock = 1;
      final blockResp = await service.processUserMessage(
        message: 'Chuyển sang khối trưa',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
        timeBlockIndex: currentBlock,
        onChangeTimeBlock: (b) => currentBlock = b,
      );
      expect(currentBlock, 2);
      expect(blockResp.executedActions, isNotEmpty);

      // 4. Delete confirmation guard (must NOT delete immediately)
      final plotCountBefore = controller.plots.length;
      final deleteResp = await service.processUserMessage(
        message: 'Xóa ruộng này đi',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(controller.plots.length, plotCountBefore);
      expect(deleteResp.pendingConfirmation, isNotNull);

      await deleteResp.pendingConfirmation!.onConfirm();
      expect(controller.plots.length, plotCountBefore - 1);

      // 5. Daily status advice
      final statusResp = await service.processUserMessage(
        message: 'Hôm nay cần làm gì?',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(statusResp.replyText, contains('Tiến độ chăm sóc hôm nay'));
    });

    test('VoiceAssistantHelper handles unsupported test platform gracefully',
        () async {
      final voice = VoiceAssistantHelper();
      expect(voice.isListening, isFalse);
      expect(voice.isSpeaking, isFalse);
      expect(voice.speakingMessageId, isNull);

      await voice.speak('msg_1', '**Xin chào** nông dân');
      await voice.stopSpeaking();
      await voice.stopListening();
      voice.dispose();
    });

    test('VoiceAssistantHelper.normalizeVietnameseSpeech repairs STT errors',
        () {
      expect(
        VoiceAssistantHelper.normalizeVietnameseSpeech(
          'nay tươi rồi và bóng phân xong',
        ),
        'nay tưới rồi và bón phân xong',
      );
      expect(
        VoiceAssistantHelper.normalizeVietnameseSpeech(
          'chuyển sang xem canh và đó ph rồi, xịt thúc xong',
        ),
        'chuyển sang xen canh và đo pH rồi, xịt thuốc xong',
      );
    });

    test(
        'Gemini function-call orchestration executes open_app_screen & toggle_care_task with Undo',
        () async {
      SharedPreferences.setMockInitialValues({});
      final controller = FarmPlotController(autoFetchWeather: false);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final library = AgriLibraryController();
      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');
      Map<String, dynamic>? capturedContext;

      final geminiService = AgriAiAgentService(
        aiChatInvoker: ({
          required String message,
          required List<Map<String, String>> history,
          required Map<String, dynamic> appContext,
        }) async {
          capturedContext = appContext;
          return {
            'provider': 'gemini',
            'model': 'gemini-2.5-flash',
            'requiresLocalFallback': false,
            'replyText':
                'Đã đánh dấu tưới nước hôm nay và mở bản đồ đo diện tích cho bạn.',
            'actions': [
              {
                'name': 'toggle_care_task',
                'args': {'task': 'watering', 'done': true},
              },
              {
                'name': 'open_app_screen',
                'args': {'screen_id': 'map_picker', 'query': ''},
              },
            ],
          };
        },
      );

      String? navigatedScreen;
      String? navigatedQuery;
      final resp = await geminiService.processUserMessage(
        message: 'nay tươi rồi, mở bản đồ giúp tôi',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
        onNavigateScreen: (screenId, {String? query}) {
          navigatedScreen = screenId;
          navigatedQuery = query;
        },
      );

      expect(resp.providerLabel, 'Gemini AI');
      expect(resp.navigatedScreenLabel, 'Bản đồ đo diện tích');
      expect(navigatedScreen, 'map_picker');
      expect(navigatedQuery, isNull);
      expect(controller.isCareTaskDoneToday(CareTaskType.watering), isTrue);
      expect(resp.executedActions.length, 2);
      expect(capturedContext, isNotNull);
      expect(capturedContext!['activePlot'], isA<Map<String, dynamic>>());
      expect(capturedContext!['availableScreens'], isA<Map<String, dynamic>>());

      // Undo watering task
      final wateringAction = resp.executedActions
          .firstWhere((a) => !a.isNavigation);
      await wateringAction.undo();
      expect(controller.isCareTaskDoneToday(CareTaskType.watering), isFalse);

      // Re-open navigation action
      navigatedScreen = null;
      final navAction = resp.executedActions
          .firstWhere((a) => a.isNavigation);
      expect(navAction.actionButtonLabel, 'Mở lại');
      await navAction.undo();
      expect(navigatedScreen, 'map_picker');
    });

    test('Offline navigation fallback opens economics calculator', () async {
      SharedPreferences.setMockInitialValues({});
      final controller = FarmPlotController(autoFetchWeather: false);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final library = AgriLibraryController();
      const service = AgriAiAgentService();
      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');

      String? navigatedScreen;
      final resp = await service.processUserMessage(
        message: 'mở công cụ tính kinh tế',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
        useRemoteAi: false,
        onNavigateScreen: (screenId, {String? query}) {
          navigatedScreen = screenId;
        },
      );

      expect(resp.providerLabel, AgriAiAgentService.localProviderLabel);
      expect(navigatedScreen, 'economics_calc');
      expect(resp.navigatedScreenLabel, 'Tính kinh tế mùa vụ');
      expect(resp.executedActions, hasLength(1));
      expect(resp.executedActions.first.isNavigation, isTrue);
    });

    test(
        'Hybrid Local-First handles clear single-intent commands with 0 Gemini calls',
        () async {
      SharedPreferences.setMockInitialValues({});
      final controller = FarmPlotController(autoFetchWeather: false);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final library = AgriLibraryController();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');

      int geminiCallCount = 0;
      final hybridService = AgriAiAgentService(
        aiChatInvoker: ({
          required String message,
          required List<Map<String, String>> history,
          required Map<String, dynamic> appContext,
        }) async {
          geminiCallCount++;
          return {
            'provider': 'gemini',
            'requiresLocalFallback': false,
            'replyText': 'Unexpected remote call',
            'actions': const [],
          };
        },
      );

      // 1. Checklist toggle: "Nay tưới rồi"
      final waterResp = await hybridService.processUserMessage(
        message: 'Nay tưới rồi',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(geminiCallCount, 0);
      expect(waterResp.providerLabel, AgriAiAgentService.localProviderLabel);
      expect(controller.isCareTaskDoneToday(CareTaskType.watering), isTrue);

      // 2. Navigation: "Mở bản đồ đo ruộng"
      String? openedScreen;
      final navResp = await hybridService.processUserMessage(
        message: 'Mở bản đồ đo ruộng',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
        onNavigateScreen: (screenId, {String? query}) {
          openedScreen = screenId;
        },
      );
      expect(geminiCallCount, 0);
      expect(navResp.providerLabel, AgriAiAgentService.localProviderLabel);
      expect(openedScreen, 'map_picker');

      // 3. Daily checklist query: "Hôm nay cần làm gì?"
      final statusResp = await hybridService.processUserMessage(
        message: 'Hôm nay cần làm gì?',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(geminiCallCount, 0);
      expect(statusResp.providerLabel, AgriAiAgentService.localProviderLabel);
      expect(statusResp.replyText, contains('Tiến độ chăm sóc hôm nay'));

      // 4. Simple add-crop: "Thêm 20 cây cà chua"
      final addResp = await hybridService.processUserMessage(
        message: 'Thêm 20 cây cà chua',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(geminiCallCount, 0);
      expect(addResp.providerLabel, AgriAiAgentService.localProviderLabel);
      expect(addResp.executedActions, isNotEmpty);

      // 5. Time block & cultivation mode switch
      int block = 1;
      final blockResp = await hybridService.processUserMessage(
        message: 'Chuyển sang khối trưa',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
        timeBlockIndex: block,
        onChangeTimeBlock: (b) => block = b,
      );
      expect(geminiCallCount, 0);
      expect(block, 2);
      expect(blockResp.providerLabel, AgriAiAgentService.localProviderLabel);
    });

    test(
        'Nutrition deviation routes to Gemini with pre-computed context, executes log_nutrition_deviation + Undo, and handles empty replyText',
        () async {
      SharedPreferences.setMockInitialValues({});
      final controller = FarmPlotController(autoFetchWeather: false);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final library = AgriLibraryController();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');

      // Mark phEcCheck as done today so log_nutrition_deviation resets it to false
      await controller.setCareTaskDone(CareTaskType.phEcCheck, true);
      expect(controller.isCareTaskDoneToday(CareTaskType.phEcCheck), isTrue);

      final firstBedBefore = controller.activePlot!.beds.first;
      final originalNotes = firstBedBefore.notes;

      Map<String, dynamic>? capturedContext;
      List<Map<String, String>>? capturedHistory;
      int callCount = 0;

      final geminiService = AgriAiAgentService(
        aiChatInvoker: ({
          required String message,
          required List<Map<String, String>> history,
          required Map<String, dynamic> appContext,
        }) async {
          callCount++;
          capturedContext = appContext;
          capturedHistory = history;

          if (callCount == 1) {
            // Simulate live Gemini returning functionCall with EMPTY replyText (integration note #5/#6)
            return {
              'provider': 'gemini',
              'model': 'gemini-2.5-flash',
              'usedFallbackModel': false,
              'cached': false,
              'requiresLocalFallback': false,
              'replyText': '',
              'actions': [
                {
                  'name': 'log_nutrition_deviation',
                  'args': {
                    'deviation_type': 'overdose',
                    'severity': 'critical',
                    'summary':
                        'Lỡ bón quá 5kg NPK 20-20-15; xả nước sạch và ngưng bón 5 ngày.',
                    'pause_fertilizing_days': 5,
                    'target_bed_name': '',
                    'recommend_ph_ec_check': true,
                  },
                },
              ],
            };
          }

          // Second call: missed schedule with cached flag
          return {
            'provider': 'gemini',
            'model': 'gemini-2.5-flash',
            'usedFallbackModel': false,
            'cached': true,
            'requiresLocalFallback': false,
            'replyText':
                'Đã ghi nhận quên bón 4 ngày. Tuyệt đối không bón gấp đôi liều.',
            'actions': [
              {
                'name': 'log_nutrition_deviation',
                'args': {
                  'deviation_type': 'missed_schedule',
                  'severity': 'moderate',
                  'summary': 'Quên bón phân 4 ngày; bón lại 1 liều chuẩn.',
                  'pause_fertilizing_days': 0,
                  'target_bed_name': 'Luống 2',
                  'recommend_ph_ec_check': true,
                },
              },
            ],
          };
        },
      );

      // Send 10 turns of history to verify 6-turn cap
      final longHistory = List.generate(
        10,
        (i) => {'role': i.isEven ? 'user' : 'model', 'text': 'Lượt lịch sử $i'},
      );

      // 1. Overdose query -> must invoke Gemini with pre-computed nutritionDeviation
      final overdoseResp = await geminiService.processUserMessage(
        message: 'Nay lỡ bón quá 5 kg NPK 20-20-15 mất rồi, phải làm sao?',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
        timeBlockIndex: 1,
        history: longHistory,
      );

      expect(callCount, 1);
      expect(capturedHistory, isNotNull);
      expect(capturedHistory!.length, 6);
      expect(capturedContext, isNotNull);
      expect(capturedContext!['nutritionDeviation'], isA<Map<String, dynamic>>());

      final devCtx =
          capturedContext!['nutritionDeviation'] as Map<String, dynamic>;
      expect(devCtx['type'], 'overdose');
      expect(devCtx['npkRatio'], '20-20-15');
      expect(devCtx['appliedProductGrams'], 5000.0);
      final appliedNpk = devCtx['appliedNpkGrams'] as Map<String, dynamic>;
      expect(appliedNpk['n'], 1000.0);
      expect(appliedNpk['p'], 1000.0);
      expect(appliedNpk['k'], 750.0);
      expect((devCtx['overdosePct'] as num), greaterThan(0));

      // Verify empty replyText from Gemini was enriched with full Vietnamese recovery guide
      expect(overdoseResp.providerLabel, 'Gemini AI');
      expect(overdoseResp.replyText, contains('Phác đồ xử lý'));
      expect(overdoseResp.replyText, contains('1000g'));
      expect(overdoseResp.replyText, contains('5 ngày'));
      expect(overdoseResp.executedActions, hasLength(1));

      // Verify bed notes updated & phEcCheck reset to false
      final firstBedAfter = controller.activePlot!.beds.first;
      expect(firstBedAfter.notes, contains('Lỡ bón quá 5kg NPK 20-20-15'));
      expect(firstBedAfter.notes, contains(originalNotes));
      expect(controller.isCareTaskDoneToday(CareTaskType.phEcCheck), isFalse);

      // Undo restores both previous bed notes and phEcCheck == true
      await overdoseResp.executedActions.first.undo();
      expect(controller.activePlot!.beds.first.notes, originalNotes);
      expect(controller.isCareTaskDoneToday(CareTaskType.phEcCheck), isTrue);

      // 2. Missed schedule query -> routes to Gemini with missed_schedule context & cached label
      final missedResp = await geminiService.processUserMessage(
        message: 'Quên bón phân 4 ngày rồi',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
        timeBlockIndex: 1,
      );

      expect(callCount, 2);
      expect(missedResp.providerLabel, 'Gemini AI (Cache)');
      final missedCtx =
          capturedContext!['nutritionDeviation'] as Map<String, dynamic>;
      expect(missedCtx['type'], 'missed_schedule');
      expect(missedCtx['missedDays'], 4);
      expect(missedCtx['noDoubleDosingRule'], isTrue);
      expect(controller.activePlot!.beds[1].notes, contains('Quên bón phân 4 ngày'));
      await missedResp.executedActions.first.undo();
      expect(
        controller.activePlot!.beds[1].notes,
        isNot(contains('Quên bón phân 4 ngày')),
      );
    });

    test(
        'Tier 3 Offline Fallback handles overdose, underdose/rain washout, missed schedule, wrong timing & pH/EC imbalance with Undo',
        () async {
      SharedPreferences.setMockInitialValues({});
      final controller = FarmPlotController(autoFetchWeather: false);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final library = AgriLibraryController();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');

      final offlineService = AgriAiAgentService(
        aiChatInvoker: ({
          required String message,
          required List<Map<String, String>> history,
          required Map<String, dynamic> appContext,
        }) async {
          return {
            'provider': 'offline_fallback',
            'requiresLocalFallback': true,
            'replyText': '',
            'actions': const [],
          };
        },
      );

      // 1. Overdose offline fallback + Undo
      await controller.setCareTaskDone(CareTaskType.phEcCheck, true);
      final origNotes = controller.activePlot!.beds.first.notes;
      final overdoseOffline = await offlineService.processUserMessage(
        message: 'Nay lỡ bón quá 5 kg NPK 20-20-15 mất rồi, phải làm sao?',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
        timeBlockIndex: 2,
      );
      expect(overdoseOffline.providerLabel, AgriAiAgentService.localProviderLabel);
      expect(overdoseOffline.replyText, contains('Bón quá liều'));
      expect(overdoseOffline.replyText, contains('1000g'));
      expect(overdoseOffline.replyText, contains('750g'));
      expect(overdoseOffline.replyText, contains('%'));
      expect(overdoseOffline.executedActions, hasLength(1));
      expect(controller.isCareTaskDoneToday(CareTaskType.phEcCheck), isFalse);
      expect(controller.activePlot!.beds.first.notes, isNot(origNotes));

      await overdoseOffline.executedActions.first.undo();
      expect(controller.activePlot!.beds.first.notes, origNotes);
      expect(controller.isCareTaskDoneToday(CareTaskType.phEcCheck), isTrue);

      // 2. Underdose / Rain washout offline fallback + Undo
      final washoutOffline = await offlineService.processUserMessage(
        message: 'Mưa lớn trôi hết phân rồi, phải làm sao?',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: const WeatherAdvisory(
          locationName: 'Đà Lạt, Lâm Đồng',
          temperatureC: 21.0,
          humidityPct: 88,
          windSpeedKmh: 12.0,
          rainProbabilityPct: 80,
          conditionVi: 'Có mưa rào',
          sprayStatus: 'Không nên phun',
          sprayLevel: 'bad',
          sprayAdvice: 'Mưa lớn dễ rửa trôi phân thuốc.',
          fungalRiskLevel: 'Cao',
          fungalAlert: 'Ẩm độ cao dễ phát sinh sương mai.',
          recommendedWeatherScenario: 'heavyRain',
          isLiveOpenMeteo: false,
        ),
        timeBlockIndex: 1,
      );
      expect(washoutOffline.providerLabel, AgriAiAgentService.localProviderLabel);
      expect(washoutOffline.replyText, contains('Rửa trôi'));
      expect(washoutOffline.replyText, contains('50% + 50%'));
      expect(washoutOffline.executedActions, hasLength(1));
      await washoutOffline.executedActions.first.undo();
      expect(controller.activePlot!.beds.first.notes, origNotes);

      // 3. Missed schedule offline fallback (strict NO double-dosing rule) + Undo
      final missedOffline = await offlineService.processUserMessage(
        message: 'Quên bón phân 4 ngày rồi',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
        timeBlockIndex: 4,
      );
      expect(missedOffline.providerLabel, AgriAiAgentService.localProviderLabel);
      expect(missedOffline.replyText, contains('4 ngày'));
      expect(missedOffline.replyText, contains('KHÔNG bón gấp đôi'));
      expect(missedOffline.executedActions, hasLength(1));
      await missedOffline.executedActions.first.undo();
      expect(controller.activePlot!.beds.first.notes, origNotes);

      // 4. Wrong timing (night Khối 4) & pH/EC imbalance deterministic engine check
      const engine = NutritionDeviationEngine();
      final report = offlineService.analyzePlot(
        plot: controller.activePlot!,
        library: library,
        weather: weather,
        timeBlockIndex: 1,
      );

      final nightWrong = engine.analyze(
        message: 'Lỡ bón phân ban đêm lúc 20h thì xử lý sao?',
        plot: controller.activePlot!,
        report: report,
        library: library,
        weather: weather,
        timeBlock: report.timeBlock,
      );
      expect(nightWrong, isNotNull);
      expect(nightWrong!.type, NutritionDeviationType.wrongTiming);
      expect(nightWrong.wrongTimingWindow, 'night_block4');

      final phEcOff = engine.analyze(
        message: 'Đo pH vườn lên 7.6, EC tận 3.1 mS/cm phải làm sao?',
        plot: controller.activePlot!,
        report: report,
        library: library,
        weather: weather,
        timeBlock: report.timeBlock,
      );
      expect(phEcOff, isNotNull);
      expect(phEcOff!.type, NutritionDeviationType.phEcImbalance);
      expect(phEcOff.measuredPh, 7.6);
      expect(phEcOff.measuredEc, 3.1);
      expect(phEcOff.severity, NutritionDeviationSeverity.critical);

      // Verify lạng unit & default 16-16-8 NPK fallback
      final langOverdose = engine.analyze(
        message: 'Lỡ bón quá 5 lạng phân NPK cho luống xà lách',
        plot: controller.activePlot!,
        report: report,
        library: library,
        weather: weather,
        timeBlock: report.timeBlock,
      );
      expect(langOverdose, isNotNull);
      expect(langOverdose!.type, NutritionDeviationType.overdose);
      expect(langOverdose.appliedProductGrams, 500.0);
      expect(langOverdose.fertilizerSpec?.npkRatioText, '16-16-8');
      expect(langOverdose.appliedNGrams, 80.0);
      expect(langOverdose.appliedPGrams, 80.0);
      expect(langOverdose.appliedKGrams, 40.0);
      expect(langOverdose.targetBedName, contains('Xà lách'));
    });

    test(
        'Standalone direct Gemini mode skips localhost backend and runs 2-tier model fallback (gemini-2.5-flash -> gemini-2.5-flash-lite)',
        () async {
      AgriAiAgentService.clearDirectGeminiCache();
      SharedPreferences.setMockInitialValues({});
      final controller = FarmPlotController(autoFetchWeather: false);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final library = AgriLibraryController();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');

      final strictApi = _StrictNoBackendApiClient();
      final requestedUrls = <String>[];

      final standaloneService = AgriAiAgentService(
        apiClient: strictApi,
        directApiKeyOverride: 'unit-test-dummy-key',
        directHttpRequester: ({
          required String method,
          required String url,
          Map<String, dynamic>? body,
          Map<String, String>? headers,
          Duration timeout = const Duration(seconds: 20),
        }) async {
          requestedUrls.add(url);
          if (url.contains('/models/gemini-2.5-flash:generateContent')) {
            // Simulate primary failure (429 / 503 / empty candidates)
            return null;
          }
          if (url.contains('/models/gemini-2.5-flash-lite:generateContent')) {
            return {
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {
                        'text':
                            'Đã ghi nhận bón quá liều qua mô hình dự phòng Lite. Hãy xả nước sạch và tạm ngưng bón 5 ngày.',
                      },
                      {
                        'functionCall': {
                          'name': 'log_nutrition_deviation',
                          'args': {
                            'deviation_type': 'overdose',
                            'severity': 'critical',
                            'summary':
                                'Quá liều 5kg NPK 20-20-15; xả nước loãng và ngưng bón 5 ngày.',
                            'pause_fertilizing_days': 5,
                            'target_bed_name': '',
                            'recommend_ph_ec_check': true,
                          },
                        },
                      },
                    ],
                  },
                },
              ],
            };
          }
          return null;
        },
      );

      final resp = await standaloneService.processUserMessage(
        message: 'Nay lỡ bón quá 5 kg NPK 20-20-15 mất rồi, xử lý sao?',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
        timeBlockIndex: 1,
      );

      // Must NEVER probe localhost 127.0.0.1:8080 when direct key is present
      expect(strictApi.postAiChatCalls, 0);
      expect(requestedUrls, hasLength(2));
      expect(
        requestedUrls[0],
        contains('/models/gemini-2.5-flash:generateContent'),
      );
      expect(
        requestedUrls[1],
        contains('/models/gemini-2.5-flash-lite:generateContent'),
      );
      expect(resp.providerLabel, 'Gemini AI (Lite)');
      expect(resp.replyText, contains('xả nước sạch'));
      expect(resp.executedActions, hasLength(1));
      expect(
        controller.activePlot!.beds.first.notes,
        contains('Quá liều 5kg NPK 20-20-15'),
      );

      // Verify empty candidates/parts on primary also triggers tier-2 fallback
      AgriAiAgentService.clearDirectGeminiCache();
      final emptyPartsUrls = <String>[];
      final emptyPartsService = AgriAiAgentService(
        apiClient: strictApi,
        directApiKeyOverride: 'unit-test-dummy-key',
        directHttpRequester: ({
          required String method,
          required String url,
          Map<String, dynamic>? body,
          Map<String, String>? headers,
          Duration timeout = const Duration(seconds: 20),
        }) async {
          emptyPartsUrls.add(url);
          if (url.contains('gemini-2.5-flash:generateContent')) {
            return {
              'candidates': [
                {
                  'content': {
                    'parts': <Map<String, dynamic>>[],
                  },
                },
              ],
            };
          }
          return {
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'Phản hồi dự phòng khi primary rỗng parts.'},
                  ],
                },
              },
            ],
          };
        },
      );

      final rawFallback = await emptyPartsService.callDirectGeminiForTest(
        message: 'Tư vấn lịch bón cho tuần tới',
        appContext: const {'plot': 'v1'},
      );
      expect(emptyPartsUrls, hasLength(2));
      expect(rawFallback, isNotNull);
      expect(rawFallback!['model'], 'gemini-2.5-flash-lite');
      expect(rawFallback['usedFallbackModel'], isTrue);
      expect(rawFallback['cached'], isFalse);

      // Verify dev mode (no direct key) preserves backend-first behavior
      final recordingBackend = _RecordingBackendApiClient();
      final devModeService = AgriAiAgentService(
        apiClient: recordingBackend,
        directApiKeyOverride: '',
      );
      final devResp = await devModeService.processUserMessage(
        message: 'Tư vấn tổng thể lịch bón tuần tới giúp tôi',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
        timeBlockIndex: 1,
      );
      expect(recordingBackend.postAiChatCalls, 1);
      expect(devResp.replyText, 'Phản hồi từ backend cục bộ.');
    });

    test(
        'Standalone direct Gemini TTL cache hits on unchanged context, invalidates on context/history/TTL change, and clears cleanly',
        () async {
      AgriAiAgentService.clearDirectGeminiCache();
      SharedPreferences.setMockInitialValues({});
      final controller = FarmPlotController(autoFetchWeather: false);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final library = AgriLibraryController();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');

      final strictApi = _StrictNoBackendApiClient();
      var fakeNow = DateTime(2026, 12, 25, 9, 0, 0);
      int httpCalls = 0;

      final cachedService = AgriAiAgentService(
        apiClient: strictApi,
        directApiKeyOverride: 'unit-test-dummy-key',
        clock: () => fakeNow,
        directHttpRequester: ({
          required String method,
          required String url,
          Map<String, dynamic>? body,
          Map<String, String>? headers,
          Duration timeout = const Duration(seconds: 20),
        }) async {
          httpCalls++;
          return {
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'Khuyến nghị dinh dưỡng lần gọi #$httpCalls'},
                  ],
                },
              },
            ],
          };
        },
      );

      // 1. First query -> live direct Gemini call
      final first = await cachedService.processUserMessage(
        message: 'Tư vấn kế hoạch chăm sóc cà chua tuần này',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
        timeBlockIndex: 1,
        history: const [
          {'role': 'user', 'text': 'Vườn đang ra hoa'},
        ],
      );
      expect(strictApi.postAiChatCalls, 0);
      expect(httpCalls, 1);
      expect(first.providerLabel, 'Gemini AI');
      expect(first.replyText, contains('#1'));

      // 2. Same message (different spacing/case) + same context + same history -> CACHE HIT (0 HTTP calls)
      fakeNow = fakeNow.add(const Duration(seconds: 60));
      final second = await cachedService.processUserMessage(
        message: '  tư vấn   kế hoạch chăm sóc cà chua tuần này  ',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
        timeBlockIndex: 1,
        history: const [
          {'role': 'user', 'text': 'Vườn đang ra hoa'},
        ],
      );
      expect(httpCalls, 1);
      expect(second.providerLabel, 'Gemini AI (Cache)');
      expect(second.replyText, contains('#1'));

      // 3. Context changes (toggle care task) -> cache miss -> new HTTP call
      await controller.setCareTaskDone(CareTaskType.watering, true);
      final afterContextChange = await cachedService.processUserMessage(
        message: 'Tư vấn kế hoạch chăm sóc cà chua tuần này',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
        timeBlockIndex: 1,
        history: const [
          {'role': 'user', 'text': 'Vườn đang ra hoa'},
        ],
      );
      expect(httpCalls, 2);
      expect(afterContextChange.providerLabel, 'Gemini AI');
      expect(afterContextChange.replyText, contains('#2'));

      // 4. History tail changes -> cache miss -> new HTTP call
      final afterHistoryChange = await cachedService.processUserMessage(
        message: 'Tư vấn kế hoạch chăm sóc cà chua tuần này',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
        timeBlockIndex: 1,
        history: const [
          {'role': 'user', 'text': 'Vườn đã đậu quả non'},
        ],
      );
      expect(httpCalls, 3);
      expect(afterHistoryChange.providerLabel, 'Gemini AI');
      expect(afterHistoryChange.replyText, contains('#3'));

      // 5. TTL expiration (> 300s) -> cache miss -> new HTTP call
      fakeNow = fakeNow.add(const Duration(seconds: 301));
      final afterExpiry = await cachedService.processUserMessage(
        message: 'Tư vấn kế hoạch chăm sóc cà chua tuần này',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
        timeBlockIndex: 1,
        history: const [
          {'role': 'user', 'text': 'Vườn đã đậu quả non'},
        ],
      );
      expect(httpCalls, 4);
      expect(afterExpiry.providerLabel, 'Gemini AI');
      expect(afterExpiry.replyText, contains('#4'));

      // 6. clearDirectGeminiCache forces fresh fetch immediately
      AgriAiAgentService.clearDirectGeminiCache();
      final afterClear = await cachedService.processUserMessage(
        message: 'Tư vấn kế hoạch chăm sóc cà chua tuần này',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
        timeBlockIndex: 1,
        history: const [
          {'role': 'user', 'text': 'Vườn đã đậu quả non'},
        ],
      );
      expect(httpCalls, 5);
      expect(afterClear.providerLabel, 'Gemini AI');
      expect(afterClear.replyText, contains('#5'));
    });

    test(
        'New nutrition screen IDs have exact Flutter/Backend parity and 0đ Local-First routing',
        () async {
      AgriAiAgentService.clearDirectGeminiCache();
      SharedPreferences.setMockInitialValues({});
      final controller = FarmPlotController(autoFetchWeather: false);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      final library = AgriLibraryController();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');

      // 1. Exact screen registry parity with backend GEMINI_TOOL_DECLARATIONS
      expect(
        AgriAiAgentService.availableAppScreens.keys.toList(),
        [
          'farm_tab',
          'map_picker',
          'nutrition_calc',
          'fertilizer_sub',
          'tank_mix',
          'feeding_calendar',
          'economics_calc',
          'dosage_calc',
          'symptom_checker',
          'library',
          'cultivation_tips',
          'news',
          'community',
        ],
      );
      expect(
        AgriAiAgentService.availableAppScreens['fertilizer_sub'],
        'Quy đổi phân bón sẵn có',
      );
      expect(
        AgriAiAgentService.availableAppScreens['tank_mix'],
        'Kiểm tra tương kỵ pha phân',
      );
      expect(
        AgriAiAgentService.availableAppScreens['feeding_calendar'],
        'Lịch bón phân co giãn',
      );

      // 2. Hybrid Local-First (0đ): Vietnamese navigation queries trigger 0 Gemini calls
      int geminiCalls = 0;
      final hybridService = AgriAiAgentService(
        aiChatInvoker: ({
          required String message,
          required List<Map<String, String>> history,
          required Map<String, dynamic> appContext,
        }) async {
          geminiCalls++;
          return {
            'provider': 'gemini',
            'requiresLocalFallback': false,
            'replyText': 'Unexpected remote call',
            'actions': const [],
          };
        },
      );

      final expectedRoutes = <String, (String, String)>{
        'quy đổi phân bón': ('fertilizer_sub', 'Quy đổi phân bón sẵn có'),
        'thay thế phân ở nhà': ('fertilizer_sub', 'Quy đổi phân bón sẵn có'),
        'kiểm tra tương kỵ': ('tank_mix', 'Kiểm tra tương kỵ pha phân'),
        'pha chung canxi với lân': ('tank_mix', 'Kiểm tra tương kỵ pha phân'),
        'lịch bón phân': ('feeding_calendar', 'Lịch bón phân co giãn'),
      };

      for (final entry in expectedRoutes.entries) {
        String? openedScreen;
        final resp = await hybridService.processUserMessage(
          message: entry.key,
          plot: controller.activePlot!,
          farmController: controller,
          library: library,
          weather: weather,
          onNavigateScreen: (screenId, {String? query}) {
            openedScreen = screenId;
          },
        );
        expect(geminiCalls, 0, reason: 'Query "${entry.key}" must stay 0đ local');
        expect(resp.providerLabel, AgriAiAgentService.localProviderLabel);
        expect(openedScreen, entry.value.$1);
        expect(resp.navigatedScreenLabel, entry.value.$2);
        expect(resp.executedActions, hasLength(1));
        expect(resp.executedActions.first.isNavigation, isTrue);
      }

      // 3. Direct Gemini tool declarations & system prompt include all 3 new screen IDs
      Map<String, dynamic>? capturedPayload;
      final directService = AgriAiAgentService(
        directApiKeyOverride: 'unit-test-dummy-key',
        directHttpRequester: ({
          required String method,
          required String url,
          Map<String, dynamic>? body,
          Map<String, String>? headers,
          Duration timeout = const Duration(seconds: 20),
        }) async {
          capturedPayload = body;
          return {
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'text': 'Tôi đã mở sẵn 3 công cụ dinh dưỡng cho bạn.',
                    },
                    {
                      'functionCall': {
                        'name': 'open_app_screen',
                        'args': {'screen_id': 'fertilizer_sub', 'query': ''},
                      },
                    },
                    {
                      'functionCall': {
                        'name': 'open_app_screen',
                        'args': {'screen_id': 'tank_mix', 'query': ''},
                      },
                    },
                    {
                      'functionCall': {
                        'name': 'open_app_screen',
                        'args': {'screen_id': 'feeding_calendar', 'query': ''},
                      },
                    },
                  ],
                },
              },
            ],
          };
        },
      );

      final openedByGemini = <String>[];
      final geminiResp = await directService.processUserMessage(
        message: 'Tư vấn giúp tôi cách quy đổi phân, kiểm tra tương kỵ và lịch bón',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
        onNavigateScreen: (screenId, {String? query}) {
          openedByGemini.add(screenId);
        },
      );

      expect(openedByGemini, ['fertilizer_sub', 'tank_mix', 'feeding_calendar']);
      expect(geminiResp.executedActions, hasLength(3));
      expect(capturedPayload, isNotNull);

      final sysText = ((capturedPayload!['systemInstruction']
              as Map<String, dynamic>)['parts'] as List<dynamic>)
          .first['text'] as String;
      expect(sysText, contains('fertilizer_sub'));
      expect(sysText, contains('tank_mix'));
      expect(sysText, contains('feeding_calendar'));

      final decls = ((capturedPayload!['tools'] as List<dynamic>).first
          as Map<String, dynamic>)['functionDeclarations'] as List<dynamic>;
      final openDecl = decls.cast<Map<String, dynamic>>().firstWhere(
            (d) => d['name'] == 'open_app_screen',
          );
      final screenEnum = ((openDecl['parameters']
              as Map<String, dynamic>)['properties']
          as Map<String, dynamic>)['screen_id']['enum'] as List<dynamic>;
      expect(screenEnum, containsAll(['fertilizer_sub', 'tank_mix', 'feeding_calendar']));
    });
  });

  group('UI Integration — MainShell, FarmManagementTab & NutritionCalculator',
      () {
    testWidgets(
        'FarmManagementTab opens Quy đổi phân bón, Kiểm tra tương kỵ & Lịch bón co giãn cleanly',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final farmCtrl = FarmPlotController(autoFetchWeather: false);
      final nutritionCtrl = FarmNutritionController();
      final library = AgriLibraryController();

      await tester.pumpWidget(
        MaterialApp(
          home: MainShellScreen(
            controller: nutritionCtrl,
            library: library,
            farmController: farmCtrl,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));

      // Scroll the main vertical ListView on Tab 0 to bring the Smart Nutrition Tools card into view
      final verticalScrollable = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      );
      await tester.scrollUntilVisible(
        find.text('Quy đổi phân bón'),
        160,
        scrollable: verticalScrollable.first,
      );
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('Quy đổi phân bón'), findsOneWidget);
      expect(find.text('Kiểm tra tương kỵ'), findsOneWidget);
      expect(find.text('Lịch bón co giãn'), findsOneWidget);

      // Tap Quy đổi phân bón
      await tester.ensureVisible(find.text('Quy đổi phân bón'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Quy đổi phân bón'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(FertilizerSubstitutionScreen), findsOneWidget);
      Navigator.of(tester.element(find.byType(FertilizerSubstitutionScreen)))
          .pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Tap Kiểm tra tương kỵ
      await tester.ensureVisible(find.text('Kiểm tra tương kỵ'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Kiểm tra tương kỵ'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(TankMixCheckerScreen), findsOneWidget);
      Navigator.of(tester.element(find.byType(TankMixCheckerScreen))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Tap Lịch bón co giãn
      await tester.ensureVisible(find.text('Lịch bón co giãn'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Lịch bón co giãn'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(AdaptiveFeedingCalendarScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'NutritionCalculatorScreen shortcuts open FertilizerSubstitution & TankMixChecker with current targets',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final nutritionCtrl = FarmNutritionController();
      final library = AgriLibraryController();

      await tester.pumpWidget(
        MaterialApp(
          home: NutritionCalculatorScreen(
            controller: nutritionCtrl,
            library: library,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      final verticalScrollable = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      );
      await tester.scrollUntilVisible(
        find.text('Kiểm tra tương kỵ bồn pha'),
        200,
        scrollable: verticalScrollable.first,
      );
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.text('Tiện ích dinh dưỡng nâng cao'), findsOneWidget);
      expect(find.text('Quy đổi phân có sẵn'), findsOneWidget);
      expect(find.text('Kiểm tra tương kỵ bồn pha'), findsOneWidget);

      // Jump to FertilizerSubstitutionScreen and verify calculated N/P/K targets were passed
      await tester.ensureVisible(find.text('Quy đổi phân có sẵn'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Quy đổi phân có sẵn'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(FertilizerSubstitutionScreen), findsOneWidget);
      final subWidget = tester.widget<FertilizerSubstitutionScreen>(
        find.byType(FertilizerSubstitutionScreen),
      );
      expect(subWidget.initialTargetN, isNotNull);
      expect(subWidget.initialTargetN!, greaterThan(0));
      expect(subWidget.initialTargetP, isNotNull);
      expect(subWidget.initialTargetK, isNotNull);
      expect(subWidget.onOpenTankMix, isNotNull);

      Navigator.of(tester.element(find.byType(FertilizerSubstitutionScreen)))
          .pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Jump to TankMixCheckerScreen
      await tester.ensureVisible(find.text('Kiểm tra tương kỵ bồn pha'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Kiểm tra tương kỵ bồn pha'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(TankMixCheckerScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
