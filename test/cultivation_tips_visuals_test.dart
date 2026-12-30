import 'dart:async';
import 'dart:io';

import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:agro_ot_mobile/data/repositories/agri_library_repository.dart';
import 'package:agro_ot_mobile/presentation/screens/tools/cultivation_tips_screen.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Cultivation tips preset & multi-crop model', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test(
      'all 24 tips load with valid multi-crop & family metadata, existing WebP assets, and >= 8 tips per crop',
      () async {
        const repo = AgriLibraryRepository();
        final local = await repo.loadLocalOpenLibrary();

        expect(local.tips.length, 24);
        expect(local.crops.length, 25);

        const expectedIds = {
          // 12 original operations
          'tip_water_morning',
          'tip_ph_window',
          'tip_ec_sunny',
          'tip_spray_window',
          'tip_prune_lower',
          'tip_trichoderma',
          'tip_sticky_trap',
          'tip_crop_rotation',
          'tip_mulching',
          'tip_calcium_consistency',
          'tip_bagging_fruit',
          'tip_harvest_morning',
          // 12 new operations
          'tip_trellis_setup',
          'tip_side_shoot_pruning',
          'tip_hand_pollination',
          'tip_seed_soaking',
          'tip_soil_lime_solarize',
          'tip_raised_bed_drainage',
          'tip_organic_compost_base',
          'tip_shade_net_summer',
          'tip_hilling_root_zone',
          'tip_pinching_branching',
          'tip_foliar_calcium_boron',
          'tip_staggered_harvest',
        };
        expect(local.tips.map((t) => t.id).toSet(), expectedIds);

        final validCropIds = local.crops.map((c) => c.id).toSet();

        for (final tip in local.tips) {
          expect(tip.title, isNotEmpty);
          expect(tip.subtitle, isNotEmpty);
          expect(tip.imageAsset, startsWith('assets/images/tips/'));
          expect(tip.imageAsset, endsWith('.webp'));
          expect(tip.cropFocus, isNotEmpty);
          expect(tip.cropEmoji, isNotEmpty);
          expect(tip.actionLabel, isNotEmpty);
          expect(tip.actionSteps.length, greaterThanOrEqualTo(3));
          expect(tip.details, isNotEmpty);

          // Multi-crop & multi-family guarantees
          expect(
            tip.applicableCropIds.length,
            greaterThanOrEqualTo(5),
            reason:
                'Tip ${tip.id} must apply to at least 5 crops, found ${tip.applicableCropIds.length}',
          );
          expect(
            tip.applicableFamilies,
            isNotEmpty,
            reason: 'Tip ${tip.id} must list applicableFamilies',
          );
          expect(tip.applicabilitySummary, isNotEmpty);
          for (final cid in tip.applicableCropIds) {
            expect(
              validCropIds.contains(cid),
              isTrue,
              reason: 'Unknown cropId "$cid" in tip ${tip.id}',
            );
          }

          final file = File(tip.imageAsset);
          expect(
            file.existsSync(),
            isTrue,
            reason: 'Missing tip image asset: ${tip.imageAsset}',
          );
          expect(
            file.lengthSync(),
            greaterThan(1024),
            reason: 'Tip image asset looks empty/corrupt: ${tip.imageAsset}',
          );
        }

        // Every single one of the 25 crops must match at least 8 illustrated tips
        for (final crop in local.crops) {
          final matched =
              local.tips.where((tip) => tip.appliesToCrop(crop)).toList();
          expect(
            matched.length,
            greaterThanOrEqualTo(8),
            reason:
                'Crop ${crop.id} (${crop.nameVi}) matched only ${matched.length} tips (expected >= 8)',
          );
        }
      },
    );

    test(
      'AgriTip / CultivationTip fromJson null-safety, appliesToCrop, applicabilitySummary, and toJson round-trip',
      () {
        final minimal = CultivationTip.fromJson({
          'id': 'tip_minimal',
          'topic': 'Chăm sóc',
          'title': 'Tiêu đề tối giản',
          'subtitle': 'Phụ đề mặc định',
        });
        expect(minimal.id, 'tip_minimal');
        expect(minimal.hasImageAsset, isFalse);
        expect(minimal.cropEmoji, '🌱');
        expect(minimal.displayCropFocus, isNotEmpty);
        expect(minimal.displayActionLabel, 'Phụ đề mặc định');
        expect(minimal.actionSteps, isEmpty);
        expect(minimal.applicableCropIds, isEmpty);
        expect(minimal.applicableFamilies, isEmpty);

        final tomato = AgriCrop.fromJson({
          'id': 'tomato',
          'slug': 'tomato',
          'nameVi': 'Cà chua',
          'nameEn': 'Tomato',
          'scientificName': 'Solanum lycopersicum',
          'category': 'Cây ăn quả',
        });
        final lettuce = AgriCrop.fromJson({
          'id': 'lettuce',
          'slug': 'lettuce',
          'nameVi': 'Rau xà lách',
          'nameEn': 'Lettuce',
          'scientificName': 'Lactuca sativa',
          'category': 'Rau ăn lá',
        });

        // Empty applicableCropIds + null cropId applies broadly
        expect(minimal.appliesToCrop(tomato), isTrue);
        expect(minimal.appliesToCrop(lettuce), isTrue);

        final rich = CultivationTip.fromJson({
          'id': 'tip_rich',
          'cropId': 'tomato',
          'topic': 'Tạo hình & Giàn',
          'title': 'Tỉa lá già sát gốc',
          'subtitle': 'Thông thoáng gốc',
          'iconKey': 'content_cut',
          'colorHex': '#7C3AED',
          'tintHex': '#F3EEFF',
          'imageAsset': 'assets/images/tips/tip_prune_lower.webp',
          'cropFocus': 'Họ Cà & Họ Bầu bí',
          'cropEmoji': '🍅',
          'actionLabel': 'Cắt lá già dưới chùm quả',
          'actionSteps': ['Bước 1', 'Bước 2', 'Bước 3'],
          'applicableCropIds': [
            'tomato',
            'cucumber',
            'melon',
            'eggplant',
            'bell_pepper',
          ],
          'applicableFamilies': ['Họ Cà', 'Họ Bầu bí'],
          'details': ['Chi tiết 1'],
        });

        expect(rich.appliesToCrop(tomato), isTrue);
        expect(rich.appliesToCrop(lettuce), isFalse);
        expect(
          rich.applicabilitySummary,
          'Áp dụng cho 5 loài · Họ Cà, Họ Bầu bí',
        );

        final roundTrip = CultivationTip.fromJson(rich.toJson());
        expect(roundTrip.id, rich.id);
        expect(roundTrip.cropId, 'tomato');
        expect(roundTrip.imageAsset, 'assets/images/tips/tip_prune_lower.webp');
        expect(roundTrip.cropFocus, 'Họ Cà & Họ Bầu bí');
        expect(roundTrip.cropEmoji, '🍅');
        expect(roundTrip.actionLabel, 'Cắt lá già dưới chùm quả');
        expect(roundTrip.actionSteps, ['Bước 1', 'Bước 2', 'Bước 3']);
        expect(roundTrip.applicableCropIds, rich.applicableCropIds);
        expect(roundTrip.applicableFamilies, ['Họ Cà', 'Họ Bầu bí']);
        expect(roundTrip.details, ['Chi tiết 1']);
      },
    );
  });

  group('CultivationTipsScreen UI', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    Future<AgriLibraryController> createReadyController(
      WidgetTester tester,
    ) async {
      final controller = await tester.runAsync(() async {
        final c = AgriLibraryController();
        if (!c.isReady) {
          final done = Completer<void>();
          void listener() {
            if (c.isReady && !done.isCompleted) {
              done.complete();
            }
          }

          c.addListener(listener);
          await done.future.timeout(const Duration(seconds: 10));
          c.removeListener(listener);
        }
        return c;
      });
      expect(controller, isNotNull);
      expect(controller!.isReady, isTrue);
      expect(controller.tips.length, 24);
      return controller;
    }

    testWidgets(
      'displays 24 visual multi-crop tips, filter toggle, multi-crop detail sheet with zoom viewer, and weekly thumbnails at 390x844 with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = await createReadyController(tester);

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: CultivationTipsScreen(
              library: controller,
              initialCropId: 'tomato',
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tab 1 ("Chủ đề (24)") displays multi-crop summary, toggle, and hero visual cards
        expect(find.text('Chủ đề (24)'), findsOneWidget);
        expect(find.textContaining('thao tác áp dụng cho Cà chua'), findsOneWidget);
        expect(find.textContaining('Phù hợp cây này'), findsOneWidget);
        expect(find.text('Tất cả (24)'), findsOneWidget);
        expect(find.text('Tỉa lá già sát gốc cho cây ăn quả'), findsOneWidget);
        expect(find.textContaining('Thao tác:'), findsWidgets);

        // Toggle "Phù hợp cây này" filter and back to "Tất cả (24)"
        await tester.tap(find.textContaining('Phù hợp cây này'));
        await tester.pumpAndSettle();
        expect(find.text('Tỉa lá già sát gốc cho cây ăn quả'), findsOneWidget);

        await tester.tap(find.text('Tất cả (24)'));
        await tester.pumpAndSettle();

        // Tap the pruning tip card to open rich multi-crop detail sheet
        await tester.tap(find.text('Tỉa lá già sát gốc cho cây ăn quả'));
        await tester.pumpAndSettle();

        expect(find.text('Cây trồng áp dụng'), findsOneWidget);
        expect(find.text('Thao tác thực hiện'), findsOneWidget);
        expect(find.text('Áp dụng cho nhiều loài & họ cây'), findsOneWidget);
        expect(find.byType(InteractiveViewer), findsOneWidget);

        // Tap zoom hint to open fullscreen zoomable viewer before scrolling
        await tester.tap(find.text('Chạm để phóng to'));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Đóng phóng to'), findsOneWidget);
        await tester.tap(find.byTooltip('Đóng phóng to'));
        await tester.pumpAndSettle();

        // Scroll inside bottom sheet to verify numbered steps appear cleanly
        final sheetScrollable = find.descendant(
          of: find.byType(DraggableScrollableSheet),
          matching: find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          ),
        );
        await tester.scrollUntilVisible(
          find.text('Các bước thực hiện'),
          250,
          scrollable: sheetScrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('Các bước thực hiện'), findsOneWidget);

        // Close bottom sheet
        await tester.tap(find.byTooltip('Đóng'));
        await tester.pumpAndSettle();

        // Switch to "Theo tuần" tab and verify LiquidGlassProgressBar header & multiple matched tip thumbnails
        await tester.tap(find.text('Theo tuần'));
        await tester.pumpAndSettle();

        expect(find.text('Tiến trình tuần · Cà chua'), findsOneWidget);
        expect(find.text('Thao tác minh họa nên áp dụng'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders cleanly with zero overflow at compact 360x780 viewport across both tabs and detail sheet',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final controller = await createReadyController(tester);

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: CultivationTipsScreen(
              library: controller,
              initialCropId: 'cucumber',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Chủ đề (24)'), findsOneWidget);
        expect(
          find.textContaining('thao tác áp dụng cho Dưa chuột'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        // Open first card detail sheet at compact width
        await tester.ensureVisible(find.text('Xem chi tiết').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Xem chi tiết').first);
        await tester.pumpAndSettle();

        final sheetScrollable = find.descendant(
          of: find.byType(DraggableScrollableSheet),
          matching: find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          ),
        );
        await tester.scrollUntilVisible(
          find.text('Áp dụng cho nhiều loài & họ cây'),
          220,
          scrollable: sheetScrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('Áp dụng cho nhiều loài & họ cây'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byTooltip('Đóng'));
        await tester.pumpAndSettle();

        // Switch to "Theo tuần" at compact width
        await tester.tap(find.text('Theo tuần'));
        await tester.pumpAndSettle();
        expect(find.text('Tiến trình tuần · Dưa chuột'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
