import '../../core/utils/vietnamese_text.dart';
import '../../data/models/agri_models.dart';

/// Nhóm hóa học chuẩn của phân bón và chế phẩm hòa tan trong hệ thống châm phân (fertigation / tank-mix).
enum MixChemicalGroup {
  calciumNitrate('Nhóm Canxi Nitrat', 'Đa - Trung lượng'),
  sulfate('Nhóm Sunfat (SO₄²⁻)', 'Đa - Trung lượng'),
  phosphate('Nhóm Photphat (PO₄³⁻)', 'Lân & NPK hòa tan'),
  npkCompound('Nhóm NPK Hỗn hợp', 'Lân & NPK hòa tan'),
  urea('Nhóm Đạm Ure', 'Đạm & Kali đơn'),
  potassiumNitrate('Nhóm Kali Nitrat', 'Đạm & Kali đơn'),
  potassiumChloride('Nhóm Kali Clorua', 'Đạm & Kali đơn'),
  acidPhosphoric('Axit Photphoric (H₃PO₄)', 'Axit & Chỉnh pH'),
  acidNitric('Axit Nitric (HNO₃)', 'Axit & Chỉnh pH'),
  chelateMicro('Vi lượng Chelate EDTA', 'Vi lượng & Hữu cơ'),
  organicHumic('Hữu cơ Humic / Amino', 'Vi lượng & Hữu cơ'),
  limeAlkaline('Vôi / Kiềm mạnh', 'Axit & Chỉnh pH');

  final String labelVi;
  final String categoryVi;

  const MixChemicalGroup(this.labelVi, this.categoryVi);
}

/// Mức độ tương thích khi pha chung trong cùng một bồn hòa tan / bình phun.
enum MixCompatibilityLevel {
  compatible('An toàn — Có thể pha chung', 'An toàn'),
  caution('Thận trọng — Pha loãng riêng & kiểm soát pH', 'Thận trọng'),
  incompatible('Tương kỵ — Kết tủa / Tắc béc', 'Tương kỵ');

  final String labelVi;
  final String shortBadgeVi;

  const MixCompatibilityLevel(this.labelVi, this.shortBadgeVi);
}

/// Một loại phân bón / chế phẩm chuẩn trong danh mục kiểm tra tương kỵ bồn pha tại Việt Nam.
class TankMixItem {
  final String id;
  final String nameVi;
  final String shortName;
  final String formula;
  final String npkHint;
  final MixChemicalGroup group;
  final String category;
  final String solubilityNote;

  /// Thứ tự ưu tiên hòa tan (nhỏ hơn hòa trước: axit loãng -> muối khó tan -> muối dễ tan -> Ure -> Chelate -> Humic).
  final int dissolutionPriority;
  final String emoji;

  const TankMixItem({
    required this.id,
    required this.nameVi,
    required this.shortName,
    required this.formula,
    required this.npkHint,
    required this.group,
    required this.category,
    required this.solubilityNote,
    required this.dissolutionPriority,
    required this.emoji,
  });
}

/// Kịch bản kiểm tra nhanh giúp nông dân xem ngay ví dụ pha chuẩn hoặc lỗi kết tủa thường gặp.
class TankMixPresetScenario {
  final String id;
  final String title;
  final String subtitle;
  final List<String> itemIds;
  final MixCompatibilityLevel expectedLevel;

  const TankMixPresetScenario({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.itemIds,
    required this.expectedLevel,
  });
}

/// Kết quả đánh giá tương thích cho từng cặp phân bón (A, B).
class TankMixPairResult {
  final TankMixItem itemA;
  final TankMixItem itemB;
  final MixCompatibilityLevel level;
  final String chemicalReasonVi;
  final String recommendationVi;
  final String? reactionTag;

  const TankMixPairResult({
    required this.itemA,
    required this.itemB,
    required this.level,
    required this.chemicalReasonVi,
    required this.recommendationVi,
    this.reactionTag,
  });
}

/// Báo cáo phân tích tương kỵ tổng thể + kế hoạch tách Bồn A / Bồn B + thứ tự hòa tan chuẩn.
class TankMixReport {
  final List<TankMixItem> selectedItems;
  final MixCompatibilityLevel overallLevel;
  final List<TankMixPairResult> pairResults;
  final List<TankMixItem> tankAItems;
  final List<TankMixItem> tankBItems;
  final List<TankMixItem> separateApplicationItems;
  final List<String> mixingOrderSteps;
  final String summaryHeadlineVi;
  final String summaryDetailVi;

  const TankMixReport({
    required this.selectedItems,
    required this.overallLevel,
    required this.pairResults,
    required this.tankAItems,
    required this.tankBItems,
    required this.separateApplicationItems,
    required this.mixingOrderSteps,
    required this.summaryHeadlineVi,
    required this.summaryDetailVi,
  });

  List<TankMixPairResult> get incompatiblePairs => pairResults
      .where((p) => p.level == MixCompatibilityLevel.incompatible)
      .toList();

  List<TankMixPairResult> get cautionPairs => pairResults
      .where((p) => p.level == MixCompatibilityLevel.caution)
      .toList();

  List<TankMixPairResult> get compatiblePairs => pairResults
      .where((p) => p.level == MixCompatibilityLevel.compatible)
      .toList();

  bool get requiresTankSplit =>
      overallLevel == MixCompatibilityLevel.incompatible ||
      separateApplicationItems.isNotEmpty ||
      (tankAItems.isNotEmpty && tankBItems.isNotEmpty);
}

/// Bộ máy hóa học nông nghiệp thuần túy (0đ offline) kiểm tra tương kỵ khi pha chung phân bón
/// và tự động đề xuất sơ đồ tách Bồn A / Bồn B cho hệ thống Bồn trộn 100 / tưới nhỏ giọt Mầm Xanh.
class TankMixCompatibilityService {
  const TankMixCompatibilityService();

  /// Thứ tự hiển thị các nhóm danh mục trên giao diện.
  static const List<String> categories = [
    'Đa - Trung lượng',
    'Lân & NPK hòa tan',
    'Đạm & Kali đơn',
    'Vi lượng & Hữu cơ',
    'Axit & Chỉnh pH',
  ];

  /// Danh mục 16 loại phân bón / chế phẩm pha bồn phổ biến tại Việt Nam (phủ đủ 12 nhóm hóa học).
  static const List<TankMixItem> catalog = [
    TankMixItem(
      id: 'ca_no3',
      nameVi: 'Canxi Nitrat Ca(NO₃)₂',
      shortName: 'Canxi Nitrat',
      formula: 'Ca(NO₃)₂',
      npkHint: '15.5-0-0 + 26% CaO',
      group: MixChemicalGroup.calciumNitrate,
      category: 'Đa - Trung lượng',
      solubilityNote:
          'Tan rất tốt (~1.200 g/L), hút ẩm mạnh; luôn ưu tiên đặt tại Bồn A.',
      dissolutionPriority: 5,
      emoji: '🦴',
    ),
    TankMixItem(
      id: 'mg_so4',
      nameVi: 'Magie Sunfat MgSO₄',
      shortName: 'Magie Sunfat',
      formula: 'MgSO₄·7H₂O',
      npkHint: '9.6% Mg + 13% S',
      group: MixChemicalGroup.sulfate,
      category: 'Đa - Trung lượng',
      solubilityNote:
          'Tan tốt (~700 g/L), bổ sung diệp lục; đặt tại Bồn B, tránh xa Canxi.',
      dissolutionPriority: 4,
      emoji: '🧂',
    ),
    TankMixItem(
      id: 'k2_so4',
      nameVi: 'Kali Sunfat (SOP)',
      shortName: 'Kali Trắng SOP',
      formula: 'K₂SO₄',
      npkHint: '0-0-50 + 18% S',
      group: MixChemicalGroup.sulfate,
      category: 'Đa - Trung lượng',
      solubilityNote:
          'Độ tan thấp (~110 g/L), cần hòa tan sớm và khuấy kỹ trong nước sạch ở Bồn B.',
      dissolutionPriority: 2,
      emoji: '⚪',
    ),
    TankMixItem(
      id: 'mkp',
      nameVi: 'MKP 0-52-34',
      shortName: 'MKP 0-52-34',
      formula: 'KH₂PO₄',
      npkHint: '0-52-34',
      group: MixChemicalGroup.phosphate,
      category: 'Lân & NPK hòa tan',
      solubilityNote:
          'Tan vừa (~230 g/L), giúp phân hóa mầm hoa và tạo ngọt; luôn đặt tại Bồn B.',
      dissolutionPriority: 3,
      emoji: '🌸',
    ),
    TankMixItem(
      id: 'map',
      nameVi: 'MAP 12-61-0',
      shortName: 'MAP 12-61-0',
      formula: 'NH₄H₂PO₄',
      npkHint: '12-61-0',
      group: MixChemicalGroup.phosphate,
      category: 'Lân & NPK hòa tan',
      solubilityNote:
          'Tan tốt (~370 g/L), dung dịch hơi chua nhẹ (~pH 4.5); đặt tại Bồn B.',
      dissolutionPriority: 3,
      emoji: '🌱',
    ),
    TankMixItem(
      id: 'dap',
      nameVi: 'DAP 18-46-0',
      shortName: 'DAP 18-46-0',
      formula: '(NH₄)₂HPO₄',
      npkHint: '18-46-0',
      group: MixChemicalGroup.phosphate,
      category: 'Lân & NPK hòa tan',
      solubilityNote:
          'Làm tăng pH dung dịch (~7.8–8.0) và dễ có cặn tạp chất nếu không phải loại hòa tan.',
      dissolutionPriority: 3,
      emoji: '🌾',
    ),
    TankMixItem(
      id: 'super_lan',
      nameVi: 'Super Lân',
      shortName: 'Super Lân',
      formula: 'Ca(H₂PO₄)₂',
      npkHint: '0-16-0',
      group: MixChemicalGroup.phosphate,
      category: 'Lân & NPK hòa tan',
      solubilityNote:
          'Chứa nhiều bã thạch cao không tan; nếu tưới nhỏ giọt cần ngâm gạn lọc kỹ cặn.',
      dissolutionPriority: 2,
      emoji: '🪨',
    ),
    TankMixItem(
      id: 'npk_compound',
      nameVi: 'NPK Hỗn hợp hòa tan',
      shortName: 'NPK Hỗn hợp',
      formula: 'NPK + TE',
      npkHint: '16-16-8 / 20-20-15 / 30-10-10',
      group: MixChemicalGroup.npkCompound,
      category: 'Lân & NPK hòa tan',
      solubilityNote:
          'Chứa đồng thời N, P₂O₅ và thường có gốc S; chỉ pha loãng và kiểm tra cặn lọc.',
      dissolutionPriority: 3,
      emoji: '🧪',
    ),
    TankMixItem(
      id: 'urea',
      nameVi: 'Đạm Ure 46-0-0',
      shortName: 'Đạm Ure',
      formula: 'CO(NH₂)₂',
      npkHint: '46-0-0',
      group: MixChemicalGroup.urea,
      category: 'Đạm & Kali đơn',
      solubilityNote:
          'Tan rất nhanh (~1.080 g/L) nhưng thu nhiệt làm lạnh nước, nên cho sau muối khó tan.',
      dissolutionPriority: 6,
      emoji: '💧',
    ),
    TankMixItem(
      id: 'kno3',
      nameVi: 'Kali Nitrat KNO₃',
      shortName: 'Kali Nitrat',
      formula: 'KNO₃',
      npkHint: '13-0-46',
      group: MixChemicalGroup.potassiumNitrate,
      category: 'Đạm & Kali đơn',
      solubilityNote:
          'Tan tốt (~316 g/L), trung tính tương thích tốt cả Bồn A và Bồn B.',
      dissolutionPriority: 4,
      emoji: '✨',
    ),
    TankMixItem(
      id: 'kcl',
      nameVi: 'Kali Đỏ KCl (MOP)',
      shortName: 'Kali Đỏ KCl',
      formula: 'KCl',
      npkHint: '0-0-60',
      group: MixChemicalGroup.potassiumChloride,
      category: 'Đạm & Kali đơn',
      solubilityNote:
          'Tan tốt (~340 g/L); lưu ý hạn chế dùng cho cây nhạy Clo như dâu tây, khoai tây.',
      dissolutionPriority: 4,
      emoji: '🔴',
    ),
    TankMixItem(
      id: 'chelate_edta',
      nameVi: 'Vi lượng Chelate EDTA',
      shortName: 'Vi lượng Chelate',
      formula: 'Fe/Zn/Mn-EDTA',
      npkHint: 'TE Chelate',
      group: MixChemicalGroup.chelateMicro,
      category: 'Vi lượng & Hữu cơ',
      solubilityNote:
          'Bền nhất ở pH 5.0–6.5; hòa tan sau cùng vào Bồn B sau khi pH nước đã ổn định.',
      dissolutionPriority: 7,
      emoji: '🔬',
    ),
    TankMixItem(
      id: 'humic_amino',
      nameVi: 'Humic / Amino hữu cơ',
      shortName: 'Humic / Amino',
      formula: 'K-Humate / Amino',
      npkHint: 'Hữu cơ sinh học',
      group: MixChemicalGroup.organicHumic,
      category: 'Vi lượng & Hữu cơ',
      solubilityNote:
          'Dễ kết bông khi pH < 4.0 hoặc gặp ion Ca²⁺ đậm đặc; hòa loãng cuối cùng.',
      dissolutionPriority: 8,
      emoji: '🌿',
    ),
    TankMixItem(
      id: 'h3po4',
      nameVi: 'Axit Photphoric H₃PO₄',
      shortName: 'Axit H₃PO₄',
      formula: 'H₃PO₄ 85%',
      npkHint: 'Hạ pH + Lân',
      group: MixChemicalGroup.acidPhosphoric,
      category: 'Axit & Chỉnh pH',
      solubilityNote:
          'Luôn đổ từ từ axit vào nước sạch trước; chỉ dùng ở Bồn B không chứa Canxi.',
      dissolutionPriority: 1,
      emoji: '⚗️',
    ),
    TankMixItem(
      id: 'hno3',
      nameVi: 'Axit Nitric HNO₃',
      shortName: 'Axit HNO₃',
      formula: 'HNO₃ 60%',
      npkHint: 'Hạ pH + Đạm Nitrat',
      group: MixChemicalGroup.acidNitric,
      category: 'Axit & Chỉnh pH',
      solubilityNote:
          'Chỉnh pH lý tưởng cho Bồn A chứa Canxi Nitrat; luôn pha loãng vào nước trước.',
      dissolutionPriority: 1,
      emoji: '🧪',
    ),
    TankMixItem(
      id: 'lime',
      nameVi: 'Vôi nông nghiệp CaO / CaCO₃',
      shortName: 'Vôi nông nghiệp',
      formula: 'CaO / CaCO₃',
      npkHint: 'Nâng pH đất',
      group: MixChemicalGroup.limeAlkaline,
      category: 'Axit & Chỉnh pH',
      solubilityNote:
          'Tính kiềm rất mạnh và ít tan; chỉ bón trực tiếp vào đất riêng đợt, không cho vào bồn pha.',
      dissolutionPriority: 99,
      emoji: '🏔️',
    ),
  ];

  /// Các kịch bản kiểm tra nhanh dùng cho nút bấm gợi ý trên màn hình.
  static const List<TankMixPresetScenario> presetScenarios = [
    TankMixPresetScenario(
      id: 'tank_a_standard',
      title: 'Bồn A chuẩn (Ca + KNO₃)',
      subtitle: 'Tương thích an toàn cho châm phân Canxi',
      itemIds: ['ca_no3', 'kno3'],
      expectedLevel: MixCompatibilityLevel.compatible,
    ),
    TankMixPresetScenario(
      id: 'precipitate_ca_mgso4',
      title: 'Thử lỗi kết tủa (Ca + MgSO₄)',
      subtitle: 'Tạo thạch cao CaSO₄ gây tắc béc',
      itemIds: ['ca_no3', 'mg_so4'],
      expectedLevel: MixCompatibilityLevel.incompatible,
    ),
    TankMixPresetScenario(
      id: 'tank_b_flowering',
      title: 'Bồn B ra hoa (MKP + MgSO₄ + Vi lượng)',
      subtitle: 'Công thức kích hoa – nuôi trái an toàn',
      itemIds: ['mkp', 'mg_so4', 'chelate_edta'],
      expectedLevel: MixCompatibilityLevel.compatible,
    ),
    TankMixPresetScenario(
      id: 'full_ab_split',
      title: 'Tách Bồn A/B (Ca + KNO₃ + MKP + MgSO₄)',
      subtitle: 'Xem sơ đồ tách bồn tự động cho Bồn 100',
      itemIds: ['ca_no3', 'kno3', 'mkp', 'mg_so4', 'chelate_edta'],
      expectedLevel: MixCompatibilityLevel.incompatible,
    ),
    TankMixPresetScenario(
      id: 'humic_acid_clash',
      title: 'Lỗi vón cục (Humic + H₃PO₄)',
      subtitle: 'Axit mạnh làm kết bông axit humic',
      itemIds: ['humic_amino', 'h3po4'],
      expectedLevel: MixCompatibilityLevel.incompatible,
    ),
  ];

  /// Tìm một phân bón chuẩn trong danh mục theo `id`.
  TankMixItem? findById(String id) {
    final trimmed = id.trim();
    for (final item in catalog) {
      if (item.id == trimmed) return item;
    }
    return null;
  }

  /// Quy đổi danh sách ID/tên phân bón thị trường (`MarketFertilizer`) hoặc ID phân đơn
  /// sang danh sách `TankMixItem.id` tương ứng (loại bỏ trùng lặp, giữ nguyên thứ tự).
  List<String> mapMarketFertilizerIds(
    List<String> marketIds,
    List<MarketFertilizer> library,
  ) {
    final mapped = <String>[];
    final seen = <String>{};

    final byId = <String, MarketFertilizer>{
      for (final fert in library) fert.id.trim().toLowerCase(): fert,
    };

    for (final raw in marketIds) {
      final cleaned = raw.trim();
      if (cleaned.isEmpty) continue;

      final resolvedId = _resolveSingleFertilizerId(cleaned, byId, library);
      if (resolvedId != null && seen.add(resolvedId)) {
        mapped.add(resolvedId);
      }
    }

    return mapped;
  }

  String? _resolveSingleFertilizerId(
    String rawId,
    Map<String, MarketFertilizer> byId,
    List<MarketFertilizer> library,
  ) {
    // 1. Khớp trực tiếp ID trong danh mục TankMixItem
    final direct = findById(rawId) ?? findById(rawId.toLowerCase());
    if (direct != null) return direct.id;

    // 2. Tìm trong danh sách MarketFertilizer theo ID hoặc tên chuẩn hóa
    MarketFertilizer? market = byId[rawId.toLowerCase()];
    if (market == null) {
      final normQuery = normalizeVietnamese(rawId);
      for (final f in library) {
        if (normalizeVietnamese(f.id) == normQuery ||
            normalizeVietnamese(f.name) == normQuery) {
          market = f;
          break;
        }
      }
    }

    if (market != null) {
      return _classifyMarketFertilizer(market);
    }

    // 3. Phân loại theo chuỗi ID / tên phân đơn tự do (vd: từ màn hình Quy đổi phân bón)
    return _classifyTextToken(normalizeVietnamese(rawId));
  }

  String? _classifyMarketFertilizer(MarketFertilizer fert) {
    final combined = normalizeVietnamese(
      '${fert.id} ${fert.name} ${fert.npkLabel} ${fert.fertilizerType} ${fert.highlights}',
    );

    // Ưu tiên nhận diện Canxi Nitrat / Calcinit trước (tránh nhầm "CaO" trong nhãn với Vôi)
    if (combined.contains('calcinit') ||
        combined.contains('canxi') ||
        combined.contains('calcium') ||
        combined.contains('ca(no3)')) {
      return 'ca_no3';
    }

    if (combined.contains('humic') ||
        combined.contains('fulvic') ||
        combined.contains('amino') ||
        combined.contains('huu co') ||
        combined.contains('song gianh') ||
        combined.contains('que lam') ||
        normalizeVietnamese(fert.fertilizerType).contains('huu co')) {
      return 'humic_amino';
    }

    if (combined.contains('h3po4') ||
        combined.contains('photphoric') ||
        combined.contains('phosphoric')) {
      return 'h3po4';
    }

    if (combined.contains('hno3') || combined.contains('nitric')) {
      return 'hno3';
    }

    if (combined.contains('voi') ||
        combined.contains('lime') ||
        combined.contains('caco3') ||
        combined.contains('dolomite')) {
      return 'lime';
    }

    if (combined.contains('mgso4') ||
        combined.contains('magie sunfat') ||
        combined.contains('magie sulfat') ||
        combined.contains('epsom')) {
      return 'mg_so4';
    }

    if (combined.contains('chelate') || combined.contains('edta')) {
      return 'chelate_edta';
    }

    // Kiểm tra nhóm Lân đơn / nhị nguyên chuyên biệt trước NPK 3 thành phần
    if (combined.contains('0-52-34') ||
        combined.contains('kh2po4') ||
        _hasToken(combined, 'mkp')) {
      return 'mkp';
    }
    if (combined.contains('12-61-0') ||
        combined.contains('nh4h2po4') ||
        _hasToken(combined, 'map')) {
      return 'map';
    }
    if (combined.contains('18-46-0') || _hasToken(combined, 'dap')) {
      return 'dap';
    }
    if (combined.contains('super lan') ||
        combined.contains('supe lan') ||
        combined.contains('lan don') ||
        combined.contains('0-16-0')) {
      return 'super_lan';
    }

    // Nếu chứa đủ N + P (hoặc là phân NPK hỗn hợp / phân bón lá NPK như MK501/701/901, YaraMila)
    if (fert.nPct > 0 && fert.pPct > 0) {
      return 'npk_compound';
    }

    // Phân đơn N / P / K
    if (fert.nPct > 0 && fert.pPct == 0 && fert.kPct > 0) {
      if (combined.contains('kno3') ||
          combined.contains('kali nitrat') ||
          combined.contains('13-0-46')) {
        return 'kno3';
      }
      return 'npk_compound';
    }

    if (fert.nPct > 0 && fert.pPct == 0 && fert.kPct == 0) {
      return 'urea';
    }

    if (fert.pPct > 0 && fert.nPct == 0 && fert.kPct == 0) {
      return 'super_lan';
    }

    if (fert.kPct > 0 && fert.nPct == 0 && fert.pPct == 0) {
      if (combined.contains('sop') ||
          combined.contains('sunfat') ||
          combined.contains('sulfat') ||
          combined.contains('kali trang') ||
          combined.contains('k2so4')) {
        return 'k2_so4';
      }
      return 'kcl';
    }

    if (combined.contains('npk')) {
      return 'npk_compound';
    }

    return _classifyTextToken(combined);
  }

  String? _classifyTextToken(String norm) {
    if (norm.isEmpty) return null;

    if (norm.contains('calcinit') ||
        norm.contains('canxi') ||
        norm.contains('calcium') ||
        norm.contains('ca_no3') ||
        norm.contains('cano3') ||
        norm.contains('ca(no3)')) {
      return 'ca_no3';
    }
    if (norm.contains('mgso4') ||
        norm.contains('mg_so4') ||
        norm.contains('magie') ||
        norm.contains('epsom')) {
      return 'mg_so4';
    }
    if (norm.contains('mkp') ||
        norm.contains('kh2po4') ||
        norm.contains('0-52-34') ||
        norm.contains('0_52_34')) {
      return 'mkp';
    }
    if (_hasToken(norm, 'map') ||
        norm.contains('nh4h2po4') ||
        norm.contains('12-61-0') ||
        norm.contains('12_61_0')) {
      return 'map';
    }
    if (_hasToken(norm, 'dap') ||
        norm.contains('18-46-0') ||
        norm.contains('18_46_0')) {
      return 'dap';
    }
    if (norm.contains('super_lan') ||
        norm.contains('super lan') ||
        norm.contains('supe_lan') ||
        norm.contains('supe lan') ||
        norm.contains('lan_don') ||
        norm.contains('lan don') ||
        norm.contains('0-16-0') ||
        norm.contains('0_16_0')) {
      return 'super_lan';
    }
    if (norm.contains('kno3') ||
        norm.contains('kali_nitrat') ||
        norm.contains('kali nitrat') ||
        norm.contains('13-0-46') ||
        norm.contains('13_0_46')) {
      return 'kno3';
    }
    if (norm.contains('k2so4') ||
        norm.contains('k2_so4') ||
        norm.contains('kali_trang') ||
        norm.contains('kali trang') ||
        norm.contains('kali_sunfat') ||
        norm.contains('kali sunfat') ||
        norm.contains('kali sulfat') ||
        norm.contains('0-0-50') ||
        norm.contains('0_0_50') ||
        _hasToken(norm, 'sop')) {
      return 'k2_so4';
    }
    if (norm.contains('kcl') ||
        norm.contains('kali_do') ||
        norm.contains('kali do') ||
        norm.contains('clorua') ||
        norm.contains('0-0-60') ||
        norm.contains('0_0_60') ||
        _hasToken(norm, 'mop')) {
      return 'kcl';
    }
    if (norm.contains('urea') ||
        _hasToken(norm, 'ure') ||
        norm.contains('dam_ure') ||
        norm.contains('dam ure') ||
        norm.contains('46-0-0') ||
        norm.contains('46_0_0')) {
      return 'urea';
    }
    if (norm.contains('h3po4') ||
        norm.contains('photphoric') ||
        norm.contains('phosphoric')) {
      return 'h3po4';
    }
    if (norm.contains('hno3') || norm.contains('nitric')) {
      return 'hno3';
    }
    if (norm.contains('chelate') ||
        norm.contains('edta') ||
        norm.contains('vi_luong') ||
        norm.contains('vi luong')) {
      return 'chelate_edta';
    }
    if (norm.contains('humic') ||
        norm.contains('fulvic') ||
        norm.contains('amino') ||
        norm.contains('huu_co') ||
        norm.contains('huu co') ||
        norm.contains('song_gianh')) {
      return 'humic_amino';
    }
    if (norm.contains('voi') ||
        norm.contains('lime') ||
        norm.contains('caco3') ||
        norm.contains('dolomite') ||
        _hasToken(norm, 'cao')) {
      return 'lime';
    }
    if (norm.contains('npk') ||
        norm.contains('dau_trau') ||
        norm.contains('phu_my') ||
        norm.contains('yaramila') ||
        norm.contains('16_16_8') ||
        norm.contains('16-16-8') ||
        norm.contains('20_20_15') ||
        norm.contains('20-20-15') ||
        norm.contains('30_10_10') ||
        norm.contains('30-10-10')) {
      return 'npk_compound';
    }

    // Nhận diện phân tự nhập theo mẫu N-P-K (vd: custom_15-15-15_...)
    final npkMatch = RegExp(
      r'(?:^|[^0-9])(\d+(?:\.\d+)?)-(\d+(?:\.\d+)?)-(\d+(?:\.\d+)?)(?:[^0-9]|$)',
    ).firstMatch(norm);
    if (npkMatch != null) {
      final n = double.tryParse(npkMatch.group(1) ?? '') ?? 0;
      final p = double.tryParse(npkMatch.group(2) ?? '') ?? 0;
      final k = double.tryParse(npkMatch.group(3) ?? '') ?? 0;
      if (n > 0 && p == 0 && k == 0) return 'urea';
      if (p > 0 && n == 0 && k == 0) return 'super_lan';
      if (k > 0 && n == 0 && p == 0) return 'kcl';
      if (n > 0 || p > 0 || k > 0) return 'npk_compound';
    }

    return null;
  }

  bool _hasToken(String text, String token) {
    final pattern = RegExp('(^|[^a-z0-9])${RegExp.escape(token)}([^a-z0-9]|\$)');
    return pattern.hasMatch(text);
  }

  /// Đánh giá chi tiết tương thích hóa học giữa đúng 2 sản phẩm `a` và `b`.
  TankMixPairResult evaluatePair(TankMixItem a, TankMixItem b) {
    final gA = a.group;
    final gB = b.group;

    bool hasPair(MixChemicalGroup x, MixChemicalGroup y) =>
        (gA == x && gB == y) || (gA == y && gB == x);

    bool hasItemIds(String id1, String id2) =>
        (a.id == id1 && b.id == id2) || (a.id == id2 && b.id == id1);

    // ------------------------------------------------------------------
    // 1. NHÓM TƯƠNG KỴ ĐỎ (INCOMPATIBLE) — KẾT TỦA / TẮC BÉC / BAY HƠI
    // ------------------------------------------------------------------

    if (hasPair(MixChemicalGroup.calciumNitrate, MixChemicalGroup.sulfate)) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.incompatible,
        reactionTag: 'CaSO₄↓',
        chemicalReasonVi:
            'Ion Canxi (Ca²⁺) phản ứng với gốc Sunfat (SO₄²⁻) tạo kết tủa thạch cao trắng CaSO₄ ít tan, đóng cặn đáy bồn và làm tắc béc tưới nhỏ giọt.',
        recommendationVi:
            'Bắt buộc tách riêng: đưa Canxi Nitrat vào Bồn A và phân gốc Sunfat (MgSO₄ / SOP) vào Bồn B, chỉ gặp nhau khi đã hòa loãng ở đường ống chính.',
      );
    }

    if (hasPair(MixChemicalGroup.calciumNitrate, MixChemicalGroup.phosphate)) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.incompatible,
        reactionTag: 'Ca₃(PO₄)₂↓',
        chemicalReasonVi:
            'Ion Canxi (Ca²⁺) kết hợp nhanh với gốc Photphat (PO₄³⁻ / H₂PO₄⁻) tạo kết tủa trắng Canxi Photphat Ca₃(PO₄)₂ không tan, gây tắc béc nghiêm trọng và khóa cả Lân lẫn Canxi.',
        recommendationVi:
            'Tuyệt đối không pha chung bồn gốc. Tách Canxi Nitrat sang Bồn A và nhóm phân Lân (MKP / MAP / DAP / Super Lân) sang Bồn B.',
      );
    }

    if (hasPair(
      MixChemicalGroup.calciumNitrate,
      MixChemicalGroup.acidPhosphoric,
    )) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.incompatible,
        reactionTag: 'Ca₃(PO₄)₂↓',
        chemicalReasonVi:
            'Axit Photphoric (H₃PO₄) chứa gốc Photphat đậm đặc; khi gặp Canxi Nitrat trong bồn pha sẽ tạo kết tủa CaHPO₄ / Ca₃(PO₄)₂ gây đục dung dịch và nghẹt béc.',
        recommendationVi:
            'Dùng Axit Nitric (HNO₃) để hạ pH cho Bồn A chứa Canxi; giữ Axit Photphoric riêng tại Bồn B.',
      );
    }

    if (hasPair(MixChemicalGroup.limeAlkaline, MixChemicalGroup.urea)) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.incompatible,
        reactionTag: 'NH₃↑',
        chemicalReasonVi:
            'Vôi có tính kiềm mạnh (pH > 9) thúc đẩy chuyển hóa Đạm Ure thành khí Amoniac (NH₃) bay hơi, gây mất 30–60% đạm và có thể làm cháy lá, xót rễ non.',
        recommendationVi:
            'Không trộn hoặc pha chung. Bón vôi cải tạo pH đất trước, giữ ẩm rồi chờ tối thiểu 7–14 ngày mới bón Đạm Ure.',
      );
    }

    if (hasPair(MixChemicalGroup.limeAlkaline, MixChemicalGroup.phosphate)) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.incompatible,
        reactionTag: 'Ca₃(PO₄)₂↓ / NH₃↑',
        chemicalReasonVi:
            'Môi trường kiềm và Ca²⁺ từ Vôi cố định Lân thành kết tủa Canxi Photphat Ca₃(PO₄)₂ khó tiêu; riêng với MAP/DAP còn gây bay hơi khí NH₃ làm mất đạm.',
        recommendationVi:
            'Tuyệt đối tách đợt: rải vôi cải tạo đất cách đợt bón phân Lân tối thiểu 10–14 ngày.',
      );
    }

    if (hasPair(MixChemicalGroup.limeAlkaline, MixChemicalGroup.npkCompound)) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.incompatible,
        reactionTag: 'NH₃↑ + Cố định P',
        chemicalReasonVi:
            'NPK hỗn hợp chứa cả gốc Amoni và Lân; gặp Vôi kiềm mạnh vừa gây bay hơi khí NH₃ mất đạm, vừa kết tủa cố định Lân khó tan.',
        recommendationVi:
            'Không trộn chung Vôi với NPK. Xử lý vôi vào đất trước tối thiểu 10–14 ngày rồi mới bón NPK.',
      );
    }

    if (hasPair(MixChemicalGroup.limeAlkaline, MixChemicalGroup.chelateMicro)) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.incompatible,
        reactionTag: 'Phá vỡ EDTA',
        chemicalReasonVi:
            'pH quá cao (> 8.0) do Vôi phá vỡ liên kết càng cua EDTA, khiến ion vi lượng Fe, Zn, Mn kết tủa thành hydroxit không thể hấp thu qua rễ hay lá.',
        recommendationVi:
            'Không pha chung Vôi với Vi lượng Chelate. Giữ pH dung dịch ở mức 5.5–6.5 khi bổ sung vi lượng.',
      );
    }

    if (hasPair(MixChemicalGroup.limeAlkaline, MixChemicalGroup.sulfate)) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.incompatible,
        reactionTag: 'CaSO₄↓ / Mg(OH)₂↓',
        chemicalReasonVi:
            'Vôi tạo môi trường kiềm cao và cung cấp Ca²⁺, gây kết tủa thạch cao CaSO₄ và Magie Hydroxit Mg(OH)₂ làm đóng cặn bồn, nghẹt béc.',
        recommendationVi:
            'Không đưa Vôi vào bồn pha chung với phân Sunfat; chỉ bón vôi riêng trực tiếp vào đất.',
      );
    }

    if (hasPair(
          MixChemicalGroup.limeAlkaline,
          MixChemicalGroup.acidPhosphoric,
        ) ||
        hasPair(MixChemicalGroup.limeAlkaline, MixChemicalGroup.acidNitric)) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.incompatible,
        reactionTag: 'Tỏa nhiệt / CO₂↑',
        chemicalReasonVi:
            'Phản ứng trung hòa axit – bazơ mạnh gây tỏa nhiệt, sủi bọt khí CO₂ trào bồn, mất tác dụng điều chỉnh pH và tạo cặn muối không tan.',
        recommendationVi:
            'Tuyệt đối không pha chung Axit với Vôi kiềm trong cùng một bồn hoặc bình phun.',
      );
    }

    if (hasPair(MixChemicalGroup.limeAlkaline, MixChemicalGroup.organicHumic)) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.incompatible,
        reactionTag: 'Ca-Humate↓',
        chemicalReasonVi:
            'Ion Ca²⁺ dư thừa trong môi trường kiềm của Vôi liên kết chéo với phân tử Humic tạo kết tủa vón cục Canxi Humate, làm giảm mạnh hiệu lực kích rễ.',
        recommendationVi:
            'Bón vôi trước 7–10 ngày cho đất ổn định rồi mới tưới Humic / Amino phục hồi rễ.',
      );
    }

    if (hasPair(
          MixChemicalGroup.organicHumic,
          MixChemicalGroup.acidPhosphoric,
        ) ||
        hasPair(MixChemicalGroup.organicHumic, MixChemicalGroup.acidNitric)) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.incompatible,
        reactionTag: 'H-Humate↓',
        chemicalReasonVi:
            'Axit mạnh (H₃PO₄ / HNO₃) làm tụt pH đột ngột (< 4.0), biến muối Humate thành axit humic tự do không tan gây kết bông vón cục đen làm tắc lọc và nghẹt béc.',
        recommendationVi:
            'Không pha chung Humic trực tiếp với Axit mạnh. Tách riêng bồn gốc hoặc chỉnh pH nước về 5.8–6.2 trước rồi tưới Humic riêng đợt.',
      );
    }

    // ------------------------------------------------------------------
    // 2. NHÓM THẬN TRỌNG VÀNG (CAUTION) — PHA LOÃNG RIÊNG / KIỂM SOÁT pH
    // ------------------------------------------------------------------

    if (hasPair(
      MixChemicalGroup.calciumNitrate,
      MixChemicalGroup.npkCompound,
    )) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.caution,
        reactionTag: 'Nguy cơ Ca₃(PO₄)₂ / CaSO₄',
        chemicalReasonVi:
            'Phân NPK hỗn hợp thường chứa cả gốc Lân (P₂O₅) và Lưu huỳnh (S). Pha đậm đặc với Canxi Nitrat dễ sinh kết tủa trắng làm đục dung dịch.',
        recommendationVi:
            'Chỉ pha ở nồng độ rất loãng (< 1–2 g/L), giữ pH nước < 6.0 và thử cốc mẫu (Jar Test) 15 phút; tốt nhất tách Canxi Nitrat vào Bồn A và NPK vào Bồn B.',
      );
    }

    if (hasItemIds('urea', 'super_lan')) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.caution,
        reactionTag: 'Hút ẩm chảy nước',
        chemicalReasonVi:
            'Đạm Ure và Super Lân hút ẩm cộng hưởng rất mạnh khi trộn khô, nhanh chóng chảy nước bết dính và khó rải đều; axit tự do trong Super Lân làm giảm ổn định của Ure.',
        recommendationVi:
            'Không trộn khô để lưu trữ. Nếu dùng cùng đợt, chỉ trộn ngay sát lúc bón hoặc hòa tan hoàn toàn vào nước và tưới ngay trong ngày.',
      );
    }

    if (hasPair(MixChemicalGroup.acidPhosphoric, MixChemicalGroup.sulfate)) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.caution,
        reactionTag: 'Cần pha loãng axit trước',
        chemicalReasonVi:
            'Axit Photphoric đậm đặc đổ trực tiếp vào Magie Sunfat / Kali Sunfat có thể gây sốc nhiệt cục bộ và tạo kết tủa nhẹ Magie Photphat nếu pH chưa ổn định.',
        recommendationVi:
            'Luôn hòa loãng H₃PO₄ vào tối thiểu 70% lượng nước trước, khuấy đều rồi mới từ từ hòa MgSO₄ / SOP.',
      );
    }

    if (hasPair(
          MixChemicalGroup.acidPhosphoric,
          MixChemicalGroup.chelateMicro,
        ) ||
        hasPair(MixChemicalGroup.acidNitric, MixChemicalGroup.chelateMicro)) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.caution,
        reactionTag: 'pH thấp phá càng EDTA',
        chemicalReasonVi:
            'Axit đậm đặc (pH < 3.0) tiếp xúc trực tiếp với bột Vi lượng Chelate sẽ phá vỡ phức EDTA, khiến kim loại vi lượng mất lớp bảo vệ.',
        recommendationVi:
            'Pha loãng axit vào 70% nước trước để đưa pH về khoảng 5.0–5.8, sau đó mới cho Vi lượng Chelate vào sau cùng.',
      );
    }

    if (hasPair(
      MixChemicalGroup.calciumNitrate,
      MixChemicalGroup.organicHumic,
    )) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.caution,
        reactionTag: 'Kết bông ở nồng độ cao',
        chemicalReasonVi:
            'Ở nồng độ đậm đặc, ion Ca²⁺ có thể kết nối các chuỗi Axit Humic gây kết bông nhẹ (đặc biệt với Humic thô; Amino/Fulvic tinh khiết ít bị hơn).',
        recommendationVi:
            'Thực hiện thử cốc mẫu (Jar Test) trước; chỉ pha loãng ở giai đoạn cuối hoặc tách riêng Canxi Nitrat sang Bồn A và Humic tưới đợt riêng.',
      );
    }

    if (hasPair(
      MixChemicalGroup.calciumNitrate,
      MixChemicalGroup.chelateMicro,
    )) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.caution,
        reactionTag: 'Cạnh tranh càng EDTA',
        chemicalReasonVi:
            'Ở dung dịch gốc đậm đặc hoặc khi pH > 6.5, ion Ca²⁺ nồng độ cao có thể đẩy Fe/Zn/Mn ra khỏi phức EDTA làm giảm hiệu lực vi lượng.',
        recommendationVi:
            'Trong hệ thống 2 bồn gốc A–B, ưu tiên đặt Canxi Nitrat ở Bồn A và Vi lượng Chelate ở Bồn B; nếu pha loãng tưới ngay thì giữ pH 5.5–6.2.',
      );
    }

    if (hasItemIds('dap', 'chelate_edta')) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.caution,
        reactionTag: 'pH kiềm nhẹ từ DAP',
        chemicalReasonVi:
            'DAP (18-46-0) đẩy pH dung dịch lên gần 7.8–8.0, vượt ngưỡng bền tối ưu của Fe-EDTA nên vi lượng sắt dễ kết tủa dần.',
        recommendationVi:
            'Hạ pH dung dịch xuống 5.8–6.3 trước khi bổ sung Chelate, hoặc thay DAP bằng MKP / MAP khi pha chung vi lượng.',
      );
    }

    if (hasPair(MixChemicalGroup.acidPhosphoric, MixChemicalGroup.acidNitric)) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.caution,
        reactionTag: 'Hai axit mạnh',
        chemicalReasonVi:
            'Đổ trực tiếp hai axit mạnh đậm đặc vào nhau có thể gây tỏa nhiệt và sinh hơi axit ăn mòn nguy hiểm.',
        recommendationVi:
            'Chỉ cần chọn 1 loại axit phù hợp (HNO₃ cho Bồn A hoặc H₃PO₄ cho Bồn B); nếu kết hợp phải pha loãng từng loại vào nước lớn trước.',
      );
    }

    if (hasPair(MixChemicalGroup.acidNitric, MixChemicalGroup.urea) ||
        hasPair(MixChemicalGroup.acidPhosphoric, MixChemicalGroup.urea)) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.caution,
        reactionTag: 'Pha loãng trước khi trộn',
        chemicalReasonVi:
            'Trộn trực tiếp axit đậm đặc (đặc biệt HNO₃) với Đạm Ure khô có thể tỏa nhiệt mạnh và tạo muối nitrat kém ổn định.',
        recommendationVi:
            'Hòa tan hoàn toàn axit vào 70% nước sạch trước, sau đó mới hòa tan Ure đã pha loãng.',
      );
    }

    if (gA == MixChemicalGroup.limeAlkaline ||
        gB == MixChemicalGroup.limeAlkaline) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.caution,
        reactionTag: 'Vôi ít tan gây cặn béc',
        chemicalReasonVi:
            'Vôi nông nghiệp rất ít tan trong nước và làm tăng pH dung dịch > 10, dễ đóng cặn trắng làm tắc lưới lọc và béc tưới.',
        recommendationVi:
            'Không nạp Vôi vào bồn châm phân hòa tan; nên rải vôi cải tạo đất riêng trước khi tưới phân hòa tan.',
      );
    }

    // ------------------------------------------------------------------
    // 3. NHÓM AN TOÀN XANH (COMPATIBLE)
    // ------------------------------------------------------------------

    if (hasPair(
      MixChemicalGroup.calciumNitrate,
      MixChemicalGroup.potassiumNitrate,
    )) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.compatible,
        reactionTag: 'Bồn A chuẩn',
        chemicalReasonVi:
            'Cả hai đều mang gốc Nitrat (NO₃⁻), không tạo ion đối kháng hay muối khó tan trong dung dịch.',
        recommendationVi:
            'Cặp phối trộn tiêu chuẩn của Bồn A trong hệ thống tưới nhỏ giọt và thủy canh; hòa tan KNO₃ trước rồi thêm Ca(NO₃)₂.',
      );
    }

    if (hasPair(MixChemicalGroup.calciumNitrate, MixChemicalGroup.acidNitric)) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.compatible,
        reactionTag: 'Hạ pH Bồn A chuẩn',
        chemicalReasonVi:
            'Axit Nitric (HNO₃) cùng gốc Nitrat với Canxi Nitrat, giúp ổn định pH 5.2–5.8 mà không tạo kết tủa với Ca²⁺.',
        recommendationVi:
            'Pha loãng HNO₃ vào 70% nước sạch trước rồi mới hòa tan Canxi Nitrat.',
      );
    }

    if ((gA == MixChemicalGroup.sulfate ||
            gA == MixChemicalGroup.phosphate ||
            gA == MixChemicalGroup.chelateMicro) &&
        (gB == MixChemicalGroup.sulfate ||
            gB == MixChemicalGroup.phosphate ||
            gB == MixChemicalGroup.chelateMicro)) {
      return TankMixPairResult(
        itemA: a,
        itemB: b,
        level: MixCompatibilityLevel.compatible,
        reactionTag: 'Bồn B chuẩn',
        chemicalReasonVi:
            'Không xảy ra phản ứng kết tủa giữa gốc Photphat, Sunfat và Vi lượng Chelate EDTA ở điều kiện pH tưới chuẩn (5.5–6.5).',
        recommendationVi:
            'Phối trộn an toàn tại Bồn B. Lưu ý hòa tan phân ít tan (như SOP / MKP) trước rồi mới thêm Vi lượng Chelate sau cùng.',
      );
    }

    return TankMixPairResult(
      itemA: a,
      itemB: b,
      level: MixCompatibilityLevel.compatible,
      reactionTag: 'Tương thích tốt',
      chemicalReasonVi:
          'Không phát hiện phản ứng kết tủa, bay hơi đạm hay phá hủy cấu trúc dinh dưỡng ở nồng độ pha tưới thông thường.',
      recommendationVi:
          'Có thể pha chung trong cùng bồn sau khi tuân thủ đúng thứ tự hòa tan và kiểm tra pH cuối ở mức 5.5–6.5.',
    );
  }

  /// Phân tích tương thích toàn diện cho một danh sách `TankMixItem.id` (tự động ánh xạ nếu có ID thị trường).
  TankMixReport evaluateMix(
    List<String> itemIds, {
    List<MarketFertilizer> marketLibrary = const [],
  }) {
    final resolvedIds = mapMarketFertilizerIds(itemIds, marketLibrary);
    final items = resolvedIds
        .map(findById)
        .whereType<TankMixItem>()
        .toList();
    return evaluateItems(items);
  }

  /// Phân tích tương thích toàn diện cho danh sách `TankMixItem` đã chọn.
  TankMixReport evaluateItems(List<TankMixItem> items) {
    // Khử trùng lặp theo ID nhưng giữ nguyên thứ tự chọn
    final uniqueItems = <TankMixItem>[];
    final seen = <String>{};
    for (final item in items) {
      if (seen.add(item.id)) {
        uniqueItems.add(item);
      }
    }

    if (uniqueItems.length < 2) {
      final singleTankA = uniqueItems
          .where((i) => i.group != MixChemicalGroup.limeAlkaline)
          .toList();
      final separate = uniqueItems
          .where((i) => i.group == MixChemicalGroup.limeAlkaline)
          .toList();
      return TankMixReport(
        selectedItems: uniqueItems,
        overallLevel: MixCompatibilityLevel.compatible,
        pairResults: const [],
        tankAItems: singleTankA,
        tankBItems: const [],
        separateApplicationItems: separate,
        mixingOrderSteps: _buildMixingSteps(
          items: uniqueItems,
          overallLevel: MixCompatibilityLevel.compatible,
          tankA: singleTankA,
          tankB: const [],
          separate: separate,
        ),
        summaryHeadlineVi: uniqueItems.isEmpty
            ? 'Chưa chọn phân bón để kiểm tra'
            : 'Cần chọn thêm ít nhất 1 loại phân bón nữa',
        summaryDetailVi:
            'Chọn tối thiểu 2 loại phân bón hoặc bấm kịch bản mẫu để kiểm tra nguy cơ kết tủa và sơ đồ tách Bồn A / Bồn B.',
      );
    }

    final pairs = <TankMixPairResult>[];
    var overall = MixCompatibilityLevel.compatible;

    for (var i = 0; i < uniqueItems.length; i++) {
      for (var j = i + 1; j < uniqueItems.length; j++) {
        final pair = evaluatePair(uniqueItems[i], uniqueItems[j]);
        pairs.add(pair);
        if (pair.level == MixCompatibilityLevel.incompatible) {
          overall = MixCompatibilityLevel.incompatible;
        } else if (pair.level == MixCompatibilityLevel.caution &&
            overall == MixCompatibilityLevel.compatible) {
          overall = MixCompatibilityLevel.caution;
        }
      }
    }

    // Sắp xếp cặp xung đột đỏ -> thận trọng vàng -> an toàn xanh
    pairs.sort((a, b) => _severityRank(b.level).compareTo(_severityRank(a.level)));

    final plan = _buildAbTankPlan(uniqueItems, overall);
    final steps = _buildMixingSteps(
      items: uniqueItems,
      overallLevel: overall,
      tankA: plan.tankA,
      tankB: plan.tankB,
      separate: plan.separate,
    );

    final incompatibleCount =
        pairs.where((p) => p.level == MixCompatibilityLevel.incompatible).length;
    final cautionCount =
        pairs.where((p) => p.level == MixCompatibilityLevel.caution).length;

    final String headline;
    final String detail;
    switch (overall) {
      case MixCompatibilityLevel.incompatible:
        headline = 'TƯƠNG KỴ — KHÔNG PHA CHUNG 1 BỒN';
        detail =
            'Phát hiện $incompatibleCount cặp kết tủa/mất chất'
            '${cautionCount > 0 ? ' và $cautionCount cặp cần thận trọng' : ''}. '
            'Cần tách riêng theo sơ đồ Bồn A / Bồn B bên dưới trước khi châm vào Bồn 100.';
      case MixCompatibilityLevel.caution:
        headline = 'THẬN TRỌNG — PHA LOÃNG RIÊNG & GIỮ pH CHUẨN';
        detail =
            'Có $cautionCount cặp cần lưu ý về nồng độ hoặc độ pH. Nên pha loãng trước, chỉnh pH 5.5–6.2 và thử cốc mẫu (Jar Test) 15 phút.';
      case MixCompatibilityLevel.compatible:
        headline = 'AN TOÀN — CÓ THỂ PHA CHUNG';
        detail =
            'Tất cả ${pairs.length} cặp phối trộn đều tương thích hóa học tốt. Chỉ cần hòa tan đúng thứ tự để đạt dung dịch trong suốt.';
    }

    return TankMixReport(
      selectedItems: uniqueItems,
      overallLevel: overall,
      pairResults: pairs,
      tankAItems: plan.tankA,
      tankBItems: plan.tankB,
      separateApplicationItems: plan.separate,
      mixingOrderSteps: steps,
      summaryHeadlineVi: headline,
      summaryDetailVi: detail,
    );
  }

  int _severityRank(MixCompatibilityLevel level) {
    switch (level) {
      case MixCompatibilityLevel.incompatible:
        return 3;
      case MixCompatibilityLevel.caution:
        return 2;
      case MixCompatibilityLevel.compatible:
        return 1;
    }
  }

  ({
    List<TankMixItem> tankA,
    List<TankMixItem> tankB,
    List<TankMixItem> separate,
  }) _buildAbTankPlan(
    List<TankMixItem> items,
    MixCompatibilityLevel overall,
  ) {
    final tankA = <TankMixItem>[];
    final tankB = <TankMixItem>[];
    final separate = <TankMixItem>[];

    bool hasIncompatibleWith(TankMixItem candidate, List<TankMixItem> bucket) {
      for (final existing in bucket) {
        if (evaluatePair(candidate, existing).level ==
            MixCompatibilityLevel.incompatible) {
          return true;
        }
      }
      return false;
    }

    bool hasCautionWith(TankMixItem candidate, List<TankMixItem> bucket) {
      for (final existing in bucket) {
        if (evaluatePair(candidate, existing).level ==
            MixCompatibilityLevel.caution) {
          return true;
        }
      }
      return false;
    }

    // 1. Tách riêng Vôi nông nghiệp (không bao giờ nạp vào bồn pha châm phân)
    final remaining = <TankMixItem>[];
    for (final item in items) {
      if (item.group == MixChemicalGroup.limeAlkaline) {
        separate.add(item);
      } else {
        remaining.add(item);
      }
    }

    // Nếu toàn bộ phần còn lại đều tương thích và không cần tách đôi
    if (overall == MixCompatibilityLevel.compatible) {
      final isPureTankBProfile = remaining.isNotEmpty &&
          remaining.every(
            (i) =>
                i.group == MixChemicalGroup.phosphate ||
                i.group == MixChemicalGroup.sulfate ||
                i.group == MixChemicalGroup.chelateMicro ||
                i.group == MixChemicalGroup.acidPhosphoric ||
                i.group == MixChemicalGroup.npkCompound,
          );
      if (isPureTankBProfile) {
        return (tankA: const [], tankB: remaining, separate: separate);
      }
      return (tankA: remaining, tankB: const [], separate: separate);
    }

    // 2. Neo cố định hạt nhân Bồn A (Canxi Nitrat & Axit Nitric) và Bồn B (Lân, Sunfat, H3PO4)
    final deferred = <TankMixItem>[];
    for (final item in remaining) {
      switch (item.group) {
        case MixChemicalGroup.calciumNitrate:
        case MixChemicalGroup.acidNitric:
          tankA.add(item);
        case MixChemicalGroup.phosphate:
        case MixChemicalGroup.sulfate:
        case MixChemicalGroup.acidPhosphoric:
          tankB.add(item);
        default:
          deferred.add(item);
      }
    }

    // 3. Phân bổ thông minh các chất còn lại sao cho tối thiểu xung đột trong từng bồn
    for (final item in deferred) {
      final preferB = item.group == MixChemicalGroup.chelateMicro ||
          item.group == MixChemicalGroup.npkCompound ||
          item.group == MixChemicalGroup.organicHumic;

      final conflictA = hasIncompatibleWith(item, tankA);
      final conflictB = hasIncompatibleWith(item, tankB);
      final cautionA = hasCautionWith(item, tankA);
      final cautionB = hasCautionWith(item, tankB);

      if (conflictA && conflictB) {
        separate.add(item);
      } else if (conflictA && !conflictB) {
        tankB.add(item);
      } else if (conflictB && !conflictA) {
        // Nếu Humic xung đột đỏ với H3PO4 ở Bồn B nhưng lại có cảnh báo vàng với Ca ở Bồn A -> tách riêng đợt cho an toàn tuyệt đối
        if (item.group == MixChemicalGroup.organicHumic && cautionA) {
          separate.add(item);
        } else {
          tankA.add(item);
        }
      } else {
        // Cả 2 bồn đều không xung đột đỏ: ưu tiên bồn không có cảnh báo vàng, sau đó theo nhóm tự nhiên
        if (cautionA && !cautionB) {
          tankB.add(item);
        } else if (cautionB && !cautionA) {
          tankA.add(item);
        } else if (preferB) {
          tankB.add(item);
        } else {
          tankA.add(item);
        }
      }
    }

    return (tankA: tankA, tankB: tankB, separate: separate);
  }

  List<String> _buildMixingSteps({
    required List<TankMixItem> items,
    required MixCompatibilityLevel overallLevel,
    required List<TankMixItem> tankA,
    required List<TankMixItem> tankB,
    required List<TankMixItem> separate,
  }) {
    final steps = <String>[
      'Nạp trước khoảng 70% lượng nước sạch vào bồn pha (nước nguồn EC < 0.5 mS/cm, đã lọc rác cặn).',
    ];

    final acids = items
        .where(
          (i) =>
              i.group == MixChemicalGroup.acidPhosphoric ||
              i.group == MixChemicalGroup.acidNitric,
        )
        .toList();

    if (acids.isNotEmpty) {
      final acidNames = acids.map((a) => a.shortName).join(', ');
      steps.add(
        'Hiệu chỉnh pH nước nguồn trước bằng $acidNames: luôn rót từ từ axit vào nước (tuyệt đối không đổ ngược), khuấy đều đưa pH về 5.5–6.0.',
      );
    } else {
      steps.add(
        'Kiểm tra pH nước nguồn đạt khoảng 5.5–6.5 trước khi cho phân rắn vào để hạn chế kết tủa ẩn.',
      );
    }

    if (overallLevel == MixCompatibilityLevel.incompatible &&
        tankA.isNotEmpty &&
        tankB.isNotEmpty) {
      final aNames = tankA.map((e) => e.shortName).join(' + ');
      final bNames = tankB.map((e) => e.shortName).join(' + ');
      steps.add(
        'Tách riêng 2 bồn gốc đậm đặc (tỉ lệ 1:100): Bồn A pha [$aNames]; Bồn B pha [$bNames]. Châm tuần tự vào đường ống chính / Bồn 100 đã pha loãng.',
      );
    }

    if (separate.isNotEmpty) {
      final sepNames = separate.map((e) => e.shortName).join(', ');
      steps.add(
        'Tách riêng [$sepNames] ra khỏi bồn pha: bón trực tiếp vào đất hoặc tưới đợt riêng cách các phân hòa tan khác 7–14 ngày.',
      );
    }

    final solubleSolids = items
        .where(
          (i) =>
              i.group != MixChemicalGroup.acidPhosphoric &&
              i.group != MixChemicalGroup.acidNitric &&
              i.group != MixChemicalGroup.chelateMicro &&
              i.group != MixChemicalGroup.organicHumic &&
              i.group != MixChemicalGroup.limeAlkaline,
        )
        .toList()
      ..sort((a, b) => a.dissolutionPriority.compareTo(b.dissolutionPriority));

    if (solubleSolids.isNotEmpty) {
      final orderedNames = solubleSolids.map((e) => e.shortName).join(' → ');
      steps.add(
        'Hòa tan phân khó tan trước, phân dễ tan sau (mỗi loại tan hoàn toàn rồi mới cho loại tiếp theo): $orderedNames.',
      );
    } else {
      steps.add(
        'Hòa tan các loại phân khó tan trước (như SOP, Lân), khuấy đều đến khi tan trong hoàn toàn rồi mới thêm phân dễ tan (Ure, Nitrat).',
      );
    }

    final lateAdditives = items
        .where(
          (i) =>
              i.group == MixChemicalGroup.chelateMicro ||
              i.group == MixChemicalGroup.organicHumic,
        )
        .toList()
      ..sort((a, b) => a.dissolutionPriority.compareTo(b.dissolutionPriority));

    if (lateAdditives.isNotEmpty) {
      final names = lateAdditives.map((e) => e.shortName).join(' → ');
      steps.add(
        'Bổ sung sau cùng khi pH dung dịch đã ổn định (5.5–6.2): $names, khuấy nhẹ tránh tạo bọt.',
      );
    } else {
      steps.add(
        'Nếu bổ sung thêm Vi lượng Chelate EDTA hoặc Humic, luôn hòa tan sau cùng khi pH đã ổn định 5.5–6.2.',
      );
    }

    final finalStep = overallLevel == MixCompatibilityLevel.caution
        ? 'Châm thêm nước đủ 100% thể tích, thử mẫu cốc nhỏ (Jar Test) trong 15 phút kiểm tra độ trong, đo lại pH/EC rồi mới mở van tưới (lọc 120 mesh).'
        : 'Châm thêm nước đủ 100% thể tích bồn, khuấy đều và đo kiểm tra lại pH / EC thực tế trước khi mở van tưới nhỏ giọt (van 107–113).';
    steps.add(finalStep);

    return steps;
  }
}
