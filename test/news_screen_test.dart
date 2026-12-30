import 'dart:async';

import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/presentation/screens/tools/news_screen.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<AgriLibraryController> createReadyLibrary(WidgetTester tester) async {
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
    expect(controller.newsArticles.length, 12);
    addTearDown(controller.dispose);
    return controller;
  }

  group('NewsScreen & NewsDetailScreen widget tests', () {
    testWidgets(
      'loads 12 curated articles with featured hero card and editorial list',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final library = await createReadyLibrary(tester);
        final featuredHero =
            library.newsArticles.firstWhere((a) => a.isFeatured);
        final secondArticle =
            library.newsArticles.firstWhere((a) => a.id != featuredHero.id);

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: NewsScreen(library: library),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Tin tức nông vụ'), findsOneWidget);
        expect(find.text(featuredHero.title), findsOneWidget);
        expect(find.text('Mới cập nhật'), findsOneWidget);
        expect(find.text(secondArticle.title), findsOneWidget);

        // Scroll to bottom to verify last curated article renders in the list
        final lastArticle = library.newsArticles.last;
        await tester.scrollUntilVisible(
          find.text(lastArticle.title),
          320,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text(lastArticle.title), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'filters articles across all 4 category chips and returns to Tất cả',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final library = await createReadyLibrary(tester);

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: NewsScreen(library: library),
          ),
        );
        await tester.pumpAndSettle();

        final categoryListView = find.byWidgetPredicate(
          (w) => w is ListView && w.scrollDirection == Axis.horizontal,
        );
        final categoryScrollable = find.descendant(
          of: categoryListView,
          matching: find.byType(Scrollable),
        );

        const categories = [
          'Giá nông sản',
          'Kỹ thuật mới',
          'Cảnh báo dịch hại',
          'Thời tiết mùa vụ',
        ];

        for (final category in categories) {
          final chipFinder = find.descendant(
            of: categoryScrollable,
            matching: find.text(category),
          );
          await tester.scrollUntilVisible(
            chipFinder,
            120,
            scrollable: categoryScrollable,
          );
          await tester.pumpAndSettle();
          await tester.tap(chipFinder);
          await tester.pumpAndSettle();

          final expectedForCategory = library.newsArticles
              .where((a) => a.category == category)
              .toList();
          expect(expectedForCategory, isNotEmpty);

          final expectedHero = expectedForCategory.firstWhere(
            (a) => a.isFeatured,
            orElse: () => expectedForCategory.first,
          );
          expect(find.text(expectedHero.title), findsOneWidget);

          // An article from a different category must not be shown
          final otherArticle = library.newsArticles.firstWhere(
            (a) => a.category != category,
          );
          expect(find.text(otherArticle.title), findsNothing);
        }

        // Switch back to "Tất cả"
        final allChip = find.descendant(
          of: categoryScrollable,
          matching: find.text('Tất cả'),
        );
        await tester.scrollUntilVisible(
          allChip,
          -150,
          scrollable: categoryScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(allChip);
        await tester.pumpAndSettle();
        expect(find.text(library.newsArticles.first.title), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'supports accent-insensitive Vietnamese search (moc suong, ca chua) and empty search state reset',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final library = await createReadyLibrary(tester);

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: NewsScreen(library: library),
          ),
        );
        await tester.pumpAndSettle();

        final searchField = find.byType(TextField);

        // Search "moc suong" without accents
        await tester.enterText(searchField, 'moc suong');
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Cảnh báo bệnh mốc sương hại cà chua'),
          findsOneWidget,
        );

        // Search "ca chua" without accents
        await tester.enterText(searchField, 'ca chua');
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Giá cà chua Đà Lạt tăng nhẹ'),
          findsOneWidget,
        );

        // Unmatched query displays empty state with reset CTA
        await tester.enterText(searchField, 'khongcochudekhop999');
        await tester.pumpAndSettle();
        expect(find.text('Không tìm thấy bài viết phù hợp'), findsOneWidget);
        expect(find.text('Xem tất cả tin tức'), findsOneWidget);

        // Tap reset CTA restores full feed
        await tester.tap(find.text('Xem tất cả tin tức'));
        await tester.pumpAndSettle();
        expect(find.text('Không tìm thấy bài viết phù hợp'), findsNothing);
        expect(find.text(library.newsArticles.first.title), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'toggles bookmarks, filters via Đã lưu tab, and navigates to NewsDetailScreen and back',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final library = await createReadyLibrary(tester);
        final heroArticle =
            library.newsArticles.firstWhere((a) => a.isFeatured);

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: NewsScreen(library: library),
          ),
        );
        await tester.pumpAndSettle();

        // Before bookmarking, "Đã lưu" tab shows saved-empty state
        await tester.tap(find.text('Đã lưu'));
        await tester.pumpAndSettle();
        expect(find.text('Chưa có bài viết đã lưu'), findsOneWidget);

        // Return to "Tất cả" and bookmark hero article
        await tester.tap(find.text('Tất cả'));
        await tester.pumpAndSettle();

        expect(library.isNewsBookmarked(heroArticle.id), isFalse);
        await tester.tap(find.byTooltip('Lưu bài viết').first);
        await tester.pumpAndSettle();
        expect(library.isNewsBookmarked(heroArticle.id), isTrue);

        // Switch to "Đã lưu" -> displays bookmarked hero article
        await tester.tap(find.text('Đã lưu'));
        await tester.pumpAndSettle();
        expect(find.text('Chưa có bài viết đã lưu'), findsNothing);
        expect(find.text(heroArticle.title), findsOneWidget);

        // Tap article card to navigate to NewsDetailScreen
        await tester.tap(find.text(heroArticle.title));
        await tester.pumpAndSettle();

        expect(find.byType(NewsDetailScreen), findsOneWidget);
        expect(find.text('Chi tiết tin tức'), findsOneWidget);
        expect(find.text(heroArticle.title), findsOneWidget);
        expect(find.text(heroArticle.source), findsOneWidget);
        expect(find.text(heroArticle.summary), findsOneWidget);
        expect(find.text('#${heroArticle.tags.first}'), findsOneWidget);

        // Unbookmark inside NewsDetailScreen
        await tester.tap(find.byTooltip('Bỏ lưu'));
        await tester.pumpAndSettle();
        expect(library.isNewsBookmarked(heroArticle.id), isFalse);

        // Navigate back to NewsScreen -> "Đã lưu" is now empty again
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(NewsDetailScreen), findsNothing);
        expect(find.text('Chưa có bài viết đã lưu'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders NewsScreen and NewsDetailScreen cleanly with zero overflow at 360x780 and 390x844',
      (tester) async {
        for (final viewport in const [Size(360, 780), Size(390, 844)]) {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final library = await createReadyLibrary(tester);
          final heroArticle =
              library.newsArticles.firstWhere((a) => a.isFeatured);

          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey<Size>(viewport),
              theme: PlantixTheme.lightTheme(),
              home: NewsScreen(library: library),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'NewsScreen overflow at $viewport',
          );

          // Open NewsDetailScreen and scroll to tags at this viewport
          await tester.tap(find.text(heroArticle.title));
          await tester.pumpAndSettle();
          expect(find.byType(NewsDetailScreen), findsOneWidget);

          await tester.scrollUntilVisible(
            find.text('#${heroArticle.tags.first}'),
            240,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'NewsDetailScreen overflow at $viewport',
          );
        }
      },
    );
  });
}
