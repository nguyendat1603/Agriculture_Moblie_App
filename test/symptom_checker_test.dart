import 'dart:async';

import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/presentation/screens/tools/symptom_checker_screen.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/widgets/formatted_ai_text.dart';
import 'package:agro_ot_mobile/presentation/widgets/tactile_3d/tactile_3d.dart';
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
    expect(controller.crops, isNotEmpty);
    expect(controller.diseases, isNotEmpty);
    addTearDown(controller.dispose);
    return controller;
  }

  /// Collects all visible text strings from [Text] and [RichText] widgets.
  List<String> collectRenderedText(WidgetTester tester) {
    final texts = <String>[];
    for (final element in find.byType(RichText).evaluate()) {
      final widget = element.widget as RichText;
      texts.add(widget.text.toPlainText());
    }
    return texts;
  }

  group('SymptomCheckerScreen widget & diagnosis tests', () {
    testWidgets(
      'preselects initialCropId (tomato), switches affected parts (Lá/Thân/Quả/Rễ/Hoa), and toggles symptom tags',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final library = await createReadyLibrary(tester);
        final tomatoLeafTags = library.symptomTagsForPart('Lá', cropId: 'tomato');
        expect(tomatoLeafTags, isNotEmpty);

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: SymptomCheckerScreen(
              library: library,
              initialCropId: 'tomato',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Chẩn đoán sâu bệnh'), findsOneWidget);
        expect(find.text(tomatoLeafTags.first), findsOneWidget);

        // Scroll horizontal crop strip to confirm "Cà chua" is preselected
        final cropListView = find.byWidgetPredicate(
          (w) => w is ListView && w.scrollDirection == Axis.horizontal,
        );
        final cropScrollable = find.descendant(
          of: cropListView,
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.text('Cà chua'),
          200,
          scrollable: cropScrollable,
        );
        await tester.pumpAndSettle();
        expect(find.text('Cà chua'), findsOneWidget);
        final tomatoChip = tester.widget<Tactile3DPillChip>(
          find.ancestor(
            of: find.text('Cà chua'),
            matching: find.byType(Tactile3DPillChip),
          ),
        );
        expect(tomatoChip.selected, isTrue);

        // Select two symptom tags and verify tag counter badge & "Bỏ chọn"
        await tester.ensureVisible(find.text(tomatoLeafTags.first));
        await tester.pumpAndSettle();
        await tester.tap(find.text(tomatoLeafTags.first));
        await tester.pumpAndSettle();
        expect(find.text('Bỏ chọn'), findsOneWidget);

        if (tomatoLeafTags.length >= 2) {
          await tester.ensureVisible(find.text(tomatoLeafTags[1]));
          await tester.pumpAndSettle();
          await tester.tap(find.text(tomatoLeafTags[1]));
          await tester.pumpAndSettle();
        }

        // Scroll back up to header card to verify selected-tag counter badge
        await tester.scrollUntilVisible(
          find.text('Kiểm tra triệu chứng'),
          -200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        final expectedBadge = tomatoLeafTags.length >= 2 ? '2 thẻ' : '1 thẻ';
        expect(find.text(expectedBadge), findsOneWidget);

        // Switching affected parts clears selected tags and updates available tags
        for (final part in const ['Thân', 'Quả', 'Rễ', 'Hoa', 'Lá']) {
          await tester.ensureVisible(find.text(part));
          await tester.pumpAndSettle();
          await tester.tap(find.text(part));
          await tester.pumpAndSettle();
          expect(find.text('Bỏ chọn'), findsNothing);
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'runs diagnosis with tags + free-text, renders confidence bar & clean FormattedAiText, persists history, and opens disease detail sheet',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final library = await createReadyLibrary(tester);
        expect(library.diagnosisHistory, isEmpty);

        final tomatoLeafTags = library.symptomTagsForPart('Lá', cropId: 'tomato');
        expect(tomatoLeafTags, isNotEmpty);

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: SymptomCheckerScreen(
              library: library,
              initialCropId: 'tomato',
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Select first symptom tag
        await tester.ensureVisible(find.text(tomatoLeafTags.first));
        await tester.tap(find.text(tomatoLeafTags.first));
        await tester.pumpAndSettle();

        // Enter free-text observation
        final noteField = find.byType(TextField);
        await tester.ensureVisible(noteField);
        await tester.enterText(
          noteField,
          'vết úng nước xanh xám, có mốc trắng mịn mặt dưới lá',
        );
        await tester.pumpAndSettle();

        // Tap "Chẩn đoán ngay"
        await tester.tap(find.text('Chẩn đoán ngay'));
        await tester.pumpAndSettle();

        // Persisted into library.diagnosisHistory
        expect(library.diagnosisHistory, hasLength(1));
        final savedRecord = library.diagnosisHistory.first;
        expect(savedRecord.cropId, 'tomato');
        expect(savedRecord.affectedPart, 'Lá');
        expect(savedRecord.selectedSymptoms, contains(tomatoLeafTags.first));
        expect(savedRecord.predictions, isNotEmpty);

        final topPred = savedRecord.predictions.first;
        final topDisease = library.findDiseaseById(topPred.diseaseId);
        expect(topDisease, isNotNull);

        // Scroll to diagnosis results section
        await tester.scrollUntilVisible(
          find.text('Kết quả nghi ngờ'),
          220,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(find.text('Kết quả nghi ngờ'), findsOneWidget);
        expect(find.text('Đã lưu'), findsOneWidget);
        expect(find.text(topPred.nameVi), findsOneWidget);
        expect(
          find.text('${topPred.confidence.toStringAsFixed(0)}%'),
          findsWidgets,
        );
        expect(find.byType(FractionallySizedBox), findsWidgets);
        expect(find.byType(FormattedAiText), findsWidgets);

        // Ensure zero raw markdown characters (*** / ** / ###) appear anywhere
        final allTexts = collectRenderedText(tester);
        for (final line in allTexts) {
          expect(line.contains('***'), isFalse, reason: 'Raw *** found: $line');
          expect(line.contains('**'), isFalse, reason: 'Raw ** found: $line');
          expect(line.contains('###'), isFalse, reason: 'Raw ### found: $line');
        }

        // Tap top prediction card -> opens disease detail bottom sheet
        await tester.ensureVisible(find.text(topPred.nameVi));
        await tester.tap(find.text(topPred.nameVi));
        await tester.pumpAndSettle();

        expect(find.byType(DraggableScrollableSheet), findsOneWidget);
        expect(find.textContaining(topDisease!.scientificName), findsOneWidget);
        expect(find.text('Mức độ: ${topDisease.severity}'), findsOneWidget);
        expect(find.byTooltip('Lưu bệnh'), findsOneWidget);

        // Close bottom sheet via Navigator pop
        Navigator.of(tester.element(find.byType(DraggableScrollableSheet)))
            .pop();
        await tester.pumpAndSettle();
        expect(find.byType(DraggableScrollableSheet), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders cleanly with zero layout overflow at 360x780 and 390x844 viewports',
      (tester) async {
        for (final viewport in const [Size(360, 780), Size(390, 844)]) {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final library = await createReadyLibrary(tester);

          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey<Size>(viewport),
              theme: PlantixTheme.lightTheme(),
              home: SymptomCheckerScreen(
                library: library,
                initialCropId: 'tomato',
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Initial render error at $viewport',
          );

          // Run diagnosis and scroll through result cards at this viewport
          await tester.tap(find.text('Chẩn đoán ngay'));
          await tester.pumpAndSettle();

          await tester.scrollUntilVisible(
            find.text('Kết quả nghi ngờ'),
            240,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();

          expect(find.text('Kết quả nghi ngờ'), findsOneWidget);
          expect(
            tester.takeException(),
            isNull,
            reason: 'Post-diagnosis render error at $viewport',
          );
        }
      },
    );
  });
}
