import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'weather_effects_3d.dart';

/// 25 loài cây trồng chuẩn trong `assets/presets/crops_library.json`,
/// mỗi loài có mô hình hình thái 3D thực vật học, bóng đổ, lá uốn gió và quả đung đưa riêng biệt.
enum Crop3DArchetype {
  lettuce('lettuce', 'Rau xà lách', Color(0xFF84D957), Color(0xFF43A047), false),
  mustard('mustard', 'Rau cải ngọt', Color(0xFF4EC26C), Color(0xFF1F7A47), false),
  waterSpinach('water_spinach', 'Rau muống', Color(0xFF39B56A), Color(0xFF166534), false),
  bokChoy('bok_choy', 'Cải thìa', Color(0xFF2FA866), Color(0xFF14532D), false),
  spinach('spinach', 'Cải bó xôi', Color(0xFF2D8B52), Color(0xFF144D2B), false),
  cabbage('cabbage', 'Bắp cải', Color(0xFF8BD891), Color(0xFF3F8F57), false),
  amaranth('amaranth', 'Rau dền', Color(0xFFD8346F), Color(0xFF831843), false),
  basil('basil', 'Húng quế', Color(0xFF34C471), Color(0xFF16794B), false),
  tomato('tomato', 'Cà chua', Color(0xFF3DA652), Color(0xFFE53935), true),
  strawberry('strawberry', 'Dâu tây', Color(0xFF3A9E52), Color(0xFFE11D48), true),
  cucumber('cucumber', 'Dưa chuột', Color(0xFF4DB354), Color(0xFF1E7E34), true),
  melon('melon', 'Dưa lưới', Color(0xFF66B954), Color(0xFFB5C98E), true),
  bellPepper('bell_pepper', 'Ớt chuông', Color(0xFF399B50), Color(0xFFEAB308), true),
  chili('chili', 'Ớt chỉ thiên', Color(0xFF379A4F), Color(0xFFEF4444), true),
  eggplant('eggplant', 'Cà tím', Color(0xFF4E8C5B), Color(0xFF6D28D9), true),
  okra('okra', 'Đậu bắp', Color(0xFF54B254), Color(0xFF228B22), true),
  bitterMelon('bitter_melon', 'Khổ qua', Color(0xFF53B562), Color(0xFF2E9A68), true),
  greenOnion('green_onion', 'Hành lá', Color(0xFF4BC45B), Color(0xFF15803D), false),
  potato('potato', 'Khoai tây', Color(0xFF4DA352), Color(0xFFC89B5B), true),
  carrot('carrot', 'Cà rốt', Color(0xFF64C852), Color(0xFFEA580C), true),
  radish('radish', 'Củ cải trắng', Color(0xFF62BF54), Color(0xFFF3F6F4), true),
  ginger('ginger', 'Gừng', Color(0xFF61B94D), Color(0xFFD4A24E), true),
  greenBean('green_bean', 'Đậu cô ve', Color(0xFF4EB856), Color(0xFF65C947), true),
  sweetCorn('sweet_corn', 'Ngô ngọt', Color(0xFF72C04B), Color(0xFFF5C542), true),
  passionFruit('passion_fruit', 'Chanh dây', Color(0xFF2E8547), Color(0xFF7E22CE), true);

  final String cropId;
  final String labelVi;
  final Color primaryGreen;
  final Color accentColor;
  final bool hasDistinctFruitOrRoot;

  const Crop3DArchetype(
    this.cropId,
    this.labelVi,
    this.primaryGreen,
    this.accentColor,
    this.hasDistinctFruitOrRoot,
  );

  /// Chuyển đổi mọi `cropId` (25 giống chính + bí danh ngắn/tiếng Việt) về đúng mô hình 3D tương ứng.
  static Crop3DArchetype fromCropId(String cropId) {
    final id = cropId.trim().toLowerCase().replaceAll('-', '_');
    for (final item in Crop3DArchetype.values) {
      if (item.cropId == id) return item;
    }
    if (id.contains('lettuce') || id.contains('xa_lach')) return lettuce;
    if (id.contains('mustard') || id.contains('choy_sum') || id.contains('cai_ngot')) {
      return mustard;
    }
    if (id.contains('water_spinach') || id.contains('rau_muong') || id.contains('muong')) {
      return waterSpinach;
    }
    if (id.contains('bok_choy') || id.contains('cai_thia') || id.contains('cai_chip')) {
      return bokChoy;
    }
    if (id.contains('spinach') || id.contains('bo_xoi')) return spinach;
    if (id.contains('cabbage') || id.contains('bap_cai')) return cabbage;
    if (id.contains('amaranth') || id.contains('rau_den') || id.contains('den')) {
      return amaranth;
    }
    if (id.contains('basil') || id.contains('hung') || id.contains('herb')) {
      return basil;
    }
    if (id.contains('tomato') || id.contains('ca_chua')) return tomato;
    if (id.contains('strawberry') || id.contains('dau_tay')) return strawberry;
    if (id.contains('bitter_melon') || id.contains('kho_qua') || id.contains('muop_dang')) {
      return bitterMelon;
    }
    if (id.contains('cucumber') || id.contains('dua_chuot') || id.contains('dua_leo')) {
      return cucumber;
    }
    if (id.contains('melon') || id.contains('dua_luoi')) return melon;
    if (id.contains('bell_pepper') || id.contains('ot_chuong')) return bellPepper;
    if (id.contains('chili') || id.contains('ot') || id.contains('pepper')) {
      return chili;
    }
    if (id.contains('eggplant') || id.contains('ca_tim')) return eggplant;
    if (id.contains('okra') || id.contains('dau_bap')) return okra;
    if (id.contains('green_onion') || id.contains('onion') || id.contains('hanh')) {
      return greenOnion;
    }
    if (id.contains('potato') || id.contains('khoai_tay')) return potato;
    if (id.contains('carrot') || id.contains('ca_rot')) return carrot;
    if (id.contains('radish') || id.contains('cu_cai')) return radish;
    if (id.contains('ginger') || id.contains('gung')) return ginger;
    if (id.contains('green_bean') || id.contains('bean') || id.contains('dau_co_ve') || id.contains('dau_xanh')) {
      return greenBean;
    }
    if (id.contains('corn') || id.contains('ngo') || id.contains('bap')) {
      return sweetCorn;
    }
    if (id.contains('passion') || id.contains('chanh_day') || id.contains('chanh_leo')) {
      return passionFruit;
    }
    return lettuce;
  }

  /// Hệ số mật độ đóng gói thị giác tự nhiên cho từng loài trên luống 3D.
  double get canopyWidthFactor {
    switch (this) {
      case Crop3DArchetype.greenOnion:
      case Crop3DArchetype.carrot:
      case Crop3DArchetype.radish:
      case Crop3DArchetype.waterSpinach:
        return 0.82;
      case Crop3DArchetype.sweetCorn:
      case Crop3DArchetype.passionFruit:
      case Crop3DArchetype.melon:
      case Crop3DArchetype.cucumber:
      case Crop3DArchetype.bitterMelon:
      case Crop3DArchetype.tomato:
        return 1.12;
      default:
        return 1.0;
    }
  }

  /// Hệ số tỷ lệ tối ưu trên bàn xoay 3D đơn cây (tránh cắt ngọn cho cây cao,
  /// tăng khối cho rau búp thấp để cả 25 loài đều đầy đặn hài hòa).
  double get turntableScaleFactor {
    switch (this) {
      case Crop3DArchetype.sweetCorn:
        return 0.78;
      case Crop3DArchetype.tomato:
      case Crop3DArchetype.passionFruit:
        return 0.84;
      case Crop3DArchetype.greenBean:
        return 0.90;
      case Crop3DArchetype.cucumber:
      case Crop3DArchetype.bitterMelon:
      case Crop3DArchetype.melon:
      case Crop3DArchetype.okra:
      case Crop3DArchetype.greenOnion:
      case Crop3DArchetype.ginger:
        return 0.88;
      case Crop3DArchetype.mustard:
      case Crop3DArchetype.amaranth:
      case Crop3DArchetype.eggplant:
      case Crop3DArchetype.bellPepper:
      case Crop3DArchetype.chili:
      case Crop3DArchetype.basil:
      case Crop3DArchetype.waterSpinach:
      case Crop3DArchetype.bokChoy:
      case Crop3DArchetype.carrot:
      case Crop3DArchetype.radish:
      case Crop3DArchetype.potato:
        return 1.02;
      case Crop3DArchetype.lettuce:
      case Crop3DArchetype.cabbage:
      case Crop3DArchetype.spinach:
      case Crop3DArchetype.strawberry:
        return 1.18;
    }
  }

  /// Màu hoa đặc trưng theo thực vật học cho từng loài ở giai đoạn ra hoa.
  Color get blossomColor {
    switch (this) {
      case Crop3DArchetype.tomato:
      case Crop3DArchetype.cucumber:
      case Crop3DArchetype.melon:
      case Crop3DArchetype.bitterMelon:
      case Crop3DArchetype.mustard:
        return const Color(0xFFFDE047);
      case Crop3DArchetype.okra:
        return const Color(0xFFFEF08A);
      case Crop3DArchetype.strawberry:
      case Crop3DArchetype.bellPepper:
      case Crop3DArchetype.chili:
      case Crop3DArchetype.greenBean:
      case Crop3DArchetype.waterSpinach:
      case Crop3DArchetype.radish:
      case Crop3DArchetype.carrot:
        return const Color(0xFFFFFFFF);
      case Crop3DArchetype.eggplant:
      case Crop3DArchetype.basil:
      case Crop3DArchetype.passionFruit:
      case Crop3DArchetype.potato:
        return const Color(0xFFD8B4FE);
      case Crop3DArchetype.amaranth:
        return const Color(0xFFFB7185);
      case Crop3DArchetype.sweetCorn:
        return const Color(0xFFF3CF72);
      default:
        return const Color(0xFFFEF9C3);
    }
  }

  /// Nhóm cây ăn củ / thân rễ nằm sát mặt đất.
  bool get isRootCrop =>
      this == Crop3DArchetype.potato ||
      this == Crop3DArchetype.carrot ||
      this == Crop3DArchetype.radish ||
      this == Crop3DArchetype.ginger;

  /// Nhóm cây leo giàn hoặc thân cao trên bàn xoay.
  bool get isTallSpecies =>
      this == Crop3DArchetype.sweetCorn ||
      this == Crop3DArchetype.tomato ||
      this == Crop3DArchetype.cucumber ||
      this == Crop3DArchetype.bitterMelon ||
      this == Crop3DArchetype.melon ||
      this == Crop3DArchetype.greenBean ||
      this == Crop3DArchetype.passionFruit ||
      this == Crop3DArchetype.okra ||
      this == Crop3DArchetype.greenOnion ||
      this == Crop3DArchetype.ginger;
}

/// Tham số ngữ cảnh vật lý & hiển thị để vẽ từng cây 3D.
class PlantRenderContext {
  final Offset anchor;
  final double size;
  final String stageCode; // 'seedling' | 'vegetative' | 'flowering' | 'fruiting'
  final double timeSec;
  final WindSample3D wind;
  final double tapRipple; // [-1..1] xung lực gợn sóng khi chạm vào luống
  final int plantSeed;
  final double shadowStrength;
  final double leafWetness; // [0..1] độ bóng ẩm trên lá
  /// Góc xoay ngang 360° quanh trục đứng của cây (radian) cho bàn xoay 3D.
  final double yawRad;
  /// Bật chế độ chiều sâu đa lớp theo góc xoay 3D (dùng cho `Crop3DTurntable`).
  final bool turntableMode;
  /// Hệ số hiển thị mật độ hoa mượt [0..1.2] khi chuyển giai đoạn.
  final double bloomFactor;
  /// Hệ số hiển thị mật độ/độ lớn quả mượt [0..1.2] khi chuyển giai đoạn.
  final double fruitFactor;
  /// Góc chiếu đèn studio (radian) giúp bóng đổ & ánh specular di chuyển thực tế.
  final double lightAngleRad;

  const PlantRenderContext({
    required this.anchor,
    required this.size,
    required this.stageCode,
    required this.timeSec,
    required this.wind,
    this.tapRipple = 0.0,
    this.plantSeed = 0,
    this.shadowStrength = 1.0,
    this.leafWetness = 0.0,
    this.yawRad = 0.0,
    this.turntableMode = false,
    this.bloomFactor = 1.0,
    this.fruitFactor = 1.0,
    this.lightAngleRad = -0.68,
  });

  bool get isSeedling => stageCode == 'seedling';
  bool get isFlowering => stageCode == 'flowering';
  bool get isFruiting => stageCode == 'fruiting';
  bool get showBlossoms => isFlowering || isFruiting;
  bool get showMatureFruit => isFruiting || isFlowering;

  double get cosYaw => math.cos(yawRad);
  double get sinYaw => math.sin(yawRad);
  double get effectiveBloom =>
      showBlossoms ? bloomFactor.clamp(0.0, 1.25) : 0.0;
  double get effectiveFruit =>
      showMatureFruit ? fruitFactor.clamp(0.0, 1.25) : 0.0;

  /// Chiếu 1 điểm vệ tinh 3D quay quanh trục gốc cây theo `yawRad` với góc nhìn 3/4.
  ({Offset pos, double depth, double scale}) project3DOrbit({
    required double radiusX,
    required double heightY,
    required double phaseRad,
    double pitchTilt = 0.24,
  }) {
    final theta = yawRad + phaseRad;
    final rx = math.cos(theta) * radiusX;
    final rz = math.sin(theta);
    final pos = Offset(
      anchor.dx + rx * size,
      anchor.dy - heightY * size + rz * radiusX * size * pitchTilt,
    );
    final depthScale = (1.0 + rz * 0.14).clamp(0.84, 1.16);
    return (pos: pos, depth: rz, scale: depthScale);
  }

  /// Góc / độ uốn lá bất đồng bộ theo từng lá (`leafIdx`) + hướng gió + gợn sóng chạm luống.
  double leafSway(int leafIdx, {double flex = 1.0}) {
    final pPhase = (plantSeed % 53) * 0.27 + leafIdx * 1.19;
    final flutter = math.sin(timeSec * (2.6 + (leafIdx % 3) * 0.65) + pPhase) *
        (0.16 + wind.gustIntensity * 0.34);
    return (wind.swayX * 0.85 + flutter + tapRipple * 0.85) * flex;
  }

  /// Góc lắc con lắc tắt dần cho quả/bắp/trái (tần số thấp hơn lá, trễ pha quán tính nặng).
  double fruitPendulumAngle(
    int fruitIdx, {
    double weight = 1.0, // >1 = quả nặng hơn (dưa lưới, cà tím), <1 = quả nhẹ (ớt, dâu)
  }) {
    final invW = (1.0 / weight).clamp(0.45, 1.55);
    final phase = (plantSeed % 47) * 0.31 + fruitIdx * 1.63;
    // Con lắc nặng có tần số riêng thấp hơn (~1.8 rad/s) và trễ pha 0.65 rad so với gió lá
    final freq = (1.75 + 0.55 * invW);
    final lagWave = math.sin(timeSec * freq - 0.65 + phase);
    final drive = (wind.swayX * 0.22 + lagWave * (0.11 + wind.gustIntensity * 0.16)) *
        invW;
    final rippleKick = tapRipple * 0.34 * invW;
    return (drive + rippleKick).clamp(-0.62, 0.62);
  }
}

/// Bộ vẽ mô hình thực vật 3D thủ công tinh xảo cho đủ 25 loài cây trong `crops_library.json`.
class Crop3DModelsRenderer {
  Crop3DModelsRenderer._();

  static void paintPlant({
    required Canvas canvas,
    required Crop3DArchetype archetype,
    required PlantRenderContext ctx,
  }) {
    // 1. Bóng tiếp xúc mềm dưới gốc cây (nổi khối 3D trên mặt đất)
    _drawContactShadow(canvas, ctx);

    // 2. Nếu đang là giai đoạn cây con (`seedling`): vẽ chồi mầm non có nhận diện màu gốc của loài
    if (ctx.isSeedling) {
      if (ctx.turntableMode) {
        _drawTurntableSeedlingSprout(canvas, archetype, ctx);
      } else {
        _drawSeedlingSprout(canvas, archetype, ctx);
      }
      return;
    }

    // 3. Chế độ bàn xoay 3D: vẽ lớp hậu cảnh (z < 0), lõi thực vật có thị sai góc xoay
    //    và lớp tiền cảnh quay vòng 360° (z >= 0) cho cả 25 loài cây.
    if (ctx.turntableMode) {
      _drawTurntableOrbitalLayer(
        canvas: canvas,
        archetype: archetype,
        ctx: ctx,
        frontPass: false,
      );

      final widthMod = 0.92 + 0.08 * math.cos(ctx.yawRad * 2.0).abs();
      final shiftX = ctx.sinYaw * ctx.size * 0.075;
      final shiftY = math.cos(ctx.yawRad) * ctx.size * 0.015;
      canvas.save();
      canvas.translate(ctx.anchor.dx + shiftX, ctx.anchor.dy + shiftY);
      canvas.scale(widthMod, 1.0);
      canvas.translate(-ctx.anchor.dx, -ctx.anchor.dy);
      _paintSpeciesCore(canvas, archetype, ctx);
      canvas.restore();

      _drawTurntableOrbitalLayer(
        canvas: canvas,
        archetype: archetype,
        ctx: ctx,
        frontPass: true,
      );
      _drawTurntableStudioRimSheen(canvas, archetype, ctx);
    } else {
      _paintSpeciesCore(canvas, archetype, ctx);
    }

    // 4. Hạt bóng ẩm nhỏ trên tán khi đang mưa hoặc vừa tưới
    if (ctx.leafWetness > 0.25) {
      final sheenPos = Offset(
        ctx.anchor.dx + ctx.leafSway(0, flex: 0.4) * ctx.size * 0.14 - ctx.size * 0.15,
        ctx.anchor.dy - ctx.size * 0.72,
      );
      canvas.drawCircle(
        sheenPos,
        (ctx.size * 0.085).clamp(0.9, 2.2),
        Paint()
          ..color = const Color(0xFFE0F2FE)
              .withValues(alpha: (ctx.leafWetness * 0.78).clamp(0.0, 0.85)),
      );
    }
  }

  static void _paintSpeciesCore(
    Canvas canvas,
    Crop3DArchetype archetype,
    PlantRenderContext ctx,
  ) {
    switch (archetype) {
      case Crop3DArchetype.lettuce:
        _drawLettuce(canvas, ctx);
      case Crop3DArchetype.mustard:
        _drawMustard(canvas, ctx);
      case Crop3DArchetype.waterSpinach:
        _drawWaterSpinach(canvas, ctx);
      case Crop3DArchetype.bokChoy:
        _drawBokChoy(canvas, ctx);
      case Crop3DArchetype.spinach:
        _drawSpinach(canvas, ctx);
      case Crop3DArchetype.cabbage:
        _drawCabbage(canvas, ctx);
      case Crop3DArchetype.amaranth:
        _drawAmaranth(canvas, ctx);
      case Crop3DArchetype.basil:
        _drawBasil(canvas, ctx);
      case Crop3DArchetype.tomato:
        _drawTomato(canvas, ctx);
      case Crop3DArchetype.strawberry:
        _drawStrawberry(canvas, ctx);
      case Crop3DArchetype.cucumber:
        _drawCucumber(canvas, ctx);
      case Crop3DArchetype.melon:
        _drawMelon(canvas, ctx);
      case Crop3DArchetype.bellPepper:
        _drawBellPepper(canvas, ctx);
      case Crop3DArchetype.chili:
        _drawChili(canvas, ctx);
      case Crop3DArchetype.eggplant:
        _drawEggplant(canvas, ctx);
      case Crop3DArchetype.okra:
        _drawOkra(canvas, ctx);
      case Crop3DArchetype.bitterMelon:
        _drawBitterMelon(canvas, ctx);
      case Crop3DArchetype.greenOnion:
        _drawGreenOnion(canvas, ctx);
      case Crop3DArchetype.potato:
        _drawPotato(canvas, ctx);
      case Crop3DArchetype.carrot:
        _drawCarrot(canvas, ctx);
      case Crop3DArchetype.radish:
        _drawRadish(canvas, ctx);
      case Crop3DArchetype.ginger:
        _drawGinger(canvas, ctx);
      case Crop3DArchetype.greenBean:
        _drawGreenBean(canvas, ctx);
      case Crop3DArchetype.sweetCorn:
        _drawSweetCorn(canvas, ctx);
      case Crop3DArchetype.passionFruit:
        _drawPassionFruit(canvas, ctx);
    }
  }

  static void _drawContactShadow(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final shadowAlpha = (0.28 * ctx.shadowStrength).clamp(0.08, 0.34);
    final windOffset = ctx.wind.swayX * s * 0.08;
    final lightShiftX = ctx.turntableMode
        ? -math.cos(ctx.lightAngleRad) * s * 0.16
        : s * 0.12;
    final lightShiftY = ctx.turntableMode
        ? -math.sin(ctx.lightAngleRad) * s * 0.06
        : s * 0.06;
    final shadowWidth = ctx.isSeedling ? s * 0.92 : s * 1.55;
    final shadowHeight = ctx.isSeedling ? s * 0.42 : s * 0.68;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(
          ctx.anchor.dx + lightShiftX + windOffset,
          ctx.anchor.dy + lightShiftY,
        ),
        width: shadowWidth,
        height: shadowHeight,
      ),
      Paint()..color = const Color(0xFF142719).withValues(alpha: shadowAlpha),
    );
  }

  static void _drawSeedlingSprout(
    Canvas canvas,
    Crop3DArchetype archetype,
    PlantRenderContext ctx,
  ) {
    final s = ctx.size;
    final sway = ctx.leafSway(0, flex: 0.9) * s * 0.18;
    final top = Offset(ctx.anchor.dx + sway, ctx.anchor.dy - s * 0.62);

    // Thân mầm cong mềm
    final stem = Path()
      ..moveTo(ctx.anchor.dx, ctx.anchor.dy)
      ..quadraticBezierTo(
        ctx.anchor.dx + sway * 0.35,
        ctx.anchor.dy - s * 0.32,
        top.dx,
        top.dy,
      );
    canvas.drawPath(
      stem,
      Paint()
        ..color = const Color(0xFF6CC04A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (s * 0.14).clamp(1.2, 2.5)
        ..strokeCap = StrokeCap.round,
    );

    final leafLight = Color.lerp(archetype.primaryGreen, const Color(0xFFD9F99D), 0.42)!;
    final leafDark = Color.lerp(archetype.primaryGreen, const Color(0xFF14532D), 0.25)!;
    _drawShadedLeaf(
      canvas: canvas,
      base: top,
      tip: Offset(top.dx - s * 0.42 + sway * 0.25, top.dy - s * 0.22),
      width: s * 0.30,
      lightColor: leafLight,
      darkColor: leafDark,
    );
    _drawShadedLeaf(
      canvas: canvas,
      base: top,
      tip: Offset(top.dx + s * 0.44 + sway * 0.25, top.dy - s * 0.18),
      width: s * 0.30,
      lightColor: leafLight,
      darkColor: leafDark,
    );
  }

  /// Chồi mầm non 3D xoay 360° cho giai đoạn `Cây con` trên bàn xoay.
  static void _drawTurntableSeedlingSprout(
    Canvas canvas,
    Crop3DArchetype archetype,
    PlantRenderContext ctx,
  ) {
    final s = ctx.size;
    final sway = ctx.leafSway(0, flex: 0.95) * s * 0.16;
    final top = Offset(ctx.anchor.dx + sway, ctx.anchor.dy - s * 0.72);
    final leafLight =
        Color.lerp(archetype.primaryGreen, const Color(0xFFD9F99D), 0.44)!;
    final leafDark =
        Color.lerp(archetype.primaryGreen, const Color(0xFF14532D), 0.28)!;
    const veinColor = Color(0xFFECFCCB);

    // 3 lá mầm (2 lá mầm chính đối diện + 1 chồi lá thật nhú lên) sắp xếp theo chiều sâu Z
    final cotyledons = <({
      double phase,
      double radius,
      double lift,
      double width,
      bool isPlumule,
    })>[
      (phase: 0.0, radius: 0.56, lift: 0.22, width: 0.34, isPlumule: false),
      (phase: math.pi, radius: 0.56, lift: 0.18, width: 0.34, isPlumule: false),
      (phase: math.pi * 0.52, radius: 0.30, lift: 0.40, width: 0.22, isPlumule: true),
    ];

    final projected = cotyledons.map((leaf) {
      final theta = ctx.yawRad + leaf.phase;
      final rx = math.cos(theta) * leaf.radius;
      final rz = math.sin(theta);
      final tip = Offset(
        top.dx + rx * s + sway * 0.22,
        top.dy - leaf.lift * s + rz * s * 0.12,
      );
      return (leaf: leaf, tip: tip, depth: rz);
    }).toList()
      ..sort((a, b) => a.depth.compareTo(b.depth));

    void paintLeaf(({
      ({
        double phase,
        double radius,
        double lift,
        double width,
        bool isPlumule,
      }) leaf,
      Offset tip,
      double depth,
    }) item) {
      final depthShade = item.depth < 0 ? 0.20 : 0.0;
      final lCol = item.leaf.isPlumule
          ? Color.lerp(leafLight, const Color(0xFFF7FEE7), 0.35)!
          : Color.lerp(leafLight, leafDark, depthShade)!;
      final dCol = Color.lerp(leafDark, const Color(0xFF0E3A20), depthShade)!;
      _drawShadedLeaf(
        canvas: canvas,
        base: top,
        tip: item.tip,
        width: s * item.leaf.width * (0.92 + item.depth * 0.10),
        lightColor: lCol,
        darkColor: dCol,
        veinColor: veinColor,
      );
    }

    // Vẽ lá phía sau thân
    for (final item in projected.where((e) => e.depth < 0)) {
      paintLeaf(item);
    }

    // Thân mầm mọng sáng có viền sáng nhẹ
    final stem = Path()
      ..moveTo(ctx.anchor.dx, ctx.anchor.dy)
      ..quadraticBezierTo(
        ctx.anchor.dx + sway * 0.38,
        ctx.anchor.dy - s * 0.36,
        top.dx,
        top.dy,
      );
    canvas.drawPath(
      stem,
      Paint()
        ..color = const Color(0xFF56B244)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (s * 0.15).clamp(2.0, 5.2)
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      stem,
      Paint()
        ..color = const Color(0xFFD9F99D).withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (s * 0.055).clamp(0.8, 2.0)
        ..strokeCap = StrokeCap.round,
    );

    // Vẽ lá phía trước thân
    for (final item in projected.where((e) => e.depth >= 0)) {
      paintLeaf(item);
    }

    // Giọt sương nhỏ lấp lánh trên chồi non
    final dewPos = Offset(top.dx - s * 0.10, top.dy - s * 0.14);
    canvas.drawCircle(
      dewPos,
      (s * 0.065).clamp(1.4, 3.2),
      Paint()..color = const Color(0xFFE0F2FE).withValues(alpha: 0.85),
    );
  }

  /// Vẽ các phần tử vệ tinh 3D xoay vòng 360° quanh trục cây (lá ngoài, hoa nở, quả/củ)
  /// phân tách thành lớp hậu cảnh (`frontPass: false`) và lớp tiền cảnh (`frontPass: true`).
  static void _drawTurntableOrbitalLayer({
    required Canvas canvas,
    required Crop3DArchetype archetype,
    required PlantRenderContext ctx,
    required bool frontPass,
  }) {
    final s = ctx.size;
    final a = ctx.anchor;
    final isTall = archetype.isTallSpecies;
    final isRoot = archetype.isRootCrop;

    // 1. Vệ tinh tán lá 3D (quay đều quanh thân tạo cảm giác tán tròn khối thật khi xoay)
    final leafOrbitCount = isTall ? 4 : 5;
    final leafItems = <({
      int idx,
      Offset pos,
      double depth,
      double scale,
      double heightY,
    })>[];
    for (var i = 0; i < leafOrbitCount; i++) {
      final phase = (i / leafOrbitCount) * math.pi * 2.0 + 0.38;
      final heightY = isTall
          ? (0.56 + (i % 3) * 0.34)
          : (isRoot ? (0.48 + (i % 2) * 0.24) : (0.38 + (i % 2) * 0.22));
      final radiusX = isTall
          ? (0.48 + (i.isEven ? 0.08 : -0.04))
          : (0.64 + (i.isEven ? 0.06 : -0.05));
      final p = ctx.project3DOrbit(
        radiusX: radiusX,
        heightY: heightY,
        phaseRad: phase,
        pitchTilt: 0.25,
      );
      final belongsHere = frontPass ? p.depth >= 0.0 : p.depth < 0.0;
      if (belongsHere) {
        leafItems.add((
          idx: i,
          pos: p.pos,
          depth: p.depth,
          scale: p.scale,
          heightY: heightY,
        ));
      }
    }
    leafItems.sort((x, y) => x.depth.compareTo(y.depth));

    final baseLight = Color.lerp(
      archetype.primaryGreen,
      const Color(0xFFCCF5A5),
      frontPass ? 0.28 : 0.08,
    )!;
    final baseDark = Color.lerp(
      archetype.primaryGreen,
      const Color(0xFF0E3A21),
      frontPass ? 0.32 : 0.52,
    )!;

    for (final item in leafItems) {
      final sway = ctx.leafSway(item.idx + 9, flex: 0.85) * s * 0.14;
      final stemOrigin = Offset(
        a.dx + ctx.sinYaw * s * 0.05,
        a.dy - item.heightY * s * 0.72,
      );
      final tip = Offset(item.pos.dx + sway, item.pos.dy - s * 0.08);
      if (archetype == Crop3DArchetype.greenOnion) {
        // Ống hành rỗng 3D xoay quanh bó
        canvas.drawPath(
          Path()
            ..moveTo(a.dx + (item.pos.dx - a.dx) * 0.28, a.dy - s * 0.14)
            ..quadraticBezierTo(
              (a.dx + tip.dx) * 0.5 + sway * 0.3,
              a.dy - s * 0.72,
              tip.dx,
              tip.dy - s * 0.62,
            ),
          Paint()
            ..color = frontPass
                ? const Color(0xFF4ADE72).withValues(alpha: 0.90)
                : const Color(0xFF1F7A3E).withValues(alpha: 0.80)
            ..style = PaintingStyle.stroke
            ..strokeWidth = (s * 0.105 * item.scale).clamp(1.6, 4.6)
            ..strokeCap = StrokeCap.round,
        );
      } else if (archetype == Crop3DArchetype.amaranth) {
        // Lá dền đỏ tía quay quanh trục
        _drawShadedLeaf(
          canvas: canvas,
          base: stemOrigin,
          tip: tip,
          width: s * 0.34 * item.scale,
          lightColor: frontPass
              ? const Color(0xFFF43F7E)
              : const Color(0xFF9D174D),
          darkColor: frontPass
              ? const Color(0xFF831843)
              : const Color(0xFF500724),
          veinColor: const Color(0xFFFBCFE8),
        );
      } else {
        _drawShadedLeaf(
          canvas: canvas,
          base: stemOrigin,
          tip: tip,
          width: s * (isTall ? 0.32 : 0.38) * item.scale,
          lightColor: baseLight,
          darkColor: baseDark,
          veinColor: frontPass ? const Color(0xFFDCFCE7) : null,
        );
      }
    }

    // 2. Hoa nở 3D quay vòng (nổi bật rõ rệt ở giai đoạn `Ra hoa` & lấp ló ở `Thu hoạch`)
    final bloomAmt = ctx.effectiveBloom;
    if (bloomAmt > 0.05) {
      final blossomCount = ctx.isFlowering ? 5 : 2;
      final blossomItems = <({int idx, Offset pos, double depth, double scale})>[];
      for (var i = 0; i < blossomCount; i++) {
        final phase = (i / blossomCount) * math.pi * 2.0 + 0.92;
        final heightY = isTall
            ? (0.78 + (i % 3) * 0.28)
            : (0.58 + (i % 2) * 0.22);
        final radiusX = isTall ? 0.46 : 0.54;
        final p = ctx.project3DOrbit(
          radiusX: radiusX,
          heightY: heightY,
          phaseRad: phase,
          pitchTilt: 0.26,
        );
        final belongsHere = frontPass ? p.depth >= 0.0 : p.depth < 0.0;
        if (belongsHere) {
          blossomItems.add((idx: i, pos: p.pos, depth: p.depth, scale: p.scale));
        }
      }
      blossomItems.sort((x, y) => x.depth.compareTo(y.depth));

      for (final b in blossomItems) {
        final sway = ctx.leafSway(b.idx + 17, flex: 0.9) * s * 0.12;
        final center = Offset(b.pos.dx + sway, b.pos.dy);
        final r = s * 0.115 * b.scale * bloomAmt.clamp(0.25, 1.15);
        _drawOrbitalBlossom(
          canvas: canvas,
          center: center,
          radius: r,
          petalColor: archetype.blossomColor,
          depthDim: frontPass ? 0.0 : 0.22,
        );
      }
    }

    // 3. Quả / Trái / Củ 3D quay vòng theo góc xoay (đung đưa con lắc ở tiền & hậu cảnh)
    final fruitAmt = ctx.effectiveFruit;
    if (fruitAmt > 0.05 && archetype.hasDistinctFruitOrRoot) {
      final fruitCount = ctx.isFruiting ? 3 : 2;
      final fruitItems = <({int idx, Offset pos, double depth, double scale})>[];
      for (var i = 0; i < fruitCount; i++) {
        final phase = (i / fruitCount) * math.pi * 2.0 + 0.55;
        final heightY = isRoot
            ? 0.06
            : (isTall ? (0.76 + (i % 2) * 0.30) : (0.44 + (i % 2) * 0.18));
        final radiusX = isRoot ? 0.40 : (isTall ? 0.42 : 0.46);
        final p = ctx.project3DOrbit(
          radiusX: radiusX,
          heightY: heightY,
          phaseRad: phase,
          pitchTilt: 0.28,
        );
        final belongsHere = frontPass ? p.depth >= 0.0 : p.depth < 0.0;
        if (belongsHere) {
          fruitItems.add((idx: i, pos: p.pos, depth: p.depth, scale: p.scale));
        }
      }
      fruitItems.sort((x, y) => x.depth.compareTo(y.depth));

      for (final f in fruitItems) {
        final swing = ctx.fruitPendulumAngle(f.idx + 4, weight: 1.05);
        final sizeMul =
            (ctx.isFruiting ? 1.0 : 0.68) * f.scale * fruitAmt.clamp(0.2, 1.15);
        _drawOrbitalFruitOrRoot(
          canvas: canvas,
          archetype: archetype,
          pivot: f.pos,
          s: s * sizeMul,
          swingAngle: swing,
          isFront: frontPass,
        );
      }
    }
  }

  static void _drawOrbitalBlossom({
    required Canvas canvas,
    required Offset center,
    required double radius,
    required Color petalColor,
    required double depthDim,
  }) {
    final pCol = Color.lerp(petalColor, const Color(0xFF1F4E35), depthDim)!;
    final petalPaint = Paint()..color = pCol.withValues(alpha: 0.94);
    for (var k = 0; k < 5; k++) {
      final ang = (k / 5.0) * math.pi * 2.0;
      canvas.drawCircle(
        Offset(
          center.dx + math.cos(ang) * radius * 0.66,
          center.dy + math.sin(ang) * radius * 0.66,
        ),
        radius * 0.52,
        petalPaint,
      );
    }
    canvas.drawCircle(
      center,
      radius * 0.42,
      Paint()..color = const Color(0xFFF59E0B),
    );
  }

  static void _drawOrbitalFruitOrRoot({
    required Canvas canvas,
    required Crop3DArchetype archetype,
    required Offset pivot,
    required double s,
    required double swingAngle,
    required bool isFront,
  }) {
    final dim = isFront ? 0.0 : 0.24;
    final baseAccent = Color.lerp(archetype.accentColor, const Color(0xFF112A1B), dim)!;
    final hiAccent = Color.lerp(baseAccent, Colors.white, isFront ? 0.42 : 0.18)!;
    final loAccent = Color.lerp(baseAccent, Colors.black, 0.34)!;

    canvas.save();
    canvas.translate(pivot.dx, pivot.dy);
    if (!archetype.isRootCrop) {
      canvas.rotate(swingAngle);
    }

    if (archetype.isRootCrop) {
      // Củ vệ tinh lấp ló sát cổ đất (khoai tây, cà rốt, củ cải, gừng)
      final rect = Rect.fromCenter(
        center: Offset.zero,
        width: s * 0.32,
        height: s * 0.22,
      );
      canvas.drawOval(
        rect,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.35),
            colors: [hiAccent, baseAccent, loAccent],
          ).createShader(rect),
      );
    } else if (archetype == Crop3DArchetype.greenBean) {
      // Cặp trái đậu cô ve cong bóng căng mọng quay vòng 360°
      canvas.save();
      canvas.rotate(-0.18);
      _drawCurvedGreenBeanPod(
        canvas: canvas,
        length: s * 0.44,
        thickness: s * 0.115,
        curveX: s * 0.11,
        isFront: isFront,
      );
      canvas.restore();
      canvas.save();
      canvas.rotate(0.22);
      _drawCurvedGreenBeanPod(
        canvas: canvas,
        length: s * 0.38,
        thickness: s * 0.105,
        curveX: -s * 0.09,
        isFront: isFront,
      );
      canvas.restore();
    } else if (archetype == Crop3DArchetype.cucumber ||
        archetype == Crop3DArchetype.bitterMelon ||
        archetype == Crop3DArchetype.okra) {
      // Quả thuôn dài (dưa chuột, khổ qua, đậu bắp)
      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(-s * 0.075, 0, s * 0.15, s * 0.42),
        Radius.circular(s * 0.075),
      );
      canvas.drawRRect(
        rrect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [hiAccent, baseAccent, loAccent],
          ).createShader(rrect.outerRect),
      );
    } else if (archetype == Crop3DArchetype.chili) {
      // Trái ớt chỉ thiên chĩa ngược lên
      final pod = Path()
        ..moveTo(-s * 0.055, 0)
        ..quadraticBezierTo(-s * 0.04, -s * 0.18, 0, -s * 0.32)
        ..quadraticBezierTo(s * 0.05, -s * 0.18, s * 0.055, 0)
        ..close();
      canvas.drawPath(
        pod,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [loAccent, baseAccent, hiAccent],
          ).createShader(Rect.fromLTWH(-s * 0.07, -s * 0.34, s * 0.14, s * 0.34)),
      );
    } else {
      // Quả tròn / bầu 3D (cà chua, dâu tây, dưa lưới, ớt chuông, cà tím, chanh dây, bắp ngô)
      final r = s * 0.165;
      final fc = Offset(0, r * 0.85);
      canvas.drawLine(
        Offset.zero,
        Offset(0, r * 0.3),
        Paint()
          ..color = const Color(0xFF286C38)
          ..strokeWidth = (s * 0.032).clamp(0.9, 1.8),
      );
      canvas.drawCircle(
        fc,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.35),
            colors: [hiAccent, baseAccent, loAccent],
          ).createShader(Rect.fromCircle(center: fc, radius: r)),
      );
      if (isFront) {
        canvas.drawCircle(
          Offset(fc.dx - r * 0.30, fc.dy - r * 0.30),
          r * 0.28,
          Paint()..color = Colors.white.withValues(alpha: 0.72),
        );
      }
    }
    canvas.restore();
  }

  /// Vệt ánh sáng studio mảnh lướt trên bề mặt tán lá theo góc xoay bàn xoay & đèn chiếu.
  static void _drawTurntableStudioRimSheen(
    Canvas canvas,
    Crop3DArchetype archetype,
    PlantRenderContext ctx,
  ) {
    final s = ctx.size;
    final lightDiff = math.cos(ctx.yawRad - ctx.lightAngleRad);
    final sheenX = ctx.anchor.dx + math.cos(ctx.lightAngleRad) * s * 0.24;
    final sheenY = ctx.anchor.dy - s * (archetype.isTallSpecies ? 1.08 : 0.68);
    final alpha = (0.16 + 0.12 * (0.5 + 0.5 * lightDiff)).clamp(0.08, 0.30);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(sheenX, sheenY),
        width: s * 0.56,
        height: s * 0.24,
      ),
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: alpha),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(
          Rect.fromCenter(
            center: Offset(sheenX, sheenY),
            width: s * 0.56,
            height: s * 0.24,
          ),
        ),
    );
  }

  // ===========================================================================
  // GROUP A: LEAFY GREENS & HERBS (8 species)
  // ===========================================================================

  /// 1. Rau xà lách (lettuce) — Búp lá xòe 3 tầng xoăn viền sáng, lõi vàng chanh.
  static void _drawLettuce(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;

    // Tầng ngoài (5 lá xoăn xanh ngọc)
    for (var i = 0; i < 5; i++) {
      final ang = -math.pi + (i / 4.0) * math.pi;
      final sway = ctx.leafSway(i, flex: 0.72) * s * 0.14;
      final cx = a.dx + math.cos(ang) * s * 0.44 + sway;
      final cy = a.dy - s * 0.30 + math.sin(ang) * s * 0.14;
      final r = s * 0.44;
      canvas.drawCircle(
        Offset(cx, cy),
        r,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.35, -0.45),
            colors: [Color(0xFFA7EE69), Color(0xFF61B842), Color(0xFF3A7E29)],
          ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: r)),
      );
    }

    // Tầng giữa (4 búp xoăn sáng)
    final midSway = ctx.leafSway(5, flex: 0.55) * s * 0.13;
    for (var i = 0; i < 4; i++) {
      final dx = (i - 1.5) * s * 0.24 + midSway;
      final dy = -s * (0.48 + (i == 1 || i == 2 ? 0.10 : 0.0));
      final c = Offset(a.dx + dx, a.dy + dy);
      final r = s * 0.36;
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.3, -0.4),
            colors: [Color(0xFFC8F784), Color(0xFF7FD04E), Color(0xFF4C9B31)],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    // Lõi búp non xà lách bơ sáng bóng
    final heart = Offset(a.dx + midSway * 1.15, a.dy - s * 0.56);
    canvas.drawCircle(
      heart,
      s * 0.28,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.35),
          colors: [Color(0xFFF1FDB8), Color(0xFFB5EC6E), Color(0xFF6EC047)],
        ).createShader(Rect.fromCircle(center: heart, radius: s * 0.28)),
    );
    _drawSpecularArc(canvas, Offset(heart.dx - s * 0.08, heart.dy - s * 0.10), s * 0.18);
  }

  /// 2. Rau cải ngọt (mustard) — Cụm cuống xanh nhạt vươn dáng bình hoa + lá bầu + ngồng hoa vàng.
  static void _drawMustard(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;
    const angles = [-0.62, -0.25, 0.18, 0.58];
    const heights = [1.05, 1.24, 1.18, 0.98];

    for (var i = 0; i < angles.length; i++) {
      final sway = ctx.leafSway(i, flex: 1.05) * s * 0.20;
      final h = s * heights[i];
      final tip = Offset(
        a.dx + math.sin(angles[i]) * h * 0.72 + sway,
        a.dy - math.cos(angles[i]) * h * 0.92,
      );
      final mid = Offset(
        a.dx + math.sin(angles[i]) * h * 0.32 + sway * 0.4,
        a.dy - h * 0.46,
      );
      // Cuống cải giòn màu xanh cốm nhạt
      canvas.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..quadraticBezierTo(mid.dx, mid.dy, tip.dx, tip.dy),
        Paint()
          ..color = const Color(0xFFBEF2A6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (s * 0.15).clamp(1.3, 2.8)
          ..strokeCap = StrokeCap.round,
      );
      _drawShadedLeaf(
        canvas: canvas,
        base: mid,
        tip: tip,
        width: s * 0.42,
        lightColor: const Color(0xFF5CE082),
        darkColor: const Color(0xFF1A7A46),
        veinColor: const Color(0xFFD9FAD0),
      );
    }

    // Ngồng hoa cải vàng đặc trưng khi ra hoa/trưởng thành
    if (ctx.showBlossoms) {
      final fSway = ctx.leafSway(7, flex: 1.35) * s * 0.24;
      final stalkTop = Offset(a.dx + fSway, a.dy - s * 1.46);
      canvas.drawLine(
        Offset(a.dx, a.dy - s * 0.5),
        stalkTop,
        Paint()
          ..color = const Color(0xFF7ED957)
          ..strokeWidth = (s * 0.10).clamp(1.0, 2.0),
      );
      final bob = math.sin(ctx.fruitPendulumAngle(0, weight: 0.6)) * s * 0.14;
      for (var k = 0; k < 4; k++) {
        final fx = stalkTop.dx + (k - 1.5) * s * 0.13 + bob;
        final fy = stalkTop.dy - (k % 2) * s * 0.12;
        canvas.drawCircle(
          Offset(fx, fy),
          (s * 0.12).clamp(1.5, 3.0),
          Paint()..color = const Color(0xFFFACC15),
        );
      }
    }
  }

  /// 3. Rau muống (water_spinach) — Bụi cọng rỗng vươn cong rủ với lá mũi tên nhọn đặc trưng.
  static void _drawWaterSpinach(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;
    const dirs = [-0.85, -0.45, -0.08, 0.32, 0.78];

    for (var i = 0; i < dirs.length; i++) {
      final sway = ctx.leafSway(i, flex: 1.25) * s * 0.22;
      final len = s * (0.95 + (i % 2) * 0.26);
      final ctrl = Offset(
        a.dx + dirs[i] * len * 0.55 + sway * 0.5,
        a.dy - len * 0.72,
      );
      final tip = Offset(
        a.dx + dirs[i] * len * 0.92 + sway,
        a.dy - len * 0.94 + (i == 0 || i == 4 ? s * 0.18 : 0.0),
      );
      canvas.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..quadraticBezierTo(ctrl.dx, ctrl.dy, tip.dx, tip.dy),
        Paint()
          ..color = const Color(0xFF52C76F)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (s * 0.11).clamp(1.1, 2.2)
          ..strokeCap = StrokeCap.round,
      );

      // Lá hình mũi tên mảnh nhọn của rau muống
      _drawArrowLeaf(
        canvas: canvas,
        base: Offset(
          (ctrl.dx + tip.dx) * 0.5,
          (ctrl.dy + tip.dy) * 0.5,
        ),
        tip: Offset(tip.dx + dirs[i] * s * 0.25 + sway * 0.2, tip.dy - s * 0.16),
        width: s * 0.24,
        lightColor: const Color(0xFF4ADE80),
        darkColor: const Color(0xFF15803D),
      );
    }
  }

  /// 4. Cải thìa / Cải chíp (bok_choy) — Bẹ trắng ngọc phồng mọng ôm sát + phiến lá thìa xanh đậm bóng.
  static void _drawBokChoy(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;

    // 1. Cụm lá thìa xòe đối xứng 2 bên & giữa
    const offsets = [
      (-0.46, 0.92, -0.42),
      (0.46, 0.92, 0.42),
      (-0.22, 1.12, -0.18),
      (0.22, 1.12, 0.18),
      (0.0, 1.02, 0.0),
    ];

    for (var i = 0; i < offsets.length; i++) {
      final (ox, hMul, tilt) = offsets[i];
      final sway = ctx.leafSway(i, flex: 0.85) * s * 0.16;
      final petioleTop = Offset(
        a.dx + ox * s * 0.62 + sway * 0.45,
        a.dy - s * 0.44 * hMul,
      );
      final leafTip = Offset(
        a.dx + ox * s * 1.08 + sway,
        a.dy - s * 1.06 * hMul,
      );

      // Phiến lá thìa bầu xanh đậm bóng
      _drawShadedLeaf(
        canvas: canvas,
        base: petioleTop,
        tip: leafTip,
        width: s * 0.44,
        lightColor: const Color(0xFF2EA866),
        darkColor: const Color(0xFF115230),
        veinColor: const Color(0xFFECFDF5),
      );

      // Bẹ cải trắng ngọc phồng mọng đặc trưng của cải thìa
      final stalkPath = Path()
        ..moveTo(a.dx + tilt * s * 0.16, a.dy)
        ..quadraticBezierTo(
          a.dx + ox * s * 0.58 + sway * 0.2,
          a.dy - s * 0.22,
          petioleTop.dx,
          petioleTop.dy,
        );
      canvas.drawPath(
        stalkPath,
        Paint()
          ..color = const Color(0xFFEBF7EC)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (s * 0.22).clamp(2.2, 4.4)
          ..strokeCap = StrokeCap.round,
      );
    }

    // Đế bẹ cải trắng bóng nối liền gốc
    final baseBulb = Rect.fromCenter(
      center: Offset(a.dx, a.dy - s * 0.22),
      width: s * 0.72,
      height: s * 0.48,
    );
    canvas.drawOval(
      baseBulb,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.3, -0.35),
          colors: [Color(0xFFFFFFFF), Color(0xFFE2F5E5), Color(0xFFAED9B7)],
        ).createShader(baseBulb),
    );
  }

  /// 5. Cải bó xôi (spinach) — Hoa thị thấp, lá hình thuổng dày nhăn màu xanh rừng đậm + gân sáng.
  static void _drawSpinach(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;

    for (var i = 0; i < 6; i++) {
      final angle = -math.pi * 0.92 + (i / 5.0) * math.pi * 0.84;
      final sway = ctx.leafSway(i, flex: 0.78) * s * 0.15;
      final reach = s * (0.85 + (i % 2) * 0.18);
      final tip = Offset(
        a.dx + math.cos(angle) * reach * 0.95 + sway,
        a.dy - s * 0.30 + math.sin(angle) * reach * 0.52 - s * 0.24,
      );
      _drawShadedLeaf(
        canvas: canvas,
        base: Offset(a.dx, a.dy - s * 0.14),
        tip: tip,
        width: s * 0.44,
        lightColor: const Color(0xFF339B5B),
        darkColor: const Color(0xFF134E2B),
        veinColor: const Color(0xFF8CE2A4),
      );
    }
    // Lá non giữa dựng nhẹ
    final cSway = ctx.leafSway(6, flex: 0.75) * s * 0.14;
    _drawShadedLeaf(
      canvas: canvas,
      base: Offset(a.dx, a.dy - s * 0.18),
      tip: Offset(a.dx + cSway, a.dy - s * 0.88),
      width: s * 0.36,
      lightColor: const Color(0xFF4ADE80),
      darkColor: const Color(0xFF166534),
      veinColor: const Color(0xFFBBF7D0),
    );
  }

  /// 6. Bắp cải (cabbage) — Búp cầu tròn cuốn chặt màu xanh bạc ngọc, ôm bởi 5 lá ngoài bản rộng.
  static void _drawCabbage(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;
    final headSway = ctx.leafSway(0, flex: 0.32) * s * 0.10;

    // 4 lá bọc ngoài bản rộng xanh ánh lam
    const outerDirs = [(-0.88, -0.20), (0.88, -0.20), (-0.52, -0.56), (0.52, -0.56)];
    for (var i = 0; i < outerDirs.length; i++) {
      final (dx, dy) = outerDirs[i];
      final lSway = ctx.leafSway(i + 1, flex: 0.68) * s * 0.14;
      _drawShadedLeaf(
        canvas: canvas,
        base: Offset(a.dx, a.dy - s * 0.22),
        tip: Offset(a.dx + dx * s + lSway, a.dy + dy * s - s * 0.28),
        width: s * 0.58,
        lightColor: const Color(0xFF68BE83),
        darkColor: const Color(0xFF2D6E48),
        veinColor: const Color(0xFFD9F3E1),
      );
    }

    // Quả cầu búp bắp cải 3D cuộn chặt
    final center = Offset(a.dx + headSway, a.dy - s * 0.52);
    final headR = s * 0.56;
    canvas.drawCircle(
      center,
      headR,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.40),
          radius: 0.95,
          colors: [Color(0xFFDDF8D6), Color(0xFF8CD691), Color(0xFF3E8954)],
        ).createShader(Rect.fromCircle(center: center, radius: headR)),
    );

    // Đường vân cuốn lá xoắn trăng khuyết trên búp bắp cải
    final foldPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.08).clamp(0.9, 1.8)
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFEDFCE9).withValues(alpha: 0.85);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: headR * 0.78),
      -2.3,
      2.2,
      false,
      foldPaint,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: headR * 0.52),
      0.2,
      2.3,
      false,
      foldPaint,
    );
    _drawSpecularArc(canvas, Offset(center.dx - headR * 0.26, center.dy - headR * 0.28), headR * 0.48);
  }

  /// 7. Rau dền (amaranth) — Thân đứng lá tim màu đỏ tía rực rỡ viền xanh ngọc + bông chùm tía.
  static void _drawAmaranth(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;
    final topSway = ctx.leafSway(0, flex: 1.05) * s * 0.22;
    final top = Offset(a.dx + topSway, a.dy - s * 1.24);

    // Thân rau dền ánh hồng tía
    canvas.drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(a.dx + topSway * 0.4, a.dy - s * 0.62, top.dx, top.dy),
      Paint()
        ..color = const Color(0xFFA21C52)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (s * 0.16).clamp(1.4, 3.0)
        ..strokeCap = StrokeCap.round,
    );

    // Các tầng lá dền đỏ tía viền xanh
    for (var tier = 0; tier < 3; tier++) {
      final frac = 0.34 + tier * 0.27;
      final node = Offset(
        a.dx + topSway * frac,
        a.dy - s * 1.24 * frac,
      );
      final span = s * (0.68 - tier * 0.11);
      for (final side in [-1.0, 1.0]) {
        final lSway = ctx.leafSway(tier * 2 + (side > 0 ? 1 : 0), flex: 0.95) * s * 0.14;
        final tip = Offset(
          node.dx + side * span + lSway,
          node.dy - s * 0.22,
        );
        // Viền xanh ngoài + ruột lá đỏ dền rực rỡ
        _drawShadedLeaf(
          canvas: canvas,
          base: node,
          tip: tip,
          width: s * 0.40,
          lightColor: const Color(0xFF4CA957),
          darkColor: const Color(0xFF236634),
        );
        _drawShadedLeaf(
          canvas: canvas,
          base: node,
          tip: Offset(node.dx + side * span * 0.80 + lSway * 0.8, node.dy - s * 0.18),
          width: s * 0.28,
          lightColor: const Color(0xFFF43F7E),
          darkColor: const Color(0xFF9D174D),
          veinColor: const Color(0xFFFBCFE8),
        );
      }
    }

    // Chùm bông dền đỏ trên ngọn
    final plumeCenter = Offset(top.dx, top.dy - s * 0.12);
    canvas.drawOval(
      Rect.fromCenter(center: plumeCenter, width: s * 0.34, height: s * 0.40),
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.2, -0.3),
          colors: [Color(0xFFFB7185), Color(0xFFBE185D), Color(0xFF831843)],
        ).createShader(
          Rect.fromCenter(center: plumeCenter, width: s * 0.34, height: s * 0.40),
        ),
    );
  }

  /// 8. Húng quế (basil) — Bụi thơm thân tím nhạt, lá bầu khum bóng loáng đối xứng + ngọn hoa tím.
  static void _drawBasil(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;
    const stems = [-0.36, 0.0, 0.36];

    for (var idx = 0; idx < stems.length; idx++) {
      final sway = ctx.leafSway(idx, flex: 0.92) * s * 0.18;
      final h = s * (idx == 1 ? 1.15 : 0.88);
      final top = Offset(a.dx + stems[idx] * s * 0.65 + sway, a.dy - h);

      canvas.drawLine(
        a,
        top,
        Paint()
          ..color = const Color(0xFF4C3957)
          ..strokeWidth = (s * 0.11).clamp(1.1, 2.2)
          ..strokeCap = StrokeCap.round,
      );

      // Các cặp lá khum bóng đặc trưng của húng quế
      for (var pair = 0; pair < 2; pair++) {
        final t = 0.45 + pair * 0.38;
        final p = Offset.lerp(a, top, t)!;
        for (final side in [-1.0, 1.0]) {
          final leafC = Offset(
            p.dx + side * s * 0.25 + sway * 0.15,
            p.dy - s * 0.06,
          );
          final rect = Rect.fromCenter(
            center: leafC,
            width: s * 0.42,
            height: s * 0.30,
          );
          canvas.drawOval(
            rect,
            Paint()
              ..shader = const RadialGradient(
                center: Alignment(-0.35, -0.45),
                colors: [Color(0xFF6EE7A8), Color(0xFF1EA861), Color(0xFF116B3E)],
              ).createShader(rect),
          );
          _drawSpecularArc(canvas, Offset(leafC.dx - s * 0.06, leafC.dy - s * 0.05), s * 0.14);
        }
      }

      // Búp hoa húng quế tím trắng ở đỉnh
      if (ctx.showBlossoms && idx == 1) {
        for (var b = 0; b < 3; b++) {
          canvas.drawCircle(
            Offset(top.dx, top.dy - s * (0.10 + b * 0.12)),
            (s * 0.09).clamp(1.2, 2.4),
            Paint()..color = b.isEven ? const Color(0xFFA855F7) : const Color(0xFFF3E8FF),
          );
        }
      }
    }
  }

  // ===========================================================================
  // GROUP B: FRUITING VEGETABLES & VINES (9 species)
  // ===========================================================================

  /// 9. Cà chua (tomato) — Cọc giàn tre, tán lá kép rậm, hoa vàng & chùm quả cà chua đỏ bóng lắc con lắc.
  static void _drawTomato(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;
    final vineSway = ctx.leafSway(0, flex: 0.72) * s * 0.16;

    // 1. Cọc giàn tre (bamboo stake) hơi nghiêng chắc chắn
    final stakeTop = Offset(a.dx - s * 0.16 + vineSway * 0.18, a.dy - s * 1.72);
    canvas.drawLine(
      Offset(a.dx - s * 0.12, a.dy),
      stakeTop,
      Paint()
        ..color = const Color(0xFF9C7245)
        ..strokeWidth = (s * 0.13).clamp(1.3, 2.8)
        ..strokeCap = StrokeCap.round,
    );
    // Thanh ngang nhỏ buộc giàn
    canvas.drawLine(
      Offset(a.dx - s * 0.42 + vineSway * 0.15, a.dy - s * 1.15),
      Offset(a.dx + s * 0.34 + vineSway * 0.15, a.dy - s * 1.15),
      Paint()
        ..color = const Color(0xFFB38857)
        ..strokeWidth = (s * 0.09).clamp(1.0, 2.0)
        ..strokeCap = StrokeCap.round,
    );

    // 2. Thân leo & tán lá kép nhiều tầng
    final crown = Offset(a.dx + vineSway, a.dy - s * 1.38);
    canvas.drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(a.dx + s * 0.16 + vineSway * 0.5, a.dy - s * 0.72, crown.dx, crown.dy),
      Paint()
        ..color = const Color(0xFF2B7A3E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (s * 0.13).clamp(1.3, 2.6),
    );

    const canopyNodes = [
      (-0.34, -0.58, 0.44),
      (0.32, -0.68, 0.44),
      (-0.28, -1.04, 0.46),
      (0.30, -1.12, 0.44),
      (0.0, -1.36, 0.48),
    ];
    for (var i = 0; i < canopyNodes.length; i++) {
      final (dx, dy, rad) = canopyNodes[i];
      final lSway = ctx.leafSway(i + 1, flex: 0.75) * s * 0.14;
      final c = Offset(a.dx + dx * s + lSway, a.dy + dy * s);
      canvas.drawCircle(
        c,
        s * rad,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.35, -0.4),
            colors: [Color(0xFF53B864), Color(0xFF2A8344), Color(0xFF19532B)],
          ).createShader(Rect.fromCircle(center: c, radius: s * rad)),
      );
    }

    // 3. Chùm quả cà chua 3D đỏ bóng treo đung đưa theo vật lý con lắc
    if (ctx.showMatureFruit) {
      final trussCoords = [
        (Offset(a.dx - s * 0.24 + vineSway * 0.65, a.dy - s * 0.78), 0.24, 0),
        (Offset(a.dx + s * 0.28 + vineSway * 0.75, a.dy - s * 0.94), 0.22, 1),
        (Offset(a.dx + s * 0.04 + vineSway * 0.85, a.dy - s * 1.18), 0.20, 2),
      ];
      for (final (pivot, rFrac, idx) in trussCoords) {
        final angle = ctx.fruitPendulumAngle(idx, weight: 1.05);
        final stemLen = s * 0.18;
        final fc = Offset(
          pivot.dx + math.sin(angle) * stemLen,
          pivot.dy + math.cos(angle) * stemLen,
        );
        final r = s * (ctx.isFruiting ? rFrac : rFrac * 0.72);
        // Cuống quả
        canvas.drawLine(
          pivot,
          fc,
          Paint()
            ..color = const Color(0xFF2D6A35)
            ..strokeWidth = 1.1,
        );
        // Quả cà chua bóng đỏ 3D
        final colors = ctx.isFruiting
            ? const [Color(0xFFFF7A6B), Color(0xFFE53935), Color(0xFF991B1B)]
            : const [Color(0xFFFDBA74), Color(0xFFEA580C), Color(0xFF9A3412)];
        canvas.drawCircle(
          fc,
          r,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.35, -0.35),
              colors: colors,
            ).createShader(Rect.fromCircle(center: fc, radius: r)),
        );
        // Đài sao xanh trên đỉnh quả
        canvas.drawCircle(
          Offset(fc.dx, fc.dy - r * 0.85),
          r * 0.28,
          Paint()..color = const Color(0xFF228B22),
        );
        // Điểm sáng specular bóng loáng
        canvas.drawCircle(
          Offset(fc.dx - r * 0.30, fc.dy - r * 0.30),
          r * 0.28,
          Paint()..color = Colors.white.withValues(alpha: 0.78),
        );
      }
    }

    // Hoa sao vàng nhỏ (ra hoa)
    if (ctx.isFlowering) {
      final fPos = Offset(a.dx - s * 0.26 + vineSway, a.dy - s * 1.24);
      canvas.drawCircle(fPos, s * 0.11, Paint()..color = const Color(0xFFFDE047));
    }
  }

  /// 10. Dâu tây (strawberry) — Bụi lá 3 thùy lan thấp, ngó dâu cong, hoa trắng & dâu đỏ tim chấm hạt vàng.
  static void _drawStrawberry(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;

    // Ngó dâu tây (runners) vươn mềm ra 2 bên
    final rSway = ctx.leafSway(0, flex: 0.8) * s * 0.12;
    canvas.drawPath(
      Path()
        ..moveTo(a.dx, a.dy - s * 0.14)
        ..quadraticBezierTo(a.dx + s * 0.45, a.dy - s * 0.32, a.dx + s * 0.84 + rSway, a.dy - s * 0.05),
      Paint()
        ..color = const Color(0xFF4CA652)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Tán lá 3 thùy dày xanh đậm
    const leafPts = [
      (-0.62, -0.32),
      (-0.30, -0.58),
      (0.0, -0.66),
      (0.34, -0.56),
      (0.62, -0.32),
    ];
    for (var i = 0; i < leafPts.length; i++) {
      final (dx, dy) = leafPts[i];
      final sway = ctx.leafSway(i + 1, flex: 0.78) * s * 0.14;
      _drawShadedLeaf(
        canvas: canvas,
        base: Offset(a.dx, a.dy - s * 0.14),
        tip: Offset(a.dx + dx * s + sway, a.dy + dy * s),
        width: s * 0.40,
        lightColor: const Color(0xFF52C165),
        darkColor: const Color(0xFF1C6F38),
        veinColor: const Color(0xFFA7F3D0),
      );
    }

    // Hoa dâu trắng nhụy vàng
    if (ctx.showBlossoms) {
      final fp = Offset(a.dx - s * 0.22 + rSway, a.dy - s * 0.64);
      canvas.drawCircle(fp, s * 0.14, Paint()..color = Colors.white);
      canvas.drawCircle(fp, s * 0.06, Paint()..color = const Color(0xFFFACC15));
    }

    // Quả dâu tây đỏ ruby hình tim treo lắc lư + hạt vàng + đài lá xanh
    if (ctx.showMatureFruit) {
      final berries = [
        (Offset(a.dx - s * 0.36, a.dy - s * 0.28), 0),
        (Offset(a.dx + s * 0.34, a.dy - s * 0.26), 1),
        (Offset(a.dx + s * 0.06, a.dy - s * 0.36), 2),
      ];
      for (final (pivot, idx) in berries) {
        final angle = ctx.fruitPendulumAngle(idx, weight: 0.72);
        canvas.save();
        canvas.translate(pivot.dx, pivot.dy);
        canvas.rotate(angle);
        final bw = s * 0.30;
        final bh = s * 0.36;
        final berryPath = Path()
          ..moveTo(0, 0)
          ..cubicTo(bw * 0.75, 0, bw * 0.68, bh * 0.65, 0, bh)
          ..cubicTo(-bw * 0.68, bh * 0.65, -bw * 0.75, 0, 0, 0)
          ..close();
        canvas.drawPath(
          berryPath,
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(-0.3, -0.3),
              colors: [Color(0xFFFF6482), Color(0xFFE11D48), Color(0xFF9F1239)],
            ).createShader(Rect.fromLTWH(-bw * 0.7, 0, bw * 1.4, bh)),
        );
        // Đài lá xanh đỉnh dâu
        canvas.drawOval(
          Rect.fromCenter(center: Offset(0, bh * 0.05), width: bw * 0.85, height: bh * 0.26),
          Paint()..color = const Color(0xFF228B22),
        );
        // Chấm hạt vàng & điểm sáng
        final seedPaint = Paint()..color = const Color(0xFFFDE68A);
        canvas.drawCircle(Offset(-bw * 0.18, bh * 0.42), (s * 0.032).clamp(0.6, 1.2), seedPaint);
        canvas.drawCircle(Offset(bw * 0.16, bh * 0.50), (s * 0.032).clamp(0.6, 1.2), seedPaint);
        canvas.drawCircle(Offset(0, bh * 0.70), (s * 0.032).clamp(0.6, 1.2), seedPaint);
        canvas.restore();
      }
    }
  }

  /// 11. Dưa chuột (cucumber) — Giàn lưới chữ A, lá bản tim lớn, tua cuốn, hoa vàng & quả dưa xanh dài lắc lư.
  static void _drawCucumber(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;
    final sway = ctx.leafSway(0, flex: 0.62) * s * 0.14;

    // Giàn lưới tre thẳng đứng
    _drawVerticalTrellis(canvas, a, s, sway * 0.2);

    // Tán lá dưa to hình tim 3-4 cụm
    const leaves = [
      (-0.42, -0.68),
      (0.40, -0.78),
      (-0.32, -1.24),
      (0.36, -1.32),
      (0.0, -1.52),
    ];
    for (var i = 0; i < leaves.length; i++) {
      final (dx, dy) = leaves[i];
      final lSway = ctx.leafSway(i + 1, flex: 0.75) * s * 0.14;
      final c = Offset(a.dx + dx * s + lSway, a.dy + dy * s);
      _drawPalmateLeafCluster(
        canvas: canvas,
        center: c,
        radius: s * 0.36,
        lightColor: const Color(0xFF66CC59),
        darkColor: const Color(0xFF257636),
      );
    }

    // Hoa vàng dưa chuột
    if (ctx.showBlossoms) {
      canvas.drawCircle(
        Offset(a.dx - s * 0.28 + sway, a.dy - s * 1.15),
        s * 0.11,
        Paint()..color = const Color(0xFFFACC15),
      );
    }

    // Quả dưa chuột xanh đậm thuôn dài treo đung đưa
    if (ctx.showMatureFruit) {
      final fruits = [
        (Offset(a.dx - s * 0.18 + sway * 0.5, a.dy - s * 0.92), 0),
        (Offset(a.dx + s * 0.24 + sway * 0.6, a.dy - s * 1.08), 1),
      ];
      for (final (pivot, idx) in fruits) {
        final angle = ctx.fruitPendulumAngle(idx, weight: 1.15);
        canvas.save();
        canvas.translate(pivot.dx, pivot.dy);
        canvas.rotate(angle);
        final rrect = RRect.fromRectAndRadius(
          Rect.fromLTWH(-s * 0.11, 0, s * 0.22, s * 0.62),
          Radius.circular(s * 0.11),
        );
        canvas.drawRRect(
          rrect,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xFF4ADE80), Color(0xFF15803D), Color(0xFF0E4D25)],
            ).createShader(rrect.outerRect),
        );
        // Vệt sáng dọc thân dưa
        canvas.drawLine(
          Offset(-s * 0.04, s * 0.10),
          Offset(-s * 0.04, s * 0.48),
          Paint()
            ..color = const Color(0xFFBBF7D0).withValues(alpha: 0.72)
            ..strokeWidth = (s * 0.04).clamp(0.7, 1.5)
            ..strokeCap = StrokeCap.round,
        );
        canvas.restore();
      }
    }
  }

  /// 12. Dưa lưới (melon) — Giàn vòm chắc chắn, lá rộng & quả dưa lưới tròn vân mạng treo đung đưa nặng tay.
  static void _drawMelon(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;
    final sway = ctx.leafSway(0, flex: 0.55) * s * 0.12;

    // Khung giàn vòm dưa lưới
    final archPaint = Paint()
      ..color = const Color(0xFF9E7B52)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.12).clamp(1.3, 2.5)
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(a.dx - s * 0.50, a.dy)
        ..lineTo(a.dx - s * 0.50 + sway * 0.15, a.dy - s * 1.12)
        ..quadraticBezierTo(a.dx + sway * 0.15, a.dy - s * 1.62, a.dx + s * 0.50 + sway * 0.15, a.dy - s * 1.12)
        ..lineTo(a.dx + s * 0.50, a.dy),
      archPaint,
    );

    // Tán lá dưa leo rộng phủ vòm
    const pads = [(-0.42, -0.96), (0.42, -1.02), (-0.18, -1.36), (0.20, -1.36)];
    for (var i = 0; i < pads.length; i++) {
      final (dx, dy) = pads[i];
      final lSway = ctx.leafSway(i + 1, flex: 0.7) * s * 0.13;
      _drawPalmateLeafCluster(
        canvas: canvas,
        center: Offset(a.dx + dx * s + lSway, a.dy + dy * s),
        radius: s * 0.36,
        lightColor: const Color(0xFF7CD15B),
        darkColor: const Color(0xFF337A34),
      );
    }

    // Quả dưa lưới tròn nặng có vân lưới đan chéo treo dây
    if (ctx.showMatureFruit) {
      final pivot = Offset(a.dx + sway * 0.45, a.dy - s * 1.24);
      final angle = ctx.fruitPendulumAngle(0, weight: 1.65);
      final ropeLen = s * 0.32;
      final mc = Offset(
        pivot.dx + math.sin(angle) * ropeLen,
        pivot.dy + math.cos(angle) * ropeLen + s * 0.16,
      );
      canvas.drawLine(
        pivot,
        Offset(mc.dx, mc.dy - s * 0.24),
        Paint()
          ..color = const Color(0xFFD6C59C)
          ..strokeWidth = 1.2,
      );
      final mr = s * (ctx.isFruiting ? 0.34 : 0.24);
      canvas.drawCircle(
        mc,
        mr,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.32, -0.35),
            colors: [Color(0xFFE6F0C4), Color(0xFFB5C98E), Color(0xFF768C58)],
          ).createShader(Rect.fromCircle(center: mc, radius: mr)),
      );
      // Vân lưới đặc trưng của dưa lưới
      final netPaint = Paint()
        ..color = const Color(0xFFF6F2D9).withValues(alpha: 0.78)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8;
      canvas.drawArc(
        Rect.fromCircle(center: mc, radius: mr * 0.85),
        -0.8,
        1.9,
        false,
        netPaint,
      );
      canvas.drawArc(
        Rect.fromCircle(center: mc, radius: mr * 0.62),
        1.5,
        2.1,
        false,
        netPaint,
      );
      canvas.drawLine(
        Offset(mc.dx - mr * 0.55, mc.dy - mr * 0.2),
        Offset(mc.dx + mr * 0.55, mc.dy + mr * 0.2),
        netPaint,
      );
    }
  }

  /// 13. Ớt chuông (bell_pepper) — Bụi cành chữ Y lá bóng + quả ớt chuông vuông 3 múi đỏ/vàng bóng rực.
  static void _drawBellPepper(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;
    final sway = ctx.leafSway(0, flex: 0.78) * s * 0.16;

    // Thân gỗ xanh chẻ nhánh Y
    final fork = Offset(a.dx + sway * 0.35, a.dy - s * 0.52);
    final leftBr = Offset(a.dx - s * 0.34 + sway * 0.75, a.dy - s * 1.04);
    final rightBr = Offset(a.dx + s * 0.34 + sway * 0.75, a.dy - s * 1.00);
    final stemPaint = Paint()
      ..color = const Color(0xFF28733B)
      ..strokeWidth = (s * 0.15).clamp(1.5, 2.9)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(a, fork, stemPaint);
    canvas.drawLine(fork, leftBr, stemPaint);
    canvas.drawLine(fork, rightBr, stemPaint);

    // Tán lá giọt nước xanh bóng
    const crownNodes = [
      (-0.46, -0.96),
      (0.46, -0.94),
      (-0.18, -1.26),
      (0.20, -1.24),
      (0.0, -1.04),
    ];
    for (var i = 0; i < crownNodes.length; i++) {
      final (dx, dy) = crownNodes[i];
      final lSway = ctx.leafSway(i + 1, flex: 0.85) * s * 0.14;
      _drawShadedLeaf(
        canvas: canvas,
        base: fork,
        tip: Offset(a.dx + dx * s + lSway, a.dy + dy * s),
        width: s * 0.42,
        lightColor: const Color(0xFF4CC667),
        darkColor: const Color(0xFF196734),
      );
    }

    // Quả ớt chuông 3D vuông bầu màu vàng & đỏ treo dưới tán
    if (ctx.showMatureFruit) {
      final peppers = [
        (Offset(leftBr.dx + s * 0.06, leftBr.dy + s * 0.18), true, 0),
        (Offset(rightBr.dx - s * 0.06, rightBr.dy + s * 0.16), false, 1),
      ];
      for (final (pivot, isGold, idx) in peppers) {
        final angle = ctx.fruitPendulumAngle(idx, weight: 1.15);
        canvas.save();
        canvas.translate(pivot.dx, pivot.dy);
        canvas.rotate(angle);
        final pw = s * 0.36;
        final ph = s * 0.40;
        final colors = isGold
            ? const [Color(0xFFFDE047), Color(0xFFEAB308), Color(0xFFA16207)]
            : const [Color(0xFFF87171), Color(0xFFDC2626), Color(0xFF991B1B)];
        final lobePaint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ).createShader(Rect.fromLTWH(-pw * 0.55, 0, pw * 1.1, ph));
        // 3 múi ớt chuông đặc trưng
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(-pw * 0.52, 0, pw * 0.52, ph * 0.94), Radius.circular(pw * 0.25)),
          lobePaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, pw * 0.52, ph * 0.94), Radius.circular(pw * 0.25)),
          lobePaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(-pw * 0.28, ph * 0.04, pw * 0.56, ph), Radius.circular(pw * 0.26)),
          lobePaint,
        );
        // Vệt bóng gương đặc trưng vỏ ớt chuông
        canvas.drawLine(
          Offset(-pw * 0.16, ph * 0.22),
          Offset(-pw * 0.16, ph * 0.68),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.75)
            ..strokeWidth = (s * 0.055).clamp(1.0, 2.0)
            ..strokeCap = StrokeCap.round,
        );
        canvas.restore();
      }
    }
  }

  /// 14. Ớt chỉ thiên (chili) — Bụi lá nhỏ thanh mảnh với nhiều trái ớt đỏ rực chỉ ngược lên trời!
  static void _drawChili(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;
    final sway = ctx.leafSway(0, flex: 0.95) * s * 0.18;

    // Thân & nhánh mảnh
    final trunkTop = Offset(a.dx + sway * 0.45, a.dy - s * 0.65);
    canvas.drawLine(
      a,
      trunkTop,
      Paint()
        ..color = const Color(0xFF286C38)
        ..strokeWidth = (s * 0.13).clamp(1.3, 2.5)
        ..strokeCap = StrokeCap.round,
    );

    // Tán lá ớt thuôn nhọn nhiều lớp
    const leaves = [
      (-0.52, -0.78),
      (0.52, -0.76),
      (-0.34, -1.14),
      (0.36, -1.12),
      (0.0, -1.26),
    ];
    for (var i = 0; i < leaves.length; i++) {
      final (dx, dy) = leaves[i];
      final lSway = ctx.leafSway(i + 1, flex: 0.95) * s * 0.16;
      _drawShadedLeaf(
        canvas: canvas,
        base: trunkTop,
        tip: Offset(a.dx + dx * s + lSway, a.dy + dy * s),
        width: s * 0.30,
        lightColor: const Color(0xFF47B85E),
        darkColor: const Color(0xFF1A6432),
      );
    }

    // Trái ớt chỉ thiên đỏ rực chĩa thẳng/xiên lên trời, rung lanh lợi theo gió!
    if (ctx.showMatureFruit) {
      const pods = [
        (-0.30, -0.92, -0.35),
        (0.28, -0.94, 0.32),
        (-0.04, -1.14, -0.08),
        (0.42, -0.74, 0.52),
      ];
      for (var i = 0; i < pods.length; i++) {
        final (dx, dy, baseTilt) = pods[i];
        final quiver = ctx.fruitPendulumAngle(i, weight: 0.55);
        final basePos = Offset(a.dx + dx * s + sway * 0.75, a.dy + dy * s);
        canvas.save();
        canvas.translate(basePos.dx, basePos.dy);
        canvas.rotate(baseTilt + quiver * 0.85);
        final podPath = Path()
          ..moveTo(-s * 0.065, 0)
          ..quadraticBezierTo(-s * 0.05, -s * 0.24, 0, -s * 0.40)
          ..quadraticBezierTo(s * 0.06, -s * 0.22, s * 0.065, 0)
          ..close();
        canvas.drawPath(
          podPath,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [Color(0xFFB91C1C), Color(0xFFEF4444), Color(0xFFFF8A65)],
            ).createShader(Rect.fromLTWH(-s * 0.08, -s * 0.42, s * 0.16, s * 0.42)),
        );
        canvas.restore();
      }
    }
  }

  /// 15. Cà tím (eggplant) — Thân đứng lá lớn mượt + hoa tím sao + quả cà tím bầu dài bóng loáng treo nặng.
  static void _drawEggplant(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;
    final sway = ctx.leafSway(0, flex: 0.76) * s * 0.16;

    final crown = Offset(a.dx + sway * 0.65, a.dy - s * 1.12);
    canvas.drawLine(
      a,
      crown,
      Paint()
        ..color = const Color(0xFF3E5A45)
        ..strokeWidth = (s * 0.17).clamp(1.6, 3.2)
        ..strokeCap = StrokeCap.round,
    );

    // Tán lá lớn mượt hơi ánh xám xanh
    const leafPos = [(-0.56, -0.78), (0.56, -0.82), (-0.28, -1.24), (0.30, -1.26)];
    for (var i = 0; i < leafPos.length; i++) {
      final (dx, dy) = leafPos[i];
      final lSway = ctx.leafSway(i + 1, flex: 0.82) * s * 0.14;
      _drawShadedLeaf(
        canvas: canvas,
        base: Offset(a.dx + sway * 0.4, a.dy - s * 0.62),
        tip: Offset(a.dx + dx * s + lSway, a.dy + dy * s),
        width: s * 0.48,
        lightColor: const Color(0xFF66A670),
        darkColor: const Color(0xFF285937),
      );
    }

    // Hoa tím cà tím
    if (ctx.showBlossoms) {
      final fp = Offset(a.dx + s * 0.12 + sway, a.dy - s * 1.24);
      canvas.drawCircle(fp, s * 0.13, Paint()..color = const Color(0xFFC084FC));
      canvas.drawCircle(fp, s * 0.05, Paint()..color = const Color(0xFFFACC15));
    }

    // Quả cà tím bóng rực treo đung đưa nặng tay
    if (ctx.showMatureFruit) {
      final fruits = [
        (Offset(a.dx - s * 0.24 + sway * 0.55, a.dy - s * 0.74), 0),
        (Offset(a.dx + s * 0.26 + sway * 0.62, a.dy - s * 0.80), 1),
      ];
      for (final (pivot, idx) in fruits) {
        final angle = ctx.fruitPendulumAngle(idx, weight: 1.45);
        canvas.save();
        canvas.translate(pivot.dx, pivot.dy);
        canvas.rotate(angle);
        final ew = s * 0.28;
        final eh = s * 0.54;
        final path = Path()
          ..moveTo(0, 0)
          ..cubicTo(ew * 0.42, eh * 0.16, ew * 0.88, eh * 0.72, 0, eh)
          ..cubicTo(-ew * 0.88, eh * 0.72, -ew * 0.42, eh * 0.16, 0, 0)
          ..close();
        canvas.drawPath(
          path,
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(-0.35, -0.1),
              radius: 0.95,
              colors: [Color(0xFFA855F7), Color(0xFF581C87), Color(0xFF2E1065)],
            ).createShader(Rect.fromLTWH(-ew, 0, ew * 2, eh)),
        );
        // Đài xanh đội mũ đỉnh quả
        canvas.drawOval(
          Rect.fromCenter(center: Offset(0, eh * 0.08), width: ew * 0.76, height: eh * 0.22),
          Paint()..color = const Color(0xFF3E8E41),
        );
        // Điểm bóng thủy tinh đặc trưng vỏ cà tím
        canvas.drawLine(
          Offset(-ew * 0.22, eh * 0.34),
          Offset(-ew * 0.28, eh * 0.68),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.68)
            ..strokeWidth = (s * 0.055).clamp(0.9, 1.9)
            ..strokeCap = StrokeCap.round,
        );
        canvas.restore();
      }
    }
  }

  /// 16. Đậu bắp (okra) — Thân đứng cao, lá xẻ thùy nhiệt đới, hoa kem mắt đỏ & trái đậu bắp xanh chĩa lên.
  static void _drawOkra(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;
    final sway = ctx.leafSway(0, flex: 0.88) * s * 0.18;
    final top = Offset(a.dx + sway, a.dy - s * 1.48);

    // Thân đứng khỏe
    canvas.drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(a.dx + sway * 0.35, a.dy - s * 0.75, top.dx, top.dy),
      Paint()
        ..color = const Color(0xFF3F8B41)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (s * 0.16).clamp(1.6, 3.0)
        ..strokeCap = StrokeCap.round,
    );

    // Lá xẻ thùy bàn tay
    const nodes = [(-0.46, -0.78), (0.46, -0.92), (-0.34, -1.24), (0.34, -1.32)];
    for (var i = 0; i < nodes.length; i++) {
      final (dx, dy) = nodes[i];
      final lSway = ctx.leafSway(i + 1, flex: 0.9) * s * 0.16;
      _drawPalmateLeafCluster(
        canvas: canvas,
        center: Offset(a.dx + dx * s + lSway, a.dy + dy * s),
        radius: s * 0.34,
        lightColor: const Color(0xFF64C858),
        darkColor: const Color(0xFF287532),
      );
    }

    // Hoa đậu bắp vàng kem mắt đỏ tía đặc trưng
    if (ctx.showBlossoms) {
      final fp = Offset(top.dx - s * 0.08, top.dy - s * 0.08);
      canvas.drawCircle(fp, s * 0.18, Paint()..color = const Color(0xFFFEF08A));
      canvas.drawCircle(fp, s * 0.075, Paint()..color = const Color(0xFF881337));
    }

    // Trái đậu bắp xanh tươi chĩa xiên lên trời ở nách lá
    if (ctx.showMatureFruit) {
      const pods = [(-0.14, -0.84, -0.45), (0.14, -1.04, 0.42), (-0.12, -1.24, -0.35)];
      for (var i = 0; i < pods.length; i++) {
        final (dx, dy, tilt) = pods[i];
        final bob = ctx.fruitPendulumAngle(i, weight: 0.75) * 0.55;
        final base = Offset(a.dx + dx * s + sway * (0.55 + i * 0.15), a.dy + dy * s);
        canvas.save();
        canvas.translate(base.dx, base.dy);
        canvas.rotate(tilt + bob);
        final pod = Path()
          ..moveTo(-s * 0.08, 0)
          ..lineTo(-s * 0.055, -s * 0.34)
          ..lineTo(0, -s * 0.48)
          ..lineTo(s * 0.055, -s * 0.34)
          ..lineTo(s * 0.08, 0)
          ..close();
        canvas.drawPath(
          pod,
          Paint()
            ..shader = const LinearGradient(
              colors: [Color(0xFF86EFAC), Color(0xFF22C55E), Color(0xFF15803D)],
            ).createShader(Rect.fromLTWH(-s * 0.09, -s * 0.5, s * 0.18, s * 0.5)),
        );
        canvas.restore();
      }
    }
  }

  /// 17. Khổ qua / Mướp đắng (bitter_melon) — Giàn leo lưới, lá xẻ sâu & quả khổ qua sần gai ngọc treo lắc.
  static void _drawBitterMelon(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;
    final sway = ctx.leafSway(0, flex: 0.65) * s * 0.14;

    // Giàn leo lưới tre
    _drawVerticalTrellis(canvas, a, s, sway * 0.2);

    // Tán lá xẻ thùy sâu xanh ngọc
    const leaves = [(-0.38, -0.86), (0.38, -0.94), (-0.28, -1.36), (0.28, -1.38), (0.0, -1.52)];
    for (var i = 0; i < leaves.length; i++) {
      final (dx, dy) = leaves[i];
      final lSway = ctx.leafSway(i + 1, flex: 0.78) * s * 0.14;
      _drawPalmateLeafCluster(
        canvas: canvas,
        center: Offset(a.dx + dx * s + lSway, a.dy + dy * s),
        radius: s * 0.34,
        lightColor: const Color(0xFF56C97A),
        darkColor: const Color(0xFF1A6D4E),
      );
    }

    // Quả khổ qua hình thoi sần nổi gân gai màu xanh lục ngọc treo lắc
    if (ctx.showMatureFruit) {
      final melons = [
        (Offset(a.dx - s * 0.20 + sway * 0.5, a.dy - s * 1.02), 0),
        (Offset(a.dx + s * 0.22 + sway * 0.55, a.dy - s * 1.12), 1),
      ];
      for (final (pivot, idx) in melons) {
        final angle = ctx.fruitPendulumAngle(idx, weight: 1.18);
        canvas.save();
        canvas.translate(pivot.dx, pivot.dy);
        canvas.rotate(angle);
        final w = s * 0.26;
        final h = s * 0.58;
        final spindle = Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(w * 0.72, h * 0.45, 0, h)
          ..quadraticBezierTo(-w * 0.72, h * 0.45, 0, 0)
          ..close();
        canvas.drawPath(
          spindle,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xFF86EFAC), Color(0xFF289F69), Color(0xFF135E3E)],
            ).createShader(Rect.fromLTWH(-w, 0, w * 2, h)),
        );
        // Gai sần nổi đặc trưng trên vỏ khổ qua
        final bumpPaint = Paint()..color = const Color(0xFFBBF7D0).withValues(alpha: 0.82);
        for (var b = 0; b < 4; b++) {
          final by = h * (0.22 + b * 0.18);
          canvas.drawCircle(Offset(-w * 0.22, by), (s * 0.042).clamp(0.8, 1.6), bumpPaint);
          canvas.drawCircle(Offset(w * 0.18, by + h * 0.06), (s * 0.038).clamp(0.7, 1.5), bumpPaint);
        }
        canvas.restore();
      }
    }
  }

  // ===========================================================================
  // GROUP C: ROOTS, BULBS & SPICES (5 species)
  // ===========================================================================

  /// 18. Hành lá (green_onion) — Bó ống hành xanh rỗng dựng cao có cổ gốc trắng sắc nét, uốn ngọn mềm trong gió.
  static void _drawGreenOnion(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;
    const shoots = [
      (-0.26, 1.24, -0.34),
      (-0.12, 1.50, -0.14),
      (0.0, 1.62, 0.04),
      (0.13, 1.44, 0.18),
      (0.26, 1.18, 0.36),
    ];

    for (var i = 0; i < shoots.length; i++) {
      final (bx, hMul, spread) = shoots[i];
      final sway = ctx.leafSway(i, flex: 1.38) * s * 0.28;
      final base = Offset(a.dx + bx * s, a.dy);
      final collar = Offset(a.dx + bx * s + sway * 0.12, a.dy - s * 0.32);
      final tip = Offset(
        a.dx + (bx + spread) * s + sway,
        a.dy - s * hMul,
      );

      // Ống hành xanh rỗng uốn mềm
      final shootPath = Path()
        ..moveTo(collar.dx, collar.dy)
        ..quadraticBezierTo(
          (collar.dx + tip.dx) * 0.5 + sway * 0.22,
          (collar.dy + tip.dy) * 0.5,
          tip.dx,
          tip.dy,
        );
      canvas.drawPath(
        shootPath,
        Paint()
          ..color = i.isEven ? const Color(0xFF2FA850) : const Color(0xFF4ADE72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (s * 0.13).clamp(1.3, 2.7)
          ..strokeCap = StrokeCap.round,
      );

      // Gốc hành trắng sáng nhô từ đất
      canvas.drawLine(
        base,
        collar,
        Paint()
          ..color = const Color(0xFFF6FBF7)
          ..strokeWidth = (s * 0.15).clamp(1.5, 3.0)
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  /// 19. Khoai tây (potato) — Mô đất vun + củ khoai vàng nâu lấp ló ở vai mô + bụi tán lá kép & hoa trắng tím.
  static void _drawPotato(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;

    // Mô đất nhỏ vun gốc khoai
    canvas.drawOval(
      Rect.fromCenter(center: Offset(a.dx, a.dy - s * 0.06), width: s * 1.18, height: s * 0.42),
      Paint()..color = const Color(0xFF5D3F27),
    );

    // 2 củ khoai tây vàng nâu lấp ló ở vai mô đất
    if (ctx.showMatureFruit || ctx.stageCode == 'vegetative') {
      const tubers = [(-0.28, -0.05, 0.36, 0.24), (0.24, 0.0, 0.32, 0.22)];
      for (final (dx, dy, tw, th) in tubers) {
        final rect = Rect.fromCenter(
          center: Offset(a.dx + dx * s, a.dy + dy * s),
          width: s * tw,
          height: s * th,
        );
        canvas.drawOval(
          rect,
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(-0.3, -0.35),
              colors: [Color(0xFFE7C284), Color(0xFFC28E4E), Color(0xFF8C5E2A)],
            ).createShader(rect),
        );
      }
    }

    // Thân và tán lá kép khoai tây xanh đậm
    final sway = ctx.leafSway(0, flex: 0.85) * s * 0.16;
    const domes = [(-0.36, -0.58), (0.36, -0.58), (-0.16, -0.90), (0.20, -0.88), (0.0, -0.68)];
    for (var i = 0; i < domes.length; i++) {
      final (dx, dy) = domes[i];
      final lSway = ctx.leafSway(i + 1, flex: 0.82) * s * 0.15;
      final c = Offset(a.dx + dx * s + lSway, a.dy + dy * s);
      canvas.drawCircle(
        c,
        s * 0.34,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.3, -0.4),
            colors: [Color(0xFF63C365), Color(0xFF2D833F), Color(0xFF1A5428)],
          ).createShader(Rect.fromCircle(center: c, radius: s * 0.34)),
      );
    }

    if (ctx.showBlossoms) {
      final fp = Offset(a.dx + sway, a.dy - s * 1.06);
      canvas.drawCircle(fp, s * 0.11, Paint()..color = const Color(0xFFF3E8FF));
      canvas.drawCircle(fp, s * 0.045, Paint()..color = const Color(0xFFFACC15));
    }
  }

  /// 20. Cà rốt (carrot) — Vai củ cà rốt cam rực nhô khỏi đất + tán lá lông chim mảnh phất phơ mềm mại.
  static void _drawCarrot(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;

    // 1. Tán lá cà rốt mảnh kiểu lông chim (feathery fronds) uốn bay mềm mại
    const fronds = [-0.62, -0.28, 0.02, 0.32, 0.64];
    for (var i = 0; i < fronds.length; i++) {
      final sway = ctx.leafSway(i, flex: 1.32) * s * 0.24;
      final len = s * (0.94 + (i % 2) * 0.22);
      final base = Offset(a.dx, a.dy - s * 0.22);
      final mid = Offset(a.dx + fronds[i] * len * 0.55 + sway * 0.5, a.dy - len * 0.72);
      final tip = Offset(a.dx + fronds[i] * len + sway, a.dy - len * 1.05);

      canvas.drawPath(
        Path()
          ..moveTo(base.dx, base.dy)
          ..quadraticBezierTo(mid.dx, mid.dy, tip.dx, tip.dy),
        Paint()
          ..color = const Color(0xFF44AD48)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (s * 0.10).clamp(1.0, 2.0)
          ..strokeCap = StrokeCap.round,
      );
      // Các nhánh lông chim nhỏ 2 bên sống lá
      final fernPaint = Paint()
        ..color = const Color(0xFF7BE05A)
        ..strokeWidth = (s * 0.08).clamp(0.9, 1.7)
        ..strokeCap = StrokeCap.round;
      for (var t = 0.42; t <= 0.92; t += 0.24) {
        final p = Offset.lerp(base, tip, t)!;
        canvas.drawLine(p, Offset(p.dx - s * 0.15, p.dy - s * 0.10), fernPaint);
        canvas.drawLine(p, Offset(p.dx + s * 0.15, p.dy - s * 0.10), fernPaint);
      }
    }

    // 2. Vai củ cà rốt cam tươi nhô rõ lên khỏi luống đất đen
    final rootPath = Path()
      ..moveTo(a.dx - s * 0.26, a.dy - s * 0.26)
      ..quadraticBezierTo(a.dx, a.dy - s * 0.34, a.dx + s * 0.26, a.dy - s * 0.26)
      ..lineTo(a.dx + s * 0.16, a.dy + s * 0.08)
      ..quadraticBezierTo(a.dx, a.dy + s * 0.16, a.dx - s * 0.16, a.dy + s * 0.08)
      ..close();
    canvas.drawPath(
      rootPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFFFB923C), Color(0xFFEA580C), Color(0xFF9A3412)],
        ).createShader(rootPath.getBounds()),
    );
    // Vằn ngang nhỏ trên vai củ cà rốt
    canvas.drawLine(
      Offset(a.dx - s * 0.14, a.dy - s * 0.12),
      Offset(a.dx + s * 0.12, a.dy - s * 0.12),
      Paint()
        ..color = const Color(0xFF7C2D12).withValues(alpha: 0.45)
        ..strokeWidth = 0.9,
    );
  }

  /// 21. Củ cải trắng (radish) — Vai củ cải trắng tuyết tròn mập có cổ xanh ngọc nhô cao khỏi đất + chùm lá xòe rộng.
  static void _drawRadish(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;

    // 1. Chùm lá cải rộng xanh sáng mọc từ đỉnh củ
    const dirs = [(-0.72, -0.78), (-0.30, -1.04), (0.04, -1.08), (0.36, -1.02), (0.74, -0.76)];
    for (var i = 0; i < dirs.length; i++) {
      final (dx, dy) = dirs[i];
      final sway = ctx.leafSway(i, flex: 1.0) * s * 0.18;
      _drawShadedLeaf(
        canvas: canvas,
        base: Offset(a.dx, a.dy - s * 0.36),
        tip: Offset(a.dx + dx * s + sway, a.dy + dy * s),
        width: s * 0.36,
        lightColor: const Color(0xFF7BE063),
        darkColor: const Color(0xFF2D8538),
        veinColor: const Color(0xFFDCFCE7),
      );
    }

    // 2. Vai củ cải trắng mập nổi bật rõ rệt trên nền đất tối
    final rootRect = Rect.fromCenter(
      center: Offset(a.dx, a.dy - s * 0.14),
      width: s * 0.56,
      height: s * 0.52,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rootRect, Radius.circular(s * 0.24)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFD9F7D4), Color(0xFFFFFFFF), Color(0xFFCBD5E1)],
          stops: [0.0, 0.38, 1.0],
        ).createShader(rootRect),
    );
    _drawSpecularArc(canvas, Offset(a.dx - s * 0.10, a.dy - s * 0.22), s * 0.16);
  }

  /// 22. Gừng (ginger) — Thân giả dạng sậy vươn cao với lá mác mảnh xếp xen kẽ + củ gừng vàng đất chia đốt nhô lên.
  static void _drawGinger(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;

    // 1. Hai thân giả dạng trúc/sậy mọc từ củ gừng
    const reeds = [(-0.18, 1.38, -0.14), (0.16, 1.54, 0.16)];
    for (var r = 0; r < reeds.length; r++) {
      final (bx, hMul, tilt) = reeds[r];
      final sway = ctx.leafSway(r, flex: 1.15) * s * 0.24;
      final base = Offset(a.dx + bx * s, a.dy - s * 0.16);
      final top = Offset(a.dx + (bx + tilt) * s + sway, a.dy - s * hMul);
      canvas.drawPath(
        Path()
          ..moveTo(base.dx, base.dy)
          ..quadraticBezierTo(
            (base.dx + top.dx) * 0.5 + sway * 0.3,
            (base.dy + top.dy) * 0.5,
            top.dx,
            top.dy,
          ),
        Paint()
          ..color = const Color(0xFF4EA247)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (s * 0.12).clamp(1.2, 2.3)
          ..strokeCap = StrokeCap.round,
      );

      // Lá tre/gừng thuôn dài xếp so le hai bên thân
      for (var k = 0; k < 3; k++) {
        final t = 0.36 + k * 0.28;
        final node = Offset.lerp(base, top, t)!;
        final side = (k + r).isEven ? -1.0 : 1.0;
        final lSway = ctx.leafSway(r * 3 + k + 2, flex: 1.2) * s * 0.18;
        _drawArrowLeaf(
          canvas: canvas,
          base: node,
          tip: Offset(node.dx + side * s * 0.62 + lSway, node.dy - s * 0.24),
          width: s * 0.18,
          lightColor: const Color(0xFF7AD456),
          darkColor: const Color(0xFF2E7D32),
        );
      }
    }

    // 2. Củ gừng chia đốt vàng nghệ nhô khỏi mô đất
    final rhizomePaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.3, -0.35),
        colors: [Color(0xFFF3D58D), Color(0xFFD4A24E), Color(0xFF926624)],
      ).createShader(Rect.fromCenter(center: a, width: s * 0.9, height: s * 0.45));
    canvas.drawOval(
      Rect.fromCenter(center: Offset(a.dx - s * 0.22, a.dy - s * 0.08), width: s * 0.38, height: s * 0.26),
      rhizomePaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(a.dx + s * 0.06, a.dy - s * 0.12), width: s * 0.42, height: s * 0.28),
      rhizomePaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(a.dx + s * 0.30, a.dy - s * 0.05), width: s * 0.30, height: s * 0.22),
      rhizomePaint,
    );
  }

  // ===========================================================================
  // GROUP D: GRAINS, LEGUMES & CLIMBING FRUITS (3 species)
  // ===========================================================================

  /// 23. Đậu cô ve (green_bean) — Bụi giàn tre leo sum suê với tán lá 3 chét xanh ngọc
  /// nhiều tầng, hoa đậu trắng kem tinh khôi & chùm trái đậu cô ve cong căng mọng treo lắc.
  static void _drawGreenBean(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;
    final sway = ctx.leafSway(0, flex: 0.68) * s * 0.14;
    final apex = Offset(a.dx + sway * 0.22, a.dy - s * 1.48);

    // 1. Giàn cọc tre 3 chân thanh thoát với nút buộc dây đay trên đỉnh
    final stakeStroke = (s * 0.10).clamp(1.3, 2.6);
    final backPolePaint = Paint()
      ..color = const Color(0xFF8C6239)
      ..strokeWidth = stakeStroke * 0.9
      ..strokeCap = StrokeCap.round;
    final polePaint = Paint()
      ..color = const Color(0xFFB78B54)
      ..strokeWidth = stakeStroke
      ..strokeCap = StrokeCap.round;
    final poleHighlightPaint = Paint()
      ..color = const Color(0xFFE3C28D).withValues(alpha: 0.72)
      ..strokeWidth = (stakeStroke * 0.36).clamp(0.6, 1.2)
      ..strokeCap = StrokeCap.round;

    final leftBase = Offset(a.dx - s * 0.42, a.dy);
    final rightBase = Offset(a.dx + s * 0.42, a.dy);
    final midBase = Offset(a.dx, a.dy - s * 0.06);
    canvas.drawLine(midBase, apex, backPolePaint);
    canvas.drawLine(leftBase, apex, polePaint);
    canvas.drawLine(rightBase, apex, polePaint);
    canvas.drawLine(
      Offset.lerp(leftBase, apex, 0.18)!,
      Offset.lerp(leftBase, apex, 0.88)!,
      poleHighlightPaint,
    );
    canvas.drawLine(
      Offset.lerp(rightBase, apex, 0.18)!,
      Offset.lerp(rightBase, apex, 0.88)!,
      poleHighlightPaint,
    );

    // Mối dây đay buộc chụm 3 cọc tre
    final tieCenter = Offset(apex.dx, apex.dy + s * 0.14);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: tieCenter,
          width: s * 0.20,
          height: (s * 0.085).clamp(1.5, 3.0),
        ),
        Radius.circular(s * 0.04),
      ),
      Paint()..color = const Color(0xFFD6B47E),
    );

    // 2. Lớp tán hậu cảnh xanh rừng tạo độ dày 3D tự nhiên cho bụi đậu
    const backClusters = [
      (-0.34, -0.44, 0.34),
      (0.34, -0.46, 0.34),
      (-0.24, -0.84, 0.32),
      (0.24, -0.86, 0.32),
      (0.0, -1.16, 0.30),
    ];
    for (var i = 0; i < backClusters.length; i++) {
      final (dx, dy, rad) = backClusters[i];
      final bSway = ctx.leafSway(i + 1, flex: 0.65) * s * 0.10;
      final c = Offset(a.dx + dx * s + bSway, a.dy + dy * s);
      canvas.drawCircle(
        c,
        s * rad,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.3, -0.35),
            colors: [
              Color(0xFF2B8A42),
              Color(0xFF1A642E),
              Color(0xFF114720),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: s * rad)),
      );
    }

    // 3. Thân dây leo xanh quấn xoắn nhẹ quanh giàn tre
    final vinePaint = Paint()
      ..color = const Color(0xFF319645)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (s * 0.095).clamp(1.2, 2.4)
      ..strokeCap = StrokeCap.round;
    final vinePath = Path()
      ..moveTo(a.dx - s * 0.12, a.dy - s * 0.04)
      ..cubicTo(
        a.dx - s * 0.42,
        a.dy - s * 0.38,
        a.dx + s * 0.36,
        a.dy - s * 0.66,
        a.dx - s * 0.18 + sway * 0.5,
        a.dy - s * 1.02,
      )
      ..quadraticBezierTo(
        a.dx + s * 0.18 + sway * 0.7,
        a.dy - s * 1.24,
        apex.dx + sway * 0.3,
        apex.dy + s * 0.16,
      );
    canvas.drawPath(vinePath, vinePaint);

    // 4. Các cụm lá 3 chét (trifoliate) xanh ngọc nhiều tầng đặc trưng họ Đậu
    const trifoliateNodes = [
      (-0.34, -0.42, -0.82, -0.22, 0.38, true),
      (0.34, -0.44, 0.82, -0.22, 0.38, false),
      (-0.28, -0.82, -0.78, -0.34, 0.36, false),
      (0.28, -0.84, 0.78, -0.34, 0.36, true),
      (0.0, -0.62, 0.06, -0.58, 0.34, true),
      (0.0, -1.18, -0.08, -0.78, 0.34, false),
    ];
    for (var i = 0; i < trifoliateNodes.length; i++) {
      final (nx, ny, dirX, dirY, scale, bright) = trifoliateNodes[i];
      final lSway = ctx.leafSway(i + 4, flex: 0.86) * s * 0.14;
      final node = Offset(a.dx + nx * s + sway * 0.38, a.dy + ny * s);
      _drawTrifoliateBeanLeaf(
        canvas: canvas,
        node: node,
        dir: Offset(dirX * s * 0.54 + lSway, dirY * s * 0.50),
        leafWidth: s * scale,
        lightColor: bright ? const Color(0xFF7BE86B) : const Color(0xFF56CF5B),
        darkColor: bright ? const Color(0xFF238239) : const Color(0xFF19682E),
        veinColor: const Color(0xFFDDFCE0),
      );
    }

    // 5. Hoa đậu cô ve trắng kem tinh tế (nổi bật rõ khi ra hoa, điểm xuyết khi có quả)
    if (ctx.showBlossoms) {
      final bloomPositions = ctx.isFlowering
          ? [
              Offset(a.dx - s * 0.28 + sway * 0.48, a.dy - s * 0.96),
              Offset(a.dx + s * 0.26 + sway * 0.50, a.dy - s * 1.02),
              Offset(a.dx + s * 0.02 + sway * 0.56, a.dy - s * 1.24),
              Offset(a.dx - s * 0.12 + sway * 0.42, a.dy - s * 0.62),
            ]
          : [
              Offset(a.dx - s * 0.22 + sway * 0.50, a.dy - s * 1.06),
              Offset(a.dx + s * 0.20 + sway * 0.52, a.dy - s * 1.14),
            ];
      for (final bp in bloomPositions) {
        _drawBeanBlossom(canvas, bp, (s * 0.125).clamp(1.8, 4.6));
      }
    }

    // 6. Chùm trái đậu cô ve cong căng mọng, xanh bóng nổi bật treo lắc lư
    if (ctx.showMatureFruit) {
      final podScale = ctx.isFruiting ? 1.0 : 0.76;
      final clusters = [
        (Offset(a.dx - s * 0.28 + sway * 0.45, a.dy - s * 0.72), 0, -1.0),
        (Offset(a.dx + s * 0.02 + sway * 0.42, a.dy - s * 0.62), 1, 1.0),
        (Offset(a.dx + s * 0.28 + sway * 0.48, a.dy - s * 0.78), 2, 1.0),
      ];
      for (final (pivot, idx, curveSign) in clusters) {
        final angle = ctx.fruitPendulumAngle(idx, weight: 0.72);
        canvas.save();
        canvas.translate(pivot.dx, pivot.dy);
        canvas.rotate(angle);

        // Chùm 2 trái đậu cong mềm xòe nhẹ tự nhiên
        const podSpecs = [
          (-0.24, 0.54, 0.145, 0.13),
          (0.18, 0.46, 0.132, -0.10),
        ];
        for (final (tilt, lenMul, thickMul, curveMul) in podSpecs) {
          canvas.save();
          canvas.rotate(tilt);
          _drawCurvedGreenBeanPod(
            canvas: canvas,
            length: s * lenMul * podScale,
            thickness: s * thickMul * podScale,
            curveX: s * curveMul * curveSign * podScale,
            isFront: true,
          );
          canvas.restore();
        }
        canvas.restore();
      }
    }
  }

  /// Vẽ cụm lá 3 chét (trifoliate) đặc trưng của cây đậu cô ve.
  static void _drawTrifoliateBeanLeaf({
    required Canvas canvas,
    required Offset node,
    required Offset dir,
    required double leafWidth,
    required Color lightColor,
    required Color darkColor,
    required Color veinColor,
  }) {
    final len = dir.distance;
    if (len < 0.5) return;
    final ux = dir.dx / len;
    final uy = dir.dy / len;
    // Vector pháp tuyến tạo 2 lá chét bên đối xứng
    final nx = -uy;
    final ny = ux;

    // 2 lá chét hai bên hơi nhỏ hơn một chút
    final leftTip = Offset(
      node.dx + (ux * 0.56 + nx * 0.54) * len,
      node.dy + (uy * 0.56 + ny * 0.54) * len,
    );
    final rightTip = Offset(
      node.dx + (ux * 0.56 - nx * 0.54) * len,
      node.dy + (uy * 0.56 - ny * 0.54) * len,
    );
    _drawShadedLeaf(
      canvas: canvas,
      base: node,
      tip: leftTip,
      width: leafWidth * 0.72,
      lightColor: lightColor,
      darkColor: darkColor,
    );
    _drawShadedLeaf(
      canvas: canvas,
      base: node,
      tip: rightTip,
      width: leafWidth * 0.72,
      lightColor: lightColor,
      darkColor: darkColor,
    );
    // Lá chét đỉnh trung tâm lớn hơn có gân lá rõ nét
    _drawShadedLeaf(
      canvas: canvas,
      base: node,
      tip: node + dir,
      width: leafWidth * 0.88,
      lightColor: lightColor,
      darkColor: darkColor,
      veinColor: veinColor,
    );
  }

  /// Vẽ bông hoa đậu cô ve trắng kem hình cánh bướm tinh tế.
  static void _drawBeanBlossom(Canvas canvas, Offset center, double r) {
    final petalPaint = Paint()..color = const Color(0xFFFFFDF5);
    final wingPaint = Paint()..color = const Color(0xFFFEF3C7);
    // Cánh cờ phía trên + hai cánh bên
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy - r * 0.35),
        width: r * 1.45,
        height: r * 1.15,
      ),
      petalPaint,
    );
    canvas.drawCircle(
      Offset(center.dx - r * 0.42, center.dy + r * 0.16),
      r * 0.54,
      petalPaint,
    );
    canvas.drawCircle(
      Offset(center.dx + r * 0.42, center.dy + r * 0.16),
      r * 0.54,
      petalPaint,
    );
    // Nhụy vàng kem dịu ở tâm hoa
    canvas.drawCircle(
      Offset(center.dx, center.dy + r * 0.12),
      r * 0.36,
      wingPaint,
    );
    canvas.drawCircle(
      Offset(center.dx, center.dy + r * 0.12),
      r * 0.20,
      Paint()..color = const Color(0xFFF59E0B),
    );
  }

  /// Vẽ 1 trái đậu cô ve 3D cong căng mọng có đài hoa xanh thẫm & vệt bóng sáng.
  static void _drawCurvedGreenBeanPod({
    required Canvas canvas,
    required double length,
    required double thickness,
    required double curveX,
    required bool isFront,
  }) {
    final halfT = thickness.clamp(1.8, 7.0) * 0.5;
    final podLen = length.clamp(6.0, 42.0);
    final tipX = curveX * 0.42;

    // Cuống & đài trái đậu nhỏ màu xanh thẫm
    canvas.drawLine(
      Offset(0, -halfT * 0.65),
      Offset(0, halfT * 0.45),
      Paint()
        ..color = const Color(0xFF1F6E2A)
        ..strokeWidth = (halfT * 0.65).clamp(1.0, 2.2)
        ..strokeCap = StrokeCap.round,
    );

    // Hình khối trái đậu cô ve cong mềm, thân phồng nhẹ & thuôn nhọn ở đuôi trái
    final podPath = Path()
      ..moveTo(-halfT * 0.65, 0)
      ..cubicTo(
        curveX - halfT * 1.15,
        podLen * 0.34,
        curveX - halfT * 0.95,
        podLen * 0.72,
        tipX,
        podLen,
      )
      ..cubicTo(
        curveX + halfT * 0.95,
        podLen * 0.70,
        curveX + halfT * 1.15,
        podLen * 0.32,
        halfT * 0.65,
        0,
      )
      ..close();

    final bounds = podPath.getBounds();
    final hiCol = isFront ? const Color(0xFFA7F556) : const Color(0xFF6BCB45);
    final midCol = isFront ? const Color(0xFF4BB832) : const Color(0xFF328C2B);
    final loCol = isFront ? const Color(0xFF1D6B27) : const Color(0xFF154D1F);

    canvas.drawPath(
      podPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [hiCol, midCol, loCol],
        ).createShader(bounds),
    );

    // Viền mảnh sắc nét giúp trái đậu nổi bật rõ ràng trên nền lá
    canvas.drawPath(
      podPath,
      Paint()
        ..color = const Color(0xFF14532D).withValues(alpha: isFront ? 0.46 : 0.32)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (halfT * 0.28).clamp(0.65, 1.25),
    );

    // Dải sáng bóng dọc thân trái đậu tạo cảm giác mọng nước 3D
    if (isFront) {
      final highlightPath = Path()
        ..moveTo(-halfT * 0.18, podLen * 0.14)
        ..quadraticBezierTo(
          curveX - halfT * 0.30,
          podLen * 0.48,
          tipX - halfT * 0.08,
          podLen * 0.76,
        );
      canvas.drawPath(
        highlightPath,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.54)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (halfT * 0.36).clamp(0.7, 1.6)
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  /// 24. Ngô ngọt (sweet_corn) — Thân ngô cao đốt rõ, lá dải dài phấp phới, cờ ngô vàng đỉnh & bắp ngô hở hạt vàng râu mượt.
  static void _drawSweetCorn(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;
    final sway = ctx.leafSway(0, flex: 1.05) * s * 0.24;
    final top = Offset(a.dx + sway, a.dy - s * 1.82);

    // 1. Thân ngô cao vững chắc uốn cong mượt theo gió
    canvas.drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(a.dx + sway * 0.35, a.dy - s * 0.92, top.dx, top.dy),
      Paint()
        ..color = const Color(0xFF4D9C38)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (s * 0.18).clamp(1.8, 3.6)
        ..strokeCap = StrokeCap.round,
    );

    // 2. Lá ngô dạng dải dài uốn lượn 2 bên thân
    const leafNodes = [
      (0.32, -1.0),
      (0.46, 1.0),
      (0.64, -1.0),
      (0.76, 1.0),
    ];
    for (var i = 0; i < leafNodes.length; i++) {
      final (frac, side) = leafNodes[i];
      final node = Offset(a.dx + sway * frac * 0.85, a.dy - s * 1.82 * frac);
      final lSway = ctx.leafSway(i + 1, flex: 1.38) * s * 0.25;
      final ctrl = Offset(node.dx + side * s * 0.45 + lSway * 0.5, node.dy - s * 0.26);
      final tip = Offset(node.dx + side * s * 0.88 + lSway, node.dy + s * 0.14);
      canvas.drawPath(
        Path()
          ..moveTo(node.dx, node.dy)
          ..quadraticBezierTo(ctrl.dx, ctrl.dy, tip.dx, tip.dy),
        Paint()
          ..color = i.isEven ? const Color(0xFF6BC74B) : const Color(0xFF4FA73A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (s * 0.15).clamp(1.4, 2.8)
          ..strokeCap = StrokeCap.round,
      );
    }

    // 3. Cờ ngô vàng cát nở ở đỉnh ngọn
    final tasselSway = ctx.leafSway(6, flex: 1.45) * s * 0.20;
    final tasselPaint = Paint()
      ..color = const Color(0xFFE5C067)
      ..strokeWidth = (s * 0.08).clamp(0.9, 1.8)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(top, Offset(top.dx + tasselSway * 0.4, top.dy - s * 0.30), tasselPaint);
    canvas.drawLine(top, Offset(top.dx - s * 0.22 + tasselSway * 0.5, top.dy - s * 0.20), tasselPaint);
    canvas.drawLine(top, Offset(top.dx + s * 0.22 + tasselSway * 0.5, top.dy - s * 0.20), tasselPaint);

    // 4. Bắp ngô mập có bẹ xanh ôm & hạt vàng óng lắc nhẹ ở nách thân
    if (ctx.showMatureFruit) {
      final cobNodes = [
        (Offset(a.dx + sway * 0.52, a.dy - s * 0.96), 0.48, 0),
        (Offset(a.dx + sway * 0.64, a.dy - s * 1.18), -0.46, 1),
      ];
      for (final (node, baseTilt, idx) in cobNodes) {
        final angle = ctx.fruitPendulumAngle(idx, weight: 1.35) * 0.55;
        canvas.save();
        canvas.translate(node.dx, node.dy);
        canvas.rotate(baseTilt + angle);
        final cobRect = Rect.fromLTWH(-s * 0.13, -s * 0.46, s * 0.26, s * 0.48);
        // Lõi hạt ngô vàng óng
        canvas.drawRRect(
          RRect.fromRectAndRadius(cobRect, Radius.circular(s * 0.12)),
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xFFFEF08A), Color(0xFFF5C542), Color(0xFFCA8A04)],
            ).createShader(cobRect),
        );
        // Bẹ lá xanh ôm nửa dưới bắp
        final husk = Path()
          ..moveTo(-s * 0.15, 0)
          ..lineTo(-s * 0.15, -s * 0.28)
          ..quadraticBezierTo(0, -s * 0.14, s * 0.15, -s * 0.28)
          ..lineTo(s * 0.15, 0)
          ..close();
        canvas.drawPath(husk, Paint()..color = const Color(0xFF4CA63B));
        // Chùm râu ngô nâu vàng đỉnh bắp
        canvas.drawLine(
          Offset(0, -s * 0.46),
          Offset(s * 0.06, -s * 0.58),
          Paint()
            ..color = const Color(0xFFB45309)
            ..strokeWidth = 1.1,
        );
        canvas.restore();
      }
    }
  }

  /// 25. Chanh dây (passion_fruit) — Giàn mái pergola chữ T phủ tán xanh thẫm, hoa tím trắng & quả chanh dây tím bóng treo lắc.
  static void _drawPassionFruit(Canvas canvas, PlantRenderContext ctx) {
    final s = ctx.size;
    final a = ctx.anchor;
    final sway = ctx.leafSway(0, flex: 0.52) * s * 0.12;

    // 1. Trụ giàn chữ T / mái pergola gỗ chắc chắn
    final postPaint = Paint()
      ..color = const Color(0xFF8B6441)
      ..strokeWidth = (s * 0.15).clamp(1.6, 3.0)
      ..strokeCap = StrokeCap.round;
    final topPost = Offset(a.dx + sway * 0.14, a.dy - s * 1.42);
    canvas.drawLine(a, topPost, postPaint);
    canvas.drawLine(
      Offset(topPost.dx - s * 0.64, topPost.dy),
      Offset(topPost.dx + s * 0.64, topPost.dy),
      postPaint,
    );

    // 2. Mái tán dây leo chanh dây xanh thẫm bóng rậm
    const canopy = [(-0.48, -1.46), (-0.16, -1.56), (0.18, -1.56), (0.48, -1.46), (0.0, -1.42)];
    for (var i = 0; i < canopy.length; i++) {
      final (dx, dy) = canopy[i];
      final lSway = ctx.leafSway(i + 1, flex: 0.65) * s * 0.12;
      final c = Offset(a.dx + dx * s + lSway, a.dy + dy * s);
      canvas.drawCircle(
        c,
        s * 0.34,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.35, -0.4),
            colors: [Color(0xFF42A860), Color(0xFF1F6E3D), Color(0xFF124526)],
          ).createShader(Rect.fromCircle(center: c, radius: s * 0.34)),
      );
    }

    // Hoa chanh dây tím vòng trắng đặc trưng
    if (ctx.showBlossoms) {
      final fp = Offset(a.dx + s * 0.32 + sway, a.dy - s * 1.62);
      canvas.drawCircle(fp, s * 0.14, Paint()..color = Colors.white);
      canvas.drawCircle(fp, s * 0.09, Paint()..color = const Color(0xFF9333EA));
      canvas.drawCircle(fp, s * 0.04, Paint()..color = const Color(0xFFFDE047));
    }

    // 3. Quả chanh dây tròn bóng màu tím mận treo lắc lư dưới giàn pergola
    if (ctx.showMatureFruit) {
      final fruits = [
        (Offset(a.dx - s * 0.34 + sway * 0.45, a.dy - s * 1.34), 0),
        (Offset(a.dx + s * 0.04 + sway * 0.45, a.dy - s * 1.30), 1),
        (Offset(a.dx + s * 0.38 + sway * 0.45, a.dy - s * 1.34), 2),
      ];
      for (final (pivot, idx) in fruits) {
        final angle = ctx.fruitPendulumAngle(idx, weight: 1.25);
        final stemLen = s * 0.28;
        final fc = Offset(
          pivot.dx + math.sin(angle) * stemLen,
          pivot.dy + math.cos(angle) * stemLen,
        );
        canvas.drawLine(
          pivot,
          fc,
          Paint()
            ..color = const Color(0xFF285E33)
            ..strokeWidth = 1.1,
        );
        final r = s * (ctx.isFruiting ? 0.22 : 0.16);
        canvas.drawCircle(
          fc,
          r,
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(-0.35, -0.35),
              colors: [Color(0xFFC084FC), Color(0xFF7E22CE), Color(0xFF4C1D95)],
            ).createShader(Rect.fromCircle(center: fc, radius: r)),
        );
        canvas.drawCircle(
          Offset(fc.dx - r * 0.28, fc.dy - r * 0.28),
          r * 0.26,
          Paint()..color = Colors.white.withValues(alpha: 0.72),
        );
      }
    }
  }

  // ===========================================================================
  // SHARED 3D BOTANICAL DRAWING HELPERS
  // ===========================================================================

  static void _drawShadedLeaf({
    required Canvas canvas,
    required Offset base,
    required Offset tip,
    required double width,
    required Color lightColor,
    required Color darkColor,
    Color? veinColor,
  }) {
    final dx = tip.dx - base.dx;
    final dy = tip.dy - base.dy;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len < 0.5) return;
    final nx = -dy / len;
    final ny = dx / len;
    final mid = Offset((base.dx + tip.dx) * 0.5, (base.dy + tip.dy) * 0.5);
    final leftCtrl = Offset(mid.dx + nx * width * 0.58, mid.dy + ny * width * 0.58);
    final rightCtrl = Offset(mid.dx - nx * width * 0.58, mid.dy - ny * width * 0.58);

    final path = Path()
      ..moveTo(base.dx, base.dy)
      ..quadraticBezierTo(leftCtrl.dx, leftCtrl.dy, tip.dx, tip.dy)
      ..quadraticBezierTo(rightCtrl.dx, rightCtrl.dy, base.dx, base.dy)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [lightColor, darkColor],
        ).createShader(path.getBounds()),
    );

    if (veinColor != null) {
      canvas.drawLine(
        Offset.lerp(base, tip, 0.14)!,
        Offset.lerp(base, tip, 0.78)!,
        Paint()
          ..color = veinColor.withValues(alpha: 0.65)
          ..strokeWidth = (width * 0.11).clamp(0.7, 1.5)
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  static void _drawArrowLeaf({
    required Canvas canvas,
    required Offset base,
    required Offset tip,
    required double width,
    required Color lightColor,
    required Color darkColor,
  }) {
    final dx = tip.dx - base.dx;
    final dy = tip.dy - base.dy;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len < 0.5) return;
    final nx = -dy / len;
    final ny = dx / len;
    final shoulder = Offset.lerp(base, tip, 0.25)!;
    final path = Path()
      ..moveTo(base.dx, base.dy)
      ..lineTo(shoulder.dx + nx * width * 0.55, shoulder.dy + ny * width * 0.55)
      ..lineTo(tip.dx, tip.dy)
      ..lineTo(shoulder.dx - nx * width * 0.55, shoulder.dy - ny * width * 0.55)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [lightColor, darkColor],
        ).createShader(path.getBounds()),
    );
  }

  static void _drawPalmateLeafCluster({
    required Canvas canvas,
    required Offset center,
    required double radius,
    required Color lightColor,
    required Color darkColor,
  }) {
    final shader = RadialGradient(
      center: const Alignment(-0.35, -0.35),
      colors: [lightColor, darkColor],
    ).createShader(Rect.fromCircle(center: center, radius: radius * 1.1));
    final paint = Paint()..shader = shader;
    canvas.drawCircle(center, radius * 0.72, paint);
    canvas.drawCircle(Offset(center.dx - radius * 0.45, center.dy + radius * 0.15), radius * 0.50, paint);
    canvas.drawCircle(Offset(center.dx + radius * 0.45, center.dy + radius * 0.15), radius * 0.50, paint);
    canvas.drawCircle(Offset(center.dx, center.dy - radius * 0.42), radius * 0.52, paint);
  }

  static void _drawVerticalTrellis(
    Canvas canvas,
    Offset anchor,
    double s,
    double topShift,
  ) {
    final postPaint = Paint()
      ..color = const Color(0xFFA0764B)
      ..strokeWidth = (s * 0.11).clamp(1.2, 2.3)
      ..strokeCap = StrokeCap.round;
    final leftTop = Offset(anchor.dx - s * 0.44 + topShift, anchor.dy - s * 1.62);
    final rightTop = Offset(anchor.dx + s * 0.44 + topShift, anchor.dy - s * 1.62);
    canvas.drawLine(Offset(anchor.dx - s * 0.44, anchor.dy), leftTop, postPaint);
    canvas.drawLine(Offset(anchor.dx + s * 0.44, anchor.dy), rightTop, postPaint);
    // Các thanh ngang & dây lưới
    final wirePaint = Paint()
      ..color = const Color(0xFFD6B98C).withValues(alpha: 0.78)
      ..strokeWidth = 0.9;
    for (final hFrac in [0.55, 1.05, 1.54]) {
      canvas.drawLine(
        Offset(anchor.dx - s * 0.44 + topShift * (hFrac / 1.62), anchor.dy - s * hFrac),
        Offset(anchor.dx + s * 0.44 + topShift * (hFrac / 1.62), anchor.dy - s * hFrac),
        wirePaint,
      );
    }
  }

  static void _drawSpecularArc(Canvas canvas, Offset center, double radius) {
    canvas.drawOval(
      Rect.fromCenter(center: center, width: radius * 1.15, height: radius * 0.58),
      Paint()..color = Colors.white.withValues(alpha: 0.42),
    );
  }
}

/// Huy hiệu thu nhỏ 3D thực vật học cho từng loài cây (dùng trên thẻ luống,
/// thanh chọn luống và lưới Thư viện 25 cây) vẽ đồng nhất 100% với mô hình 3D sống động.
class Crop3DThumbnailBadge extends StatelessWidget {
  final String cropId;
  final String stageCode;
  final double size;
  final bool showSoilPlinth;

  const Crop3DThumbnailBadge({
    super.key,
    required this.cropId,
    this.stageCode = 'fruiting',
    this.size = 44.0,
    this.showSoilPlinth = true,
  });

  @override
  Widget build(BuildContext context) {
    final archetype = Crop3DArchetype.fromCropId(cropId);
    final radius = size * 0.30;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(archetype.primaryGreen, Colors.white, 0.86)!,
            Color.lerp(archetype.accentColor, Colors.white, 0.89)!,
          ],
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: archetype.primaryGreen.withValues(alpha: 0.28),
          width: 1.05,
        ),
        boxShadow: [
          BoxShadow(
            color: archetype.primaryGreen.withValues(alpha: 0.14),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
          BoxShadow(
            color: const Color(0xFF142719).withValues(alpha: 0.05),
            blurRadius: 3,
            offset: const Offset(0, 1.5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular((radius - 1.0).clamp(4.0, radius)),
        child: CustomPaint(
          painter: _Crop3DThumbnailPainter(
            archetype: archetype,
            stageCode: stageCode,
            showSoilPlinth: showSoilPlinth,
          ),
        ),
      ),
    );
  }
}

class _Crop3DThumbnailPainter extends CustomPainter {
  final Crop3DArchetype archetype;
  final String stageCode;
  final bool showSoilPlinth;

  const _Crop3DThumbnailPainter({
    required this.archetype,
    required this.stageCode,
    required this.showSoilPlinth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width * 0.5;
    final anchorY = size.height * (archetype.isTallSpecies ? 0.83 : 0.79);

    // 1. Ánh studio dịu phía sau tán cây giúp nổi bật viền 3D sắc nét
    final haloCenter = Offset(cx, size.height * 0.44);
    final haloRadius = size.width * 0.46;
    canvas.drawCircle(
      haloCenter,
      haloRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.76),
            archetype.primaryGreen.withValues(alpha: 0.06),
            Colors.transparent,
          ],
          stops: const [0.0, 0.58, 1.0],
        ).createShader(Rect.fromCircle(center: haloCenter, radius: haloRadius)),
    );

    // 2. Bệ đất 3D điêu khắc có bóng đáy mềm & gờ đất sáng
    if (showSoilPlinth) {
      final shadowRect = Rect.fromCenter(
        center: Offset(cx, anchorY + size.height * 0.085),
        width: size.width * 0.72,
        height: size.height * 0.19,
      );
      canvas.drawOval(
        shadowRect,
        Paint()..color = const Color(0xFF142719).withValues(alpha: 0.14),
      );

      final plinthSideRect = Rect.fromCenter(
        center: Offset(cx, anchorY + size.height * 0.055),
        width: size.width * 0.68,
        height: size.height * 0.22,
      );
      canvas.drawOval(
        plinthSideRect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFF6B472C), Color(0xFF8C5F3C), Color(0xFF4F331E)],
          ).createShader(plinthSideRect),
      );

      final plinthTopRect = Rect.fromCenter(
        center: Offset(cx, anchorY + size.height * 0.022),
        width: size.width * 0.66,
        height: size.height * 0.21,
      );
      canvas.drawOval(
        plinthTopRect,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.25, -0.35),
            colors: [Color(0xFFA0724E), Color(0xFF7B5436), Color(0xFF533721)],
          ).createShader(plinthTopRect),
      );
    }

    // 3. Vẽ mô hình thực vật 3D với tỷ lệ tối ưu theo nhóm cây cao / rau búp
    final scaleFactor = archetype.isTallSpecies
        ? 0.305
        : (archetype.turntableScaleFactor > 1.1 ? 0.365 : 0.335);
    Crop3DModelsRenderer.paintPlant(
      canvas: canvas,
      archetype: archetype,
      ctx: PlantRenderContext(
        anchor: Offset(cx, anchorY),
        size: size.width * scaleFactor,
        stageCode: stageCode,
        timeSec: 0.8,
        wind: const WindSample3D(
          swayX: 0.07,
          swayY: 0.0,
          gustIntensity: 0.09,
          rainDroop: 0.0,
        ),
        plantSeed: archetype.index * 7 + 3,
        shadowStrength: 0.88,
      ),
    );

    // 4. Vệt sáng kính mỏng dọc cạnh trên tạo cảm giác gạch 3D tinh tế
    final glossRect = Rect.fromLTWH(
      size.width * 0.16,
      1.2,
      size.width * 0.68,
      size.height * 0.11,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(glossRect, Radius.circular(size.height * 0.08)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.56),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(glossRect),
    );
  }

  @override
  bool shouldRepaint(covariant _Crop3DThumbnailPainter oldDelegate) {
    return oldDelegate.archetype != archetype ||
        oldDelegate.stageCode != stageCode ||
        oldDelegate.showSoilPlinth != showSoilPlinth;
  }
}
