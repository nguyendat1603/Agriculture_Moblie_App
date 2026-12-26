import '../../../domain/entities/crop_bed.dart';

/// Mẫu thông số nông học của một loại cây trồng theo 4 giai đoạn sinh trưởng.
class CropPresetTemplate {
  final String cropType;
  final String icon;
  final double sensitivityFactor;
  final double expertPhHighPenalty;
  final String agronomicNote;
  final Map<GrowthStage, (double ph, double ec)> stageTargets;

  const CropPresetTemplate({
    required this.cropType,
    required this.icon,
    required this.sensitivityFactor,
    this.expertPhHighPenalty = 0.0,
    required this.agronomicNote,
    required this.stageTargets,
  });

  (double ph, double ec) targetForStage(GrowthStage stage) {
    return stageTargets[stage] ?? const (6.0, 1.5);
  }
}

/// Thư viện cây trồng chuẩn nông học (Plantix Crop Library) với 4 giai đoạn sinh trưởng.
class PlantixCropLibrary {
  PlantixCropLibrary._();

  static const List<CropPresetTemplate> presets = [
    CropPresetTemplate(
      cropType: 'Rau xà lách',
      icon: '🥬',
      sensitivityFactor: 2.0,
      expertPhHighPenalty: 0.0,
      agronomicNote:
          'Rau ăn lá thân mềm, nhạy cảm cao với muối khoáng; EC > 1.3 mS/cm dưới nắng gắt gây cháy lá, thối rễ.',
      stageTargets: {
        GrowthStage.seedling: (5.8, 0.8),
        GrowthStage.vegetative: (5.8, 1.2),
        GrowthStage.flowering: (6.0, 1.3),
        GrowthStage.fruiting: (6.0, 1.1),
      },
    ),
    CropPresetTemplate(
      cropType: 'Rau cải ngọt',
      icon: '🌿',
      sensitivityFactor: 1.0,
      expertPhHighPenalty: 0.0,
      agronomicNote:
          'Cần dinh dưỡng đậm đặc để phát triển bẹ và lá lớn; chịu đựng thiếu hụt ngắn hạn tốt.',
      stageTargets: {
        GrowthStage.seedling: (6.2, 1.2),
        GrowthStage.vegetative: (6.4, 1.8),
        GrowthStage.flowering: (6.4, 2.0),
        GrowthStage.fruiting: (6.3, 1.6),
      },
    ),
    CropPresetTemplate(
      cropType: 'Cà chua',
      icon: '🍅',
      sensitivityFactor: 1.4,
      expertPhHighPenalty: 0.5,
      agronomicNote:
          'Giai đoạn ra hoa và nuôi quả cần Kali/EC cao (2.5 - 3.0 mS/cm), dễ phân hóa xa với rau ăn lá.',
      stageTargets: {
        GrowthStage.seedling: (6.0, 1.2),
        GrowthStage.vegetative: (6.0, 2.0),
        GrowthStage.flowering: (6.2, 2.4),
        GrowthStage.fruiting: (6.3, 2.6),
      },
    ),
    CropPresetTemplate(
      cropType: 'Dâu tây',
      icon: '🍓',
      sensitivityFactor: 2.2,
      expertPhHighPenalty: 0.8,
      agronomicNote:
          'Bộ rễ cực kỳ nhạy cảm với EC cao và pH kiềm (dễ bó rễ thiếu sắt); ưu tiên cấp đầu hàng đợi thủy lực.',
      stageTargets: {
        GrowthStage.seedling: (5.6, 0.8),
        GrowthStage.vegetative: (5.8, 1.1),
        GrowthStage.flowering: (5.8, 1.3),
        GrowthStage.fruiting: (5.9, 1.6),
      },
    ),
    CropPresetTemplate(
      cropType: 'Dưa lưới',
      icon: '🍈',
      sensitivityFactor: 1.3,
      expertPhHighPenalty: 0.4,
      agronomicNote:
          'Tăng mạnh nhu cầu EC ở giai đoạn tạo lưới và tích đường nuôi quả.',
      stageTargets: {
        GrowthStage.seedling: (6.0, 1.2),
        GrowthStage.vegetative: (6.1, 1.8),
        GrowthStage.flowering: (6.3, 2.2),
        GrowthStage.fruiting: (6.5, 2.6),
      },
    ),
    CropPresetTemplate(
      cropType: 'Ớt chuông',
      icon: '🫑',
      sensitivityFactor: 1.5,
      expertPhHighPenalty: 0.6,
      agronomicNote:
          'Cần giữ pH ổn định quanh 5.8 - 6.2 để hấp thụ Canxi, chống thối đáy quả và bó rễ.',
      stageTargets: {
        GrowthStage.seedling: (5.8, 1.3),
        GrowthStage.vegetative: (6.0, 1.8),
        GrowthStage.flowering: (6.1, 2.2),
        GrowthStage.fruiting: (6.2, 2.4),
      },
    ),
    CropPresetTemplate(
      cropType: 'Dưa chuột',
      icon: '🥒',
      sensitivityFactor: 1.6,
      expertPhHighPenalty: 0.3,
      agronomicNote:
          'Bốc thoát hơi nước rất lớn vào buổi trưa (Khối 2), cần hạ thấp EC trưa để ưu tiên hút nước.',
      stageTargets: {
        GrowthStage.seedling: (5.6, 1.1),
        GrowthStage.vegetative: (5.8, 1.6),
        GrowthStage.flowering: (5.9, 1.9),
        GrowthStage.fruiting: (6.0, 2.2),
      },
    ),
    CropPresetTemplate(
      cropType: 'Rau muống',
      icon: '🌱',
      sensitivityFactor: 0.9,
      expertPhHighPenalty: 0.0,
      agronomicNote:
          'Sức chống chịu cao, ưa đạm và khoáng đậm đặc ở giai đoạn phát triển thân lá.',
      stageTargets: {
        GrowthStage.seedling: (6.0, 1.2),
        GrowthStage.vegetative: (6.3, 1.9),
        GrowthStage.flowering: (6.4, 2.1),
        GrowthStage.fruiting: (6.3, 1.8),
      },
    ),
  ];

  static CropPresetTemplate? tryFindByType(String cropType) {
    for (final p in presets) {
      if (p.cropType == cropType) return p;
    }
    return null;
  }

  static CropPresetTemplate findByType(String cropType) {
    return tryFindByType(cropType) ?? presets.first;
  }
}
