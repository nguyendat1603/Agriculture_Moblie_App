import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/presentation/screens/tabs/farm_management_tab.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_nutrition_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_plot_controller.dart';
import 'package:agro_ot_mobile/presentation/widgets/mam_xanh_logo.dart';
import 'package:agro_ot_mobile/presentation/widgets/phone_frame_wrapper.dart';
import 'package:agro_ot_mobile/presentation/widgets/scientific_source_badge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<({int width, int height, ByteData rgba})> _decodePngRgba(
  String path,
) async {
  final bytes = await File(path).readAsBytes();
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  final image = frame.image;
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  return (width: image.width, height: image.height, rgba: data!);
}

({int r, int g, int b, int a}) _pixelAt(
  ({int width, int height, ByteData rgba}) img,
  int x,
  int y,
) {
  final offset = (y * img.width + x) * 4;
  return (
    r: img.rgba.getUint8(offset),
    g: img.rgba.getUint8(offset + 1),
    b: img.rgba.getUint8(offset + 2),
    a: img.rgba.getUint8(offset + 3),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AgriLib Brand Logo & App Metadata', () {
    testWidgets(
      'assets/icons/mam_xanh_logo.png has pure white corners and botanical green sprout + pandan droplet center',
      (WidgetTester tester) async {
        late ({int width, int height, ByteData rgba}) logo;
        late ({int width, int height, ByteData rgba}) maskable192;
        late ({int width, int height, ByteData rgba}) androidXxxhdpi;

        await tester.runAsync(() async {
          logo = await _decodePngRgba('assets/icons/mam_xanh_logo.png');
          maskable192 = await _decodePngRgba('web/icons/Icon-maskable-192.png');
          androidXxxhdpi = await _decodePngRgba(
            'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png',
          );
        });

        expect(logo.width, 512);
        expect(logo.height, 512);

        for (final corner in const [
          (0, 0),
          (511, 0),
          (0, 511),
          (511, 511),
        ]) {
          final px = _pixelAt(logo, corner.$1, corner.$2);
          expect(px.r, greaterThanOrEqualTo(245));
          expect(px.g, greaterThanOrEqualTo(245));
          expect(px.b, greaterThanOrEqualTo(245));
          expect(px.a, 255);
        }

        // Sprout stem center (256, 256) is deep botanical green
        final stemCenter = _pixelAt(logo, 256, 256);
        expect(stemCenter.a, 255);
        expect(stemCenter.g, greaterThan(stemCenter.r));
        expect(stemCenter.g, greaterThan(stemCenter.b));
        expect(stemCenter.r, lessThan(100));

        // Droplet interior (256, 350) is Pandan Green
        final dropletCenter = _pixelAt(logo, 256, 350);
        expect(dropletCenter.a, 255);
        expect(dropletCenter.g, greaterThan(dropletCenter.r));
        expect(dropletCenter.g, greaterThan(dropletCenter.b));
        expect(dropletCenter.g, greaterThanOrEqualTo(115));

        expect(maskable192.width, 192);
        expect(maskable192.height, 192);
        final maskCorner = _pixelAt(maskable192, 0, 0);
        expect(maskCorner.r, greaterThanOrEqualTo(245));
        expect(maskCorner.g, greaterThanOrEqualTo(245));
        expect(maskCorner.b, greaterThanOrEqualTo(245));

        expect(androidXxxhdpi.width, 192);
        expect(androidXxxhdpi.height, 192);
      },
    );

    test('AndroidManifest, web/manifest.json, web/index.html & lib/main.dart use AgriLib branding', () {
      final manifestXml =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifestXml, contains('android:label="AgriLib"'));
      expect(manifestXml, isNot(contains('Mầm Xanh')));

      final webManifest = jsonDecode(
        File('web/manifest.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(webManifest['short_name'], 'AgriLib');
      expect((webManifest['name'] as String), startsWith('AgriLib'));

      final webIndex = File('web/index.html').readAsStringSync();
      expect(webIndex, contains('<title>AgriLib'));
      expect(webIndex, contains('content="AgriLib"'));

      final mainDart = File('lib/main.dart').readAsStringSync();
      expect(mainDart, contains("title: 'AgriLib"));
    });
  });

  group('5-Tier Botanical Greens & ScientificSourceBadge', () {
    test('PlantixTheme exposes all 5 botanical green tiers and Pandan Green tube gradient', () {
      // Tier 1: Forest Dark
      expect(PlantixTheme.primary, const Color(0xFF164A2E));
      expect(PlantixTheme.primaryDark, const Color(0xFF0E331F));
      expect(PlantixTheme.primaryLip, const Color(0xFF0E331F));

      // Tier 2: Canopy Deep
      expect(PlantixTheme.canopyGreen, const Color(0xFF1F6A40));
      expect(PlantixTheme.canopyTint, const Color(0xFFE8F4EC));
      expect(PlantixTheme.canopyBorder, const Color(0xFFBDD8C7));

      // Tier 3: Pandan Green (xanh lá dứa)
      expect(PlantixTheme.pandanGreen, const Color(0xFF2EA854));
      expect(PlantixTheme.pandanLight, const Color(0xFF69CE7E));
      expect(PlantixTheme.pandanDeep, const Color(0xFF1B7A3B));
      expect(PlantixTheme.pandanTint, const Color(0xFFE7F7EC));
      expect(PlantixTheme.pandanBorder, const Color(0xFFA7DFB8));
      expect(PlantixTheme.pandanInk, const Color(0xFF125429));
      expect(PlantixTheme.liquidPandanTubeGradient.colors.length, 3);

      // Tier 4: Chlorophyll
      expect(PlantixTheme.chlorophyllGreen, const Color(0xFF4F9D3A));
      expect(PlantixTheme.chlorophyllTint, const Color(0xFFEFF8EA));
      expect(PlantixTheme.chlorophyllBorder, const Color(0xFFC2E1B4));

      // Tier 5: Moss / Agronomy Earth
      expect(PlantixTheme.mossGreen, const Color(0xFF4E6235));
      expect(PlantixTheme.mossTint, const Color(0xFFF2F5EB));
      expect(PlantixTheme.sageBg, const Color(0xFFEBF4EE));

      // Crisp architectural radii preserved
      expect(PlantixTheme.radiusCard, 12.0);
      expect(PlantixTheme.radiusControl, 8.0);
      expect(PlantixTheme.radiusBadge, 6.0);
    });

    testWidgets(
      'ScientificSourceBadge & AgriLibLogo render crisp badges without overflow',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: const Scaffold(
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AgriLibLogo(size: 32, borderRadius: PlantixTheme.radiusControl),
                  SizedBox(height: 8),
                  ScientificSourceBadge(
                    source: 'FAO EcoCrop · Optimal Transport',
                  ),
                  SizedBox(height: 8),
                  ColoredBox(
                    color: PlantixTheme.primary,
                    child: Padding(
                      padding: EdgeInsets.all(8),
                      child: ScientificSourceBadge(
                        source: 'Open-Meteo Live',
                        onDarkSurface: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(MamXanhLogo), findsOneWidget);
        expect(find.text('FAO EcoCrop · Optimal Transport'), findsOneWidget);
        expect(find.text('Open-Meteo Live'), findsOneWidget);
        expect(find.byIcon(Icons.verified_outlined), findsNWidgets(2));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'FarmManagementTab and PhoneFrameWrapper display AgriLib & ScientificSourceBadge cleanly',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final farmController = FarmPlotController(autoFetchWeather: false);
        final library = AgriLibraryController();
        final nutritionController = FarmNutritionController();
        addTearDown(farmController.dispose);
        addTearDown(library.dispose);
        addTearDown(nutritionController.dispose);

        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 90)),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: FarmManagementTab(
              farmController: farmController,
              library: library,
              nutritionController: nutritionController,
              onOpenAiTab: () {},
              onOpenLibraryTab: () {},
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.text('AgriLib'), findsOneWidget);
        expect(find.text('Mầm Xanh'), findsNothing);
        expect(find.byType(ScientificSourceBadge), findsWidgets);
        expect(tester.takeException(), isNull);

        // Verify desktop preview frame title
        tester.view.physicalSize = const Size(1200, 800);
        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: PhoneFrameWrapper(
              controller: nutritionController,
              child: const SizedBox.shrink(),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('AgriLib · Xem trước di động'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
