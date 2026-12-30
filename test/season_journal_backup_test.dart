import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/core/utils/app_backup_service.dart';
import 'package:agro_ot_mobile/data/models/farm_plot_models.dart';
import 'package:agro_ot_mobile/presentation/screens/tabs/farm_management_tab.dart';
import 'package:agro_ot_mobile/presentation/screens/tabs/profile_tab.dart';
import 'package:agro_ot_mobile/presentation/screens/tools/season_journal_screen.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_nutrition_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_plot_controller.dart';
import 'package:agro_ot_mobile/presentation/widgets/tactile_3d/tactile_3d.dart';

Future<FarmPlotController> _createReadyFarmController() async {
  final ctrl = FarmPlotController(autoFetchWeather: false);
  for (var i = 0; i < 40 && !ctrl.isReady; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 15));
  }
  return ctrl;
}

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('SeasonExpenseEntry, HarvestLogEntry & FarmPlot P&L models', () {
    test('SeasonExpenseEntry serialization, copyWith & category normalization',
        () {
      final entry = SeasonExpenseEntry(
        id: 'exp_1',
        category: 'fertilizer',
        title: 'NPK 20-20-15',
        amountVnd: 450000,
        date: DateTime(2026, 5, 12, 8, 30),
        bedId: 'bed_dl_tomato',
        note: 'Bón thúc đợt 1',
      );

      expect(entry.categoryLabelVi, 'Phân bón');
      final decoded = SeasonExpenseEntry.fromJson(entry.toJson());
      expect(decoded, entry);

      final updated = entry.copyWith(
        category: 'labor',
        amountVnd: 300000,
        clearBedId: true,
      );
      expect(updated.categoryLabelVi, 'Nhân công');
      expect(updated.amountVnd, 300000);
      expect(updated.bedId, isNull);

      final invalidParsed = SeasonExpenseEntry.fromJson(const {
        'id': 'exp_bad',
        'category': 'unknown_cat',
        'title': 'Chi phí linh tinh',
        'amountVnd': -5000,
      });
      expect(invalidParsed.category, 'other');
      expect(invalidParsed.amountVnd, 0.0);
    });

    test('HarvestLogEntry revenueVnd, serialization & grade normalization', () {
      final entry = HarvestLogEntry(
        id: 'harv_1',
        cropId: 'tomato',
        cropName: 'Cà chua',
        quantityKg: 42.5,
        unitPriceVnd: 24000,
        date: DateTime(2026, 6, 1, 7, 0),
        qualityGrade: 'Loại 1',
        bedId: 'bed_dl_tomato',
        note: 'Bán tại vườn',
      );

      expect(entry.revenueVnd, closeTo(1020000.0, 0.01));
      final decoded = HarvestLogEntry.fromJson(entry.toJson());
      expect(decoded, entry);

      final fallbackGrade = HarvestLogEntry.fromJson(const {
        'id': 'harv_2',
        'cropId': 'lettuce',
        'cropName': 'Xà lách',
        'quantityKg': -10,
        'unitPriceVnd': 15000,
        'qualityGrade': 'Không hợp lệ',
      });
      expect(fallbackGrade.quantityKg, 0.0);
      expect(fallbackGrade.qualityGrade, 'Tiêu chuẩn');
      expect(fallbackGrade.revenueVnd, 0.0);
    });

    test(
        'FarmPlot P&L getters, ROI calculation & backwards-compatible JSON round-trip',
        () {
      final legacyJson = <String, dynamic>{
        'id': 'plot_legacy',
        'name': 'Vườn cũ',
        'locationLabel': 'Đà Lạt',
        'polygon': const [
          {'lat': 11.95, 'lng': 108.44},
          {'lat': 11.95, 'lng': 108.441},
          {'lat': 11.951, 'lng': 108.441},
        ],
        'areaM2': 500.0,
        'cultivationMode': 'intercropping',
        'beds': const [],
        'rotationPlan': const [],
        'careLogs': const {},
        'createdAt': '2026-01-10T00:00:00.000',
      };

      // Old JSON without expenses/harvests still parses cleanly
      final legacyPlot = FarmPlot.fromJson(legacyJson);
      expect(legacyPlot.expenses, isEmpty);
      expect(legacyPlot.harvests, isEmpty);
      expect(legacyPlot.totalExpensesVnd, 0.0);
      expect(legacyPlot.totalHarvestKg, 0.0);
      expect(legacyPlot.totalRevenueVnd, 0.0);
      expect(legacyPlot.netProfitVnd, 0.0);
      expect(legacyPlot.roiPercent, 0.0);

      // Attach expenses & harvests and verify P&L + round-trip
      final enriched = legacyPlot.copyWith(
        expenses: [
          SeasonExpenseEntry(
            id: 'e1',
            category: 'fertilizer',
            title: 'Phân hữu cơ',
            amountVnd: 600000,
            date: DateTime(2026, 4, 1),
          ),
          SeasonExpenseEntry(
            id: 'e2',
            category: 'pesticide',
            title: 'Chế phẩm sinh học',
            amountVnd: 400000,
            date: DateTime(2026, 4, 15),
          ),
        ],
        harvests: [
          HarvestLogEntry(
            id: 'h1',
            cropId: 'tomato',
            cropName: 'Cà chua',
            quantityKg: 80,
            unitPriceVnd: 20000,
            date: DateTime(2026, 5, 1),
            qualityGrade: 'Loại 1',
          ),
          HarvestLogEntry(
            id: 'h2',
            cropId: 'lettuce',
            cropName: 'Xà lách',
            quantityKg: 20,
            unitPriceVnd: 15000,
            date: DateTime(2026, 5, 3),
            qualityGrade: 'Loại 2',
          ),
        ],
      );

      expect(enriched.totalExpensesVnd, 1000000.0);
      expect(enriched.totalHarvestKg, 100.0);
      expect(enriched.totalRevenueVnd, 1900000.0);
      expect(enriched.netProfitVnd, 900000.0);
      expect(enriched.roiPercent, closeTo(90.0, 0.001));

      final roundTripped = FarmPlot.fromJson(enriched.toJson());
      expect(roundTripped.expenses.length, 2);
      expect(roundTripped.harvests.length, 2);
      expect(roundTripped.totalRevenueVnd, 1900000.0);
      expect(roundTripped.totalExpensesVnd, 1000000.0);
      expect(roundTripped.netProfitVnd, 900000.0);
      expect(roundTripped.roiPercent, closeTo(90.0, 0.001));
    });
  });

  group('FarmPlotController journal CRUD & persistence', () {
    test(
        'add/remove expenses & harvests persist in SharedPreferences and survive reload',
        () async {
      final ctrl = await _createReadyFarmController();
      addTearDown(ctrl.dispose);

      final exp = SeasonExpenseEntry(
        id: 'exp_persist_1',
        category: 'seed',
        title: 'Hạt giống cà chua F1',
        amountVnd: 350000,
        date: DateTime(2026, 5, 1),
      );
      final harv = HarvestLogEntry(
        id: 'harv_persist_1',
        cropId: 'tomato',
        cropName: 'Cà chua',
        quantityKg: 50,
        unitPriceVnd: 22000,
        date: DateTime(2026, 6, 1),
        qualityGrade: 'Loại 1',
      );

      await ctrl.addExpenseToActivePlot(exp);
      await ctrl.addHarvestToActivePlot(harv);

      expect(ctrl.activePlot!.totalExpensesVnd, 350000.0);
      expect(ctrl.activePlot!.totalRevenueVnd, 1100000.0);
      expect(ctrl.activePlot!.netProfitVnd, 750000.0);

      // Fresh controller reloads persisted expenses & harvests
      final reloaded = await _createReadyFarmController();
      addTearDown(reloaded.dispose);
      expect(reloaded.activePlot!.expenses, hasLength(1));
      expect(reloaded.activePlot!.expenses.first.id, 'exp_persist_1');
      expect(reloaded.activePlot!.harvests, hasLength(1));
      expect(reloaded.activePlot!.harvests.first.id, 'harv_persist_1');

      // Remove entries and verify reload reflects deletion
      await reloaded.removeExpenseFromActivePlot('exp_persist_1');
      await reloaded.removeHarvestFromActivePlot('harv_persist_1');
      expect(reloaded.activePlot!.expenses, isEmpty);
      expect(reloaded.activePlot!.harvests, isEmpty);

      final reloadedAfterDelete = await _createReadyFarmController();
      addTearDown(reloadedAfterDelete.dispose);
      expect(reloadedAfterDelete.activePlot!.expenses, isEmpty);
      expect(reloadedAfterDelete.activePlot!.harvests, isEmpty);
    });
  });

  group('AppBackupService JSON export/import round-trip & validation', () {
    test('exports and restores full app state across fresh SharedPreferences',
        () async {
      const backupService = AppBackupService();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        AppBackupService.kUserDisplayNameKey,
        'Nguyễn Hoàng Nam',
      );
      await prefs.setString(
        AppBackupService.kUserLocationNameKey,
        'Đơn Dương, Lâm Đồng',
      );
      await prefs.setString(
        AppBackupService.kTrackedCropsKey,
        jsonEncode([
          {
            'id': 'uc_1',
            'cropId': 'tomato',
            'plantCount': 60,
            'plantedDate': '2026-04-01T00:00:00.000',
            'reminderEnabled': true,
          },
        ]),
      );
      await prefs.setStringList(
        AppBackupService.kBookmarksKey,
        ['dis_blight', 'dis_mildew'],
      );
      await prefs.setStringList(
        AppBackupService.kBookmarkedNewsKey,
        ['news_01'],
      );
      await prefs.setString(
        AppBackupService.kDiagnosisHistoryKey,
        jsonEncode([
          {'id': 'diag_1', 'cropName': 'Cà chua'},
          {'id': 'diag_2', 'cropName': 'Ớt'},
        ]),
      );
      await prefs.setString(
        AppBackupService.kSavedRecipesKey,
        jsonEncode([
          {'id': 'rec_1', 'title': 'Phác đồ sáng'},
        ]),
      );
      await prefs.setString(
        AppBackupService.kRecentCalcsKey,
        jsonEncode([
          {'id': 'calc_1', 'toolTitle': 'Lợi nhuận ước tính'},
        ]),
      );

      final ctrl = await _createReadyFarmController();
      addTearDown(ctrl.dispose);

      await ctrl.addExpenseToActivePlot(
        SeasonExpenseEntry(
          id: 'exp_b1',
          category: 'fertilizer',
          title: 'Phân Kali trắng',
          amountVnd: 500000,
          date: DateTime(2026, 5, 10),
        ),
      );
      await ctrl.addHarvestToActivePlot(
        HarvestLogEntry(
          id: 'harv_b1',
          cropId: 'tomato',
          cropName: 'Cà chua',
          quantityKg: 100,
          unitPriceVnd: 20000,
          date: DateTime(2026, 5, 25),
          qualityGrade: 'Loại 1',
        ),
      );

      final exportedJson =
          await backupService.exportBackupJson(farmController: ctrl);
      final parsed = jsonDecode(exportedJson) as Map<String, dynamic>;
      expect(parsed['schemaVersion'], 1);
      expect(parsed['app'], 'mam_xanh');
      expect(parsed['exportedAt'], isA<String>());
      expect((parsed['plots'] as List).length, ctrl.plots.length);

      // Wipe SharedPreferences completely & restore into a brand new controller
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final targetCtrl = await _createReadyFarmController();
      addTearDown(targetCtrl.dispose);
      expect(targetCtrl.activePlot!.expenses, isEmpty);
      expect(targetCtrl.activePlot!.harvests, isEmpty);

      final summary = await backupService.importBackupJson(
        rawJson: exportedJson,
        farmController: targetCtrl,
      );

      expect(summary.plotsCount, ctrl.plots.length);
      expect(summary.expensesCount, 1);
      expect(summary.harvestsCount, 1);
      expect(summary.recipesCount, 1);
      expect(summary.historyCount, 2);
      expect(targetCtrl.activePlot!.totalExpensesVnd, 500000.0);
      expect(targetCtrl.activePlot!.totalRevenueVnd, 2000000.0);
      expect(targetCtrl.activePlot!.netProfitVnd, 1500000.0);

      final restoredPrefs = await SharedPreferences.getInstance();
      expect(
        restoredPrefs.getString(AppBackupService.kUserDisplayNameKey),
        'Nguyễn Hoàng Nam',
      );
      expect(
        restoredPrefs.getString(AppBackupService.kUserLocationNameKey),
        'Đơn Dương, Lâm Đồng',
      );
      expect(
        restoredPrefs.getStringList(AppBackupService.kBookmarksKey),
        containsAll(['dis_blight', 'dis_mildew']),
      );
      expect(
        restoredPrefs.getStringList(AppBackupService.kBookmarkedNewsKey),
        contains('news_01'),
      );
    });

    test('rejects invalid JSON, wrong app, bad schemaVersion & missing plots',
        () async {
      const backupService = AppBackupService();
      final ctrl = await _createReadyFarmController();
      addTearDown(ctrl.dispose);

      final invalidInputs = <String>[
        '',
        'not valid json {',
        '[]',
        jsonEncode({'schemaVersion': 1, 'app': 'other_app', 'plots': []}),
        jsonEncode({'schemaVersion': 99, 'app': 'mam_xanh', 'plots': []}),
        jsonEncode({'app': 'mam_xanh', 'plots': []}),
        jsonEncode({'schemaVersion': 1, 'app': 'mam_xanh'}),
        jsonEncode({
          'schemaVersion': 1,
          'app': 'mam_xanh',
          'plots': ['bad_item'],
        }),
        jsonEncode({
          'schemaVersion': 1,
          'app': 'mam_xanh',
          'plots': [
            {'name': 'Missing ID'},
          ],
        }),
      ];

      for (final bad in invalidInputs) {
        await expectLater(
          backupService.importBackupJson(
            rawJson: bad,
            farmController: ctrl,
          ),
          throwsA(isA<FormatException>()),
          reason: 'Expected FormatException for input: $bad',
        );
      }
    });
  });

  group('SeasonJournalScreen UI, live P&L & JSON Backup modal', () {
    for (final viewport in const [Size(360, 780), Size(390, 844)]) {
      testWidgets(
        'adds expense + harvest, updates live P&L & opens backup modal with zero overflow at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (WidgetTester tester) async {
          _setViewport(tester, viewport);

          late FarmPlotController farmCtrl;
          await tester.runAsync(() async {
            farmCtrl = await _createReadyFarmController();
          });
          addTearDown(farmCtrl.dispose);

          await tester.pumpWidget(
            MaterialApp(
              theme: PlantixTheme.lightTheme(),
              home: SeasonJournalScreen(farmController: farmCtrl),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));

          // Initial hero & empty harvests state
          expect(
            find.byKey(const ValueKey<String>('season_journal_pnl_hero')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey<String>('journal_empty_harvests')),
            findsOneWidget,
          );
          expect(find.text('Hòa vốn'), findsOneWidget);

          // 1. Switch to Chi phí tab and add an expense (500,000 đ)
          await tester.tap(
            find.byKey(const ValueKey<String>('journal_tab_expenses')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('journal_empty_expenses')),
            findsOneWidget,
          );

          await tester.tap(
            find.byKey(const ValueKey<String>('journal_add_expense_btn')),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.byKey(const ValueKey<String>('expense_cat_seed')));
          await tester.pump();
          await tester.enterText(
            find.byKey(const ValueKey<String>('expense_title_input')),
            'Giống cà chua ghép',
          );
          await tester.enterText(
            find.byKey(const ValueKey<String>('expense_amount_input')),
            '500000',
          );
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('expense_save_btn')),
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('expense_save_btn')),
          );
          await tester.pumpAndSettle();

          expect(find.text('Giống cà chua ghép'), findsOneWidget);
          expect(find.text('Đang lỗ'), findsOneWidget);
          expect(find.text('-500.000 đ'), findsWidgets);
          expect(farmCtrl.activePlot!.totalExpensesVnd, 500000.0);

          // 2. Switch back to Thu hoạch tab and add a harvest (60 kg × 25,000 = 1,500,000 đ)
          await tester.tap(
            find.byKey(const ValueKey<String>('journal_tab_harvests')),
          );
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(const ValueKey<String>('journal_add_harvest_btn')),
          );
          await tester.pumpAndSettle();

          await tester.enterText(
            find.byKey(const ValueKey<String>('harvest_qty_input')),
            '60',
          );
          await tester.enterText(
            find.byKey(const ValueKey<String>('harvest_price_input')),
            '25000',
          );
          await tester.pump();

          // Live revenue preview updates inside sheet
          expect(
            find.descendant(
              of: find.byKey(const ValueKey<String>('harvest_revenue_preview')),
              matching: find.text('1.500.000 đ'),
            ),
            findsOneWidget,
          );

          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('harvest_save_btn')),
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('harvest_save_btn')),
          );
          await tester.pumpAndSettle();

          // Verify live P&L updated: Revenue 1.500.000 đ, Cost 500.000 đ, Profit +1.000.000 đ, ROI +200.0%
          expect(find.text('Có lãi'), findsOneWidget);
          expect(find.text('+1.000.000 đ'), findsOneWidget);
          expect(find.text('1.500.000 đ'), findsWidgets);
          expect(find.text('60 kg'), findsOneWidget);
          expect(find.text('ROI +200.0%'), findsOneWidget);

          // 3. Open JSON Backup & Restore modal from AppBar, verify invalid error & valid restore
          late String validBackupJson;
          await tester.runAsync(() async {
            validBackupJson = await const AppBackupService()
                .exportBackupJson(farmController: farmCtrl);
          });

          await tester.tap(
            find.byKey(const ValueKey<String>('journal_backup_button')),
          );
          await tester.pumpAndSettle();

          expect(find.text('Sao lưu & Khôi phục JSON'), findsOneWidget);
          expect(
            find.byKey(const ValueKey<String>('backup_copy_json_btn')),
            findsOneWidget,
          );

          // Try restoring invalid JSON -> confirm -> inline error message shown
          await tester.enterText(
            find.byKey(const ValueKey<String>('backup_paste_input')),
            '{"invalid": true}',
          );
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('backup_restore_btn')),
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('backup_restore_btn')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('backup_confirm_restore_btn')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('backup_error_text')),
            findsOneWidget,
          );

          // Paste valid JSON -> confirm -> sheet closes & summary SnackBar appears
          await tester.enterText(
            find.byKey(const ValueKey<String>('backup_paste_input')),
            validBackupJson,
          );
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('backup_restore_btn')),
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('backup_restore_btn')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('backup_confirm_restore_btn')),
          );
          await tester.pumpAndSettle();

          expect(find.textContaining('Đã khôi phục'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'FarmManagementTab & ProfileTab entry points open SeasonJournalScreen and keep ProfileTab Clay3DCard == 2',
      (WidgetTester tester) async {
        _setViewport(tester, const Size(360, 780));

        late FarmPlotController farmCtrl;
        late AgriLibraryController library;
        final nutritionCtrl = FarmNutritionController();

        await tester.runAsync(() async {
          rootBundle.clear();
          farmCtrl = await _createReadyFarmController();
          library = AgriLibraryController();
          for (var i = 0; i < 60 && !library.isReady; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
          }
        });
        addTearDown(farmCtrl.dispose);
        addTearDown(library.dispose);
        addTearDown(nutritionCtrl.dispose);

        // 1. FarmManagementTab quick tile opens SeasonJournalScreen with zero overflow
        await tester.pumpWidget(
          MaterialApp(
            key: const ValueKey<String>('farm_tab_entry_app'),
            theme: PlantixTheme.lightTheme(),
            home: FarmManagementTab(
              farmController: farmCtrl,
              library: library,
              nutritionController: nutritionCtrl,
              onOpenAiTab: () {},
              onOpenLibraryTab: () {},
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 350));

        final journalTile =
            find.byKey(const ValueKey<String>('farm_open_season_journal_tile'));
        await tester.scrollUntilVisible(
          journalTile,
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump(const Duration(milliseconds: 150));
        await tester.tap(journalTile);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(SeasonJournalScreen), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 2. ProfileTab works with farmController & keeps Clay3DCard count == 2
        await tester.pumpWidget(
          MaterialApp(
            key: const ValueKey<String>('profile_tab_entry_app'),
            theme: PlantixTheme.lightTheme(),
            home: ProfileTab(
              nutritionController: nutritionCtrl,
              library: library,
              onOpenLibraryTab: () {},
              farmController: farmCtrl,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.byType(Clay3DCard), findsNWidgets(2));
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey<String>('profile_json_backup_row')),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.text('Nhật ký mùa vụ & Thu hoạch'), findsOneWidget);
        expect(find.text('Sao lưu / Khôi phục JSON'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('profile_json_backup_row')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Sao lưu & Khôi phục JSON'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
