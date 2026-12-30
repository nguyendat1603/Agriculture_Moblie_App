import 'dart:async';
import 'dart:io';

import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/presentation/screens/tabs/farm_management_tab.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_nutrition_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_plot_controller.dart';
import 'package:agro_ot_mobile/presentation/widgets/tactile_3d/tactile_3d.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 1x1 transparent PNG for offline satellite tile rendering in widget tests
final List<int> _kPng1x1 = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
];

class _OfflineTileHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _FakeHttpClient();
}

class _FakeHttpClient implements HttpClient {
  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _FakeHttpClientRequest();

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _FakeHttpClientRequest();

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpClientRequest implements HttpClientRequest {
  @override
  final HttpHeaders headers = _FakeHttpHeaders();

  @override
  Future<HttpClientResponse> close() async => _FakeHttpClientResponse();

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpHeaders implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  @override
  int get statusCode => 200;

  @override
  int get contentLength => _kPng1x1.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.value(_kPng1x1).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Precision AgriTech (Phương án A) — Crisp Geometry & Digital Twin', () {
    test('PlantixTheme enforces crisp architectural radii tokens', () {
      expect(PlantixTheme.radiusCard, 12.0);
      expect(PlantixTheme.radiusControl, 8.0);
      expect(PlantixTheme.radiusBadge, 6.0);
      expect(PlantixTheme.sharpenCardRadius(24.0), 12.0);
      expect(PlantixTheme.sharpenControlRadius(999.0), 8.0);
    });

    testWidgets(
      'Clay3DIcon renders crisp technical vector icon instead of toy PNGs',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: const Scaffold(
              body: Row(
                children: [
                  Clay3DIcon('fertilizer_npk_3d.png', size: 44),
                  Clay3DIcon('economics_3d.png', size: 44),
                  Clay3DIcon('leaf_scan_3d.png', size: 44),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(Image), findsNothing);
        expect(find.byIcon(Icons.science_outlined), findsOneWidget);
        expect(find.byIcon(Icons.analytics_outlined), findsOneWidget);
        expect(find.byIcon(Icons.document_scanner_outlined), findsOneWidget);
      },
    );

    testWidgets(
      'FarmManagementTab toggles between Digital Twin 2.5D and Satellite Map cleanly at 360x780 & 390x844',
      (WidgetTester tester) async {
        await HttpOverrides.runZoned(
          () async {
            for (final viewport in const [Size(360, 780), Size(390, 844)]) {
              tester.view.physicalSize = viewport;
              tester.view.devicePixelRatio = 1.0;

              final farm = FarmPlotController(autoFetchWeather: false);
              final library = AgriLibraryController();
              final nutrition = FarmNutritionController();
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 90)),
              );

              await tester.pumpWidget(
                MaterialApp(
                  theme: PlantixTheme.lightTheme(),
                  home: FarmManagementTab(
                    farmController: farm,
                    library: library,
                    nutritionController: nutrition,
                    onOpenAiTab: () {},
                    onOpenLibraryTab: () {},
                  ),
                ),
              );
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 250));

              // Default mode: Digital Twin 2.5D
              expect(find.byType(IsometricFarmStage3D), findsOneWidget);
              expect(find.byType(FlutterMap), findsNothing);
              expect(
                find.byKey(const ValueKey<String>('farm_stage_mode_25d')),
                findsOneWidget,
              );
              expect(
                find.byKey(const ValueKey<String>('farm_stage_mode_satellite')),
                findsOneWidget,
              );

              // Switch to Satellite Field Map preview
              await tester.tap(
                find.byKey(const ValueKey<String>('farm_stage_mode_satellite')),
              );
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 200));

              expect(find.byType(FlutterMap), findsOneWidget);
              expect(find.byType(IsometricFarmStage3D), findsNothing);
              expect(find.text('Đo lại GPS'), findsOneWidget);

              // Switch back to Digital Twin 2.5D
              await tester.tap(
                find.byKey(const ValueKey<String>('farm_stage_mode_25d')),
              );
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 200));

              expect(find.byType(IsometricFarmStage3D), findsOneWidget);
              expect(find.byType(FlutterMap), findsNothing);
              expect(tester.takeException(), isNull);

              farm.dispose();
              library.dispose();
              nutrition.dispose();
            }
          },
          createHttpClient: (_) => _OfflineTileHttpOverrides().createHttpClient(null),
        );

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );
  });
}
