import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/data/datasources/remote/agro_api_client.dart';
import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:agro_ot_mobile/data/models/farm_plot_models.dart';
import 'package:agro_ot_mobile/data/repositories/agri_library_repository.dart';
import 'package:agro_ot_mobile/domain/services/adaptive_feeding_schedule_service.dart';
import 'package:agro_ot_mobile/domain/services/agri_ai_agent_service.dart';
import 'package:agro_ot_mobile/domain/services/nutrition_deviation_engine.dart';
import 'package:agro_ot_mobile/presentation/screens/tabs/ai_agent_tab.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_plot_controller.dart';
import 'package:agro_ot_mobile/presentation/widgets/formatted_ai_text.dart';

class _OfflineTestApiClient extends AgroApiClient {
  const _OfflineTestApiClient() : super(baseUrl: '');

  @override
  Future<bool> checkHealth() async => false;

  @override
  Future<List<CommunityPostModel>?> fetchCommunityPosts() async => const [];
}

const List<String> _forbiddenDecorativeEmojis = [
  '🤖',
  '🎉',
  '👉',
  '💧',
  '📊',
  '🌿',
  '🛡️',
  '⚠️',
  '✅',
  '🔄',
  '⏱️',
  '📝',
  '📋',
  '🧭',
  '🌙',
  '🌦️',
  '🌱',
  '↩️',
  '⬜',
  '💡',
  '🚨',
  '🟠',
  '🟡',
  '🧪',
  '📅',
  '🛠️',
  '⏸️',
];

void _assertScientificPlainText(String text, {String? reason}) {
  for (final emoji in _forbiddenDecorativeEmojis) {
    expect(
      text,
      isNot(contains(emoji)),
      reason: '${reason ?? 'output'} must not contain decorative emoji $emoji',
    );
  }
  expect(text, isNot(contains('***')), reason: reason);
  expect(text, isNot(contains('**')), reason: reason);
  expect(text, isNot(contains('*')), reason: reason);
  expect(text, isNot(contains('###')), reason: reason);
  expect(text, isNot(contains('##')), reason: reason);
  expect(text, isNot(contains('---')), reason: reason);
  expect(text, isNot(contains('___')), reason: reason);
  expect(text, isNot(contains('`')), reason: reason);
}

Future<(FarmPlotController, AgriLibraryController)> _createReadyEnv({
  bool withStandardBeds = true,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final farmCtrl = FarmPlotController(autoFetchWeather: false);
  final library = AgriLibraryController(
    repository: const AgriLibraryRepository(apiClient: _OfflineTestApiClient()),
  );
  for (int i = 0; i < 50 && (!farmCtrl.isReady || !library.isReady); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
  if (withStandardBeds && farmCtrl.activePlot != null) {
    final plot = farmCtrl.activePlot!;
    await farmCtrl.updatePlot(
      plot.copyWith(
        cultivationMode: CultivationMode.intercropping,
        areaM2: 120.0,
        beds: const [
          FarmPlotBed(
            id: 'bed_tomato_1',
            bedName: 'Luống 1 - Cà chua',
            cropId: 'tomato',
            cropNameVi: 'Cà chua',
            emoji: '🍅',
            stageCode: 'vegetative',
            bedAreaM2: 40.0,
            plantCount: 100,
            notes: '',
          ),
          FarmPlotBed(
            id: 'bed_lettuce_2',
            bedName: 'Luống 2 - Rau xà lách',
            cropId: 'lettuce',
            cropNameVi: 'Rau xà lách',
            emoji: '🥬',
            stageCode: 'vegetative',
            bedAreaM2: 30.0,
            plantCount: 150,
            notes: '',
          ),
        ],
      ),
    );
  }
  return (farmCtrl, library);
}

Future<void> _setViewport(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Group 1 — Provider Identity, Technical Formatting & Deviation Priority',
      () {
    test(
        'AgriAiAgentService.localProviderLabel matches AgriLib Local Engine and question answers have zero emojis + provenance',
        () async {
      expect(
        AgriAiAgentService.localProviderLabel,
        'AgriLib Local Engine (Offline)',
      );

      final env = await _createReadyEnv();
      final controller = env.$1;
      final library = env.$2;
      addTearDown(() {
        controller.dispose();
        library.dispose();
      });

      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');
      int geminiCalls = 0;
      final service = AgriAiAgentService(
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

      final questions = [
        'Hôm nay cần làm gì?',
        'Bón phân gì hôm nay?',
        'Pha pH/EC chung như thế nào?',
        'Thời tiết hôm nay?',
        'Chi tiết từng luống trong vườn',
      ];

      for (final q in questions) {
        final resp = await service.processUserMessage(
          message: q,
          plot: controller.activePlot!,
          farmController: controller,
          library: library,
          weather: weather,
          timeBlockIndex: 1,
        );
        expect(
          resp.providerLabel,
          AgriAiAgentService.localProviderLabel,
          reason: 'Question: $q | reply=${resp.replyText}',
        );
        expect(resp.replyText, contains('Nguồn:'));
        _assertScientificPlainText(resp.replyText, reason: 'Question: $q');
      }
      expect(geminiCalls, 0);
    });

    test(
        'NutritionDeviationEngine keeps Layer 2 Gemini online priority and zero-emoji offline recovery',
        () async {
      final env = await _createReadyEnv();
      final controller = env.$1;
      final library = env.$2;
      addTearDown(() {
        controller.dispose();
        library.dispose();
      });

      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');

      // Online Mode -> Gemini Layer 2 MUST be called for deviation troubleshooting
      int onlineGeminiCalls = 0;
      final onlineService = AgriAiAgentService(
        aiChatInvoker: ({
          required String message,
          required List<Map<String, String>> history,
          required Map<String, dynamic> appContext,
        }) async {
          onlineGeminiCalls++;
          return {
            'provider': 'gemini',
            'requiresLocalFallback': false,
            'replyText': 'Đã tiếp nhận xử lý lệch dinh dưỡng từ Gemini.',
            'actions': const [],
          };
        },
      );

      final onlineResp = await onlineService.processUserMessage(
        message: 'Lỡ bón quá 2kg NPK hôm nay phải xử lý thế nào?',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
        useRemoteAi: true,
      );
      expect(onlineGeminiCalls, 1);
      expect(onlineResp.providerLabel, 'Gemini AI');

      // Offline Mode -> NutritionDeviationEngine protocol with localProviderLabel & zero emojis
      const engine = NutritionDeviationEngine();
      final report = onlineService.analyzePlot(
        plot: controller.activePlot!,
        library: library,
        weather: weather,
        timeBlockIndex: 1,
      );
      final deviation = engine.analyze(
        message: 'Lỡ bón quá 2kg NPK 16-16-8 cho cà chua',
        plot: controller.activePlot!,
        report: report,
        library: library,
        weather: weather,
        timeBlock: report.timeBlock,
      );
      expect(deviation, isNotNull);

      final offlineResp = await engine.buildOfflineRecoveryResponse(
        analysis: deviation!,
        plot: controller.activePlot!,
        farmController: controller,
        weather: weather,
        timeBlock: report.timeBlock,
      );
      expect(offlineResp.providerLabel, AgriAiAgentService.localProviderLabel);
      expect(offlineResp.replyText, contains('Bón quá liều'));
      expect(offlineResp.replyText, contains('Phác đồ xử lý'));
      expect(offlineResp.replyText, contains('Nguồn:'));
      _assertScientificPlainText(
        offlineResp.replyText,
        reason: 'Offline deviation recovery',
      );
    });
  });

  group('Group 2 — Extended Local CRUD Commands & Multi-Intent Chains (0 Gemini + Undo)',
      () {
    test(
        'Supports all 5 new deterministic local CRUD actions with 0 Gemini calls and complete Undo',
        () async {
      final env = await _createReadyEnv();
      final controller = env.$1;
      final library = env.$2;
      addTearDown(() {
        controller.dispose();
        library.dispose();
      });

      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');
      int geminiCalls = 0;
      final service = AgriAiAgentService(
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

      // 1. Change Bed Growth Stage + Undo
      final stageResp = await service.processUserMessage(
        message: 'Chuyển luống 1 sang giai đoạn ra hoa',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(stageResp.providerLabel, AgriAiAgentService.localProviderLabel);
      expect(stageResp.replyText, contains('[ĐÃ THỰC THI]'));
      _assertScientificPlainText(stageResp.replyText);
      expect(controller.activePlot!.beds.first.stageCode, 'flowering');
      expect(stageResp.executedActions, hasLength(1));
      await stageResp.executedActions.first.undo();
      expect(controller.activePlot!.beds.first.stageCode, 'vegetative');

      // 2. Update Bed Plant Count and Area + Undo
      final editResp = await service.processUserMessage(
        message: 'Sửa luống 1 thành 250 cây 65 m2',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(editResp.replyText, contains('[ĐÃ THỰC THI]'));
      _assertScientificPlainText(editResp.replyText);
      expect(controller.activePlot!.beds.first.plantCount, 250);
      expect(controller.activePlot!.beds.first.bedAreaM2, closeTo(65.0, 0.1));
      await editResp.executedActions.first.undo();
      expect(controller.activePlot!.beds.first.plantCount, 100);
      expect(controller.activePlot!.beds.first.bedAreaM2, closeTo(40.0, 0.1));

      // 3. Add Intercrop to Bed + Undo
      final intercropResp = await service.processUserMessage(
        message: 'Trồng xen 25 cây húng quế vào luống cà chua',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(intercropResp.replyText, contains('[ĐÃ THỰC THI]'));
      expect(intercropResp.replyText, contains('Húng quế'));
      _assertScientificPlainText(intercropResp.replyText);
      expect(
        controller.activePlot!.beds.first.companionCrops.any(
          (c) => c.cropId == 'basil' && c.plantCount == 25,
        ),
        isTrue,
      );
      await intercropResp.executedActions.first.undo();
      expect(controller.activePlot!.beds.first.companionCrops, isEmpty);

      // 4. Append Bed Observation / Note + Undo
      final noteResp = await service.processUserMessage(
        message: 'Ghi chú luống 1: lá xoăn nhẹ lúc trưa nắng',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(noteResp.replyText, contains('[ĐÃ THỰC THI]'));
      _assertScientificPlainText(noteResp.replyText);
      expect(
        controller.activePlot!.beds.first.notes,
        contains('lá xoăn nhẹ lúc trưa nắng'),
      );
      await noteResp.executedActions.first.undo();
      expect(controller.activePlot!.beds.first.notes, isEmpty);

      // 5. Create New Plot + Undo
      final origPlotId = controller.activePlot!.id;
      final origPlotCount = controller.plots.length;
      final createResp = await service.processUserMessage(
        message: 'Tạo vườn mới Khu Nhà Kính B 180 m2',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(createResp.replyText, contains('[ĐÃ THỰC THI]'));
      _assertScientificPlainText(createResp.replyText);
      expect(controller.plots.length, origPlotCount + 1);
      expect(controller.activePlot!.name, 'Khu Nhà Kính B');
      expect(controller.activePlot!.areaM2, closeTo(180.0, 0.1));
      await createResp.executedActions.first.undo();
      expect(controller.plots.length, origPlotCount);
      expect(controller.activePlot!.id, origPlotId);

      expect(geminiCalls, 0);
    });

    test(
        'Multi-intent commands split on và, rồi, ;, đồng thời and support full Undo',
        () async {
      final env = await _createReadyEnv();
      final controller = env.$1;
      final library = env.$2;
      addTearDown(() {
        controller.dispose();
        library.dispose();
      });

      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');
      int geminiCalls = 0;
      final service = AgriAiAgentService(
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

      final chainResp = await service.processUserMessage(
        message:
            'Nay tưới rồi và chuyển luống 1 sang giai đoạn ra hoa; sửa luống 1 thành 220 cây đồng thời ghi chú luống 1: đã kiểm tra rễ ổn định',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );

      expect(chainResp.providerLabel, AgriAiAgentService.localProviderLabel);
      expect(chainResp.replyText, contains('[ĐÃ THỰC THI]'));
      expect(chainResp.executedActions.length, 4);
      _assertScientificPlainText(chainResp.replyText);

      // All 4 mutations applied cleanly
      expect(controller.isCareTaskDoneToday(CareTaskType.watering), isTrue);
      expect(controller.activePlot!.beds.first.stageCode, 'flowering');
      expect(controller.activePlot!.beds.first.plantCount, 220);
      expect(
        controller.activePlot!.beds.first.notes,
        contains('đã kiểm tra rễ ổn định'),
      );

      // Undo in reverse restores EVERY field independently without clobbering
      for (final action in chainResp.executedActions.reversed) {
        await action.undo();
      }
      expect(controller.isCareTaskDoneToday(CareTaskType.watering), isFalse);
      expect(controller.activePlot!.beds.first.stageCode, 'vegetative');
      expect(controller.activePlot!.beds.first.plantCount, 100);
      expect(controller.activePlot!.beds.first.notes, isEmpty);

      // Also verify 'rồi' delimiter explicitly
      final roiResp = await service.processUserMessage(
        message: 'Đã đo pH rồi rồi chuyển luống 2 sang giai đoạn thu hoạch',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(roiResp.executedActions.length, 2);
      expect(controller.isCareTaskDoneToday(CareTaskType.phEcCheck), isTrue);
      expect(controller.activePlot!.beds[1].stageCode, 'fruiting');

      expect(geminiCalls, 0);
    });
  });

  group('Group 3 — All 6 Offline Scientific Solvers Wired into Chat (0 Gemini)',
      () {
    test('Solver 1: Tank-Mix Compatibility computes precipitate verdict & A/B split',
        () async {
      final env = await _createReadyEnv();
      final controller = env.$1;
      final library = env.$2;
      addTearDown(() {
        controller.dispose();
        library.dispose();
      });

      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');
      int geminiCalls = 0;
      final service = AgriAiAgentService(
        aiChatInvoker: ({
          required String message,
          required List<Map<String, String>> history,
          required Map<String, dynamic> appContext,
        }) async {
          geminiCalls++;
          return {'provider': 'gemini', 'replyText': 'Unexpected'};
        },
      );

      final mixResp = await service.processUserMessage(
        message: 'Pha chung Canxi Nitrat với MKP có kết tủa không?',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(mixResp.providerLabel, AgriAiAgentService.localProviderLabel);
      expect(mixResp.replyText, contains('[TƯƠNG KỴ PHA PHÂN]'));
      expect(mixResp.replyText, contains('TƯƠNG KỴ'));
      expect(mixResp.replyText, contains('Bồn A'));
      expect(mixResp.replyText, contains('Bồn B'));
      expect(mixResp.replyText, contains('Thứ tự hòa tan an toàn'));
      expect(mixResp.replyText, contains('Nguồn: AgriLib Tank-Mix Chemistry'));
      _assertScientificPlainText(mixResp.replyText);

      // Quick chip also runs Tank-Mix check locally
      final chipResp = await service.processUserMessage(
        message: 'Kiểm tra tương kỵ phân',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(chipResp.replyText, contains('[TƯƠNG KỴ PHA PHÂN]'));
      expect(chipResp.replyText, contains('Nguồn: AgriLib Tank-Mix Chemistry'));
      _assertScientificPlainText(chipResp.replyText);

      expect(geminiCalls, 0);
    });

    test('Solver 2: Fertilizer Substitution solves NNLS dosage table locally',
        () async {
      final env = await _createReadyEnv();
      final controller = env.$1;
      final library = env.$2;
      addTearDown(() {
        controller.dispose();
        library.dispose();
      });

      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');
      int geminiCalls = 0;
      final service = AgriAiAgentService(
        aiChatInvoker: ({
          required String message,
          required List<Map<String, String>> history,
          required Map<String, dynamic> appContext,
        }) async {
          geminiCalls++;
          return {'provider': 'gemini', 'replyText': 'Unexpected'};
        },
      );

      final subResp = await service.processUserMessage(
        message:
            'Nhà chỉ có phân Ure, Super Lân và Kali Clorua thì dùng thay thế NPK thế nào?',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(subResp.providerLabel, AgriAiAgentService.localProviderLabel);
      expect(subResp.replyText, contains('[QUY ĐỔI PHÂN BÓN]'));
      expect(subResp.replyText, contains('Mục tiêu NPK'));
      expect(
        subResp.replyText,
        contains('Nguồn: FAO EcoCrop · AgriLib Substitution Solver'),
      );
      _assertScientificPlainText(subResp.replyText);

      final chipResp = await service.processUserMessage(
        message: 'Quy đổi phân sẵn có',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(chipResp.replyText, contains('[QUY ĐỔI PHÂN BÓN]'));
      _assertScientificPlainText(chipResp.replyText);

      expect(geminiCalls, 0);
    });

    test('Solver 3: EPPO 40-Disease Symptom Diagnosis outputs ranked EPPO codes',
        () async {
      final env = await _createReadyEnv();
      final controller = env.$1;
      final library = env.$2;
      addTearDown(() {
        controller.dispose();
        library.dispose();
      });

      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');
      int geminiCalls = 0;
      final service = AgriAiAgentService(
        aiChatInvoker: ({
          required String message,
          required List<Map<String, String>> history,
          required Map<String, dynamic> appContext,
        }) async {
          geminiCalls++;
          return {'provider': 'gemini', 'replyText': 'Unexpected'};
        },
      );

      final eppoResp = await service.processUserMessage(
        message: 'Cà chua bị héo xanh ban ngày và thối mạch dẫn',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(eppoResp.providerLabel, AgriAiAgentService.localProviderLabel);
      expect(eppoResp.replyText, contains('[CHẨN ĐOÁN EPPO]'));
      expect(eppoResp.replyText, contains('RALSSO'));
      expect(eppoResp.replyText, contains('Sinh học (Ưu tiên)'));
      expect(eppoResp.replyText, contains('Hóa học (Khi vượt ngưỡng)'));
      expect(eppoResp.replyText, contains('Phòng ngừa'));
      expect(eppoResp.replyText, contains('Nguồn: EPPO Global Database'));
      _assertScientificPlainText(eppoResp.replyText);

      final leafSpotResp = await service.processUserMessage(
        message: 'Cà chua đốm lá phấn trắng và sương mai',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(leafSpotResp.replyText, contains('[CHẨN ĐOÁN EPPO]'));
      expect(leafSpotResp.replyText, contains('EPPO:'));
      _assertScientificPlainText(leafSpotResp.replyText);

      final chipResp = await service.processUserMessage(
        message: 'Chẩn đoán triệu chứng',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(chipResp.replyText, contains('[CHẨN ĐOÁN EPPO]'));
      _assertScientificPlainText(chipResp.replyText);

      expect(geminiCalls, 0);
    });

    test(
        'Solver 4: Adaptive Feeding Schedule yields 7-day weather & pause schedule',
        () async {
      final env = await _createReadyEnv();
      final controller = env.$1;
      final library = env.$2;
      addTearDown(() {
        controller.dispose();
        library.dispose();
      });

      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');
      int geminiCalls = 0;
      final service = AgriAiAgentService(
        feedingScheduleService: const AdaptiveFeedingScheduleService(),
        aiChatInvoker: ({
          required String message,
          required List<Map<String, String>> history,
          required Map<String, dynamic> appContext,
        }) async {
          geminiCalls++;
          return {'provider': 'gemini', 'replyText': 'Unexpected'};
        },
      );

      final schedResp = await service.processUserMessage(
        message: 'Lịch bón tuần này',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(schedResp.providerLabel, AgriAiAgentService.localProviderLabel);
      expect(schedResp.replyText, contains('[LỊCH BÓN CO GIÃN]'));
      expect(schedResp.replyText, contains('Lịch trình chi tiết'));
      expect(
        schedResp.replyText,
        contains('Nguồn: Optimal Transport · Open-Meteo'),
      );
      _assertScientificPlainText(schedResp.replyText);

      // Pause tag in bed.notes integrates into AdaptiveFeedingScheduleService
      final pausedBed = controller.activePlot!.beds.first.copyWith(
        notes: '[01/01 • Bón quá liều • Ngưng bón 4 ngày]',
      );
      await controller.updateBedInActivePlot(pausedBed);
      final pausedResp = await service.processUserMessage(
        message: 'Tuần này bón gì cho vườn?',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(pausedResp.replyText, contains('[LỊCH BÓN CO GIÃN]'));
      expect(pausedResp.replyText, contains('Ngưng bón'));
      _assertScientificPlainText(pausedResp.replyText);

      expect(geminiCalls, 0);
    });

    test('Solver 5: Sprayer Dosage & Crop Economics calculate deterministically',
        () async {
      final env = await _createReadyEnv();
      final controller = env.$1;
      final library = env.$2;
      addTearDown(() {
        controller.dispose();
        library.dispose();
      });

      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');
      int geminiCalls = 0;
      final service = AgriAiAgentService(
        aiChatInvoker: ({
          required String message,
          required List<Map<String, String>> history,
          required Map<String, dynamic> appContext,
        }) async {
          geminiCalls++;
          return {'provider': 'gemini', 'replyText': 'Unexpected'};
        },
      );

      final sprayResp = await service.processUserMessage(
        message: 'Tính bình phun 16L',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(sprayResp.providerLabel, AgriAiAgentService.localProviderLabel);
      expect(sprayResp.replyText, contains('[BÌNH PHUN NÔNG DƯỢC]'));
      expect(sprayResp.replyText, contains('16 L'));
      expect(sprayResp.replyText, contains('ml/m²'));
      expect(sprayResp.replyText, contains('Điều kiện an toàn phun'));
      expect(
        sprayResp.replyText,
        contains('Nguồn: Open-Meteo · AgriLib Sprayer Dosage'),
      );
      _assertScientificPlainText(sprayResp.replyText);

      final sprayCustom = await service.processUserMessage(
        message: 'Pha bình 20L cho 250 m2 rau cải',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(sprayCustom.replyText, contains('[BÌNH PHUN NÔNG DƯỢC]'));
      expect(sprayCustom.replyText, contains('250 m²'));
      expect(sprayCustom.replyText, contains('20 L'));
      _assertScientificPlainText(sprayCustom.replyText);

      final econResp = await service.processUserMessage(
        message: 'Dự toán kinh tế chi phí và lợi nhuận vụ này',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(econResp.providerLabel, AgriAiAgentService.localProviderLabel);
      expect(econResp.replyText, contains('[DỰ TOÁN KINH TẾ]'));
      expect(econResp.replyText, contains('doanh thu'));
      expect(econResp.replyText, contains('Lợi nhuận ròng'));
      expect(
        econResp.replyText,
        contains('Nguồn: FAO EcoCrop · AgriLib Economics Estimator'),
      );
      _assertScientificPlainText(econResp.replyText);

      expect(geminiCalls, 0);
    });

    test(
        'Solver 6: FAO 25-Crop Lookup & Multi-Crop OT Comparison run 100% offline',
        () async {
      final env = await _createReadyEnv();
      final controller = env.$1;
      final library = env.$2;
      addTearDown(() {
        controller.dispose();
        library.dispose();
      });

      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');
      int geminiCalls = 0;
      final service = AgriAiAgentService(
        aiChatInvoker: ({
          required String message,
          required List<Map<String, String>> history,
          required Map<String, dynamic> appContext,
        }) async {
          geminiCalls++;
          return {'provider': 'gemini', 'replyText': 'Unexpected'};
        },
      );

      // 1-crop FAO Profile
      final profileResp = await service.processUserMessage(
        message: 'Thông số và hồ sơ cà chua',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(profileResp.providerLabel, AgriAiAgentService.localProviderLabel);
      expect(profileResp.replyText, contains('[HỒ SƠ FAO]'));
      expect(profileResp.replyText, contains('Solanum lycopersicum'));
      expect(profileResp.replyText, contains('Thông số 4 giai đoạn'));
      expect(profileResp.replyText, contains('Nguồn: FAO EcoCrop'));
      _assertScientificPlainText(profileResp.replyText);

      // Disambiguated short alias ('ớt chuông' vs 'ớt chỉ thiên', 'gừng')
      final gingerResp = await service.processUserMessage(
        message: 'Hồ sơ và cách trồng cây gừng',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(gingerResp.replyText, contains('[HỒ SƠ FAO]'));
      expect(gingerResp.replyText, contains('Zingiber officinale'));
      _assertScientificPlainText(gingerResp.replyText);

      // 2-crop OT Comparison
      final cmpResp = await service.processUserMessage(
        message: 'So sánh cà chua và dưa lưới trồng chung được không?',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(cmpResp.providerLabel, AgriAiAgentService.localProviderLabel);
      expect(cmpResp.replyText, contains('[SO SÁNH CÂY TRỒNG]'));
      expect(cmpResp.replyText, contains('Cà chua'));
      expect(cmpResp.replyText, contains('Dưa lưới'));
      expect(cmpResp.replyText, contains('Chế độ Optimal Transport'));
      expect(cmpResp.replyText, contains('Tương thích xen canh'));
      expect(
        cmpResp.replyText,
        contains('Nguồn: FAO EcoCrop · Optimal Transport'),
      );
      _assertScientificPlainText(cmpResp.replyText);

      // Quick chip comparison using active plot's crops
      final chipCmpResp = await service.processUserMessage(
        message: 'So sánh cây trồng',
        plot: controller.activePlot!,
        farmController: controller,
        library: library,
        weather: weather,
      );
      expect(chipCmpResp.replyText, contains('[SO SÁNH CÂY TRỒNG]'));
      _assertScientificPlainText(chipCmpResp.replyText);

      expect(geminiCalls, 0);
    });
  });

  group('Group 4 — AiAgentTab UI, Chips & Overflow Check', () {
    for (final viewport in const [Size(360, 780), Size(390, 844)]) {
      testWidgets(
        'renders AgriLib Local Engine badge and 6 technical quick chips cleanly at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (WidgetTester tester) async {
          await _setViewport(tester, viewport);
          late FarmPlotController farmCtrl;
          late AgriLibraryController library;

          await tester.runAsync(() async {
            final pair = await _createReadyEnv();
            farmCtrl = pair.$1;
            library = pair.$2;
          });
          addTearDown(() {
            farmCtrl.dispose();
            library.dispose();
          });

          await tester.pumpWidget(
            MaterialApp(
              theme: PlantixTheme.lightTheme(),
              home: Scaffold(
                body: AiAgentTab(
                  farmController: farmCtrl,
                  library: library,
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));

          expect(tester.takeException(), isNull);
          expect(find.text('AgriLib Local Engine'), findsOneWidget);

          const requiredChips = [
            'Lịch bón tuần này',
            'Kiểm tra tương kỵ phân',
            'Chẩn đoán triệu chứng',
            'Quy đổi phân sẵn có',
            'Tính bình phun 16L',
            'So sánh cây trồng',
          ];

          final chipScrollable = find
              .ancestor(
                of: find.text('Lịch bón tuần này'),
                matching: find.byType(Scrollable),
              )
              .first;

          for (final chipLabel in requiredChips) {
            final chipFinder = find.text(chipLabel);
            await tester.scrollUntilVisible(
              chipFinder,
              140,
              scrollable: chipScrollable,
            );
            expect(chipFinder, findsOneWidget);
          }

          // Tap 'Lịch bón tuần này' and verify scientific offline bubble renders
          await tester.scrollUntilVisible(
            find.text('Lịch bón tuần này'),
            -200,
            scrollable: chipScrollable,
          );
          await tester.ensureVisible(find.text('Lịch bón tuần này'));
          await tester.pump();
          await tester.tap(find.text('Lịch bón tuần này'));
          await tester.pump();
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 80)),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          final renderedTexts = tester
              .widgetList<FormattedAiText>(find.byType(FormattedAiText))
              .map((w) => w.text)
              .toList();
          expect(
            renderedTexts.any((t) => t.contains('[LỊCH BÓN CO GIÃN]')),
            isTrue,
          );
          for (final text in renderedTexts) {
            _assertScientificPlainText(text, reason: 'AiAgentTab bubble');
          }
          expect(
            find.textContaining(AgriAiAgentService.localProviderLabel),
            findsWidgets,
          );
        },
      );
    }
  });
}
