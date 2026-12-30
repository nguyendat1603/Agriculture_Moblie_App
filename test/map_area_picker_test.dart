import 'dart:async';
import 'dart:io';

import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/data/models/farm_plot_models.dart';
import 'package:agro_ot_mobile/presentation/screens/tools/map_area_picker_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

// Canonical 1x1 transparent RGBA PNG so flutter_map TileLayer decodes cleanly offline.
const List<int> _kTransparentPng = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
];

class _OfflineMapTileHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      _FakeTileHttpClient();
}

class _FakeTileHttpClient implements HttpClient {
  @override
  bool autoUncompress = true;

  @override
  Duration? connectionTimeout;

  @override
  Duration idleTimeout = const Duration(seconds: 15);

  @override
  int? maxConnectionsPerHost;

  @override
  String? userAgent;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _FakeHttpClientRequest(url);

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientRequest implements HttpClientRequest {
  final Uri _uri;
  final HttpHeaders _headers = _FakeHttpHeaders();

  _FakeHttpClientRequest(this._uri);

  @override
  HttpHeaders get headers => _headers;

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  bool persistentConnection = true;

  @override
  int contentLength = -1;

  @override
  Future<dynamic> addStream(Stream<List<int>> stream) => stream.drain<void>();

  @override
  Future<HttpClientResponse> close() async {
    final isTileHost = _uri.host.contains('arcgisonline.com') ||
        _uri.host.contains('openstreetmap.org');
    return _FakeHttpClientResponse(
      statusCode: isTileHost ? 200 : 404,
      body: isTileHost ? _kTransparentPng : const <int>[],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _body;
  final HttpHeaders _headers = _FakeHttpHeaders();

  _FakeHttpClientResponse({required this.statusCode, required List<int> body})
      : _body = body;

  @override
  int get contentLength => _body.length;

  @override
  HttpHeaders get headers => _headers;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => statusCode == 200 ? 'OK' : 'Not Found';

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable(<List<int>>[_body]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpHeaders implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void removeAll(String name) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  List<String>? operator [](String name) => null;

  @override
  String? value(String name) => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  HttpOverrides? previousOverrides;
  setUpAll(() {
    previousOverrides = HttpOverrides.current;
    HttpOverrides.global = _OfflineMapTileHttpOverrides();
  });

  tearDownAll(() {
    HttpOverrides.global = previousOverrides;
  });

  const sampleDalatPolygon = <LatLngPoint>[
    LatLngPoint(11.95620, 108.44210),
    LatLngPoint(11.95620, 108.44236),
    LatLngPoint(11.95605, 108.44236),
    LatLngPoint(11.95605, 108.44210),
  ];

  Future<void> pumpMapPicker(
    WidgetTester tester, {
    List<LatLngPoint> initialPolygon = const [],
    double? initialLat,
    double? initialLng,
    String? initialLocationLabel,
    Size viewport = const Size(390, 844),
  }) async {
    tester.view.physicalSize = viewport;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: PlantixTheme.lightTheme(),
        home: MapAreaPickerScreen(
          initialPolygon: initialPolygon,
          initialLat: initialLat,
          initialLng: initialLng,
          initialLocationLabel: initialLocationLabel,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
  }

  group('MapAreaPickerScreen widget & interaction tests', () {
    testWidgets(
      'displays initial polygon area (m², ha, Mẫu BB/NB), vertex count, and coordinates',
      (tester) async {
        final expectedArea = computeGeodesicAreaM2(sampleDalatPolygon);
        final expectedHa = expectedArea / 10000.0;
        final expectedMauBb = expectedArea / 3600.0;
        final expectedMauNb = expectedArea / 10000.0;
        final centroid = computePolygonCentroid(sampleDalatPolygon);

        await pumpMapPicker(
          tester,
          initialPolygon: sampleDalatPolygon,
          initialLocationLabel: 'Phường 8, Đà Lạt, Lâm Đồng',
        );

        expect(find.text('Đo bản đồ'), findsOneWidget);
        expect(find.text('4 điểm · Chạm để mở rộng'), findsOneWidget);
        expect(find.text('${expectedArea.toStringAsFixed(0)} m²'), findsOneWidget);
        expect(find.text('${expectedHa.toStringAsFixed(3)} ha'), findsOneWidget);
        expect(
          find.text(
            '${expectedMauBb.toStringAsFixed(2)} / ${expectedMauNb.toStringAsFixed(2)}',
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            '${centroid.$1.toStringAsFixed(5)}, ${centroid.$2.toStringAsFixed(5)} · Phường 8, Đà Lạt, Lâm Đồng',
          ),
          findsOneWidget,
        );
        expect(find.byType(PolygonLayer), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'switches region presets (Đà Lạt / Đồng Nai / Cần Thơ / Hà Nội) and updates location label',
      (tester) async {
        await pumpMapPicker(tester);

        expect(find.textContaining('Đà Lạt, Lâm Đồng'), findsOneWidget);

        await tester.tap(find.text('Đồng Nai'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.textContaining('Long Khánh, Đồng Nai'), findsOneWidget);

        await tester.tap(find.text('Cần Thơ'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.textContaining('Phong Điền, Cần Thơ'), findsOneWidget);

        await tester.ensureVisible(find.text('Hà Nội'));
        await tester.tap(find.text('Hà Nội'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.textContaining('Đông Anh, Hà Nội'), findsOneWidget);

        await tester.ensureVisible(find.text('Đà Lạt'));
        await tester.tap(find.text('Đà Lạt'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.textContaining('Đà Lạt, Lâm Đồng'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'undoes last vertex and clears all polygon vertices cleanly',
      (tester) async {
        await pumpMapPicker(
          tester,
          initialPolygon: sampleDalatPolygon,
          initialLocationLabel: 'Đà Lạt, Lâm Đồng',
        );

        expect(find.text('4 điểm · Chạm để mở rộng'), findsOneWidget);
        expect(find.byType(PolygonLayer), findsOneWidget);

        // Undo 4 -> 3 vertices (still valid polygon)
        await tester.tap(find.byTooltip('Hoàn tác điểm cuối'));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('3 điểm · Chạm để mở rộng'), findsOneWidget);
        expect(find.byType(PolygonLayer), findsOneWidget);

        // Undo 3 -> 2 vertices (polygon removed, area drops to 0 m²)
        await tester.tap(find.byTooltip('Hoàn tác điểm cuối'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Chấm góc ruộng (2/3)'), findsOneWidget);
        expect(find.text('0 m²'), findsOneWidget);
        expect(find.byType(PolygonLayer), findsNothing);

        // Clear remaining vertices -> 0/3
        await tester.tap(find.byTooltip('Xóa tất cả điểm'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Chấm góc ruộng (0/3)'), findsOneWidget);
        expect(find.text('0 m²'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'searches offline Vietnamese directory (Đơn Dương, Bảo Lộc, accent-insensitive) and selects a place',
      (tester) async {
        await pumpMapPicker(tester);

        final searchField = find.byType(TextField);
        expect(searchField, findsOneWidget);

        // Accent-insensitive search for "don duong" -> matches Đơn Dương
        await tester.enterText(searchField, 'don duong');
        await tester.pump();
        expect(find.text('Đơn Dương'), findsOneWidget);
        expect(find.text('Huyện Đơn Dương, Lâm Đồng'), findsOneWidget);
        expect(find.text('Bản đồ VN'), findsWidgets);

        // Select Đơn Dương from offline directory dropdown
        await tester.tap(find.text('Đơn Dương'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.textContaining('Huyện Đơn Dương, Lâm Đồng'), findsOneWidget);
        // Focus pin renders label on map
        expect(find.byIcon(Icons.location_on_rounded), findsOneWidget);

        // Clear search
        await tester.tap(find.byTooltip('Xóa tìm kiếm'));
        await tester.pump(const Duration(milliseconds: 100));

        // Search with accents for "Bảo Lộc"
        await tester.enterText(searchField, 'Bảo Lộc');
        await tester.pump();
        expect(find.text('Bảo Lộc'), findsWidgets);
        expect(find.text('Thành phố Bảo Lộc, Lâm Đồng'), findsOneWidget);

        await tester.tap(find.text('Thành phố Bảo Lộc, Lâm Đồng'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          find.textContaining('Thành phố Bảo Lộc, Lâm Đồng'),
          findsOneWidget,
        );

        // Unmatched query shows empty state after debounce finishes
        await tester.enterText(searchField, 'zzzzkhongtontai999');
        await tester.pump(const Duration(milliseconds: 450));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Không tìm thấy địa điểm khớp.'), findsOneWidget);

        // Clear search so no pending debounce timers remain
        await tester.tap(find.byTooltip('Xóa tìm kiếm'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'toggles map tile layer between Vệ tinh (ArcGIS) and Đường phố (OpenStreetMap)',
      (tester) async {
        await pumpMapPicker(tester);

        expect(find.text('Vệ tinh'), findsOneWidget);
        var tileLayer = tester.widget<TileLayer>(find.byType(TileLayer));
        expect(tileLayer.urlTemplate, contains('arcgisonline.com'));

        await tester.tap(find.text('Vệ tinh'));
        await tester.pump(const Duration(milliseconds: 200));

        expect(find.text('Đường phố'), findsOneWidget);
        tileLayer = tester.widget<TileLayer>(find.byType(TileLayer));
        expect(tileLayer.urlTemplate, contains('openstreetmap.org'));

        // Toggle back to Vệ tinh
        await tester.tap(find.text('Đường phố'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Vệ tinh'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'confirming selection pops with valid MapAreaPickerResult (polygon, areaM2, lat/lng, locationLabel)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        MapAreaPickerResult? returnedResult;

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      returnedResult =
                          await Navigator.of(context).push<MapAreaPickerResult>(
                        MaterialPageRoute(
                          builder: (_) => const MapAreaPickerScreen(
                            initialPolygon: sampleDalatPolygon,
                            initialLocationLabel: 'Đà Lạt, Lâm Đồng',
                          ),
                        ),
                      );
                    },
                    child: const Text('Mở bản đồ'),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Mở bản đồ'));
        await tester.pumpAndSettle();

        // Pick an explicit offline place so confirmation resolves immediately offline
        await tester.enterText(find.byType(TextField), 'don duong');
        await tester.pump();
        await tester.tap(find.text('Đơn Dương'));
        await tester.pump(const Duration(milliseconds: 200));

        // Tap confirm CTA
        await tester.tap(find.text('Xác nhận diện tích'));
        await tester.pumpAndSettle();

        expect(returnedResult, isNotNull);
        final res = returnedResult!;
        expect(res.polygon.length, sampleDalatPolygon.length);
        expect(
          res.areaM2,
          closeTo(computeGeodesicAreaM2(sampleDalatPolygon), 1e-6),
        );
        final expectedCentroid = computePolygonCentroid(sampleDalatPolygon);
        expect(res.lat, closeTo(expectedCentroid.$1, 1e-6));
        expect(res.lng, closeTo(expectedCentroid.$2, 1e-6));
        expect(res.locationLabel, 'Huyện Đơn Dương, Lâm Đồng');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders cleanly with zero layout overflow at 360x780 and 390x844 viewports',
      (tester) async {
        for (final viewport in const [Size(360, 780), Size(390, 844)]) {
          await pumpMapPicker(
            tester,
            viewport: viewport,
            initialPolygon: sampleDalatPolygon,
            initialLocationLabel: 'Phường 8, Đà Lạt, Lâm Đồng',
          );

          expect(find.text('Đo bản đồ'), findsOneWidget);
          expect(find.text('Xác nhận diện tích'), findsOneWidget);

          // Open search dropdown at this viewport to check overlay fit
          await tester.enterText(find.byType(TextField), 'bao loc');
          await tester.pump();
          expect(find.text('Thành phố Bảo Lộc, Lâm Đồng'), findsOneWidget);

          await tester.tap(find.byTooltip('Xóa tìm kiếm'));
          await tester.pump(const Duration(milliseconds: 100));

          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow or layout error at viewport $viewport',
          );
        }
      },
    );
  });
}
