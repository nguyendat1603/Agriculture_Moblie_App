import 'dart:convert';
import 'dart:io';

import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:agro_ot_mobile/data/models/farm_plot_models.dart';
import 'package:agro_ot_mobile/presentation/screens/details/crop_detail_screen.dart';
import 'package:agro_ot_mobile/presentation/screens/tabs/farm_management_tab.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_nutrition_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_plot_controller.dart';
import 'package:agro_ot_mobile/presentation/widgets/crop_real_photo_gallery.dart';
import 'package:agro_ot_mobile/presentation/widgets/tactile_3d/tactile_3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    rootBundle.clear();
  });
  test(
      'All 25 crops in assets/presets/crops_library.json map to 25 unique Crop3DArchetypes',
      () {
    final raw = File('assets/presets/crops_library.json').readAsStringSync();
    final jsonMap = jsonDecode(raw) as Map<String, dynamic>;
    final items =
        (jsonMap['items'] as List<dynamic>).cast<Map<String, dynamic>>();
    expect(items.length, 25);

    final mapped = <Crop3DArchetype>{};
    for (final item in items) {
      final id = item['id'] as String;
      final arch = Crop3DArchetype.fromCropId(id);
      expect(
        arch.cropId,
        id,
        reason: 'Crop $id must map directly to its own 3D archetype',
      );
      mapped.add(arch);
    }
    expect(mapped.length, 25);
  });

  test(
      'WeatherAdvisory maps cleanly across 8 FarmWeatherModes & physics responds to wind',
      () {
    expect(FarmWeatherMode.values.length, 8);
    expect(
      FarmWeatherMode.fromAdvisory(
        const WeatherAdvisory(
          locationName: 'Test',
          temperatureC: 35.0,
          humidityPct: 50,
          windSpeedKmh: 8,
          rainProbabilityPct: 10,
          conditionVi: 'Nắng gắt',
          sprayStatus: 'Cẩn trọng',
          sprayLevel: 'caution',
          sprayAdvice: '',
          fungalRiskLevel: 'Thấp',
          fungalAlert: '',
          recommendedWeatherScenario: 'extremeSunny',
          isLiveOpenMeteo: true,
        ),
      ),
      FarmWeatherMode.hotSunny,
    );
    expect(
      FarmWeatherMode.fromAdvisory(
        const WeatherAdvisory(
          locationName: 'Test',
          temperatureC: 24.0,
          humidityPct: 92,
          windSpeedKmh: 36,
          rainProbabilityPct: 88,
          conditionVi: 'Bão giông',
          sprayStatus: 'Tránh phun',
          sprayLevel: 'bad',
          sprayAdvice: '',
          fungalRiskLevel: 'Cao',
          fungalAlert: '',
          recommendedWeatherScenario: 'heavyRain',
          isLiveOpenMeteo: true,
        ),
      ),
      FarmWeatherMode.storm,
    );

    final calmWind = WeatherWindPhysics.sampleAt(
      u: 0.2,
      v: 0.1,
      timeSec: 1.5,
      mode: FarmWeatherMode.fog,
    );
    final stormWind = WeatherWindPhysics.sampleAt(
      u: 0.2,
      v: 0.1,
      timeSec: 1.5,
      mode: FarmWeatherMode.storm,
    );
    expect(stormWind.gustIntensity, greaterThan(calmWind.gustIntensity));
    expect(WeatherWindPhysics.lightningFlashAt(1.30), greaterThan(0.5));

    // Verify leaf sway & fruit pendulum physics respond asynchronously
    final ctx = PlantRenderContext(
      anchor: const Offset(100, 100),
      size: 16,
      stageCode: 'fruiting',
      timeSec: 2.1,
      wind: stormWind,
      tapRipple: 0.6,
      plantSeed: 11,
    );
    expect(ctx.leafSway(0), isNot(equals(ctx.leafSway(1))));
    expect(
      ctx.fruitPendulumAngle(0, weight: 0.6).abs(),
      greaterThan(ctx.fruitPendulumAngle(0, weight: 1.6).abs() * 0.4),
    );
  });

  testWidgets(
      'All 25 crops x 4 stages & all 8 weather modes paint cleanly without errors',
      (tester) async {
    const allCrops = Crop3DArchetype.values;
    const stages = ['seedling', 'vegetative', 'flowering', 'fruiting'];

    // Test 5 batches of 5 beds covering all 25 crops
    for (var batch = 0; batch < 5; batch++) {
      final batchBeds = <FarmPlotBed>[];
      for (var i = 0; i < 5; i++) {
        final arch = allCrops[batch * 5 + i];
        batchBeds.add(
          FarmPlotBed(
            id: 'bed_${arch.cropId}',
            bedName: arch.labelVi,
            cropId: arch.cropId,
            cropNameVi: arch.labelVi,
            emoji: '🌱',
            stageCode: stages[(batch + i) % stages.length],
            bedAreaM2: 40,
            plantCount: (i + 1) * 180,
          ),
        );
      }
      final plot = FarmPlot(
        id: 'plot_batch_$batch',
        name: 'Batch $batch',
        locationLabel: 'Đà Lạt',
        polygon: const [],
        areaM2: 400,
        centroidLat: 11.94,
        centroidLng: 108.45,
        beds: batchBeds,
        createdAt: DateTime(2026),
      );

      for (final weather in FarmWeatherMode.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 360,
                height: 260,
                child: IsometricFarmStage3D(
                  plot: plot,
                  weatherMode: weather,
                  wateringDone: batch.isEven,
                  fertilizingDone: batch.isOdd,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 120));
        await tester.pump(const Duration(milliseconds: 1300));
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets(
      'Horizontal drag inside 3D stage orbits farm; drag outside swipes PageView',
      (tester) async {
    final pageCtrl = PageController();
    addTearDown(pageCtrl.dispose);

    final plot = FarmPlot.samplePlots().first;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PageView(
            controller: pageCtrl,
            children: [
              Column(
                children: [
                  SizedBox(
                    key: const Key('stage_box'),
                    height: 210,
                    child: IsometricFarmStage3D(plot: plot),
                  ),
                  const Expanded(
                    child: Center(
                      key: Key('outside_zone'),
                      child: Text('Outside Stage Zone'),
                    ),
                  ),
                ],
              ),
              const Center(child: Text('Second Tab Page')),
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(pageCtrl.page, 0.0);

    // 1. Horizontal drag INSIDE 3D stage orbits camera, does NOT switch PageView
    await tester.drag(
      find.byKey(const Key('stage_box')),
      const Offset(-160, 0),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(pageCtrl.page, closeTo(0.0, 0.05));

    // 2. Horizontal drag OUTSIDE 3D stage swipes PageView cleanly to page 1
    await tester.fling(
      find.byKey(const Key('outside_zone')),
      const Offset(-320, 0),
      900,
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(pageCtrl.page, closeTo(1.0, 0.05));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'FarmManagementTab 3D weather bar, camera controls, bed chips & HUD have zero overlap/overflow',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    late FarmPlotController farmCtrl;
    late FarmNutritionController nutritionCtrl;
    late AgriLibraryController library;
    await tester.runAsync(() async {
      rootBundle.clear();
      farmCtrl = FarmPlotController(autoFetchWeather: false);
      nutritionCtrl = FarmNutritionController();
      library = AgriLibraryController();
      for (var i = 0; i < 60; i++) {
        if (library.isReady && farmCtrl.isReady) break;
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    addTearDown(farmCtrl.dispose);
    addTearDown(nutritionCtrl.dispose);
    addTearDown(library.dispose);

    await tester.pumpWidget(
      MaterialApp(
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

    final stageFinder = find.byType(IsometricFarmStage3D);
    expect(tester.getRect(stageFinder).height, closeTo(204, 2));

    // Select Bão giông from horizontal weather bar
    await tester.ensureVisible(find.text('Bão giông'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Bão giông'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Verify GPS sync reset chip appears after manual weather switch
    await tester.ensureVisible(find.text('GPS'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('GPS'), findsOneWidget);

    // Bring 3D stage back into view and verify weather badge does NOT overlap camera buttons
    await tester.ensureVisible(stageFinder);
    await tester.pump(const Duration(milliseconds: 200));
    final badgeRect = tester.getRect(find.textContaining('Bão giông ·'));
    final rotateRect = tester.getRect(
      find.descendant(
        of: stageFinder,
        matching: find.byIcon(Icons.threed_rotation_rounded),
      ),
    );
    expect(badgeRect.right, lessThanOrEqualTo(rotateRect.left));

    // Exercise camera preset, zoom in, zoom out, reset, expand & collapse
    await tester.tap(
      find.descendant(
        of: stageFinder,
        matching: find.byIcon(Icons.threed_rotation_rounded),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(
      find.descendant(of: stageFinder, matching: find.byIcon(Icons.add_rounded)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(
      find.descendant(
        of: stageFinder,
        matching: find.byIcon(Icons.remove_rounded),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(
      find.descendant(
        of: stageFinder,
        matching: find.byIcon(Icons.my_location_rounded),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(
      find.descendant(
        of: stageFinder,
        matching: find.byIcon(Icons.open_in_full_rounded),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(tester.getRect(stageFinder).height, closeTo(328, 2));

    await tester.tap(
      find.descendant(
        of: stageFinder,
        matching: find.byIcon(Icons.close_fullscreen_rounded),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(tester.getRect(stageFinder).height, closeTo(204, 2));

    // Tap a bed chip in FarmBed3DChipStrip & verify GPS reset works
    final firstBedChip = find.descendant(
      of: find.byType(FarmBed3DChipStrip),
      matching: find.byType(Crop3DThumbnailBadge),
    );
    expect(firstBedChip, findsWidgets);
    await tester.ensureVisible(firstBedChip.first);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tap(firstBedChip.first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.ensureVisible(find.text('GPS'));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tap(find.text('GPS'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('GPS'), findsNothing);

    // Verify integrated LiquidGlassProgressBar cycle progress bar renders cleanly
    expect(find.textContaining('Chu kỳ ·'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'IsometricFarmStage3D respects disableAnimations and settles without 60fps widget rebuilds',
      (tester) async {
    final plot = FarmPlot.samplePlots().first;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 240,
              child: IsometricFarmStage3D(plot: plot),
            ),
          ),
        ),
      ),
    );
    // When disableAnimations is true, physics ticker stays stopped so pumpAndSettle completes cleanly!
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test(
      'FarmDayPhase maps all 24 hours accurately and lerps lighting smoothly across 4 phases',
      () {
    expect(FarmDayPhase.values.length, 4);
    for (var h = 5; h <= 10; h++) {
      expect(FarmDayPhase.fromHour(h), FarmDayPhase.morning, reason: 'Hour $h');
    }
    for (var h = 11; h <= 15; h++) {
      expect(FarmDayPhase.fromHour(h), FarmDayPhase.noon, reason: 'Hour $h');
    }
    for (var h = 16; h <= 18; h++) {
      expect(FarmDayPhase.fromHour(h), FarmDayPhase.sunset, reason: 'Hour $h');
    }
    for (final h in [19, 20, 21, 22, 23, 0, 1, 2, 3, 4]) {
      expect(FarmDayPhase.fromHour(h), FarmDayPhase.night, reason: 'Hour $h');
    }

    final duskToNight = FarmDayLightingSample.lerp(
      FarmDayPhase.sunset,
      FarmDayPhase.night,
      0.5,
    );
    expect(duskToNight.sunsetStrength, closeTo(0.5, 0.01));
    expect(duskToNight.nightStrength, closeTo(0.5, 0.01));
    expect(duskToNight.lanternGlow, greaterThan(0.5));
    expect(duskToNight.fireflyStrength, greaterThan(0.5));

    // Verify all 8 weather preview profiles carry agronomic telemetry
    for (final mode in FarmWeatherMode.values) {
      expect(mode.previewTempC, greaterThan(10.0));
      expect(mode.previewHumidityPct, inInclusiveRange(30, 100));
      expect(mode.previewStatusVi.trim(), isNotEmpty);
    }
    expect(FarmWeatherMode.storm.previewStatusVi, 'Cảnh báo bão');
    expect(FarmWeatherMode.hotSunny.previewStatusVi, 'Giảm EC');
    expect(FarmWeatherMode.rain.previewStatusVi, 'Tránh phun');
  });

  testWidgets(
      'All 4 Day/Night phases blend cleanly with all 8 weather modes and live watering',
      (tester) async {
    final plot = FarmPlot.samplePlots().first;
    final combos = <(FarmDayPhase, FarmWeatherMode, bool)>[
      (FarmDayPhase.morning, FarmWeatherMode.fog, true),
      (FarmDayPhase.morning, FarmWeatherMode.sunny, false),
      (FarmDayPhase.noon, FarmWeatherMode.hotSunny, true),
      (FarmDayPhase.noon, FarmWeatherMode.partlyCloudy, false),
      (FarmDayPhase.sunset, FarmWeatherMode.storm, false),
      (FarmDayPhase.sunset, FarmWeatherMode.drizzle, true),
      (FarmDayPhase.night, FarmWeatherMode.rain, false),
      (FarmDayPhase.night, FarmWeatherMode.heavyRain, true),
      (FarmDayPhase.night, FarmWeatherMode.sunny, true),
    ];

    for (final (phase, weather, watering) in combos) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 220,
              child: IsometricFarmStage3D(
                plot: plot,
                dayPhase: phase,
                weatherMode: weather,
                isWatering: watering,
                wateringDone: watering,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 900));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
      'Day/Night HUD pill cycles Tự động/Sáng/Trưa/Chiều/Đêm and droplet HUD button triggers 4.5s watering',
      (tester) async {
    final plot = FarmPlot.samplePlots().first;
    final phaseHistory = <FarmDayPhase>[];
    final wateringHistory = <bool>[];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            height: 204,
            child: IsometricFarmStage3D(
              plot: plot,
              onDayPhaseChanged: phaseHistory.add,
              onWateringChanged: wateringHistory.add,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final phasePill = find.byKey(const Key('stage_day_phase_pill'));
    final wateringBtn = find.byKey(const Key('stage_watering_button'));
    expect(phasePill, findsOneWidget);
    expect(wateringBtn, findsOneWidget);
    expect(find.text('Tự động'), findsOneWidget);

    // Zero overlap between left sub-HUD (phase pill + droplet button) and right zoom button (+)
    final dropletRect = tester.getRect(wateringBtn);
    final zoomInRect = tester.getRect(find.byIcon(Icons.add_rounded));
    expect(dropletRect.right, lessThan(zoomInRect.left));

    // Cycle: Tự động -> Sáng -> Trưa -> Chiều -> Đêm -> Tự động
    await tester.tap(phasePill);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Sáng'), findsOneWidget);

    await tester.tap(phasePill);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Trưa'), findsOneWidget);

    await tester.tap(phasePill);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Chiều'), findsOneWidget);

    await tester.tap(phasePill);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Đêm'), findsOneWidget);

    await tester.tap(phasePill);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Tự động'), findsOneWidget);

    expect(
      phaseHistory.take(4).toList(),
      [
        FarmDayPhase.morning,
        FarmDayPhase.noon,
        FarmDayPhase.sunset,
        FarmDayPhase.night,
      ],
    );

    // Trigger 4.5s live watering burst via droplet HUD button
    await tester.tap(wateringBtn);
    await tester.pump(); // start AnimationController ticker at t = 0ms
    await tester.pump(const Duration(milliseconds: 300));
    expect(wateringHistory.last, isTrue);

    // After full 4.5s duration elapses, watering pulse finishes smoothly on its own
    await tester.pump(const Duration(milliseconds: 4400));
    await tester.pump();
    expect(wateringHistory.last, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Tapping directly on a 3D raised bed opens inline FarmBedInspectorCard with Chi tiết and dismiss ×',
      (tester) async {
    final singleBedPlot = FarmPlot(
      id: 'plot_single_tap',
      name: 'Vườn cà chua',
      locationLabel: 'Đà Lạt',
      polygon: const [],
      areaM2: 300,
      centroidLat: 11.94,
      centroidLng: 108.45,
      beds: const [
        FarmPlotBed(
          id: 'bed_tomato_1',
          bedName: 'Luống Cà Chua 1',
          cropId: 'tomato',
          cropNameVi: 'Cà chua',
          emoji: '🍅',
          stageCode: 'flowering',
          bedAreaM2: 120,
          plantCount: 240,
        ),
      ],
      createdAt: DateTime(2026),
    );

    FarmPlotBed? tappedBed;
    FarmPlotBed? detailOpenedBed;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 240,
            child: IsometricFarmStage3D(
              plot: singleBedPlot,
              onBedSelected: (bed) => tappedBed = bed,
              onOpenBedDetail: (bed) => detailOpenedBed = bed,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));

    // Single bed spans the center of the diorama: tap right on the bed center
    final stageRect = tester.getRect(find.byType(IsometricFarmStage3D));
    await tester.tapAt(Offset(stageRect.center.dx, stageRect.top + stageRect.height * 0.52));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tappedBed?.id, 'bed_tomato_1');
    expect(find.byType(FarmBedInspectorCard), findsOneWidget);
    expect(find.text('Luống Cà Chua 1'), findsOneWidget);
    expect(find.text('240 cây'), findsOneWidget);
    expect(find.textContaining('pH '), findsOneWidget);
    expect(find.textContaining('EC '), findsOneWidget);

    await tester.tap(find.byKey(const Key('bed_inspector_detail_btn')));
    await tester.pump();
    expect(detailOpenedBed?.id, 'bed_tomato_1');

    await tester.tap(find.byKey(const Key('bed_inspector_close_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(FarmBedInspectorCard), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'FarmManagementTab bed inspector card, CropDetailScreen nav, watering care pulse, and weather strip preview sync at 360x780 & 390x844',
      (tester) async {
    for (final viewport in const [Size(360, 780), Size(390, 844)]) {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      late FarmPlotController farmCtrl;
      late FarmNutritionController nutritionCtrl;
      late AgriLibraryController library;

      // Instantiate controllers inside runAsync with a fresh rootBundle cache
      await tester.runAsync(() async {
        rootBundle.clear();
        farmCtrl = FarmPlotController(autoFetchWeather: false);
        nutritionCtrl = FarmNutritionController();
        library = AgriLibraryController();
        for (var wait = 0; wait < 80; wait++) {
          if (library.isReady && library.crops.isNotEmpty && farmCtrl.isReady) {
            break;
          }
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
      });
      addTearDown(farmCtrl.dispose);
      addTearDown(nutritionCtrl.dispose);
      addTearDown(library.dispose);
      expect(library.crops, isNotEmpty);

      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey<Size>(viewport),
          home: FarmManagementTab(
            farmController: farmCtrl,
            library: library,
            nutritionController: nutritionCtrl,
            onOpenAiTab: () {},
            onOpenLibraryTab: () {},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 350));

      // 1. Weather Strip Preview Sync: switch to Bão giông -> strip reflects 19.5°C, 96%, 38 km/h, Cảnh báo bão & Xem trước
      expect(find.byKey(const Key('weather_strip_preview_pill')), findsNothing);
      await tester.ensureVisible(find.text('Bão giông'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Bão giông'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const Key('weather_strip_preview_pill')), findsOneWidget);
      expect(find.text('Xem trước'), findsOneWidget);
      expect(find.text('19.5°C'), findsOneWidget);
      expect(find.text('96%'), findsOneWidget);
      expect(find.text('38 km/h'), findsOneWidget);
      expect(find.text('Cảnh báo bão'), findsOneWidget);
      expect(find.byKey(const Key('weather_strip_gps_reset')), findsOneWidget);

      // Switch to Nắng gắt -> strip updates to 36.5°C, 42%, 9 km/h, Giảm EC
      await tester.ensureVisible(find.text('Nắng gắt'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Nắng gắt'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('36.5°C'), findsOneWidget);
      expect(find.text('42%'), findsOneWidget);
      expect(find.text('Giảm EC'), findsOneWidget);

      // 1-tap GPS reset on the weather strip itself restores live GPS weather
      await tester.ensureVisible(find.byKey(const Key('weather_strip_gps_reset')));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.byKey(const Key('weather_strip_gps_reset')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('weather_strip_preview_pill')), findsNothing);
      expect(find.byKey(const Key('weather_strip_refresh_btn')), findsOneWidget);

      // 2. Tap a bed chip -> interactive floating glass FarmBedInspectorCard opens with pH, EC, week/stage, plant count & Chi tiết
      expect(find.byType(FarmBedInspectorCard), findsNothing);
      final bedChip = find.descendant(
        of: find.byType(FarmBed3DChipStrip),
        matching: find.byType(Crop3DThumbnailBadge),
      );
      await tester.ensureVisible(bedChip.first);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(bedChip.first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final inspectorFinder = find.byType(FarmBedInspectorCard);
      expect(inspectorFinder, findsOneWidget);
      expect(
        find.descendant(of: inspectorFinder, matching: find.textContaining('pH ')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: inspectorFinder, matching: find.textContaining('EC ')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: inspectorFinder, matching: find.textContaining('Tuần ')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: inspectorFinder, matching: find.text('Chi tiết')),
        findsOneWidget,
      );

      // 3. Cycle to Night phase while inspector card is visible -> zero overflow at both viewports
      final phasePill = find.byKey(const Key('stage_day_phase_pill'));
      await tester.ensureVisible(phasePill);
      await tester.pump(const Duration(milliseconds: 150));
      for (var k = 0; k < 4; k++) {
        await tester.tap(phasePill);
        await tester.pump(const Duration(milliseconds: 180));
      }
      expect(
        find.descendant(of: phasePill, matching: find.text('Đêm')),
        findsOneWidget,
      );

      // 4. Tap `Chi tiết` on inspector card -> navigates to CropDetailScreen with CropRealPhotoGallery & 3D toggle!
      await tester.ensureVisible(find.byKey(const Key('bed_inspector_detail_btn')));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.byKey(const Key('bed_inspector_detail_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.byType(CropDetailScreen), findsOneWidget);
      expect(find.byType(CropRealPhotoGallery), findsOneWidget);
      expect(find.byType(Crop3DTurntable), findsNothing);

      await tester.tap(find.byKey(const Key('crop_view_3d_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byType(Crop3DTurntable), findsOneWidget);

      // Pop back to FarmManagementTab and dismiss inspector card with ×
      await tester.pageBack();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(find.byType(FarmBedInspectorCard), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('bed_inspector_close_btn')));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.byKey(const Key('bed_inspector_close_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(FarmBedInspectorCard), findsNothing);

      // 5. Completing `Tưới nước` in daily checklist auto-triggers live watering pulse on 3D stage
      final wateringTask = find.text('Tưới nước');
      await tester.scrollUntilVisible(
        wateringTask,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(wateringTask);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      await tester.scrollUntilVisible(
        find.byType(IsometricFarmStage3D),
        -240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump(const Duration(milliseconds: 150));

      final stageWidget = tester.widget<IsometricFarmStage3D>(
        find.byType(IsometricFarmStage3D),
      );
      expect(stageWidget.wateringPulseToken, greaterThan(0));
      expect(stageWidget.wateringDone, isTrue);

      expect(tester.takeException(), isNull);
    }
  });

  test(
      'IsometricFarmStage3D.maxDisplayBeds == 9 while FarmPlotController allows 12+ beds and strictly rejects area overflow',
      () async {
    SharedPreferences.setMockInitialValues({});
    expect(FarmPlotController.maxDisplayBeds, 9);
    expect(FarmPlotController.maxBedsPerPlot, 9);
    expect(IsometricFarmStage3D.maxDisplayBeds, 9);

    final ctrl = FarmPlotController(autoFetchWeather: false);
    addTearDown(ctrl.dispose);
    for (var i = 0; i < 40 && !ctrl.isReady; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 15));
    }
    expect(ctrl.isReady, isTrue);

    const cropIds = [
      'tomato',
      'lettuce',
      'cucumber',
      'bell_pepper',
      'strawberry',
      'carrot',
      'broccoli',
      'chili',
      'corn',
      'cabbage',
      'spinach',
      'basil',
    ];

    FarmPlotBed makeBed(int idx, {double areaM2 = 30}) => FarmPlotBed(
          id: 'bed_limit_$idx',
          bedName: 'Luống $idx',
          cropId: cropIds[idx % cropIds.length],
          cropNameVi: 'Cây $idx',
          emoji: '🌱',
          stageCode: 'fruiting',
          bedAreaM2: areaM2,
          plantCount: 140 + idx * 20,
        );

    // 1. Plot of 400 m² accepts 12 beds × 30 m² (360 m²) cleanly, then rejects > 40 m² overflow
    await ctrl.addPlot(
      FarmPlot(
        id: 'plot_unlimited_12_test',
        name: 'Vườn 12 luống',
        locationLabel: 'Đà Lạt',
        polygon: const [],
        areaM2: 400,
        centroidLat: 11.94,
        centroidLng: 108.45,
        beds: const [],
        createdAt: DateTime(2026),
      ),
    );
    expect(ctrl.canAddBedToActivePlot, isTrue);

    for (var i = 0; i < 12; i++) {
      final added = await ctrl.addBedToActivePlot(makeBed(i));
      expect(added, isTrue, reason: 'Bed #${i + 1} fits area and should succeed');
      expect(ctrl.activePlot!.beds.length, i + 1);
    }
    expect(ctrl.activePlot!.usedBedAreaM2, closeTo(360, 0.01));
    expect(ctrl.activePlot!.remainingAreaM2, closeTo(40, 0.01));
    expect(ctrl.canAddBedToActivePlot, isTrue);

    final overflowAdded = await ctrl.addBedToActivePlot(makeBed(12, areaM2: 50));
    expect(overflowAdded, isFalse, reason: '50 m² exceeds 40 m² remaining');
    expect(ctrl.lastValidationError, isNotNull);
    expect(ctrl.activePlot!.beds.length, 12);

    ctrl.clearValidationError();
    expect(ctrl.lastValidationError, isNull);

    final exactFitAdded = await ctrl.addBedToActivePlot(makeBed(12, areaM2: 40));
    expect(exactFitAdded, isTrue, reason: '40 m² fills remaining 40 m² exactly');
    expect(ctrl.activePlot!.beds.length, 13);
    expect(ctrl.activePlot!.remainingAreaM2, closeTo(0, 0.01));
    expect(ctrl.canAddBedToActivePlot, isFalse);

    // 2. Creating a plot with 12 beds preserves ALL 12 beds without clamping to 9
    await ctrl.addPlot(
      FarmPlot(
        id: 'plot_over_9_unclamped',
        name: 'Vườn 12 luống đa canh',
        locationLabel: 'Đà Lạt',
        polygon: const [],
        areaM2: 600,
        centroidLat: 11.94,
        centroidLng: 108.45,
        beds: List<FarmPlotBed>.generate(12, makeBed),
        createdAt: DateTime(2026),
      ),
    );
    expect(ctrl.activePlot!.beds.length, 12);
    expect(ctrl.activePlot!.remainingAreaM2, closeTo(240, 0.01));
  });

  testWidgets(
      '3D farm stage renders cleanly for bed counts 1, 4, 6, 7, 8, and 9 distinct crops at 360x780 & 390x844',
      (tester) async {
    const distinctCrops = <Crop3DArchetype>[
      Crop3DArchetype.tomato,
      Crop3DArchetype.lettuce,
      Crop3DArchetype.cucumber,
      Crop3DArchetype.bellPepper,
      Crop3DArchetype.strawberry,
      Crop3DArchetype.carrot,
      Crop3DArchetype.cabbage,
      Crop3DArchetype.chili,
      Crop3DArchetype.sweetCorn,
    ];
    const stages = ['seedling', 'vegetative', 'flowering', 'fruiting'];

    for (final viewport in const [Size(360, 780), Size(390, 844)]) {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final bedCount in const [1, 4, 6, 7, 8, 9]) {
        final beds = List<FarmPlotBed>.generate(bedCount, (i) {
          final arch = distinctCrops[i];
          return FarmPlotBed(
            id: 'bed_${bedCount}_$i',
            bedName: 'Luống ${i + 1} · ${arch.labelVi}',
            cropId: arch.cropId,
            cropNameVi: arch.labelVi,
            emoji: '🌱',
            stageCode: stages[i % stages.length],
            bedAreaM2: 35,
            plantCount: (i + 1) * 90,
          );
        });
        final plot = FarmPlot(
          id: 'plot_count_${bedCount}_${viewport.width.toInt()}',
          name: 'Vườn $bedCount luống',
          locationLabel: 'Đà Lạt',
          polygon: const [],
          areaM2: 450,
          centroidLat: 11.94,
          centroidLng: 108.45,
          beds: beds,
          createdAt: DateTime(2026),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: IsometricFarmStage3D(
                  plot: plot,
                  dayPhase:
                      bedCount >= 7 ? FarmDayPhase.night : FarmDayPhase.noon,
                  weatherMode: bedCount == 9
                      ? FarmWeatherMode.storm
                      : FarmWeatherMode.sunny,
                  isWatering: bedCount >= 7,
                  wateringDone: true,
                  fertilizingDone: true,
                  height: 204,
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 120));
        await tester.pump(const Duration(milliseconds: 500));
        expect(
          tester.takeException(),
          isNull,
          reason: 'Zero errors for $bedCount beds at $viewport',
        );
      }
    }
  });

  testWidgets(
      'Tapping beds on a 9-bed 3D farm stage selects beds cleanly and FarmManagementTab enforces 9/9 capacity',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const nineCrops = <Crop3DArchetype>[
      Crop3DArchetype.tomato,
      Crop3DArchetype.lettuce,
      Crop3DArchetype.cucumber,
      Crop3DArchetype.bellPepper,
      Crop3DArchetype.strawberry,
      Crop3DArchetype.carrot,
      Crop3DArchetype.cabbage,
      Crop3DArchetype.chili,
      Crop3DArchetype.sweetCorn,
    ];
    final nineBeds = List<FarmPlotBed>.generate(9, (i) {
      final arch = nineCrops[i];
      return FarmPlotBed(
        id: 'bed_9grid_$i',
        bedName: 'Luống ${i + 1} · ${arch.labelVi}',
        cropId: arch.cropId,
        cropNameVi: arch.labelVi,
        emoji: '🌱',
        stageCode: 'fruiting',
        bedAreaM2: 40,
        plantCount: 180 + i * 30,
      );
    });
    final nineBedPlot = FarmPlot(
      id: 'plot_nine_grid_tap',
      name: 'Vườn 9 loại cây 3×3',
      locationLabel: 'Đà Lạt, Lâm Đồng',
      polygon: const [],
      areaM2: 500,
      centroidLat: 11.94,
      centroidLng: 108.45,
      cultivationMode: CultivationMode.intercropping,
      beds: nineBeds,
      createdAt: DateTime(2026),
    );

    // 1. Direct 3D tap hit-testing on the 9-bed stage (center bed #4 & front/side beds)
    FarmPlotBed? tappedBed;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 240,
            child: IsometricFarmStage3D(
              plot: nineBedPlot,
              onBedSelected: (bed) => tappedBed = bed,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));

    final stageRect = tester.getRect(find.byType(IsometricFarmStage3D));
    // Center bed of 3×3 grid is bed index 4 (u=0, v=0, z=0.155 -> centered horizontally, ~50% height)
    // Wait > kDoubleTapTimeout (300ms) so TapGestureRecognizer resolves against DoubleTapGestureRecognizer.
    await tester.tapAt(
      Offset(stageRect.center.dx, stageRect.top + stageRect.height * 0.50),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(tappedBed?.id, 'bed_9grid_4');
    expect(find.byType(FarmBedInspectorCard), findsOneWidget);
    expect(find.text('Luống 5 · Dâu tây'), findsOneWidget);

    // Dismiss inline inspector overlay before tapping other beds on the 214px stage
    await tester.tap(find.byKey(const Key('bed_inspector_close_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(FarmBedInspectorCard), findsNothing);

    // Left corner bed of 3×3 grid is bed index 6 (u=-0.63, v=+0.63 -> ~23% width, ~50% height)
    await tester.tapAt(
      Offset(stageRect.left + stageRect.width * 0.23, stageRect.top + stageRect.height * 0.50),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(tappedBed?.id, 'bed_9grid_6');
    expect(find.text('Luống 7 · Bắp cải'), findsOneWidget);

    await tester.tap(find.byKey(const Key('bed_inspector_close_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // Right corner bed of 3×3 grid is bed index 2 (u=+0.63, v=-0.63 -> ~77% width, ~50% height)
    await tester.tapAt(
      Offset(stageRect.left + stageRect.width * 0.77, stageRect.top + stageRect.height * 0.50),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(tappedBed?.id, 'bed_9grid_2');
    expect(find.text('Luống 3 · Dưa chuột'), findsOneWidget);

    await tester.tap(find.byKey(const Key('bed_inspector_close_btn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(FarmBedInspectorCard), findsNothing);

    // Front-most bed of 3×3 grid is bed index 8 (u=+0.63, v=+0.63 -> centered horizontally, ~74% height)
    await tester.tapAt(
      Offset(stageRect.center.dx, stageRect.top + stageRect.height * 0.74),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(tappedBed?.id, 'bed_9grid_8');
    expect(find.text('Luống 9 · Ngô ngọt'), findsOneWidget);

    // 2. Full FarmManagementTab with 9 beds shows 9/9 capacity, scrolls 9 bed chips, and warns when tapping max button
    SharedPreferences.setMockInitialValues({});
    late FarmPlotController farmCtrl;
    late FarmNutritionController nutritionCtrl;
    late AgriLibraryController library;
    await tester.runAsync(() async {
      rootBundle.clear();
      farmCtrl = FarmPlotController(autoFetchWeather: false);
      nutritionCtrl = FarmNutritionController();
      library = AgriLibraryController();
      for (var i = 0; i < 80; i++) {
        if (library.isReady && library.crops.isNotEmpty && farmCtrl.isReady) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      await farmCtrl.addPlot(nineBedPlot);
    });
    addTearDown(farmCtrl.dispose);
    addTearDown(nutritionCtrl.dispose);
    addTearDown(library.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: FarmManagementTab(
          farmController: farmCtrl,
          library: library,
          nutritionController: nutritionCtrl,
          onOpenAiTab: () {},
          onOpenLibraryTab: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 350));

    // Verify bottom 3D stage capacity chip shows 9 luống (3D: 9/9)
    expect(find.textContaining('9 luống (3D: 9/9)'), findsOneWidget);

    // Scroll horizontal FarmBed3DChipStrip to the 9th chip and tap it -> opens FarmBedInspectorCard
    final ninthChip = find.byKey(const ValueKey<String>('bed_chip_bed_9grid_8'));
    await tester.scrollUntilVisible(
      ninthChip,
      200,
      scrollable: find.descendant(
        of: find.byType(FarmBed3DChipStrip),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tap(ninthChip);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(FarmBedInspectorCard), findsOneWidget);
    expect(find.text('Luống 9 · Ngô ngọt'), findsOneWidget);

    // Scroll down to beds header: verify 9 luống badge + remaining area & tapping add bed still opens sheet!
    final capacityBadge = find.byKey(const Key('farm_beds_capacity_badge'));
    await tester.scrollUntilVisible(
      capacityBadge,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('9 luống'), findsOneWidget);
    expect(
      find.text('Đã trồng 360 / 500 m² · Còn trống 140 m²'),
      findsOneWidget,
    );

    final addBedBtn = find.byKey(const Key('farm_add_bed_btn'));
    await tester.ensureVisible(addBedBtn);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tap(addBedBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('bed_area_input')), findsOneWidget);
    expect(
      find.text('Còn trống tối đa được duyệt: 140.0 / 500 m²'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
