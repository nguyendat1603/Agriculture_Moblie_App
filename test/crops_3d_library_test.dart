import 'dart:convert';
import 'dart:io';

import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:agro_ot_mobile/presentation/screens/details/crop_detail_screen.dart';
import 'package:agro_ot_mobile/presentation/screens/tabs/library_tab.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/widgets/crop_agronomy_sections.dart';
import 'package:agro_ot_mobile/presentation/widgets/crop_real_photo_gallery.dart';
import 'package:agro_ot_mobile/presentation/widgets/tactile_3d/tactile_3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

AgriCrop _buildSampleTomato() {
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
    shortSummary: 'Cây ăn quả ưa nắng, cần cân đối Canxi và Kali khi nuôi trái.',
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
        title: 'Ra hoa / Tạo tán',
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
        title: 'Nuôi quả / Thu hoạch',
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

Future<AgriLibraryController> _createReadyLibrary(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  late AgriLibraryController library;
  await tester.runAsync(() async {
    library = AgriLibraryController();
    for (var i = 0; i < 120 && !library.isReady; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  });
  await tester.pump();
  expect(library.isReady, isTrue);
  addTearDown(library.dispose);
  return library;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Crop3DTurntable — all 25 crops, 4 stages & 360° drag', () {
    testWidgets(
      'All 25 crop IDs from crops_library.json render cleanly across all 4 stages & drag rotation',
      (WidgetTester tester) async {
        final raw = File('assets/presets/crops_library.json').readAsStringSync();
        final jsonMap = jsonDecode(raw) as Map<String, dynamic>;
        final items =
            (jsonMap['items'] as List<dynamic>).cast<Map<String, dynamic>>();
        final cropIds = items.map((e) => e['id'] as String).toList();
        expect(cropIds.length, 25);

        String activeCropId = cropIds.first;
        int activeStage = 0;
        late StateSetter hostSetState;

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 340,
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      hostSetState = setState;
                      return Crop3DTurntable(
                        cropId: activeCropId,
                        stageIndex: activeStage,
                        onStageChanged: (idx) =>
                            setState(() => activeStage = idx),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (var c = 0; c < cropIds.length; c++) {
          final id = cropIds[c];
          for (var stage = 0; stage < 4; stage++) {
            hostSetState(() {
              activeCropId = id;
              activeStage = stage;
            });
            await tester.pump(const Duration(milliseconds: 90));
            expect(
              tester.takeException(),
              isNull,
              reason: 'Crop $id at stage $stage should render cleanly',
            );
          }

          // Exercise horizontal 360° drag rotation with rotational inertia
          await tester.drag(
            find.byType(Crop3DTurntable),
            const Offset(110, 0),
          );
          await tester.pump(const Duration(milliseconds: 80));
          expect(
            tester.takeException(),
            isNull,
            reason: 'Drag rotation on $id should not throw',
          );
        }

        // Exercise auto-rotate toggle & 1-tap reset button
        await tester.tap(find.byIcon(Icons.sync_rounded));
        await tester.pump();
        expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
        await tester.tap(find.byIcon(Icons.play_arrow_rounded));
        await tester.pump();
        expect(find.byIcon(Icons.sync_rounded), findsOneWidget);

        await tester.tap(find.byIcon(Icons.refresh_rounded));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Crop3DTurntable ticks smoothly when ambient loop enabled and stops under disableAnimations',
      (WidgetTester tester) async {
        Crop3DTurntable.allowAmbientLoopInTests = true;
        addTearDown(() => Crop3DTurntable.allowAmbientLoopInTests = false);

        // 1. Live ambient turntable drift ticks frame-by-frame cleanly
        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(16),
                child: Crop3DTurntable(cropId: 'passion_fruit', stageIndex: 3),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);

        // 2. With disableAnimations: true, ambient loop is suppressed and settles immediately
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              theme: PlantixTheme.lightTheme(),
              home: const Scaffold(
                body: Padding(
                  padding: EdgeInsets.all(16),
                  child: Crop3DTurntable(cropId: 'sweet_corn', stageIndex: 2),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.drag(
          find.byType(Crop3DTurntable),
          const Offset(-95, 0),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('LibraryTab — real botanical crop grid, Hero tags & selective Liquid Glass', () {
    testWidgets(
      'LibraryTab renders real botanical photos + Hero tags and opens CropDetailScreen in Ảnh thực tế mode',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final library = await _createReadyLibrary(tester);
        expect(library.crops.length, 25);

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: LibraryTab(library: library),
          ),
        );
        await tester.pumpAndSettle();

        // Selective Liquid Glass present on search pill, shortcuts, segment switch & active filter
        expect(find.byType(LiquidGlassSurface), findsWidgets);

        // Switch segment to "Cây trồng (25)"
        await tester.tap(find.text('Cây trồng (25)'));
        await tester.pumpAndSettle();

        // Crop cards display real botanical Image photos wrapped in Hero(tag: 'crop-3d-<id>') + badge
        final firstCrop = library.crops.first;
        final heroFinder = find.byWidgetPredicate(
          (w) => w is Hero && w.tag == 'crop-3d-${firstCrop.id}',
        );
        expect(heroFinder, findsOneWidget);
        expect(
          find.descendant(of: heroFinder, matching: find.byType(Image)),
          findsOneWidget,
        );
        expect(find.text('Ảnh thực tế · 3D'), findsWidgets);

        // Ensure flat emoji is NOT rendered on the crop card
        expect(find.text(firstCrop.emoji), findsNothing);

        // Open CropDetailScreen via crop card tap (exercising Hero flight!)
        await tester.tap(find.text(firstCrop.nameVi).first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        await tester.pumpAndSettle();

        expect(find.byType(CropDetailScreen), findsOneWidget);
        expect(find.byType(CropRealPhotoGallery), findsOneWidget);
        expect(find.byType(Crop3DTurntable), findsNothing);
        expect(
          find.byWidgetPredicate(
            (w) => w is Hero && w.tag == 'crop-3d-${firstCrop.id}',
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'LibraryTab renders cleanly at 360x780 with real crop photos, shortcuts & filter switching',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final library = await _createReadyLibrary(tester);
        expect(library.crops.length, 25);

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: LibraryTab(library: library),
          ),
        );
        await tester.pumpAndSettle();

        // Switch to Cây trồng & tap a crop category pill + search query
        await tester.tap(find.text('Cây trồng (25)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cây ăn quả'));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(GridView),
            matching: find.byType(Image),
          ),
          findsWidgets,
        );
        expect(find.text('Ảnh thực tế · 3D'), findsWidgets);

        await tester.enterText(find.byType(TextField), 'ca chua');
        await tester.pumpAndSettle();
        expect(find.text('Cà chua'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('CropDetailScreen — real photo gallery, 4-stage strip, 3D toggle & zero overflow matrix', () {
    Future<void> pumpDetailAtSize(
      WidgetTester tester, {
      required Size size,
      bool disableAnimations = false,
      required AgriCrop crop,
      required AgriLibraryController library,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: size,
            disableAnimations: disableAnimations,
          ),
          child: MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: CropDetailScreen(crop: crop, library: library),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'CropDetailScreen opens in Ảnh thực tế, switches all 4 stages via strip, zooms modal, and toggles to 3D turntable at 360x780 & 390x844',
      (WidgetTester tester) async {
        final library = await _createReadyLibrary(tester);
        final tomato = _buildSampleTomato();

        // 1. Test compact 360x780 viewport
        await pumpDetailAtSize(
          tester,
          size: const Size(360, 780),
          crop: tomato,
          library: library,
        );

        // Zero flat emoji clash on Hero header; opens in Ảnh thực tế by default
        expect(find.text('🍅'), findsNothing);
        expect(find.byType(CropRealPhotoGallery), findsOneWidget);
        expect(find.byKey(const Key('crop_view_photo_btn')), findsOneWidget);
        expect(find.byKey(const Key('crop_view_3d_btn')), findsOneWidget);
        expect(find.byType(Crop3DTurntable), findsNothing);
        expect(
          find.descendant(
            of: find.byType(CropRealPhotoGallery),
            matching: find.byType(Image),
          ),
          findsWidgets,
        );
        // Inline FAO scientific citation badge next to scientific name
        expect(find.text(tomato.sourceRef), findsOneWidget);

        // Switch all 4 stages cleanly via the real-photo thumbnail strip
        for (var idx = 0; idx < 4; idx++) {
          await tester.tap(find.byKey(Key('crop_stage_thumb_$idx')));
          await tester.pumpAndSettle();
          expect(find.textContaining('Giai đoạn ${idx + 1}/4'), findsOneWidget);
        }

        // Tap main photo -> opens fullscreen InteractiveViewer modal -> close cleanly
        await tester.tap(find.byKey(const Key('crop_photo_main_frame')));
        await tester.pumpAndSettle();
        expect(find.byType(InteractiveViewer), findsOneWidget);
        expect(
          find.textContaining('Tham chiếu khoa học: ${tomato.sourceRef}'),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('crop_photo_modal_close')));
        await tester.pumpAndSettle();
        expect(find.byType(InteractiveViewer), findsNothing);

        // Reset to stage 0 ('Cây con') via photo strip before checking lower NPK sync
        await tester.tap(find.byKey(const Key('crop_stage_thumb_0')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Giai đoạn 1/4'), findsOneWidget);

        // Scroll down to NPK stage pills & tap 'Ra hoa / Tạo tán' (index 2)
        final verticalScrollable = find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        );
        final floweringChip = find.widgetWithText(
          Tactile3DPillChip,
          'Ra hoa / Tạo tán',
        );
        await tester.scrollUntilVisible(
          floweringChip,
          220,
          scrollable: verticalScrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('NPK 16-16-8'), findsOneWidget);

        await tester.tap(floweringChip);
        await tester.pumpAndSettle();
        expect(find.text('NPK 15-30-15'), findsOneWidget);

        // Verify LiquidGlassProgressBar header label does NOT truncate at 360px
        final stageBarHeader = find.text('Tiến độ giai đoạn');
        expect(stageBarHeader, findsOneWidget);
        final headerRender =
            tester.renderObject<RenderObject>(stageBarHeader);
        expect(
          (headerRender as dynamic).didExceedMaxLines,
          isFalse,
          reason: 'Tiến độ giai đoạn should never truncate with ... at 360px',
        );

        // Scroll back to top and verify gallery synced to stageIndex 2
        await tester.scrollUntilVisible(
          find.byType(CropRealPhotoGallery),
          -260,
          scrollable: verticalScrollable,
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Giai đoạn 3/4'), findsOneWidget);

        // Toggle to Mô hình 3D -> shows Crop3DTurntable synced at stageIndex 2 + 360° drag
        await tester.tap(find.byKey(const Key('crop_view_3d_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(Crop3DTurntable), findsOneWidget);
        Crop3DTurntable currentTurntable() =>
            tester.widget<Crop3DTurntable>(find.byType(Crop3DTurntable));
        expect(currentTurntable().cropId, 'tomato');
        expect(currentTurntable().stageIndex, 2);

        await tester.drag(
          find.byType(Crop3DTurntable),
          const Offset(-120, 0),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Toggle back to Ảnh thực tế -> hides Crop3DTurntable
        await tester.tap(find.byKey(const Key('crop_view_photo_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(Crop3DTurntable), findsNothing);

        // 2. Test 390x844 viewport with disableAnimations: true
        await pumpDetailAtSize(
          tester,
          size: const Size(390, 844),
          disableAnimations: true,
          crop: tomato,
          library: library,
        );

        expect(find.byType(CropRealPhotoGallery), findsOneWidget);
        await tester.tap(find.byKey(const Key('crop_view_3d_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(Crop3DTurntable), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byType(Crop3DTurntable),
            matching: find.text('Sinh trưởng'),
          ),
        );
        await tester.pumpAndSettle();
        expect(currentTurntable().stageIndex, 1);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Library fixes — 100 real photos, emojis, Planting Spacing diagram & green_bean 3D', () {
    test(
      'All 100 stage photo assets declared in crops_library.json exist on disk (> 2000 bytes) with distinct stage photos per crop',
      () {
        final raw = File('assets/presets/crops_library.json').readAsStringSync();
        final jsonMap = jsonDecode(raw) as Map<String, dynamic>;
        final items =
            (jsonMap['items'] as List<dynamic>).cast<Map<String, dynamic>>();
        expect(items.length, 25);

        var totalStagePhotos = 0;
        for (final item in items) {
          final crop = AgriCrop.fromJson(item);
          expect(crop.photoAsset, isNotEmpty,
              reason: 'Crop ${crop.id} must declare photoAsset');
          expect(crop.photoAttribution, isNotEmpty,
              reason: 'Crop ${crop.id} must declare photoAttribution');
          expect(crop.stages.length, 4);

          final cropStagePaths = <String>{};
          for (final st in crop.stages) {
            expect(st.photoAsset, isNotEmpty,
                reason: '${crop.id}_${st.stageCode} missing photoAsset');
            expect(st.photoAttribution, isNotEmpty,
                reason: '${crop.id}_${st.stageCode} missing photoAttribution');
            expect(crop.resolvedPhotoAssetForStage(st.stageCode), st.photoAsset);

            final file = File(st.photoAsset);
            expect(file.existsSync(), isTrue,
                reason: 'Missing crop stage photo on disk: ${st.photoAsset}');
            expect(file.lengthSync(), greaterThan(2000),
                reason: 'Photo too small/corrupt: ${st.photoAsset}');
            cropStagePaths.add(st.photoAsset);
            totalStagePhotos++;
          }
          expect(cropStagePaths.length, 4,
              reason: 'Crop ${crop.id} must have 4 distinct stage photos');
        }
        expect(totalStagePhotos, 100);
      },
    );

    test(
      'All 25 crops in crops_library.json use valid Unicode <= 12.0 emojis (no tofu boxes)',
      () {
        final raw = File('assets/presets/crops_library.json').readAsStringSync();
        final jsonMap = jsonDecode(raw) as Map<String, dynamic>;
        final items =
            (jsonMap['items'] as List<dynamic>).cast<Map<String, dynamic>>();
        expect(items.length, 25);

        const forbiddenPostUnicode12 = <String>{
          '🫘', // U+1FAD8 (Unicode 14.0)
          '🫛', // U+1FADB (Unicode 15.0)
          '🫚', // U+1FADA (Unicode 15.0)
          '🫑', // U+1FAD1 (Unicode 13.0)
        };

        for (final item in items) {
          final id = item['id'] as String;
          final emoji = item['emoji'] as String;
          expect(emoji, isNotEmpty, reason: 'Crop $id must have an emoji');
          expect(
            forbiddenPostUnicode12.contains(emoji),
            isFalse,
            reason: 'Crop $id must not use post-Unicode 12.0 emoji $emoji',
          );
          for (final rune in emoji.runes) {
            expect(
              rune < 0x1FA70,
              isTrue,
              reason:
                  'Crop $id emoji $emoji contains U+${rune.toRadixString(16).toUpperCase()} (>= Unicode 12 Extended-A)',
            );
          }
        }

        final greenBean = items.firstWhere((e) => e['id'] == 'green_bean');
        expect(greenBean['emoji'], isNot('🫘'));
        expect(greenBean['emoji'], '🌿');
      },
    );

    testWidgets(
      'CropAgronomySections renders Planting Spacing CustomPaint at full non-zero size (360px & 430px)',
      (WidgetTester tester) async {
        final tomato = _buildSampleTomato();

        for (final width in [360.0, 430.0]) {
          tester.view.physicalSize = Size(width, 844);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            MaterialApp(
              theme: PlantixTheme.lightTheme(),
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: CropAgronomySections(crop: tomato),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final diagramFinder =
              find.byKey(const ValueKey('planting_spacing_diagram'));
          expect(diagramFinder, findsOneWidget);

          final diagramSize = tester.getSize(diagramFinder);
          expect(
            diagramSize.width,
            greaterThan(200),
            reason:
                'Planting spacing diagram width must not collapse at viewport $width',
          );
          expect(
            diagramSize.height,
            greaterThanOrEqualTo(136),
            reason:
                'Planting spacing diagram height must be >= 136px at viewport $width',
          );
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'green_bean renders cleanly in Crop3DThumbnailBadge and FPS-polished Crop3DTurntable across all 4 stages',
      (WidgetTester tester) async {
        const stages = ['seedling', 'vegetative', 'flowering', 'fruiting'];

        // 1. Crop3DThumbnailBadge across all 4 stages
        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: Scaffold(
              body: Row(
                children: [
                  for (final stage in stages)
                    Crop3DThumbnailBadge(
                      cropId: 'green_bean',
                      stageCode: stage,
                      size: 56,
                    ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(Crop3DThumbnailBadge), findsNWidgets(4));
        expect(tester.takeException(), isNull);

        // 2. Crop3DTurntable across all 4 stages + FPS backdrop verification
        int activeStage = 0;
        late StateSetter hostSetState;

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 340,
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      hostSetState = setState;
                      return Crop3DTurntable(
                        cropId: 'green_bean',
                        stageIndex: activeStage,
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final backdrop = tester.widget<LiquidGlassSurface>(
          find.descendant(
            of: find.byType(Crop3DTurntable),
            matching: find.byType(LiquidGlassSurface),
          ),
        );
        expect(backdrop.enableBlur, isFalse);
        expect(backdrop.showBubbles, isFalse);
        expect(backdrop.animate, isFalse);

        for (var stage = 0; stage < 4; stage++) {
          hostSetState(() => activeStage = stage);
          await tester.pump(const Duration(milliseconds: 120));
          await tester.drag(
            find.byType(Crop3DTurntable),
            const Offset(90, 0),
          );
          await tester.pump(const Duration(milliseconds: 90));
          expect(
            tester.takeException(),
            isNull,
            reason: 'green_bean turntable stage $stage should render cleanly',
          );
        }
      },
    );
  });
}
