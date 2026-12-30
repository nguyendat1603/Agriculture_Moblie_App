import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import 'crop_3d_models.dart';
import 'liquid_glass_surface.dart';
import 'weather_effects_3d.dart';

/// 4 mã giai đoạn sinh trưởng chuẩn khớp 100% với `assets/presets/crops_library.json`.
const List<String> _kTurntableStageCodes = <String>[
  'seedling',
  'vegetative',
  'flowering',
  'fruiting',
];

const List<String> _kDefaultStageLabels = <String>[
  'Cây con',
  'Sinh trưởng',
  'Ra hoa',
  'Thu hoạch',
];

/// Trạng thái vẽ 60fps tách biệt cho `Crop3DTurntable` (`ChangeNotifier` truyền thẳng
/// vào `CustomPainter.repaint`) — không gọi `setState` ở 60fps khi xoay hoặc chạy gió.
class _TurntablePaintState extends ChangeNotifier {
  static const double defaultYaw = 0.28;

  double timeSec = 0.0;
  double yawRad = defaultYaw;
  double angularVelocity = 0.0;
  bool isDragging = false;
  bool autoRotate = true;

  // Nội suy chuyển giai đoạn sinh trưởng có độ nảy lò xo + lấp lánh lá
  int activeStageIndex = 3;
  double growthScale = 1.04;
  double bloomFactor = 0.55;
  double fruitFactor = 1.05;
  double tapRipple = 0.0;

  // Hiệu ứng lấp lánh ăn mừng khi chuyển giai đoạn (0.0 -> 1.0)
  double shimmerProgress = 1.0;
  int shimmerSeed = 0;

  bool get hasTransientPhysics =>
      angularVelocity.abs() > 0.015 ||
      tapRipple.abs() > 0.008 ||
      shimmerProgress < 1.0;

  void markDirty() => notifyListeners();
}

/// Bàn xoay thực vật 3D tương tác hỗ trợ đầy đủ 25 loài cây trồng từ `crops_library.json`:
/// - Bệ chậu đất nổi điêu khắc tròn đặt trên nền kính nước xanh lá `LiquidGlassSurface`
/// - Ánh đèn studio xoay dịu, bóng đổ mềm, hạt sáng thực vật bay bổng & vệt gió nhẹ
/// - Vuốt ngang xoay mượt 360° kèm quán tính + tự xoay chậm khi rảnh (không `setState` 60fps)
/// - Biến hình sinh trưởng có độ nảy lò xo + lấp lánh lá khi đổi giai đoạn `0..3`
/// - Tôn trọng tuyệt đối `MediaQuery.disableAnimationsOf(context)`.
class Crop3DTurntable extends StatefulWidget {
  final String cropId;

  /// Chỉ số giai đoạn sinh trưởng (`0`: Cây con, `1`: Sinh trưởng, `2`: Ra hoa, `3`: Thu hoạch).
  final int stageIndex;

  /// Callback hai chiều khi người dùng chọn giai đoạn trực tiếp trên bàn xoay.
  final ValueChanged<int>? onStageChanged;

  /// Nhãn ngắn tùy chọn cho 4 giai đoạn (mặc định: Cây con / Sinh trưởng / Ra hoa / Thu hoạch).
  final List<String>? stageLabels;

  final double height;
  final double borderRadius;
  final bool showStagePills;
  final bool showTopControls;
  final bool initialAutoRotate;

  /// Cho phép bật vòng lặp bàn xoay liên tục trong `AutomatedTestWidgetsFlutterBinding`
  /// khi kiểm thử từng khung hình animation.
  @visibleForTesting
  static bool allowAmbientLoopInTests = false;

  const Crop3DTurntable({
    super.key,
    required this.cropId,
    this.stageIndex = 3,
    this.onStageChanged,
    this.stageLabels,
    this.height = 228.0,
    this.borderRadius = PlantixTheme.radiusCard,
    this.showStagePills = true,
    this.showTopControls = true,
    this.initialAutoRotate = true,
  });

  @override
  State<Crop3DTurntable> createState() => _Crop3DTurntableState();
}

class _Crop3DTurntableState extends State<Crop3DTurntable>
    with TickerProviderStateMixin {
  late final _TurntablePaintState _paintState;
  late final Ticker _ticker;
  late final AnimationController _stageMorphController;
  late final AnimationController _resetYawController;

  Duration _lastTick = Duration.zero;
  bool _disableAnimations = false;
  late bool _autoRotate;
  late int _effectiveStageIndex;

  // Tham số nguồn -> đích cho hiệu ứng biến hình sinh trưởng
  double _fromScale = 1.04;
  double _toScale = 1.04;
  double _fromBloom = 0.55;
  double _toBloom = 0.55;
  double _fromFruit = 1.05;
  double _toFruit = 1.05;

  // Tham số nguồn -> đích cho nút Đặt lại góc nhìn
  double _resetFromYaw = _TurntablePaintState.defaultYaw;
  double _resetTargetYaw = _TurntablePaintState.defaultYaw;

  static bool get _isAutomatedTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('AutomatedTest');

  bool get _allowAmbientLoop =>
      !_disableAnimations &&
      (!_isAutomatedTestBinding || Crop3DTurntable.allowAmbientLoopInTests);

  static double _stageTargetScale(int stage) {
    switch (stage.clamp(0, 3)) {
      case 0:
        return 0.72;
      case 1:
        return 0.86;
      case 2:
        return 0.96;
      default:
        return 1.05;
    }
  }

  static double _stageTargetBloom(int stage) {
    switch (stage.clamp(0, 3)) {
      case 2:
        return 1.0;
      case 3:
        return 0.50;
      default:
        return 0.0;
    }
  }

  static double _stageTargetFruit(int stage) {
    switch (stage.clamp(0, 3)) {
      case 2:
        return 0.60;
      case 3:
        return 1.05;
      default:
        return 0.0;
    }
  }

  static double _wrapAngle(double angle) {
    const twoPi = math.pi * 2.0;
    var wrapped = angle % twoPi;
    if (wrapped > math.pi) wrapped -= twoPi;
    if (wrapped < -math.pi) wrapped += twoPi;
    return wrapped;
  }

  @override
  void initState() {
    super.initState();
    _effectiveStageIndex = widget.stageIndex.clamp(0, 3);
    _autoRotate = widget.initialAutoRotate;

    _paintState = _TurntablePaintState()
      ..autoRotate = _autoRotate
      ..activeStageIndex = _effectiveStageIndex
      ..growthScale = _stageTargetScale(_effectiveStageIndex)
      ..bloomFactor = _stageTargetBloom(_effectiveStageIndex)
      ..fruitFactor = _stageTargetFruit(_effectiveStageIndex);

    _fromScale = _paintState.growthScale;
    _toScale = _paintState.growthScale;
    _fromBloom = _paintState.bloomFactor;
    _toBloom = _paintState.bloomFactor;
    _fromFruit = _paintState.fruitFactor;
    _toFruit = _paintState.fruitFactor;

    _stageMorphController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
      value: 1.0,
    )..addListener(_onStageMorphTick);

    _resetYawController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 440),
      value: 1.0,
    )..addListener(_onResetYawTick);

    _ticker = createTicker(_onTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _syncTickerState();
  }

  @override
  void didUpdateWidget(covariant Crop3DTurntable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.stageIndex != oldWidget.stageIndex) {
      final nextStage = widget.stageIndex.clamp(0, 3);
      if (nextStage != _effectiveStageIndex) {
        _animateToStage(nextStage);
      }
    }
    if (oldWidget.cropId != widget.cropId) {
      _paintState
        ..tapRipple = _disableAnimations ? 0.0 : 0.45
        ..markDirty();
      _syncTickerState();
    }
  }

  void _syncTickerState() {
    if (_disableAnimations) {
      if (_ticker.isActive) {
        _ticker.stop();
      }
      _lastTick = Duration.zero;
      _paintState
        ..angularVelocity = 0.0
        ..tapRipple = 0.0
        ..shimmerProgress = 1.0
        ..markDirty();
      return;
    }

    final shouldRun = _allowAmbientLoop || _paintState.hasTransientPhysics;
    if (shouldRun && !_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _ticker.stop();
      _lastTick = Duration.zero;
    }
  }

  void _onTick(Duration elapsed) {
    if (!mounted || _disableAnimations) return;
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }
    final dt =
        ((elapsed - _lastTick).inMicroseconds / 1000000.0).clamp(0.0, 0.05);
    _lastTick = elapsed;

    _paintState.timeSec += dt;

    // 1. Quán tính xoay ngang + tự xoay chậm khi rảnh
    if (!_paintState.isDragging && !_resetYawController.isAnimating) {
      if (_paintState.angularVelocity.abs() > 0.015) {
        _paintState.yawRad = _wrapAngle(
          _paintState.yawRad + _paintState.angularVelocity * dt,
        );
        _paintState.angularVelocity *= math.exp(-4.2 * dt);
        if (_paintState.angularVelocity.abs() <= 0.015) {
          _paintState.angularVelocity = 0.0;
        }
      } else if (_paintState.autoRotate && _allowAmbientLoop) {
        _paintState.yawRad = _wrapAngle(_paintState.yawRad + 0.28 * dt);
      }
    }

    // 2. Xung rung lá tắt dần
    if (_paintState.tapRipple.abs() > 0.008) {
      _paintState.tapRipple *= math.exp(-3.6 * dt);
      if (_paintState.tapRipple.abs() <= 0.008) {
        _paintState.tapRipple = 0.0;
      }
    }

    // 3. Tiến trình hạt lấp lánh ăn mừng khi đổi giai đoạn
    if (_paintState.shimmerProgress < 1.0) {
      _paintState.shimmerProgress =
          (_paintState.shimmerProgress + dt / 0.72).clamp(0.0, 1.0);
    }

    _paintState.markDirty();

    // Khi đang ở môi trường test mặc định, dừng ticker ngay khi quán tính/hiệu ứng xong
    if (!_allowAmbientLoop && !_paintState.hasTransientPhysics) {
      _ticker.stop();
      _lastTick = Duration.zero;
    }
  }

  void _onStageMorphTick() {
    final raw = _stageMorphController.value.clamp(0.0, 1.0);
    // Đường cong lò xo overshoot nhẹ giúp cây lớn vươn lên đầy sức sống
    final springT = Curves.easeOutBack.transform(raw);
    final smoothT = Curves.easeOutCubic.transform(raw);
    final bounceBump = math.sin(raw * math.pi) * 0.085;

    _paintState
      ..growthScale =
          (_fromScale + (_toScale - _fromScale) * springT + bounceBump)
              .clamp(0.55, 1.24)
      ..bloomFactor =
          (_fromBloom + (_toBloom - _fromBloom) * smoothT).clamp(0.0, 1.2)
      ..fruitFactor =
          (_fromFruit + (_toFruit - _fromFruit) * smoothT).clamp(0.0, 1.2)
      ..markDirty();
  }

  void _onResetYawTick() {
    final t = Curves.easeOutCubic.transform(_resetYawController.value);
    _paintState
      ..yawRad = _wrapAngle(_resetFromYaw + (_resetTargetYaw - _resetFromYaw) * t)
      ..markDirty();
  }

  void _animateToStage(int nextStage) {
    final clamped = nextStage.clamp(0, 3);
    _effectiveStageIndex = clamped;
    _paintState.activeStageIndex = clamped;

    _fromScale = _paintState.growthScale;
    _toScale = _stageTargetScale(clamped);
    _fromBloom = _paintState.bloomFactor;
    _toBloom = _stageTargetBloom(clamped);
    _fromFruit = _paintState.fruitFactor;
    _toFruit = _stageTargetFruit(clamped);

    if (_disableAnimations) {
      _stageMorphController.value = 1.0;
      _paintState
        ..growthScale = _toScale
        ..bloomFactor = _toBloom
        ..fruitFactor = _toFruit
        ..tapRipple = 0.0
        ..shimmerProgress = 1.0
        ..markDirty();
      return;
    }

    _paintState
      ..tapRipple = 0.58
      ..shimmerProgress = 0.0
      ..shimmerSeed += 1
      ..markDirty();
    _stageMorphController.forward(from: 0.0);
    _syncTickerState();
  }

  void _handleStagePillTap(int index) {
    final next = index.clamp(0, 3);
    if (next == _effectiveStageIndex) return;
    HapticFeedback.selectionClick();
    setState(() => _animateToStage(next));
    widget.onStageChanged?.call(next);
  }

  void _toggleAutoRotate() {
    HapticFeedback.selectionClick();
    setState(() {
      _autoRotate = !_autoRotate;
      _paintState.autoRotate = _autoRotate;
      _paintState.markDirty();
    });
    _syncTickerState();
  }

  void _resetView() {
    HapticFeedback.lightImpact();
    _paintState.angularVelocity = 0.0;
    if (_disableAnimations) {
      _paintState
        ..yawRad = _TurntablePaintState.defaultYaw
        ..markDirty();
      return;
    }
    _resetFromYaw = _paintState.yawRad;
    final delta = _wrapAngle(_TurntablePaintState.defaultYaw - _resetFromYaw);
    _resetTargetYaw = _resetFromYaw + delta;
    _resetYawController.forward(from: 0.0);
  }

  void _handleDragStart(DragStartDetails _) {
    _resetYawController.stop();
    _paintState
      ..isDragging = true
      ..angularVelocity = 0.0;
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    final dx = details.delta.dx;
    _paintState
      ..yawRad = _wrapAngle(_paintState.yawRad + dx * 0.0155)
      ..tapRipple = (dx * 0.018).clamp(-0.55, 0.55)
      ..markDirty();
  }

  void _handleDragEnd(DragEndDetails details) {
    _paintState.isDragging = false;
    if (_disableAnimations) {
      _paintState
        ..angularVelocity = 0.0
        ..tapRipple = 0.0
        ..markDirty();
      return;
    }
    final vx = details.velocity.pixelsPerSecond.dx;
    _paintState
      ..angularVelocity = (vx * 0.0042).clamp(-7.5, 7.5)
      ..markDirty();
    _syncTickerState();
  }

  void _handleStageTap() {
    if (_disableAnimations) return;
    HapticFeedback.selectionClick();
    _paintState
      ..tapRipple = 0.62
      ..shimmerProgress = 0.25
      ..shimmerSeed += 1
      ..markDirty();
    _syncTickerState();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _stageMorphController.dispose();
    _resetYawController.dispose();
    _paintState.dispose();
    super.dispose();
  }

  List<String> _resolvedStageLabels() {
    final custom = widget.stageLabels;
    if (custom != null && custom.length == 4) {
      return custom;
    }
    return _kDefaultStageLabels;
  }

  @override
  Widget build(BuildContext context) {
    final archetype = Crop3DArchetype.fromCropId(widget.cropId);
    final stageLabels = _resolvedStageLabels();
    final backdropTint = Color.lerp(
      PlantixTheme.liquidEmerald,
      archetype.primaryGreen,
      0.24,
    )!;

    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Ẩn thanh điều khiển khi Hero đang thu nhỏ giữa chuyến bay để tránh tràn khung
          final showTop = widget.showTopControls &&
              constraints.maxWidth >= 175 &&
              constraints.maxHeight >= 135;
          final showPills = widget.showStagePills &&
              constraints.maxWidth >= 210 &&
              constraints.maxHeight >= 155;

          return LiquidGlassSurface(
            padding: EdgeInsets.zero,
            borderRadius: widget.borderRadius,
            tone: LiquidGlassTone.light,
            tintColor: backdropTint,
            secondaryTintColor: PlantixTheme.liquidAqua,
            enableBlur: false,
            elevated: false,
            animate: false,
            showWaves: true,
            showBubbles: false,
            waveIntensity: 0.86,
            borderColor: PlantixTheme.liquidGreenBorder.withValues(alpha: 0.92),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 1. Sân khấu bàn xoay 3D tương tác kéo ngang 360° (không setState 60fps)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _handleStageTap,
                  onHorizontalDragStart: _handleDragStart,
                  onHorizontalDragUpdate: _handleDragUpdate,
                  onHorizontalDragEnd: _handleDragEnd,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _Crop3DTurntablePainter(
                        archetype: archetype,
                        state: _paintState,
                        showPillsMargin: showPills,
                        disableAnimations: _disableAnimations,
                      ),
                    ),
                  ),
                ),

                // 2. Thanh góc trên gọn nhẹ: huy hiệu 3D 360° + nút Tự xoay & Đặt lại 1 chạm
                if (showTop)
                  Positioned(
                    top: 10,
                    left: 10,
                    right: 10,
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4.5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.80),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: PlantixTheme.liquidGreenBorder
                                  .withValues(alpha: 0.85),
                              width: 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: PlantixTheme.primary
                                    .withValues(alpha: 0.08),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.threed_rotation_rounded,
                                size: 13.5,
                                color: PlantixTheme.primary,
                              ),
                              SizedBox(width: 4),
                              Text(
                                '3D · 360°',
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.1,
                                  color: PlantixTheme.primaryDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        _TurntableControlButton(
                          tooltip: _autoRotate
                              ? 'Tạm dừng tự xoay'
                              : 'Bật tự động xoay',
                          icon: _autoRotate
                              ? Icons.sync_rounded
                              : Icons.play_arrow_rounded,
                          active: _autoRotate,
                          onTap: _toggleAutoRotate,
                        ),
                        const SizedBox(width: 6),
                        _TurntableControlButton(
                          tooltip: 'Đặt lại góc nhìn',
                          icon: Icons.refresh_rounded,
                          active: false,
                          onTap: _resetView,
                        ),
                      ],
                    ),
                  ),

                // 3. Thanh chọn nhanh 4 giai đoạn sinh trưởng ngay trong khung bàn xoay
                if (showPills)
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 9,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.82),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: PlantixTheme.liquidGreenBorder
                              .withValues(alpha: 0.85),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:
                                PlantixTheme.primary.withValues(alpha: 0.08),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          for (var i = 0; i < 4; i++)
                            Expanded(
                              child: _StagePillItem(
                                label: stageLabels[i],
                                selected: i == _effectiveStageIndex,
                                onTap: () => _handleStagePillTap(i),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TurntableControlButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _TurntableControlButton({
    required this.tooltip,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(999),
            child: AnimatedContainer(
              duration: PlantixTheme.fastSpringDuration,
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: active
                    ? const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          PlantixTheme.liquidEmerald,
                          PlantixTheme.primary,
                        ],
                      )
                    : null,
                color: active ? null : Colors.white.withValues(alpha: 0.84),
                border: Border.all(
                  color: active
                      ? Colors.white.withValues(alpha: 0.42)
                      : PlantixTheme.liquidGreenBorder.withValues(alpha: 0.9),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: (active
                            ? PlantixTheme.liquidEmerald
                            : PlantixTheme.primary)
                        .withValues(alpha: active ? 0.24 : 0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                icon,
                size: 15.5,
                color: active ? Colors.white : PlantixTheme.primaryDark,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StagePillItem extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _StagePillItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: PlantixTheme.fastSpringDuration,
          curve: PlantixTheme.smoothCurve,
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5.5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: selected
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      PlantixTheme.liquidEmerald,
                      PlantixTheme.primary,
                    ],
                  )
                : null,
            boxShadow: selected
                ? [
                    BoxShadow(
                      color:
                          PlantixTheme.liquidEmerald.withValues(alpha: 0.26),
                      blurRadius: 7,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                  letterSpacing: -0.15,
                  color: selected ? Colors.white : PlantixTheme.primaryDark,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Crop3DTurntablePainter extends CustomPainter {
  final Crop3DArchetype archetype;
  final _TurntablePaintState state;
  final bool showPillsMargin;
  final bool disableAnimations;

  _Crop3DTurntablePainter({
    required this.archetype,
    required this.state,
    required this.showPillsMargin,
    required this.disableAnimations,
  }) : super(repaint: state);

  static const List<(double x, double y, double r, double speed, double phase)>
      _lightMotes = [
    (0.14, 0.26, 2.3, 0.20, 0.4),
    (0.26, 0.64, 1.8, 0.26, 1.5),
    (0.38, 0.20, 2.5, 0.17, 2.7),
    (0.64, 0.24, 2.1, 0.23, 3.8),
    (0.78, 0.56, 2.6, 0.19, 4.9),
    (0.86, 0.30, 1.9, 0.28, 0.9),
    (0.52, 0.14, 2.0, 0.21, 5.4),
    (0.20, 0.48, 1.6, 0.24, 2.1),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 8 || size.height <= 8) return;

    final w = size.width;
    final h = size.height;
    final t = state.timeSec;
    final yaw = state.yawRad;

    // Góc chiếu đèn studio xoay dịu quanh đỉnh sân khấu
    final lightAngle =
        -0.68 + (disableAnimations ? 0.0 : math.sin(t * 0.46) * 0.28);

    final cx = w * 0.5;
    final pedestalCenterY = showPillsMargin ? h * 0.68 : h * 0.74;
    final pedestalRx = (math.min(w * 0.26, h * 0.30)).clamp(22.0, 82.0);
    final pedestalRy = pedestalRx * 0.34;
    final planterHeight = (pedestalRx * 0.34).clamp(10.0, 24.0);

    // 1. Ánh đèn studio xoay dịu & vầng sáng diorama phía sau cây
    _paintStudioSpotlight(
      canvas: canvas,
      w: w,
      h: h,
      cx: cx,
      pedestalY: pedestalCenterY,
      lightAngle: lightAngle,
      yaw: yaw,
    );

    // 2. Đường gió lướt mảnh mượt mà đồng bộ với dao động lá
    _paintWindBreezeLines(canvas, w, h, t);

    // 3. Hạt sáng thực vật phía sau (back motes)
    _paintBotanicalMotes(canvas, w, h, t, frontLayer: false);

    // 4. Bóng nền mềm + cung xoay 360° mảnh + Bệ chậu đất nổi điêu khắc 3D xoay theo yaw
    _paintPlanterPedestal3D(
      canvas: canvas,
      cx: cx,
      cy: pedestalCenterY,
      rx: pedestalRx,
      ry: pedestalRy,
      planterHeight: planterHeight,
      yaw: yaw,
      lightAngle: lightAngle,
    );

    // 5. Mô hình cây trồng 3D xoay 360° theo góc yaw + giai đoạn sinh trưởng mượt
    final stageIdx = state.activeStageIndex.clamp(0, 3);
    final stageCode = _kTurntableStageCodes[stageIdx];
    final plantAnchor = Offset(cx, pedestalCenterY - pedestalRy * 0.22);

    // Chuẩn hóa kích thước theo chiều cao sân khấu & hình thái của từng loài trong 25 loài
    final baseUnit = math.min(w * 0.22, h * 0.255);
    final plantSize = (baseUnit *
            archetype.turntableScaleFactor *
            state.growthScale)
        .clamp(12.0, h * 0.40);

    final breezeSway = disableAnimations
        ? 0.06
        : (math.sin(t * 1.45) * 0.24 +
            math.sin(t * 2.75 + 0.8) * 0.10 +
            (state.angularVelocity * 0.06).clamp(-0.35, 0.35));

    Crop3DModelsRenderer.paintPlant(
      canvas: canvas,
      archetype: archetype,
      ctx: PlantRenderContext(
        anchor: plantAnchor,
        size: plantSize,
        stageCode: stageCode,
        timeSec: t,
        wind: WindSample3D(
          swayX: breezeSway,
          swayY: 0.0,
          gustIntensity: disableAnimations
              ? 0.08
              : (0.14 + 0.08 * math.sin(t * 1.1).abs()),
          rainDroop: 0.0,
        ),
        tapRipple: state.tapRipple,
        plantSeed: archetype.index * 11 + 5,
        shadowStrength: 0.92,
        leafWetness: 0.28,
        yawRad: yaw,
        turntableMode: true,
        bloomFactor: state.bloomFactor,
        fruitFactor: state.fruitFactor,
        lightAngleRad: lightAngle,
      ),
    );

    // 6. Hạt lấp lánh ăn mừng khi chuyển giai đoạn sinh trưởng
    if (!disableAnimations && state.shimmerProgress < 1.0) {
      _paintStageSparkleShimmer(
        canvas: canvas,
        origin: Offset(cx, plantAnchor.dy - plantSize * 0.72),
        radius: plantSize * 1.15,
        progress: state.shimmerProgress,
        seed: state.shimmerSeed,
      );
    }

    // 7. Hạt sáng thực vật tiền cảnh (front motes)
    _paintBotanicalMotes(canvas, w, h, t, frontLayer: true);
  }

  void _paintStudioSpotlight({
    required Canvas canvas,
    required double w,
    required double h,
    required double cx,
    required double pedestalY,
    required double lightAngle,
    required double yaw,
  }) {
    final beamCenterX = cx + math.cos(lightAngle) * w * 0.14;
    final beamOrigin = Offset(beamCenterX, -h * 0.08);
    final spotSpread = w * 0.36;

    // Tia sáng studio mềm chiếu chéo xuống bệ chậu
    final conePath = Path()
      ..moveTo(beamOrigin.dx - w * 0.10, beamOrigin.dy)
      ..lineTo(beamOrigin.dx + w * 0.10, beamOrigin.dy)
      ..lineTo(cx + spotSpread, pedestalY + h * 0.12)
      ..lineTo(cx - spotSpread, pedestalY + h * 0.12)
      ..close();

    canvas.drawPath(
      conePath,
      Paint()
        ..shader = ui.Gradient.linear(
          beamOrigin,
          Offset(cx, pedestalY + h * 0.10),
          [
            Colors.white.withValues(alpha: 0.34),
            PlantixTheme.liquidFoam.withValues(alpha: 0.16),
            Colors.transparent,
          ],
          const [0.0, 0.56, 1.0],
        ),
    );

    // Hào quang dịu sau tán cây giúp viền lá nổi bật 3D
    final haloCenter = Offset(
      cx + math.sin(yaw) * w * 0.03,
      pedestalY - h * 0.22,
    );
    final haloRadius = math.min(w, h) * 0.44;
    canvas.drawCircle(
      haloCenter,
      haloRadius,
      Paint()
        ..shader = ui.Gradient.radial(
          haloCenter,
          haloRadius,
          [
            Colors.white.withValues(alpha: 0.52),
            archetype.primaryGreen.withValues(alpha: 0.11),
            Colors.transparent,
          ],
          const [0.0, 0.54, 1.0],
        ),
    );
  }

  void _paintWindBreezeLines(Canvas canvas, double w, double h, double t) {
    final drift = disableAnimations ? 0.25 : (t * 0.18) % 1.0;
    for (var i = 0; i < 3; i++) {
      final frac = (drift + i * 0.34) % 1.0;
      final env = math.sin(frac * math.pi).clamp(0.0, 1.0);
      final alpha = 0.28 * env;
      if (alpha <= 0.01) continue;

      final startX = -w * 0.12 + frac * w * 1.06;
      final span = w * (0.24 + (i % 2) * 0.07);
      final baseY = h * (0.24 + i * 0.15) + math.sin(frac * math.pi * 2 + i) * 4;

      final path = Path()
        ..moveTo(startX, baseY)
        ..cubicTo(
          startX + span * 0.35,
          baseY - 7.0,
          startX + span * 0.70,
          baseY + 6.0,
          startX + span,
          baseY - 2.0,
        );

      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.25
          ..strokeCap = StrokeCap.round
          ..shader = ui.Gradient.linear(
            Offset(startX, baseY),
            Offset(startX + span, baseY),
            [
              Colors.white.withValues(alpha: 0.0),
              Colors.white.withValues(alpha: alpha),
              PlantixTheme.liquidJade.withValues(alpha: alpha * 0.65),
              Colors.white.withValues(alpha: 0.0),
            ],
            const [0.0, 0.32, 0.72, 1.0],
          ),
      );
    }
  }

  void _paintBotanicalMotes(
    Canvas canvas,
    double w,
    double h,
    double t, {
    required bool frontLayer,
  }) {
    final fillPaint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < _lightMotes.length; i++) {
      final isFront = i.isOdd;
      if (isFront != frontLayer) continue;

      final (mx, my, mr, speed, phase) = _lightMotes[i];
      final yNorm = disableAnimations
          ? my
          : (my - t * speed * 0.25) % 1.0;
      final wrappedY = yNorm < 0 ? yNorm + 1.0 : yNorm;
      final yPos = h * (0.12 + wrappedY * 0.70);
      final xPos = w * mx +
          math.sin((disableAnimations ? 0.0 : t * 1.25) + phase) * 6.0;

      final edgeFade =
          math.sin(wrappedY.clamp(0.0, 1.0) * math.pi).clamp(0.0, 1.0);
      final twinkle = disableAnimations
          ? 0.85
          : (0.65 + 0.35 * math.sin(t * 2.4 + phase));
      final alpha = ((frontLayer ? 0.54 : 0.34) * edgeFade * twinkle)
          .clamp(0.0, 0.75);
      if (alpha <= 0.02) continue;

      final center = Offset(xPos, yPos);
      fillPaint.color = (i % 3 == 0
              ? PlantixTheme.liquidFoam
              : (i % 3 == 1 ? Colors.white : PlantixTheme.liquidJade))
          .withValues(alpha: alpha);
      canvas.drawCircle(center, mr * (frontLayer ? 1.0 : 0.85), fillPaint);
    }
  }

  void _paintPlanterPedestal3D({
    required Canvas canvas,
    required double cx,
    required double cy,
    required double rx,
    required double ry,
    required double planterHeight,
    required double yaw,
    required double lightAngle,
  }) {
    final baseY = cy + planterHeight;
    final shadowShiftX = -math.cos(lightAngle) * rx * 0.16;

    // 1. Bóng nền mềm đa lớp dưới đáy bệ chậu
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + shadowShiftX, baseY + ry * 0.28),
        width: rx * 2.55,
        height: ry * 2.35,
      ),
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(cx + shadowShiftX, baseY + ry * 0.28),
          rx * 1.28,
          [
            const Color(0xFF0E3520).withValues(alpha: 0.24),
            const Color(0xFF0E3520).withValues(alpha: 0.08),
            Colors.transparent,
          ],
          const [0.0, 0.56, 1.0],
        ),
    );

    // 2. Vòng quỹ đạo xoay 360° mảnh xung quanh chân bệ
    final orbitRect = Rect.fromCenter(
      center: Offset(cx, baseY + ry * 0.14),
      width: rx * 2.42,
      height: ry * 2.18,
    );
    canvas.drawArc(
      orbitRect,
      0.16,
      math.pi - 0.32,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.25
        ..strokeCap = StrokeCap.round
        ..shader = ui.Gradient.linear(
          Offset(orbitRect.left, orbitRect.center.dy),
          Offset(orbitRect.right, orbitRect.center.dy),
          [
            PlantixTheme.primary.withValues(alpha: 0.04),
            PlantixTheme.liquidEmerald.withValues(alpha: 0.38),
            PlantixTheme.primary.withValues(alpha: 0.04),
          ],
          const [0.0, 0.5, 1.0],
        ),
    );

    // Chấm vị trí góc quay chạy dọc vòng cung quỹ đạo
    final markerTheta = yaw + math.pi * 0.5;
    final markerX = cx + math.cos(markerTheta) * rx * 1.21;
    final markerZ = math.sin(markerTheta);
    if (markerZ > -0.1) {
      final markerY = baseY + ry * 0.14 + markerZ * ry * 1.09;
      canvas.drawCircle(
        Offset(markerX, markerY),
        2.6,
        Paint()
          ..color = PlantixTheme.liquidEmerald
              .withValues(alpha: (0.45 + 0.55 * markerZ).clamp(0.0, 1.0)),
      );
    }

    // 3. Thân bệ chậu gốm-đất nung hình trụ vát nhẹ (sculpted 3D planter body)
    final bottomRx = rx * 0.86;
    final bottomRy = ry * 0.86;
    final bodyPath = Path()
      ..moveTo(cx - rx, cy)
      ..lineTo(cx - bottomRx, baseY)
      ..arcTo(
        Rect.fromCenter(
          center: Offset(cx, baseY),
          width: bottomRx * 2,
          height: bottomRy * 2,
        ),
        math.pi,
        -math.pi,
        false,
      )
      ..lineTo(cx + rx, cy)
      ..close();

    canvas.drawPath(
      bodyPath,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(cx - rx, cy),
          Offset(cx + rx, cy),
          const [
            Color(0xFF9C6944),
            Color(0xFFC58D62),
            Color(0xFFE0B187),
            Color(0xFFB57A4F),
            Color(0xFF7B4E2E),
          ],
          const [0.0, 0.22, 0.44, 0.72, 1.0],
        ),
    );

    // Các đường gân sáo dọc & khía chia độ quay thật theo `yaw` trên thân chậu
    const ribCount = 12;
    final ribPaint = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < ribCount; i++) {
      final theta = yaw + (i / ribCount) * math.pi * 2.0;
      final sinT = math.sin(theta);
      if (sinT <= 0.05) continue; // Chỉ vẽ nửa mặt trước của trụ 3D
      final cosT = math.cos(theta);
      final topX = cx + cosT * rx * 0.96;
      final topY = cy + sinT * ry * 0.96;
      final botX = cx + cosT * bottomRx * 0.96;
      final botY = baseY + sinT * bottomRy * 0.96;
      final isMajor = i % 3 == 0;
      ribPaint
        ..color = (isMajor
                ? const Color(0xFFFDE6C8)
                : const Color(0xFF5D381E))
            .withValues(alpha: (sinT * (isMajor ? 0.38 : 0.18)).clamp(0.0, 0.42))
        ..strokeWidth = isMajor ? 1.4 : 0.9;
      canvas.drawLine(Offset(topX, topY), Offset(botX, botY), ribPaint);
    }

    // Dải viền kính xanh ngọc tinh tế ôm cổ bệ chậu
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(cx, cy + planterHeight * 0.32),
        width: rx * 1.92,
        height: ry * 1.92,
      ),
      0.08,
      math.pi - 0.16,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = PlantixTheme.liquidJade.withValues(alpha: 0.46),
    );

    // 4. Vành miệng chậu bo tròn 3D (rim lip)
    final outerRimRect = Rect.fromCenter(
      center: Offset(cx, cy),
      width: rx * 2.06,
      height: ry * 2.06,
    );
    canvas.drawOval(
      outerRimRect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(outerRimRect.left, outerRimRect.top),
          Offset(outerRimRect.right, outerRimRect.bottom),
          const [
            Color(0xFFE7BD96),
            Color(0xFFC58A5E),
            Color(0xFF8A5835),
          ],
          const [0.0, 0.50, 1.0],
        ),
    );

    // 5. Mô đất trồng tơi xốp 3D nổi nhẹ bên trong vành chậu
    final soilRect = Rect.fromCenter(
      center: Offset(cx, cy + ry * 0.02),
      width: rx * 1.82,
      height: ry * 1.72,
    );
    canvas.drawOval(
      soilRect,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(cx - rx * 0.16, cy - ry * 0.16),
          rx * 0.98,
          const [
            Color(0xFF8B6240),
            Color(0xFF634229),
            Color(0xFF3E2818),
          ],
          const [0.0, 0.58, 1.0],
        ),
    );

    // Mô đất trung tâm nâng nhẹ quanh cổ rễ
    final moundRect = Rect.fromCenter(
      center: Offset(cx, cy - ry * 0.08),
      width: rx * 1.24,
      height: ry * 1.08,
    );
    canvas.drawOval(
      moundRect,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(cx - rx * 0.14, cy - ry * 0.22),
          rx * 0.68,
          const [
            Color(0xFF9A6E4B),
            Color(0xFF6D492D),
            Color(0xFF4B311D),
          ],
          const [0.0, 0.58, 1.0],
        ),
    );

    // 6. Hạt đất mùn & đá perlite trắng nhỏ xoay 360° thật trên mặt đất
    const pebbleCount = 12;
    final pebblePaint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < pebbleCount; i++) {
      final theta = yaw + i * 0.54 + (i % 3) * 0.19;
      final distFrac = 0.28 + ((i * 37) % 10) * 0.056;
      final px = cx + math.cos(theta) * rx * 0.78 * distFrac;
      final py = cy + math.sin(theta) * ry * 0.70 * distFrac;
      final isPerlite = i % 4 == 0;
      pebblePaint.color = isPerlite
          ? const Color(0xFFE7E2D8).withValues(alpha: 0.58)
          : (i.isEven
              ? const Color(0xFF3B2414).withValues(alpha: 0.55)
              : const Color(0xFFA77A52).withValues(alpha: 0.45));
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(px, py),
          width: isPerlite ? 3.2 : 4.2,
          height: isPerlite ? 2.0 : 2.5,
        ),
        pebblePaint,
      );
    }

    // 7. Vệt sáng thủy tinh cong trên mép trước vành chậu theo hướng đèn
    canvas.drawArc(
      outerRimRect,
      lightAngle - 0.55,
      1.15,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.48),
    );
  }

  /// Hiệu ứng lấp lánh ăn mừng nhỏ xinh khi chuyển giai đoạn sinh trưởng.
  void _paintStageSparkleShimmer({
    required Canvas canvas,
    required Offset origin,
    required double radius,
    required double progress,
    required int seed,
  }) {
    final eased = Curves.easeOutCubic.transform(progress);
    final fade = (1.0 - Curves.easeInQuad.transform(progress)).clamp(0.0, 1.0);
    if (fade <= 0.02) return;

    const count = 10;
    final starPaint = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < count; i++) {
      final angle = (i / count) * math.pi * 2.0 + seed * 0.75;
      final dist = radius * (0.28 + 0.78 * eased) * (0.75 + (i % 3) * 0.16);
      final lift = eased * radius * 0.34;
      final pos = Offset(
        origin.dx + math.cos(angle) * dist,
        origin.dy + math.sin(angle) * dist * 0.72 - lift,
      );
      final starR = (2.6 + (i % 3) * 1.1) * (0.6 + 0.5 * math.sin(progress * math.pi));
      final color = i % 3 == 0
          ? const Color(0xFFFDE047)
          : (i % 3 == 1 ? PlantixTheme.liquidJade : Colors.white);

      starPaint.color = color.withValues(alpha: (fade * 0.92).clamp(0.0, 1.0));

      // Ngôi sao 4 cánh lấp lánh
      final star = Path()
        ..moveTo(pos.dx, pos.dy - starR)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx + starR, pos.dy)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx, pos.dy + starR)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx - starR, pos.dy)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx, pos.dy - starR)
        ..close();
      canvas.drawPath(star, starPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _Crop3DTurntablePainter oldDelegate) {
    return oldDelegate.archetype != archetype ||
        oldDelegate.showPillsMargin != showPillsMargin ||
        oldDelegate.disableAnimations != disableAnimations;
  }
}
