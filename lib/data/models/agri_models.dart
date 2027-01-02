import 'package:flutter/material.dart';

import '../../domain/entities/crop_bed.dart';

Color parseHexColor(String? hex, Color fallback) {
  if (hex == null || hex.isEmpty) return fallback;
  final clean = hex.replaceFirst('#', '');
  if (clean.length == 6) {
    final parsed = int.tryParse('FF$clean', radix: 16);
    if (parsed != null) return Color(parsed);
  }
  return fallback;
}

GrowthStage parseStageCode(String code) {
  switch (code) {
    case 'seedling':
      return GrowthStage.seedling;
    case 'vegetative':
      return GrowthStage.vegetative;
    case 'flowering':
      return GrowthStage.flowering;
    case 'fruiting':
      return GrowthStage.fruiting;
    default:
      return GrowthStage.vegetative;
  }
}

String stageCodeOf(GrowthStage stage) {
  switch (stage) {
    case GrowthStage.seedling:
      return 'seedling';
    case GrowthStage.vegetative:
      return 'vegetative';
    case GrowthStage.flowering:
      return 'flowering';
    case GrowthStage.fruiting:
      return 'fruiting';
  }
}

String shortStageLabelVi(GrowthStage stage) {
  switch (stage) {
    case GrowthStage.seedling:
      return 'Cây con';
    case GrowthStage.vegetative:
      return 'Sinh trưởng';
    case GrowthStage.flowering:
      return 'Ra hoa';
    case GrowthStage.fruiting:
      return 'Nuôi quả';
  }
}

class AgriCropStage {
  final String stageCode;
  final String title;
  final int dayStart;
  final int dayEnd;
  final String duration;
  final double idealPh;
  final double idealEc;
  final String npkRatio;
  final double nGramPerPlant;
  final double pGramPerPlant;
  final double kGramPerPlant;
  final double organicGramPerPlant;
  final List<String> recommendedFertilizerIds;
  final List<String> tips;
  final String photoAsset;
  final String photoAttribution;

  const AgriCropStage({
    required this.stageCode,
    required this.title,
    required this.dayStart,
    required this.dayEnd,
    required this.duration,
    required this.idealPh,
    required this.idealEc,
    this.npkRatio = '16-16-8',
    this.nGramPerPlant = 1.2,
    this.pGramPerPlant = 0.8,
    this.kGramPerPlant = 1.0,
    this.organicGramPerPlant = 25.0,
    this.recommendedFertilizerIds = const [],
    required this.tips,
    this.photoAsset = '',
    this.photoAttribution = '',
  });

  GrowthStage get growthStage => parseStageCode(stageCode);

  factory AgriCropStage.fromJson(Map<String, dynamic> json) {
    return AgriCropStage(
      stageCode: (json['stageCode'] ?? 'vegetative').toString(),
      title: (json['title'] ?? 'Sinh trưởng').toString(),
      dayStart: (json['dayStart'] as num?)?.toInt() ?? 1,
      dayEnd: (json['dayEnd'] as num?)?.toInt() ?? 30,
      duration: (json['duration'] ?? '').toString(),
      idealPh: (json['idealPh'] as num?)?.toDouble() ?? 6.0,
      idealEc: (json['idealEc'] as num?)?.toDouble() ?? 1.5,
      npkRatio: (json['npkRatio'] ?? '16-16-8').toString(),
      nGramPerPlant: (json['nGramPerPlant'] as num?)?.toDouble() ?? 1.2,
      pGramPerPlant: (json['pGramPerPlant'] as num?)?.toDouble() ?? 0.8,
      kGramPerPlant: (json['kGramPerPlant'] as num?)?.toDouble() ?? 1.0,
      organicGramPerPlant:
          (json['organicGramPerPlant'] as num?)?.toDouble() ?? 25.0,
      recommendedFertilizerIds:
          (json['recommendedFertilizerIds'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList(),
      tips: (json['tips'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      photoAsset: (json['photoAsset'] ?? '').toString(),
      photoAttribution: (json['photoAttribution'] ?? '').toString(),
    );
  }
}

class CultivationConditions {
  final String tempRangeC;
  final String sunExposure;
  final String rainfallMm;
  final String humidityPct;
  final String wateringLevel; // Thấp / Trung bình / Cao

  const CultivationConditions({
    this.tempRangeC = '18 – 28°C',
    this.sunExposure = 'Nắng toàn phần (6–8 giờ/ngày)',
    this.rainfallMm = '600 – 1.000 mm/vụ',
    this.humidityPct = '60 – 75%',
    this.wateringLevel = 'Trung bình',
  });

  factory CultivationConditions.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const CultivationConditions();
    return CultivationConditions(
      tempRangeC: (json['tempRangeC'] ?? '18 – 28°C').toString(),
      sunExposure:
          (json['sunExposure'] ?? 'Nắng toàn phần (6–8 giờ/ngày)').toString(),
      rainfallMm: (json['rainfallMm'] ?? '600 – 1.000 mm/vụ').toString(),
      humidityPct: (json['humidityPct'] ?? '60 – 75%').toString(),
      wateringLevel: (json['wateringLevel'] ?? 'Trung bình').toString(),
    );
  }
}

class PlantingGuide {
  final String rowSpacingM;
  final String plantSpacingCm;
  final String sowingDepthCm;
  final String seedTreatment;

  const PlantingGuide({
    this.rowSpacingM = '0.6 – 0.8 m',
    this.plantSpacingCm = '30 – 40 cm',
    this.sowingDepthCm = '0.5 – 1.0 cm',
    this.seedTreatment = 'Ngâm nước ấm 45–50°C trong 3–4 giờ rồi ủ ẩm.',
  });

  factory PlantingGuide.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const PlantingGuide();
    return PlantingGuide(
      rowSpacingM: (json['rowSpacingM'] ?? '0.6 – 0.8 m').toString(),
      plantSpacingCm: (json['plantSpacingCm'] ?? '30 – 40 cm').toString(),
      sowingDepthCm: (json['sowingDepthCm'] ?? '0.5 – 1.0 cm').toString(),
      seedTreatment: (json['seedTreatment'] ?? '').toString(),
    );
  }
}

class CropPairList {
  final List<String> good;
  final List<String> bad;

  const CropPairList({
    this.good = const [],
    this.bad = const [],
  });

  factory CropPairList.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const CropPairList();
    return CropPairList(
      good: (json['good'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      bad: (json['bad'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class CropTopicTips {
  final String seedSelection;
  final String sowingGuide;
  final String monitoring;
  final String siteSelection;
  final String trainingAndPruning;
  final String weeding;
  final String irrigation;
  final String harvesting;
  final String postHarvest;

  const CropTopicTips({
    this.seedSelection = '',
    this.sowingGuide = '',
    this.monitoring = '',
    this.siteSelection = '',
    this.trainingAndPruning = '',
    this.weeding = '',
    this.irrigation = '',
    this.harvesting = '',
    this.postHarvest = '',
  });

  factory CropTopicTips.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const CropTopicTips();
    return CropTopicTips(
      seedSelection: (json['seedSelection'] ?? '').toString(),
      sowingGuide: (json['sowingGuide'] ?? '').toString(),
      monitoring: (json['monitoring'] ?? '').toString(),
      siteSelection: (json['siteSelection'] ?? '').toString(),
      trainingAndPruning: (json['trainingAndPruning'] ?? '').toString(),
      weeding: (json['weeding'] ?? '').toString(),
      irrigation: (json['irrigation'] ?? '').toString(),
      harvesting: (json['harvesting'] ?? '').toString(),
      postHarvest: (json['postHarvest'] ?? '').toString(),
    );
  }
}

class CropWeeklyStageGuide {
  final String weekLabel;
  final String stageTitle;
  final String advice;
  final String fertilizing;
  final List<String> diseaseIds;

  const CropWeeklyStageGuide({
    required this.weekLabel,
    required this.stageTitle,
    required this.advice,
    required this.fertilizing,
    this.diseaseIds = const [],
  });

  factory CropWeeklyStageGuide.fromJson(Map<String, dynamic> json) {
    return CropWeeklyStageGuide(
      weekLabel: (json['weekLabel'] ?? '').toString(),
      stageTitle: (json['stageTitle'] ?? '').toString(),
      advice: (json['advice'] ?? '').toString(),
      fertilizing: (json['fertilizing'] ?? '').toString(),
      diseaseIds: (json['diseaseIds'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class AgriCrop {
  final String id;
  final String slug;
  final String nameVi;
  final String nameEn;
  final String scientificName;
  final String category;
  final String emoji;
  final int cycleDaysMin;
  final int cycleDaysMax;
  final double phMin;
  final double phMax;
  final double ecMin;
  final double ecMax;
  final double sensitivityFactor;
  final double expertPhHighPenalty;
  final String sunlight;
  final String watering;
  final String shortSummary;
  final Color accentColor;
  final Color tintColor;
  final String sourceRef;
  final List<AgriCropStage> stages;
  final CultivationConditions cultivationConditions;
  final PlantingGuide plantingGuide;
  final CropPairList companionCrops;
  final CropPairList cropRotation;
  final CropTopicTips topicTips;
  final List<CropWeeklyStageGuide> weeklyTimeline;
  final String photoAsset;
  final String photoAttribution;

  const AgriCrop({
    required this.id,
    required this.slug,
    required this.nameVi,
    required this.nameEn,
    required this.scientificName,
    required this.category,
    required this.emoji,
    required this.cycleDaysMin,
    required this.cycleDaysMax,
    required this.phMin,
    required this.phMax,
    required this.ecMin,
    required this.ecMax,
    required this.sensitivityFactor,
    required this.expertPhHighPenalty,
    required this.sunlight,
    required this.watering,
    required this.shortSummary,
    required this.accentColor,
    required this.tintColor,
    required this.sourceRef,
    required this.stages,
    this.cultivationConditions = const CultivationConditions(),
    this.plantingGuide = const PlantingGuide(),
    this.companionCrops = const CropPairList(),
    this.cropRotation = const CropPairList(),
    this.topicTips = const CropTopicTips(),
    this.weeklyTimeline = const [],
    this.photoAsset = '',
    this.photoAttribution = '',
  });

  String get cycleText => '$cycleDaysMin – $cycleDaysMax ngày';
  String get phRange => '${phMin.toStringAsFixed(1)} – ${phMax.toStringAsFixed(1)}';
  String get ecRange => '${ecMin.toStringAsFixed(1)} – ${ecMax.toStringAsFixed(1)}';

  String resolvedPhotoAssetForStage(String stageCode) {
    for (final s in stages) {
      if (s.stageCode == stageCode && s.photoAsset.isNotEmpty) {
        return s.photoAsset;
      }
    }
    if (photoAsset.isNotEmpty) {
      return photoAsset;
    }
    return 'assets/images/crops/${id}_$stageCode.jpg';
  }

  String resolvedPhotoAttributionForStage(String stageCode) {
    for (final s in stages) {
      if (s.stageCode == stageCode && s.photoAttribution.isNotEmpty) {
        return s.photoAttribution;
      }
    }
    return photoAttribution;
  }

  (double ph, double ec) targetForStage(GrowthStage stage) {
    final code = stageCodeOf(stage);
    for (final s in stages) {
      if (s.stageCode == code) {
        return (s.idealPh, s.idealEc);
      }
    }
    return ((phMin + phMax) / 2, (ecMin + ecMax) / 2);
  }

  AgriCropStage stageForAgeDays(int ageDays) {
    for (final s in stages) {
      if (ageDays >= s.dayStart && ageDays <= s.dayEnd) {
        return s;
      }
    }
    return stages.isNotEmpty
        ? stages.last
        : AgriCropStage(
            stageCode: 'vegetative',
            title: 'Sinh trưởng',
            dayStart: 1,
            dayEnd: cycleDaysMax,
            duration: cycleText,
            idealPh: (phMin + phMax) / 2,
            idealEc: (ecMin + ecMax) / 2,
            tips: const [],
          );
  }

  factory AgriCrop.fromJson(Map<String, dynamic> json) {
    return AgriCrop(
      id: (json['id'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      nameVi: (json['nameVi'] ?? '').toString(),
      nameEn: (json['nameEn'] ?? '').toString(),
      scientificName: (json['scientificName'] ?? '').toString(),
      category: (json['category'] ?? 'Rau ăn lá').toString(),
      emoji: (json['emoji'] ?? '🌱').toString(),
      cycleDaysMin: (json['cycleDaysMin'] as num?)?.toInt() ?? 30,
      cycleDaysMax: (json['cycleDaysMax'] as num?)?.toInt() ?? 60,
      phMin: (json['phMin'] as num?)?.toDouble() ?? 5.8,
      phMax: (json['phMax'] as num?)?.toDouble() ?? 6.4,
      ecMin: (json['ecMin'] as num?)?.toDouble() ?? 1.0,
      ecMax: (json['ecMax'] as num?)?.toDouble() ?? 1.8,
      sensitivityFactor: (json['sensitivityFactor'] as num?)?.toDouble() ?? 1.0,
      expertPhHighPenalty:
          (json['expertPhHighPenalty'] as num?)?.toDouble() ?? 0.0,
      sunlight: (json['sunlight'] ?? 'Nắng trung bình').toString(),
      watering: (json['watering'] ?? 'Đều ẩm').toString(),
      shortSummary: (json['shortSummary'] ?? '').toString(),
      accentColor:
          parseHexColor(json['accentHex']?.toString(), const Color(0xFF008744)),
      tintColor:
          parseHexColor(json['tintHex']?.toString(), const Color(0xFFEAF7EF)),
      sourceRef: (json['sourceRef'] ?? 'FAO EcoCrop').toString(),
      stages: (json['stages'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(AgriCropStage.fromJson)
          .toList(),
      cultivationConditions: CultivationConditions.fromJson(
        json['cultivationConditions'] as Map<String, dynamic>?,
      ),
      plantingGuide: PlantingGuide.fromJson(
        json['plantingGuide'] as Map<String, dynamic>?,
      ),
      companionCrops: CropPairList.fromJson(
        json['companionCrops'] as Map<String, dynamic>?,
      ),
      cropRotation: CropPairList.fromJson(
        json['cropRotation'] as Map<String, dynamic>?,
      ),
      topicTips: CropTopicTips.fromJson(
        json['topicTips'] as Map<String, dynamic>?,
      ),
      weeklyTimeline: (json['weeklyTimeline'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(CropWeeklyStageGuide.fromJson)
          .toList(),
      photoAsset: (json['photoAsset'] ?? '').toString(),
      photoAttribution: (json['photoAttribution'] ?? '').toString(),
    );
  }
}

class AgriDisease {
  final String id;
  final String slug;
  final String? eppoCode;
  final String nameVi;
  final String scientificName;
  final String agentType;
  final String severity;
  final List<String> affectedCrops;
  final List<String> affectedParts;
  final List<String> symptomTags;
  final String shortSymptom;
  final List<String> symptoms;
  final List<String> bioTreatments;
  final List<String> chemTreatments;
  final List<String> preventions;
  final String visualPattern;
  final String imageUrl;
  final String localAsset;
  final String imageAttribution;
  final Color accentColor;
  final Color tintColor;
  final String sourceRef;

  const AgriDisease({
    required this.id,
    required this.slug,
    this.eppoCode,
    required this.nameVi,
    required this.scientificName,
    required this.agentType,
    required this.severity,
    required this.affectedCrops,
    required this.affectedParts,
    required this.symptomTags,
    required this.shortSymptom,
    required this.symptoms,
    required this.bioTreatments,
    required this.chemTreatments,
    required this.preventions,
    this.visualPattern = 'spots_halo',
    this.imageUrl = '',
    this.localAsset = '',
    this.imageAttribution = '',
    required this.accentColor,
    required this.tintColor,
    required this.sourceRef,
  });

  IconData get icon {
    switch (agentType) {
      case 'Vi khuẩn':
        return Icons.coronavirus_outlined;
      case 'Nấm hại':
        return Icons.cloud_outlined;
      case 'Virus':
        return Icons.biotech_outlined;
      case 'Côn trùng':
        return Icons.bug_report_outlined;
      case 'Dinh dưỡng':
        return Icons.science_outlined;
      default:
        return Icons.healing_outlined;
    }
  }

  factory AgriDisease.fromJson(Map<String, dynamic> json) {
    return AgriDisease(
      id: (json['id'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      eppoCode: json['eppoCode']?.toString(),
      nameVi: (json['nameVi'] ?? '').toString(),
      scientificName: (json['scientificName'] ?? '').toString(),
      agentType: (json['agentType'] ?? 'Nấm hại').toString(),
      severity: (json['severity'] ?? 'Trung bình').toString(),
      affectedCrops: (json['affectedCrops'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      affectedParts: (json['affectedParts'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      symptomTags: (json['symptomTags'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      shortSymptom: (json['shortSymptom'] ?? '').toString(),
      symptoms: (json['symptoms'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      bioTreatments: (json['bioTreatments'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      chemTreatments: (json['chemTreatments'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      preventions: (json['preventions'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      visualPattern: (json['visualPattern'] ?? 'spots_halo').toString(),
      imageUrl: (json['imageUrl'] ?? '').toString(),
      localAsset: (json['localAsset'] ?? '').toString(),
      imageAttribution: (json['imageAttribution'] ?? '').toString(),
      accentColor:
          parseHexColor(json['accentHex']?.toString(), const Color(0xFFD32F2F)),
      tintColor:
          parseHexColor(json['tintHex']?.toString(), const Color(0xFFFDECEC)),
      sourceRef: (json['sourceRef'] ?? 'EPPO & CABI').toString(),
    );
  }
}

class MarketFertilizer {
  final String id;
  final String name;
  final String brand;
  final String npkLabel;
  final double nPct;
  final double pPct;
  final double kPct;
  final String fertilizerType;
  final List<String> suitableStages;
  final String usageGuide;
  final String priceRangeVnd;
  final String packUnit;
  final String highlights;

  const MarketFertilizer({
    required this.id,
    required this.name,
    required this.brand,
    required this.npkLabel,
    required this.nPct,
    required this.pPct,
    required this.kPct,
    required this.fertilizerType,
    required this.suitableStages,
    required this.usageGuide,
    required this.priceRangeVnd,
    required this.packUnit,
    required this.highlights,
  });

  factory MarketFertilizer.fromJson(Map<String, dynamic> json) {
    return MarketFertilizer(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      brand: (json['brand'] ?? '').toString(),
      npkLabel: (json['npkLabel'] ?? '').toString(),
      nPct: (json['nPct'] as num?)?.toDouble() ?? 0.0,
      pPct: (json['pPct'] as num?)?.toDouble() ?? 0.0,
      kPct: (json['kPct'] as num?)?.toDouble() ?? 0.0,
      fertilizerType: (json['fertilizerType'] ?? 'NPK Bón gốc').toString(),
      suitableStages: (json['suitableStages'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      usageGuide: (json['usageGuide'] ?? '').toString(),
      priceRangeVnd: (json['priceRangeVnd'] ?? '').toString(),
      packUnit: (json['packUnit'] ?? 'kg').toString(),
      highlights: (json['highlights'] ?? '').toString(),
    );
  }
}

class AgriTip {
  final String id;
  final String? cropId;
  final String topic;
  final String title;
  final String subtitle;
  final String iconKey;
  final Color color;
  final Color tint;
  final List<String> details;
  final String imageAsset;
  final String cropFocus;
  final String cropEmoji;
  final String actionLabel;
  final List<String> actionSteps;
  final List<String> applicableCropIds;
  final List<String> applicableFamilies;

  const AgriTip({
    required this.id,
    this.cropId,
    required this.topic,
    required this.title,
    required this.subtitle,
    required this.iconKey,
    required this.color,
    required this.tint,
    required this.details,
    this.imageAsset = '',
    this.cropFocus = '',
    this.cropEmoji = '🌱',
    this.actionLabel = '',
    this.actionSteps = const [],
    this.applicableCropIds = const [],
    this.applicableFamilies = const [],
  });

  bool get hasImageAsset => imageAsset.trim().isNotEmpty;

  String get displayCropFocus =>
      cropFocus.trim().isNotEmpty ? cropFocus.trim() : 'Nhiều loại cây trồng';

  String get displayActionLabel =>
      actionLabel.trim().isNotEmpty ? actionLabel.trim() : subtitle;

  bool appliesToCrop(AgriCrop crop) {
    if (cropId != null && cropId == crop.id) return true;
    if (applicableCropIds.contains(crop.id)) return true;
    return applicableCropIds.isEmpty && cropId == null;
  }

  String get applicabilitySummary {
    final cropCount = applicableCropIds.length;
    final hasAllFamilies = applicableFamilies.any(
      (f) => f.toLowerCase().contains('tất cả'),
    );
    if (cropCount >= 25 || (hasAllFamilies && cropCount >= 24)) {
      return 'Áp dụng toàn bộ $cropCount loài cây';
    }
    if (cropCount > 0 && applicableFamilies.isNotEmpty) {
      final shownFamilies = applicableFamilies.take(2).join(', ');
      final extra = applicableFamilies.length > 2
          ? ' +${applicableFamilies.length - 2} họ'
          : '';
      return 'Áp dụng cho $cropCount loài · $shownFamilies$extra';
    }
    if (cropCount > 0) {
      return 'Áp dụng cho $cropCount loài cây';
    }
    if (applicableFamilies.isNotEmpty) {
      return 'Áp dụng · ${applicableFamilies.take(2).join(', ')}';
    }
    return displayCropFocus;
  }

  IconData get icon {
    switch (iconKey) {
      case 'water_drop':
        return Icons.water_drop_outlined;
      case 'science':
        return Icons.science_outlined;
      case 'wb_sunny':
        return Icons.wb_sunny_outlined;
      case 'air':
        return Icons.air_rounded;
      case 'content_cut':
        return Icons.content_cut_outlined;
      case 'shield':
        return Icons.shield_outlined;
      case 'bug_report':
        return Icons.bug_report_outlined;
      case 'autorenew':
        return Icons.autorenew_rounded;
      case 'layers':
        return Icons.layers_outlined;
      case 'opacity':
        return Icons.opacity_outlined;
      case 'inventory_2':
        return Icons.inventory_2_outlined;
      case 'grid_view':
        return Icons.grid_view_rounded;
      case 'yard':
        return Icons.yard_outlined;
      case 'spa':
        return Icons.spa_outlined;
      case 'terrain':
        return Icons.terrain_outlined;
      case 'compost':
        return Icons.compost_outlined;
      case 'wb_shade':
        return Icons.wb_shade_outlined;
      case 'agriculture':
        return Icons.agriculture_outlined;
      case 'call_split':
        return Icons.call_split_rounded;
      case 'local_florist':
        return Icons.local_florist_outlined;
      case 'event_repeat':
        return Icons.event_repeat_outlined;
      case 'grain':
        return Icons.grain_outlined;
      default:
        return Icons.eco_outlined;
    }
  }

  static String _colorToHex(Color c) {
    final rgb = c.toARGB32() & 0x00FFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'cropId': cropId,
        'topic': topic,
        'title': title,
        'subtitle': subtitle,
        'iconKey': iconKey,
        'colorHex': _colorToHex(color),
        'tintHex': _colorToHex(tint),
        'imageAsset': imageAsset,
        'cropFocus': cropFocus,
        'cropEmoji': cropEmoji,
        'actionLabel': actionLabel,
        'actionSteps': actionSteps,
        'applicableCropIds': applicableCropIds,
        'applicableFamilies': applicableFamilies,
        'details': details,
      };

  static List<String> _parseStringList(dynamic raw) {
    if (raw is! List<dynamic>) return const <String>[];
    final result = <String>[];
    final seen = <String>{};
    for (final entry in raw) {
      final value = entry?.toString().trim() ?? '';
      if (value.isNotEmpty && seen.add(value)) {
        result.add(value);
      }
    }
    return result;
  }

  factory AgriTip.fromJson(Map<String, dynamic> json) {
    final parsedSteps = _parseStringList(json['actionSteps']);
    final parsedDetails = _parseStringList(json['details']);
    final parsedApplicableCropIds = _parseStringList(json['applicableCropIds']);
    final parsedApplicableFamilies =
        _parseStringList(json['applicableFamilies']);
    final rawEmoji = (json['cropEmoji'] ?? '').toString().trim();
    return AgriTip(
      id: (json['id'] ?? '').toString(),
      cropId: json['cropId']?.toString(),
      topic: (json['topic'] ?? 'Canh tác').toString(),
      title: (json['title'] ?? '').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      iconKey: (json['iconKey'] ?? 'eco').toString(),
      color: parseHexColor(json['colorHex']?.toString(), const Color(0xFF008744)),
      tint: parseHexColor(json['tintHex']?.toString(), const Color(0xFFEAF7EF)),
      details: parsedDetails,
      imageAsset: (json['imageAsset'] ?? '').toString().trim(),
      cropFocus: (json['cropFocus'] ?? '').toString().trim(),
      cropEmoji: rawEmoji.isNotEmpty ? rawEmoji : '🌱',
      actionLabel: (json['actionLabel'] ?? '').toString().trim(),
      actionSteps: parsedSteps,
      applicableCropIds: parsedApplicableCropIds,
      applicableFamilies: parsedApplicableFamilies,
    );
  }
}

typedef CultivationTip = AgriTip;

class UserTrackedCrop {
  final String id;
  final String cropId;
  final int plantCount;
  final DateTime plantedDate;
  final bool reminderEnabled;
  final String notes;

  const UserTrackedCrop({
    required this.id,
    required this.cropId,
    required this.plantCount,
    required this.plantedDate,
    this.reminderEnabled = false,
    this.notes = '',
  });

  int get ageDays {
    final diff = DateTime.now().difference(plantedDate).inDays + 1;
    return diff < 1 ? 1 : diff;
  }

  UserTrackedCrop copyWith({
    int? plantCount,
    DateTime? plantedDate,
    bool? reminderEnabled,
    String? notes,
  }) {
    return UserTrackedCrop(
      id: id,
      cropId: cropId,
      plantCount: plantCount ?? this.plantCount,
      plantedDate: plantedDate ?? this.plantedDate,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'cropId': cropId,
        'plantCount': plantCount,
        'plantedDate': plantedDate.toIso8601String().split('T').first,
        'reminderEnabled': reminderEnabled,
        'notes': notes,
      };

  factory UserTrackedCrop.fromJson(Map<String, dynamic> json) {
    final rawDate = (json['plantedDate'] ?? '').toString();
    final parsed = DateTime.tryParse(rawDate) ??
        DateTime.now().subtract(const Duration(days: 14));
    return UserTrackedCrop(
      id: (json['id'] ?? '').toString(),
      cropId: (json['cropId'] ?? '').toString(),
      plantCount: (json['plantCount'] as num?)?.toInt() ?? 20,
      plantedDate: parsed,
      reminderEnabled: json['reminderEnabled'] == true,
      notes: (json['notes'] ?? '').toString(),
    );
  }
}

class DiagnosisPrediction {
  final String diseaseId;
  final String nameVi;
  final String agentType;
  final double confidence;
  final List<String> matchedReasons;

  const DiagnosisPrediction({
    required this.diseaseId,
    required this.nameVi,
    required this.agentType,
    required this.confidence,
    required this.matchedReasons,
  });

  Map<String, dynamic> toJson() => {
        'diseaseId': diseaseId,
        'nameVi': nameVi,
        'agentType': agentType,
        'confidence': confidence,
        'matchedReasons': matchedReasons,
      };

  factory DiagnosisPrediction.fromJson(Map<String, dynamic> json) {
    return DiagnosisPrediction(
      diseaseId: (json['diseaseId'] ?? '').toString(),
      nameVi: (json['nameVi'] ?? '').toString(),
      agentType: (json['agentType'] ?? '').toString(),
      confidence: (json['confidence'] as num?)?.toDouble() ?? 50.0,
      matchedReasons: (json['matchedReasons'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class DiagnosisHistoryRecord {
  final String id;
  final String? cropId;
  final String cropName;
  final String method; // 'symptom' | 'image'
  final String affectedPart;
  final List<String> selectedSymptoms;
  final List<DiagnosisPrediction> predictions;
  final DateTime createdAt;

  const DiagnosisHistoryRecord({
    required this.id,
    this.cropId,
    required this.cropName,
    required this.method,
    required this.affectedPart,
    required this.selectedSymptoms,
    required this.predictions,
    required this.createdAt,
  });

  DiagnosisPrediction? get topPrediction =>
      predictions.isNotEmpty ? predictions.first : null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'cropId': cropId,
        'cropName': cropName,
        'method': method,
        'affectedPart': affectedPart,
        'selectedSymptoms': selectedSymptoms,
        'predictions': predictions.map((p) => p.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory DiagnosisHistoryRecord.fromJson(Map<String, dynamic> json) {
    return DiagnosisHistoryRecord(
      id: (json['id'] ?? '').toString(),
      cropId: json['cropId']?.toString(),
      cropName: (json['cropName'] ?? 'Cây trồng').toString(),
      method: (json['method'] ?? 'symptom').toString(),
      affectedPart: (json['affectedPart'] ?? 'Lá').toString(),
      selectedSymptoms: (json['selectedSymptoms'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      predictions: (json['predictions'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(DiagnosisPrediction.fromJson)
          .toList(),
      createdAt:
          DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
              DateTime.now(),
    );
  }
}

/// Bản ghi "Tính toán gần đây" (Lưu tối đa 20 kết quả gần nhất cho 4 công cụ kinh tế & công cụ liều lượng).
class RecentCalculationRecord {
  final String id;
  final String toolType; // 'break_even_yield' | 'max_budget' | 'profit' | 'break_even_price' | 'dosage'
  final String toolTitle;
  final String inputSummary;
  final String primaryResult;
  final String secondaryDetail;
  final DateTime createdAt;

  const RecentCalculationRecord({
    required this.id,
    required this.toolType,
    required this.toolTitle,
    required this.inputSummary,
    required this.primaryResult,
    this.secondaryDetail = '',
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'toolType': toolType,
        'toolTitle': toolTitle,
        'inputSummary': inputSummary,
        'primaryResult': primaryResult,
        'secondaryDetail': secondaryDetail,
        'createdAt': createdAt.toIso8601String(),
      };

  factory RecentCalculationRecord.fromJson(Map<String, dynamic> json) {
    return RecentCalculationRecord(
      id: (json['id'] ?? '').toString(),
      toolType: (json['toolType'] ?? 'profit').toString(),
      toolTitle: (json['toolTitle'] ?? 'Tính toán').toString(),
      inputSummary: (json['inputSummary'] ?? '').toString(),
      primaryResult: (json['primaryResult'] ?? '').toString(),
      secondaryDetail: (json['secondaryDetail'] ?? '').toString(),
      createdAt:
          DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
              DateTime.now(),
    );
  }
}

class SavedNutritionRecipe {
  final String id;
  final String title;
  final int totalPlants;
  final String timeLabel;
  final bool isMultiCluster;
  final double ph;
  final double ec;
  final String summary;
  final DateTime createdAt;

  const SavedNutritionRecipe({
    required this.id,
    required this.title,
    required this.totalPlants,
    required this.timeLabel,
    required this.isMultiCluster,
    required this.ph,
    required this.ec,
    required this.summary,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'totalPlants': totalPlants,
        'timeLabel': timeLabel,
        'isMultiCluster': isMultiCluster,
        'ph': ph,
        'ec': ec,
        'summary': summary,
        'createdAt': createdAt.toIso8601String(),
      };

  factory SavedNutritionRecipe.fromJson(Map<String, dynamic> json) {
    return SavedNutritionRecipe(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Công thức pH & EC').toString(),
      totalPlants: (json['totalPlants'] as num?)?.toInt() ?? 0,
      timeLabel: (json['timeLabel'] ?? 'Sáng mát').toString(),
      isMultiCluster: json['isMultiCluster'] == true,
      ph: (json['ph'] as num?)?.toDouble() ?? 6.0,
      ec: (json['ec'] as num?)?.toDouble() ?? 1.2,
      summary: (json['summary'] ?? '').toString(),
      createdAt:
          DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
              DateTime.now(),
    );
  }
}

class WeatherCity {
  final String key;
  final String name;
  final double lat;
  final double lon;

  const WeatherCity({
    required this.key,
    required this.name,
    required this.lat,
    required this.lon,
  });

  static const List<WeatherCity> presets = [
    WeatherCity(key: 'da_lat', name: 'Đà Lạt, Lâm Đồng', lat: 11.9404, lon: 108.4583),
    WeatherCity(key: 'ha_noi', name: 'Hà Nội', lat: 21.0285, lon: 105.8542),
    WeatherCity(key: 'ho_chi_minh', name: 'TP. Hồ Chí Minh', lat: 10.8231, lon: 106.6297),
    WeatherCity(key: 'moc_chau', name: 'Mộc Châu, Sơn La', lat: 20.8442, lon: 104.6406),
    WeatherCity(key: 'can_tho', name: 'Cần Thơ', lat: 10.0452, lon: 105.7469),
    WeatherCity(key: 'buon_ma_thuot', name: 'Buôn Ma Thuột', lat: 12.6667, lon: 108.0500),
  ];
}

class WeatherAdvisory {
  final String locationName;
  final double temperatureC;
  final int humidityPct;
  final double windSpeedKmh;
  final int rainProbabilityPct;
  final String conditionVi;
  final String sprayStatus;
  final String sprayLevel; // 'good' | 'caution' | 'bad'
  final String sprayAdvice;
  final String fungalRiskLevel; // 'Thấp' | 'Trung bình' | 'Cao'
  final String fungalAlert;
  final String recommendedWeatherScenario; // 'mild' | 'extremeSunny' | 'heavyRain'
  final bool isLiveOpenMeteo;

  const WeatherAdvisory({
    required this.locationName,
    required this.temperatureC,
    required this.humidityPct,
    required this.windSpeedKmh,
    required this.rainProbabilityPct,
    required this.conditionVi,
    required this.sprayStatus,
    required this.sprayLevel,
    required this.sprayAdvice,
    required this.fungalRiskLevel,
    required this.fungalAlert,
    required this.recommendedWeatherScenario,
    required this.isLiveOpenMeteo,
  });

  factory WeatherAdvisory.fallback(String locationName) {
    return WeatherAdvisory(
      locationName: locationName,
      temperatureC: 25.5,
      humidityPct: 68,
      windSpeedKmh: 8.5,
      rainProbabilityPct: 20,
      conditionVi: 'Nắng nhẹ, ít mây',
      sprayStatus: 'Thuận lợi',
      sprayLevel: 'good',
      sprayAdvice: 'Gió nhẹ, ít mưa — thích hợp để tưới phân và phun sinh học.',
      fungalRiskLevel: 'Thấp',
      fungalAlert: 'Nguy cơ nấm thấp; kiểm tra độ ẩm sáng sớm.',
      recommendedWeatherScenario: 'mild',
      isLiveOpenMeteo: false,
    );
  }

  factory WeatherAdvisory.fromApiJson(Map<String, dynamic> json) {
    final spray = json['sprayWindow'] as Map<String, dynamic>? ?? const {};
    final fungal = json['fungalRisk'] as Map<String, dynamic>? ?? const {};
    return WeatherAdvisory(
      locationName: (json['locationName'] ?? 'Đà Lạt, Lâm Đồng').toString(),
      temperatureC: (json['temperatureC'] as num?)?.toDouble() ?? 26.0,
      humidityPct: (json['humidityPct'] as num?)?.toInt() ?? 70,
      windSpeedKmh: (json['windSpeedKmh'] as num?)?.toDouble() ?? 9.0,
      rainProbabilityPct: (json['rainProbabilityPct'] as num?)?.toInt() ?? 20,
      conditionVi: (json['conditionVi'] ?? 'Nắng nhẹ').toString(),
      sprayStatus: (spray['status'] ?? 'Thuận lợi').toString(),
      sprayLevel: (spray['level'] ?? 'good').toString(),
      sprayAdvice: (spray['advice'] ?? '').toString(),
      fungalRiskLevel: (fungal['level'] ?? 'Thấp').toString(),
      fungalAlert: (fungal['alert'] ?? '').toString(),
      recommendedWeatherScenario:
          (json['recommendedWeatherScenario'] ?? 'mild').toString(),
      isLiveOpenMeteo: json['isLiveOpenMeteo'] == true,
    );
  }
}

class CommunityCommentModel {
  final String id;
  final String author;
  final String content;
  final bool isExpertAnswer;
  final DateTime createdAt;
  final String? imageBase64;

  const CommunityCommentModel({
    this.imageBase64,
    required this.id,
    required this.author,
    required this.content,
    required this.isExpertAnswer,
    required this.createdAt,
  });

  CommunityCommentModel copyWith({
    String? id,
    String? author,
    String? content,
    bool? isExpertAnswer,
    DateTime? createdAt,
    String? imageBase64,
  }) {
    return CommunityCommentModel(
      id: id ?? this.id,
      author: author ?? this.author,
      content: content ?? this.content,
      isExpertAnswer: isExpertAnswer ?? this.isExpertAnswer,
      createdAt: createdAt ?? this.createdAt,
      imageBase64: imageBase64 ?? this.imageBase64,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'author': author,
        'content': content,
        'isExpertAnswer': isExpertAnswer,
        if (imageBase64 != null) 'imageBase64': imageBase64,
        'createdAt': createdAt.toIso8601String(),
      };

  factory CommunityCommentModel.fromJson(Map<String, dynamic> json) {
    return CommunityCommentModel(
      id: (json['id'] ?? '').toString(),
      author: (json['author'] ?? 'Thành viên').toString(),
      content: (json['content'] ?? '').toString(),
      isExpertAnswer: json['isExpertAnswer'] == true,
      imageBase64: json['imageBase64'] is String &&
              (json['imageBase64'] as String).isNotEmpty
          ? json['imageBase64'] as String
          : null,
      createdAt:
          DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
              DateTime.now(),
    );
  }
}

class CommunityPostModel {
  final String id;
  final String author;
  final String location;
  final String? cropId;
  final String cropTag;
  final String cropEmoji;
  final String content;
  final int likesCount;
  final bool likedByMe;
  final bool hasExpertReply;
  final List<CommunityCommentModel> comments;
  final DateTime createdAt;
  final List<String> imagesBase64; // max 3

  const CommunityPostModel({
    this.imagesBase64 = const [],
    required this.id,
    required this.author,
    required this.location,
    this.cropId,
    required this.cropTag,
    required this.cropEmoji,
    required this.content,
    required this.likesCount,
    required this.likedByMe,
    required this.hasExpertReply,
    required this.comments,
    required this.createdAt,
  });

  CommunityPostModel copyWith({
    String? id,
    String? author,
    String? location,
    int? likesCount,
    bool? likedByMe,
    bool? hasExpertReply,
    List<CommunityCommentModel>? comments,
    List<String>? imagesBase64,
  }) {
    return CommunityPostModel(
      id: id ?? this.id,
      author: author ?? this.author,
      location: location ?? this.location,
      cropId: cropId,
      cropTag: cropTag,
      cropEmoji: cropEmoji,
      content: content,
      likesCount: likesCount ?? this.likesCount,
      likedByMe: likedByMe ?? this.likedByMe,
      hasExpertReply: hasExpertReply ?? this.hasExpertReply,
      comments: comments ?? this.comments,
      createdAt: createdAt,
      imagesBase64: imagesBase64 ?? this.imagesBase64,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'author': author,
        'location': location,
        'cropId': cropId,
        'cropTag': cropTag,
        'cropEmoji': cropEmoji,
        'content': content,
        'likesCount': likesCount,
        'likedByMe': likedByMe,
        'hasExpertReply': hasExpertReply,
        'comments': comments.map((c) => c.toJson()).toList(),
        'imagesBase64': imagesBase64,
        'createdAt': createdAt.toIso8601String(),
      };

  factory CommunityPostModel.fromJson(Map<String, dynamic> json) {
    return CommunityPostModel(
      id: (json['id'] ?? '').toString(),
      author: (json['author'] ?? 'Nông dân').toString(),
      location: (json['location'] ?? 'Việt Nam').toString(),
      cropId: json['cropId']?.toString(),
      cropTag: (json['cropTag'] ?? 'Chung').toString(),
      cropEmoji: (json['cropEmoji'] ?? '🌱').toString(),
      content: (json['content'] ?? '').toString(),
      likesCount: (json['likesCount'] as num?)?.toInt() ?? 0,
      likedByMe: json['likedByMe'] == true,
      hasExpertReply: json['hasExpertReply'] == true,
      comments: (json['comments'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(CommunityCommentModel.fromJson)
          .toList(),
      imagesBase64: (json['imagesBase64'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .where((s) => s.isNotEmpty)
          .take(3)
          .toList(),
      createdAt:
          DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
              DateTime.now(),
    );
  }
}

class AgriNewsArticle {
  final String id;
  final String title;
  final String summary;
  final String content;
  final String category;
  final String source;
  final String publishedAt;
  final int readMinutes;
  final String localImageAsset;
  final List<String> tags;
  final bool isFeatured;

  const AgriNewsArticle({
    required this.id,
    required this.title,
    required this.summary,
    required this.content,
    required this.category,
    required this.source,
    required this.publishedAt,
    this.readMinutes = 3,
    this.localImageAsset = '',
    this.tags = const [],
    this.isFeatured = false,
  });

  factory AgriNewsArticle.fromJson(Map<String, dynamic> json) {
    return AgriNewsArticle(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      summary: (json['summary'] ?? '').toString(),
      content: (json['content'] ?? '').toString(),
      category: (json['category'] ?? 'Kỹ thuật mới').toString(),
      source: (json['source'] ?? 'Bản tin Nông nghiệp').toString(),
      publishedAt: (json['publishedAt'] ?? '').toString(),
      readMinutes: (json['readMinutes'] as num?)?.toInt() ?? 3,
      localImageAsset: (json['localImageAsset'] ?? '').toString(),
      tags: (json['tags'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      isFeatured: json['isFeatured'] == true,
    );
  }
}
