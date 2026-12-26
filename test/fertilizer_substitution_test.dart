import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:agro_ot_mobile/domain/services/fertilizer_substitution_service.dart';
import 'package:agro_ot_mobile/presentation/screens/tools/fertilizer_substitution_screen.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_plot_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const service = FertilizerSubstitutionService();

  HomeFertilizerOption stdById(String id) {
    return FertilizerSubstitutionService.standardHomeFertilizers
        .firstWhere((f) => f.id == id);
  }

  group('FertilizerSubstitutionService — NNLS Solver & Agronomy Rules', () {
    test('Exact reconstruction with single-nutrient trio (Ure + Super Lân + KCl)',
        () {
      final trio = [
        stdById('ure_46_0_0'),
        stdById('super_lan_0_16_0'),
        stdById('kali_do_kcl'),
      ];

      // 1000g Ure -> 460g N; 1000g Super Lân -> 160g P; 1000g KCl -> 600g K
      final plan = service.solve(
        targetNGrams: 460.0,
        targetPGrams: 160.0,
        targetKGrams: 600.0,
        availableFertilizers: trio,
      );

      expect(plan.items.length, 3);
      final byId = {for (final item in plan.items) item.fertilizer.id: item};
      expect(byId['ure_46_0_0']!.grams, closeTo(1000.0, 0.2));
      expect(byId['super_lan_0_16_0']!.grams, closeTo(1000.0, 0.2));
      expect(byId['kali_do_kcl']!.grams, closeTo(1000.0, 0.2));

      expect(plan.achievedNGrams, closeTo(460.0, 0.5));
      expect(plan.achievedPGrams, closeTo(160.0, 0.5));
      expect(plan.achievedKGrams, closeTo(600.0, 0.5));
      expect(plan.nMatchPct, closeTo(100.0, 0.5));
      expect(plan.pMatchPct, closeTo(100.0, 0.5));
      expect(plan.kMatchPct, closeTo(100.0, 0.5));
      expect(plan.overallAccuracyPct, greaterThanOrEqualTo(99.5));

      // Tổng chi phí = 1kg*12500 + 1kg*6500 + 1kg*16500 = 35500 đ
      expect(plan.totalEstimatedCostVnd, closeTo(35500.0, 50.0));
      // Có nhắc kỹ thuật không trộn khô Ure + Super Lân để qua đêm
      expect(plan.mixingNote.toLowerCase(), contains('super lân'));

      // Kiểm tra mục tiêu lẻ bất kỳ
      final oddPlan = service.solve(
        targetNGrams: 125.0,
        targetPGrams: 85.0,
        targetKGrams: 140.0,
        availableFertilizers: trio,
      );
      expect(oddPlan.achievedNGrams, closeTo(125.0, 0.5));
      expect(oddPlan.achievedPGrams, closeTo(85.0, 0.5));
      expect(oddPlan.achievedKGrams, closeTo(140.0, 0.5));
      expect(oddPlan.overallAccuracyPct, greaterThanOrEqualTo(99.0));
    });

    test('Substitution using NPK 16-16-8 + KCl for flowering target', () {
      final homeSet = [
        stdById('npk_16_16_8'),
        stdById('kali_do_kcl'),
      ];

      // Trường hợp 1: Mục tiêu ra hoa cân bằng N=P và giàu Kali (160-160-260g)
      // => 1000g NPK 16-16-8 (160N, 160P, 80K) + 300g KCl (180K) = khớp 100%
      final exactFlowering = service.solve(
        targetNGrams: 160.0,
        targetPGrams: 160.0,
        targetKGrams: 260.0,
        availableFertilizers: homeSet,
      );

      final exactById = {
        for (final item in exactFlowering.items) item.fertilizer.id: item,
      };
      expect(exactById['npk_16_16_8']!.grams, closeTo(1000.0, 0.5));
      expect(exactById['kali_do_kcl']!.grams, closeTo(300.0, 0.5));
      expect(exactFlowering.overallAccuracyPct, greaterThanOrEqualTo(99.5));

      // Trường hợp 2: Mục tiêu ra hoa Lân cao hơn Đạm (80g N, 160g P, 200g K)
      // => NNLS tìm cân bằng tốt nhất, khớp Kali ~100%, liều lượng >= 0, cảnh báo dư Đạm > +20%
      final highPFlowering = service.solve(
        targetNGrams: 80.0,
        targetPGrams: 160.0,
        targetKGrams: 200.0,
        availableFertilizers: homeSet,
      );

      expect(highPFlowering.items, isNotEmpty);
      for (final item in highPFlowering.items) {
        expect(item.grams, greaterThanOrEqualTo(0.0));
      }
      expect(highPFlowering.achievedKGrams, closeTo(200.0, 1.0));
      expect(highPFlowering.nMatchPct, greaterThan(120.0));
      expect(
        highPFlowering.warnings.any((w) => w.contains('Dư Đạm')),
        isTrue,
      );
    });

    test('Warns clearly when P or K cannot be supplied (only Ure selected)', () {
      final plan = service.solve(
        targetNGrams: 100.0,
        targetPGrams: 60.0,
        targetKGrams: 80.0,
        availableFertilizers: [stdById('ure_46_0_0')],
      );

      expect(plan.items.length, 1);
      expect(plan.items.first.fertilizer.id, 'ure_46_0_0');
      expect(plan.achievedNGrams, closeTo(100.0, 0.5));
      expect(plan.achievedPGrams, 0.0);
      expect(plan.achievedKGrams, 0.0);
      expect(plan.nMatchPct, closeTo(100.0, 0.5));
      expect(plan.pMatchPct, 0.0);
      expect(plan.kMatchPct, 0.0);

      expect(
        plan.warnings.any((w) => w.contains('Không thể bù Lân')),
        isTrue,
      );
      expect(
        plan.warnings.any((w) => w.contains('Không thể bù Kali')),
        isTrue,
      );
    });

    test('Chloride warning triggers for KCl on sensitive crops & SOP avoids it',
        () {
      final kclPlan = service.solve(
        targetNGrams: 92.0,
        targetPGrams: 32.0,
        targetKGrams: 120.0,
        availableFertilizers: [
          stdById('ure_46_0_0'),
          stdById('super_lan_0_16_0'),
          stdById('kali_do_kcl'),
        ],
        cropNamesOrIds: const ['strawberry', 'Dâu tây'],
      );

      expect(
        kclPlan.warnings
            .any((w) => w.contains('Clo') && w.contains('Dâu tây')),
        isTrue,
      );

      // Khi có cả KCl và Kali trắng SOP trên ruộng Dâu tây => tự động ưu tiên SOP, không cảnh báo Clo
      final sopPreferredPlan = service.solve(
        targetNGrams: 92.0,
        targetPGrams: 32.0,
        targetKGrams: 120.0,
        availableFertilizers: [
          stdById('ure_46_0_0'),
          stdById('super_lan_0_16_0'),
          stdById('kali_do_kcl'),
          stdById('kali_trang_sop'),
        ],
        cropNamesOrIds: const ['strawberry', 'Dâu tây'],
      );

      expect(
        sopPreferredPlan.items.any((i) => i.fertilizer.id == 'kali_trang_sop'),
        isTrue,
      );
      expect(
        sopPreferredPlan.warnings.any((w) => w.contains('Clo')),
        isFalse,
      );
    });

    test('Zero-target edge case returns clean zero plan without NaN', () {
      final plan = service.solve(
        targetNGrams: 0.0,
        targetPGrams: 0.0,
        targetKGrams: 0.0,
        availableFertilizers:
            FertilizerSubstitutionService.standardHomeFertilizers,
      );

      expect(plan.items, isEmpty);
      expect(plan.totalGrams, 0.0);
      expect(plan.totalEstimatedCostVnd, 0.0);
      expect(plan.achievedNGrams, 0.0);
      expect(plan.achievedPGrams, 0.0);
      expect(plan.achievedKGrams, 0.0);
      expect(plan.overallAccuracyPct, 100.0);
      expect(plan.warnings, isEmpty);
    });

    test(
        'Enforces strictly non-negative doses, market conversion, and maxTotalGrams safety bound',
        () {
      const marketSample = MarketFertilizer(
        id: 'dau_trau_mk701',
        name: 'Đầu Trâu MK 701 (10-30-20)',
        brand: 'Bình Điền',
        npkLabel: '10-30-20 + TE',
        nPct: 10.0,
        pPct: 30.0,
        kPct: 20.0,
        fertilizerType: 'Phân bón lá',
        suitableStages: ['flowering'],
        usageGuide: 'Pha 1-2 g/lít',
        priceRangeVnd: '30.000 – 38.000 đ/hũ 100g',
        packUnit: 'g',
        highlights: 'Giàu Lân kích hoa',
      );
      final converted = HomeFertilizerOption.fromMarketFertilizer(marketSample);
      expect(converted.id, 'dau_trau_mk701');
      // 34.000 đ / 100g => 340.000 đ/kg
      expect(converted.pricePerKgVnd, closeTo(340000.0, 1.0));

      final custom = HomeFertilizerOption.custom(
        name: 'NPK nhà tự trộn',
        nPct: 15.0,
        pPct: 15.0,
        kPct: 15.0,
        pricePerKgVnd: 19000.0,
      );

      final allOptions = [
        ...FertilizerSubstitutionService.standardHomeFertilizers,
        converted,
        custom,
      ];

      final cappedPlan = service.solve(
        targetNGrams: 500.0,
        targetPGrams: 400.0,
        targetKGrams: 600.0,
        availableFertilizers: allOptions,
        maxTotalGrams: 1200.0,
      );

      expect(cappedPlan.items, isNotEmpty);
      for (final item in cappedPlan.items) {
        expect(item.grams, greaterThanOrEqualTo(0.0));
        expect(item.grams.isNaN, isFalse);
      }
      expect(cappedPlan.totalGrams, lessThanOrEqualTo(1200.0 + 1e-6));
      expect(
        cappedPlan.warnings.any((w) => w.contains('giới hạn tổng lượng phân')),
        isTrue,
      );
    });
  });

  group('FertilizerSubstitutionScreen — Widget & Interaction Tests', () {
    testWidgets(
        'Renders cleanly, switches modes, applies presets, adds custom NPK, and opens Tank-Mix',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(480, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      SharedPreferences.setMockInitialValues({});
      final library = AgriLibraryController();
      final farmController = FarmPlotController(autoFetchWeather: false);
      List<String>? receivedTankMixIds;

      await tester.pumpWidget(
        MaterialApp(
          theme: PlantixTheme.lightTheme(),
          home: FertilizerSubstitutionScreen(
            library: library,
            farmController: farmController,
            onOpenTankMix: (ids) => receivedTankMixIds = ids,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Kiểm tra header & chế độ "Theo ruộng đang chọn" hoạt động trơn tru
      expect(find.text('Quy đổi phân bón sẵn có'), findsOneWidget);
      expect(find.text('Theo ruộng đang chọn'), findsOneWidget);
      expect(find.text('Nhập N-P-K thủ công'), findsOneWidget);
      expect(find.textContaining('Độ khớp'), findsWidgets);

      // 2. Chuyển sang "Nhập N-P-K thủ công" và chọn mục tiêu Ra hoa
      await tester.tap(find.text('Nhập N-P-K thủ công'));
      await tester.pumpAndSettle();
      expect(find.text('Ra hoa (80-160-200g)'), findsOneWidget);

      await tester.tap(find.text('Ra hoa (80-160-200g)'));
      await tester.pumpAndSettle();

      // 3. Áp dụng preset "Có NPK 16-16-8 + Kali"
      final npkPreset = find.text('Có NPK 16-16-8 + Kali');
      await tester.ensureVisible(npkPreset);
      await tester.tap(npkPreset);
      await tester.pumpAndSettle();
      expect(find.textContaining('Dư Đạm'), findsWidgets);

      // 4. Mở bottom sheet thêm công thức N-P-K% tự nhập
      final addCustomBtn = find.text('Thêm công thức N-P-K% tự nhập');
      await tester.ensureVisible(addCustomBtn);
      await tester.tap(addCustomBtn);
      await tester.pumpAndSettle();
      expect(find.text('Thêm công thức N-P-K% sẵn có'), findsOneWidget);

      final confirmCustomBtn = find.text('Thêm vào kho phân tại nhà');
      await tester.ensureVisible(confirmCustomBtn);
      await tester.tap(confirmCustomBtn);
      await tester.pumpAndSettle();
      expect(find.textContaining('15-15-15'), findsWidgets);

      // 5. Bấm nút Tính công thức quy đổi -> lưu vào lịch sử tính toán gần đây
      final calcBtn = find.text('Tính công thức quy đổi');
      await tester.tap(calcBtn);
      await tester.pumpAndSettle();
      expect(library.recentCalculations, isNotEmpty);

      // 6. Bấm nút Kiểm tra tương kỵ pha chung -> callback nhận đúng danh sách mã phân
      final tankMixBtn = find.textContaining('Kiểm tra tương kỵ pha chung');
      await tester.ensureVisible(tankMixBtn);
      await tester.tap(tankMixBtn);
      await tester.pumpAndSettle();

      expect(receivedTankMixIds, isNotNull);
      expect(receivedTankMixIds!, isNotEmpty);
    });
  });
}
