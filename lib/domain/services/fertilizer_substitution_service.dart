import 'dart:math' as math;

import '../../core/utils/vietnamese_text.dart';
import '../../data/models/agri_models.dart';

/// Một loại phân bón có sẵn tại nhà (phân đơn, NPK phổ thông, phân thị trường VN hoặc tự nhập).
class HomeFertilizerOption {
  final String id;
  final String name;
  final String shortLabel;
  final double nPct;
  final double pPct;
  final double kPct;
  final double pricePerKgVnd;
  final String category;
  final bool containsChloride;
  final bool isCustom;
  final String? tankMixId;

  const HomeFertilizerOption({
    required this.id,
    required this.name,
    required this.shortLabel,
    required this.nPct,
    required this.pPct,
    required this.kPct,
    this.pricePerKgVnd = 18000.0,
    this.category = 'Phân phổ thông',
    this.containsChloride = false,
    this.isCustom = false,
    this.tankMixId,
  });

  /// Mã dùng khi chuyển sang công cụ Kiểm tra tương kỵ bồn pha (Tank-Mix).
  String get effectiveTankMixId => tankMixId ?? id;

  /// Nhãn tỷ lệ N-P-K gọn (vd: `46-0-0`, `16-16-8`, `15.5-0-0`).
  String get npkTag => '${_fmtPct(nPct)}-${_fmtPct(pPct)}-${_fmtPct(kPct)}';

  bool get hasAnyNutrient => nPct > 0 || pPct > 0 || kPct > 0;

  bool get isSingleNutrient {
    final count = (nPct > 0 ? 1 : 0) + (pPct > 0 ? 1 : 0) + (kPct > 0 ? 1 : 0);
    return count == 1;
  }

  /// Quy đổi một sản phẩm [MarketFertilizer] từ thư viện thị trường VN sang [HomeFertilizerOption].
  factory HomeFertilizerOption.fromMarketFertilizer(MarketFertilizer mf) {
    final norm = normalizeVietnamese(
      '${mf.id} ${mf.name} ${mf.npkLabel} ${mf.usageGuide} ${mf.highlights}',
    );
    final hasChloride = (norm.contains('kcl') ||
            norm.contains('kali do') ||
            norm.contains('clorua') ||
            norm.contains('mop')) &&
        !norm.contains('khong clo') &&
        !norm.contains('sop');

    final shortNpk = '${_fmtPct(mf.nPct)}-${_fmtPct(mf.pPct)}-${_fmtPct(mf.kPct)}';
    final cleanShortName = mf.name.length > 26
        ? '${mf.name.substring(0, 24).trim()}…'
        : mf.name;

    return HomeFertilizerOption(
      id: mf.id,
      name: mf.name,
      shortLabel: cleanShortName.contains(shortNpk)
          ? cleanShortName
          : '$cleanShortName ($shortNpk)',
      nPct: mf.nPct.clamp(0.0, 100.0),
      pPct: mf.pPct.clamp(0.0, 100.0),
      kPct: mf.kPct.clamp(0.0, 100.0),
      pricePerKgVnd: parseAveragePricePerKgVnd(
        mf.priceRangeVnd,
        packUnit: mf.packUnit,
      ),
      category: mf.fertilizerType.isNotEmpty ? mf.fertilizerType : 'Thị trường VN',
      containsChloride: hasChloride,
      isCustom: false,
      tankMixId: mf.id,
    );
  }

  /// Tạo nhanh công thức phân bón N-P-K% do người dùng tự nhập.
  factory HomeFertilizerOption.custom({
    String? id,
    required String name,
    required double nPct,
    required double pPct,
    required double kPct,
    double pricePerKgVnd = 20000.0,
    bool containsChloride = false,
  }) {
    final safeN = nPct.clamp(0.0, 100.0);
    final safeP = pPct.clamp(0.0, 100.0);
    final safeK = kPct.clamp(0.0, 100.0);
    final tag = '${_fmtPct(safeN)}-${_fmtPct(safeP)}-${_fmtPct(safeK)}';
    final trimmedName = name.trim().isEmpty ? 'Phân tự nhập $tag' : name.trim();
    return HomeFertilizerOption(
      id: id ?? 'custom_${tag}_${trimmedName.hashCode.abs()}',
      name: trimmedName,
      shortLabel: trimmedName.contains(tag) ? trimmedName : '$trimmedName ($tag)',
      nPct: safeN,
      pPct: safeP,
      kPct: safeK,
      pricePerKgVnd: pricePerKgVnd >= 0 ? pricePerKgVnd : 0.0,
      category: 'Tự nhập',
      containsChloride: containsChloride,
      isCustom: true,
    );
  }

  /// Phân tích chuỗi giá thị trường VN (vd: `"18.000 – 23.000 đ/kg"`, `"30.000 – 38.000 đ/hũ 100g"`)
  /// sang đơn giá trung bình (VND/kg).
  static double parseAveragePricePerKgVnd(
    String priceRangeVnd, {
    String packUnit = 'kg',
  }) {
    final cleaned = priceRangeVnd.replaceAll('.', '').replaceAll(',', '');
    final matches = RegExp(r'\d+').allMatches(cleaned).toList();
    if (matches.isEmpty) return 22000.0;

    final lower = normalizeVietnamese(priceRangeVnd);
    final unitMatch = RegExp(r'(\d+)\s*g\b').firstMatch(lower);
    double? packGrams;
    if (unitMatch != null) {
      packGrams = double.tryParse(unitMatch.group(1) ?? '');
    }

    final numbers = <double>[];
    for (final m in matches) {
      final val = double.tryParse(m.group(0) ?? '');
      if (val != null && val >= 1000) {
        numbers.add(val);
      }
    }
    if (numbers.isEmpty) return 22000.0;

    final avgPrice =
        numbers.reduce((a, b) => a + b) / numbers.length;

    if (packGrams != null && packGrams > 0 && packGrams < 1000) {
      return avgPrice * (1000.0 / packGrams);
    }
    if (packUnit.toLowerCase() == 'g' && !lower.contains('/kg')) {
      return avgPrice * 10.0; // mặc định hũ/gói 100g phổ biến ở VN
    }
    return avgPrice;
  }

  static String _fmtPct(double v) {
    if ((v - v.roundToDouble()).abs() < 0.05) {
      return v.round().toString();
    }
    return v.toStringAsFixed(1);
  }
}

/// Một bộ chọn nhanh (preset) các loại phân thường có sẵn tại nhà nông dân Việt Nam.
class HomeFertilizerPreset {
  final String id;
  final String label;
  final String subtitle;
  final List<String> fertilizerIds;

  const HomeFertilizerPreset({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.fertilizerIds,
  });
}

/// Khối lượng và chi phí ước tính cho từng loại phân trong phương án quy đổi.
class FertilizerDoseItem {
  final HomeFertilizerOption fertilizer;
  final double grams;
  final double estimatedCostVnd;

  const FertilizerDoseItem({
    required this.fertilizer,
    required this.grams,
    required this.estimatedCostVnd,
  });

  double get suppliedNGrams => grams * (fertilizer.nPct / 100.0);
  double get suppliedPGrams => grams * (fertilizer.pPct / 100.0);
  double get suppliedKGrams => grams * (fertilizer.kPct / 100.0);
}

/// Kết quả quy đổi & thay thế phân bón từ các loại phân sẵn có tại nhà.
class FertilizerSubstitutionPlan {
  final double targetNGrams;
  final double targetPGrams;
  final double targetKGrams;
  final List<FertilizerDoseItem> items;
  final double achievedNGrams;
  final double achievedPGrams;
  final double achievedKGrams;
  final double nMatchPct;
  final double pMatchPct;
  final double kMatchPct;
  final double overallAccuracyPct;
  final List<String> warnings;
  final double totalGrams;
  final double totalEstimatedCostVnd;
  final String mixingNote;

  const FertilizerSubstitutionPlan({
    required this.targetNGrams,
    required this.targetPGrams,
    required this.targetKGrams,
    required this.items,
    required this.achievedNGrams,
    required this.achievedPGrams,
    required this.achievedKGrams,
    required this.nMatchPct,
    required this.pMatchPct,
    required this.kMatchPct,
    required this.overallAccuracyPct,
    required this.warnings,
    required this.totalGrams,
    required this.totalEstimatedCostVnd,
    required this.mixingNote,
  });

  bool get hasWarnings => warnings.isNotEmpty;
  bool get isEmptyPlan => items.isEmpty;
}

/// Bộ giải Quy đổi & Thay thế Phân bón sẵn có tại nhà (100% nội bộ, 0đ ngoại tuyến).
///
/// Sử dụng thuật toán Bình phương tối thiểu không âm (Non-Negative Least Squares — NNLS)
/// bằng Projected Coordinate Descent (tối đa 800 vòng lặp có kiểm tra điều kiện KKT)
/// kết hợp chiếu đơn hình Euclidean (FISTA trên $\Delta_M$) khi có ngưỡng an toàn `maxTotalGrams`.
class FertilizerSubstitutionService {
  static const int maxPcdIterations = 800;
  static const int maxConstrainedIterations = 500;
  static const double _convergenceTol = 1e-8;
  static const double _minDisplayedGrams = 0.1;

  /// Danh sách phân đơn & phân NPK phổ thông thường có sẵn tại nhà nông dân Việt Nam.
  static const List<HomeFertilizerOption> standardHomeFertilizers = [
    HomeFertilizerOption(
      id: 'ure_46_0_0',
      name: 'Đạm Ure (46-0-0)',
      shortLabel: 'Ure 46-0-0',
      nPct: 46.0,
      pPct: 0.0,
      kPct: 0.0,
      pricePerKgVnd: 12500.0,
      category: 'Phân đơn',
      containsChloride: false,
    ),
    HomeFertilizerOption(
      id: 'super_lan_0_16_0',
      name: 'Super Lân Lâm Thao (0-16-0)',
      shortLabel: 'Super Lân 0-16-0',
      nPct: 0.0,
      pPct: 16.0,
      kPct: 0.0,
      pricePerKgVnd: 6500.0,
      category: 'Phân đơn',
      containsChloride: false,
    ),
    HomeFertilizerOption(
      id: 'kali_do_kcl',
      name: 'Kali đỏ KCl / MOP (0-0-60)',
      shortLabel: 'Kali đỏ KCl 0-0-60',
      nPct: 0.0,
      pPct: 0.0,
      kPct: 60.0,
      pricePerKgVnd: 16500.0,
      category: 'Phân đơn',
      containsChloride: true,
    ),
    HomeFertilizerOption(
      id: 'kali_trang_sop',
      name: 'Kali trắng SOP (0-0-50)',
      shortLabel: 'Kali trắng SOP 0-0-50',
      nPct: 0.0,
      pPct: 0.0,
      kPct: 50.0,
      pricePerKgVnd: 28000.0,
      category: 'Phân đơn',
      containsChloride: false,
    ),
    HomeFertilizerOption(
      id: 'dap_18_46_0',
      name: 'Phân DAP (18-46-0)',
      shortLabel: 'DAP 18-46-0',
      nPct: 18.0,
      pPct: 46.0,
      kPct: 0.0,
      pricePerKgVnd: 22000.0,
      category: 'Phân phức hợp',
      containsChloride: false,
    ),
    HomeFertilizerOption(
      id: 'npk_16_16_8',
      name: 'NPK 16-16-8 phổ thông',
      shortLabel: 'NPK 16-16-8',
      nPct: 16.0,
      pPct: 16.0,
      kPct: 8.0,
      pricePerKgVnd: 18000.0,
      category: 'NPK phổ thông',
      containsChloride: false,
    ),
    HomeFertilizerOption(
      id: 'npk_20_20_15',
      name: 'NPK 20-20-15 phổ thông',
      shortLabel: 'NPK 20-20-15',
      nPct: 20.0,
      pPct: 20.0,
      kPct: 15.0,
      pricePerKgVnd: 20500.0,
      category: 'NPK phổ thông',
      containsChloride: false,
    ),
    HomeFertilizerOption(
      id: 'npk_30_10_10',
      name: 'NPK 30-10-10 bón thúc lá',
      shortLabel: 'NPK 30-10-10',
      nPct: 30.0,
      pPct: 10.0,
      kPct: 10.0,
      pricePerKgVnd: 22500.0,
      category: 'NPK phổ thông',
      containsChloride: false,
    ),
    HomeFertilizerOption(
      id: 'mkp_0_52_34',
      name: 'MKP hòa tan (0-52-34)',
      shortLabel: 'MKP 0-52-34',
      nPct: 0.0,
      pPct: 52.0,
      kPct: 34.0,
      pricePerKgVnd: 58000.0,
      category: 'Hòa tan',
      containsChloride: false,
    ),
    HomeFertilizerOption(
      id: 'kno3_13_0_46',
      name: 'Kali Nitrat KNO₃ (13-0-46)',
      shortLabel: 'KNO₃ 13-0-46',
      nPct: 13.0,
      pPct: 0.0,
      kPct: 46.0,
      pricePerKgVnd: 42000.0,
      category: 'Hòa tan',
      containsChloride: false,
    ),
  ];

  /// Các tổ hợp chọn nhanh phổ biến để nông dân thử ngay chỉ với 1 chạm.
  static const List<HomeFertilizerPreset> quickPresets = [
    HomeFertilizerPreset(
      id: 'single_trio_kcl',
      label: 'Chỉ có phân đơn Ure + Lân + Kali',
      subtitle: 'Khớp chính xác 100% mọi tỷ lệ N-P-K',
      fertilizerIds: ['ure_46_0_0', 'super_lan_0_16_0', 'kali_do_kcl'],
    ),
    HomeFertilizerPreset(
      id: 'npk_16_16_8_kali',
      label: 'Có NPK 16-16-8 + Kali',
      subtitle: 'Tận dụng NPK quốc dân + bổ sung Kali',
      fertilizerIds: ['npk_16_16_8', 'kali_do_kcl'],
    ),
    HomeFertilizerPreset(
      id: 'single_trio_sop',
      label: 'Phân đơn không Clo (SOP)',
      subtitle: 'An toàn cho dâu tây, khoai tây, dưa lưới',
      fertilizerIds: ['ure_46_0_0', 'super_lan_0_16_0', 'kali_trang_sop'],
    ),
    HomeFertilizerPreset(
      id: 'npk_20_20_15_boost',
      label: 'NPK 20-20-15 + Ure + Kali',
      subtitle: 'Linh hoạt thúc thân lá hoặc nuôi trái',
      fertilizerIds: ['npk_20_20_15', 'ure_46_0_0', 'kali_do_kcl'],
    ),
    HomeFertilizerPreset(
      id: 'dap_ure_sop',
      label: 'DAP + Ure + Kali trắng',
      subtitle: 'Giàu Lân kích rễ & phân hóa mầm hoa',
      fertilizerIds: ['dap_18_46_0', 'ure_46_0_0', 'kali_trang_sop'],
    ),
  ];

  /// Nhóm cây trồng nhạy cảm với ion Clo (Cl⁻) có trong phân Kali đỏ (KCl).
  static const Map<String, String> _chlorideSensitiveCropKeywords = {
    'strawberry': 'Dâu tây',
    'dau tay': 'Dâu tây',
    'potato': 'Khoai tây',
    'khoai tay': 'Khoai tây',
    'sweet_potato': 'Khoai lang',
    'khoai lang': 'Khoai lang',
    'melon': 'Dưa lưới',
    'dua luoi': 'Dưa lưới',
    'tobacco': 'Thuốc lá',
    'thuoc la': 'Thuốc lá',
    'avocado': 'Bơ',
    'durian': 'Sầu riêng',
    'sau rieng': 'Sầu riêng',
  };

  const FertilizerSubstitutionService();

  /// Chuyển đổi danh sách phân thị trường VN từ `AgriLibraryController.fertilizers`.
  List<HomeFertilizerOption> fromMarketFertilizers(
    List<MarketFertilizer> marketFertilizers,
  ) {
    return marketFertilizers
        .where((mf) => mf.nPct > 0 || mf.pPct > 0 || mf.kPct > 0)
        .map(HomeFertilizerOption.fromMarketFertilizer)
        .toList();
  }

  /// Ghép danh sách phân chuẩn tại nhà với phân thị trường VN (tránh trùng ID).
  List<HomeFertilizerOption> buildCatalog(
    List<MarketFertilizer> marketFertilizers,
  ) {
    final seenIds = <String>{};
    final result = <HomeFertilizerOption>[];
    for (final opt in standardHomeFertilizers) {
      seenIds.add(opt.id);
      result.add(opt);
    }
    for (final mf in marketFertilizers) {
      if (seenIds.contains(mf.id)) continue;
      if (mf.nPct <= 0 && mf.pPct <= 0 && mf.kPct <= 0) continue;
      seenIds.add(mf.id);
      result.add(HomeFertilizerOption.fromMarketFertilizer(mf));
    }
    return result;
  }

  /// Trả về danh sách tên cây nhạy cảm Clo (nếu có) trong danh sách cây đang trồng.
  List<String> detectChlorideSensitiveCrops(List<String> cropNamesOrIds) {
    final detected = <String>{};
    for (final raw in cropNamesOrIds) {
      final norm = normalizeVietnamese(raw);
      if (norm.isEmpty) continue;
      for (final entry in _chlorideSensitiveCropKeywords.entries) {
        if (norm == entry.key || norm.contains(entry.key)) {
          detected.add(entry.value);
        }
      }
    }
    return detected.toList();
  }

  /// Giải bài toán Quy đổi & Thay thế phân bón bằng Non-Negative Least Squares (NNLS).
  ///
  /// - [targetNGrams], [targetPGrams], [targetKGrams]: nhu cầu N, P₂O₅, K₂O mục tiêu (gram).
  /// - [availableFertilizers]: các loại phân người dùng đang có sẵn tại nhà.
  /// - [maxTotalGrams]: ngưỡng an toàn tối đa cho tổng khối lượng phân (gram, tùy chọn).
  /// - [cropNamesOrIds]: tên hoặc mã cây trồng đang canh tác (dùng cảnh báo Clo cho dâu tây/khoai tây).
  FertilizerSubstitutionPlan solve({
    required double targetNGrams,
    required double targetPGrams,
    required double targetKGrams,
    required List<HomeFertilizerOption> availableFertilizers,
    double? maxTotalGrams,
    List<String> cropNamesOrIds = const [],
  }) {
    final tN = math.max(0.0, targetNGrams);
    final tP = math.max(0.0, targetPGrams);
    final tK = math.max(0.0, targetKGrams);
    final totalTarget = tN + tP + tK;

    // 1. Trường hợp biên: mục tiêu N-P-K đều bằng 0
    if (totalTarget <= 1e-9) {
      return const FertilizerSubstitutionPlan(
        targetNGrams: 0.0,
        targetPGrams: 0.0,
        targetKGrams: 0.0,
        items: [],
        achievedNGrams: 0.0,
        achievedPGrams: 0.0,
        achievedKGrams: 0.0,
        nMatchPct: 100.0,
        pMatchPct: 100.0,
        kMatchPct: 100.0,
        overallAccuracyPct: 100.0,
        warnings: [],
        totalGrams: 0.0,
        totalEstimatedCostVnd: 0.0,
        mixingNote:
            'Chưa có nhu cầu dinh dưỡng mục tiêu (> 0 g). Hãy chọn mảnh vườn hoặc nhập lượng N-P-K cần bón.',
      );
    }

    // Lọc danh sách phân hợp lệ (có ít nhất 1 thành phần N/P/K > 0)
    final validFerts = availableFertilizers
        .where((f) => f.hasAnyNutrient)
        .toList();

    if (validFerts.isEmpty) {
      final warnings = <String>[
        'Chưa chọn loại phân bón nào có hàm lượng N-P-K hợp lệ để tính quy đổi.',
      ];
      return FertilizerSubstitutionPlan(
        targetNGrams: _round1(tN),
        targetPGrams: _round1(tP),
        targetKGrams: _round1(tK),
        items: const [],
        achievedNGrams: 0.0,
        achievedPGrams: 0.0,
        achievedKGrams: 0.0,
        nMatchPct: tN > 0 ? 0.0 : 100.0,
        pMatchPct: tP > 0 ? 0.0 : 100.0,
        kMatchPct: tK > 0 ? 0.0 : 100.0,
        overallAccuracyPct: 0.0,
        warnings: warnings,
        totalGrams: 0.0,
        totalEstimatedCostVnd: 0.0,
        mixingNote:
            'Hãy chọn ít nhất 1 loại phân sẵn có tại nhà (vd: Ure, Super Lân, Kali hoặc NPK) để hệ thống tính khối lượng phối trộn.',
      );
    }

    final sensitiveCrops = detectChlorideSensitiveCrops(cropNamesOrIds);
    final hasSensitiveCrop = sensitiveCrops.isNotEmpty;

    // Ưu tiên phân không chứa Clo đứng trước khi có cây nhạy cảm Clo (tránh dùng KCl nếu đã có SOP)
    final orderedFerts = List<HomeFertilizerOption>.from(validFerts);
    if (hasSensitiveCrop) {
      orderedFerts.sort((a, b) {
        if (a.containsChloride != b.containsChloride) {
          return a.containsChloride ? 1 : -1;
        }
        return 0;
      });
    }

    final m = orderedFerts.length;
    final aN = List<double>.generate(m, (j) => orderedFerts[j].nPct / 100.0);
    final aP = List<double>.generate(m, (j) => orderedFerts[j].pPct / 100.0);
    final aK = List<double>.generate(m, (j) => orderedFerts[j].kPct / 100.0);

    // Trọng số Pearson chi-squared (w_i = 1 / max(b_i, floor)):
    // - Khi có nghiệm chính xác: trả về nghiệm chính xác 100% bất kể trọng số.
    // - Khi không thể khớp đồng thời (vd: NPK 16-16-8 cho mục tiêu ra hoa nhiều Lân):
    //   cân bằng sai số tương đối đối xứng, tránh dư Đạm quá mức.
    final meanTarget = math.max(1.0, totalTarget / 3.0);
    final wN = 1.0 / (tN > 1e-6 ? tN : meanTarget);
    final wP = 1.0 / (tP > 1e-6 ? tP : meanTarget);
    final wK = 1.0 / (tK > 1e-6 ? tK : meanTarget);

    // Đường chéo Hessian và hệ số hiệu chuẩn cực nhỏ để phá vỡ đồng hạng (collinear fertilizers)
    final diagBase = List<double>.generate(
      m,
      (j) => wN * aN[j] * aN[j] + wP * aP[j] * aP[j] + wK * aK[j] * aK[j],
    );
    final meanDiag = diagBase.reduce((a, b) => a + b) / m;
    final lambdaBase = math.max(1e-12, meanDiag * 1e-9);
    final lambdas = List<double>.generate(m, (j) {
      final f = orderedFerts[j];
      final priceFactor = (f.pricePerKgVnd / 50000.0).clamp(0.05, 3.0);
      final chloridePenalty = (hasSensitiveCrop && f.containsChloride) ? 50.0 : 1.0;
      return lambdaBase * (1.0 + 0.25 * priceFactor) * chloridePenalty;
    });

    // 2. Giải NNLS không ràng buộc tổng bằng Projected Coordinate Descent (tối đa 800 vòng)
    final x = _solvePcdNnls(
      aN: aN,
      aP: aP,
      aK: aK,
      tN: tN,
      tP: tP,
      tK: tK,
      wN: wN,
      wP: wP,
      wK: wK,
      lambdas: lambdas,
      diagBase: diagBase,
    );

    // 3. Áp dụng ngưỡng an toàn tổng khối lượng maxTotalGrams (nếu có) bằng FISTA chiếu đơn hình
    bool safetyCapTriggered = false;
    final double? safeCap =
        maxTotalGrams != null ? math.max(0.0, maxTotalGrams) : null;
    if (safeCap != null) {
      final unconstrainedSum = x.fold<double>(0.0, (s, v) => s + v);
      if (unconstrainedSum > safeCap + 1e-6) {
        safetyCapTriggered = true;
        final constrained = _solveSimplexConstrainedNnls(
          initialX: x,
          maxTotalGrams: safeCap,
          aN: aN,
          aP: aP,
          aK: aK,
          tN: tN,
          tP: tP,
          tK: tK,
          wN: wN,
          wP: wP,
          wK: wK,
          lambdas: lambdas,
          diagBase: diagBase,
        );
        for (int j = 0; j < m; j++) {
          x[j] = constrained[j];
        }
      }
    }

    // 4. Làm tròn sạch khối lượng (>= 0.0, giữ 1 chữ số thập phân) và đảm bảo không vượt maxTotalGrams
    final roundedGrams = List<double>.generate(m, (j) {
      final v = x[j] < _minDisplayedGrams ? 0.0 : _round1(x[j]);
      return math.max(0.0, v);
    });

    if (safeCap != null) {
      double roundedSum = roundedGrams.fold<double>(0.0, (s, v) => s + v);
      if (roundedSum > safeCap) {
        var excess = roundedSum - safeCap;
        // Giảm phần dư làm tròn từ mục có khối lượng lớn nhất để luôn <= safeCap
        final indices = List<int>.generate(m, (i) => i)
          ..sort((a, b) => roundedGrams[b].compareTo(roundedGrams[a]));
        for (final idx in indices) {
          if (excess <= 1e-9) break;
          final cut = math.min(roundedGrams[idx], excess);
          roundedGrams[idx] = math.max(0.0, _floor1(roundedGrams[idx] - cut));
          roundedSum = roundedGrams.fold<double>(0.0, (s, v) => s + v);
          excess = math.max(0.0, roundedSum - safeCap);
        }
      }
    }

    // 5. Tạo danh sách kết quả liều lượng (chỉ giữ phân có khối lượng > 0)
    final items = <FertilizerDoseItem>[];
    for (int j = 0; j < m; j++) {
      final g = roundedGrams[j];
      if (g < _minDisplayedGrams) continue;
      final fert = orderedFerts[j];
      final cost = (g / 1000.0) * fert.pricePerKgVnd;
      items.add(
        FertilizerDoseItem(
          fertilizer: fert,
          grams: g,
          estimatedCostVnd: cost.roundToDouble(),
        ),
      );
    }
    items.sort((a, b) => b.grams.compareTo(a.grams));

    // 6. Tính ngược lượng N-P-K thực đạt từ các liều lượng đã làm tròn
    double achN = 0.0;
    double achP = 0.0;
    double achK = 0.0;
    double totalG = 0.0;
    double totalCost = 0.0;
    for (final item in items) {
      achN += item.suppliedNGrams;
      achP += item.suppliedPGrams;
      achK += item.suppliedKGrams;
      totalG += item.grams;
      totalCost += item.estimatedCostVnd;
    }
    achN = _round1(achN);
    achP = _round1(achP);
    achK = _round1(achK);
    totalG = _round1(totalG);
    totalCost = totalCost.roundToDouble();

    final nMatch = _computeElementMatchPct(tN, achN);
    final pMatch = _computeElementMatchPct(tP, achP);
    final kMatch = _computeElementMatchPct(tK, achK);
    final overallAcc = _computeOverallAccuracyPct(
      tN: tN,
      tP: tP,
      tK: tK,
      achN: achN,
      achP: achP,
      achK: achK,
    );

    // 7. Tổng hợp cảnh báo nông học & an toàn
    final warnings = _buildWarnings(
      tN: tN,
      tP: tP,
      tK: tK,
      achN: achN,
      achP: achP,
      achK: achK,
      nMatch: nMatch,
      pMatch: pMatch,
      kMatch: kMatch,
      availableFertilizers: orderedFerts,
      items: items,
      sensitiveCrops: sensitiveCrops,
      safetyCapTriggered: safetyCapTriggered,
      maxTotalGrams: safeCap,
    );

    // 8. Ghi chú pha trộn & kỹ thuật bón thực tế bằng tiếng Việt
    final mixingNote = _buildMixingNote(
      items: items,
      totalGrams: totalG,
      overallAccuracyPct: overallAcc,
      hasWarnings: warnings.isNotEmpty,
    );

    return FertilizerSubstitutionPlan(
      targetNGrams: _round1(tN),
      targetPGrams: _round1(tP),
      targetKGrams: _round1(tK),
      items: items,
      achievedNGrams: achN,
      achievedPGrams: achP,
      achievedKGrams: achK,
      nMatchPct: nMatch,
      pMatchPct: pMatch,
      kMatchPct: kMatch,
      overallAccuracyPct: overallAcc,
      warnings: warnings,
      totalGrams: totalG,
      totalEstimatedCostVnd: totalCost,
      mixingNote: mixingNote,
    );
  }

  /// Projected Coordinate Descent cho bài toán NNLS có trọng số (đảm bảo x_j >= 0).
  List<double> _solvePcdNnls({
    required List<double> aN,
    required List<double> aP,
    required List<double> aK,
    required double tN,
    required double tP,
    required double tK,
    required double wN,
    required double wP,
    required double wK,
    required List<double> lambdas,
    required List<double> diagBase,
  }) {
    final m = aN.length;
    final x = List<double>.filled(m, 0.0);
    // Phần dư r = A*x - b
    double rN = -tN;
    double rP = -tP;
    double rK = -tK;

    for (int iter = 0; iter < maxPcdIterations; iter++) {
      double maxStep = 0.0;
      for (int j = 0; j < m; j++) {
        final denom = diagBase[j] + lambdas[j];
        if (denom <= 1e-18) continue;

        final grad =
            wN * aN[j] * rN + wP * aP[j] * rP + wK * aK[j] * rK + lambdas[j] * x[j];
        final next = math.max(0.0, x[j] - grad / denom);
        final delta = next - x[j];
        if (delta.abs() > 0.0) {
          x[j] = next;
          rN += aN[j] * delta;
          rP += aP[j] * delta;
          rK += aK[j] * delta;
          if (delta.abs() > maxStep) {
            maxStep = delta.abs();
          }
        }
      }

      // Kiểm tra hội tụ KKT sau tối thiểu 160 vòng lặp (hoặc khi đã hội tụ tuyệt đối)
      if (iter >= 159 && maxStep < _convergenceTol) {
        bool kktSatisfied = true;
        for (int j = 0; j < m; j++) {
          final grad =
              wN * aN[j] * rN + wP * aP[j] * rP + wK * aK[j] * rK + lambdas[j] * x[j];
          if (x[j] > 1e-9 && grad.abs() > 1e-6) {
            kktSatisfied = false;
            break;
          }
          if (x[j] <= 1e-9 && grad < -1e-6) {
            kktSatisfied = false;
            break;
          }
        }
        if (kktSatisfied) break;
      }
    }
    return x;
  }

  /// Giải NNLS có ràng buộc tổng `sum(x) <= maxTotalGrams` bằng FISTA + chiếu đơn hình Euclidean.
  List<double> _solveSimplexConstrainedNnls({
    required List<double> initialX,
    required double maxTotalGrams,
    required List<double> aN,
    required List<double> aP,
    required List<double> aK,
    required double tN,
    required double tP,
    required double tK,
    required double wN,
    required double wP,
    required double wK,
    required List<double> lambdas,
    required List<double> diagBase,
  }) {
    final m = initialX.length;
    if (maxTotalGrams <= 0.0) {
      return List<double>.filled(m, 0.0);
    }

    // Cận trên Lipschitz L >= lambda_max(A^T W A + Lambda)
    double lip = 0.0;
    for (int j = 0; j < m; j++) {
      lip += diagBase[j] + lambdas[j];
    }
    if (lip <= 1e-18) return List<double>.filled(m, 0.0);
    final stepSize = 1.0 / lip;

    final initSum = initialX.fold<double>(0.0, (s, v) => s + v);
    var x = List<double>.generate(
      m,
      (j) => initSum > 0 ? (initialX[j] * maxTotalGrams / initSum) : 0.0,
    );
    final y = List<double>.from(x);
    double tParam = 1.0;

    for (int iter = 0; iter < maxConstrainedIterations; iter++) {
      double rN = -tN;
      double rP = -tP;
      double rK = -tK;
      for (int j = 0; j < m; j++) {
        rN += aN[j] * y[j];
        rP += aP[j] * y[j];
        rK += aK[j] * y[j];
      }

      final candidate = List<double>.generate(m, (j) {
        final grad =
            wN * aN[j] * rN + wP * aP[j] * rP + wK * aK[j] * rK + lambdas[j] * y[j];
        return y[j] - stepSize * grad;
      });

      final nextX = _projectOntoL1BallPositive(candidate, maxTotalGrams);

      double maxDiff = 0.0;
      for (int j = 0; j < m; j++) {
        final d = (nextX[j] - x[j]).abs();
        if (d > maxDiff) maxDiff = d;
      }

      final nextT = 0.5 * (1.0 + math.sqrt(1.0 + 4.0 * tParam * tParam));
      final beta = (tParam - 1.0) / nextT;
      for (int j = 0; j < m; j++) {
        y[j] = nextX[j] + beta * (nextX[j] - x[j]);
      }
      x = nextX;
      tParam = nextT;

      if (iter >= 50 && maxDiff < _convergenceTol) {
        break;
      }
    }
    return x;
  }

  /// Chiếu chính xác (Euclidean projection, thuật toán Duchi) lên tập `{x >= 0 : sum(x) <= cap}`.
  List<double> _projectOntoL1BallPositive(List<double> v, double cap) {
    final m = v.length;
    final pos = List<double>.generate(m, (i) => math.max(0.0, v[i]));
    final sumPos = pos.fold<double>(0.0, (s, e) => s + e);
    if (sumPos <= cap) return pos;

    final sorted = List<double>.from(v)..sort((a, b) => b.compareTo(a));
    double cumSum = 0.0;
    int rho = 0;
    for (int i = 0; i < m; i++) {
      cumSum += sorted[i];
      final thresh = (cumSum - cap) / (i + 1);
      if (sorted[i] - thresh > 0.0) {
        rho = i;
      }
    }
    double sumRho = 0.0;
    for (int i = 0; i <= rho; i++) {
      sumRho += sorted[i];
    }
    final theta = (sumRho - cap) / (rho + 1);
    return List<double>.generate(m, (i) => math.max(0.0, v[i] - theta));
  }

  double _computeElementMatchPct(double target, double achieved) {
    if (target <= 1e-6) {
      return achieved <= 1e-6 ? 100.0 : 100.0;
    }
    return _round1((achieved / target) * 100.0);
  }

  double _computeOverallAccuracyPct({
    required double tN,
    required double tP,
    required double tK,
    required double achN,
    required double achP,
    required double achK,
  }) {
    final totalTarget = tN + tP + tK;
    if (totalTarget <= 1e-6) return 100.0;

    final activeAccuracies = <double>[];
    double unwantedExcessGrams = 0.0;

    void evaluate(double target, double achieved) {
      if (target > 1e-6) {
        final relErr = (achieved - target).abs() / target;
        activeAccuracies.add(math.max(0.0, 1.0 - relErr) * 100.0);
      } else if (achieved > 1e-6) {
        unwantedExcessGrams += achieved;
      }
    }

    evaluate(tN, achN);
    evaluate(tP, achP);
    evaluate(tK, achK);

    final baseAcc = activeAccuracies.isEmpty
        ? 100.0
        : activeAccuracies.reduce((a, b) => a + b) / activeAccuracies.length;
    final excessPenalty =
        math.min(50.0, (unwantedExcessGrams / totalTarget) * 100.0);

    return _round1((baseAcc - excessPenalty).clamp(0.0, 100.0));
  }

  List<String> _buildWarnings({
    required double tN,
    required double tP,
    required double tK,
    required double achN,
    required double achP,
    required double achK,
    required double nMatch,
    required double pMatch,
    required double kMatch,
    required List<HomeFertilizerOption> availableFertilizers,
    required List<FertilizerDoseItem> items,
    required List<String> sensitiveCrops,
    required bool safetyCapTriggered,
    required double? maxTotalGrams,
  }) {
    final warnings = <String>[];
    final hasAnyN = availableFertilizers.any((f) => f.nPct > 0);
    final hasAnyP = availableFertilizers.any((f) => f.pPct > 0);
    final hasAnyK = availableFertilizers.any((f) => f.kPct > 0);

    // 1. Cảnh báo thiếu nguyên tố không thể bù do không có loại phân nào chứa chất đó
    if (tN > 0 && !hasAnyN) {
      warnings.add(
        'Không thể bù Đạm (N): các loại phân đã chọn không chứa N (cần thêm Đạm Ure 46-0-0, DAP hoặc NPK).',
      );
    }
    if (tP > 0 && !hasAnyP) {
      warnings.add(
        'Không thể bù Lân (P₂O₅): các loại phân đã chọn không chứa Lân (cần thêm Super Lân 0-16-0, DAP hoặc MKP).',
      );
    }
    if (tK > 0 && !hasAnyK) {
      warnings.add(
        'Không thể bù Kali (K₂O): các loại phân đã chọn không chứa Kali (cần thêm Kali đỏ KCl, Kali trắng SOP hoặc MKP).',
      );
    }

    // 2. Cảnh báo vượt ngưỡng > +20% (dư Đạm / Lân / Kali)
    if (tN > 0 && nMatch > 120.0) {
      warnings.add(
        'Dư Đạm (N) +${(nMatch - 100.0).round()}% so với mục tiêu — dễ làm cây vống thân, mềm lá và thu hút sâu rầy.',
      );
    }
    if (tP > 0 && pMatch > 120.0) {
      warnings.add(
        'Dư Lân (P₂O₅) +${(pMatch - 100.0).round()}% so với mục tiêu — có thể cản trở cây hấp thu vi lượng Kẽm (Zn) và Sắt (Fe).',
      );
    }
    if (tK > 0 && kMatch > 120.0) {
      warnings.add(
        'Dư Kali (K₂O) +${(kMatch - 100.0).round()}% so với mục tiêu — có thể cạnh tranh hấp thu Canxi (Ca) và Magie (Mg).',
      );
    }

    // Cảnh báo hụt đáng kể (< 80%) dù có phân chứa nguyên tố đó (do xung đột tỷ lệ hoặc giới hạn tổng)
    if (tN > 0 && hasAnyN && nMatch < 80.0) {
      warnings.add(
        'Hụt Đạm (N) -${(100.0 - nMatch).round()}% so với mục tiêu — nên bổ sung thêm phân đơn Ure 46-0-0 để cân chỉnh.',
      );
    }
    if (tP > 0 && hasAnyP && pMatch < 80.0) {
      warnings.add(
        'Hụt Lân (P₂O₅) -${(100.0 - pMatch).round()}% so với mục tiêu — nên bổ sung thêm Super Lân hoặc DAP để đạt đủ Lân.',
      );
    }
    if (tK > 0 && hasAnyK && kMatch < 80.0) {
      warnings.add(
        'Hụt Kali (K₂O) -${(100.0 - kMatch).round()}% so với mục tiêu — nên bổ sung thêm phân Kali đơn (SOP/KCl).',
      );
    }

    // Cảnh báo phát sinh thêm nguyên tố khi mục tiêu = 0
    if (tN <= 0 && achN >= 5.0) {
      warnings.add(
        'Phát sinh thêm ${achN.toStringAsFixed(1)} g Đạm (N) ngoài mục tiêu do dùng phân hỗn hợp NPK.',
      );
    }
    if (tP <= 0 && achP >= 5.0) {
      warnings.add(
        'Phát sinh thêm ${achP.toStringAsFixed(1)} g Lân (P₂O₅) ngoài mục tiêu do dùng phân hỗn hợp.',
      );
    }
    if (tK <= 0 && achK >= 5.0) {
      warnings.add(
        'Phát sinh thêm ${achK.toStringAsFixed(1)} g Kali (K₂O) ngoài mục tiêu do dùng phân hỗn hợp.',
      );
    }

    // 3. Cảnh báo Clo (Cl⁻) khi dùng Kali đỏ KCl
    final usedChloride = items.any((i) => i.fertilizer.containsChloride);
    if (usedChloride) {
      if (sensitiveCrops.isNotEmpty) {
        warnings.add(
          'Cảnh báo Clo (Cl⁻): Kali đỏ (KCl) dễ gây cháy rễ và giảm chất lượng quả/củ trên ${sensitiveCrops.join(', ')}. Khuyến nghị đổi sang Kali trắng SOP (0-0-50) hoặc KNO₃.',
        );
      } else {
        warnings.add(
          'Lưu ý Clo (Cl⁻): Công thức có sử dụng Kali đỏ (KCl). Tránh bón cho cây nhạy cảm Clo như dâu tây, khoai tây — nên thay bằng Kali trắng SOP (0-0-50).',
        );
      }
    }

    // 4. Cảnh báo đã kích hoạt giới hạn an toàn maxTotalGrams
    if (safetyCapTriggered && maxTotalGrams != null) {
      warnings.add(
        'Đã giới hạn tổng lượng phân ở ngưỡng an toàn ${formatGrams(maxTotalGrams)} theo mức tối đa bạn đặt.',
      );
    }

    return warnings;
  }

  String _buildMixingNote({
    required List<FertilizerDoseItem> items,
    required double totalGrams,
    required double overallAccuracyPct,
    required bool hasWarnings,
  }) {
    if (items.isEmpty) {
      return 'Không có loại phân phù hợp để phối trộn cho mục tiêu hiện tại. Hãy chọn thêm phân đơn (Ure, Super Lân, Kali) hoặc NPK.';
    }

    final ids = items.map((e) => normalizeVietnamese('${e.fertilizer.id} ${e.fertilizer.name}')).toList();
    final hasUrea = ids.any((s) => s.contains('ure') || s.contains('urea'));
    final hasSuperLan = ids.any((s) => s.contains('super') && s.contains('lan'));
    final hasCalcium = ids.any((s) => s.contains('canxi') || s.contains('calcinit'));
    final hasPhosphateOrSulfate = items.any(
      (i) => i.fertilizer.pPct > 0 || normalizeVietnamese(i.fertilizer.name).contains('sop'),
    );

    if (hasCalcium && hasPhosphateOrSulfate) {
      return 'Phát hiện phân Canxi đi cùng nguồn Lân/Sunfat: KHÔNG pha chung 1 bồn đặc vì sẽ kết tủa tắc béc. Hãy tách Bồn A/B và kiểm tra nhanh bằng công cụ Tương kỵ bồn pha.';
    }
    if (hasUrea && hasSuperLan) {
      return 'Tổng ${formatGrams(totalGrams)}: Không trộn khô Ure với Super Lân để qua đêm vì dễ hút ẩm chảy nước; hãy trộn ngay trước khi bón gốc hoặc hòa tan tưới riêng, tưới đẫm nước sau bón.';
    }
    if (overallAccuracyPct >= 95.0 && !hasWarnings) {
      return 'Công thức khớp tối ưu (${overallAccuracyPct.toStringAsFixed(0)}%, tổng ${formatGrams(totalGrams)}). Cân đúng từng loại, bón cách gốc 8–10 cm hoặc hòa tan tưới vào sáng sớm/chiều mát.';
    }
    return 'Tổng lượng phối trộn ${formatGrams(totalGrams)} (độ khớp ${overallAccuracyPct.toStringAsFixed(0)}%). Nên chia làm 2 lần bón cách nhau 7–10 ngày để rễ hấp thu đều và tránh sốc muối EC.';
  }

  /// Định dạng khối lượng gọn gàng (gram hoặc kg kèm gram).
  static String formatGrams(double grams) {
    if (grams >= 1000.0) {
      final kg = grams / 1000.0;
      return '${kg.toStringAsFixed(2)} kg (${grams.toStringAsFixed(0)} g)';
    }
    if ((grams - grams.roundToDouble()).abs() < 0.05) {
      return '${grams.round()} g';
    }
    return '${grams.toStringAsFixed(1)} g';
  }

  /// Định dạng tiền tệ VND có dấu chấm phân cách hàng nghìn (vd: `24.500 đ`).
  static String formatVnd(double vnd) {
    final rounded = vnd.round();
    final negative = rounded < 0;
    final digits = rounded.abs().toString();
    final buf = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;
      if (i > 0 && remaining % 3 == 0) {
        buf.write('.');
      }
      buf.write(digits[i]);
    }
    return '${negative ? '-' : ''}${buf.toString()} đ';
  }

  static double _round1(double v) => (v * 10.0).round() / 10.0;
  static double _floor1(double v) => (v * 10.0).floor() / 10.0;
}
