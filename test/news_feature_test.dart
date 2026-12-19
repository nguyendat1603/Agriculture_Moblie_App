import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agro_ot_mobile/data/repositories/agri_library_repository.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AgriNews feature data & state', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('loads 12 articles from assets/presets/news_library.json with valid assets',
        () async {
      const repo = AgriLibraryRepository();
      final articles = await repo.loadNewsArticles();

      expect(articles.length, 12);

      const expectedCategories = {
        'Giá nông sản',
        'Kỹ thuật mới',
        'Cảnh báo dịch hại',
        'Thời tiết mùa vụ',
      };
      final categories = articles.map((a) => a.category).toSet();
      expect(categories, expectedCategories);

      final featuredCount = articles.where((a) => a.isFeatured).length;
      expect(featuredCount, 2);

      for (final article in articles) {
        expect(article.id, isNotEmpty);
        expect(article.title, isNotEmpty);
        expect(article.summary, isNotEmpty);
        expect(article.content, isNotEmpty);
        expect(article.source, isNotEmpty);
        expect(article.publishedAt, isNotEmpty);
        expect(article.readMinutes, greaterThan(0));
        expect(article.tags, isNotEmpty);
        expect(article.localImageAsset, startsWith('assets/images/diseases/'));
        expect(
          File(article.localImageAsset).existsSync(),
          isTrue,
          reason: 'Missing asset file: ${article.localImageAsset}',
        );
      }
    });

    test('toggleNewsBookmark persists to SharedPreferences', () async {
      final controller = AgriLibraryController();
      // Wait for async _initialize() to finish loading local library & news
      for (var i = 0; i < 40 && !controller.isReady; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }

      expect(controller.isReady, isTrue);
      expect(controller.newsArticles.length, 12);
      expect(controller.bookmarkedNewsIds, isEmpty);

      final firstId = controller.newsArticles.first.id;
      expect(controller.isNewsBookmarked(firstId), isFalse);

      await controller.toggleNewsBookmark(firstId);
      expect(controller.isNewsBookmarked(firstId), isTrue);
      expect(controller.bookmarkedNewsIds, contains(firstId));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('agro_bookmarked_news_v1'), contains(firstId));

      // Verify repository reloads persisted bookmark
      const repo = AgriLibraryRepository();
      final reloaded = await repo.loadBookmarkedNewsIds();
      expect(reloaded, contains(firstId));

      // Toggle off and verify removal persists
      await controller.toggleNewsBookmark(firstId);
      expect(controller.isNewsBookmarked(firstId), isFalse);
      expect(await repo.loadBookmarkedNewsIds(), isNot(contains(firstId)));
    });
  });
}
