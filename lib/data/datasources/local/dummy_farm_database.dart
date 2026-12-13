/// Cơ sở dữ liệu giả lập (Dummy Database) chứa toàn bộ dữ liệu mẫu
/// theo đúng thiết kế trong `design1.txt` để hiển thị và tương tác trên Frontend.
library;

class DummyMonitoredCrop {
  final String bedCode;
  final String name;
  final String stageName;
  final String healthBadge;
  final String badgeType; // 'good', 'warn', 'flower'
  final int currentDay;
  final int totalDays;
  final double progressPercent;
  final double rootPh;
  final double rootEc;
  final String dailyTip;
  final String imageUrl;

  const DummyMonitoredCrop({
    required this.bedCode,
    required this.name,
    required this.stageName,
    required this.healthBadge,
    required this.badgeType,
    required this.currentDay,
    required this.totalDays,
    required this.progressPercent,
    required this.rootPh,
    required this.rootEc,
    required this.dailyTip,
    required this.imageUrl,
  });
}

class DummyTreatmentStep {
  final String iconName;
  final String title;
  final String description;
  final bool hasTankAction;

  const DummyTreatmentStep({
    required this.iconName,
    required this.title,
    required this.description,
    this.hasTankAction = false,
  });
}

class DummyWeekGuide {
  final int weekNumber;
  final String shortTag;
  final String phaseBadge;
  final String title;
  final String todoText;
  final String standardStateText;
  final String nutritionBadge;
  final String nutritionText;
  final String pestWarningTitle;
  final String pestWarningText;
  final String farmerTip;

  const DummyWeekGuide({
    required this.weekNumber,
    required this.shortTag,
    required this.phaseBadge,
    required this.title,
    required this.todoText,
    required this.standardStateText,
    required this.nutritionBadge,
    required this.nutritionText,
    required this.pestWarningTitle,
    required this.pestWarningText,
    required this.farmerTip,
  });
}

class DummyPestGuide {
  final String title;
  final String badge;
  final String badgeType; // 'danger', 'rain', 'sunny'
  final String symptoms;
  final String bioSolution;
  final String imageUrl;

  const DummyPestGuide({
    required this.title,
    required this.badge,
    required this.badgeType,
    required this.symptoms,
    required this.bioSolution,
    required this.imageUrl,
  });
}

class DummyAgronomistExpert {
  final String name;
  final String specialty;
  final String avatarUrl;
  final bool isOnline;

  const DummyAgronomistExpert({
    required this.name,
    required this.specialty,
    required this.avatarUrl,
    this.isOnline = true,
  });
}

class DummyCommunityPost {
  final String id;
  final String authorName;
  final String authorAvatarUrl;
  final String metaSubtitle;
  final List<String> tags;
  final String content;
  final String? officialReply;
  final String? attachmentImageUrl;
  final String? stat1Label;
  final String? stat1Value;
  final String? stat2Label;
  final String? stat2Value;
  final int likes;
  final int comments;

  const DummyCommunityPost({
    required this.id,
    required this.authorName,
    required this.authorAvatarUrl,
    required this.metaSubtitle,
    required this.tags,
    required this.content,
    this.officialReply,
    this.attachmentImageUrl,
    this.stat1Label,
    this.stat1Value,
    this.stat2Label,
    this.stat2Value,
    required this.likes,
    required this.comments,
  });
}

class DummyCalendarDay {
  final String dayLabel;
  final String dateNum;
  final bool isToday;
  final bool hasBaseIrrigation;
  final bool hasDifferentialDosing;

  const DummyCalendarDay({
    required this.dayLabel,
    required this.dateNum,
    this.isToday = false,
    this.hasBaseIrrigation = true,
    this.hasDifferentialDosing = false,
  });
}

class DummyFarmDatabase {
  DummyFarmDatabase._();

  // --- 1. Thông tin chung Trang trại & Thời tiết (Tab Chẩn Đoán & Cây Trồng) ---
  static const String farmName = 'Trang Trại Xanh';
  static const String activeSeasonName = 'Vụ Đông Xuân 2025';
  static const String activeSeasonSubtitle =
      'Trang Trại Luống Mở • 3 Vùng Canh Tác';
  static const String currentTemp = '28°C';
  static const String weatherSummary = 'Nắng dịu • Trang trại Nam';
  static const String humidityNote = 'Độ ẩm 75% • Rủi ro nấm lá thấp';
  static const String irrigationStatus = 'Tốt để tưới';
  static const String tank100ReadyStatus = 'Sẵn sàng (820L/1000L)';
  static const String microClimateAdvice =
      'Độ ẩm không khí hôm nay 68%, chỉ số bốc thoát hơi nước ET0 ở mức 3.2 mm/ngày.';

  static const String heroFarmImageUrl =
      'https://lh3.googleusercontent.com/aida-public/AB6AXuBEGhvZBD4ZRwCjh3BJKxtBo_1ZjSlmUt54cyJqr-_5pujk1F-ohGnV4PaoVd13qtUSzi4h1egBwu-WpkADlZUeHtwE4cdiV5fjz24RXFmm-FvAyn2W83-McXaL6MtnWA1WZy79QvD5QyFYDr2jenYUOvQiJZ6vvU16b_uvOzW_h1h4Vrj4FyLHjiUdhEeaosXWJ5faUivSox8ZuSMaMHy20-d3IvgS8XCz0uJM61E';

  // --- 2. Danh sách Cây Trồng Đang Theo Dõi (Tab Cây Trồng Của Tôi) ---
  static const List<DummyMonitoredCrop> monitoredCrops = [
    DummyMonitoredCrop(
      bedCode: 'Luống 117_1',
      name: 'Rau Xà Lách Cuộn F1',
      stageName: 'Lá lớn tích cực',
      healthBadge: 'Khỏe mạnh 96%',
      badgeType: 'good',
      currentDay: 18,
      totalDays: 32,
      progressPercent: 0.56,
      rootPh: 5.80,
      rootEc: 1.20,
      dailyTip:
          'Thời tiết ấm, giữ ẩm rễ nhưng không để đọng nước lá buổi chiều.',
      imageUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuC8FbQEVelGezoIZIydWuKyBXWt8pp4ITfN7FWsRoqBMtVkyftPW4G6a3suM3oh6Ew2O_2v0Y76odE3wCLxQNS86rbaocu_lGlv6rTmbrrSnkulSCeL3uDxF-or7cgYoJQfOoafvxnPzIdDG-Ton6-B8_38elDcqjg01hiRRUzGmsR1BmOXQTT8OGRTBsAPJMzjuAumT8VoxD2BB5CJLHxBMi7JxwaPaooq8ZSXpzI',
    ),
    DummyMonitoredCrop(
      bedCode: 'Luống 117_2',
      name: 'Rau Cải Ngọt Cao Sản',
      stageName: 'Sinh trưởng mạnh',
      healthBadge: 'Cần bổ sung vi lượng',
      badgeType: 'warn',
      currentDay: 14,
      totalDays: 25,
      progressPercent: 0.56,
      rootPh: 6.40,
      rootEc: 1.80,
      dailyTip:
          'Tăng nhẹ vi phân ở chu kỳ chiều qua hệ thống châm phân tự động.',
      imageUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuB6l8-RYJ2SmY_XGFFA2Xx7DWYDAbYq2HZ0KMuX2Be2lsfn-TmFy-812u2h-lniwgteI64hC5yJt00KOHqy97G_pFy2364ppz4HPXBZD3wfBx-kcwB71mCXlTc-g9YiSUZ7Kj0p0eyvSj2pOLIvbKfG70ZNU6s-6NMfSmnoD34UDQQGF75spoLtCfaNg5jSyl7M5rXBpycBqskwWdq1If-MXs4LQzOVCPFSBoE2Zcw',
    ),
    DummyMonitoredCrop(
      bedCode: 'Luống 117_3',
      name: 'Cà Chua Bi Hướng Hữu Cơ',
      stageName: 'Đang nở hoa đậu quả',
      healthBadge: 'Ra hoa kết trái',
      badgeType: 'flower',
      currentDay: 42,
      totalDays: 90,
      progressPercent: 0.47,
      rootPh: 6.20,
      rootEc: 2.20,
      dailyTip:
          'Chú ý bọ trĩ và nấm phấn trắng khi nắng gắt. Bổ sung bẫy dính sinh học.',
      imageUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuCpjhdFCOe5UBpDYnpgpCI6Lg2vAwf3QPDqoX4wuJz8xlMZ5qbJ2Xb0ERCp4XvRHYt6xdXLN-l-MzDNwBGTt-Q5Tn2W-jJG2g56BMy2XFierFASWrT2_-V6_JNxB89i2uEsBWNV-xR4c6YF88TSL55nJgf3BKCF6OccwCOmPQVrOtlQwkWs6b7Q-_ZLwocMm1GSwl_PlVrCufvqxSoxY9wvvEaMfu-2EyrIPR7E7AA',
    ),
  ];

  // --- 3. Lịch Chăm Sóc & Phân Bón Tuần Này (Bể Phối Trộn 100) ---
  static const List<DummyCalendarDay> weeklyCalendar = [
    DummyCalendarDay(dayLabel: 'T2', dateNum: '17', hasBaseIrrigation: true),
    DummyCalendarDay(
      dayLabel: 'T3',
      dateNum: '18',
      hasBaseIrrigation: false,
      hasDifferentialDosing: true,
    ),
    DummyCalendarDay(
      dayLabel: 'HÔM NAY',
      dateNum: '19',
      isToday: true,
      hasBaseIrrigation: true,
      hasDifferentialDosing: true,
    ),
    DummyCalendarDay(dayLabel: 'T5', dateNum: '20', hasBaseIrrigation: true),
    DummyCalendarDay(
      dayLabel: 'T6',
      dateNum: '21',
      hasBaseIrrigation: false,
      hasDifferentialDosing: true,
    ),
    DummyCalendarDay(dayLabel: 'T7', dateNum: '22', hasBaseIrrigation: true),
    DummyCalendarDay(
      dayLabel: 'CN',
      dateNum: '23',
      hasBaseIrrigation: false,
      hasDifferentialDosing: false,
    ),
  ];

  // --- 4. Dữ liệu Màn hình Quét Sâu Bệnh & Dinh Dưỡng AI (#PLX-8829) ---
  static const String aiAnalysisCode = 'Mã phân tích #PLX-8829';
  static const String aiDetectedCrop = 'Cà chua (Solanum lycopersicum)';
  static const String aiCropSeasonBadge = 'Cà chua vụ Hè Thu';
  static const String aiCropWeekBadge = 'Tuần sinh trưởng thứ 6';
  static const String aiDiseaseTitle =
      'Bệnh Đốm Lá Do Vi Khuẩn & Rối Loạn Dinh Dưỡng';
  static const String aiDiseaseLatin =
      'Bacterial Leaf Spot (Xanthomonas spp.)';
  static const String aiConfidenceText = '98% Khớp chính xác';
  static const String aiSeverityText = 'Mức trung bình (Sớm)';
  static const String aiScanLeafImageUrl =
      'https://lh3.googleusercontent.com/aida-public/AB6AXuDX6dbt8Bszl6AfCxwh0z9VMjJx_zwpjsgljdBe_vfHKaAhl5czQN7NlRpDLGVDlE6GetZLzXOKxYyVeV7V9DAmpP365Pe2ObPMX_xVOcCA2RIE8VJ99c3ursoK1j87davEg_amSEdGvoH-gsCmVEBK0T7W4dwLtdDKIFRbpe-huEf02PvSrPwVvpxCSUUAfR1MRZh4h5EjLYL5JPDddLUPKboHO42_k3CVY_L_lxA';

  static const List<DummyTreatmentStep> biologicalTreatments = [
    DummyTreatmentStep(
      iconName: 'spa',
      title: 'Phun Chế Phẩm Sinh Học Phức Hợp',
      description:
          'Phun Nano Bạc 50ppm hoặc nấm đối kháng Trichoderma viride vào lúc sáng sớm (6-8h) khi khí khổng mở đều.',
    ),
    DummyTreatmentStep(
      iconName: 'content_cut',
      title: 'Tỉa Vết Bệnh & Thông Tán',
      description:
          'Cắt bỏ các lá chân có đốm nâu lan trên 30%, tiêu hủy ngoài luống canh tác và khử trùng kéo tỉa bằng cồn 70 độ.',
    ),
    DummyTreatmentStep(
      iconName: 'water_ph',
      title: 'Kích Hoạt Tưới Bể Trộn 100',
      description:
          'Châm vi phân trung vi lượng (Canxi, Bo) để thúc đẩy tạo màng bảo vệ, chuyển tưới nhỏ giọt sang chu kỳ ngắt quãng.',
      hasTankAction: true,
    ),
  ];

  static const List<DummyTreatmentStep> chemicalTreatments = [
    DummyTreatmentStep(
      iconName: 'science',
      title: 'Gốc Đồng Hoạt Tính (Copper Hydroxide)',
      description:
          'Áp dụng nồng độ 1.5 - 2g/lít nước khi bệnh xuất hiện diện rộng trên 40% luống. Cách ly tối thiểu 7 ngày trước thu hoạch.',
    ),
    DummyTreatmentStep(
      iconName: 'biotech',
      title: 'Kháng Sinh Kasugamycin',
      description:
          'Tác động nội hấp mạnh mẽ, ngăn ngừa bào tử nấm khuẩn lây nhiễm chéo theo giọt nước đọng trên tán lá.',
    ),
  ];

  // --- 5. Dữ liệu Cẩm nang Chăm sóc & Sâu bệnh Từng Tuần (12 Tuần) ---
  static const String cherryTomatoImageUrl =
      'https://lh3.googleusercontent.com/aida-public/AB6AXuBOYbIh_tZb2cRp5rw9LU-eFnID-tD5YZAmWV0gZvMraeETwNOM9_feVbJIls4aZiGNv8PRYbbUMTBCddMJXIXCultqAh0E0SBr3SHLuTDUuHhIMgm3qsoC6FaWmBy6tg8onV7-jvSJYtdqVevaf3gZmDPMXOr4URD52T0mFyIlLa9My9I58XPTxlpo2seQZDzWD-aNnaVIIyWevRrpXI7xNF87ltnIilAOkeQkc8U';

  static const List<DummyWeekGuide> twelveWeekGuides = [
    DummyWeekGuide(
      weekNumber: 1,
      shortTag: 'Gieo',
      phaseBadge: 'Giai đoạn: Cây con (T1-T3)',
      title: 'Tuần 1: Ngâm ủ hạt & gieo khay ươm',
      todoText:
          'Ngâm hạt trong nước ấm 50°C (2 sôi 3 lạnh) trong 3 giờ, ủ ẩm đến khi nứt nanh rồi gieo vào giá thể mụn dừa + trấu hun đã xử lý nấm.',
      standardStateText:
          'Độ ẩm giá thể duy trì đều 70–80%, đặt khay ươm nơi thoáng mát có lưới cắt nắng 50%.',
      nutritionBadge: 'Nước lọc trung tính',
      nutritionText:
          'Chỉ phun sương giữ ẩm bằng nước sạch từ bể 102 (pH 6.0, EC 0.4 mS/cm), chưa châm phân đậm đặc.',
      pestWarningTitle: 'Cảnh báo nấm lở cổ rễ Tuần 1',
      pestWarningText:
          'Tránh tưới đẫm nước vào chiều tối gây nấm Pythium làm thối mầm non.',
      farmerTip:
          'Trộn thêm nấm đối kháng Trichoderma vào giá thể ươm ngay từ đầu để bảo vệ rễ mầm.',
    ),
    DummyWeekGuide(
      weekNumber: 2,
      shortTag: 'Nảy mầm',
      phaseBadge: 'Giai đoạn: Cây con (T1-T3)',
      title: 'Tuần 2: Nảy mầm & đón nắng sớm nhẹ',
      todoText:
          'Cho cây con tắm nắng sáng sớm 2–3 giờ/ngày (6h–9h) để cây cứng cáp, không bị vóng thân.',
      standardStateText:
          '2 lá mầm mở rộng xanh tươi, thân mầm thẳng cao 4–6 cm, rễ tơ trắng phát triển.',
      nutritionBadge: 'Kích rễ nhẹ',
      nutritionText:
          'Cấp dung dịch dinh dưỡng rất loãng (pH 5.8, EC 0.8 mS/cm) ở Khối 1 sáng sớm.',
      pestWarningTitle: 'Cảnh báo ốc sên & dế cắn mầm',
      pestWarningText:
          'Đặt khay ươm trên giàn cách mặt đất tối thiểu 40 cm để ngăn côn trùng.',
      farmerTip:
          'Nếu cây con nghiêng về một phía tìm sáng, xoay khay ươm 180 độ mỗi 2 ngày.',
    ),
    DummyWeekGuide(
      weekNumber: 3,
      shortTag: 'Sang chậu',
      phaseBadge: 'Giai đoạn: Cây con (T1-T3)',
      title: 'Tuần 3: Ra 2-3 lá thật & đưa ra luống canh tác',
      todoText:
          'Chuyển cây con khỏe mạnh ra luống canh tác vào buổi chiều mát (Khối 3: 15h–17h), giữ nguyên bầu rễ không làm đứt rễ tơ.',
      standardStateText:
          'Cây có 3–4 lá thật khỏe khoắn, cổ rễ mập, không có vết bệnh trên lá.',
      nutritionBadge: 'Bón lót & Phục hồi rễ',
      nutritionText:
          'Duy trì pH 5.8–6.0, EC 1.0–1.2 mS/cm kết hợp Humic kích thích rễ bám đất.',
      pestWarningTitle: 'Cảnh báo sốc nhiệt sau trồng',
      pestWarningText:
          'Trong 3 ngày đầu sau khi ra luống, đẩy hệ số phạt w_high ở Khối 2 trưa nắng lên cao để ưu tiên cấp nước mát.',
      farmerTip:
          'Vùi gốc sâu thêm 2cm so với bầu ươm để phần thân dưới mọc thêm chùm rễ phụ.',
    ),
    DummyWeekGuide(
      weekNumber: 4,
      shortTag: 'Hiện tại',
      phaseBadge: 'Giai đoạn: Bứt phá sinh khối',
      title: 'Tuần 4: Bắt đầu bấm ngọn & tỉa nhánh phụ',
      todoText:
          'Tưới nước 2 lần/ngày (sáng sớm trước 8h & chiều mát sau 16h30). Cắm cọc tre/thanh composite cao 1.2m và dùng dây vải mềm buộc số 8 cố định thân cây chống gió quật.',
      standardStateText:
          'Chiều cao thân đạt 25–30 cm, phiến lá màu xanh lục đậm, xuất hiện 6–8 lá thật sum suê. Lóng thân mập mạp không bị vóng dài tìm sáng.',
      nutritionBadge: 'Bón thúc Đợt 1',
      nutritionText:
          'Tăng đạm hữu cơ: Tưới phân trùn quế pha loãng tỷ lệ 1:20 hoặc đạm cá thủy phân kết hợp xới nhẹ đất cách gốc 7cm (EC mục tiêu 1.6 - 1.8 mS/cm).',
      pestWarningTitle: 'Cảnh báo dịch hại rình rập Tuần 4',
      pestWarningText:
          'Chú ý rệp muội đen và bọ trĩ ẩn nấp ở mặt dưới lá non gây xoăn ngọn. Lật kĩ mặt dưới lá vào mỗi buổi sáng; phát hiện sớm vết chấm kim đốm nâu.',
      farmerTip:
          'Tỉa bỏ toàn bộ chồi nách phụ mọc ở nách lá dưới chùm hoa đầu tiên để dồn dinh dưỡng nuôi thân chính thẳng đứng.',
    ),
    DummyWeekGuide(
      weekNumber: 5,
      shortTag: 'Lên giàn',
      phaseBadge: 'Giai đoạn: Thân lá (T4-T6)',
      title: 'Tuần 5: Định hình thân chính & buộc giàn',
      todoText:
          'Quấn ngọn thân chính theo dây treo giàn theo chiều kim đồng hồ mỗi 3 ngày/lần.',
      standardStateText:
          'Cây cao 45–55 cm, bộ lá mở rộng tối đa diện tích quang hợp.',
      nutritionBadge: 'Bón thúc Đợt 2',
      nutritionText:
          'Tăng cường Đạm và Magie (pH 6.0, EC 1.8–2.0 mS/cm) giúp bộ lá dày xanh bóng.',
      pestWarningTitle: 'Cảnh báo sâu vẽ bùa Tuần 5',
      pestWarningText:
          'Theo dõi các đường ngoằn ngoèo màu trắng trên phiến lá bánh tẻ.',
      farmerTip:
          'Tỉa bỏ 2–3 lá già sát mặt đất để tránh nước tưới bắn bào tử nấm từ đất lên lá.',
    ),
    DummyWeekGuide(
      weekNumber: 6,
      shortTag: 'Phát đọt',
      phaseBadge: 'Giai đoạn: Thân lá (T4-T6)',
      title: 'Tuần 6: Tăng sinh khối & chuẩn bị phân hóa mầm hoa',
      todoText:
          'Tỉa nhánh tăm vô hiệu, kiểm soát ẩm độ luống cây và chuẩn bị chuyển pha dinh dưỡng.',
      standardStateText:
          'Đỉnh sinh trưởng bắt đầu xuất hiện chùm nụ hoa đầu tiên.',
      nutritionBadge: 'Bổ sung Lân & Vi lượng',
      nutritionText:
          'Châm bổ sung Lân, Kẽm và Bo qua Bể phối trộn 100 (pH 6.1, EC 2.0 mS/cm).',
      pestWarningTitle: 'Cảnh báo bệnh đốm lá vi khuẩn (#PLX-8829)',
      pestWarningText:
          'Khi ẩm độ tán lá vượt 85%, phun phòng Nano Bạc hoặc Trichoderma vào sáng sớm.',
      farmerTip:
          'Không bón thừa Đạm ở cuối tuần 6 để tránh cây lốp lá mà rụng nụ hoa.',
    ),
    DummyWeekGuide(
      weekNumber: 7,
      shortTag: 'Nụ hoa',
      phaseBadge: 'Giai đoạn: Ra hoa (T7-T9)',
      title: 'Tuần 7: Chùm nụ đầu tiên hé nở',
      todoText:
          'Rung nhẹ dây giàn vào 8h–9h sáng giúp hạt phấn rơi đều tăng tỷ lệ thụ phấn.',
      standardStateText:
          'Hoa màu vàng tươi, cánh hoa mở căng, nhụy hoa khỏe mạnh.',
      nutritionBadge: 'Canxi - Bo thụ phấn',
      nutritionText:
          'Điều chỉnh pH 6.2, EC 2.2 mS/cm, tăng cường Canxi-Bo chống rụng cuống hoa.',
      pestWarningTitle: 'Cảnh báo bọ trĩ hại hoa',
      pestWarningText:
          'Treo bẫy dính màu xanh và màu vàng trên đỉnh tán cây để giám sát mật độ bọ trĩ.',
      farmerTip:
          'Tuyệt đối không phun thuốc vào buổi sáng khi hoa đang tung phấn.',
    ),
    DummyWeekGuide(
      weekNumber: 8,
      shortTag: 'Nở hoa',
      phaseBadge: 'Giai đoạn: Ra hoa (T7-T9)',
      title: 'Tuần 8: Hoa nở rộ & đậu quả non đợt 1',
      todoText:
          'Tỉa bỏ những hoa dị dạng ở cuối chùm, chỉ giữ lại 12–16 quả đều đẹp trên mỗi chùm.',
      standardStateText:
          'Tỷ lệ đậu quả đạt trên 85%, đài quả xanh tươi ôm sát quả non.',
      nutritionBadge: 'Cân bằng N-P-K',
      nutritionText:
          'Cấp dịch qua Bể 100 ở mức pH 6.2, EC 2.3 mS/cm, ưu tiên bơm bù vi phân buổi chiều.',
      pestWarningTitle: 'Cảnh báo bướm đêm đẻ trứng sâu đục quả',
      pestWarningText:
          'Treo bẫy Pheromone xung quanh luống và phun chế phẩm sinh học BT lúc chiều mát.',
      farmerTip:
          'Giữ độ ẩm đất ổn định, tránh để đất khô hạn đột ngột làm rụng quả non.',
    ),
    DummyWeekGuide(
      weekNumber: 9,
      shortTag: 'Đậu quả',
      phaseBadge: 'Giai đoạn: Ra hoa (T7-T9)',
      title: 'Tuần 9: Chùm quả non lớn nhanh',
      todoText:
          'Tỉa bớt lá già che khuất chùm quả để quả nhận đủ ánh sáng và thông thoáng.',
      standardStateText:
          'Quả non đạt kích thước 1.5–2.5 cm, vỏ quả bóng láng không vết chích.',
      nutritionBadge: 'Tăng Kali & Canxi',
      nutritionText:
          'Nâng EC lên 2.4 mS/cm (pH 6.2) ở Khối 3 chiều mát để tích lũy chất khô.',
      pestWarningTitle: 'Cảnh báo hội chứng thối đít quả',
      pestWarningText:
          'Đảm bảo pH không vượt quá 6.5 (chống bó rễ khóa Canxi) để quả không bị thối đáy.',
      farmerTip:
          'Dùng móc đỡ chùm quả lớn để cuống chùm không bị gãy gập dẫn tới tắc mạch nhựa.',
    ),
    DummyWeekGuide(
      weekNumber: 10,
      shortTag: 'Nuôi trái',
      phaseBadge: 'Giai đoạn: Trái chín (T10-T12)',
      title: 'Tuần 10: Nuôi quả đẫy đà & tích lũy đường',
      todoText:
          'Bấm ngọn đỉnh thân chính khi cây đã đạt 6–8 chùm quả để tập trung toàn bộ dinh dưỡng nuôi trái.',
      standardStateText:
          'Quả đạt kích thước tối đa, căng tròn, bắt đầu chuyển sang màu xanh sáng.',
      nutritionBadge: 'Kali hữu cơ cao',
      nutritionText:
          'Duy trì pH 6.3, EC 2.5–2.6 mS/cm giàu Kali giúp quả tăng độ Brix (độ ngọt).',
      pestWarningTitle: 'Cảnh báo bệnh mốc sương mùa ẩm',
      pestWarningText:
          'Kiểm soát chặt Khối 4 ban đêm: ngắt hoàn toàn tưới sau 18h để rễ và tán khô ráo.',
      farmerTip:
          'Không tưới quá nhiều nước vào buổi trưa nắng sau khi đất khô vì dễ làm nứt vỏ quả.',
    ),
    DummyWeekGuide(
      weekNumber: 11,
      shortTag: 'Đổi màu',
      phaseBadge: 'Giai đoạn: Trái chín (T10-T12)',
      title: 'Tuần 11: Trái chuyển màu ửng hồng đồng loạt',
      todoText:
          'Giảm 15–20% lượng nước tưới nhưng giữ nồng độ khoáng ổn định để cô đặc đường trong quả.',
      standardStateText:
          '70% chùm quả dưới chuyển màu cam đỏ đồng đều, hương thơm đặc trưng.',
      nutritionBadge: 'Cô đặc độ ngọt',
      nutritionText:
          'Cấp dịch pH 6.3, EC 2.5 mS/cm vào sáng sớm, ngưng mọi loại thuốc bảo vệ thực vật.',
      pestWarningTitle: 'Cảnh báo ruồi vàng chích quả chín',
      pestWarningText:
          'Treo bẫy sinh học Methyl Eugenol ở rìa ngoài trang trại để thu hút ruồi đực.',
      farmerTip:
          'Vặt sạch các lá vàng úa ở tầng dưới cùng để ánh nắng chiếu trực tiếp vào chùm quả.',
    ),
    DummyWeekGuide(
      weekNumber: 12,
      shortTag: 'Thu hoạch',
      phaseBadge: 'Giai đoạn: Trái chín (T10-T12)',
      title: 'Tuần 12: Trái đỏ mọng & thu hoạch rộ',
      todoText:
          'Thu hoạch vào sáng sớm (Khối 1: 6h–8h) khi trời mát, cắt nguyên chùm hoặc giữ nguyên đài cuống tươi.',
      standardStateText:
          'Quả chín đỏ mọng, độ ngọt Brix đạt > 8.5%, vỏ căng bóng không nứt.',
      nutritionBadge: 'Duy trì thu hoạch',
      nutritionText:
          'Hạ nhẹ EC về 1.8–2.0 mS/cm để nuôi tiếp các chùm quả tầng trên và chuẩn bị vệ sinh luống.',
      pestWarningTitle: 'Vệ sinh an toàn sau thu hoạch',
      pestWarningText:
          'Thu gom toàn bộ tàn dư lá bệnh đem ủ vôi tiêu hủy trước khi vào vụ mới.',
      farmerTip:
          'Không rửa nước lên quả ngay sau khi hái nếu cần bảo quản vận chuyển đi xa.',
    ),
  ];

  static const List<DummyPestGuide> commonPests = [
    DummyPestGuide(
      title: '1. Sâu Đục Quả (Helicoverpa)',
      badge: 'Nguy hiểm',
      badgeType: 'danger',
      symptoms:
          'Dấu hiệu: Lỗ thủng nhỏ trên vỏ quả, đùn phân đen ra ngoài, quả thối rụng non.',
      bioSolution:
          'Treo bẫy dính Pheromone dẫn dụ bướm đêm. Khi thấy sâu non mới nở, phun chế phẩm sinh học Bacillus thuringiensis (BT) vào chiều muộn.',
      imageUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuAcwWRVhNDGkGLJ6i7jLfoHd5U4SPJgIjJ9Bnqb40Ime23E8OCrXHsRyIstMUxLu6TB9a_rBP8YGUuQKWr33ls2h4jjs3V-bahMbiDGLHugRi7zxDb2WRNwQJ1tBgSbjhn0-JTeUmcNRqCygU3f60qwap0Dw5ckpR0xWotjOdMCVEWqCE2D7Z3A8VApciY6gY2xd2_dMt1KG5Jfldj95fyXOZTetNvljicF1nQfqzg',
    ),
    DummyPestGuide(
      title: '2. Bệnh Mốc Sương (Late Blight)',
      badge: 'Mùa mưa ẩm',
      badgeType: 'rain',
      symptoms:
          'Dấu hiệu: Vết úng nước màu nâu sẫm trên mép lá, lớp nấm trắng xốp mỏng ở mặt dưới lá khi ẩm độ cao.',
      bioSolution:
          'Tỉa sạch lá già sát gốc cách mặt đất 20cm để tạo độ thông thoáng. Tuyệt đối không tưới ướt tán lá lúc chiều tối; tưới gốc bằng chế phẩm nấm đối kháng Trichoderma.',
      imageUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuCo0o4_htpQ7JaMz43F0Ww9j0bnIQnmi4FGihPkpcSoSiTB8S570laq-Akt3sYkLOSJtKqtpOTI5H1WTi_vS-TrBxdqDfOVNpxbuiA1G2MIBckne42Etewu5MXClFcN1RtLYCcwM97CGjk7wCx7nSz0DsKcGOMcYTpsyawfoKetNBu5jzGQ6O7V3mv1xMZht_8DsyYtNXzCVplrf1E5OEv55ZBOVzEM8NMdsPNDTFg',
    ),
    DummyPestGuide(
      title: '3. Bọ Trĩ & Rệp Muội',
      badge: 'Thời tiết nắng gắt',
      badgeType: 'sunny',
      symptoms:
          'Dấu hiệu: Ngọn non xoăn tít, lá co rúm giòn vụn, tiết dịch mật ngọt dính thu hút kiến đen.',
      bioSolution:
          'Phun xịt Dầu khoáng sinh học SK Enspray hoặc nhũ dầu Neem nguyên chất pha nước rửa chén làm chất bám dính lúc 6h sáng khi bọ trĩ chưa lẩn trốn.',
      imageUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuB6C7fH3aHGkDKKeN4l9pIs1GXwwMdZad-w0JO5ejqEwDhDLfFcVBiLa32o_LKLda3fk5uYSIeOAgUImwYDppx1ZuwS9q9CARvIfs3LHQ_b-kqi2xIdkoivxvOoIgOy0oOCCVs9R9GLAO1rWhqjMSeWm8pey0ZG26ReNTqMgseeXl7JtaMv5D__PCC6-GHOj2XnmDQ_y5OjtgHxswAwO0i8H_05X48lrp7OXg4CQr4',
    ),
  ];

  // --- 6. Dữ liệu Cộng đồng Nông dân & Bác sĩ Cây trồng (Tab Cộng Đồng) ---
  static const List<DummyAgronomistExpert> onlineExperts = [
    DummyAgronomistExpert(
      name: 'KS. Mai Hoàng',
      specialty: 'Chuyên gia Thủy Canh & EC',
      avatarUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuCgK6dfGZRjrZa7Ly9aCDwcTGjXpOJtms3Z1MtcsKyjkyo0Iug4qeR_TfOHRnIVrQ3yc6wY7fpxnM3qdlW1sJrIhLkoh0AUvzKxBTy1LEyUis7XJxN6PPeJvEB6ON2KMXRbNBz5sKf7U5yiM97nKwIBfxf30bFCNhGmMI3_Dqs5AxRUVqQsLGdW27sXHosMbcUljlp730yzzr-TOLlr-_V-mwbFhMs9pK6uvMMniOY',
    ),
    DummyAgronomistExpert(
      name: 'ThS. Lê Trọng',
      specialty: 'Bệnh Hại & Nấm Rễ',
      avatarUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuBE1PIsx0EpnJXwde9c-26_KwGTofH-qrrrD9kKpiyrwt2UCWEXX-8XT9etAm3zNk-ksmfLgAd9zEW2vxPbqMsZqQrG-QiH0MYWnv0HQGLpjWmskZasyI_0Pj63DdJb5MtDxmsx7PLgYD2uepLL2TdR1yEbvru2Uv2o286MDb684ol2h63TSzjzrFWlA5q955iX-OYxBOfCi1LTZcqUjP1r9dFWg1S1dnoRctiKuf4',
    ),
  ];

  static const List<DummyCommunityPost> communityPosts = [
    DummyCommunityPost(
      id: 'post_1',
      authorName: 'Nguyễn Văn Nam - Đà Lạt',
      authorAvatarUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuBEUuWHvN8ny1jPsvjP34qiF1-sFRsNTsbsFDPs557gx4uMD0oKJNpYA0AVnH0CPuQLEYDEEXp4Iw4w5Gsda35gJyKmXrWBxEbwWT5NpD7xsWbID8UxR6WMyOu3xyNv81n5HotA3D5T32FC55sU6TuxeXIbNJqaeWqfIWE8RDj0hsWElXkVka8DXqExzfIrc46JKm1ZvOqNsrfKDegYGT7D7QDstHMyc7Gyz4HOhdg',
      metaSubtitle: '25 phút trước • Vườn Xà Lách N=2',
      tags: ['#XàLách', '#CháyRễ', '#DinhDưỡngEC'],
      content:
          'Lá xà lách mép ngoài bị vàng và khô đầu lá, có phải do EC tưới 1.6 quá cao không các bác?',
      officialReply:
          'Đúng, EC xà lách không được quá 1.25 mS/cm. Thuật toán đã tự động hạ về 1.20 mS/cm cho chu kỳ tưới tiếp theo để cứu rễ tơ.',
      likes: 42,
      comments: 18,
    ),
    DummyCommunityPost(
      id: 'post_2',
      authorName: 'Trang Trại Hữu Cơ Mộc Châu',
      authorAvatarUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuDOv2C9218k17EP7m9BgvCK6JyTJpCqHLiyvsaJAUJwPiGGfjyU3AOE0oSBrbc_yLccQhnttVy1Td3_829Njfxpnyd0-PFew4dOyf77swu0IvIUYBRCJx7yqpyPIqGdUrODQNBA21hk4eT3mTIOqKnsIYiBB3jQ6lqy1Sjv7Qz7c_55b_f0gHC0B7AM-L0WczYPNBLLCLvdzkL_pK8FTF2WrGQyxZaV_NXz-1UnpeM',
      metaSubtitle: '2 giờ trước • Hệ Thống Tưới Tự Động',
      tags: ['#BểTrộn100', '#HệThốngTưới', '#TiếtKiệmNước'],
      content:
          'Chia sẻ kinh nghiệm tái sử dụng 100% dung dịch tồn trong ống dẫn 180m, tiết kiệm được cả khối nước mỗi ngày! Anh em làm nhà màng tham khảo sơ đồ đấu van hồi lưu 3 ngả này nhé.',
      attachmentImageUrl:
          'https://lh3.googleusercontent.com/aida-public/AB6AXuBztnZ2pQk0WYX-OPP8kc_K0sXIFZpoyUscU2-Qwl546e1eOqkX5B8AM4XUd-mAjlSZBuewL-QpU8WNFidxplYF5kyeF-uRCtkSDbpFXnIJfdWDZpK8tHX8oK7O_l2YXo0mSSLzuiLkNsBx09fBqmm5gNZsHgLSqBSC64TIrw8zM1bMjwHQPGTE6q4z390IG_Afz7GOTnfg54boUmsBwUYF68pm9AbSDQ6hAoGhpkI',
      stat1Label: 'Lượng nước thu hồi',
      stat1Value: '~1.2 m³/ngày',
      stat2Label: 'Chi phí điện năng',
      stat2Value: 'Giảm 14%',
      likes: 89,
      comments: 34,
    ),
  ];
}
