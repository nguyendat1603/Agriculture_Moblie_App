import 'dart:math' as math;

/// Tọa độ địa lý (vĩ độ, kinh độ) trên bản đồ WGS84.
class LatLngPoint {
  final double lat;
  final double lng;

  const LatLngPoint(this.lat, this.lng);

  Map<String, dynamic> toJson() => {
        'lat': lat,
        'lng': lng,
      };

  factory LatLngPoint.fromJson(Map<String, dynamic> json) {
    return LatLngPoint(
      (json['lat'] as num?)?.toDouble() ?? 11.9404,
      (json['lng'] as num?)?.toDouble() ?? 108.4583,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LatLngPoint &&
          runtimeType == other.runtimeType &&
          lat == other.lat &&
          lng == other.lng;

  @override
  int get hashCode => Object.hash(lat, lng);

  @override
  String toString() => 'LatLngPoint($lat, $lng)';
}

/// Chế độ canh tác của mảnh vườn / khu đất.
enum CultivationMode {
  monoculture(
    'monoculture',
    'Đơn canh',
    'Trồng 1 giống cây chủ lực trên toàn bộ mảnh vườn',
  ),
  intercropping(
    'intercropping',
    'Xen canh',
    'Trồng kết hợp nhiều loại cây hỗ trợ nhau trên cùng khu đất',
  ),
  rotation(
    'rotation',
    'Luân canh',
    'Thay đổi loại cây theo từng vụ để cắt nguồn sâu bệnh và phục hồi đất',
  );

  final String code;
  final String labelVi;
  final String descriptionVi;

  const CultivationMode(this.code, this.labelVi, this.descriptionVi);

  static CultivationMode fromCode(String? code) {
    for (final mode in CultivationMode.values) {
      if (mode.code == code) return mode;
    }
    return CultivationMode.intercropping;
  }
}

/// Một loại cây trồng xen canh (hoặc cây chủ lực) trên cùng một luống.
class IntercropEntry {
  final String cropId;
  final String cropNameVi;
  final String emoji;
  final String stageCode; // 'seedling' | 'vegetative' | 'flowering' | 'fruiting'
  final int plantCount;

  const IntercropEntry({
    required this.cropId,
    required this.cropNameVi,
    required this.emoji,
    this.stageCode = 'vegetative',
    required this.plantCount,
  });

  IntercropEntry copyWith({
    String? cropId,
    String? cropNameVi,
    String? emoji,
    String? stageCode,
    int? plantCount,
  }) {
    return IntercropEntry(
      cropId: cropId ?? this.cropId,
      cropNameVi: cropNameVi ?? this.cropNameVi,
      emoji: emoji ?? this.emoji,
      stageCode: stageCode ?? this.stageCode,
      plantCount: plantCount ?? this.plantCount,
    );
  }

  Map<String, dynamic> toJson() => {
        'cropId': cropId,
        'cropNameVi': cropNameVi,
        'emoji': emoji,
        'stageCode': stageCode,
        'plantCount': plantCount,
      };

  factory IntercropEntry.fromJson(Map<String, dynamic> json) {
    return IntercropEntry(
      cropId: (json['cropId'] ?? '').toString(),
      cropNameVi: (json['cropNameVi'] ?? '').toString(),
      emoji: (json['emoji'] ?? '🌱').toString(),
      stageCode: (json['stageCode'] ?? 'vegetative').toString(),
      plantCount: (json['plantCount'] as num?)?.toInt() ?? 10,
    );
  }
}

/// Các hạng mục công việc chăm sóc hàng ngày của mảnh vườn.
enum CareTaskType {
  watering('watering', 'Tưới nước / dinh dưỡng', 'Tưới'),
  fertilizing('fertilizing', 'Bón phân', 'Bón phân'),
  pestControl('pestControl', 'Phòng trừ sâu bệnh / làm cỏ', 'Sâu bệnh'),
  phEcCheck('phEcCheck', 'Kiểm tra pH & EC', 'Đo pH/EC');

  final String code;
  final String labelVi;
  final String shortLabelVi;

  const CareTaskType(this.code, this.labelVi, this.shortLabelVi);

  static CareTaskType? fromCode(String? code) {
    for (final task in CareTaskType.values) {
      if (task.code == code) return task;
    }
    return null;
  }
}

/// Nhật ký công việc chăm sóc trong một ngày (YYYY-MM-DD) cho mảnh vườn.
class DailyCareLog {
  final String dateKey;
  final bool wateringDone;
  final bool fertilizingDone;
  final bool pestControlDone;
  final bool phEcCheckDone;
  final String notes;

  const DailyCareLog({
    required this.dateKey,
    this.wateringDone = false,
    this.fertilizingDone = false,
    this.pestControlDone = false,
    this.phEcCheckDone = false,
    this.notes = '',
  });

  bool isDone(CareTaskType task) {
    switch (task) {
      case CareTaskType.watering:
        return wateringDone;
      case CareTaskType.fertilizing:
        return fertilizingDone;
      case CareTaskType.pestControl:
        return pestControlDone;
      case CareTaskType.phEcCheck:
        return phEcCheckDone;
    }
  }

  DailyCareLog withTask(CareTaskType task, bool done, {String? notes}) {
    return DailyCareLog(
      dateKey: dateKey,
      wateringDone: task == CareTaskType.watering ? done : wateringDone,
      fertilizingDone: task == CareTaskType.fertilizing ? done : fertilizingDone,
      pestControlDone: task == CareTaskType.pestControl ? done : pestControlDone,
      phEcCheckDone: task == CareTaskType.phEcCheck ? done : phEcCheckDone,
      notes: notes ?? this.notes,
    );
  }

  int get completedCount =>
      (wateringDone ? 1 : 0) +
      (fertilizingDone ? 1 : 0) +
      (pestControlDone ? 1 : 0) +
      (phEcCheckDone ? 1 : 0);

  List<CareTaskType> get remainingTasks =>
      CareTaskType.values.where((t) => !isDone(t)).toList();

  Map<String, dynamic> toJson() => {
        'dateKey': dateKey,
        'wateringDone': wateringDone,
        'fertilizingDone': fertilizingDone,
        'pestControlDone': pestControlDone,
        'phEcCheckDone': phEcCheckDone,
        'notes': notes,
      };

  factory DailyCareLog.fromJson(Map<String, dynamic> json) {
    return DailyCareLog(
      dateKey: (json['dateKey'] ?? '').toString(),
      wateringDone: json['wateringDone'] == true,
      fertilizingDone: json['fertilizingDone'] == true,
      pestControlDone: json['pestControlDone'] == true,
      phEcCheckDone: json['phEcCheckDone'] == true,
      notes: (json['notes'] ?? '').toString(),
    );
  }
}

/// Một luống / khu vực trồng cây cụ thể trong mảnh vườn.
class FarmPlotBed {
  final String id;
  final String bedName;
  final String cropId;
  final String cropNameVi;
  final String emoji;
  final String stageCode; // 'seedling' | 'vegetative' | 'flowering' | 'fruiting'
  final double bedAreaM2;
  final double rowSpacingM;
  final double plantSpacingCm;
  final int plantCount;
  final String notes;
  final List<IntercropEntry> companionCrops;

  const FarmPlotBed({
    required this.id,
    this.bedName = '',
    required this.cropId,
    required this.cropNameVi,
    required this.emoji,
    this.stageCode = 'vegetative',
    required this.bedAreaM2,
    this.rowSpacingM = 0.6,
    this.plantSpacingCm = 35.0,
    required this.plantCount,
    this.notes = '',
    this.companionCrops = const [],
  });

  bool get isIntercroppedBed => companionCrops.isNotEmpty;

  List<IntercropEntry> get allCrops => [
        IntercropEntry(
          cropId: cropId,
          cropNameVi: cropNameVi,
          emoji: emoji,
          stageCode: stageCode,
          plantCount: plantCount,
        ),
        ...companionCrops,
      ];

  int get totalPlantsInBed =>
      plantCount + companionCrops.fold(0, (sum, c) => sum + c.plantCount);

  /// Gợi ý số lượng cây tối ưu từ diện tích luống (m²) và khoảng cách hàng × cây.
  static int suggestPlantCount({
    required double areaM2,
    required double rowSpacingM,
    required double plantSpacingCm,
  }) {
    if (areaM2 <= 0 || rowSpacingM <= 0 || plantSpacingCm <= 0) return 1;
    final plantSpacingM = plantSpacingCm / 100.0;
    final areaPerPlant = rowSpacingM * plantSpacingM;
    if (areaPerPlant <= 0) return 1;
    return math.max(1, (areaM2 / areaPerPlant).round());
  }

  /// Gợi ý diện tích luống cần thiết (m²) từ số cây và khoảng cách hàng × cây.
  static double suggestAreaM2({
    required int plantCount,
    required double rowSpacingM,
    required double plantSpacingCm,
  }) {
    if (plantCount <= 0 || rowSpacingM <= 0 || plantSpacingCm <= 0) return 1.0;
    final plantSpacingM = plantSpacingCm / 100.0;
    return double.parse(
      (plantCount * rowSpacingM * plantSpacingM).toStringAsFixed(1),
    );
  }

  FarmPlotBed copyWith({
    String? id,
    String? bedName,
    String? cropId,
    String? cropNameVi,
    String? emoji,
    String? stageCode,
    double? bedAreaM2,
    double? rowSpacingM,
    double? plantSpacingCm,
    int? plantCount,
    String? notes,
    List<IntercropEntry>? companionCrops,
  }) {
    return FarmPlotBed(
      id: id ?? this.id,
      bedName: bedName ?? this.bedName,
      cropId: cropId ?? this.cropId,
      cropNameVi: cropNameVi ?? this.cropNameVi,
      emoji: emoji ?? this.emoji,
      stageCode: stageCode ?? this.stageCode,
      bedAreaM2: bedAreaM2 ?? this.bedAreaM2,
      rowSpacingM: rowSpacingM ?? this.rowSpacingM,
      plantSpacingCm: plantSpacingCm ?? this.plantSpacingCm,
      plantCount: plantCount ?? this.plantCount,
      notes: notes ?? this.notes,
      companionCrops: companionCrops ?? this.companionCrops,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'bedName': bedName,
        'cropId': cropId,
        'cropNameVi': cropNameVi,
        'emoji': emoji,
        'stageCode': stageCode,
        'bedAreaM2': bedAreaM2,
        'rowSpacingM': rowSpacingM,
        'plantSpacingCm': plantSpacingCm,
        'plantCount': plantCount,
        'notes': notes,
        'companionCrops': companionCrops.map((c) => c.toJson()).toList(),
      };

  factory FarmPlotBed.fromJson(Map<String, dynamic> json) {
    return FarmPlotBed(
      id: (json['id'] ?? '').toString(),
      bedName: (json['bedName'] ?? '').toString(),
      cropId: (json['cropId'] ?? '').toString(),
      cropNameVi: (json['cropNameVi'] ?? '').toString(),
      emoji: (json['emoji'] ?? '🌱').toString(),
      stageCode: (json['stageCode'] ?? 'vegetative').toString(),
      bedAreaM2: (json['bedAreaM2'] as num?)?.toDouble() ?? 20.0,
      rowSpacingM: (json['rowSpacingM'] as num?)?.toDouble() ?? 0.6,
      plantSpacingCm: (json['plantSpacingCm'] as num?)?.toDouble() ?? 35.0,
      plantCount: (json['plantCount'] as num?)?.toInt() ?? 50,
      notes: (json['notes'] ?? '').toString(),
      companionCrops: (json['companionCrops'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(IntercropEntry.fromJson)
          .toList(),
    );
  }
}

/// Một bước/vụ trong kế hoạch luân canh cây trồng.
class RotationSeasonStep {
  final String seasonName;
  final String cropId;
  final String cropNameVi;
  final int durationDays;
  final String note;

  const RotationSeasonStep({
    required this.seasonName,
    required this.cropId,
    required this.cropNameVi,
    required this.durationDays,
    this.note = '',
  });

  RotationSeasonStep copyWith({
    String? seasonName,
    String? cropId,
    String? cropNameVi,
    int? durationDays,
    String? note,
  }) {
    return RotationSeasonStep(
      seasonName: seasonName ?? this.seasonName,
      cropId: cropId ?? this.cropId,
      cropNameVi: cropNameVi ?? this.cropNameVi,
      durationDays: durationDays ?? this.durationDays,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
        'seasonName': seasonName,
        'cropId': cropId,
        'cropNameVi': cropNameVi,
        'durationDays': durationDays,
        'note': note,
      };

  factory RotationSeasonStep.fromJson(Map<String, dynamic> json) {
    return RotationSeasonStep(
      seasonName: (json['seasonName'] ?? 'Vụ 1').toString(),
      cropId: (json['cropId'] ?? '').toString(),
      cropNameVi: (json['cropNameVi'] ?? '').toString(),
      durationDays: (json['durationDays'] as num?)?.toInt() ?? 60,
      note: (json['note'] ?? '').toString(),
    );
  }
}

/// Một khoản chi phí canh tác trong mùa vụ của mảnh vườn.
class SeasonExpenseEntry {
  static const List<String> validCategories = <String>[
    'fertilizer',
    'pesticide',
    'seed',
    'labor',
    'other',
  ];

  final String id;
  final String category; // 'fertilizer' | 'pesticide' | 'seed' | 'labor' | 'other'
  final String title;
  final double amountVnd;
  final DateTime date;
  final String? bedId;
  final String note;

  const SeasonExpenseEntry({
    required this.id,
    required this.category,
    required this.title,
    required this.amountVnd,
    required this.date,
    this.bedId,
    this.note = '',
  });

  static String normalizeCategory(String? raw) {
    final code = (raw ?? '').trim().toLowerCase();
    if (validCategories.contains(code)) return code;
    return 'other';
  }

  static String labelForCategory(String category) {
    switch (normalizeCategory(category)) {
      case 'fertilizer':
        return 'Phân bón';
      case 'pesticide':
        return 'Thuốc BVTV';
      case 'seed':
        return 'Giống cây';
      case 'labor':
        return 'Nhân công';
      case 'other':
      default:
        return 'Chi phí khác';
    }
  }

  String get categoryLabelVi => labelForCategory(category);

  SeasonExpenseEntry copyWith({
    String? id,
    String? category,
    String? title,
    double? amountVnd,
    DateTime? date,
    String? bedId,
    bool clearBedId = false,
    String? note,
  }) {
    return SeasonExpenseEntry(
      id: id ?? this.id,
      category: category ?? this.category,
      title: title ?? this.title,
      amountVnd: amountVnd ?? this.amountVnd,
      date: date ?? this.date,
      bedId: clearBedId ? null : (bedId ?? this.bedId),
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': normalizeCategory(category),
        'title': title,
        'amountVnd': amountVnd,
        'date': date.toIso8601String(),
        if (bedId != null && bedId!.isNotEmpty) 'bedId': bedId,
        'note': note,
      };

  factory SeasonExpenseEntry.fromJson(Map<String, dynamic> json) {
    final rawAmount = (json['amountVnd'] as num?)?.toDouble() ?? 0.0;
    final rawBedId = json['bedId']?.toString().trim();
    return SeasonExpenseEntry(
      id: (json['id'] ?? '').toString(),
      category: normalizeCategory(json['category']?.toString()),
      title: (json['title'] ?? '').toString(),
      amountVnd: rawAmount < 0 ? 0.0 : rawAmount,
      date: DateTime.tryParse((json['date'] ?? '').toString()) ??
          DateTime.now(),
      bedId: (rawBedId == null || rawBedId.isEmpty) ? null : rawBedId,
      note: (json['note'] ?? '').toString(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SeasonExpenseEntry &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          category == other.category &&
          title == other.title &&
          amountVnd == other.amountVnd &&
          date == other.date &&
          bedId == other.bedId &&
          note == other.note;

  @override
  int get hashCode =>
      Object.hash(id, category, title, amountVnd, date, bedId, note);
}

/// Một đợt thu hoạch nông sản trong mùa vụ của mảnh vườn.
class HarvestLogEntry {
  static const List<String> validQualityGrades = <String>[
    'Loại 1',
    'Loại 2',
    'Tiêu chuẩn',
  ];

  final String id;
  final String cropId;
  final String cropName;
  final double quantityKg;
  final double unitPriceVnd;
  final DateTime date;
  final String qualityGrade; // 'Loại 1' | 'Loại 2' | 'Tiêu chuẩn'
  final String? bedId;
  final String note;

  const HarvestLogEntry({
    required this.id,
    required this.cropId,
    required this.cropName,
    required this.quantityKg,
    required this.unitPriceVnd,
    required this.date,
    this.qualityGrade = 'Loại 1',
    this.bedId,
    this.note = '',
  });

  static String normalizeQualityGrade(String? raw) {
    final val = (raw ?? '').trim();
    if (validQualityGrades.contains(val)) return val;
    return 'Tiêu chuẩn';
  }

  double get revenueVnd => quantityKg * unitPriceVnd;

  HarvestLogEntry copyWith({
    String? id,
    String? cropId,
    String? cropName,
    double? quantityKg,
    double? unitPriceVnd,
    DateTime? date,
    String? qualityGrade,
    String? bedId,
    bool clearBedId = false,
    String? note,
  }) {
    return HarvestLogEntry(
      id: id ?? this.id,
      cropId: cropId ?? this.cropId,
      cropName: cropName ?? this.cropName,
      quantityKg: quantityKg ?? this.quantityKg,
      unitPriceVnd: unitPriceVnd ?? this.unitPriceVnd,
      date: date ?? this.date,
      qualityGrade: qualityGrade ?? this.qualityGrade,
      bedId: clearBedId ? null : (bedId ?? this.bedId),
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'cropId': cropId,
        'cropName': cropName,
        'quantityKg': quantityKg,
        'unitPriceVnd': unitPriceVnd,
        'date': date.toIso8601String(),
        'qualityGrade': normalizeQualityGrade(qualityGrade),
        if (bedId != null && bedId!.isNotEmpty) 'bedId': bedId,
        'note': note,
      };

  factory HarvestLogEntry.fromJson(Map<String, dynamic> json) {
    final rawQty = (json['quantityKg'] as num?)?.toDouble() ?? 0.0;
    final rawPrice = (json['unitPriceVnd'] as num?)?.toDouble() ?? 0.0;
    final rawBedId = json['bedId']?.toString().trim();
    return HarvestLogEntry(
      id: (json['id'] ?? '').toString(),
      cropId: (json['cropId'] ?? '').toString(),
      cropName: (json['cropName'] ?? '').toString(),
      quantityKg: rawQty < 0 ? 0.0 : rawQty,
      unitPriceVnd: rawPrice < 0 ? 0.0 : rawPrice,
      date: DateTime.tryParse((json['date'] ?? '').toString()) ??
          DateTime.now(),
      qualityGrade: normalizeQualityGrade(json['qualityGrade']?.toString()),
      bedId: (rawBedId == null || rawBedId.isEmpty) ? null : rawBedId,
      note: (json['note'] ?? '').toString(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HarvestLogEntry &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          cropId == other.cropId &&
          cropName == other.cropName &&
          quantityKg == other.quantityKg &&
          unitPriceVnd == other.unitPriceVnd &&
          date == other.date &&
          qualityGrade == other.qualityGrade &&
          bedId == other.bedId &&
          note == other.note;

  @override
  int get hashCode => Object.hash(
        id,
        cropId,
        cropName,
        quantityKg,
        unitPriceVnd,
        date,
        qualityGrade,
        bedId,
        note,
      );
}

/// Tính diện tích đa giác cầu (m²) theo công thức trắc địa (Chamberlain & Duquette / WGS84).
double computeGeodesicAreaM2(List<LatLngPoint> polygon) {
  if (polygon.length < 3) return 0.0;
  const double earthRadiusM = 6378137.0;
  double total = 0.0;
  final n = polygon.length;
  for (int i = 0; i < n; i++) {
    final p1 = polygon[i];
    final p2 = polygon[(i + 1) % n];
    final lat1 = p1.lat * math.pi / 180.0;
    final lng1 = p1.lng * math.pi / 180.0;
    final lat2 = p2.lat * math.pi / 180.0;
    final lng2 = p2.lng * math.pi / 180.0;
    total += (lng2 - lng1) * (2.0 + math.sin(lat1) + math.sin(lat2));
  }
  final area = (total * earthRadiusM * earthRadiusM / 2.0).abs();
  return double.parse(area.toStringAsFixed(1));
}

/// Tính tâm (centroid) của đa giác tọa độ.
(double lat, double lng) computePolygonCentroid(List<LatLngPoint> polygon) {
  if (polygon.isEmpty) return (11.9404, 108.4583);
  double sumLat = 0.0;
  double sumLng = 0.0;
  for (final p in polygon) {
    sumLat += p.lat;
    sumLng += p.lng;
  }
  return (sumLat / polygon.length, sumLng / polygon.length);
}

/// Mảnh vườn / khu đất canh tác của người dùng (có tọa độ bản đồ, diện tích thực, luống cây & luân canh).
class FarmPlot {
  final String id;
  final String name;
  final String locationLabel;
  final List<LatLngPoint> polygon;
  final double areaM2;
  final double centroidLat;
  final double centroidLng;
  final CultivationMode cultivationMode;
  final List<FarmPlotBed> beds;
  final List<RotationSeasonStep> rotationPlan;
  final Map<String, DailyCareLog> careLogs;
  final List<SeasonExpenseEntry> expenses;
  final List<HarvestLogEntry> harvests;
  final DateTime createdAt;

  const FarmPlot({
    required this.id,
    required this.name,
    required this.locationLabel,
    required this.polygon,
    required this.areaM2,
    required this.centroidLat,
    required this.centroidLng,
    this.cultivationMode = CultivationMode.intercropping,
    this.beds = const [],
    this.rotationPlan = const [],
    this.careLogs = const {},
    this.expenses = const [],
    this.harvests = const [],
    required this.createdAt,
  });

  /// Khóa ngày chuẩn YYYY-MM-DD dùng cho nhật ký chăm sóc hàng ngày.
  static String todayDateKey([DateTime? now]) {
    final d = now ?? DateTime.now();
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  DailyCareLog careLogForDate(String dateKey) {
    return careLogs[dateKey] ?? DailyCareLog(dateKey: dateKey);
  }

  /// Tạo FarmPlot và tự động tính diện tích + tâm từ đa giác tọa độ.
  factory FarmPlot.fromPolygon({
    required String id,
    required String name,
    required String locationLabel,
    required List<LatLngPoint> polygon,
    CultivationMode cultivationMode = CultivationMode.intercropping,
    List<FarmPlotBed> beds = const [],
    List<RotationSeasonStep> rotationPlan = const [],
    Map<String, DailyCareLog> careLogs = const {},
    List<SeasonExpenseEntry> expenses = const [],
    List<HarvestLogEntry> harvests = const [],
    DateTime? createdAt,
  }) {
    final area = computeGeodesicAreaM2(polygon);
    final centroid = computePolygonCentroid(polygon);
    return FarmPlot(
      id: id,
      name: name,
      locationLabel: locationLabel,
      polygon: polygon,
      areaM2: area,
      centroidLat: centroid.$1,
      centroidLng: centroid.$2,
      cultivationMode: cultivationMode,
      beds: beds,
      rotationPlan: rotationPlan,
      careLogs: careLogs,
      expenses: expenses,
      harvests: harvests,
      createdAt: createdAt ?? DateTime.now(),
    );
  }

  int get totalPlants => beds.fold(0, (sum, b) => sum + b.totalPlantsInBed);

  double get usedBedAreaM2 => beds.fold(0.0, (sum, b) => sum + b.bedAreaM2);

  double get remainingAreaM2 =>
      areaM2 > 0 ? math.max(0.0, areaM2 - usedBedAreaM2) : 0.0;

  double remainingAreaForBedEdit(String? editingBedId) {
    if (areaM2 <= 0) return 0.0;
    final otherUsed = beds
        .where((b) => editingBedId == null || b.id != editingBedId)
        .fold<double>(0.0, (sum, b) => sum + b.bedAreaM2);
    return math.max(0.0, areaM2 - otherUsed);
  }

  bool canFitBedArea(double bedAreaM2, {String? excludeBedId}) {
    if (bedAreaM2.isNaN || bedAreaM2.isInfinite) return false;
    return bedAreaM2 > 0 &&
        (areaM2 <= 0 ||
            bedAreaM2 <= remainingAreaForBedEdit(excludeBedId) + 1e-6);
  }

  double get totalExpensesVnd =>
      expenses.fold(0.0, (sum, e) => sum + e.amountVnd);

  double get totalHarvestKg =>
      harvests.fold(0.0, (sum, h) => sum + h.quantityKg);

  double get totalRevenueVnd =>
      harvests.fold(0.0, (sum, h) => sum + h.revenueVnd);

  double get netProfitVnd => totalRevenueVnd - totalExpensesVnd;

  double get roiPercent =>
      totalExpensesVnd > 0 ? (netProfitVnd / totalExpensesVnd) * 100.0 : 0.0;

  FarmPlot copyWith({
    String? id,
    String? name,
    String? locationLabel,
    List<LatLngPoint>? polygon,
    double? areaM2,
    double? centroidLat,
    double? centroidLng,
    CultivationMode? cultivationMode,
    List<FarmPlotBed>? beds,
    List<RotationSeasonStep>? rotationPlan,
    Map<String, DailyCareLog>? careLogs,
    List<SeasonExpenseEntry>? expenses,
    List<HarvestLogEntry>? harvests,
    DateTime? createdAt,
  }) {
    final nextPolygon = polygon ?? this.polygon;
    final nextArea = areaM2 ??
        (polygon != null ? computeGeodesicAreaM2(nextPolygon) : this.areaM2);
    final nextCentroid = polygon != null
        ? computePolygonCentroid(nextPolygon)
        : (centroidLat ?? this.centroidLat, centroidLng ?? this.centroidLng);

    return FarmPlot(
      id: id ?? this.id,
      name: name ?? this.name,
      locationLabel: locationLabel ?? this.locationLabel,
      polygon: nextPolygon,
      areaM2: nextArea,
      centroidLat: centroidLat ?? nextCentroid.$1,
      centroidLng: centroidLng ?? nextCentroid.$2,
      cultivationMode: cultivationMode ?? this.cultivationMode,
      beds: beds ?? this.beds,
      rotationPlan: rotationPlan ?? this.rotationPlan,
      careLogs: careLogs ?? this.careLogs,
      expenses: expenses ?? this.expenses,
      harvests: harvests ?? this.harvests,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'locationLabel': locationLabel,
        'polygon': polygon.map((p) => p.toJson()).toList(),
        'areaM2': areaM2,
        'centroidLat': centroidLat,
        'centroidLng': centroidLng,
        'cultivationMode': cultivationMode.code,
        'beds': beds.map((b) => b.toJson()).toList(),
        'rotationPlan': rotationPlan.map((r) => r.toJson()).toList(),
        'careLogs': careLogs.map((k, v) => MapEntry(k, v.toJson())),
        'expenses': expenses.map((e) => e.toJson()).toList(),
        'harvests': harvests.map((h) => h.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory FarmPlot.fromJson(Map<String, dynamic> json) {
    final poly = (json['polygon'] as List<dynamic>? ?? const [])
        .whereType<Map<Object?, Object?>>()
        .map((m) => LatLngPoint.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    final computedArea = poly.length >= 3
        ? computeGeodesicAreaM2(poly)
        : (json['areaM2'] as num?)?.toDouble() ?? 100.0;
    final centroid = computePolygonCentroid(poly);

    final parsedCareLogs = <String, DailyCareLog>{};
    final rawLogs = json['careLogs'];
    if (rawLogs is Map<Object?, Object?>) {
      for (final entry in rawLogs.entries) {
        final rawVal = entry.value;
        if (rawVal is Map<Object?, Object?>) {
          final log = DailyCareLog.fromJson(
            Map<String, dynamic>.from(rawVal),
          );
          final key =
              log.dateKey.isNotEmpty ? log.dateKey : entry.key.toString();
          parsedCareLogs[key] = DailyCareLog(
            dateKey: key,
            wateringDone: log.wateringDone,
            fertilizingDone: log.fertilizingDone,
            pestControlDone: log.pestControlDone,
            phEcCheckDone: log.phEcCheckDone,
            notes: log.notes,
          );
        }
      }
    }

    final parsedExpenses = (json['expenses'] as List<dynamic>? ?? const [])
        .whereType<Map<Object?, Object?>>()
        .map((m) => SeasonExpenseEntry.fromJson(Map<String, dynamic>.from(m)))
        .toList();

    final parsedHarvests = (json['harvests'] as List<dynamic>? ?? const [])
        .whereType<Map<Object?, Object?>>()
        .map((m) => HarvestLogEntry.fromJson(Map<String, dynamic>.from(m)))
        .toList();

    return FarmPlot(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Vườn của tôi').toString(),
      locationLabel: (json['locationLabel'] ?? 'Đà Lạt, Lâm Đồng').toString(),
      polygon: poly,
      areaM2: (json['areaM2'] as num?)?.toDouble() ?? computedArea,
      centroidLat: (json['centroidLat'] as num?)?.toDouble() ?? centroid.$1,
      centroidLng: (json['centroidLng'] as num?)?.toDouble() ?? centroid.$2,
      cultivationMode:
          CultivationMode.fromCode(json['cultivationMode']?.toString()),
      beds: (json['beds'] as List<dynamic>? ?? const [])
          .whereType<Map<Object?, Object?>>()
          .map((m) => FarmPlotBed.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      rotationPlan: (json['rotationPlan'] as List<dynamic>? ?? const [])
          .whereType<Map<Object?, Object?>>()
          .map((m) => RotationSeasonStep.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      careLogs: parsedCareLogs,
      expenses: parsedExpenses,
      harvests: parsedHarvests,
      createdAt:
          DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
              DateTime.now(),
    );
  }

  /// 2 mảnh vườn mẫu thực tế tại Việt Nam để ứng dụng hiển thị sinh động ngay lần đầu mở.
  static List<FarmPlot> samplePlots() {
    return [
      FarmPlot.fromPolygon(
        id: 'plot_dalat_intercrop',
        name: 'Vườn rau Đà Lạt (Xen canh)',
        locationLabel: 'Phường 8, Đà Lạt, Lâm Đồng',
        polygon: const [
          LatLngPoint(11.95620, 108.44210),
          LatLngPoint(11.95620, 108.44236),
          LatLngPoint(11.95605, 108.44236),
          LatLngPoint(11.95605, 108.44210),
        ],
        cultivationMode: CultivationMode.intercropping,
        beds: const [
          FarmPlotBed(
            id: 'bed_dl_tomato',
            bedName: 'Luống 1 - Cà chua xen Húng quế',
            cropId: 'tomato',
            cropNameVi: 'Cà chua',
            emoji: '🍅',
            stageCode: 'fruiting',
            bedAreaM2: 180.0,
            rowSpacingM: 0.8,
            plantSpacingCm: 45.0,
            plantCount: 500,
            notes: 'Luống trung tâm có giàn leo, tưới nhỏ giọt, xen húng quế viền luống xua rầy',
            companionCrops: [
              IntercropEntry(
                cropId: 'basil',
                cropNameVi: 'Húng quế',
                emoji: '🌿',
                stageCode: 'vegetative',
                plantCount: 300,
              ),
            ],
          ),
          FarmPlotBed(
            id: 'bed_dl_lettuce',
            bedName: 'Luống 2 - Xà lách dưới tán',
            cropId: 'lettuce',
            cropNameVi: 'Xà lách',
            emoji: '🥬',
            stageCode: 'vegetative',
            bedAreaM2: 120.0,
            rowSpacingM: 0.35,
            plantSpacingCm: 25.0,
            plantCount: 1370,
            notes: 'Trồng xen dưới tán mát, nhạy cảm EC cao',
          ),
          FarmPlotBed(
            id: 'bed_dl_basil',
            bedName: 'Luống 3 - Húng quế thuần',
            cropId: 'basil',
            cropNameVi: 'Húng quế',
            emoji: '🌿',
            stageCode: 'vegetative',
            bedAreaM2: 60.0,
            rowSpacingM: 0.4,
            plantSpacingCm: 25.0,
            plantCount: 600,
            notes: 'Trồng viền luống cà chua giúp xua đuổi sâu xanh & rầy',
          ),
        ],
        rotationPlan: const [
          RotationSeasonStep(
            seasonName: 'Vụ 1 (Hiện tại)',
            cropId: 'tomato',
            cropNameVi: 'Cà chua + Xà lách',
            durationDays: 95,
            note: 'Xen canh húng quế xua côn trùng chích hút.',
          ),
          RotationSeasonStep(
            seasonName: 'Vụ 2 (Kế tiếp)',
            cropId: 'green_bean',
            cropNameVi: 'Đậu xanh / Đậu cô ve',
            durationDays: 65,
            note: 'Cố định đạm sinh học, phục hồi đất sau vụ cà chua.',
          ),
          RotationSeasonStep(
            seasonName: 'Vụ 3',
            cropId: 'cabbage',
            cropNameVi: 'Bắp cải',
            durationDays: 80,
            note: 'Ngắt mạch nấm héo xanh họ Cà.',
          ),
        ],
        createdAt: DateTime(2026, 3, 15),
      ),
      FarmPlot.fromPolygon(
        id: 'plot_dongnai_rotation',
        name: 'Ruộng luân canh Đồng Nai',
        locationLabel: 'Trảng Bom, Đồng Nai',
        polygon: const [
          LatLngPoint(10.95140, 107.00810),
          LatLngPoint(10.95140, 107.00848),
          LatLngPoint(10.95114, 107.00848),
          LatLngPoint(10.95114, 107.00810),
        ],
        cultivationMode: CultivationMode.rotation,
        beds: const [
          FarmPlotBed(
            id: 'bed_dn_chili',
            cropId: 'chili',
            cropNameVi: 'Ớt chỉ thiên',
            emoji: '🌶️',
            stageCode: 'flowering',
            bedAreaM2: 650.0,
            rowSpacingM: 0.8,
            plantSpacingCm: 40.0,
            plantCount: 2030,
            notes: 'Phủ màng nông nghiệp giữ ẩm, cần Canxi-Bo giai đoạn ra hoa',
          ),
          FarmPlotBed(
            id: 'bed_dn_bean',
            cropId: 'green_bean',
            cropNameVi: 'Đậu xanh',
            emoji: '🫘',
            stageCode: 'vegetative',
            bedAreaM2: 420.0,
            rowSpacingM: 0.5,
            plantSpacingCm: 20.0,
            plantCount: 4200,
            notes: 'Khu đất đang luân canh cải tạo đạm tự nhiên',
          ),
        ],
        rotationPlan: const [
          RotationSeasonStep(
            seasonName: 'Vụ Đông Xuân',
            cropId: 'chili',
            cropNameVi: 'Ớt chỉ thiên',
            durationDays: 110,
            note: 'Cây chủ lực cho năng suất cao mùa khô.',
          ),
          RotationSeasonStep(
            seasonName: 'Vụ Hè Thu',
            cropId: 'green_bean',
            cropNameVi: 'Đậu xanh',
            durationDays: 65,
            note: 'Cải tạo đất, bổ sung nốt sần cố định đạm.',
          ),
          RotationSeasonStep(
            seasonName: 'Vụ Thu Đông',
            cropId: 'corn',
            cropNameVi: 'Ngô (Bắp)',
            durationDays: 75,
            note: 'Cắt vòng đời tuyến trùng và bệnh thán thư họ Cà.',
          ),
        ],
        createdAt: DateTime(2026, 4, 2),
      ),
    ];
  }
}
