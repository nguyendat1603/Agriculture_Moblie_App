import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/data/datasources/remote/agro_api_client.dart';
import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:agro_ot_mobile/data/repositories/agri_library_repository.dart';
import 'package:agro_ot_mobile/presentation/screens/tools/news_screen.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeNewsApiClient extends AgroApiClient {
  bool online;
  List<AgriNewsArticle>? nextItems;
  String nextSourceMode;
  String? nextCachedDate;
  int fetchCalls = 0;
  final List<bool> forceRefreshHistory = <bool>[];

  _FakeNewsApiClient({
    this.online = true,
    this.nextItems,
    this.nextSourceMode = 'rss_live',
    this.nextCachedDate = '2026-12-29',
  }) : super(baseUrl: 'http://fake.local');

  @override
  Future<bool> checkHealth() async => online;

  @override
  Future<List<CommunityPostModel>?> fetchCommunityPosts() async => null;

  @override
  Future<
      ({
        List<AgriNewsArticle> items,
        String sourceMode,
        String? cachedDate,
      })?> fetchNewsArticles({bool forceRefresh = false}) async {
    fetchCalls += 1;
    forceRefreshHistory.add(forceRefresh);
    if (!online || nextItems == null) return null;
    return (
      items: nextItems!,
      sourceMode: nextSourceMode,
      cachedDate: nextCachedDate,
    );
  }
}

AgriNewsArticle _liveArticle({
  required String id,
  required String title,
  String category = 'Giá nông sản',
  bool isFeatured = true,
}) {
  return AgriNewsArticle(
    id: id,
    title: title,
    summary: 'Bản tin nông nghiệp cập nhật trực tiếp từ RSS chính thống.',
    content:
        'Bản tin nông nghiệp cập nhật trực tiếp từ RSS chính thống.\n\nThông tin giúp nhà vườn chủ động kế hoạch chăm sóc và tiêu thụ nông sản.',
    category: category,
    source: 'Báo Nông nghiệp Việt Nam',
    publishedAt: '2026-12-29',
    readMinutes: 3,
    localImageAsset: 'assets/images/diseases/blossom_end_rot.jpg',
    tags: const ['RSS', 'Nông sản'],
    isFeatured: isFeatured,
  );
}

Future<void> _waitUntilReady(AgriLibraryController controller) async {
  for (var i = 0; i < 40 && !controller.isReady; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Đợt 3 Part 2 — Live RSS News Offline-First Sync', () {
    test('falls back to 12 JSON preset articles when offline', () async {
      final offlineApi = _FakeNewsApiClient(online: false, nextItems: null);
      final controller = AgriLibraryController(
        repository: AgriLibraryRepository(apiClient: offlineApi),
      );
      addTearDown(controller.dispose);

      await _waitUntilReady(controller);
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(controller.isReady, isTrue);
      expect(controller.isBackendOnline, isFalse);
      expect(controller.newsArticles, hasLength(12));
      expect(controller.newsSourceMode, 'preset_fallback');
      expect(controller.newsCachedDate, isNull);

      // Manual refresh while offline keeps 12 presets cleanly without crashing
      await controller.refreshNews(forceRefresh: true);
      expect(controller.isNewsRefreshing, isFalse);
      expect(controller.newsArticles, hasLength(12));
      expect(controller.newsSourceMode, 'preset_fallback');
    });

    test(
      'syncs live RSS articles online, caches in SharedPreferences, and reloads offline on fresh controller',
      () async {
        final fakeApi = _FakeNewsApiClient(
          online: true,
          nextSourceMode: 'rss_live',
          nextCachedDate: '2026-12-29',
          nextItems: [
            _liveArticle(
              id: 'rss_live_001',
              title: 'Giá cà phê Tây Nguyên tăng vọt phiên đầu tuần',
              category: 'Giá nông sản',
              isFeatured: true,
            ),
            _liveArticle(
              id: 'rss_live_002',
              title: 'Cảnh báo sâu bệnh mốc sương sau mưa lạnh tại Đà Lạt',
              category: 'Cảnh báo dịch hại',
              isFeatured: false,
            ),
          ],
        );

        final controller = AgriLibraryController(
          repository: AgriLibraryRepository(apiClient: fakeApi),
        );
        addTearDown(controller.dispose);

        await _waitUntilReady(controller);
        await Future<void>.delayed(const Duration(milliseconds: 120));

        expect(controller.isBackendOnline, isTrue);
        expect(fakeApi.fetchCalls, greaterThanOrEqualTo(1));
        expect(controller.newsSourceMode, 'rss_live');
        expect(controller.newsCachedDate, '2026-12-29');
        expect(controller.newsArticles.length, 14); // 2 live + 12 presets
        expect(controller.newsArticles.first.id, 'rss_live_001');

        // Verify SharedPreferences cache keys are persisted
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('agro_cached_news_v1'), isNotNull);
        expect(prefs.getString('agro_cached_news_date_v1'), '2026-12-29');

        // Fresh controller started completely offline reloads cached RSS articles immediately
        final offlineReloadApi = _FakeNewsApiClient(
          online: false,
          nextItems: null,
        );
        final reloaded = AgriLibraryController(
          repository: AgriLibraryRepository(apiClient: offlineReloadApi),
        );
        addTearDown(reloaded.dispose);

        await _waitUntilReady(reloaded);
        await Future<void>.delayed(const Duration(milliseconds: 80));

        expect(reloaded.newsSourceMode, 'rss_live');
        expect(reloaded.newsCachedDate, '2026-12-29');
        expect(reloaded.newsArticles.length, 14);
        expect(
          reloaded.newsArticles.any((a) => a.id == 'rss_live_001'),
          isTrue,
        );
        expect(
          reloaded.newsArticles.any((a) => a.id == 'news_01'),
          isTrue,
        );
      },
    );

    testWidgets(
      'NewsScreen AppBar refresh & pull-to-refresh update UI cleanly with zero overflow at 360x780 & 390x844',
      (WidgetTester tester) async {
        // Test narrow viewport 360x780 first
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final fakeApi = _FakeNewsApiClient(
          online: false,
          nextItems: null,
        );
        late AgriLibraryController library;
        await tester.runAsync(() async {
          library = AgriLibraryController(
            repository: AgriLibraryRepository(apiClient: fakeApi),
          );
          await _waitUntilReady(library);
          await Future<void>.delayed(const Duration(milliseconds: 80));
        });
        addTearDown(library.dispose);

        expect(library.isReady, isTrue);
        expect(library.newsArticles, hasLength(12));

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: NewsScreen(library: library),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byKey(const ValueKey<String>('news_source_pill')), findsOneWidget);
        expect(find.text('Bản tin ngoại tuyến'), findsOneWidget);
        expect(find.byType(RefreshIndicator), findsOneWidget);

        // Backend comes online -> tap AppBar refresh button
        fakeApi.online = true;
        fakeApi.nextSourceMode = 'rss_live';
        fakeApi.nextCachedDate = '2026-12-29';
        fakeApi.nextItems = [
          _liveArticle(
            id: 'rss_btn_01',
            title: 'Tin RSS nóng: Xuất khẩu sầu riêng đạt kỷ lục mới',
            category: 'Giá nông sản',
            isFeatured: true,
          ),
        ];

        await tester.tap(find.byKey(const ValueKey<String>('news_refresh_button')));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(fakeApi.forceRefreshHistory, contains(true));
        expect(find.text('RSS hôm nay'), findsOneWidget);
        expect(
          find.text('Tin RSS nóng: Xuất khẩu sầu riêng đạt kỷ lục mới'),
          findsOneWidget,
        );

        // Resize to 390x844 and trigger pull-to-refresh for a newer headline
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpAndSettle();

        fakeApi.nextItems = [
          _liveArticle(
            id: 'rss_pull_02',
            title: 'Tin RSS kéo làm mới: Kỹ thuật tưới nhỏ giọt vụ Đông Xuân',
            category: 'Kỹ thuật mới',
            isFeatured: true,
          ),
        ];

        await tester.drag(find.byType(ListView).first, const Offset(0, 320));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.text('Tin RSS kéo làm mới: Kỹ thuật tưới nhỏ giọt vụ Đông Xuân'),
          findsOneWidget,
        );
        expect(find.text('RSS hôm nay'), findsOneWidget);
      },
    );
  });
}
