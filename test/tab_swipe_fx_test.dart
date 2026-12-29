import 'package:agro_ot_mobile/presentation/screens/main_shell_screen.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_nutrition_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_plot_controller.dart';
import 'package:agro_ot_mobile/presentation/widgets/tactile_3d/tab_swipe_particle_overlay.dart';
import 'package:agro_ot_mobile/presentation/widgets/tactile_3d/tactile_3d_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpFrames(
  WidgetTester tester, {
  int count = 45,
  Duration step = const Duration(milliseconds: 20),
}) async {
  for (int i = 0; i < count; i++) {
    await tester.pump(step);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('TabSwipeParticleOverlay', () {
    testWidgets('stays idle with 0% CPU until emitted, then auto-stops ticker',
        (WidgetTester tester) async {
      final controller = TabSwipeParticleController();
      bool underlyingTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                Center(
                  child: ElevatedButton(
                    onPressed: () => underlyingTapped = true,
                    child: const Text('Underlying Action'),
                  ),
                ),
                Positioned.fill(
                  child: TabSwipeParticleOverlay(
                    controller: controller,
                    maxParticles: 40,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      // 1. Idle state: zero particles, ticker paused.
      expect(controller.activeParticleCount, 0);
      expect(controller.isTickerActive, isFalse);

      // 2. Overlay is IgnorePointer — taps pass through cleanly.
      await tester.tap(find.text('Underlying Action'));
      await tester.pump();
      expect(underlyingTapped, isTrue);

      // 3. Live horizontal drag delta spawns particles proportionally & wakes ticker.
      controller.emitDragDelta(
        deltaX: -60.0,
        pointerYFraction: 0.45,
        velocity: -950.0,
      );
      await tester.pump();
      expect(controller.activeParticleCount, greaterThan(0));
      expect(controller.isTickerActive, isTrue);

      // 4. Tab switch burst emits a rich batch capped cleanly at maxParticles.
      controller.emitTabSwitchBurst(
        direction: 1,
        dockOriginXFraction: 0.7,
        intensity: 1.0,
      );
      await tester.pump(const Duration(milliseconds: 16));
      expect(controller.activeParticleCount, greaterThanOrEqualTo(12));
      expect(controller.activeParticleCount, lessThanOrEqualTo(40));
      expect(controller.isTickerActive, isTrue);

      // 5. Pump through particle lifetimes — all particles fade out & ticker auto-stops.
      await _pumpFrames(tester, count: 160);
      expect(controller.activeParticleCount, 0);
      expect(controller.isTickerActive, isFalse);
    });

    testWidgets('respects disableAnimations accessibility setting',
        (WidgetTester tester) async {
      final controller = TabSwipeParticleController();

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: TabSwipeParticleOverlay(controller: controller),
            ),
          ),
        ),
      );

      controller.emitDragDelta(deltaX: -50.0, velocity: -600.0);
      controller.emitTabSwitchBurst(direction: -1, dockOriginXFraction: 0.5);
      await tester.pump();

      expect(controller.activeParticleCount, 0);
      expect(controller.isTickerActive, isFalse);
    });
  });

  group('Tactile3DButton spring animations & backwards compatibility', () {
    testWidgets(
        'renders all tactile controls, handles spring press/release, and settles cleanly',
        (WidgetTester tester) async {
      int primaryTaps = 0;
      int iconTaps = 0;
      int chipTaps = 0;
      int disabledTaps = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Tactile3DButton(
                    label: 'Lưu công thức',
                    icon: Icons.check_rounded,
                    trailingIcon: Icons.arrow_forward_rounded,
                    fullWidth: true,
                    onPressed: () => primaryTaps++,
                  ),
                  const SizedBox(height: 12),
                  Tactile3DButton(
                    label: 'Nút bị khóa',
                    variant: TactileButtonVariant.tonal,
                    compact: true,
                    enabled: false,
                    onPressed: () => disabledTaps++,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Tactile3DIconButton(
                        icon: Icons.mic_rounded,
                        circular: true,
                        isActive: true,
                        tooltip: 'Ghi âm',
                        onPressed: () => iconTaps++,
                      ),
                      const SizedBox(width: 12),
                      Tactile3DPillChip(
                        label: 'Cà chua',
                        emoji: '🍅',
                        selected: true,
                        onTap: () => chipTaps++,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // Press down and hold briefly to exercise spring compression + liquid sheen.
      final gesture = await tester
          .startGesture(tester.getCenter(find.text('Lưu công thức')));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 60));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(primaryTaps, 1);

      // Rapid taps stay smooth and invoke callback every time.
      for (int i = 0; i < 3; i++) {
        await tester.tap(find.text('Lưu công thức'));
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pumpAndSettle();
      expect(primaryTaps, 4);

      // Disabled button ignores taps.
      await tester.tap(find.text('Nút bị khóa'));
      await tester.pumpAndSettle();
      expect(disabledTaps, 0);

      // Icon button and pill chip spring cleanly.
      await tester.tap(find.byIcon(Icons.mic_rounded));
      await tester.tap(find.text('Cà chua'));
      await tester.pumpAndSettle();
      expect(iconTaps, 1);
      expect(chipTaps, 1);
    });
  });

  group('MainShellScreen 5-tab horizontal swipe & dock sync', () {
    testWidgets(
        'supports horizontal PageView swipe, handles distant jumps, preserves tab state, and omits flying particle overlay',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final nutritionController = FarmNutritionController();
      final libraryController = AgriLibraryController();
      final farmController = FarmPlotController();
      addTearDown(nutritionController.dispose);
      addTearDown(libraryController.dispose);
      addTearDown(farmController.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: MainShellScreen(
            controller: nutritionController,
            library: libraryController,
            farmController: farmController,
          ),
        ),
      );
      await tester.pump();

      // Starts on tab 0 (Trang trại) inside a PageView with ZERO flying particle overlay.
      final pageViewFinder = find.byType(PageView);
      expect(pageViewFinder, findsOneWidget);
      expect(find.byType(TabSwipeParticleOverlay), findsNothing);

      // Swipe right-to-left from the lower half of Tab 0 (outside the 3D stage
      // orbit zone and horizontal chip bars) to tab 1 (Trợ lý AI).
      final pageRect = tester.getRect(pageViewFinder);
      final lowerSwipeOrigin = Offset(
        pageRect.center.dx + 80,
        pageRect.bottom - 110,
      );
      await tester.flingFrom(lowerSwipeOrigin, const Offset(-320, 0), 900);
      await _pumpFrames(tester, count: 45);
      PageView pageView = tester.widget<PageView>(pageViewFinder);
      expect(pageView.controller?.page?.round(), 1);
      expect(find.byType(TabSwipeParticleOverlay), findsNothing);

      // Swipe right-to-left again to tab 2 (Thư viện).
      await tester.fling(pageViewFinder, const Offset(-320, 0), 900);
      await _pumpFrames(tester, count: 45);
      pageView = tester.widget<PageView>(pageViewFinder);
      expect(pageView.controller?.page?.round(), 2);

      // Enter search text in LibraryTab to verify AutomaticKeepAliveClientMixin state preservation.
      final searchField = find.byType(TextField).first;
      await tester.enterText(searchField, 'ca chua');
      await tester.pump();
      expect(find.text('ca chua'), findsOneWidget);

      // Distant tap jump from tab 2 (Thư viện) -> tab 4 (Cá nhân).
      await tester.tap(find.text('Cá nhân').last);
      await _pumpFrames(tester, count: 45);
      pageView = tester.widget<PageView>(pageViewFinder);
      expect(pageView.controller?.page?.round(), 4);
      expect(find.byType(TabSwipeParticleOverlay), findsNothing);

      // Distant tap jump back to tab 2 (Thư viện) — search text must still be preserved!
      await tester.tap(find.text('Thư viện').last);
      await _pumpFrames(tester, count: 45);
      pageView = tester.widget<PageView>(pageViewFinder);
      expect(pageView.controller?.page?.round(), 2);
      expect(find.text('ca chua'), findsOneWidget);

      // Swipe left-to-right back to tab 1 (Trợ lý AI).
      await tester.fling(pageViewFinder, const Offset(320, 0), 900);
      await _pumpFrames(tester, count: 45);
      pageView = tester.widget<PageView>(pageViewFinder);
      expect(pageView.controller?.page?.round(), 1);
      expect(find.byType(TabSwipeParticleOverlay), findsNothing);
    });
  });
}
