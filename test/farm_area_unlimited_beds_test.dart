import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:agro_ot_mobile/data/models/farm_plot_models.dart';
import 'package:agro_ot_mobile/domain/services/agri_ai_agent_service.dart';
import 'package:agro_ot_mobile/presentation/screens/tabs/farm_management_tab.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_nutrition_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_plot_controller.dart';
import 'package:agro_ot_mobile/presentation/widgets/tactile_3d/tactile_3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const List<String> _kSampleCropIds = <String>[
  'tomato',
  'lettuce',
  'cucumber',
  'bell_pepper',
  'strawberry',
  'carrot',
  'cabbage',
  'chili',
  'sweet_corn',
  'spinach',
  'basil',
  'eggplant',
  'okra',
  'radish',
];

List<FarmPlotBed> _makeBeds(int count, {double areaEach = 50.0}) {
  return List<FarmPlotBed>.generate(count, (i) {
    final cropId = _kSampleCropIds[i % _kSampleCropIds.length];
    return FarmPlotBed(
      id: 'bed_u_${i + 1}',
      bedName: 'Luống ${i + 1}',
      cropId: cropId,
      cropNameVi: 'Cây ${i + 1}',
      emoji: '🌱',
      stageCode: 'vegetative',
      bedAreaM2: areaEach,
      plantCount: 100 + i * 10,
    );
  });
}

Future<FarmPlotController> _createReadyFarmController({
  FarmPlot? initialPlot,
}) async {
  SharedPreferences.setMockInitialValues({});
  final ctrl = FarmPlotController(autoFetchWeather: false);
  for (var i = 0; i < 60 && !ctrl.isReady; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 15));
  }
  if (initialPlot != null) {
    await ctrl.addPlot(initialPlot);
  }
  return ctrl;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Strict Area Validation & Unlimited Beds — Models & Controller', () {
    test('FarmPlot remainingAreaM2, remainingAreaForBedEdit & canFitBedArea', () {
      final plot = FarmPlot(
        id: 'plot_area_helpers',
        name: 'Ruộng thử nghiệm',
        locationLabel: 'Đà Lạt',
        polygon: const [],
        areaM2: 500.0,
        centroidLat: 11.94,
        centroidLng: 108.45,
        beds: _makeBeds(3, areaEach: 100.0), // used = 300.0
        createdAt: DateTime(2026),
      );

      expect(plot.usedBedAreaM2, 300.0);
      expect(plot.remainingAreaM2, 200.0);
      expect(plot.remainingAreaForBedEdit(null), 200.0);
      // Excluding bed_u_1 (100 m²) leaves 500 - 200 = 300 m²
      expect(plot.remainingAreaForBedEdit('bed_u_1'), 300.0);

      expect(plot.canFitBedArea(200.0), isTrue);
      expect(plot.canFitBedArea(200.0000005), isTrue);
      expect(plot.canFitBedArea(201.0), isFalse);
      expect(plot.canFitBedArea(0.0), isFalse);
      expect(plot.canFitBedArea(-10.0), isFalse);
      expect(plot.canFitBedArea(double.nan), isFalse);
      expect(plot.canFitBedArea(300.0, excludeBedId: 'bed_u_1'), isTrue);
      expect(plot.canFitBedArea(301.0, excludeBedId: 'bed_u_1'), isFalse);
    });

    test(
        'FarmPlotController holds 14+ beds without clamping and rejects overflow on add/edit/shrink',
        () async {
      final plot = FarmPlot(
        id: 'plot_14_beds',
        name: 'Ruộng lớn 800m2',
        locationLabel: 'Đà Lạt',
        polygon: const [],
        areaM2: 800.0,
        centroidLat: 11.94,
        centroidLng: 108.45,
        beds: const [],
        createdAt: DateTime(2026),
      );
      final ctrl = await _createReadyFarmController(initialPlot: plot);
      addTearDown(ctrl.dispose);

      // 1. Add 14 beds × 50 m² = 700 m² (<= 800 m²) -> ALL succeed
      for (final bed in _makeBeds(14, areaEach: 50.0)) {
        final ok = await ctrl.addBedToActivePlot(bed);
        expect(ok, isTrue);
      }
      expect(ctrl.activePlot!.beds.length, 14);
      expect(ctrl.activePlot!.usedBedAreaM2, 700.0);
      expect(ctrl.activePlot!.remainingAreaM2, 100.0);
      expect(ctrl.canAddBedToActivePlot, isTrue);

      // 2. Reject adding bed > remainingAreaM2 (120 > 100)
      final rejectOver = await ctrl.addBedToActivePlot(
        const FarmPlotBed(
          id: 'bed_over',
          cropId: 'carrot',
          cropNameVi: 'Cà rốt',
          emoji: '🥕',
          bedAreaM2: 120.0,
          plantCount: 400,
        ),
      );
      expect(rejectOver, isFalse);
      expect(ctrl.lastValidationError, contains('Quá diện tích ruộng'));
      expect(ctrl.activePlot!.beds.length, 14);

      // 3. Reject adding bed <= 0 m²
      final rejectZero = await ctrl.addBedToActivePlot(
        const FarmPlotBed(
          id: 'bed_zero',
          cropId: 'carrot',
          cropNameVi: 'Cà rốt',
          emoji: '🥕',
          bedAreaM2: 0.0,
          plantCount: 10,
        ),
      );
      expect(rejectZero, isFalse);
      expect(ctrl.lastValidationError, isNotNull);

      // 4. Reject editing bed past remainingAreaForBedEdit (50 + 100 = 150 max)
      final firstBed = ctrl.activePlot!.beds.first;
      final rejectEdit = await ctrl.updateBedInActivePlot(
        firstBed.copyWith(bedAreaM2: 160.0),
      );
      expect(rejectEdit, isFalse);
      expect(ctrl.lastValidationError, contains('Quá diện tích ruộng'));
      expect(ctrl.activePlot!.beds.first.bedAreaM2, 50.0);

      // Valid edit up to 150 m² succeeds and clears error
      final okEdit = await ctrl.updateBedInActivePlot(
        firstBed.copyWith(bedAreaM2: 150.0),
      );
      expect(okEdit, isTrue);
      expect(ctrl.lastValidationError, isNull);
      expect(ctrl.activePlot!.usedBedAreaM2, 800.0);
      expect(ctrl.activePlot!.remainingAreaM2, 0.0);
      expect(ctrl.canAddBedToActivePlot, isFalse);

      // 5. Reject shrinking plot area below usedBedAreaM2 (750 < 800)
      final rejectShrink = await ctrl.updatePlot(
        ctrl.activePlot!.copyWith(areaM2: 750.0),
      );
      expect(rejectShrink, isFalse);
      expect(ctrl.lastValidationError, contains('vượt quá diện tích ruộng'));
      expect(ctrl.activePlot!.areaM2, 800.0);

      // 6. Backup restore & fresh controller reload preserve all 14 beds without clamping
      await ctrl.replacePlotsFromBackup([ctrl.activePlot!]);
      expect(ctrl.activePlot!.beds.length, 14);

      final reloaded = FarmPlotController(autoFetchWeather: false);
      addTearDown(reloaded.dispose);
      for (var i = 0; i < 60 && !reloaded.isReady; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      expect(reloaded.activePlot!.beds.length, 14);
    });
  });

  group('AI Agent Area Guard (Local & Gemini)', () {
    test(
        'AgriAiAgentService rejects over-area local commands and Gemini tool calls without recording Undo',
        () async {
      final plot = FarmPlot(
        id: 'plot_ai_guard',
        name: 'Vườn AI Test',
        locationLabel: 'Đà Lạt',
        polygon: const [],
        areaM2: 150.0,
        centroidLat: 11.94,
        centroidLng: 108.45,
        beds: const [
          FarmPlotBed(
            id: 'bed_1',
            bedName: 'Luống 1 - Cà chua',
            cropId: 'tomato',
            cropNameVi: 'Cà chua',
            emoji: '🍅',
            stageCode: 'vegetative',
            bedAreaM2: 100.0,
            plantCount: 250,
          ),
        ],
        createdAt: DateTime(2026),
      );
      final ctrl = await _createReadyFarmController(initialPlot: plot);
      final library = AgriLibraryController();
      addTearDown(() {
        ctrl.dispose();
        library.dispose();
      });
      for (var i = 0; i < 60 && !library.isReady; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }

      const service = AgriAiAgentService();
      final weather = WeatherAdvisory.fallback('Đà Lạt');

      // 1. Local command: update bed area beyond plot size -> rejected, 0 Undo actions
      final editReject = await service.processUserMessage(
        message: 'Sửa luống 1 thành 200 m2',
        plot: ctrl.activePlot!,
        farmController: ctrl,
        library: library,
        weather: weather,
        useRemoteAi: false,
      );
      expect(editReject.replyText, contains('KHÔNG THỂ THỰC THI'));
      expect(editReject.replyText, contains('Quá diện tích ruộng'));
      expect(editReject.executedActions, isEmpty);
      expect(ctrl.activePlot!.beds.first.bedAreaM2, 100.0);

      // 2. Local command: add bed by area > 50 m² remaining -> rejected, 0 Undo actions
      final addAreaReject = await service.processUserMessage(
        message: 'Thêm luống cà rốt 80 m2',
        plot: ctrl.activePlot!,
        farmController: ctrl,
        library: library,
        weather: weather,
        useRemoteAi: false,
      );
      expect(addAreaReject.replyText, contains('KHÔNG THỂ THỰC THI'));
      expect(addAreaReject.executedActions, isEmpty);
      expect(ctrl.activePlot!.beds.length, 1);

      // 3. Local command: add 5000 plants of new crop (1050 m² > 50 m²) -> rejected, 0 Undo actions
      final addPlantsReject = await service.processUserMessage(
        message: 'Thêm 5000 cây cà rốt',
        plot: ctrl.activePlot!,
        farmController: ctrl,
        library: library,
        weather: weather,
        useRemoteAi: false,
      );
      expect(addPlantsReject.replyText, contains('KHÔNG THỂ THỰC THI'));
      expect(addPlantsReject.executedActions, isEmpty);
      expect(ctrl.activePlot!.beds.length, 1);

      // 4. Gemini tool call add_or_update_bed exceeding area -> rejected, 0 Undo actions
      final geminiService = AgriAiAgentService(
        aiChatInvoker: ({
          required String message,
          required List<Map<String, String>> history,
          required Map<String, dynamic> appContext,
        }) async {
          return {
            'provider': 'gemini',
            'requiresLocalFallback': false,
            'replyText': 'Đã thêm luống cà rốt mới cho bạn.',
            'actions': [
              {
                'name': 'add_or_update_bed',
                'args': {
                  'crop_name_or_id': 'carrot',
                  'plant_count': 400,
                  'bed_area_m2': 120.0,
                },
              },
            ],
          };
        },
      );

      final geminiReject = await geminiService.processUserMessage(
        message: 'Tư vấn trồng thêm giúp tôi 120m2 cà rốt',
        plot: ctrl.activePlot!,
        farmController: ctrl,
        library: library,
        weather: weather,
        useRemoteAi: true,
      );
      expect(geminiReject.replyText, contains('KHÔNG THỂ THỰC THI'));
      expect(geminiReject.replyText, contains('Quá diện tích ruộng'));
      expect(geminiReject.executedActions, isEmpty);
      expect(ctrl.activePlot!.beds.length, 1);
    });
  });

  group('FarmManagementTab — Unlimited Beds, 3D Max-9 Pagination & Strict UI Gate',
      () {
    testWidgets(
        'Clean FarmTab removes tools, shows 12 beds with 9-per-page 3D pagination & enforces strict UI sheet area gate',
        (WidgetTester tester) async {
      for (final viewport in const [Size(360, 780), Size(390, 844)]) {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;

        final plot12 = FarmPlot(
          id: 'plot_ui_12_${viewport.width.toInt()}',
          name: 'Vườn 12 luống đa tầng',
          locationLabel: 'Đà Lạt',
          polygon: const [],
          areaM2: 700.0,
          centroidLat: 11.94,
          centroidLng: 108.45,
          cultivationMode: CultivationMode.intercropping,
          beds: _makeBeds(12, areaEach: 50.0), // 600 / 700 m², 100 m² free
          createdAt: DateTime(2026),
        );

        late FarmPlotController farmCtrl;
        late AgriLibraryController library;
        final nutritionCtrl = FarmNutritionController();
        await tester.runAsync(() async {
          rootBundle.clear();
          farmCtrl = await _createReadyFarmController(initialPlot: plot12);
          library = AgriLibraryController();
          for (var i = 0; i < 80 && !library.isReady; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
          }
        });

        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey<Size>(viewport),
            theme: PlantixTheme.lightTheme(),
            home: FarmManagementTab(
              farmController: farmCtrl,
              library: library,
              nutritionController: nutritionCtrl,
              onOpenAiTab: () {},
              onOpenLibraryTab: () {},
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));

        // 1. Clean FarmTab: redundant tool dock & nutrition tools card are absent, Đo lại bản đồ kept
        expect(find.text('Đo lại bản đồ'), findsOneWidget);
        expect(find.text('Công cụ dinh dưỡng'), findsNothing);
        expect(find.text('Nhật ký mùa vụ & Thu hoạch'), findsNothing);
        expect(find.text('Quy đổi phân bón'), findsNothing);
        expect(find.text('Kiểm tra tương kỵ'), findsNothing);
        expect(find.text('Lịch bón co giãn'), findsNothing);
        expect(find.text('Bình phun'), findsNothing);

        // 2. Hero chip & 3D stage display max 9 beds on page 1 (1–9 / 12)
        expect(find.textContaining('12 luống (3D: 9/9)'), findsOneWidget);
        expect(
          find.text('Hiển thị luống 1–9 / 12 (tối đa 9 trên 3D)'),
          findsOneWidget,
        );
        var stageWidget = tester.widget<IsometricFarmStage3D>(
          find.byType(IsometricFarmStage3D),
        );
        expect(stageWidget.plot!.beds.length, 9);
        expect(stageWidget.plot!.beds.first.id, 'bed_u_1');
        expect(stageWidget.plot!.beds.last.id, 'bed_u_9');

        // 3. Switch to page 2 via `>` button -> displays beds 10–12 (3/9 on 3D stage)
        await tester.ensureVisible(
          find.byKey(const Key('farm_stage_next_page_btn')),
        );
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.byKey(const Key('farm_stage_next_page_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.textContaining('12 luống (3D: 3/9)'), findsOneWidget);
        expect(
          find.text('Hiển thị luống 10–12 / 12 (tối đa 9 trên 3D)'),
          findsOneWidget,
        );
        stageWidget = tester.widget<IsometricFarmStage3D>(
          find.byType(IsometricFarmStage3D),
        );
        expect(stageWidget.plot!.beds.length, 3);
        expect(stageWidget.plot!.beds.first.id, 'bed_u_10');
        expect(stageWidget.plot!.beds.last.id, 'bed_u_12');

        // Switch back to page 1 via `<`
        await tester.tap(find.byKey(const Key('farm_stage_prev_page_btn')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          find.text('Hiển thị luống 1–9 / 12 (tối đa 9 trên 3D)'),
          findsOneWidget,
        );

        // 4. Beds header shows 12 luống & remaining area (600 / 700 m² · Còn trống 100 m²)
        final addBtn = find.byKey(const Key('farm_add_bed_btn'));
        await tester.scrollUntilVisible(
          addBtn,
          240,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.text('12 luống'), findsOneWidget);
        expect(
          find.text('Đã trồng 600 / 700 m² · Còn trống 100 m²'),
          findsOneWidget,
        );

        // 5. Open Add Bed Sheet -> strict area gate rejects > 100 m² and <= 0 m², accepts 100 m² for 13th bed
        await tester.ensureVisible(addBtn);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(addBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          find.text('Còn trống tối đa được duyệt: 100.0 / 700 m²'),
          findsOneWidget,
        );
        final areaInput = find.byKey(const Key('bed_area_input'));
        final saveBtn = find.byKey(const Key('bed_save_btn'));
        expect(areaInput, findsOneWidget);
        expect(tester.widget<TextField>(areaInput).controller!.text, '100');

        // Enter over-limit 150 m² -> inline errorText, save button disabled, tapping save does NOT close
        await tester.enterText(areaInput, '150');
        await tester.pump();
        expect(
          tester.widget<TextField>(areaInput).decoration?.errorText,
          'Quá diện tích ruộng! Tối đa 100.0 m² — không được duyệt',
        );
        expect(tester.widget<Tactile3DButton>(saveBtn).enabled, isFalse);
        await tester.tap(saveBtn);
        await tester.pump();
        expect(areaInput, findsOneWidget);
        expect(farmCtrl.activePlot!.beds.length, 12);

        // Enter 0 -> inline errorText, save button disabled
        await tester.enterText(areaInput, '0');
        await tester.pump();
        expect(
          tester.widget<TextField>(areaInput).decoration?.errorText,
          'Nhập diện tích > 0 m²',
        );
        expect(tester.widget<Tactile3DButton>(saveBtn).enabled, isFalse);

        // Enter valid 100 m² -> saves 13th bed cleanly
        await tester.enterText(areaInput, '100');
        await tester.pump();
        expect(tester.widget<TextField>(areaInput).decoration?.errorText, isNull);
        expect(tester.widget<Tactile3DButton>(saveBtn).enabled, isTrue);
        await tester.ensureVisible(saveBtn);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(saveBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(areaInput, findsNothing);
        expect(farmCtrl.activePlot!.beds.length, 13);
        expect(farmCtrl.activePlot!.remainingAreaM2, 0.0);

        // 6. Now 0 m² remains -> tapping farm_add_bed_btn shows 'Hết diện tích' SnackBar without opening sheet
        await tester.ensureVisible(addBtn);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(addBtn);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.textContaining('Hết diện tích'), findsOneWidget);
        expect(find.byKey(const Key('bed_area_input')), findsNothing);
        expect(tester.takeException(), isNull);

        farmCtrl.dispose();
        library.dispose();
        nutritionCtrl.dispose();
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets(
        'Edit bed sheet computes remainingAreaForBedEdit accurately and rejects exceeding plot area',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // 200 m² plot with 2 beds: 60 m² + 100 m² = 160 m² used, 40 m² free
      final plot = FarmPlot(
        id: 'plot_edit_gate',
        name: 'Vườn sửa luống',
        locationLabel: 'Đà Lạt',
        polygon: const [],
        areaM2: 200.0,
        centroidLat: 11.94,
        centroidLng: 108.45,
        beds: const [
          FarmPlotBed(
            id: 'bed_edit_1',
            bedName: 'Luống 1 - Cà chua',
            cropId: 'tomato',
            cropNameVi: 'Cà chua',
            emoji: '🍅',
            stageCode: 'vegetative',
            bedAreaM2: 60.0,
            plantCount: 150,
          ),
          FarmPlotBed(
            id: 'bed_edit_2',
            bedName: 'Luống 2 - Xà lách',
            cropId: 'lettuce',
            cropNameVi: 'Xà lách',
            emoji: '🥬',
            stageCode: 'vegetative',
            bedAreaM2: 100.0,
            plantCount: 500,
          ),
        ],
        createdAt: DateTime(2026),
      );

      late FarmPlotController farmCtrl;
      late AgriLibraryController library;
      final nutritionCtrl = FarmNutritionController();
      await tester.runAsync(() async {
        rootBundle.clear();
        farmCtrl = await _createReadyFarmController(initialPlot: plot);
        library = AgriLibraryController();
        for (var i = 0; i < 80 && !library.isReady; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      addTearDown(farmCtrl.dispose);
      addTearDown(library.dispose);
      addTearDown(nutritionCtrl.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: PlantixTheme.lightTheme(),
          home: FarmManagementTab(
            farmController: farmCtrl,
            library: library,
            nutritionController: nutritionCtrl,
            onOpenAiTab: () {},
            onOpenLibraryTab: () {},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      // Scroll to first bed card and tap its edit icon button
      await tester.scrollUntilVisible(
        find.text('Luống 1 - Cà chua'),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 100));
      final editBtn = find.byTooltip('Sửa luống').first;
      await tester.ensureVisible(editBtn);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(editBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // For bed_edit_1 (60 m²), excluding it leaves 200 - 100 = 100.0 m² max allowed
      expect(
        find.text('Còn trống tối đa được duyệt: 100.0 / 200 m²'),
        findsOneWidget,
      );
      final areaInput = find.byKey(const Key('bed_area_input'));
      final saveBtn = find.byKey(const Key('bed_save_btn'));

      // 110 > 100.0 -> rejected
      await tester.enterText(areaInput, '110');
      await tester.pump();
      expect(
        tester.widget<TextField>(areaInput).decoration?.errorText,
        'Quá diện tích ruộng! Tối đa 100.0 m² — không được duyệt',
      );
      expect(tester.widget<Tactile3DButton>(saveBtn).enabled, isFalse);

      // 90 <= 100.0 -> saved cleanly
      await tester.enterText(areaInput, '90');
      await tester.pump();
      expect(tester.widget<TextField>(areaInput).decoration?.errorText, isNull);
      await tester.ensureVisible(saveBtn);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(saveBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(farmCtrl.activePlot!.beds.first.bedAreaM2, 90.0);
      expect(farmCtrl.activePlot!.usedBedAreaM2, 190.0);
      expect(farmCtrl.activePlot!.remainingAreaM2, 10.0);
      expect(tester.takeException(), isNull);
    });
  });
}
