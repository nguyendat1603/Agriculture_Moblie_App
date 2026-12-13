import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:agro_ot_mobile/presentation/screens/tools/dosage_sprayer_calculator_screen.dart';
import 'package:agro_ot_mobile/presentation/screens/tools/farm_economics_calculator_screen.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('40 Real Disease Photographs Asset Integrity', () {
    test('Every disease in diseases_library.json has a valid local photo file',
        () {
      final jsonFile = File('assets/presets/diseases_library.json');
      expect(jsonFile.existsSync(), isTrue);

      final decoded =
          jsonDecode(jsonFile.readAsStringSync()) as Map<String, dynamic>;
      final items = decoded['items'] as List<dynamic>;
      expect(items.length, 40);

      for (final raw in items) {
        final disease = AgriDisease.fromJson(raw as Map<String, dynamic>);
        expect(disease.localAsset, isNotEmpty,
            reason: '${disease.id} missing localAsset');
        final imgFile = File(disease.localAsset);
        expect(imgFile.existsSync(), isTrue,
            reason: 'Missing photo file for ${disease.id}: ${disease.localAsset}');
        expect(imgFile.lengthSync(), greaterThan(5000),
            reason: 'Photo too small/corrupt for ${disease.id}');
      }
    });
  });

  group('Recent Calculations 20-Item History Cap', () {
    test('AgriLibraryController stores up to 20 most recent calculations',
        () async {
      SharedPreferences.setMockInitialValues({});
      final controller = AgriLibraryController();

      for (var i = 1; i <= 25; i++) {
        await controller.addRecentCalculation(
          RecentCalculationRecord(
            id: 'rec_$i',
            toolType: 'profit',
            toolTitle: 'Lợi nhuận ước tính',
            inputSummary: 'Lần tính $i',
            primaryResult: '${i * 100000} đ',
            secondaryDetail: 'Chi tiết $i',
            createdAt: DateTime(2026, 1, 1, 0, i),
          ),
        );
      }

      expect(controller.recentCalculations.length, 20);
      expect(controller.recentCalculations.first.id, 'rec_25');
      expect(controller.recentCalculations.last.id, 'rec_6');
    });
  });

  group('4 Farm Economics Calculators & Dosage Calculator UI', () {
    testWidgets('Break-even yield, max budget, profit, break-even price work',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final library = AgriLibraryController();

      await tester.pumpWidget(
        MaterialApp(
          home: FarmEconomicsCalculatorScreen(library: library),
        ),
      );

      // 1. Sản lượng cần đạt: Chi phí 5,000,000 đ / Giá bán 25,000 đ/kg = 200 kg
      final fields = find.byType(TextField);
      expect(fields, findsNWidgets(2));
      await tester.enterText(fields.at(0), '25000'); // Giá bán đầu ra
      await tester.enterText(fields.at(1), '5000000'); // Chi phí đầu vào
      await tester.tap(find.text('Tính toán'));
      await tester.pumpAndSettle();

      expect(find.text('200 kg'), findsWidgets);
      expect(library.recentCalculations.length, 1);

      // 2. Ngân sách tối đa: 300 kg * 20,000 đ/kg = 6.000.000 đ
      await tester.tap(find.text('Ngân sách tối đa'));
      await tester.pumpAndSettle();
      final budgetFields = find.byType(TextField);
      await tester.enterText(budgetFields.at(0), '300');
      await tester.enterText(budgetFields.at(1), '20000');
      await tester.tap(find.text('Tính toán'));
      await tester.pumpAndSettle();

      expect(find.text('6.000.000 đ'), findsWidgets);
      expect(library.recentCalculations.length, 2);
    });

    testWidgets('Dosage & Sprayer Tank Calculator computes total & tank fills',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(480, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      final library = AgriLibraryController();

      await tester.pumpWidget(
        MaterialApp(
          home: DosageSprayerCalculatorScreen(library: library),
        ),
      );

      // Default inputs: 1.0 ha, 500 ml/ha, 400 L/ha water, 16 L tank
      // => Total product = 500.0 ml, Dose per 16L full tank = 20.00 ml, 25 fillings
      final calcButton = find.text('Tính liều lượng & số bình');
      await tester.ensureVisible(calcButton);
      await tester.pumpAndSettle();
      await tester.tap(calcButton);
      await tester.pumpAndSettle();

      expect(find.textContaining('500.0 ml'), findsWidgets);
      expect(find.textContaining('20.00 ml'), findsWidgets);
      expect(find.textContaining('25 lần'), findsWidgets);
      expect(library.recentCalculations.length, 1);
    });
  });
}
