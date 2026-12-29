import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:agro_ot_mobile/presentation/screens/details/crop_detail_screen.dart';
import 'package:agro_ot_mobile/presentation/screens/tabs/your_crops_tab.dart';
import 'package:agro_ot_mobile/presentation/screens/tools/adaptive_feeding_calendar_screen.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_nutrition_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_plot_controller.dart';
import 'package:agro_ot_mobile/presentation/widgets/crop_agronomy_sections.dart';
import 'package:agro_ot_mobile/presentation/widgets/tactile_3d/clay_3d_card.dart';
import 'package:agro_ot_mobile/presentation/widgets/tactile_3d/liquid_glass_progress_bar.dart';
import 'package:agro_ot_mobile/presentation/widgets/tactile_3d/liquid_glass_surface.dart';

AgriCrop _sampleCrop() {
  return const AgriCrop(
    id: 'tomato',
    slug: 'ca-chua',
    nameVi: 'Cà chua',
    nameEn: 'Tomato',
    scientificName: 'Solanum lycopersicum',
    category: 'Cây ăn quả',
    emoji: '🍅',
    cycleDaysMin: 60,
    cycleDaysMax: 75,
    phMin: 5.8,
    phMax: 6.5,
    ecMin: 1.5,
    ecMax: 2.5,
    sensitivityFactor: 1.0,
    expertPhHighPenalty: 0.2,
    sunlight: 'Nắng toàn phần',
    watering: '2 lần / ngày',
    shortSummary: 'Cây ăn quả cần cân đối Canxi và Kali khi nuôi trái.',
    accentColor: Color(0xFFD32F2F),
    tintColor: Color(0xFFFDECEC),
    sourceRef: 'FAO EcoCrop',
    stages: [
      AgriCropStage(
        stageCode: 'seedling',
        title: 'Cây con',
        dayStart: 1,
        dayEnd: 15,
        duration: 'Ngày 1 – 15',
        idealPh: 6.0,
        idealEc: 1.2,
        npkRatio: '16-16-8',
        tips: ['Giữ ẩm nhẹ, che nắng gắt buổi trưa.'],
      ),
      AgriCropStage(
        stageCode: 'vegetative',
        title: 'Sinh trưởng',
        dayStart: 16,
        dayEnd: 35,
        duration: 'Ngày 16 – 35',
        idealPh: 6.1,
        idealEc: 1.8,
        npkRatio: '20-20-15',
        tips: ['Tỉa chồi nách, làm giàn chữ A chắc chắn.'],
      ),
      AgriCropStage(
        stageCode: 'flowering',
        title: 'Ra hoa',
        dayStart: 36,
        dayEnd: 50,
        duration: 'Ngày 36 – 50',
        idealPh: 6.2,
        idealEc: 2.1,
        npkRatio: '15-30-15',
        tips: ['Bổ sung Canxi-Bo giúp đậu quả bền.'],
      ),
      AgriCropStage(
        stageCode: 'fruiting',
        title: 'Nuôi quả',
        dayStart: 51,
        dayEnd: 75,
        duration: 'Ngày 51 – 75',
        idealPh: 6.2,
        idealEc: 2.4,
        npkRatio: '12-12-36',
        tips: ['Tăng Kali giúp trái chín đều và ngọt.'],
      ),
    ],
    weeklyTimeline: [
      CropWeeklyStageGuide(
        weekLabel: 'Tuần 0 (Trước gieo)',
        stageTitle: 'Chuẩn bị giá thể',
        advice: 'Phơi đất 5–7 ngày, trộn hữu cơ Trichoderma.',
        fertilizing: 'Bón lót hữu cơ hoai mục 30g/hốc.',
      ),
      CropWeeklyStageGuide(
        weekLabel: 'Tuần 1 – Tuần 2',
        stageTitle: 'Bén rễ hồi xanh',
        advice: 'Tưới phun sương giữ ẩm đều, tránh úng gốc.',
        fertilizing: 'NPK 16-16-8 pha loãng EC 1.2 mS/cm.',
      ),
      CropWeeklyStageGuide(
        weekLabel: 'Tuần 3 – Tuần 5',
        stageTitle: 'Vươn thân & Phân cành',
        advice: 'Cắm cọc buộc thân chính, tỉa lá chân già.',
        fertilizing: 'NPK 20-20-15 + Canxi Bo định kỳ 7 ngày.',
      ),
      CropWeeklyStageGuide(
        weekLabel: 'Tuần 6 – Tuần 10 (Thu hoạch)',
        stageTitle: 'Nuôi trái chín rộ',
        advice: 'Giảm tưới sát ngày thu hoạch tránh nứt quả.',
        fertilizing: 'Kali cao 12-12-36, ngưng hóa học 7 ngày trước thu.',
      ),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LiquidGlassProgressBar & LiquidGlassSurface', () {
    testWidgets(
      'LiquidGlassProgressBar uses sky/ocean blue default, renders milestones, handles taps & clamps progress',
      (WidgetTester tester) async {
        int? tappedStep;
        double progress = 0.25;
        Color color = PlantixTheme.liquidOceanBlue;

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: StatefulBuilder(
                  builder: (context, setState) {
                    return Column(
                      children: [
                        LiquidGlassProgressBar(
                          progress: progress,
                          height: 22,
                          liquidColor: color,
                          leadingLabel: 'Tiến trình tuần',
                          trailingLabel: 'Tuần 2/4',
                          labels: const ['T0', 'T1–2', 'T3–5', 'T6–10'],
                          currentStep: 1,
                          totalSteps: 4,
                          onStepTap: (idx) {
                            tappedStep = idx;
                            setState(() {
                              progress = (idx + 1) / 4;
                              color = PlantixTheme.liquidOceanDeep;
                            });
                          },
                        ),
                        const SizedBox(height: 16),
                        const LiquidGlassProgressBar(
                          progress: 1.4, // Clamped safely to 1.0
                          leadingLabel: 'Vượt ngưỡng',
                          onDarkSurface: true,
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final defaultBar = tester.widget<LiquidGlassProgressBar>(
          find.byType(LiquidGlassProgressBar).last,
        );
        expect(defaultBar.liquidColor, equals(PlantixTheme.liquidOceanBlue));
        expect(PlantixTheme.liquidOceanBlue, equals(const Color(0xFF0EA5E9)));
        expect(PlantixTheme.liquidSkyCrest, equals(const Color(0xFF7DD3FC)));
        expect(PlantixTheme.liquidOceanDeep, equals(const Color(0xFF0284C7)));
        expect(PlantixTheme.liquidOceanFoam, equals(const Color(0xFFE0F2FE)));
        expect(PlantixTheme.liquidOceanTubeGradient.colors.length, 3);

        expect(find.text('Tiến trình tuần'), findsOneWidget);
        expect(find.text('25%'), findsOneWidget);
        expect(find.text('100%'), findsOneWidget);
        expect(find.text('T3–5'), findsOneWidget);

        // Tap milestone node index 2 -> triggers ocean swell transition to 75%
        await tester.tap(find.text('T3–5'));
        await tester.pump(const Duration(milliseconds: 220));
        await tester.pumpAndSettle();

        expect(tappedStep, 2);
        expect(find.text('75%'), findsOneWidget);
      },
    );

    testWidgets(
      'LiquidGlassProgressBar paints gentle ocean waves with zero bubbles & zero BackdropFilter',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(16),
                child: LiquidGlassProgressBar(
                  progress: 0.65,
                  height: 22,
                  leadingLabel: 'Sóng biển nhẹ',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(BackdropFilter), findsNothing);
        final customPaint = tester.widget<CustomPaint>(
          find.descendant(
            of: find.byType(LiquidGlassProgressBar),
            matching: find.byType(CustomPaint),
          ),
        );
        expect(customPaint.painter, isNotNull);

        // Verify the tube painter draws zero circles (no bubbles anywhere inside tube)
        final recorder = _CircleCountingCanvas();
        customPaint.painter!.paint(recorder, const Size(320, 22));
        expect(recorder.circleCount, 0);
      },
    );

    testWidgets(
      'High-FPS defaults: LiquidGlassSurface, badge & Clay3DCard disable blur and bubbles by default',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: const Scaffold(
              body: Column(
                children: [
                  LiquidGlassSurface(
                    key: ValueKey<String>('default_surface'),
                    child: Text('Surface'),
                  ),
                  LiquidGlassSurface.badge(
                    key: ValueKey<String>('default_badge'),
                    child: Text('Badge'),
                  ),
                  Clay3DCard(
                    key: ValueKey<String>('default_clay_liquid'),
                    isLiquidGreen: true,
                    child: Text('Clay'),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final surface = tester.widget<LiquidGlassSurface>(
          find.byKey(const ValueKey<String>('default_surface')),
        );
        expect(surface.enableBlur, isFalse);
        expect(surface.showBubbles, isFalse);

        final badge = tester.widget<LiquidGlassSurface>(
          find.byKey(const ValueKey<String>('default_badge')),
        );
        expect(badge.enableBlur, isFalse);
        expect(badge.animate, isFalse);
        expect(badge.showWaves, isFalse);
        expect(badge.showBubbles, isFalse);

        final clay = tester.widget<Clay3DCard>(
          find.byKey(const ValueKey<String>('default_clay_liquid')),
        );
        expect(clay.enableLiquidBlur, isFalse);

        expect(find.byType(BackdropFilter), findsNothing);
      },
    );

    testWidgets(
      'Ambient wave animation ticks cleanly when explicitly enabled in tests',
      (WidgetTester tester) async {
        LiquidGlassProgressBar.allowAmbientLoopInTests = true;
        LiquidGlassSurface.allowAmbientLoopInTests = true;
        addTearDown(() {
          LiquidGlassProgressBar.allowAmbientLoopInTests = false;
          LiquidGlassSurface.allowAmbientLoopInTests = false;
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(16),
                child: LiquidGlassSurface(
                  tone: LiquidGlassTone.deep,
                  child: LiquidGlassProgressBar(
                    progress: 0.62,
                    onDarkSurface: true,
                    leadingLabel: 'Sóng nước trực tiếp',
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 120));
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('Sóng nước trực tiếp'), findsOneWidget);
        expect(find.text('62%'), findsOneWidget);
      },
    );

    testWidgets(
      'LiquidGlassSurface and Clay3DCard(isLiquidGreen: true) support light/deep tones & tap',
      (WidgetTester tester) async {
        var surfaceTapped = false;
        var cardTapped = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    LiquidGlassSurface(
                      tone: LiquidGlassTone.deep,
                      onTap: () => surfaceTapped = true,
                      child: const Text('Hero Kính Nước'),
                    ),
                    const SizedBox(height: 12),
                    Clay3DCard(
                      isLiquidGreen: true,
                      liquidTone: LiquidGlassTone.light,
                      onTap: () => cardTapped = true,
                      child: const Text('Thẻ Đất Sét Kính Xanh'),
                    ),
                    const SizedBox(height: 12),
                    const LiquidGlassSurface.badge(
                      child: Text('Huy hiệu nước'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Hero Kính Nước'));
        await tester.tap(find.text('Thẻ Đất Sét Kính Xanh'));
        await tester.pumpAndSettle();

        expect(surfaceTapped, isTrue);
        expect(cardTapped, isTrue);
        expect(find.text('Huy hiệu nước'), findsOneWidget);
      },
    );
  });

  group('Screens integration — Weekly Progress & Elastic Calendar', () {
    testWidgets(
      'CropDetailScreen renders interactive weekly water-tube progress bar without overflow',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({});
        final library = AgriLibraryController();
        final crop = _sampleCrop();

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: CropDetailScreen(crop: crop, library: library),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(CropWeeklyProgressCard), findsOneWidget);
        expect(find.byType(LiquidGlassProgressBar), findsWidgets);
        expect(find.text('Tiến trình các tuần'), findsOneWidget);

        // Tap final week milestone on the water-tube progress bar
        await tester.scrollUntilVisible(find.text('T6–10'), 180);
        await tester.tap(find.text('T6–10'));
        await tester.pumpAndSettle();

        expect(find.text('Nuôi trái chín rộ'), findsOneWidget);
      },
    );

    testWidgets(
      'YourCropsTab renders deep LiquidGlassSurface weather hero and tracked weekly tubes',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SharedPreferences.setMockInitialValues({});
        final library = AgriLibraryController();
        final nutrition = FarmNutritionController();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: YourCropsTab(
              nutritionController: nutrition,
              library: library,
              onOpenLibraryTab: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(LiquidGlassSurface), findsWidgets);
        expect(find.text('Tính phân bón NPK & pH/EC'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AdaptiveFeedingCalendarScreen updates LiquidGlassProgressBar across weather scenarios',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues({});
        final farmController = FarmPlotController(autoFetchWeather: false);
        final library = AgriLibraryController();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );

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

        LiquidGlassProgressBar currentBar() =>
            tester.widget<LiquidGlassProgressBar>(
              find.byType(LiquidGlassProgressBar).first,
            );

        final normalBar = currentBar();
        expect(normalBar.onDarkSurface, isTrue);
        expect(normalBar.liquidColor, equals(PlantixTheme.liquidOceanBlue));

        // Switch to Heavy Rain -> wave intensity rises & tint shifts rich deep ocean blue
        await tester.tap(find.text('Giả lập mưa to >80%'));
        await tester.pumpAndSettle();
        final rainBar = currentBar();
        expect(rainBar.waveIntensity, greaterThan(normalBar.waveIntensity));
        expect(rainBar.liquidColor, equals(const Color(0xFF0369A1)));
        expect(rainBar.liquidColor, isNot(equals(normalBar.liquidColor)));
        expect(rainBar.progress, isNot(equals(normalBar.progress)));

        // Switch to Extreme Heat 37°C -> warm coral-amber tint & higher cycle level
        await tester.tap(find.text('Giả lập nắng 37°C'));
        await tester.pumpAndSettle();
        final heatBar = currentBar();
        expect(heatBar.progress, greaterThan(rainBar.progress));
        expect(heatBar.liquidColor, equals(const Color(0xFFF59E0B)));
        expect(heatBar.liquidColor, isNot(equals(rainBar.liquidColor)));

        // Toggle +3 ngày overdose pause -> slate-blue flush tint
        await tester.tap(find.text('+3 ngày tạm ngưng quá liều'));
        await tester.pumpAndSettle();
        final pauseBar = currentBar();
        expect(pauseBar.liquidColor, equals(const Color(0xFF64748B)));
        expect(pauseBar.progress, lessThan(heatBar.progress));
      },
    );
  });
}

class _CircleCountingCanvas implements Canvas {
  int circleCount = 0;

  @override
  void drawCircle(Offset c, double radius, Paint paint) {
    circleCount++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
