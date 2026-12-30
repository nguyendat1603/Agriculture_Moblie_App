import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/presentation/screens/main_shell_screen.dart';
import 'package:agro_ot_mobile/presentation/screens/tabs/farm_management_tab.dart';
import 'package:agro_ot_mobile/presentation/screens/tabs/library_tab.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_nutrition_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_plot_controller.dart';
import 'package:agro_ot_mobile/presentation/widgets/tactile_3d/clay_3d_card.dart';
import 'package:agro_ot_mobile/presentation/widgets/tactile_3d/liquid_glass_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpFrames(
  WidgetTester tester, {
  int count = 40,
  Duration step = const Duration(milliseconds: 20),
}) async {
  for (int i = 0; i < count; i++) {
    await tester.pump(step);
  }
}

bool? _tickerEnabledForTab(WidgetTester tester, int tabIndex) {
  final tabHost = find.byKey(
    ValueKey<String>('main_shell_tab_$tabIndex'),
    skipOffstage: false,
  );
  if (tabHost.evaluate().isEmpty) return null;

  final tickerFinder = find.descendant(
    of: tabHost,
    matching: find.byType(TickerMode, skipOffstage: false),
    skipOffstage: false,
  );
  if (tickerFinder.evaluate().isEmpty) return null;

  return tester.widget<TickerMode>(tickerFinder.first).enabled;
}

List<Widget> _widgetsBetween({
  required WidgetTester tester,
  required Finder childFinder,
  required Key stopAtAncestorKey,
}) {
  final collected = <Widget>[];
  final element = tester.element(childFinder);
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget.key == stopAtAncestorKey) {
      return false;
    }
    collected.add(widget);
    return true;
  });
  return collected;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('UI Performance Guard — Zero Slop & Zero Offscreen Tickers', () {
    testWidgets(
      'StaggeredFadeSlide renders immediately without Opacity saveLayer, FadeTransition, or entrance ticker',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: const Scaffold(
              body: StaggeredFadeSlide(
                index: 4,
                duration: Duration(milliseconds: 450),
                offsetY: 16.0,
                child: Text('Instant Telemetry Card'),
              ),
            ),
          ),
        );

        // Must be visible immediately on frame 1 with zero scheduled animation ticks.
        expect(find.text('Instant Telemetry Card'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(StaggeredFadeSlide),
            matching: find.byType(Opacity),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(StaggeredFadeSlide),
            matching: find.byType(FadeTransition),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(StaggeredFadeSlide),
            matching: find.byType(Transform),
          ),
          findsNothing,
        );
        expect(tester.binding.transientCallbackCount, 0);
      },
    );

    testWidgets(
      'MainShellScreen enables TickerMode for active tab and disables TickerMode for distant offscreen tabs',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final nutritionController = FarmNutritionController();
        final libraryController = AgriLibraryController();
        final farmController = FarmPlotController(autoFetchWeather: false);
        addTearDown(nutritionController.dispose);
        addTearDown(libraryController.dispose);
        addTearDown(farmController.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: MainShellScreen(
              controller: nutritionController,
              library: libraryController,
              farmController: farmController,
            ),
          ),
        );
        await _pumpFrames(tester, count: 20);

        // On Tab 0 (Trang trại): Tab 0 TickerMode is enabled.
        expect(_tickerEnabledForTab(tester, 0), isTrue);

        // Jump to Tab 3 (Cộng đồng): Tab 3 active, Tab 0 kept alive offstage with TickerMode disabled.
        await tester.tap(find.text('Cộng đồng').last);
        await _pumpFrames(tester, count: 40);
        expect(_tickerEnabledForTab(tester, 3), isTrue);
        expect(_tickerEnabledForTab(tester, 0), isFalse);

        // Jump to Tab 4 (Cá nhân): Tab 4 active, Tab 0 still has TickerMode disabled.
        await tester.tap(find.text('Cá nhân').last);
        await _pumpFrames(tester, count: 40);
        expect(_tickerEnabledForTab(tester, 4), isTrue);
        expect(_tickerEnabledForTab(tester, 0), isFalse);

        // Return to Tab 0 (Trang trại): Tab 0 re-enables, distant Tab 3 & Tab 4 disable.
        await tester.tap(find.text('Trang trại').last);
        await _pumpFrames(tester, count: 40);
        expect(_tickerEnabledForTab(tester, 0), isTrue);
        expect(_tickerEnabledForTab(tester, 3), isFalse);
        expect(_tickerEnabledForTab(tester, 4), isFalse);
      },
    );

    testWidgets(
      'Resting _ParallaxKeepAliveTabPage short-circuits Opacity saveLayer and Transform wrappers',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final nutritionController = FarmNutritionController();
        final libraryController = AgriLibraryController();
        final farmController = FarmPlotController(autoFetchWeather: false);
        addTearDown(nutritionController.dispose);
        addTearDown(libraryController.dispose);
        addTearDown(farmController.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: MainShellScreen(
              controller: nutritionController,
              library: libraryController,
              farmController: farmController,
            ),
          ),
        );
        await _pumpFrames(tester, count: 25);

        // Resting Tab 0 must not be wrapped in Opacity or Transform inside _ParallaxKeepAliveTabPage,
        // and each kept-alive tab isolates painting with a RepaintBoundary.
        final tab0Wrappers = _widgetsBetween(
          tester: tester,
          childFinder: find.byType(FarmManagementTab),
          stopAtAncestorKey: const ValueKey<String>('main_shell_tab_0'),
        );
        expect(tab0Wrappers.whereType<Opacity>(), isEmpty);
        expect(tab0Wrappers.whereType<Transform>(), isEmpty);
        expect(tab0Wrappers.whereType<RepaintBoundary>(), isNotEmpty);

        // Resting PageView host must also short-circuit the full-screen jump Opacity saveLayer.
        final pageViewAncestors = <Widget>[];
        tester.element(find.byType(PageView)).visitAncestorElements((ancestor) {
          if (ancestor.widget is Scaffold) return false;
          pageViewAncestors.add(ancestor.widget);
          return true;
        });
        expect(pageViewAncestors.whereType<Opacity>(), isEmpty);

        // Jump to Tab 2 (Thư viện) and let transition settle: resting Tab 2 also has zero Opacity/Transform.
        await tester.tap(find.text('Thư viện').last);
        await _pumpFrames(tester, count: 40);

        final tab2Wrappers = _widgetsBetween(
          tester: tester,
          childFinder: find.byType(LibraryTab),
          stopAtAncestorKey: const ValueKey<String>('main_shell_tab_2'),
        );
        expect(tab2Wrappers.whereType<Opacity>(), isEmpty);
        expect(tab2Wrappers.whereType<Transform>(), isEmpty);
        expect(tab2Wrappers.whereType<RepaintBoundary>(), isNotEmpty);
      },
    );

    testWidgets(
      'Padded Clay3DCard skips redundant ClipRRect GPU pass while zero-padding cards preserve clipping',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: const Scaffold(
              body: Column(
                children: [
                  Clay3DCard(
                    key: ValueKey<String>('padded_clay_card'),
                    child: Text('Padded Card'),
                  ),
                  Clay3DCard(
                    key: ValueKey<String>('bleed_clay_card'),
                    padding: EdgeInsets.zero,
                    child: Text('Full-bleed Card'),
                  ),
                ],
              ),
            ),
          ),
        );

        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('padded_clay_card')),
            matching: find.byType(ClipRRect),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byKey(const ValueKey<String>('bleed_clay_card')),
            matching: find.byType(ClipRRect),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'LiquidGlassSurface default instance runs with zero active ambient ticker',
      (WidgetTester tester) async {
        // Explicitly allow ambient loops in tests so any accidental default ticker
        // would fire and fail the transientCallbackCount / pumpAndSettle assertions.
        LiquidGlassSurface.allowAmbientLoopInTests = true;
        addTearDown(() {
          LiquidGlassSurface.allowAmbientLoopInTests = false;
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: const Scaffold(
              body: Column(
                children: [
                  LiquidGlassSurface(
                    key: ValueKey<String>('static_light_surface'),
                    child: Text('Static Light Surface'),
                  ),
                  LiquidGlassSurface(
                    key: ValueKey<String>('static_deep_surface'),
                    tone: LiquidGlassTone.deep,
                    child: Text('Static Deep Surface'),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        final lightSurface = tester.widget<LiquidGlassSurface>(
          find.byKey(const ValueKey<String>('static_light_surface')),
        );
        final deepSurface = tester.widget<LiquidGlassSurface>(
          find.byKey(const ValueKey<String>('static_deep_surface')),
        );

        expect(lightSurface.animate, isFalse);
        expect(lightSurface.showWaves, isFalse);
        expect(lightSurface.showBubbles, isFalse);
        expect(lightSurface.enableBlur, isFalse);
        expect(deepSurface.animate, isFalse);
        expect(deepSurface.showWaves, isFalse);

        // Zero active ambient tickers even when allowAmbientLoopInTests is true.
        expect(tester.binding.transientCallbackCount, 0);
        await tester.pumpAndSettle();
        expect(find.text('Static Light Surface'), findsOneWidget);
        expect(find.text('Static Deep Surface'), findsOneWidget);
      },
    );
  });
}
