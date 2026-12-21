import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agro_ot_mobile/core/utils/voice_assistant_helper.dart';
import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:agro_ot_mobile/data/models/farm_plot_models.dart';
import 'package:agro_ot_mobile/data/repositories/farm_plot_repository.dart';
import 'package:agro_ot_mobile/domain/services/agri_ai_agent_service.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_plot_controller.dart';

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
  });
}
