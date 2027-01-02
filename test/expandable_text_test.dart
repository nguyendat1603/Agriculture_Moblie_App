import 'dart:async';

import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/data/datasources/remote/agro_api_client.dart';
import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:agro_ot_mobile/data/repositories/agri_library_repository.dart';
import 'package:agro_ot_mobile/presentation/screens/tabs/ai_agent_tab.dart';
import 'package:agro_ot_mobile/presentation/screens/tabs/library_tab.dart';
import 'package:agro_ot_mobile/presentation/screens/tools/news_screen.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_plot_controller.dart';
import 'package:agro_ot_mobile/presentation/widgets/expandable_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _OfflineLibraryApiClient extends AgroApiClient {
  const _OfflineLibraryApiClient() : super(baseUrl: '');

  @override
  Future<bool> checkHealth() async => false;

  @override
  Future<List<CommunityPostModel>?> fetchCommunityPosts() async => const [];
}

Future<AgriLibraryController> _createReadyLibrary(WidgetTester tester) async {
  final controller = await tester.runAsync(() async {
    final c = AgriLibraryController(
      repository: const AgriLibraryRepository(
        apiClient: _OfflineLibraryApiClient(),
      ),
    );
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
  addTearDown(controller.dispose);
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('PressToExpandText — Unit & Interaction Contracts', () {
    testWidgets(
      '1. Long text in 180px width renders with zero overflow, longPress opens full_text_preview_sheet with SelectableText, copy works, and close btn dismisses',
      (WidgetTester tester) async {
        const longText =
            'Bệnh mốc sương trên cây cà chua (Phytophthora infestans) gây vết úng nước màu nâu xám lan rất nhanh khi ẩm độ cao ban đêm.';
        String? copiedClipboardText;

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
          SystemChannels.platform,
          (MethodCall call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<dynamic, dynamic>;
              copiedClipboardText = args['text'] as String?;
            }
            return null;
          },
        );
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: const Scaffold(
              body: Center(
                child: SizedBox(
                  width: 180,
                  child: PressToExpandText(
                    longText,
                    maxLines: 1,
                    sheetTitle: 'Triệu chứng đầy đủ',
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text(longText), findsOneWidget);
        expect(find.byType(Opacity), findsNothing);
        expect(find.byType(IntrinsicHeight), findsNothing);

        // Long-press opens full-text modal sheet
        await tester.longPress(find.text(longText));
        await tester.pumpAndSettle();

        final sheetFinder = find.byKey(const Key('full_text_preview_sheet'));
        expect(sheetFinder, findsOneWidget);
        expect(find.text('Triệu chứng đầy đủ'), findsOneWidget);

        final selectable = tester.widget<SelectableText>(
          find.descendant(
            of: sheetFinder,
            matching: find.byType(SelectableText),
          ),
        );
        expect(selectable.data, longText);
        expect(
          find.descendant(of: sheetFinder, matching: find.byType(Opacity)),
          findsNothing,
        );
        expect(
          find.descendant(
            of: sheetFinder,
            matching: find.byType(IntrinsicHeight),
          ),
          findsNothing,
        );

        // Tap "Sao chép" copies full string to clipboard
        await tester.tap(find.text('Sao chép'));
        await tester.pumpAndSettle();
        expect(copiedClipboardText, longText);

        // Tap close button dismisses sheet
        await tester.tap(find.byKey(const Key('full_text_close_btn')));
        await tester.pumpAndSettle();
        expect(sheetFinder, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '2. expandOnTap: false inside InkWell preserves parent onTap on tap and opens sheet on longPress',
      (WidgetTester tester) async {
        const label =
            'Luống 1 - Cà chua ghép chịu nhiệt trồng xen húng quế kiểm soát bọ trĩ';
        var parentTapCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 180,
                  child: InkWell(
                    onTap: () => parentTapCount++,
                    child: const Padding(
                      padding: EdgeInsets.all(12),
                      child: PressToExpandText(
                        label,
                        maxLines: 1,
                        expandOnTap: false,
                        sheetTitle: 'Tên luống',
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Quick tap triggers parent InkWell onTap without opening preview sheet
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(parentTapCount, 1);
        expect(find.byKey(const Key('full_text_preview_sheet')), findsNothing);

        // Long press opens full-text sheet without triggering parent onTap
        await tester.longPress(find.text(label));
        await tester.pumpAndSettle();
        expect(parentTapCount, 1);
        expect(find.byKey(const Key('full_text_preview_sheet')), findsOneWidget);

        await tester.tap(find.byKey(const Key('full_text_close_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('full_text_preview_sheet')), findsNothing);
      },
    );

    testWidgets(
      '3. expandOnTap: true on static read-only text opens full-text sheet on tap too',
      (WidgetTester tester) async {
        const caption =
            'Cần giữ EC ổn định trong ngưỡng 1.8 - 2.2 mS/cm và bổ sung Canxi-Bo định kỳ.';

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: const Scaffold(
              body: Center(
                child: SizedBox(
                  width: 180,
                  child: PressToExpandText(
                    caption,
                    maxLines: 1,
                    expandOnTap: true,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text(caption));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('full_text_preview_sheet')), findsOneWidget);
        expect(find.text('Nội dung đầy đủ'), findsOneWidget);
        final selectable = tester.widget<SelectableText>(
          find.byType(SelectableText),
        );
        expect(selectable.data, caption);

        await tester.tap(find.text('Đóng'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('full_text_preview_sheet')), findsNothing);
      },
    );

    testWidgets(
      'onlyWhenOverflowing: true ignores short text and expands overflowing text',
      (WidgetTester tester) async {
        const shortText = 'Ngắn';
        const longText =
            'Chuỗi rất dài chắc chắn bị tràn quá giới hạn một dòng ở chiều rộng 140px.';

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: const Scaffold(
              body: Column(
                children: [
                  SizedBox(
                    width: 240,
                    child: PressToExpandText(
                      shortText,
                      onlyWhenOverflowing: true,
                      expandOnTap: true,
                    ),
                  ),
                  SizedBox(
                    width: 140,
                    child: PressToExpandText(
                      longText,
                      onlyWhenOverflowing: true,
                      expandOnTap: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Short text does not open sheet
        await tester.tap(find.text(shortText));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('full_text_preview_sheet')), findsNothing);

        // Overflowing text opens sheet
        await tester.tap(find.text(longText));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('full_text_preview_sheet')), findsOneWidget);
      },
    );
  });

  group('PressToExpandText — Real Screen Smoke Checks', () {
    testWidgets(
      '4a. LibraryTab: long-press on disease title opens full_text_preview_sheet while quick tap opens disease detail sheet',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final library = await _createReadyLibrary(tester);
        final firstDisease = library.diseases.first;

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: LibraryTab(library: library),
          ),
        );
        await tester.pumpAndSettle();

        final diseaseNameFinder = find.text(firstDisease.nameVi);
        expect(diseaseNameFinder, findsOneWidget);

        // Long-press opens full-text sheet
        await tester.longPress(diseaseNameFinder);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('full_text_preview_sheet')), findsOneWidget);
        expect(
          tester.widget<SelectableText>(find.byType(SelectableText)).data,
          firstDisease.nameVi,
        );

        await tester.tap(find.byKey(const Key('full_text_close_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('full_text_preview_sheet')), findsNothing);

        // Quick tap still opens the full Disease detail sheet
        await tester.tap(diseaseNameFinder);
        await tester.pumpAndSettle();
        expect(find.text('Dấu hiệu nhận biết'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '4b. NewsScreen: long-press on hero headline opens full_text_preview_sheet',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final library = await _createReadyLibrary(tester);
        final heroArticle =
            library.newsArticles.firstWhere((a) => a.isFeatured);

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: NewsScreen(library: library),
          ),
        );
        await tester.pumpAndSettle();

        await tester.longPress(find.text(heroArticle.title));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('full_text_preview_sheet')), findsOneWidget);
        expect(
          tester.widget<SelectableText>(find.byType(SelectableText)).data,
          heroArticle.title,
        );

        await tester.tap(find.byKey(const Key('full_text_close_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('full_text_preview_sheet')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      '4c. AiAgentTab: long-press on quick suggestion chip previews full prompt while tap sends prompt',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final farmCtrl = FarmPlotController(autoFetchWeather: false);
        final library = await _createReadyLibrary(tester);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 90)),
        );
        addTearDown(farmCtrl.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: Scaffold(
              body: AiAgentTab(
                farmController: farmCtrl,
                library: library,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        const chipLabel = 'Kiểm tra tương kỵ phân';
        final chipFinder = find.text(chipLabel);
        await tester.ensureVisible(chipFinder);
        await tester.pump();

        // Long-press previews full prompt without sending message
        await tester.longPress(chipFinder);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('full_text_preview_sheet')), findsOneWidget);
        expect(
          tester.widget<SelectableText>(find.byType(SelectableText)).data,
          chipLabel,
        );

        await tester.tap(find.byKey(const Key('full_text_close_btn')));
        await tester.pumpAndSettle();

        // Quick tap still sends the prompt cleanly
        await tester.tap(chipFinder);
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 80)),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('[TƯƠNG KỴ PHA PHÂN]'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
