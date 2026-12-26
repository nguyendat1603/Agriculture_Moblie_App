import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:agro_ot_mobile/domain/services/tank_mix_compatibility_service.dart';
import 'package:agro_ot_mobile/presentation/screens/tools/tank_mix_checker_screen.dart';

void main() {
  const service = TankMixCompatibilityService();

  group('TankMixCompatibilityService — Catalog & Matrix', () {
    test('built-in catalog covers at least 12 items and all 12 chemical groups',
        () {
      expect(
        TankMixCompatibilityService.catalog.length,
        greaterThanOrEqualTo(12),
      );
      final coveredGroups = TankMixCompatibilityService.catalog
          .map((item) => item.group)
          .toSet();
      expect(coveredGroups, equals(MixChemicalGroup.values.toSet()));
    });

    test('Ca(NO3)2 + MgSO4 is incompatible with CaSO4 gypsum precipitate', () {
      final report = service.evaluateMix(const ['ca_no3', 'mg_so4']);

      expect(report.overallLevel, equals(MixCompatibilityLevel.incompatible));
      expect(report.incompatiblePairs.length, equals(1));
      final pair = report.incompatiblePairs.first;
      expect(pair.chemicalReasonVi, contains('CaSO₄'));
      expect(pair.reactionTag, contains('CaSO₄'));
      expect(report.tankAItems.map((e) => e.id), contains('ca_no3'));
      expect(report.tankBItems.map((e) => e.id), contains('mg_so4'));
      expect(report.requiresTankSplit, isTrue);
    });

    test('Ca(NO3)2 + MKP is incompatible with Ca3(PO4)2 and splits Tank A/B',
        () {
      final report = service.evaluateMix(const ['ca_no3', 'mkp']);

      expect(report.overallLevel, equals(MixCompatibilityLevel.incompatible));
      expect(report.incompatiblePairs.length, equals(1));
      final pair = report.incompatiblePairs.first;
      expect(pair.chemicalReasonVi, contains('Ca₃(PO₄)₂'));
      expect(pair.reactionTag, contains('Ca₃(PO₄)₂'));
      expect(report.tankAItems.map((e) => e.id), equals(['ca_no3']));
      expect(report.tankBItems.map((e) => e.id), equals(['mkp']));
      expect(report.separateApplicationItems, isEmpty);
    });

    test('KNO3 + Ca(NO3)2 is compatible (standard Tank A)', () {
      final report = service.evaluateMix(const ['kno3', 'ca_no3']);

      expect(report.overallLevel, equals(MixCompatibilityLevel.compatible));
      expect(report.incompatiblePairs, isEmpty);
      expect(report.cautionPairs, isEmpty);
      expect(report.compatiblePairs.length, equals(1));
      expect(report.requiresTankSplit, isFalse);
    });

    test('MgSO4 + MKP + SOP + Chelate is compatible (standard Tank B)', () {
      final report = service.evaluateMix(
        const ['mg_so4', 'mkp', 'k2_so4', 'chelate_edta'],
      );

      expect(report.overallLevel, equals(MixCompatibilityLevel.compatible));
      expect(report.incompatiblePairs, isEmpty);
      expect(report.cautionPairs, isEmpty);
      expect(report.compatiblePairs.length, equals(6));
      expect(report.tankAItems, isEmpty);
      expect(report.tankBItems.length, equals(4));
    });

    test('Humic + H3PO4 is incompatible due to humic acid flocculation', () {
      final report = service.evaluateMix(const ['humic_amino', 'h3po4']);

      expect(report.overallLevel, equals(MixCompatibilityLevel.incompatible));
      expect(report.incompatiblePairs.length, equals(1));
      expect(
        report.incompatiblePairs.first.chemicalReasonVi.toLowerCase(),
        contains('vón cục'),
      );
      expect(report.tankAItems.map((e) => e.id), contains('humic_amino'));
      expect(report.tankBItems.map((e) => e.id), contains('h3po4'));
    });

    test('Lime + Urea is incompatible (NH3 volatilization) & isolates Lime',
        () {
      final report = service.evaluateMix(const ['lime', 'urea']);

      expect(report.overallLevel, equals(MixCompatibilityLevel.incompatible));
      expect(report.incompatiblePairs.length, equals(1));
      expect(report.incompatiblePairs.first.chemicalReasonVi, contains('NH₃'));
      expect(report.separateApplicationItems.map((e) => e.id), contains('lime'));
      expect(report.tankAItems.map((e) => e.id), contains('urea'));
    });

    test('Lime + Phosphate and Lime + Chelate are incompatible', () {
      final limeMkp = service.evaluateMix(const ['lime', 'mkp']);
      final limeChelate = service.evaluateMix(const ['lime', 'chelate_edta']);

      expect(limeMkp.overallLevel, equals(MixCompatibilityLevel.incompatible));
      expect(
        limeChelate.overallLevel,
        equals(MixCompatibilityLevel.incompatible),
      );
    });

    test('Caution pairs: Ca + NPK, H3PO4 + MgSO4/Chelate, Urea + Super Lan',
        () {
      final caNpk = service.evaluateMix(const ['ca_no3', 'npk_compound']);
      final acidMg = service.evaluateMix(const ['h3po4', 'mg_so4']);
      final acidChelate = service.evaluateMix(const ['h3po4', 'chelate_edta']);
      final ureaSuperLan = service.evaluateMix(const ['urea', 'super_lan']);

      expect(caNpk.overallLevel, equals(MixCompatibilityLevel.caution));
      expect(acidMg.overallLevel, equals(MixCompatibilityLevel.caution));
      expect(acidChelate.overallLevel, equals(MixCompatibilityLevel.caution));
      expect(ureaSuperLan.overallLevel, equals(MixCompatibilityLevel.caution));
    });

    test(
        'Multi-fertilizer A/B tank separation produces conflict-free Tank A and Tank B',
        () {
      final report = service.evaluateMix(
        const ['ca_no3', 'kno3', 'mkp', 'mg_so4', 'chelate_edta'],
      );

      expect(report.overallLevel, equals(MixCompatibilityLevel.incompatible));
      expect(
        report.tankAItems.map((e) => e.id),
        containsAll(const ['ca_no3', 'kno3']),
      );
      expect(
        report.tankBItems.map((e) => e.id),
        containsAll(const ['mkp', 'mg_so4', 'chelate_edta']),
      );

      // Verify zero incompatible conflicts inside Tank A and inside Tank B
      final tankAReport = service.evaluateItems(report.tankAItems);
      final tankBReport = service.evaluateItems(report.tankBItems);
      expect(tankAReport.incompatiblePairs, isEmpty);
      expect(tankBReport.incompatiblePairs, isEmpty);

      // Verify mixing order steps cover 70% water, pH, A/B split, dissolution, chelate, and 100% top-up
      expect(report.mixingOrderSteps.length, greaterThanOrEqualTo(5));
      expect(report.mixingOrderSteps.first, contains('70%'));
      expect(report.mixingOrderSteps.last, contains('100%'));
    });

    test('mapMarketFertilizerIds maps market fertilizers & home IDs accurately',
        () {
      const sampleLibrary = <MarketFertilizer>[
        MarketFertilizer(
          id: 'canxi_bo_calcinit',
          name: 'YaraLiva Calcinit / Canxi Bo',
          brand: 'Yara',
          npkLabel: '15.5% N + 26% CaO + Bo',
          nPct: 15.5,
          pPct: 0,
          kPct: 0,
          fertilizerType: 'Trung vi lượng',
          suitableStages: ['flowering'],
          usageGuide: '',
          priceRangeVnd: '',
          packUnit: 'kg',
          highlights: '',
        ),
        MarketFertilizer(
          id: 'dau_trau_16_16_8',
          name: 'Đầu Trâu NPK 16-16-8 + 13S',
          brand: 'Bình Điền',
          npkLabel: '16-16-8 + 13S',
          nPct: 16,
          pPct: 16,
          kPct: 8,
          fertilizerType: 'NPK Bón gốc',
          suitableStages: ['vegetative'],
          usageGuide: '',
          priceRangeVnd: '',
          packUnit: 'kg',
          highlights: '',
        ),
        MarketFertilizer(
          id: 'yaramila_complex',
          name: 'YaraMila Complex 12-11-18 + TE',
          brand: 'Yara',
          npkLabel: '12-11-18 + SOP',
          nPct: 12,
          pPct: 11,
          kPct: 18,
          fertilizerType: 'NPK Bón gốc',
          suitableStages: ['flowering'],
          usageGuide: '',
          priceRangeVnd: '',
          packUnit: 'kg',
          highlights: '',
        ),
        MarketFertilizer(
          id: 'huu_co_song_gianh',
          name: 'Phân Hữu Cơ Vi Sinh Sông Gianh',
          brand: 'Sông Gianh',
          npkLabel: 'Hữu cơ >= 20%',
          nPct: 2.5,
          pPct: 2.0,
          kPct: 2.0,
          fertilizerType: 'Hữu cơ',
          suitableStages: ['seedling'],
          usageGuide: '',
          priceRangeVnd: '',
          packUnit: 'kg',
          highlights: '',
        ),
      ];

      final mapped = service.mapMarketFertilizerIds(
        const [
          'canxi_bo_calcinit',
          'dau_trau_16_16_8',
          'yaramila_complex',
          'huu_co_song_gianh',
          'ure_46_0_0',
          'super_lan_0_16_0',
          'kali_do_kcl',
          'kali_trang_sop',
          'dap_18_46_0',
          'mkp_0_52_34',
          'kno3_13_0_46',
          'canxi_bo_calcinit', // duplicate should be deduplicated
        ],
        sampleLibrary,
      );

      expect(
        mapped,
        equals([
          'ca_no3',
          'npk_compound',
          'humic_amino',
          'urea',
          'super_lan',
          'kcl',
          'k2_so4',
          'dap',
          'mkp',
          'kno3',
        ]),
      );
    });
  });

  group('TankMixCheckerScreen — Widget Tests', () {
    testWidgets('renders cleanly and evaluates Ca + MgSO4 scenario on tap',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: PlantixTheme.lightTheme(),
          home: const TankMixCheckerScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Kiểm tra tương kỵ pha phân'), findsOneWidget);
      expect(find.text('Kịch bản kiểm tra nhanh'), findsOneWidget);

      // Tap quick scenario for Ca + MgSO4 precipitate error
      await tester.tap(find.text('Thử lỗi kết tủa (Ca + MgSO₄)'));
      await tester.pumpAndSettle();

      // Scroll down to see Verdict Banner, A/B Split, Pair Details, and Mixing Order
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('TƯƠNG KỴ — KHÔNG PHA CHUNG 1 BỒN'),
        300,
        scrollable: scrollable,
      );
      expect(find.text('TƯƠNG KỴ — KHÔNG PHA CHUNG 1 BỒN'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('BỒN A'),
        300,
        scrollable: scrollable,
      );
      expect(find.text('BỒN A'), findsOneWidget);
      expect(find.text('BỒN B'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Thứ tự hòa tan chuẩn'),
        300,
        scrollable: scrollable,
      );
      expect(find.text('Thứ tự hòa tan chuẩn'), findsOneWidget);
    });

    testWidgets('renders initialItemIds immediately with compatible banner',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          theme: PlantixTheme.lightTheme(),
          home: const TankMixCheckerScreen(
            initialItemIds: ['ca_no3', 'kno3'],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('AN TOÀN — CÓ THỂ PHA CHUNG'),
        300,
        scrollable: scrollable,
      );
      expect(find.text('AN TOÀN — CÓ THỂ PHA CHUNG'), findsOneWidget);
    });
  });
}
