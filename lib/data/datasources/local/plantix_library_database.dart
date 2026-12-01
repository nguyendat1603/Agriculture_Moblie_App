import 'package:flutter/material.dart';

import '../../../domain/entities/crop_bed.dart';

/// Mô hình 1 giai đoạn chăm sóc ngắn gọn trong Thư viện Cây trồng.
class CropStageGuide {
  final GrowthStage stage;
  final String title;
  final String duration;
  final double idealPh;
  final double idealEc;
  final List<String> tips;

  const CropStageGuide({
    required this.stage,
    required this.title,
    required this.duration,
    required this.idealPh,
    required this.idealEc,
    required this.tips,
  });
}

/// Thông tin 1 loại cây trồng trong Thư viện Plantix (thuần tra cứu, không cảm biến).
class LibraryCrop {
  final String id;
  final String name;
  final String emoji;
  final String category;
  final String cycleText;
  final String sunlight;
  final String watering;
  final String phRange;
  final String ecRange;
  final Color accentColor;
  final Color tintColor;
  final String shortSummary;
  final List<CropStageGuide> stages;

  const LibraryCrop({
    required this.id,
    required this.name,
    required this.emoji,
    required this.category,
    required this.cycleText,
    required this.sunlight,
    required this.watering,
    required this.phRange,
    required this.ecRange,
    required this.accentColor,
    required this.tintColor,
    required this.shortSummary,
    required this.stages,
  });
}

/// Thông tin 1 loại sâu bệnh / rối loạn dinh dưỡng trong Thư viện Sâu bệnh.
class LibraryDisease {
  final String id;
  final String name;
  final String category; // Vi khuẩn, Nấm hại, Côn trùng, Dinh dưỡng
  final String severity; // Cao, Trung bình, Nhẹ
  final IconData icon;
  final Color accentColor;
  final Color tintColor;
  final List<String> affectedCrops;
  final String shortSymptom;
  final List<String> symptoms;
  final List<String> bioTreatments;
  final List<String> chemTreatments;
  final List<String> preventions;

  const LibraryDisease({
    required this.id,
    required this.name,
    required this.category,
    required this.severity,
    required this.icon,
    required this.accentColor,
    required this.tintColor,
    required this.affectedCrops,
    required this.shortSymptom,
    required this.symptoms,
    required this.bioTreatments,
    required this.chemTreatments,
    required this.preventions,
  });
}

/// Mẹo canh tác nhanh.
class CareTipItem {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color tint;
  final List<String> details;

  const CareTipItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.tint,
    required this.details,
  });
}

/// Bài hỏi đáp trong Cộng đồng.
class CommunityPost {
  final String id;
  final String author;
  final String location;
  final String timeAgo;
  final String cropTag;
  final String cropEmoji;
  final String question;
  final int likes;
  final int comments;
  final String? expertName;
  final String? expertReply;
  final Color bannerTint;

  const CommunityPost({
    required this.id,
    required this.author,
    required this.location,
    required this.timeAgo,
    required this.cropTag,
    required this.cropEmoji,
    required this.question,
    required this.likes,
    required this.comments,
    this.expertName,
    this.expertReply,
    required this.bannerTint,
  });
}

/// Dữ liệu giả lập (Dummy Library Database) chuẩn Plantix.
class PlantixLibraryDatabase {
  PlantixLibraryDatabase._();

  static const List<LibraryCrop> crops = [
    LibraryCrop(
      id: 'tomato',
      name: 'Cà chua',
      emoji: '🍅',
      category: 'Cây ăn quả',
      cycleText: '75 – 90 ngày',
      sunlight: 'Nắng nhiều',
      watering: 'Đều ẩm mỗi ngày',
      phRange: '6.0 – 6.3',
      ecRange: '1.8 – 2.6',
      accentColor: Color(0xFFD93829),
      tintColor: Color(0xFFFDECEB),
      shortSummary: 'Ưa sáng, cần tăng Kali và EC khi bước vào giai đoạn nuôi quả.',
      stages: [
        CropStageGuide(
          stage: GrowthStage.seedling,
          title: 'Cây con',
          duration: 'Tuần 1 – 2',
          idealPh: 6.0,
          idealEc: 1.2,
          tips: [
            'Giữ ẩm nhẹ, tránh úng gốc gây chết cây con.',
            'Che nắng gắt buổi trưa trong 7 ngày đầu sau trồng.',
          ],
        ),
        CropStageGuide(
          stage: GrowthStage.vegetative,
          title: 'Sinh trưởng',
          duration: 'Tuần 3 – 5',
          idealPh: 6.0,
          idealEc: 2.0,
          tips: [
            'Làm giàn leo và tỉa nhánh nách phía dưới tán.',
            'Bổ sung Đạm cân đối giúp thân mập, lá xanh dày.',
          ],
        ),
        CropStageGuide(
          stage: GrowthStage.flowering,
          title: 'Ra hoa',
          duration: 'Tuần 6 – 8',
          idealPh: 6.2,
          idealEc: 2.4,
          tips: [
            'Bổ sung Canxi và Bo để tăng tỷ lệ đậu quả.',
            'Tránh tưới phun lên hoa vào buổi chiều tối.',
          ],
        ),
        CropStageGuide(
          stage: GrowthStage.fruiting,
          title: 'Nuôi quả',
          duration: 'Tuần 9 – 12',
          idealPh: 6.3,
          idealEc: 2.6,
          tips: [
            'Tăng Kali giúp quả chắc, đỏ đều và ngọt hơn.',
            'Tỉa lá già sát gốc để thông thoáng, ngừa nấm sương mai.',
          ],
        ),
      ],
    ),
    LibraryCrop(
      id: 'lettuce',
      name: 'Rau xà lách',
      emoji: '🥬',
      category: 'Rau ăn lá',
      cycleText: '35 – 45 ngày',
      sunlight: 'Nắng nhẹ / Mát',
      watering: '2 lần / ngày',
      phRange: '5.8 – 6.0',
      ecRange: '0.8 – 1.3',
      accentColor: Color(0xFF1B8A4C),
      tintColor: Color(0xFFEAF7EF),
      shortSummary: 'Rễ nhạy cảm với nồng độ phân cao; ưu tiên pha loãng ngày nắng.',
      stages: [
        CropStageGuide(
          stage: GrowthStage.seedling,
          title: 'Cây con',
          duration: 'Ngày 1 – 10',
          idealPh: 5.8,
          idealEc: 0.8,
          tips: [
            'Dùng dung dịch loãng (EC ~0.8) để tránh cháy rễ non.',
            'Giữ nhiệt độ mát dưới 25°C giúp nảy mầm đều.',
          ],
        ),
        CropStageGuide(
          stage: GrowthStage.vegetative,
          title: 'Phát triển lá',
          duration: 'Ngày 11 – 30',
          idealPh: 5.8,
          idealEc: 1.2,
          tips: [
            'Duy trì pH 5.8 giúp hấp thụ Canxi tốt, ngừa cháy rìa lá.',
            'Không tưới đẫm vào ban đêm để tránh thối nhũn.',
          ],
        ),
        CropStageGuide(
          stage: GrowthStage.fruiting,
          title: 'Thu hoạch',
          duration: 'Ngày 31 – 45',
          idealPh: 6.0,
          idealEc: 1.1,
          tips: [
            'Giảm nhẹ nồng độ phân 5 ngày trước thu hoạch giúp rau giòn ngọt.',
            'Thu hoạch vào sáng sớm để giữ độ tươi lâu nhất.',
          ],
        ),
      ],
    ),
    LibraryCrop(
      id: 'strawberry',
      name: 'Dâu tây',
      emoji: '🍓',
      category: 'Cây ăn quả',
      cycleText: '90 – 120 ngày',
      sunlight: 'Mát, sáng nhẹ',
      watering: 'Tưới gốc đều',
      phRange: '5.6 – 5.9',
      ecRange: '0.8 – 1.6',
      accentColor: Color(0xFFE11D48),
      tintColor: Color(0xFFFFEEF2),
      shortSummary: 'Ưa đất hơi chua (pH 5.8) và nồng độ dinh dưỡng dịu nhẹ.',
      stages: [
        CropStageGuide(
          stage: GrowthStage.seedling,
          title: 'Cây con',
          duration: 'Tuần 1 – 3',
          idealPh: 5.6,
          idealEc: 0.8,
          tips: [
            'Không lấp đất quá cổ rễ khi trồng mới.',
            'Duy trì giá thể tơi xốp, thoát nước nhanh.',
          ],
        ),
        CropStageGuide(
          stage: GrowthStage.vegetative,
          title: 'Sinh trưởng',
          duration: 'Tuần 4 – 7',
          idealPh: 5.8,
          idealEc: 1.1,
          tips: [
            'Ngắt bỏ ngó (dây bò) để tập trung dinh dưỡng nuôi thân mẹ.',
            'Bổ sung vi lượng Sắt nếu thấy lá non bị vàng gân.',
          ],
        ),
        CropStageGuide(
          stage: GrowthStage.flowering,
          title: 'Ra hoa',
          duration: 'Tuần 8 – 10',
          idealPh: 5.8,
          idealEc: 1.3,
          tips: [
            'Hạn chế phun nước trực tiếp vào nhụy hoa.',
            'Tỉa bớt hoa nhỏ để quả chính to và đồng đều.',
          ],
        ),
        CropStageGuide(
          stage: GrowthStage.fruiting,
          title: 'Nuôi quả',
          duration: 'Tuần 11+',
          idealPh: 5.9,
          idealEc: 1.6,
          tips: [
            'Lót rơm hoặc màng phủ tránh quả chạm đất ẩm.',
            'Tăng Kali nhẹ giúp dâu lên màu đỏ đẹp và thơm.',
          ],
        ),
      ],
    ),
    LibraryCrop(
      id: 'mustard',
      name: 'Rau cải ngọt',
      emoji: '🌿',
      category: 'Rau ăn lá',
      cycleText: '30 – 35 ngày',
      sunlight: 'Nắng trung bình',
      watering: '2 lần / ngày',
      phRange: '6.2 – 6.4',
      ecRange: '1.2 – 1.8',
      accentColor: Color(0xFF0D9488),
      tintColor: Color(0xFFE8FAF8),
      shortSummary: 'Dễ trồng, lớn nhanh, ưa dinh dưỡng khá đậm ở giai đoạn vươn bẹ.',
      stages: [
        CropStageGuide(
          stage: GrowthStage.seedling,
          title: 'Cây con',
          duration: 'Ngày 1 – 10',
          idealPh: 6.2,
          idealEc: 1.2,
          tips: [
            'Tỉa thưa cây yếu khi cây có 2–3 lá thật.',
            'Phủ lưới chống côn trùng ngăn bọ nhảy ăn lá.',
          ],
        ),
        CropStageGuide(
          stage: GrowthStage.vegetative,
          title: 'Phát triển bẹ',
          duration: 'Ngày 11 – 25',
          idealPh: 6.4,
          idealEc: 1.8,
          tips: [
            'Cung cấp đủ Đạm và nước để bẹ rau mọng, không bị xơ.',
            'Kiểm tra mặt dưới lá thường xuyên ngừa sâu tơ.',
          ],
        ),
        CropStageGuide(
          stage: GrowthStage.fruiting,
          title: 'Thu hoạch',
          duration: 'Ngày 26 – 35',
          idealPh: 6.3,
          idealEc: 1.6,
          tips: [
            'Ngưng bón phân đạm trước khi thu hoạch ít nhất 7 ngày.',
            'Thu hoạch trước khi cây trổ ngồng hoa.',
          ],
        ),
      ],
    ),
    LibraryCrop(
      id: 'cucumber',
      name: 'Dưa chuột',
      emoji: '🥒',
      category: 'Cây ăn quả',
      cycleText: '50 – 65 ngày',
      sunlight: 'Nắng nhiều',
      watering: 'Ưa ẩm, thoát nước tốt',
      phRange: '5.6 – 6.0',
      ecRange: '1.1 – 2.2',
      accentColor: Color(0xFF15803D),
      tintColor: Color(0xFFECFDF3),
      shortSummary: 'Thoát hơi nước mạnh vào buổi trưa; cần đủ nước để quả không bị đắng.',
      stages: [
        CropStageGuide(
          stage: GrowthStage.seedling,
          title: 'Cây con',
          duration: 'Tuần 1 – 2',
          idealPh: 5.6,
          idealEc: 1.1,
          tips: ['Giữ ẩm ổn định, tránh gió lùa mạnh làm gãy thân non.'],
        ),
        CropStageGuide(
          stage: GrowthStage.vegetative,
          title: 'Leo giàn',
          duration: 'Tuần 3 – 4',
          idealPh: 5.8,
          idealEc: 1.6,
          tips: ['Bấm chồi nách ở 4–5 đốt gốc đầu tiên để cây leo khỏe.'],
        ),
        CropStageGuide(
          stage: GrowthStage.fruiting,
          title: 'Đậu quả',
          duration: 'Tuần 5 – 8',
          idealPh: 6.0,
          idealEc: 2.2,
          tips: ['Thu hoạch quả đều đặn mỗi 2 ngày giúp cây tiếp tục ra trái.'],
        ),
      ],
    ),
    LibraryCrop(
      id: 'bell_pepper',
      name: 'Ớt chuông',
      emoji: '🫑',
      category: 'Cây ăn quả',
      cycleText: '80 – 100 ngày',
      sunlight: 'Nắng nhiều',
      watering: 'Đều độ ẩm',
      phRange: '5.8 – 6.2',
      ecRange: '1.3 – 2.4',
      accentColor: Color(0xFFD97706),
      tintColor: Color(0xFFFFF7E6),
      shortSummary: 'Cần pH ổn định quanh 6.0 và đủ Canxi để phòng thối đáy quả.',
      stages: [
        CropStageGuide(
          stage: GrowthStage.seedling,
          title: 'Cây con',
          duration: 'Tuần 1 – 3',
          idealPh: 5.8,
          idealEc: 1.3,
          tips: ['Đặt nơi nhiều ánh sáng giúp cây không bị vống cao.'],
        ),
        CropStageGuide(
          stage: GrowthStage.flowering,
          title: 'Ra hoa',
          duration: 'Tuần 4 – 7',
          idealPh: 6.1,
          idealEc: 2.2,
          tips: ['Tỉa bỏ bông hoa đầu tiên ở chạc ba để cây phân tán khỏe.'],
        ),
        CropStageGuide(
          stage: GrowthStage.fruiting,
          title: 'Nuôi quả',
          duration: 'Tuần 8 – 13',
          idealPh: 6.2,
          idealEc: 2.4,
          tips: ['Bổ sung Canxi đều đặn ngừa bệnh thối đít trái.'],
        ),
      ],
    ),
  ];

  static const List<LibraryDisease> diseases = [
    LibraryDisease(
      id: 'bacterial_spot',
      name: 'Đốm lá vi khuẩn',
      category: 'Vi khuẩn',
      severity: 'Cao',
      icon: Icons.coronavirus_outlined,
      accentColor: Color(0xFFD32F2F),
      tintColor: Color(0xFFFDECEC),
      affectedCrops: ['Cà chua', 'Ớt chuông'],
      shortSymptom: 'Đốm nhỏ màu nâu đen có viền vàng trên mặt lá.',
      symptoms: [
        'Xuất hiện chấm nhỏ sũng nước, sau chuyển nâu sẫm có quầng vàng.',
        'Lá bị nặng dễ vàng úa và rụng sớm từ tán dưới lên.',
      ],
      bioTreatments: [
        'Cắt bỏ lá bệnh đem tiêu hủy xa vườn.',
        'Phun chế phẩm sinh học gốc Đồng (Copper Hydroxide) hoặc Bacillus subtilis.',
      ],
      chemTreatments: [
        'Dùng thuốc trừ vi khuẩn gốc Kasugamycin hoặc Streptomycin theo liều nhãn.',
      ],
      preventions: [
        'Không tưới phun lên lá vào buổi chiều tối.',
        'Giữ mật độ trồng thông thoáng và vệ sinh dụng cụ cắt tỉa.',
      ],
    ),
    LibraryDisease(
      id: 'late_blight',
      name: 'Sương mai (Mốc sương)',
      category: 'Nấm hại',
      severity: 'Cao',
      icon: Icons.cloud_outlined,
      accentColor: Color(0xFF7C3AED),
      tintColor: Color(0xFFF3EEFF),
      affectedCrops: ['Cà chua', 'Dưa chuột'],
      shortSymptom: 'Mảng xanh tái như luộc, mặt dưới có lớp mốc trắng.',
      symptoms: [
        'Vết bệnh loang nhanh ở mép lá, chuyển nâu đen khi trời ẩm lạnh.',
        'Mặt dưới lá xuất hiện lớp phấn mốc màu trắng xám vào sáng sớm.',
      ],
      bioTreatments: [
        'Tỉa lá già sát gốc để tăng lưu thông gió.',
        'Phun nấm đối kháng Trichoderma hoặc dung dịch nano Bạc-Đồng.',
      ],
      chemTreatments: [
        'Phun phòng trị bằng hoạt chất Mancozeb hoặc Metalaxyl khi trời âm u kéo dài.',
      ],
      preventions: [
        'Tránh tưới đẫm trước khi trời tối hoặc mưa phùn.',
        'Luân canh cây trồng khác họ sau mỗi vụ.',
      ],
    ),
    LibraryDisease(
      id: 'tipburn',
      name: 'Cháy rìa lá (Tipburn)',
      category: 'Dinh dưỡng',
      severity: 'Trung bình',
      icon: Icons.local_fire_department_outlined,
      accentColor: Color(0xFFD97706),
      tintColor: Color(0xFFFFF6E5),
      affectedCrops: ['Rau xà lách', 'Dâu tây'],
      shortSymptom: 'Mép lá non chuyển nâu khô do thiếu Canxi cục bộ hoặc EC cao.',
      symptoms: [
        'Đầu lá non bị héo mềm rồi chuyển nâu cháy giòn.',
        'Thường xuất hiện vào những ngày nắng nóng, nồng độ phân quá đậm.',
      ],
      bioTreatments: [
        'Hạ nồng độ dinh dưỡng (EC) xuống mức an toàn ~1.0 – 1.2 mS/cm.',
        'Giữ pH quanh 5.8 để rễ hấp thụ Canxi tối ưu.',
      ],
      chemTreatments: [
        'Phun bổ sung Canxi hữu cơ dạng chelate qua lá vào sáng sớm.',
      ],
      preventions: [
        'Che lưới giảm nhiệt buổi trưa và đảm bảo lưu thông không khí.',
      ],
    ),
    LibraryDisease(
      id: 'whitefly',
      name: 'Bọ phấn trắng',
      category: 'Côn trùng',
      severity: 'Trung bình',
      icon: Icons.bug_report_outlined,
      accentColor: Color(0xFF0284C7),
      tintColor: Color(0xFFEAF6FF),
      affectedCrops: ['Cà chua', 'Rau cải ngọt', 'Dưa chuột'],
      shortSymptom: 'Côn trùng trắng nhỏ bay rộ khi rung lá, làm xoăn ngọn.',
      symptoms: [
        'Bọ phấn tập trung chích hút nhựa ở mặt dưới lá non.',
        'Lá bị xoăn vàng, có dịch mật đen gây nấm bồ hóng.',
      ],
      bioTreatments: [
        'Treo bẫy dính màu vàng xung quanh vườn.',
        'Phun dầu Neem sinh học hoặc xà phòng kali vào chiều mát.',
      ],
      chemTreatments: [
        'Nếu mật độ quá cao, sử dụng hoạt chất Imidacloprid đúng thời gian cách ly.',
      ],
      preventions: [
        'Làm sạch cỏ dại xung quanh để cắt nơi trú ẩn của bọ phấn.',
      ],
    ),
    LibraryDisease(
      id: 'root_rot',
      name: 'Thối rễ nấm Pythium',
      category: 'Nấm hại',
      severity: 'Cao',
      icon: Icons.grass_outlined,
      accentColor: Color(0xFFB45309),
      tintColor: Color(0xFFFEF3E2),
      affectedCrops: ['Dâu tây', 'Rau xà lách'],
      shortSymptom: 'Cây héo rũ ban ngày dù đất ẩm, rễ chuyển nâu mềm.',
      symptoms: [
        'Lá mất sức sống, héo nhanh khi có nắng dù giá thể đủ nước.',
        'Nhổ kiểm tra thấy rễ chuyển nâu đen, dễ tuột vỏ rễ.',
      ],
      bioTreatments: [
        'Giảm lượng nước tưới, khơi thông thoát nước ngay.',
        'Tưới gốc chế phẩm nấm đối kháng Trichoderma.',
      ],
      chemTreatments: [
        'Tưới xử lý vùng rễ bằng hoạt chất Fosetyl-Aluminium khi cần thiết.',
      ],
      preventions: [
        'Dùng giá thể sạch, thoát nước tốt và không bón phân quá đặc.',
      ],
    ),
  ];

  static const List<CareTipItem> careTips = [
    CareTipItem(
      id: 'tip_water',
      title: 'Tưới nước đúng giờ',
      subtitle: 'Sáng sớm 6h–8h là tốt nhất',
      icon: Icons.water_drop_outlined,
      color: Color(0xFF0284C7),
      tint: Color(0xFFEAF6FF),
      details: [
        'Tưới vào sáng sớm giúp lá kịp khô trước khi nắng gắt, giảm nấm bệnh.',
        'Tránh tưới đẫm vào buổi tối vì độ ẩm cao ban đêm kích thích nấm mốc phát triển.',
      ],
    ),
    CareTipItem(
      id: 'tip_ph',
      title: 'Giữ pH từ 5.8 đến 6.3',
      subtitle: 'Ngưỡng rễ hấp thụ phân tốt nhất',
      icon: Icons.science_outlined,
      color: Color(0xFF008744),
      tint: Color(0xFFEAF7EF),
      details: [
        'pH quá cao (> 6.8) làm cây bị khóa vi lượng Sắt, Kẽm dẫn đến vàng lá non.',
        'pH quá thấp (< 5.2) dễ gây ngộ độc rễ và thiếu Canxi, Magie.',
      ],
    ),
    CareTipItem(
      id: 'tip_ec',
      title: 'Pha loãng phân ngày nắng',
      subtitle: 'Tránh sốc muối và cháy rễ',
      icon: Icons.wb_sunny_outlined,
      color: Color(0xFFD97706),
      tint: Color(0xFFFFF6E5),
      details: [
        'Ngày nắng nóng cây hút nước nhiều hơn hút phân.',
        'Nên giảm nồng độ EC xuống 15–20% vào khung trưa để bảo vệ bộ rễ.',
      ],
    ),
    CareTipItem(
      id: 'tip_prune',
      title: 'Tỉa lá già sát gốc',
      subtitle: 'Tăng thông thoáng, giảm sâu bệnh',
      icon: Icons.content_cut_outlined,
      color: Color(0xFF7C3AED),
      tint: Color(0xFFF3EEFF),
      details: [
        'Tỉa bỏ lá già úa vàng gần mặt đất giúp ánh nắng và gió lùa vào gốc.',
        'Vệ sinh kéo tỉa bằng cồn trước khi chuyển sang cây khác để tránh lây bệnh.',
      ],
    ),
  ];

  static const List<CommunityPost> communityPosts = [
    CommunityPost(
      id: 'post_1',
      author: 'Nguyễn Văn Nam',
      location: 'Đà Lạt',
      timeAgo: '2 giờ trước',
      cropTag: 'Cà chua',
      cropEmoji: '🍅',
      question:
          'Lá cà chua nhà mình xuất hiện đốm nâu viền vàng ở tầng dưới, có phải đốm lá vi khuẩn không mọi người?',
      likes: 24,
      comments: 6,
      expertName: 'KS. Mai Hoàng',
      expertReply:
          'Đúng dấu hiệu đốm lá vi khuẩn rồi bạn nhé. Bạn tỉa bớt lá bệnh, tránh tưới lên lá buổi chiều và phun chế phẩm gốc Đồng sinh học sau 5–7 ngày sẽ ổn.',
      bannerTint: Color(0xFFFDECEB),
    ),
    CommunityPost(
      id: 'post_2',
      author: 'Trần Thu Hà',
      location: 'Mộc Châu',
      timeAgo: '5 giờ trước',
      cropTag: 'Rau xà lách',
      cropEmoji: '🥬',
      question:
          'Trồng chung xà lách và cải ngọt thì nên pha phân mức pH với EC khoảng bao nhiêu để không bị cháy lá xà lách?',
      likes: 31,
      comments: 9,
      expertName: 'ThS. Lê Trọng',
      expertReply:
          'Bạn ưu tiên giữ EC thấp hơn về phía xà lách nhé: khoảng pH 6.1 và EC 1.2 mS/cm vào buổi sáng sẽ an toàn cho cả hai loại.',
      bannerTint: Color(0xFFEAF7EF),
    ),
    CommunityPost(
      id: 'post_3',
      author: 'Lê Minh Quân',
      location: 'Đồng Nai',
      timeAgo: '1 ngày trước',
      cropTag: 'Dâu tây',
      cropEmoji: '🍓',
      question:
          'Dâu tây mới ra hoa đợt đầu có nên ngắt bớt hoa hay để nuôi hết quả luôn ạ?',
      likes: 18,
      comments: 5,
      expertName: 'KS. Quốc Bảo',
      expertReply:
          'Nên ngắt bỏ chùm hoa bói đầu tiên nếu cây còn nhỏ (< 6 lá thật) để cây dồn sức nuôi rễ khỏe, các lứa quả sau sẽ to và ngọt hơn nhiều.',
      bannerTint: Color(0xFFFFEEF2),
    ),
  ];

  static LibraryCrop findCropByName(String name) {
    return crops.firstWhere(
      (c) => c.name == name,
      orElse: () => crops.first,
    );
  }
}
