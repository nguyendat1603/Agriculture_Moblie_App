import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/data/datasources/remote/agro_api_client.dart';
import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:agro_ot_mobile/data/models/farm_plot_models.dart';
import 'package:agro_ot_mobile/data/repositories/agri_library_repository.dart';
import 'package:agro_ot_mobile/presentation/screens/tabs/ai_agent_tab.dart';
import 'package:agro_ot_mobile/presentation/screens/tabs/profile_tab.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_nutrition_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_plot_controller.dart';
import 'package:agro_ot_mobile/presentation/widgets/formatted_ai_text.dart';
import 'package:agro_ot_mobile/presentation/widgets/tactile_3d/tactile_3d.dart';

class _MockStatusApiClient extends AgroApiClient {
  final bool online;

  const _MockStatusApiClient({this.online = false}) : super(baseUrl: '');

  @override
  Future<bool> checkHealth() async => online;

  @override
  Future<List<CommunityPostModel>?> fetchCommunityPosts() async => const [];
}

void _assertZeroRawMarkdown(String text, {String? reason}) {
  expect(text, isNot(contains('***')), reason: reason);
  expect(text, isNot(contains('**')), reason: reason);
  expect(text, isNot(contains('*')), reason: reason);
  expect(text, isNot(contains('###')), reason: reason);
  expect(text, isNot(contains('##')), reason: reason);
  expect(text, isNot(contains('---')), reason: reason);
  expect(text, isNot(contains('___')), reason: reason);
  expect(text, isNot(contains('`')), reason: reason);
}

Future<void> _setViewport(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<(FarmPlotController, AgriLibraryController)> _createReadyAiControllers({
  bool backendOnline = false,
}) async {
  final farmCtrl = FarmPlotController(autoFetchWeather: false);
  final library = AgriLibraryController(
    repository: AgriLibraryRepository(
      apiClient: _MockStatusApiClient(online: backendOnline),
    ),
  );
  for (int i = 0; i < 40 && (!farmCtrl.isReady || !library.isReady); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
  // Allow background health check microtask/future to settle.
  await Future<void>.delayed(const Duration(milliseconds: 30));
  return (farmCtrl, library);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('AiAgentTab Selective Liquid Glass Polish', () {
    for (final viewport in const [Size(360, 780), Size(390, 844)]) {
      testWidgets(
        'renders LiquidGlass surfaces with zero overflow at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (WidgetTester tester) async {
          await _setViewport(tester, viewport);
          late FarmPlotController farmCtrl;
          late AgriLibraryController library;

          await tester.runAsync(() async {
            final pair = await _createReadyAiControllers();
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
          await tester.pump(const Duration(milliseconds: 350));

          // Verify selective LiquidGlass surfaces exist across key zones
          expect(find.byType(LiquidGlassSurface), findsWidgets);
          expect(
            find.byKey(const ValueKey<String>('ai_agent_status_badge')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('ai_protocol_summary_glass')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('ai_bubble_glass_welcome')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('ai_composer_glass_dock')),
            findsOneWidget,
          );

          // Verify AI bubble shell stays lightweight (static, zero blur/bubbles) for 60fps list scrolling
          final welcomeGlass = tester.widget<LiquidGlassSurface>(
            find.byKey(const ValueKey<String>('ai_bubble_glass_welcome')),
          );
          expect(welcomeGlass.enableBlur, isFalse);
          expect(welcomeGlass.animate, isFalse);
          expect(welcomeGlass.showBubbles, isFalse);
          expect(welcomeGlass.waveIntensity, closeTo(0.45, 0.001));

          // Verify bottom frosted composer dock stays high-FPS (no BackdropFilter blur)
          final composerGlass = tester.widget<LiquidGlassSurface>(
            find.byKey(const ValueKey<String>('ai_composer_glass_dock')),
          );
          expect(composerGlass.enableBlur, isFalse);
          expect(composerGlass.animate, isFalse);

          // Expand collapsible farm protocol summary banner and verify no overflow
          await tester.tap(find.text('Phác đồ AI'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
          expect(find.text('Đạm (N)'), findsOneWidget);

          // Switch K1..K4 time-block pills and verify active LiquidGlass badge moves
          await tester.ensureVisible(find.text('K2 Trưa'));
          await tester.pump();
          await tester.tap(find.text('K2 Trưa'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 220));
          expect(
            find.byKey(const ValueKey<String>('time_block_pill_active_2')),
            findsOneWidget,
          );

          await tester.ensureVisible(find.text('K4 Đêm'));
          await tester.pump();
          await tester.tap(find.text('K4 Đêm'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 220));
          expect(
            find.byKey(const ValueKey<String>('time_block_pill_active_4')),
            findsOneWidget,
          );
          expect(find.text('Ngắt'), findsOneWidget);

          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'quick question interaction works cleanly and FormattedAiText stays free of raw markdown',
      (WidgetTester tester) async {
        await _setViewport(tester, const Size(390, 844));
        late FarmPlotController farmCtrl;
        late AgriLibraryController library;

        await tester.runAsync(() async {
          final pair = await _createReadyAiControllers();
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
        await tester.pump(const Duration(milliseconds: 350));

        // Tap quick question chip "Nay tưới rồi"
        await tester.tap(find.text('Nay tưới rồi'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));

        expect(farmCtrl.isCareTaskDoneToday(CareTaskType.watering), isTrue);
        expect(find.byType(FormattedAiText), findsAtLeastNWidgets(2));

        // Tap another quick question chip "Hôm nay cần làm gì?"
        await tester.scrollUntilVisible(
          find.text('Hôm nay cần làm gì?'),
          140,
          scrollable: find.byWidgetPredicate(
            (w) =>
                w is Scrollable && w.axisDirection == AxisDirection.right,
          ).last,
        );
        await tester.tap(find.text('Hôm nay cần làm gì?'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));

        // Verify all FormattedAiText widgets and rendered RichText nodes have zero raw markdown
        final formattedWidgets = tester.widgetList<FormattedAiText>(
          find.byType(FormattedAiText),
        );
        expect(formattedWidgets.length, greaterThanOrEqualTo(3));
        for (final formatted in formattedWidgets) {
          _assertZeroRawMarkdown(
            formatted.text,
            reason: 'FormattedAiText input leaked raw markdown',
          );
        }
        for (final rt in tester.widgetList<RichText>(find.byType(RichText))) {
          final rendered = rt.text.toPlainText(includePlaceholders: false);
          // Skip static KPI labels pH* / EC* inside summary header
          if (rendered == 'pH*' || rendered == 'EC*') continue;
          _assertZeroRawMarkdown(
            rendered,
            reason: 'Rendered RichText leaked markdown: "$rendered"',
          );
        }

        expect(tester.takeException(), isNull);
      },
    );
  });

  group('ProfileTab Selective Liquid Glass & Water-Tube Progress', () {
    for (final viewport in const [Size(360, 780), Size(390, 844)]) {
      testWidgets(
        'renders Farmer Summary LiquidGlass + LiquidGlassProgressBar with zero overflow at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (WidgetTester tester) async {
          await _setViewport(tester, viewport);
          late AgriLibraryController library;
          final nutritionCtrl = FarmNutritionController();

          await tester.runAsync(() async {
            final pair = await _createReadyAiControllers(backendOnline: false);
            pair.$1.dispose();
            library = pair.$2;
          });
          addTearDown(() {
            nutritionCtrl.dispose();
            library.dispose();
          });

          int libraryTabOpened = 0;

          await tester.pumpWidget(
            MaterialApp(
              theme: PlantixTheme.lightTheme(),
              home: ProfileTab(
                nutritionController: nutritionCtrl,
                library: library,
                onOpenLibraryTab: () => libraryTabOpened++,
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));

          // Verify Farmer Summary uses LiquidGlassSurface and water-tube progress bar
          expect(
            find.byKey(const ValueKey<String>('profile_farmer_summary_glass')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('profile_status_glass_badge')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('profile_water_tube_progress')),
            findsOneWidget,
          );
          expect(find.byType(LiquidGlassProgressBar), findsOneWidget);
          expect(find.text('Tiến độ hồ sơ nhà vườn'), findsOneWidget);
          final progressTitleRender = tester.renderObject<RenderParagraph>(
            find.text('Tiến độ hồ sơ nhà vườn'),
          );
          expect(
            progressTitleRender.didExceedMaxLines,
            isFalse,
            reason:
                'Tiến độ hồ sơ nhà vườn must render without ellipsis truncation at ${viewport.width.toInt()}x${viewport.height.toInt()}',
          );
          expect(find.text('Người làm vườn'), findsOneWidget);
          expect(find.text('Ngoại tuyến'), findsOneWidget);
          expect(find.text('2/4 mốc'), findsOneWidget);
          expect(find.text('50%'), findsOneWidget);

          // Verify saved lists & tools stay clean white Clay3DCard surfaces
          expect(find.byType(Clay3DCard), findsNWidgets(2));
          expect(find.text('ĐÃ LƯU'), findsOneWidget);
          expect(find.text('CÔNG CỤ'), findsOneWidget);

          final bar = tester.widget<LiquidGlassProgressBar>(
            find.byKey(const ValueKey<String>('profile_water_tube_progress')),
          );
          expect(bar.onDarkSurface, isTrue);
          expect(bar.progress, closeTo(0.5, 0.01));

          // Tap first milestone droplet ("Cây vườn") -> calls onOpenLibraryTab
          await tester.tap(find.text('Cây vườn'));
          await tester.pump();
          expect(libraryTabOpened, 1);

          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'LiquidGlassProgressBar updates live when farmer bookmarks disease or connects online',
      (WidgetTester tester) async {
        await _setViewport(tester, const Size(390, 844));
        late AgriLibraryController library;
        final nutritionCtrl = FarmNutritionController();

        await tester.runAsync(() async {
          final pair = await _createReadyAiControllers(backendOnline: true);
          pair.$1.dispose();
          library = pair.$2;
        });
        addTearDown(() {
          nutritionCtrl.dispose();
          library.dispose();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: ProfileTab(
              nutritionController: nutritionCtrl,
              library: library,
              onOpenLibraryTab: () {},
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        // Online + tracked crops + nutrition plan -> 3/4 mốc (75%)
        expect(find.text('Trực tuyến'), findsOneWidget);
        expect(find.text('3/4 mốc'), findsOneWidget);
        expect(find.text('75%'), findsOneWidget);

        // Bookmark a disease -> reaches 4/4 mốc (100%) with smooth water-tube surge
        final diseaseId =
            library.diseases.isNotEmpty ? library.diseases.first.id : 'd_demo';
        await tester.runAsync(() => library.toggleBookmarkDisease(diseaseId));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 850));

        expect(find.text('4/4 mốc'), findsOneWidget);
        expect(find.text('100%'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
