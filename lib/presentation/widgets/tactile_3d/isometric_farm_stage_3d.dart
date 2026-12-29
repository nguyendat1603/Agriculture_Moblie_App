import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/farm_plot_models.dart';
import 'crop_3d_models.dart';
import 'weather_effects_3d.dart';

export 'crop_3d_models.dart';
export 'weather_effects_3d.dart';

/// Các góc nhìn đặt sẵn cho camera 3D của sân khấu vườn.
enum FarmCameraPreset {
  isometric('3D Góc nghiêng', math.pi * 0.25, 0.56, 1.0),
  elevated('Góc cao', math.pi * 0.25, 0.94, 0.96),
  closeup('Cận cảnh', math.pi * 0.16, 0.44, 1.32),
  sideOrbit('Xoay ngang', math.pi * 0.68, 0.54, 1.04);

  final String labelVi;
  final double yaw;
  final double pitch;
  final double zoom;

  const FarmCameraPreset(this.labelVi, this.yaw, this.pitch, this.zoom);

  FarmCameraPreset get next =>
      FarmCameraPreset.values[(index + 1) % FarmCameraPreset.values.length];
}

/// Thông số nông học tóm tắt hiển thị trên thẻ thanh tra luống cây 3D.
class FarmBedInspectorInfo {
  final int currentWeek;
  final int totalWeeks;
  final String stageLabelVi;
  final double idealPh;
  final double idealEc;

  const FarmBedInspectorInfo({
    required this.currentWeek,
    required this.totalWeeks,
    required this.stageLabelVi,
    required this.idealPh,
    required this.idealEc,
  });

  /// Giá trị mặc định giàu ý nghĩa khi sân khấu 3D chạy độc lập (không truyền `AgriLibraryController`).
  factory FarmBedInspectorInfo.fallbackForBed(FarmPlotBed bed) {
    final String stageLabel;
    final double progress;
    final double ec;
    switch (bed.stageCode) {
      case 'seedling':
        stageLabel = 'Cây con';
        progress = 0.25;
        ec = 1.0;
        break;
      case 'flowering':
        stageLabel = 'Ra hoa';
        progress = 0.75;
        ec = 1.8;
        break;
      case 'fruiting':
        stageLabel = 'Nuôi quả';
        progress = 1.0;
        ec = 2.1;
        break;
      case 'vegetative':
      default:
        stageLabel = 'Sinh trưởng';
        progress = 0.50;
        ec = 1.4;
        break;
    }
    final arch = Crop3DArchetype.fromCropId(bed.cropId);
    final totalWeeks = arch.hasDistinctFruitOrRoot ? 10 : 6;
    final currentWeek = (totalWeeks * progress).round().clamp(1, totalWeeks);
    final idealPh = arch == Crop3DArchetype.strawberry ? 5.8 : 6.2;
    return FarmBedInspectorInfo(
      currentWeek: currentWeek,
      totalWeeks: totalWeeks,
      stageLabelVi: stageLabel,
      idealPh: idealPh,
      idealEc: ec,
    );
  }
}

/// Dữ liệu sóng chạm đàn hồi lan tỏa trên luống cây khi người dùng chạm vào luống.
class _BedTapRipple {
  final int bedIndex;
  final double originU;
  final double originV;
  final double startTimeSec;

  const _BedTapRipple({
    required this.bedIndex,
    required this.originU,
    required this.originV,
    required this.startTimeSec,
  });
}

/// Trạng thái vẽ 60fps riêng biệt của sân khấu 3D (`ChangeNotifier` truyền thẳng vào
/// `CustomPainter.repaint`) để cập nhật gió, mưa, ánh sáng ngày/đêm, tưới phun sương,
/// sóng chạm và xoay camera mượt mà mà KHÔNG kích hoạt `setState` rebuild cây widget HUD mỗi khung hình.
class _StagePaintState extends ChangeNotifier {
  double timeSec = 0.0;
  double yaw = FarmCameraPreset.isometric.yaw;
  double pitch = FarmCameraPreset.isometric.pitch;
  double zoom = FarmCameraPreset.isometric.zoom;
  double weatherBlendT = 1.0;
  double dayPhaseBlendT = 1.0;
  double wateringIntensity = 0.0;
  _BedTapRipple? activeRipple;

  void markDirty() => notifyListeners();
}

/// Nhận diện cử chỉ xoay/nghiêng/thu phóng 3D ngay trong vùng sân khấu
/// để không bị `PageView` bên ngoài cướp thao tác xoay ngang, đồng thời
/// KHÔNG can thiệp bất kỳ thao tác vuốt nào bên ngoài khung sân khấu 3D.
class _StageOrbitScaleRecognizer extends ScaleGestureRecognizer {
  _StageOrbitScaleRecognizer({super.debugOwner});

  final Map<int, Offset> _pointerStarts = <int, Offset>{};
  int _activePointers = 0;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _pointerStarts[event.pointer] = event.position;
    _activePointers++;
    super.addAllowedPointer(event);
    if (_activePointers >= 2) {
      // Thu phóng 2 ngón bên trong sân khấu 3D: nhận cử chỉ ngay lập tức.
      resolve(GestureDisposition.accepted);
    }
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      final start = _pointerStarts[event.pointer];
      if (start != null && (event.position - start).distance > 12.0) {
        // Nhận cử chỉ xoay/nghiêng 3D ở ngưỡng 12px (sớm hơn PageView 18px)
        // chỉ trong phạm vi khung 3D; bên ngoài khung 3D PageView vẫn vuốt bình thường.
        resolve(GestureDisposition.accepted);
      }
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _pointerStarts.remove(event.pointer);
      _activePointers = math.max(0, _activePointers - 1);
    }
    super.handleEvent(event);
  }

  @override
  void dispose() {
    _pointerStarts.clear();
    _activePointers = 0;
    super.dispose();
  }
}

/// Sân khấu vườn 3D Isometric tương tác cao cấp cho mảnh vườn đang chọn:
/// - Camera 3D thật (xoay 360° yaw, nghiêng pitch, thu phóng zoom + nút góc nhìn mượt)
/// - Chu kỳ ngày/đêm 4 pha (Sáng / Trưa / Hoàng hôn / Đêm) với đèn sân vườn & đom đóm đêm
/// - Hiệu ứng tưới phun sương & nhỏ giọt trực tiếp trên luống + phản hồi nhún lá
/// - Luống đất nổi điêu khắc có viền gỗ/đá, rãnh đất tơi, dây tưới nhỏ giọt phát nhịp
/// - Đủ 25 mô hình thực vật 3D riêng biệt theo mật độ số cây thực tế & giai đoạn sinh trưởng
/// - Vật lý gió liên tục cho lá + con lắc tắt dần cho quả + sóng chạm đàn hồi khi chạm luống
/// - Hệ thống thời tiết 3D 8 chế độ đồng bộ cảm biến GPS & điều khiển mượt mà.
class IsometricFarmStage3D extends StatefulWidget {
  /// Số luống / loại cây trồng tối đa hiển thị đồng thời trên sân khấu 3D (lưới 3×3).
  static const int maxDisplayBeds = 9;

  final FarmPlot? plot;
  final bool wateringDone;
  final bool fertilizingDone;
  final bool isRaining;
  final FarmWeatherMode? weatherMode;
  final double? windSpeedKmh;
  final FarmDayPhase? dayPhase;
  final ValueChanged<FarmDayPhase>? onDayPhaseChanged;
  final bool isWatering;
  final int wateringPulseToken;
  final ValueChanged<bool>? onWateringChanged;
  final String? selectedBedId;
  final ValueChanged<FarmPlotBed?>? onBedSelected;
  final FarmBedInspectorInfo Function(FarmPlotBed bed)? bedInspectorResolver;
  final ValueChanged<FarmPlotBed>? onOpenBedDetail;
  final bool showCameraControls;
  final bool showWeatherBadge;
  final bool showDayPhaseControl;
  final bool showWateringControl;
  final bool showInlineBedInspector;
  final bool expandable;
  final double height;
  final double expandedHeight;
  final VoidCallback? onTap;

  const IsometricFarmStage3D({
    super.key,
    required this.plot,
    this.wateringDone = false,
    this.fertilizingDone = false,
    this.isRaining = false,
    this.weatherMode,
    this.windSpeedKmh,
    this.dayPhase,
    this.onDayPhaseChanged,
    this.isWatering = false,
    this.wateringPulseToken = 0,
    this.onWateringChanged,
    this.selectedBedId,
    this.onBedSelected,
    this.bedInspectorResolver,
    this.onOpenBedDetail,
    this.showCameraControls = true,
    this.showWeatherBadge = true,
    this.showDayPhaseControl = true,
    this.showWateringControl = true,
    this.showInlineBedInspector = true,
    this.expandable = true,
    this.height = 214.0,
    this.expandedHeight = 328.0,
    this.onTap,
  });

  @override
  State<IsometricFarmStage3D> createState() => _IsometricFarmStage3DState();
}

class _IsometricFarmStage3DState extends State<IsometricFarmStage3D>
    with TickerProviderStateMixin {
  late final Ticker _physicsTicker;
  late final AnimationController _cameraAnimController;
  late final AnimationController _weatherBlendController;
  late final AnimationController _dayPhaseBlendController;
  late final AnimationController _wateringPulseController;
  late final _StagePaintState _paintState;

  Duration _lastTick = Duration.zero;
  bool _disableAnimations = false;

  // Trạng thái preset camera 3D (chỉ rebuild HUD khi đổi preset / mở rộng / chọn luống)
  FarmCameraPreset _activePreset = FarmCameraPreset.isometric;

  // Nội suy chuyển camera mượt bằng spring/easeOutCubic
  double _fromYaw = FarmCameraPreset.isometric.yaw;
  double _fromPitch = FarmCameraPreset.isometric.pitch;
  double _fromZoom = FarmCameraPreset.isometric.zoom;
  double _targetYaw = FarmCameraPreset.isometric.yaw;
  double _targetPitch = FarmCameraPreset.isometric.pitch;
  double _targetZoom = FarmCameraPreset.isometric.zoom;

  // Cử chỉ chạm/kéo/zoom
  double _scaleStartZoom = 1.0;
  Offset _lastFocalPoint = Offset.zero;
  bool _isDragging = false;
  bool _isExpanded = false;

  // Chuyển mượt giữa các chế độ thời tiết
  late FarmWeatherMode _currentWeather;
  late FarmWeatherMode _previousWeather;

  // Chu kỳ ngày đêm 4 pha (null = Tự động theo DateTime.now().hour)
  FarmDayPhase? _manualDayPhase;
  late FarmDayPhase _currentDayPhase;
  late FarmDayPhase _previousDayPhase;

  // Trạng thái tưới phun sương trực tiếp (~4.5 giây)
  bool _isWateringBurstActive = false;

  // Luống đang chọn cục bộ
  String? _internalSelectedBedId;

  // Bộ đệm bố cục luống & vị trí cây 3D (chỉ tính lại khi danh sách luống thay đổi, tránh cấp phát mỗi khung hình 60fps)
  late List<_BedRectIso> _cachedBedRects;
  late List<List<_PlantPlacement3D>> _cachedPlantsByBed;

  FarmWeatherMode get _resolvedWeather =>
      widget.weatherMode ??
      (widget.isRaining ? FarmWeatherMode.rain : FarmWeatherMode.sunny);

  FarmDayPhase get _resolvedDayPhase =>
      widget.dayPhase ?? _manualDayPhase ?? FarmDayPhase.fromDateTime();

  bool get _isAutoDayPhase =>
      widget.dayPhase == null && _manualDayPhase == null;

  bool get _isWateringActive => widget.isWatering || _isWateringBurstActive;

  String? get _effectiveSelectedBedId =>
      widget.selectedBedId ?? _internalSelectedBedId;

  @override
  void initState() {
    super.initState();
    _currentWeather = _resolvedWeather;
    _previousWeather = _currentWeather;
    _currentDayPhase = _resolvedDayPhase;
    _previousDayPhase = _currentDayPhase;
    _paintState = _StagePaintState()
      ..wateringIntensity = widget.isWatering ? 1.0 : 0.0;
    _rebuildCachedLayout(widget.plot?.beds ?? const <FarmPlotBed>[]);

    _cameraAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    )..addListener(_onCameraAnimTick);

    _weatherBlendController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
      value: 1.0,
    )..addListener(_onWeatherBlendTick);

    _dayPhaseBlendController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
      value: 1.0,
    )..addListener(_onDayPhaseBlendTick);

    _wateringPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4500),
    )
      ..addListener(_onWateringPulseTick)
      ..addStatusListener(_onWateringPulseStatus);

    _physicsTicker = createTicker(_onPhysicsTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disable = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _disableAnimations = disable;
    _syncPhysicsTicker();
  }

  void _syncPhysicsTicker() {
    if (_disableAnimations) {
      if (_physicsTicker.isActive) {
        _physicsTicker.stop();
      }
      _lastTick = Duration.zero;
      _paintState.markDirty();
    } else if (!_physicsTicker.isActive) {
      _lastTick = Duration.zero;
      _physicsTicker.start();
    }
  }

  @override
  void didUpdateWidget(covariant IsometricFarmStage3D oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextWeather = _resolvedWeather;
    if (nextWeather != _currentWeather) {
      _previousWeather = _currentWeather;
      _currentWeather = nextWeather;
      if (_disableAnimations) {
        _weatherBlendController.value = 1.0;
        _paintState
          ..weatherBlendT = 1.0
          ..markDirty();
      } else {
        _paintState.weatherBlendT = 0.0;
        _weatherBlendController.forward(from: 0.0);
      }
    }

    final nextPhase = _resolvedDayPhase;
    if (nextPhase != _currentDayPhase) {
      _transitionDayPhaseTo(nextPhase);
    }

    if (widget.wateringPulseToken != oldWidget.wateringPulseToken) {
      _startWateringBurst();
    } else if (widget.isWatering != oldWidget.isWatering) {
      if (widget.isWatering) {
        _paintState
          ..wateringIntensity = 1.0
          ..markDirty();
      } else if (!_isWateringBurstActive) {
        _paintState
          ..wateringIntensity = 0.0
          ..markDirty();
      }
    }

    if (widget.selectedBedId != null &&
        widget.selectedBedId != oldWidget.selectedBedId) {
      _triggerRippleForBedId(widget.selectedBedId!);
    }
    if (widget.plot?.id != oldWidget.plot?.id) {
      _internalSelectedBedId = null;
      _paintState
        ..activeRipple = null
        ..markDirty();
    }
    final nextBeds = widget.plot?.beds ?? const <FarmPlotBed>[];
    final prevBeds = oldWidget.plot?.beds ?? const <FarmPlotBed>[];
    if (!_sameBedLayoutInput(prevBeds, nextBeds)) {
      _rebuildCachedLayout(nextBeds);
      _paintState.markDirty();
    }
  }

  void _rebuildCachedLayout(List<FarmPlotBed> beds) {
    _cachedBedRects = _computeBedLayout(beds);
    final totalBeds = _cachedBedRects.length;
    _cachedPlantsByBed = List<List<_PlantPlacement3D>>.generate(
      totalBeds,
      (idx) => _buildPlantPlacementsForBed(
        _cachedBedRects[idx],
        idx,
        totalBeds,
      ),
      growable: false,
    );
  }

  static bool _sameBedLayoutInput(
    List<FarmPlotBed> a,
    List<FarmPlotBed> b,
  ) {
    if (identical(a, b)) return true;
    final len = math.min(a.length, IsometricFarmStage3D.maxDisplayBeds);
    if (len != math.min(b.length, IsometricFarmStage3D.maxDisplayBeds)) {
      return false;
    }
    for (var i = 0; i < len; i++) {
      final ba = a[i];
      final bb = b[i];
      if (ba.id != bb.id ||
          ba.cropId != bb.cropId ||
          ba.stageCode != bb.stageCode ||
          ba.plantCount != bb.plantCount ||
          ba.companionCrops.length != bb.companionCrops.length) {
        return false;
      }
      for (var c = 0; c < ba.companionCrops.length; c++) {
        if (ba.companionCrops[c].cropId != bb.companionCrops[c].cropId ||
            ba.companionCrops[c].plantCount !=
                bb.companionCrops[c].plantCount ||
            ba.companionCrops[c].stageCode != bb.companionCrops[c].stageCode) {
          return false;
        }
      }
    }
    return true;
  }

  void _transitionDayPhaseTo(FarmDayPhase nextPhase) {
    _previousDayPhase = _currentDayPhase;
    _currentDayPhase = nextPhase;
    if (_disableAnimations) {
      _dayPhaseBlendController.value = 1.0;
      _paintState
        ..dayPhaseBlendT = 1.0
        ..markDirty();
    } else {
      _paintState.dayPhaseBlendT = 0.0;
      _dayPhaseBlendController.forward(from: 0.0);
    }
  }

  void _cycleDayPhase() {
    HapticFeedback.selectionClick();
    final FarmDayPhase? nextManual;
    if (_manualDayPhase == null) {
      nextManual = FarmDayPhase.morning;
    } else if (_manualDayPhase == FarmDayPhase.morning) {
      nextManual = FarmDayPhase.noon;
    } else if (_manualDayPhase == FarmDayPhase.noon) {
      nextManual = FarmDayPhase.sunset;
    } else if (_manualDayPhase == FarmDayPhase.sunset) {
      nextManual = FarmDayPhase.night;
    } else {
      nextManual = null; // Quay về Tự động
    }
    setState(() {
      _manualDayPhase = nextManual;
    });
    final resolved = _resolvedDayPhase;
    if (resolved != _currentDayPhase) {
      _transitionDayPhaseTo(resolved);
    }
    widget.onDayPhaseChanged?.call(resolved);
  }

  void _startWateringBurst() {
    if (_disableAnimations) {
      if (!_isWateringBurstActive) {
        setState(() => _isWateringBurstActive = true);
      }
      _paintState
        ..wateringIntensity = 1.0
        ..markDirty();
      widget.onWateringChanged?.call(true);
      return;
    }
    if (!_isWateringBurstActive) {
      setState(() => _isWateringBurstActive = true);
      widget.onWateringChanged?.call(true);
    }
    _wateringPulseController.forward(from: 0.0);
  }

  void _stopWateringBurst() {
    _wateringPulseController.stop();
    _wateringPulseController.value = 0.0;
    if (_isWateringBurstActive) {
      setState(() => _isWateringBurstActive = false);
      widget.onWateringChanged?.call(widget.isWatering);
    }
    _paintState
      ..wateringIntensity = widget.isWatering ? 1.0 : 0.0
      ..markDirty();
  }

  void _toggleWateringBurst() {
    HapticFeedback.lightImpact();
    if (_isWateringBurstActive) {
      _stopWateringBurst();
    } else {
      _startWateringBurst();
    }
  }

  void _onPhysicsTick(Duration elapsed) {
    if (!mounted || _disableAnimations) return;
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }
    final dt =
        ((elapsed - _lastTick).inMicroseconds / 1000000.0).clamp(0.0, 0.05);
    _lastTick = elapsed;
    _paintState.timeSec += dt;
    // Xóa ripple cũ sau khi tắt dần hoàn toàn (> 1.85 giây)
    final ripple = _paintState.activeRipple;
    if (ripple != null && (_paintState.timeSec - ripple.startTimeSec) > 1.85) {
      _paintState.activeRipple = null;
    }
    _paintState.markDirty();
  }

  void _onCameraAnimTick() {
    final t = Curves.easeOutCubic.transform(_cameraAnimController.value);
    _paintState
      ..yaw = _fromYaw + (_targetYaw - _fromYaw) * t
      ..pitch = _fromPitch + (_targetPitch - _fromPitch) * t
      ..zoom = _fromZoom + (_targetZoom - _fromZoom) * t
      ..markDirty();
  }

  void _onWeatherBlendTick() {
    _paintState
      ..weatherBlendT = _weatherBlendController.value
      ..markDirty();
  }

  void _onDayPhaseBlendTick() {
    _paintState
      ..dayPhaseBlendT =
          Curves.easeInOutCubic.transform(_dayPhaseBlendController.value)
      ..markDirty();
  }

  void _onWateringPulseTick() {
    if (widget.isWatering) {
      _paintState
        ..wateringIntensity = 1.0
        ..markDirty();
      return;
    }
    final v = _wateringPulseController.value;
    final double envelope;
    if (v <= 0.0) {
      envelope = 0.0;
    } else if (v < 0.08) {
      envelope = Curves.easeOutCubic.transform(v / 0.08);
    } else if (v <= 0.88) {
      envelope = 1.0;
    } else {
      envelope = Curves.easeInCubic.transform(((1.0 - v) / 0.12).clamp(0.0, 1.0));
    }
    _paintState
      ..wateringIntensity = envelope.clamp(0.0, 1.0)
      ..markDirty();
  }

  void _onWateringPulseStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed ||
        status == AnimationStatus.dismissed) {
      if (mounted && _isWateringBurstActive) {
        setState(() => _isWateringBurstActive = false);
        widget.onWateringChanged?.call(widget.isWatering);
      }
      _paintState
        ..wateringIntensity = widget.isWatering ? 1.0 : 0.0
        ..markDirty();
    }
  }

  void _animateCameraTo({
    required double yaw,
    required double pitch,
    required double zoom,
  }) {
    final clampedPitch = pitch.clamp(0.36, 1.08);
    final clampedZoom = zoom.clamp(0.76, 1.65);
    if (_disableAnimations) {
      _cameraAnimController.stop();
      _paintState
        ..yaw = yaw
        ..pitch = clampedPitch
        ..zoom = clampedZoom
        ..markDirty();
      return;
    }
    _fromYaw = _paintState.yaw;
    _fromPitch = _paintState.pitch;
    _fromZoom = _paintState.zoom;
    _targetYaw = yaw;
    _targetPitch = clampedPitch;
    _targetZoom = clampedZoom;
    _cameraAnimController.forward(from: 0.0);
  }

  void _cycleCameraPreset() {
    HapticFeedback.selectionClick();
    final next = _activePreset.next;
    setState(() => _activePreset = next);
    _animateCameraTo(yaw: next.yaw, pitch: next.pitch, zoom: next.zoom);
  }

  void _resetCamera() {
    HapticFeedback.lightImpact();
    setState(() => _activePreset = FarmCameraPreset.isometric);
    _animateCameraTo(
      yaw: FarmCameraPreset.isometric.yaw,
      pitch: FarmCameraPreset.isometric.pitch,
      zoom: FarmCameraPreset.isometric.zoom,
    );
  }

  void _stepZoom(double delta) {
    HapticFeedback.selectionClick();
    _animateCameraTo(
      yaw: _paintState.yaw,
      pitch: _paintState.pitch,
      zoom: (_paintState.zoom + delta).clamp(0.78, 1.62),
    );
  }

  void _toggleExpand() {
    HapticFeedback.selectionClick();
    setState(() => _isExpanded = !_isExpanded);
  }

  void _triggerRippleForBedId(String bedId) {
    final rects = _cachedBedRects;
    for (var i = 0; i < rects.length; i++) {
      if (rects[i].bed?.id == bedId) {
        _paintState
          ..activeRipple = _BedTapRipple(
            bedIndex: i,
            originU: (rects[i].u0 + rects[i].u1) * 0.5,
            originV: (rects[i].v0 + rects[i].v1) * 0.5,
            startTimeSec: _paintState.timeSec,
          )
          ..markDirty();
        return;
      }
    }
  }

  void _handleStageTapUp(TapUpDetails details, Size stageSize) {
    final rects = _cachedBedRects;
    final bedCount = rects.length;
    final bedH = _bedHeightForCount(bedCount);
    final proj = _StageCameraProjection.fromSize(
      size: stageSize,
      yaw: _paintState.yaw,
      pitch: _paintState.pitch,
      zoom: _paintState.zoom,
      bedCount: bedCount,
    );

    // Hit-test các luống từ gần đến xa (ngược thứ tự vẽ) — hỗ trợ đủ 1..9 luống
    final sorted = List<int>.generate(rects.length, (i) => i)
      ..sort(
        (a, b) => proj
            .depthOf(rects[b].centerU, rects[b].centerV)
            .compareTo(proj.depthOf(rects[a].centerU, rects[a].centerV)),
      );

    int? hitIndex;
    for (final idx in sorted) {
      final r = rects[idx];
      final topPoly = [
        proj.project(r.u0, r.v0, bedH),
        proj.project(r.u1, r.v0, bedH),
        proj.project(r.u1, r.v1, bedH),
        proj.project(r.u0, r.v1, bedH),
      ];
      if (_pointInConvexQuad(details.localPosition, topPoly)) {
        hitIndex = idx;
        break;
      }
    }

    // Nếu người dùng chạm vào thành gỗ/đá bên dưới mặt luống, vẫn nhận diện chính xác luống đó
    if (hitIndex == null) {
      for (final idx in sorted) {
        final r = rects[idx];
        final basePoly = [
          proj.project(r.u0, r.v0, 0.0),
          proj.project(r.u1, r.v0, 0.0),
          proj.project(r.u1, r.v1, 0.0),
          proj.project(r.u0, r.v1, 0.0),
        ];
        if (_pointInConvexQuad(details.localPosition, basePoly)) {
          hitIndex = idx;
          break;
        }
      }
    }

    if (hitIndex != null) {
      final r = rects[hitIndex];
      HapticFeedback.lightImpact();
      final tappedBed = r.bed;
      _paintState
        ..activeRipple = _BedTapRipple(
          bedIndex: hitIndex,
          originU: r.centerU,
          originV: r.centerV,
          startTimeSec: _paintState.timeSec,
        )
        ..markDirty();
      if (tappedBed != null) {
        final nextSelected =
            _effectiveSelectedBedId == tappedBed.id ? null : tappedBed;
        setState(() {
          _internalSelectedBedId = nextSelected?.id;
        });
        widget.onBedSelected?.call(nextSelected);
      } else {
        widget.onBedSelected?.call(null);
      }
      widget.onTap?.call();
      return;
    }

    // Chạm ra vùng cỏ: bỏ chọn luống nếu đang chọn
    if (_effectiveSelectedBedId != null) {
      setState(() => _internalSelectedBedId = null);
      widget.onBedSelected?.call(null);
    }
    widget.onTap?.call();
  }

  bool _pointInConvexQuad(Offset p, List<Offset> q) {
    bool? sign;
    for (var i = 0; i < 4; i++) {
      final a = q[i];
      final b = q[(i + 1) % 4];
      final cross = (b.dx - a.dx) * (p.dy - a.dy) - (b.dy - a.dy) * (p.dx - a.dx);
      if (cross.abs() < 1e-4) continue;
      final pos = cross > 0;
      if (sign == null) {
        sign = pos;
      } else if (sign != pos) {
        return false;
      }
    }
    return true;
  }

  FarmPlotBed? _findSelectedBed() {
    final id = _effectiveSelectedBedId;
    if (id == null) return null;
    for (final bed in widget.plot?.beds ?? const <FarmPlotBed>[]) {
      if (bed.id == id) return bed;
    }
    return null;
  }

  @override
  void dispose() {
    _physicsTicker.dispose();
    _cameraAnimController.removeListener(_onCameraAnimTick);
    _cameraAnimController.dispose();
    _weatherBlendController.removeListener(_onWeatherBlendTick);
    _weatherBlendController.dispose();
    _dayPhaseBlendController.removeListener(_onDayPhaseBlendTick);
    _dayPhaseBlendController.dispose();
    _wateringPulseController.removeListener(_onWateringPulseTick);
    _wateringPulseController.removeStatusListener(_onWateringPulseStatus);
    _wateringPulseController.dispose();
    _paintState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final beds = widget.plot?.beds ?? const <FarmPlotBed>[];
    final selectedBed = _findSelectedBed();
    final targetHeight = _isExpanded ? widget.expandedHeight : widget.height;
    final weather = _currentWeather;
    final dayPhase = _currentDayPhase;
    final isDarkHud = weather.isDarkSky || dayPhase.isDarkAtmosphere;
    final effectiveWind = widget.windSpeedKmh ?? weather.defaultWindKmh;
    final dayPhasePillLabel = _isAutoDayPhase ? 'Tự động' : dayPhase.labelVi;

    return AnimatedContainer(
      duration: disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
      width: double.infinity,
      height: targetHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stageSize = Size(constraints.maxWidth, constraints.maxHeight);
          return Stack(
            fit: StackFit.expand,
            children: [
              // 1. Vùng tương tác 3D khép kín (chỉ bắt cử chỉ xoay/zoom trong sân khấu)
              MouseRegion(
                cursor: _isDragging
                    ? SystemMouseCursors.grabbing
                    : SystemMouseCursors.grab,
                child: RawGestureDetector(
                  behavior: HitTestBehavior.opaque,
                  gestures: <Type, GestureRecognizerFactory>{
                    _StageOrbitScaleRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                            _StageOrbitScaleRecognizer>(
                      () => _StageOrbitScaleRecognizer(debugOwner: this),
                      (_StageOrbitScaleRecognizer instance) {
                        instance
                          ..onStart = (details) {
                            if (_cameraAnimController.isAnimating) {
                              _cameraAnimController.stop();
                            }
                            _scaleStartZoom = _paintState.zoom;
                            _lastFocalPoint = details.localFocalPoint;
                            setState(() => _isDragging = true);
                          }
                          ..onUpdate = (details) {
                            final delta =
                                details.localFocalPoint - _lastFocalPoint;
                            _lastFocalPoint = details.localFocalPoint;
                            _paintState.yaw += delta.dx * 0.0105;
                            _paintState.pitch =
                                (_paintState.pitch + delta.dy * 0.0068)
                                    .clamp(0.36, 1.08);
                            if ((details.scale - 1.0).abs() > 0.015) {
                              _paintState.zoom =
                                  (_scaleStartZoom * details.scale)
                                      .clamp(0.76, 1.65);
                            }
                            _paintState.markDirty();
                          }
                          ..onEnd = (_) {
                            setState(() => _isDragging = false);
                          };
                      },
                    ),
                    TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<
                        TapGestureRecognizer>(
                      () => TapGestureRecognizer(debugOwner: this),
                      (TapGestureRecognizer instance) {
                        instance.onTapUp =
                            (details) => _handleStageTapUp(details, stageSize);
                      },
                    ),
                    DoubleTapGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                            DoubleTapGestureRecognizer>(
                      () => DoubleTapGestureRecognizer(debugOwner: this),
                      (DoubleTapGestureRecognizer instance) {
                        instance.onDoubleTap = _resetCamera;
                      },
                    ),
                  },
                  child: RepaintBoundary(
                    child: CustomPaint(
                      isComplex: true,
                      willChange: !disableAnimations,
                      painter: _IsometricFarmDioramaPainter(
                        paintState: _paintState,
                        disableAnimations: disableAnimations,
                        beds: beds,
                        bedRects: _cachedBedRects,
                        plantsByBed: _cachedPlantsByBed,
                        wateringDone: widget.wateringDone,
                        fertilizingDone: widget.fertilizingDone,
                        weatherMode: weather,
                        previousWeatherMode: _previousWeather,
                        dayPhase: dayPhase,
                        previousDayPhase: _previousDayPhase,
                        windSpeedKmh: effectiveWind,
                        selectedBedId: _effectiveSelectedBedId,
                      ),
                      size: Size.infinite,
                    ),
                  ),
                ),
              ),

              // 2. Thanh HUD trên: huy hiệu thời tiết-gió (trái) + điều khiển góc nhìn (phải), không chồng lấn
              if (widget.showWeatherBadge || widget.showCameraControls)
                Positioned(
                  top: 8,
                  left: 8,
                  right: 8,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      if (widget.showWeatherBadge)
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: IgnorePointer(
                              child: _StageGlassBadge(
                                icon: weather.icon,
                                iconColor: isDarkHud
                                    ? const Color(0xFFBAE6FD)
                                    : weather.accentColor,
                                darkSurface: isDarkHud,
                                label:
                                    '${weather.shortLabelVi} · ${effectiveWind.toStringAsFixed(0)} km/h',
                              ),
                            ),
                          ),
                        )
                      else
                        const Spacer(),
                      if (widget.showCameraControls) ...[
                        const SizedBox(width: 6),
                        SilkySpringIconButton(
                          icon: Icons.threed_rotation_rounded,
                          tooltip: 'Đổi góc nhìn (${_activePreset.labelVi})',
                          darkGlass: isDarkHud,
                          size: 28,
                          onPressed: _cycleCameraPreset,
                        ),
                        const SizedBox(width: 4),
                        SilkySpringIconButton(
                          icon: Icons.my_location_rounded,
                          tooltip: 'Đặt lại góc 3D',
                          darkGlass: isDarkHud,
                          size: 28,
                          onPressed: _resetCamera,
                        ),
                        if (widget.expandable) ...[
                          const SizedBox(width: 4),
                          SilkySpringIconButton(
                            icon: _isExpanded
                                ? Icons.close_fullscreen_rounded
                                : Icons.open_in_full_rounded,
                            tooltip: _isExpanded
                                ? 'Thu gọn sân khấu 3D'
                                : 'Mở rộng sân khấu 3D',
                            darkGlass: isDarkHud,
                            size: 28,
                            onPressed: _toggleExpand,
                          ),
                        ],
                      ],
                    ],
                  ),
                ),

              // 2.5. Cụm HUD phụ bên trái: chu kỳ Ngày/Đêm + nút tưới phun sương trực tiếp (gọn, không chồng lấn)
              if (widget.showDayPhaseControl || widget.showWateringControl)
                Positioned(
                  top: 40,
                  left: 8,
                  right: 44,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.showDayPhaseControl)
                          _DayPhaseCyclePill(
                            key: const Key('stage_day_phase_pill'),
                            phase: dayPhase,
                            label: dayPhasePillLabel,
                            isAuto: _isAutoDayPhase,
                            darkSurface: isDarkHud,
                            onTap: _cycleDayPhase,
                          ),
                        if (widget.showDayPhaseControl &&
                            widget.showWateringControl)
                          const SizedBox(width: 5),
                        if (widget.showWateringControl)
                          _WateringHudButton(
                            key: const Key('stage_watering_button'),
                            active: _isWateringActive,
                            darkGlass: isDarkHud,
                            onPressed: _toggleWateringBurst,
                          ),
                      ],
                    ),
                  ),
                ),

              // 3. Cụm thu phóng (+/-) gọn gàng dọc cạnh phải (không cản tầm nhìn giữa sân khấu)
              if (widget.showCameraControls)
                Positioned(
                  top: 42,
                  right: 8,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SilkySpringIconButton(
                        icon: Icons.add_rounded,
                        tooltip: 'Phóng to 3D',
                        darkGlass: isDarkHud,
                        size: 28,
                        onPressed: () => _stepZoom(0.18),
                      ),
                      const SizedBox(height: 4),
                      SilkySpringIconButton(
                        icon: Icons.remove_rounded,
                        tooltip: 'Thu nhỏ 3D',
                        darkGlass: isDarkHud,
                        size: 28,
                        onPressed: () => _stepZoom(-0.18),
                      ),
                    ],
                  ),
                ),

              // 4. Thẻ thanh tra luống nổi (khi sân khấu hiển thị độc lập)
              if (widget.showInlineBedInspector && selectedBed != null)
                Positioned(
                  left: 8,
                  right: 8,
                  bottom: 34,
                  child: FarmBedInspectorCard(
                    bed: selectedBed,
                    info: widget.bedInspectorResolver?.call(selectedBed) ??
                        FarmBedInspectorInfo.fallbackForBed(selectedBed),
                    darkGlass: isDarkHud,
                    compact: true,
                    onOpenDetail: widget.onOpenBedDetail != null
                        ? () => widget.onOpenBedDetail!(selectedBed)
                        : null,
                    onClose: () {
                      setState(() => _internalSelectedBedId = null);
                      widget.onBedSelected?.call(null);
                    },
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

// =============================================================================
// 3D CAMERA PROJECTION & GEOMETRY HELPERS
// =============================================================================

const double _bedHeight = 0.175;

double _islandExtentForCount(int bedCount) => bedCount >= 7 ? 1.08 : 1.0;

double _bedHeightForCount(int bedCount) =>
    bedCount >= 7 ? 0.155 : _bedHeight;

class _StageCameraProjection {
  final double cx;
  final double cy;
  final double scale;
  final double cosYaw;
  final double sinYaw;
  final double sinPitch;
  final double cosPitch;

  const _StageCameraProjection({
    required this.cx,
    required this.cy,
    required this.scale,
    required this.cosYaw,
    required this.sinYaw,
    required this.sinPitch,
    required this.cosPitch,
  });

  factory _StageCameraProjection.fromSize({
    required Size size,
    required double yaw,
    required double pitch,
    required double zoom,
    int bedCount = 2,
  }) {
    // Tự động giãn nhẹ khung hình camera khi có 7–9 luống để toàn bộ đảo 3×3 nằm gọn đẹp, không chạm HUD
    final autoFitScale = bedCount >= 7 ? 0.90 : 1.0;
    final cyRatio = bedCount >= 7 ? 0.565 : 0.56;
    final baseScale = math.min(size.width * 0.34, size.height * 0.68) *
        zoom *
        autoFitScale;
    return _StageCameraProjection(
      cx: size.width * 0.50,
      cy: size.height * cyRatio,
      scale: baseScale,
      cosYaw: math.cos(yaw),
      sinYaw: math.sin(yaw),
      sinPitch: math.sin(pitch),
      cosPitch: math.cos(pitch),
    );
  }

  /// Chiếu điểm 3D `(u, v, z)` (với `z > 0` hướng lên) sang tọa độ màn hình 2D.
  Offset project(double u, double v, [double z = 0.0]) {
    final rx = u * cosYaw - v * sinYaw;
    final ry = u * sinYaw + v * cosYaw;
    return Offset(
      cx + rx * scale,
      cy + ry * sinPitch * scale - z * cosPitch * scale,
    );
  }

  /// Độ sâu về phía camera (giá trị lớn hơn = gần người xem hơn).
  double depthOf(double u, double v) => u * sinYaw + v * cosYaw;
}

class _BedRectIso {
  final double u0;
  final double u1;
  final double v0;
  final double v1;
  final FarmPlotBed? bed;

  const _BedRectIso({
    required this.u0,
    required this.u1,
    required this.v0,
    required this.v1,
    this.bed,
  });

  double get centerU => (u0 + u1) * 0.5;
  double get centerV => (v0 + v1) * 0.5;
}

List<_BedRectIso> _computeBedLayout(List<FarmPlotBed> sourceBeds) {
  final visible = sourceBeds.take(IsometricFarmStage3D.maxDisplayBeds).toList();
  final count = visible.isEmpty ? 2 : visible.length;
  FarmPlotBed? bedAt(int index) => index < visible.length ? visible[index] : null;

  switch (count) {
    case 1:
      // 1 luống: 1 luống rộng nằm cân giữa đảo
      return [
        _BedRectIso(u0: -0.64, u1: 0.64, v0: -0.52, v1: 0.52, bed: bedAt(0)),
      ];
    case 2:
      // 2 luống: 2 luống song song rộng rãi
      return [
        _BedRectIso(u0: -0.70, u1: 0.70, v0: -0.66, v1: -0.09, bed: bedAt(0)),
        _BedRectIso(u0: -0.70, u1: 0.70, v0: 0.09, v1: 0.66, bed: bedAt(1)),
      ];
    case 3:
      // 3 luống: 3 luống song song đều nhau
      return [
        _BedRectIso(u0: -0.72, u1: 0.72, v0: -0.76, v1: -0.32, bed: bedAt(0)),
        _BedRectIso(u0: -0.72, u1: 0.72, v0: -0.22, v1: 0.22, bed: bedAt(1)),
        _BedRectIso(u0: -0.72, u1: 0.72, v0: 0.32, v1: 0.76, bed: bedAt(2)),
      ];
    case 4:
      // 4 luống: lưới 2×2 cân đối
      return [
        _BedRectIso(u0: -0.73, u1: -0.08, v0: -0.73, v1: -0.08, bed: bedAt(0)),
        _BedRectIso(u0: 0.08, u1: 0.73, v0: -0.73, v1: -0.08, bed: bedAt(1)),
        _BedRectIso(u0: -0.73, u1: -0.08, v0: 0.08, v1: 0.73, bed: bedAt(2)),
        _BedRectIso(u0: 0.08, u1: 0.73, v0: 0.08, v1: 0.73, bed: bedAt(3)),
      ];
    case 5:
      // 5 luống: 2 luống hàng sau + 3 luống hàng trước
      return [
        _BedRectIso(u0: -0.78, u1: -0.08, v0: -0.72, v1: -0.10, bed: bedAt(0)),
        _BedRectIso(u0: 0.08, u1: 0.78, v0: -0.72, v1: -0.10, bed: bedAt(1)),
        _BedRectIso(u0: -0.80, u1: -0.32, v0: 0.08, v1: 0.72, bed: bedAt(2)),
        _BedRectIso(u0: -0.24, u1: 0.24, v0: 0.08, v1: 0.72, bed: bedAt(3)),
        _BedRectIso(u0: 0.32, u1: 0.80, v0: 0.08, v1: 0.72, bed: bedAt(4)),
      ];
    case 6:
      // 6 luống: lưới 2×3 gọn gàng
      return [
        _BedRectIso(u0: -0.75, u1: -0.08, v0: -0.76, v1: -0.32, bed: bedAt(0)),
        _BedRectIso(u0: 0.08, u1: 0.75, v0: -0.76, v1: -0.32, bed: bedAt(1)),
        _BedRectIso(u0: -0.75, u1: -0.08, v0: -0.22, v1: 0.22, bed: bedAt(2)),
        _BedRectIso(u0: 0.08, u1: 0.75, v0: -0.22, v1: 0.22, bed: bedAt(3)),
        _BedRectIso(u0: -0.75, u1: -0.08, v0: 0.32, v1: 0.76, bed: bedAt(4)),
        _BedRectIso(u0: 0.08, u1: 0.75, v0: 0.32, v1: 0.76, bed: bedAt(5)),
      ];
    case 7:
      // 7 luống: 3 + 2 + 2 trên đảo mở rộng với lối cỏ sắc nét
      return [
        _BedRectIso(u0: -0.88, u1: -0.38, v0: -0.88, v1: -0.38, bed: bedAt(0)),
        _BedRectIso(u0: -0.25, u1: 0.25, v0: -0.88, v1: -0.38, bed: bedAt(1)),
        _BedRectIso(u0: 0.38, u1: 0.88, v0: -0.88, v1: -0.38, bed: bedAt(2)),
        _BedRectIso(u0: -0.88, u1: -0.07, v0: -0.25, v1: 0.25, bed: bedAt(3)),
        _BedRectIso(u0: 0.07, u1: 0.88, v0: -0.25, v1: 0.25, bed: bedAt(4)),
        _BedRectIso(u0: -0.88, u1: -0.07, v0: 0.38, v1: 0.88, bed: bedAt(5)),
        _BedRectIso(u0: 0.07, u1: 0.88, v0: 0.38, v1: 0.88, bed: bedAt(6)),
      ];
    case 8:
      // 8 luống: 3 + 3 + 2 trên đảo mở rộng với lối cỏ & đường ống tưới 3 hàng
      return [
        _BedRectIso(u0: -0.88, u1: -0.38, v0: -0.88, v1: -0.38, bed: bedAt(0)),
        _BedRectIso(u0: -0.25, u1: 0.25, v0: -0.88, v1: -0.38, bed: bedAt(1)),
        _BedRectIso(u0: 0.38, u1: 0.88, v0: -0.88, v1: -0.38, bed: bedAt(2)),
        _BedRectIso(u0: -0.88, u1: -0.38, v0: -0.25, v1: 0.25, bed: bedAt(3)),
        _BedRectIso(u0: -0.25, u1: 0.25, v0: -0.25, v1: 0.25, bed: bedAt(4)),
        _BedRectIso(u0: 0.38, u1: 0.88, v0: -0.25, v1: 0.25, bed: bedAt(5)),
        _BedRectIso(u0: -0.88, u1: -0.07, v0: 0.38, v1: 0.88, bed: bedAt(6)),
        _BedRectIso(u0: 0.07, u1: 0.88, v0: 0.38, v1: 0.88, bed: bedAt(7)),
      ];
    default:
      // 9 luống (MAX): lưới 3×3 điêu khắc hoàn chỉnh với lối đi cỏ & ống phân phối 3 hàng
      return [
        _BedRectIso(u0: -0.88, u1: -0.38, v0: -0.88, v1: -0.38, bed: bedAt(0)),
        _BedRectIso(u0: -0.25, u1: 0.25, v0: -0.88, v1: -0.38, bed: bedAt(1)),
        _BedRectIso(u0: 0.38, u1: 0.88, v0: -0.88, v1: -0.38, bed: bedAt(2)),
        _BedRectIso(u0: -0.88, u1: -0.38, v0: -0.25, v1: 0.25, bed: bedAt(3)),
        _BedRectIso(u0: -0.25, u1: 0.25, v0: -0.25, v1: 0.25, bed: bedAt(4)),
        _BedRectIso(u0: 0.38, u1: 0.88, v0: -0.25, v1: 0.25, bed: bedAt(5)),
        _BedRectIso(u0: -0.88, u1: -0.38, v0: 0.38, v1: 0.88, bed: bedAt(6)),
        _BedRectIso(u0: -0.25, u1: 0.25, v0: 0.38, v1: 0.88, bed: bedAt(7)),
        _BedRectIso(u0: 0.38, u1: 0.88, v0: 0.38, v1: 0.88, bed: bedAt(8)),
      ];
  }
}

class _PlantPlacement3D {
  final double u;
  final double v;
  final Crop3DArchetype archetype;
  final String stageCode;
  final double sizeScale;
  final int seed;
  final int bedIndex;

  const _PlantPlacement3D({
    required this.u,
    required this.v,
    required this.archetype,
    required this.stageCode,
    required this.sizeScale,
    required this.seed,
    required this.bedIndex,
  });
}

double _stageScaleForCode(String stageCode) {
  switch (stageCode) {
    case 'seedling':
      return 0.72;
    case 'vegetative':
      return 0.94;
    case 'flowering':
      return 1.02;
    case 'fruiting':
      return 1.10;
    default:
      return 0.96;
  }
}

/// Tính số lượng & bố trí cây trồng trên luống phản ánh trung thực mật độ `totalPlantsInBed`,
/// tỷ lệ xen canh `companionCrops` và tự động co giãn số cây/luống khi có 7–9 luống để giữ 60fps.
List<_PlantPlacement3D> _buildPlantPlacementsForBed(
  _BedRectIso rect,
  int bedIndex,
  int totalBeds,
) {
  final bed = rect.bed;
  final primaryArch = bed != null
      ? Crop3DArchetype.fromCropId(bed.cropId)
      : (bedIndex.isEven ? Crop3DArchetype.tomato : Crop3DArchetype.lettuce);
  final primaryStage = bed?.stageCode ?? 'fruiting';

  // 1. Ánh xạ số cây thực tế -> mật độ thị giác co giãn thích ứng theo tổng số luống (1..9)
  final totalRealPlants = bed?.totalPlantsInBed ?? 120;
  final int targetVisualCount;
  if (totalBeds >= 7) {
    // 7–9 luống: 3–4 cây điêu khắc mỗi luống (~27–36 cây toàn vườn 9 luống) để siêu mượt trên Android
    if (totalRealPlants <= 1) {
      targetVisualCount = 1;
    } else if (totalRealPlants <= 10) {
      targetVisualCount = 2;
    } else if (totalRealPlants <= 120) {
      targetVisualCount = 3;
    } else {
      targetVisualCount = 4;
    }
  } else if (totalBeds >= 5) {
    if (totalRealPlants <= 2) {
      targetVisualCount = totalRealPlants.clamp(1, 2);
    } else if (totalRealPlants <= 20) {
      targetVisualCount = 3;
    } else if (totalRealPlants <= 140) {
      targetVisualCount = 4;
    } else {
      targetVisualCount = 5;
    }
  } else if (totalBeds >= 3) {
    if (totalRealPlants <= 3) {
      targetVisualCount = totalRealPlants.clamp(1, 3);
    } else if (totalRealPlants <= 25) {
      targetVisualCount = 4;
    } else if (totalRealPlants <= 160) {
      targetVisualCount = 5;
    } else if (totalRealPlants <= 500) {
      targetVisualCount = 6;
    } else {
      targetVisualCount = 7;
    }
  } else {
    if (totalRealPlants <= 4) {
      targetVisualCount = totalRealPlants.clamp(1, 4);
    } else if (totalRealPlants <= 12) {
      targetVisualCount = 5;
    } else if (totalRealPlants <= 40) {
      targetVisualCount = 6;
    } else if (totalRealPlants <= 140) {
      targetVisualCount = 8;
    } else if (totalRealPlants <= 450) {
      targetVisualCount = 10;
    } else {
      targetVisualCount = 12;
    }
  }

  final inset = totalBeds >= 7 ? 0.08 : 0.10;
  final uSpan = math.max(0.18, (rect.u1 - rect.u0) - inset * 2.0);
  final vSpan = math.max(0.18, (rect.v1 - rect.v0) - inset * 2.0);
  final aspect = (uSpan / vSpan).clamp(0.65, 3.2);

  // Tính tỷ lệ cây xen canh (nếu có)
  final hasCompanion = bed != null && bed.companionCrops.isNotEmpty;
  final companion = hasCompanion ? bed.companionCrops.first : null;
  final companionArch = companion != null
      ? Crop3DArchetype.fromCropId(companion.cropId)
      : null;
  final companionRatio = (companion != null && totalRealPlants > 0)
      ? (companion.plantCount / totalRealPlants).clamp(0.18, 0.55)
      : 0.0;

  // Bố cục tam giác cân 3 cây cho luống vuông gọn trong lưới 3×3
  if (targetVisualCount == 3 && aspect < 1.38) {
    const triCoords = <(double uF, double vF)>[
      (0.28, 0.28),
      (0.74, 0.30),
      (0.50, 0.74),
    ];
    final placements = <_PlantPlacement3D>[];
    for (var i = 0; i < 3; i++) {
      final isComp = companionArch != null && i == 2;
      final arch = isComp ? companionArch : primaryArch;
      final stage = isComp ? (companion?.stageCode ?? 'vegetative') : primaryStage;
      final seed = bedIndex * 31 + i * 13 + arch.index * 5;
      final microVar = 0.92 + ((seed % 5) * 0.035);
      placements.add(
        _PlantPlacement3D(
          u: rect.u0 + inset + uSpan * triCoords[i].$1,
          v: rect.v0 + inset + vSpan * triCoords[i].$2,
          archetype: arch,
          stageCode: stage,
          sizeScale: _stageScaleForCode(stage) *
              microVar *
              (isComp ? 0.88 : 1.0) *
              arch.canopyWidthFactor,
          seed: seed,
          bedIndex: bedIndex,
        ),
      );
    }
    return placements;
  }

  int rows = math.max(1, math.sqrt(targetVisualCount / aspect).round());
  rows = rows.clamp(1, vSpan > 0.42 ? 3 : 2);
  final cols = (targetVisualCount / rows).ceil().clamp(1, 6);
  final totalSlots = math.min(rows * cols, math.max(targetVisualCount, rows));

  final companionSlotBudget =
      hasCompanion ? math.max(1, (totalSlots * companionRatio).round()) : 0;

  final placements = <_PlantPlacement3D>[];
  var placed = 0;
  var companionsPlaced = 0;

  for (var r = 0; r < rows && placed < totalSlots; r++) {
    for (var c = 0; c < cols && placed < totalSlots; c++) {
      final uFrac = cols == 1 ? 0.5 : (c + 0.5) / cols;
      final vFrac = rows == 1 ? 0.5 : (r + 0.5) / rows;

      // Xếp so le nhẹ giữa các hàng cho dáng vườn hữu cơ tự nhiên
      final staggerU = (rows > 1 && r.isOdd) ? (0.14 / cols) : 0.0;
      final pu = rect.u0 + inset + uSpan * (uFrac + staggerU).clamp(0.08, 0.92);
      final pv = rect.v0 + inset + vSpan * vFrac;

      // Cây xen canh ưu tiên trồng viền luống (hàng ngoài hoặc xen kẽ)
      final preferCompanionHere = companionArch != null &&
          companionsPlaced < companionSlotBudget &&
          ((rows >= 2 && r == rows - 1) || (rows == 1 && c.isOdd));
      final arch = preferCompanionHere ? companionArch : primaryArch;
      final stage = preferCompanionHere
          ? (companion?.stageCode ?? 'vegetative')
          : primaryStage;
      if (preferCompanionHere) {
        companionsPlaced++;
      }

      final seed = bedIndex * 31 + r * 11 + c * 7 + arch.index * 5;
      final microVar = 0.90 + ((seed % 5) * 0.045);
      final stageMult = _stageScaleForCode(stage);

      placements.add(
        _PlantPlacement3D(
          u: pu,
          v: pv,
          archetype: arch,
          stageCode: stage,
          sizeScale: stageMult *
              microVar *
              (preferCompanionHere ? 0.88 : 1.0) *
              arch.canopyWidthFactor,
          seed: seed,
          bedIndex: bedIndex,
        ),
      );
      placed++;
    }
  }
  return placements;
}

// =============================================================================
// UPGRADED 3D ISOMETRIC FARM DIORAMA PAINTER
// =============================================================================

class _IsometricFarmDioramaPainter extends CustomPainter {
  final _StagePaintState paintState;
  final bool disableAnimations;
  final List<FarmPlotBed> beds;
  final List<_BedRectIso> bedRects;
  final List<List<_PlantPlacement3D>> plantsByBed;
  final bool wateringDone;
  final bool fertilizingDone;
  final FarmWeatherMode weatherMode;
  final FarmWeatherMode previousWeatherMode;
  final FarmDayPhase dayPhase;
  final FarmDayPhase previousDayPhase;
  final double windSpeedKmh;
  final String? selectedBedId;

  _IsometricFarmDioramaPainter({
    required this.paintState,
    required this.disableAnimations,
    required this.beds,
    required this.bedRects,
    required this.plantsByBed,
    required this.wateringDone,
    required this.fertilizingDone,
    required this.weatherMode,
    required this.previousWeatherMode,
    required this.dayPhase,
    required this.previousDayPhase,
    required this.windSpeedKmh,
    required this.selectedBedId,
  }) : super(repaint: paintState);

  double get timeSec => disableAnimations ? 0.45 : paintState.timeSec;
  double get yaw => paintState.yaw;
  double get pitch => paintState.pitch;
  double get zoom => paintState.zoom;
  double get weatherBlendT => paintState.weatherBlendT;
  double get dayPhaseBlendT => paintState.dayPhaseBlendT;
  double get wateringIntensity => paintState.wateringIntensity;
  _BedTapRipple? get activeRipple => paintState.activeRipple;

  double get _islandExtent => _islandExtentForCount(bedRects.length);
  double get _effectiveBedHeight => _bedHeightForCount(bedRects.length);

  double get _effectiveWetness => math.max(
        wateringIntensity * 0.94,
        math.max(wateringDone ? 0.65 : 0.0, weatherMode.soilWetness),
      );

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final bedCount = bedRects.length;
    final islandExtent = _islandExtent;
    final proj = _StageCameraProjection.fromSize(
      size: size,
      yaw: yaw,
      pitch: pitch,
      zoom: zoom,
      bedCount: bedCount,
    );
    final lighting = FarmDayLightingSample.lerp(
      previousDayPhase,
      dayPhase,
      dayPhaseBlendT,
    );

    // 1. LỚP NỀN THỜI TIẾT + CHU KỲ NGÀY/ĐÊM (bầu trời, sao/trăng, đồi xa, mặt trời/tia sáng, mây, sương sau, mưa xa)
    WeatherEffects3DRenderer.paintBackdrop(
      canvas: canvas,
      size: size,
      mode: weatherMode,
      previousMode: previousWeatherMode,
      transitionT: weatherBlendT,
      timeSec: timeSec,
      dayPhase: dayPhase,
      previousDayPhase: previousDayPhase,
      dayPhaseTransitionT: dayPhaseBlendT,
    );

    // 2. BÓNG ĐỔ ĐẢO NỔI MỀM BÊN DƯỚI (gradient nhanh, không MaskFilter.blur)
    _drawFloatingIslandShadow(canvas, proj, lighting, islandExtent);

    // 3. KHỐI ĐẢO VƯỜN 3D ĐIÊU KHẮC (tầng đá đáy + tầng đất thịt + viền cỏ + mặt cỏ sọc + lối đá + hệ ống van tưới)
    _drawSculptedIslandSlab(canvas, proj, lighting, islandExtent);

    // 4. SẮP XẾP ĐỘ SÂU CÁC LUỐNG ĐẤT NỔI (hỗ trợ xoay 360°, đủ 1..9 luống)
    final lanternAnchors = _computeLanternAnchors(bedRects, islandExtent);

    // Vùng quầng sáng vàng ấm từ các đèn sân vườn trên nền cỏ khi chiều tà/ban đêm
    if (lighting.lanternGlow > 0.02) {
      _drawNightLanternGroundPools(
        canvas: canvas,
        anchors: lanternAnchors,
        proj: proj,
        glowStrength: lighting.lanternGlow,
      );
    }

    final orderedBedIndices = List<int>.generate(bedRects.length, (i) => i)
      ..sort(
        (a, b) => proj
            .depthOf(bedRects[a].centerU, bedRects[a].centerV)
            .compareTo(proj.depthOf(bedRects[b].centerU, bedRects[b].centerV)),
      );

    // 5. VẼ TỪNG LUỐNG ĐẤT NỔI + VIỀN GỖ/ĐÁ + RÃNH ĐẤT + ỐNG TƯỚI + CÂY 3D + SƯƠNG TƯỚI TRỰC TIẾP
    for (final idx in orderedBedIndices) {
      _drawSculptedRaisedBed(
        canvas: canvas,
        rect: bedRects[idx],
        bedIndex: idx,
        proj: proj,
        lighting: lighting,
      );
      if (wateringIntensity > 0.01) {
        _drawBedWateringMist(
          canvas: canvas,
          rect: bedRects[idx],
          bedIndex: idx,
          proj: proj,
          lighting: lighting,
        );
      }
    }

    // 5.5. ĐÈN CỌC SÂN VƯỜN ÁNH HỔ PHÁCH ẤM ÁP DỌC LUỐNG CÂY BAN ĐÊM (đổ quầng sáng lên lá & đất)
    if (lighting.lanternGlow > 0.02) {
      _drawNightGardenLanterns(
        canvas: canvas,
        anchors: lanternAnchors,
        proj: proj,
        glowStrength: lighting.lanternGlow,
      );
    }

    // 6. LỚP THỜI TIẾT BỀ MẶT (bóng mây trôi, vũng nước, sóng mưa bắn, sóng nhiệt, sương mai)
    WeatherEffects3DRenderer.paintSurfaceOverlay(
      canvas: canvas,
      size: size,
      mode: weatherMode,
      timeSec: timeSec,
      project: proj.project,
      scale: proj.scale,
      wateringDone: wateringDone,
      dayPhase: dayPhase,
      previousDayPhase: previousDayPhase,
      dayPhaseTransitionT: dayPhaseBlendT,
      wateringIntensity: wateringIntensity,
      islandExtent: islandExtent,
    );

    // 7. LỚP TIỀN CẢNH KHÍ QUYỂN (phấn hoa, đom đóm đêm, mưa gần, sét đánh, gió xoáy, lá cuốn bay, sương dày)
    WeatherEffects3DRenderer.paintForeground(
      canvas: canvas,
      size: size,
      mode: weatherMode,
      timeSec: timeSec,
      dayPhase: dayPhase,
      previousDayPhase: previousDayPhase,
      dayPhaseTransitionT: dayPhaseBlendT,
    );
  }

  List<({double u, double v})> _computeLanternAnchors(
    List<_BedRectIso> rects,
    double islandExtent,
  ) {
    final edge = islandExtent - 0.14;
    final anchors = <({double u, double v})>[
      (u: -edge, v: edge - 0.04),
      (u: edge, v: -(edge - 0.04)),
      (u: edge, v: edge - 0.06),
      (u: -edge, v: 0.02),
    ];
    if (rects.length >= 7) {
      // Đặt thêm 2 đèn cọc ngay ngã tư lối đi cỏ của lưới 3×3 (không va chạm bất kỳ luống nào)
      anchors.add((u: -0.315, v: -0.315));
      anchors.add((u: 0.315, v: 0.315));
    } else if (rects.length >= 2) {
      // Đặt thêm 1 đèn cọc ngay lối đi trung tâm giữa các luống để rọi ấm lên đất & lá
      final midU = (rects.first.u0 + rects.last.u1) * 0.5;
      final midV = (rects[0].v1 + rects[1].v0) * 0.5;
      if (midV.abs() < 0.72) {
        anchors.add((u: midU.clamp(-0.68, 0.68), v: midV.clamp(-0.68, 0.68)));
      }
    }
    return anchors;
  }

  void _drawNightLanternGroundPools({
    required Canvas canvas,
    required List<({double u, double v})> anchors,
    required _StageCameraProjection proj,
    required double glowStrength,
  }) {
    for (var i = 0; i < anchors.length; i++) {
      final a = anchors[i];
      final flicker = 0.90 + 0.10 * math.sin(timeSec * 3.8 + i * 2.1);
      final alpha = (glowStrength * flicker).clamp(0.0, 1.0);
      final ground = proj.project(a.u, a.v, 0.02);
      final poolW = proj.scale * 0.96;
      final poolH = proj.scale * 0.50;
      final poolRect =
          Rect.fromCenter(center: ground, width: poolW, height: poolH);
      canvas.drawOval(
        poolRect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFDE68A).withValues(alpha: 0.34 * alpha),
              const Color(0xFFF59E0B).withValues(alpha: 0.16 * alpha),
              Colors.transparent,
            ],
            stops: const [0.0, 0.52, 1.0],
          ).createShader(poolRect),
      );
    }
  }

  void _drawNightGardenLanterns({
    required Canvas canvas,
    required List<({double u, double v})> anchors,
    required _StageCameraProjection proj,
    required double glowStrength,
  }) {
    final sorted = List<int>.generate(anchors.length, (i) => i)
      ..sort(
        (a, b) => proj
            .depthOf(anchors[a].u, anchors[a].v)
            .compareTo(proj.depthOf(anchors[b].u, anchors[b].v)),
      );

    for (final idx in sorted) {
      final a = anchors[idx];
      final flicker = 0.88 + 0.12 * math.sin(timeSec * 4.3 + idx * 1.9);
      final alpha = (glowStrength * flicker).clamp(0.0, 1.0);

      final base = proj.project(a.u, a.v, 0.01);
      final head = proj.project(a.u, a.v, 0.24);
      final lanternR = (proj.scale * 0.036).clamp(2.4, 4.6);

      // Quầng sáng vàng ấm dịu rọi ra xung quanh tán lá & thành luống
      final haloR = lanternR * 8.2;
      canvas.drawCircle(
        head,
        haloR,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFEF08A).withValues(alpha: 0.42 * alpha),
              const Color(0xFFF59E0B).withValues(alpha: 0.18 * alpha),
              Colors.transparent,
            ],
            stops: const [0.0, 0.45, 1.0],
          ).createShader(Rect.fromCircle(center: head, radius: haloR)),
      );

      // Thân cọc đèn kim loại tối thanh mảnh
      canvas.drawLine(
        base,
        head,
        Paint()
          ..color = const Color(0xFF1E293B).withValues(alpha: 0.92)
          ..strokeWidth = (proj.scale * 0.014).clamp(1.2, 2.0)
          ..strokeCap = StrokeCap.round,
      );

      // Lồng kính phát sáng hổ phách
      canvas.drawCircle(
        head,
        lanternR,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFFBEB).withValues(alpha: 0.98 * alpha),
              const Color(0xFFFBBF24).withValues(alpha: 0.92 * alpha),
              const Color(0xFFD97706).withValues(alpha: 0.72 * alpha),
            ],
          ).createShader(Rect.fromCircle(center: head, radius: lanternR)),
      );

      // Mũ chóp đèn nhỏ xinh phía trên
      final capY = head.dy - lanternR * 0.85;
      final capPath = Path()
        ..moveTo(head.dx - lanternR * 1.25, capY + lanternR * 0.35)
        ..lineTo(head.dx, capY - lanternR * 0.75)
        ..lineTo(head.dx + lanternR * 1.25, capY + lanternR * 0.35)
        ..close();
      canvas.drawPath(
        capPath,
        Paint()..color = const Color(0xFF334155).withValues(alpha: 0.95),
      );
    }
  }

  void _drawBedWateringMist({
    required Canvas canvas,
    required _BedRectIso rect,
    required int bedIndex,
    required _StageCameraProjection proj,
    required FarmDayLightingSample lighting,
  }) {
    final intensity = wateringIntensity.clamp(0.0, 1.0);
    if (intensity <= 0.01) return;

    final isDenseGrid = bedRects.length >= 7;
    final bedH = _effectiveBedHeight;
    final inset = isDenseGrid ? 0.04 : 0.05;
    final su0 = rect.u0 + inset;
    final su1 = rect.u1 - inset;
    final sv0 = rect.v0 + inset;
    final sv1 = rect.v1 - inset;
    final vSpan = sv1 - sv0;
    final uSpan = su1 - su0;

    final mistColor = Color.lerp(
      const Color(0xFFE0F2FE),
      const Color(0xFFFDE68A),
      (lighting.sunsetStrength * 0.32 + lighting.nightStrength * 0.18)
          .clamp(0.0, 0.4),
    )!;
    final streamColor = Color.lerp(
      const Color(0xFF7DD3FC),
      const Color(0xFFBAE6FD),
      0.45,
    )!;

    // 1. Màn sương mù nước mỏng mát lơ lửng ngay trên luống cây
    final mistCenter = proj.project(rect.centerU, rect.centerV, bedH + 0.18);
    final mistRect = Rect.fromCenter(
      center: mistCenter,
      width: proj.scale * (uSpan * 1.15).clamp(0.42, 1.35),
      height: proj.scale * (vSpan * 0.75 + 0.16).clamp(0.20, 0.56),
    );
    canvas.drawOval(
      mistRect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            mistColor.withValues(alpha: 0.24 * intensity),
            streamColor.withValues(alpha: 0.10 * intensity),
            Colors.transparent,
          ],
          stops: const [0.0, 0.58, 1.0],
        ).createShader(mistRect),
    );

    // 2. Các tia phun sương hình parabol lấp lánh (tự co giãn số béc khi 7–9 luống để giữ 60fps)
    final nozzleCount = isDenseGrid ? 2 : (uSpan > 0.75 ? 4 : 3);
    final jets = isDenseGrid ? const [-1, 1] : const [-1, 0, 1];
    final dropsPerJet = isDenseGrid ? 2 : 3;
    final vm = (sv0 + sv1) * 0.5;
    final windPush = (WeatherWindPhysics.sampleAt(
              u: rect.centerU,
              v: rect.centerV,
              timeSec: timeSec,
              mode: weatherMode,
              liveWindKmh: windSpeedKmh,
              plantSeed: bedIndex * 19,
            ).swayX *
            0.055)
        .clamp(-0.10, 0.12);

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (proj.scale * 0.011).clamp(0.85, 1.45)
      ..strokeCap = StrokeCap.round;
    final dropOuterPaint = Paint()
      ..color = streamColor.withValues(alpha: 0.32 * intensity);
    final dropCorePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.90 * intensity);
    final splashRingPaint = Paint()..style = PaintingStyle.stroke;

    for (var n = 0; n < nozzleCount; n++) {
      final frac = (n + 0.5) / nozzleCount;
      final nu = su0 + uSpan * frac;
      final nozzlePt = proj.project(nu, vm, bedH + 0.025);

      for (final jet in jets) {
        final spreadV =
            (jet == 0 ? 0.0 : jet * (vSpan * 0.44).clamp(0.11, 0.26));
        final spreadU = (jet == 0
                ? ((n.isEven ? 1 : -1) * 0.11)
                : ((n.isEven ? 0.06 : -0.06))) +
            windPush;
        final peakZ = bedH + (jet == 0 ? 0.34 : 0.27);
        final targetU = (nu + spreadU).clamp(su0 - 0.02, su1 + 0.02);
        final targetV = (vm + spreadV).clamp(sv0 - 0.02, sv1 + 0.02);

        final ctrlPt = proj.project(
          (nu + targetU) * 0.5,
          (vm + targetV) * 0.5,
          peakZ + 0.13,
        );
        final endPt = proj.project(targetU, targetV, bedH + 0.04);

        final arcPath = Path()
          ..moveTo(nozzlePt.dx, nozzlePt.dy)
          ..quadraticBezierTo(ctrlPt.dx, ctrlPt.dy, endPt.dx, endPt.dy);

        final shimmer =
            0.70 + 0.30 * math.sin(timeSec * 8.5 + n * 1.7 + jet * 2.3);
        arcPaint.color =
            streamColor.withValues(alpha: 0.38 * intensity * shimmer);
        canvas.drawPath(arcPath, arcPaint);

        for (var d = 0; d < dropsPerJet; d++) {
          final t = (timeSec * (1.35 + (n % 2) * 0.25) +
                  d / dropsPerJet +
                  n * 0.19 +
                  jet * 0.13) %
              1.0;
          final du = nu + (targetU - nu) * t;
          final dv = vm + (targetV - vm) * t;
          final dz = bedH + 0.025 + 4.0 * (peakZ - bedH) * t * (1.0 - t);
          final dropPos = proj.project(du, dv, dz);
          final dropR = ((proj.scale * 0.015).clamp(1.0, 2.1)) *
              (0.75 + 0.35 * math.sin(t * math.pi));

          canvas.drawCircle(dropPos, dropR * 1.42, dropOuterPaint);
          canvas.drawCircle(dropPos, dropR * 0.72, dropCorePaint);

          if (t > 0.80) {
            final landT = ((t - 0.80) / 0.20).clamp(0.0, 1.0);
            final ringR =
                (proj.scale * 0.046).clamp(2.4, 5.8) * (0.35 + landT * 0.85);
            splashRingPaint
              ..strokeWidth = 1.0 * (1.0 - landT)
              ..color =
                  mistColor.withValues(alpha: (1.0 - landT) * 0.75 * intensity);
            canvas.drawOval(
              Rect.fromCenter(
                center: endPt,
                width: ringR * 1.9,
                height: ringR * 0.88,
              ),
              splashRingPaint,
            );
          }
        }
      }
    }
  }

  void _drawFloatingIslandShadow(
    Canvas canvas,
    _StageCameraProjection proj,
    FarmDayLightingSample lighting,
    double islandExtent,
  ) {
    final center = proj.project(
      0.04 + lighting.shadowOffsetU * 0.4,
      0.06 + lighting.shadowOffsetV * 0.4,
      -0.44,
    );
    final alpha =
        (0.18 * weatherMode.shadowStrength * lighting.shadowStrengthScale + 0.06)
            .clamp(0.06, 0.28);
    final rect = Rect.fromCenter(
      center: center,
      width: proj.scale * (2.68 * islandExtent + lighting.sunsetStrength * 0.24),
      height: proj.scale * (1.36 * islandExtent * proj.sinPitch + 0.38),
    );
    // Dùng RadialGradient mềm thay vì MaskFilter.blur để tối ưu FPS trên GPU Android
    canvas.drawOval(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF0E291A).withValues(alpha: alpha),
            const Color(0xFF0E291A).withValues(alpha: alpha * 0.45),
            Colors.transparent,
          ],
          stops: const [0.0, 0.58, 1.0],
        ).createShader(rect),
    );
  }

  void _drawSculptedIslandSlab(
    Canvas canvas,
    _StageCameraProjection proj,
    FarmDayLightingSample lighting,
    double islandExtent,
  ) {
    final e = islandExtent;
    const grassLip = 0.09;
    const loamDepth = 0.26;
    const bedrockDepth = 0.38;
    const taper = 0.91; // Vát nhẹ tầng đáy cho dáng đảo 3D điêu khắc

    // 4 cạnh bên của khối đảo: chỉ vẽ các mặt hướng về phía camera (360° back-face culling)
    final faces = <(double uA, double vA, double uB, double vB, double nx, double ny)>[
      (-e, e, e, e, 0.0, 1.0), // mặt +v
      (e, e, e, -e, 1.0, 0.0), // mặt +u
      (e, -e, -e, -e, 0.0, -1.0), // mặt -v
      (-e, -e, -e, e, -1.0, 0.0), // mặt -u
    ];

    for (final (uA, vA, uB, vB, nx, ny) in faces) {
      final viewDot = nx * proj.sinYaw + ny * proj.cosYaw;
      if (viewDot <= -0.02) continue;

      // Cường độ ánh sáng xoay theo pha Sáng / Trưa / Hoàng hôn / Đêm
      final lightDot =
          (nx * lighting.lightDirU + ny * lighting.lightDirV).clamp(-1.0, 1.0);
      final shadeT = ((lightDot + 1.0) * 0.5).clamp(0.0, 1.0);

      final tA = proj.project(uA, vA, 0.0);
      final tB = proj.project(uB, vB, 0.0);
      final gA = proj.project(uA, vA, -grassLip);
      final gB = proj.project(uB, vB, -grassLip);
      final lA = proj.project(uA, vA, -loamDepth);
      final lB = proj.project(uB, vB, -loamDepth);
      final bA = proj.project(uA * taper, vA * taper, -bedrockDepth);
      final bB = proj.project(uB * taper, vB * taper, -bedrockDepth);

      // Tầng đá gốc vát đáy
      final rockPath = Path()
        ..moveTo(lA.dx, lA.dy)
        ..lineTo(lB.dx, lB.dy)
        ..lineTo(bB.dx, bB.dy)
        ..lineTo(bA.dx, bA.dy)
        ..close();
      final baseRock = Color.lerp(
        const Color(0xFF473324),
        const Color(0xFF6B503B),
        shadeT,
      )!;
      canvas.drawPath(
        rockPath,
        Paint()
          ..color = Color.lerp(
            baseRock,
            const Color(0xFF1A2036),
            lighting.nightStrength * 0.45,
          )!,
      );

      // Tầng đất thịt nâu ấm có vệt địa tầng
      final loamPath = Path()
        ..moveTo(gA.dx, gA.dy)
        ..lineTo(gB.dx, gB.dy)
        ..lineTo(lB.dx, lB.dy)
        ..lineTo(lA.dx, lA.dy)
        ..close();
      final loamTop = Color.lerp(
        Color.lerp(
          const Color(0xFF7B573A),
          const Color(0xFFA77E58),
          shadeT,
        )!,
        lighting.grassTint,
        lighting.grassTintStrength * 0.45,
      )!;
      final loamBot = Color.lerp(
        Color.lerp(
          const Color(0xFF593D28),
          const Color(0xFF835E3F),
          shadeT,
        )!,
        const Color(0xFF1B2338),
        lighting.nightStrength * 0.45,
      )!;
      canvas.drawPath(
        loamPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [loamTop, loamBot],
          ).createShader(loamPath.getBounds()),
      );

      // Viền cỏ xanh tràn mép
      final grassEdgePath = Path()
        ..moveTo(tA.dx, tA.dy)
        ..lineTo(tB.dx, tB.dy)
        ..lineTo(gB.dx, gB.dy)
        ..lineTo(gA.dx, gA.dy)
        ..close();
      final baseEdgeGrass = Color.lerp(
        const Color(0xFF3E7E38),
        const Color(0xFF68B654),
        shadeT,
      )!;
      canvas.drawPath(
        grassEdgePath,
        Paint()
          ..color = Color.lerp(
            baseEdgeGrass,
            lighting.grassTint,
            lighting.grassTintStrength * 0.72,
          )!,
      );
    }

    // Mặt đồng cỏ chính của đảo
    final p00 = proj.project(-e, -e, 0.0);
    final p10 = proj.project(e, -e, 0.0);
    final p11 = proj.project(e, e, 0.0);
    final p01 = proj.project(-e, e, 0.0);
    final topGrass = Path()
      ..moveTo(p00.dx, p00.dy)
      ..lineTo(p10.dx, p10.dy)
      ..lineTo(p11.dx, p11.dy)
      ..lineTo(p01.dx, p01.dy)
      ..close();

    final baseGrassColors = weatherMode == FarmWeatherMode.hotSunny
        ? const [Color(0xFFB3DF72), Color(0xFF88C257), Color(0xFF66A043)]
        : weatherMode.isDarkSky
            ? const [Color(0xFF66A562), Color(0xFF4B8A4B), Color(0xFF356B39)]
            : _effectiveWetness > 0.35
                ? const [Color(0xFF8AD170), Color(0xFF5EB04D), Color(0xFF428B3B)]
                : const [Color(0xFFA7E382), Color(0xFF77C45E), Color(0xFF539E46)];
    final grassColors = [
      for (final c in baseGrassColors)
        Color.lerp(c, lighting.grassTint, lighting.grassTintStrength)!,
    ];
    canvas.drawPath(
      topGrass,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: grassColors,
        ).createShader(topGrass.getBounds()),
    );

    // Sọc thảm cỏ vườn cắt tỉa tinh tế (mowed grass stripes)
    canvas.save();
    canvas.clipPath(topGrass);
    final stripePaint = Paint()
      ..color = Colors.white
          .withValues(alpha: 0.075 * (1.0 - lighting.nightStrength * 0.55));
    for (var s = -e + 0.15; s <= e - 0.15; s += 0.34) {
      final sp = Path()
        ..moveTo(proj.project(s, -e, 0.0).dx, proj.project(s, -e, 0.0).dy)
        ..lineTo(proj.project(s + 0.16, -e, 0.0).dx, proj.project(s + 0.16, -e, 0.0).dy)
        ..lineTo(proj.project(s + 0.16, e, 0.0).dx, proj.project(s + 0.16, e, 0.0).dy)
        ..lineTo(proj.project(s, e, 0.0).dx, proj.project(s, e, 0.0).dy)
        ..close();
      canvas.drawPath(sp, stripePaint);
    }
    canvas.restore();

    // Viền sáng mảnh chạy quanh bờ trên đảo cỏ (ánh vàng cam lúc hoàng hôn, trăng bạc lúc đêm)
    final rimColor = Color.lerp(
      Color.lerp(
        const Color(0xFFDCFAC3),
        const Color(0xFFFDE68A),
        (lighting.morningStrength * 0.4 + lighting.sunsetStrength * 0.85)
            .clamp(0.0, 1.0),
      )!,
      const Color(0xFF93C5FD),
      lighting.nightStrength * 0.65,
    )!;
    final rimPaint = Paint()
      ..color = rimColor.withValues(
        alpha: (weatherMode.isDarkSky || lighting.nightStrength > 0.5)
            ? 0.30
            : 0.72,
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = (proj.scale * 0.018).clamp(1.0, 2.0)
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(topGrass, rimPaint);

    // Các viên đá bước dạo ven lối đi góc vườn
    final stoneScale = e;
    const steppingStones = [
      (0.86, 0.86, 0.11),
      (0.68, 0.90, 0.095),
      (0.90, 0.66, 0.09),
      (-0.86, 0.86, 0.10),
    ];
    for (final (su, sv, sr) in steppingStones) {
      final sc = proj.project(su * stoneScale, sv * stoneScale, 0.008);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(sc.dx, sc.dy + 1.2),
          width: proj.scale * sr * 1.4,
          height: proj.scale * sr * 0.72,
        ),
        Paint()..color = const Color(0xFF284F27).withValues(alpha: 0.22),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: sc,
          width: proj.scale * sr * 1.32,
          height: proj.scale * sr * 0.65,
        ),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(
                const Color(0xFFF3F6F1),
                lighting.grassTint,
                lighting.grassTintStrength * 0.45,
              )!,
              Color.lerp(
                const Color(0xFFD2DDD1),
                lighting.grassTint,
                lighting.grassTintStrength * 0.52,
              )!,
            ],
          ).createShader(
            Rect.fromCenter(
              center: sc,
              width: proj.scale * sr * 1.32,
              height: proj.scale * sr * 0.65,
            ),
          ),
      );
    }

    // Cụm hộp phân phối & ống trục tưới nhỏ giọt (drip irrigation manifold cấp đủ 1..3 hàng luống)
    _drawIrrigationHeaderUnit(canvas, proj, e);
  }

  void _drawIrrigationHeaderUnit(
    Canvas canvas,
    _StageCameraProjection proj,
    double islandExtent,
  ) {
    final headerU = -(islandExtent - 0.12);
    final headerV = -(islandExtent - 0.12);
    final base = proj.project(headerU, headerV, 0.0);
    final top = proj.project(headerU, headerV, 0.17);
    final r = (proj.scale * 0.082).clamp(4.0, 8.6);

    // Ống trục chính chạy dọc cạnh trái đảo + nhánh phân phối cấp nước vào tất cả các hàng luống (1..3 hàng)
    if (bedRects.isNotEmpty) {
      final rowCenters = <double>[];
      for (final br in bedRects) {
        final cv = br.centerV;
        if (!rowCenters.any((existing) => (existing - cv).abs() < 0.08)) {
          rowCenters.add(cv);
        }
      }
      rowCenters.sort();
      final activeWatering = wateringIntensity > 0.05;
      final manifoldPaint = Paint()
        ..color = activeWatering
            ? const Color(0xFF0284C7).withValues(alpha: 0.90)
            : (wateringDone
                ? const Color(0xFF0369A1).withValues(alpha: 0.78)
                : const Color(0xFF334155).withValues(alpha: 0.70))
        ..strokeWidth = (proj.scale * 0.017).clamp(1.2, 2.2)
        ..strokeCap = StrokeCap.round;

      final mainEndV = rowCenters.last;
      canvas.drawLine(
        proj.project(headerU, headerV, 0.012),
        proj.project(headerU, mainEndV, 0.012),
        manifoldPaint,
      );

      final branchPaint = Paint()
        ..color = manifoldPaint.color
        ..strokeWidth = (proj.scale * 0.013).clamp(1.0, 1.7)
        ..strokeCap = StrokeCap.round;

      for (final rv in rowCenters) {
        // Nhánh nối từ trục chính vào đầu hàng luống
        double minU = 0.0;
        for (final br in bedRects) {
          if ((br.centerV - rv).abs() < 0.08) {
            minU = minU == 0.0 ? br.u0 : math.min(minU, br.u0);
          }
        }
        canvas.drawLine(
          proj.project(headerU, rv, 0.012),
          proj.project(minU, rv, 0.012),
          branchPaint,
        );
      }
    }

    // Vòng áp lực nước phát nhịp quanh bồn khi đang tưới trực tiếp
    if (wateringIntensity > 0.05) {
      final wave = (timeSec * 1.4) % 1.0;
      canvas.drawOval(
        Rect.fromCenter(
          center: base,
          width: r * (2.4 + wave * 3.0),
          height: r * (1.1 + wave * 1.4),
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4 * (1.0 - wave)
          ..color = const Color(0xFF38BDF8)
              .withValues(alpha: (1.0 - wave) * 0.85 * wateringIntensity),
      );
    }

    // Thân bồn/hộp van nhỏ màu xanh biển dịu
    final tankRect = Rect.fromLTRB(base.dx - r, top.dy, base.dx + r, base.dy);
    canvas.drawRRect(
      RRect.fromRectAndRadius(tankRect, Radius.circular(r * 0.35)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFF7DD3FC), Color(0xFF0284C7), Color(0xFF075985)],
        ).createShader(tankRect),
    );
    // Nắp bồn tròn phía trên
    canvas.drawOval(
      Rect.fromCenter(center: top, width: r * 2.0, height: r * 0.85),
      Paint()..color = const Color(0xFFBAE6FD),
    );
    // Đèn tín hiệu van đang tưới / đã tưới
    if (wateringDone || wateringIntensity > 0.05) {
      final pulse =
          0.55 + 0.45 * math.sin(timeSec * (wateringIntensity > 0.05 ? 9.0 : 4.5));
      canvas.drawCircle(
        Offset(top.dx, top.dy + r * 0.55),
        r * (wateringIntensity > 0.05 ? 0.44 : 0.34),
        Paint()
          ..color = (wateringIntensity > 0.05
                  ? const Color(0xFF38BDF8)
                  : const Color(0xFF34D399))
              .withValues(alpha: pulse),
      );
    }
  }

  void _drawSculptedRaisedBed({
    required Canvas canvas,
    required _BedRectIso rect,
    required int bedIndex,
    required _StageCameraProjection proj,
    required FarmDayLightingSample lighting,
  }) {
    final u0 = rect.u0;
    final u1 = rect.u1;
    final v0 = rect.v0;
    final v1 = rect.v1;
    final bed = rect.bed;
    final bedCount = bedRects.length;
    final bedH = _effectiveBedHeight;
    final isDenseGrid = bedCount >= 7;
    final isSelected = selectedBedId != null && bed?.id == selectedBedId;
    final useStoneBorder = bedIndex.isOdd && bedCount >= 3;

    // 1. Bóng đổ luống 2 lớp nhanh theo góc mặt trời (KHÔNG dùng MaskFilter.blur trong vòng lặp luống!)
    final shadowAlpha =
        (0.26 * weatherMode.shadowStrength * lighting.shadowStrengthScale)
            .clamp(0.08, 0.34);
    final shOffU = lighting.shadowOffsetU;
    final shOffV = lighting.shadowOffsetV;
    final shColor = Color.lerp(
      const Color(0xFF14351A),
      const Color(0xFF3B1D2E),
      lighting.sunsetStrength * 0.55,
    )!;
    const outerPad = 0.022;
    final shOuterPath = Path()
      ..moveTo(
        proj.project(u0 + shOffU - outerPad, v0 + shOffV - outerPad, 0.0).dx,
        proj.project(u0 + shOffU - outerPad, v0 + shOffV - outerPad, 0.0).dy,
      )
      ..lineTo(
        proj.project(u1 + shOffU + outerPad, v0 + shOffV - outerPad, 0.0).dx,
        proj.project(u1 + shOffU + outerPad, v0 + shOffV - outerPad, 0.0).dy,
      )
      ..lineTo(
        proj.project(u1 + shOffU + outerPad, v1 + shOffV + outerPad, 0.0).dx,
        proj.project(u1 + shOffU + outerPad, v1 + shOffV + outerPad, 0.0).dy,
      )
      ..lineTo(
        proj.project(u0 + shOffU - outerPad, v1 + shOffV + outerPad, 0.0).dx,
        proj.project(u0 + shOffU - outerPad, v1 + shOffV + outerPad, 0.0).dy,
      )
      ..close();
    canvas.drawPath(
      shOuterPath,
      Paint()..color = shColor.withValues(alpha: shadowAlpha * 0.42),
    );
    final shPath = Path()
      ..moveTo(
        proj.project(u0 + shOffU, v0 + shOffV, 0.0).dx,
        proj.project(u0 + shOffU, v0 + shOffV, 0.0).dy,
      )
      ..lineTo(
        proj.project(u1 + shOffU, v0 + shOffV, 0.0).dx,
        proj.project(u1 + shOffU, v0 + shOffV, 0.0).dy,
      )
      ..lineTo(
        proj.project(u1 + shOffU, v1 + shOffV, 0.0).dx,
        proj.project(u1 + shOffU, v1 + shOffV, 0.0).dy,
      )
      ..lineTo(
        proj.project(u0 + shOffU, v1 + shOffV, 0.0).dx,
        proj.project(u0 + shOffU, v1 + shOffV, 0.0).dy,
      )
      ..close();
    canvas.drawPath(
      shPath,
      Paint()..color = shColor.withValues(alpha: shadowAlpha * 0.80),
    );

    // 2. Thành viền gỗ / đá 3D của luống (xoay 360° chính xác + hướng sáng theo pha ngày)
    final wallFaces = <(double aU, double aV, double bU, double bV, double nx, double ny)>[
      (u0, v1, u1, v1, 0.0, 1.0),
      (u1, v1, u1, v0, 1.0, 0.0),
      (u1, v0, u0, v0, 0.0, -1.0),
      (u0, v0, u0, v1, -1.0, 0.0),
    ];

    for (final (aU, aV, bU, bV, nx, ny) in wallFaces) {
      final viewDot = nx * proj.sinYaw + ny * proj.cosYaw;
      if (viewDot <= -0.02) continue;

      final shadeT =
          (((nx * lighting.lightDirU + ny * lighting.lightDirV) + 1.0) * 0.5)
              .clamp(0.0, 1.0);
      final tA = proj.project(aU, aV, bedH);
      final tB = proj.project(bU, bV, bedH);
      final mA = proj.project(aU, aV, bedH * 0.52);
      final mB = proj.project(bU, bV, bedH * 0.52);
      final bA = proj.project(aU, aV, 0.0);
      final bB = proj.project(bU, bV, 0.0);

      final wallPath = Path()
        ..moveTo(tA.dx, tA.dy)
        ..lineTo(tB.dx, tB.dy)
        ..lineTo(bB.dx, bB.dy)
        ..lineTo(bA.dx, bA.dy)
        ..close();

      Color topCol;
      Color botCol;
      if (useStoneBorder) {
        topCol = Color.lerp(const Color(0xFF94A39B), const Color(0xFFC9D4CE), shadeT)!;
        botCol = Color.lerp(const Color(0xFF6B7B73), const Color(0xFF9DA9A2), shadeT)!;
      } else {
        final wetDim = _effectiveWetness * 0.24;
        topCol = Color.lerp(
          Color.lerp(const Color(0xFF8C5D39), const Color(0xFFB98456), shadeT)!,
          const Color(0xFF4F341F),
          wetDim,
        )!;
        botCol = Color.lerp(
          Color.lerp(const Color(0xFF644026), const Color(0xFF90623D), shadeT)!,
          const Color(0xFF3A2414),
          wetDim,
        )!;
      }
      if (lighting.sunsetStrength > 0.05) {
        topCol = Color.lerp(
          topCol,
          const Color(0xFFF59E0B),
          lighting.sunsetStrength * 0.16 * shadeT,
        )!;
      }
      if (lighting.nightStrength > 0.05) {
        topCol = Color.lerp(
          topCol,
          const Color(0xFF1E293B),
          lighting.nightStrength * 0.42,
        )!;
        botCol = Color.lerp(
          botCol,
          const Color(0xFF0F172A),
          lighting.nightStrength * 0.48,
        )!;
      }

      canvas.drawPath(
        wallPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [topCol, botCol],
          ).createShader(wallPath.getBounds()),
      );

      // Đường rãnh ghép giữa 2 thanh ván gỗ hoặc mạch gạch đá
      canvas.drawLine(
        mA,
        mB,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.20)
          ..strokeWidth = 0.9,
      );
    }

    // 3. Viền bo trên (timber/stone top rim) + Mặt đất mùn lõm nhẹ bên trong
    final t00 = proj.project(u0, v0, bedH);
    final t10 = proj.project(u1, v0, bedH);
    final t11 = proj.project(u1, v1, bedH);
    final t01 = proj.project(u0, v1, bedH);
    final frameTopPath = Path()
      ..moveTo(t00.dx, t00.dy)
      ..lineTo(t10.dx, t10.dy)
      ..lineTo(t11.dx, t11.dy)
      ..lineTo(t01.dx, t01.dy)
      ..close();

    var rimFill = useStoneBorder
        ? const Color(0xFFD5DED8)
        : Color.lerp(
            const Color(0xFFC59365),
            const Color(0xFF8C623E),
            _effectiveWetness * 0.55,
          )!;
    if (lighting.sunsetStrength > 0.05) {
      rimFill = Color.lerp(
        rimFill,
        const Color(0xFFFBBF24),
        lighting.sunsetStrength * 0.20,
      )!;
    }
    if (lighting.nightStrength > 0.05) {
      rimFill = Color.lerp(
        rimFill,
        const Color(0xFF28354E),
        lighting.nightStrength * 0.42,
      )!;
    }
    canvas.drawPath(frameTopPath, Paint()..color = rimFill);

    // Phần đất mùn bên trong khung luống
    final inset = isDenseGrid ? 0.036 : 0.045;
    final su0 = u0 + inset;
    final su1 = u1 - inset;
    final sv0 = v0 + inset;
    final sv1 = v1 - inset;
    final s00 = proj.project(su0, sv0, bedH + 0.008);
    final s10 = proj.project(su1, sv0, bedH + 0.008);
    final s11 = proj.project(su1, sv1, bedH + 0.008);
    final s01 = proj.project(su0, sv1, bedH + 0.008);
    final soilPath = Path()
      ..moveTo(s00.dx, s00.dy)
      ..lineTo(s10.dx, s10.dy)
      ..lineTo(s11.dx, s11.dy)
      ..lineTo(s01.dx, s01.dy)
      ..close();

    final soilLight = Color.lerp(
      Color.lerp(
        const Color(0xFF896140),
        const Color(0xFF472E1B),
        _effectiveWetness,
      )!,
      const Color(0xFF1F273B),
      lighting.nightStrength * 0.35,
    )!;
    final soilDark = Color.lerp(
      Color.lerp(
        const Color(0xFF66462C),
        const Color(0xFF2E1C10),
        _effectiveWetness,
      )!,
      const Color(0xFF141A29),
      lighting.nightStrength * 0.38,
    )!;
    canvas.drawPath(
      soilPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [soilLight, soilDark],
        ).createShader(soilPath.getBounds()),
    );

    // Ánh phản chiếu vàng ấm từ đèn sân vườn trên mặt luống đất ban đêm
    if (lighting.lanternGlow > 0.08) {
      final bedCenter = proj.project(rect.centerU, rect.centerV, bedH + 0.01);
      final warmWashRect = Rect.fromCenter(
        center: bedCenter,
        width: proj.scale * ((su1 - su0) * 1.1),
        height: proj.scale * ((sv1 - sv0) * 0.85),
      );
      canvas.save();
      canvas.clipPath(soilPath);
      canvas.drawOval(
        warmWashRect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFBBF24)
                  .withValues(alpha: 0.16 * lighting.lanternGlow),
              Colors.transparent,
            ],
          ).createShader(warmWashRect),
      );
      canvas.restore();
    }

    // Các rãnh xới đất tơi chạy dọc luống + hiệu ứng đất sẫm bóng ẩm khi đang tưới
    final furrowCount = isDenseGrid ? 2 : ((sv1 - sv0) > 0.42 ? 3 : 2);
    final furrowDarkPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.18 + wateringIntensity * 0.14)
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    final furrowHighlightPaint = Paint()
      ..color = const Color(0xFFB3865F)
          .withValues(alpha: 0.22 * (1.0 - _effectiveWetness * 0.5))
      ..strokeWidth = 0.85;
    for (var f = 1; f <= furrowCount; f++) {
      final vf = sv0 + (sv1 - sv0) * (f / (furrowCount + 1));
      final pA = proj.project(su0 + 0.03, vf, bedH + 0.012);
      final pB = proj.project(su1 - 0.03, vf, bedH + 0.012);

      // Dải đất ướt sẫm màu dọc rãnh khi đang tưới phun sương
      if (wateringIntensity > 0.02) {
        canvas.drawLine(
          pA,
          pB,
          Paint()
            ..color = const Color(0xFF1F120A)
                .withValues(alpha: 0.42 * wateringIntensity)
            ..strokeWidth = (proj.scale * 0.040).clamp(2.8, 5.8)
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawLine(
          Offset(pA.dx, pA.dy - 0.8),
          Offset(pB.dx, pB.dy - 0.8),
          Paint()
            ..color = const Color(0xFFBAE6FD)
                .withValues(alpha: 0.28 * wateringIntensity)
            ..strokeWidth = 1.0
            ..strokeCap = StrokeCap.round,
        );
      }

      canvas.drawLine(pA, pB, furrowDarkPaint);
      canvas.drawLine(
        Offset(pA.dx, pA.dy - 1.0),
        Offset(pB.dx, pB.dy - 1.0),
        furrowHighlightPaint,
      );
    }

    // 4. Đường ống tưới nhỏ giọt (drip irrigation lines) + đầu nhỏ giọt phát sáng khi đã/đang tưới
    _drawDripIrrigationLines(
      canvas: canvas,
      su0: su0,
      su1: su1,
      sv0: sv0,
      sv1: sv1,
      bedH: bedH,
      isDenseGrid: isDenseGrid,
      proj: proj,
    );

    // 5. Hạt phân khoáng NPK ánh vàng khi đã bón phân
    if (fertilizingDone) {
      final mineralPaint = Paint()..color = const Color(0xFFFDE047);
      final grainCount = isDenseGrid ? 3 : 5;
      for (var m = 0; m < grainCount; m++) {
        final mu = su0 + (su1 - su0) * (0.16 + m * (0.68 / math.max(1, grainCount - 1)));
        final mv = sv0 + (sv1 - sv0) * (m.isEven ? 0.28 : 0.74);
        canvas.drawCircle(
          proj.project(mu, mv, bedH + 0.018),
          (proj.scale * 0.014).clamp(1.0, 2.0),
          mineralPaint,
        );
      }
    }

    // 6. Cọc góc gỗ nổi nhẹ ở 4 góc luống
    if (!useStoneBorder) {
      final postPaint = Paint()..color = const Color(0xFF7B4F2C);
      final postR = (proj.scale * (isDenseGrid ? 0.019 : 0.022)).clamp(1.4, 2.8);
      for (final corner in [t00, t10, t11, t01]) {
        canvas.drawCircle(corner, postR, postPaint);
      }
    }

    // 7. Viền phát sáng khi luống đang được chọn + Vòng sóng lan tỏa khi chạm vào luống
    if (isSelected) {
      canvas.drawPath(
        frameTopPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..color = const Color(0xFF34D399).withValues(alpha: 0.92),
      );
    }
    final ripple = activeRipple;
    if (ripple != null && ripple.bedIndex == bedIndex) {
      final age = timeSec - ripple.startTimeSec;
      if (age >= 0 && age <= 1.2) {
        final frac = (age / 1.2).clamp(0.0, 1.0);
        final c = proj.project(ripple.originU, ripple.originV, bedH + 0.02);
        final r = proj.scale * (0.12 + frac * (isDenseGrid ? 0.52 : 0.72));
        canvas.drawOval(
          Rect.fromCenter(center: c, width: r * 1.9, height: r * 0.95),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2 * (1.0 - frac)
            ..color = const Color(0xFF6EE7B7)
                .withValues(alpha: (1.0 - frac) * 0.82),
        );
      }
    }

    // 8. VẼ TOÀN BỘ CÂY TRỒNG 3D TRÊN LUỐNG (dùng bộ đệm vị trí đã tính trước để tối ưu 60fps)
    final cachedPlants = bedIndex < plantsByBed.length
        ? plantsByBed[bedIndex]
        : _buildPlantPlacementsForBed(rect, bedIndex, bedCount);
    final plants = List<_PlantPlacement3D>.of(cachedPlants)
      ..sort(
        (a, b) => proj.depthOf(a.u, a.v).compareTo(proj.depthOf(b.u, b.v)),
      );

    final basePlantSize =
        (proj.scale * _plantBaseScaleForBedCount(bedCount, plants.length))
            .clamp(7.0, 19.5);

    for (final p in plants) {
      final wind = WeatherWindPhysics.sampleAt(
        u: p.u,
        v: p.v,
        timeSec: timeSec,
        mode: weatherMode,
        liveWindKmh: windSpeedKmh,
        plantSeed: p.seed,
      );

      // Tính xung lực gợn sóng đàn hồi lan truyền qua từng cây khi chạm vào luống
      double tapRippleImpulse = 0.0;
      if (ripple != null && ripple.bedIndex == bedIndex) {
        final age = timeSec - ripple.startTimeSec;
        if (age >= 0 && age < 1.8) {
          final du = p.u - ripple.originU;
          final dv = p.v - ripple.originV;
          final dist = math.sqrt(du * du + dv * dv);
          final waveTime = age - dist * 0.55;
          if (waveTime > 0) {
            tapRippleImpulse =
                math.exp(-2.8 * waveTime) * math.sin(13.5 * waveTime);
          }
        }
      }

      // Nhịp nhún nhẹ của lá khi hạt sương phun tưới đáp xuống tán cây
      if (wateringIntensity > 0.02) {
        final dropletBounce = wateringIntensity *
            0.30 *
            math.sin(timeSec * 8.6 + p.seed * 1.7) *
            (0.55 + 0.45 * math.sin(timeSec * 3.1 + p.u * 4.2 + p.v * 3.4));
        tapRippleImpulse = (tapRippleImpulse + dropletBounce).clamp(-1.0, 1.0);
      }

      Crop3DModelsRenderer.paintPlant(
        canvas: canvas,
        archetype: p.archetype,
        ctx: PlantRenderContext(
          anchor: proj.project(p.u, p.v, bedH + 0.015),
          size: basePlantSize * p.sizeScale,
          stageCode: p.stageCode,
          timeSec: timeSec,
          wind: wind,
          tapRipple: tapRippleImpulse,
          plantSeed: p.seed,
          shadowStrength:
              (weatherMode.shadowStrength * lighting.shadowStrengthScale)
                  .clamp(0.15, 1.25),
          leafWetness: math.max(_effectiveWetness, wateringIntensity),
        ),
      );
    }
  }

  void _drawDripIrrigationLines({
    required Canvas canvas,
    required double su0,
    required double su1,
    required double sv0,
    required double sv1,
    required double bedH,
    required bool isDenseGrid,
    required _StageCameraProjection proj,
  }) {
    final activeWatering = wateringIntensity > 0.05;
    final tubeCount = isDenseGrid ? 1 : ((sv1 - sv0) > 0.45 ? 2 : 1);
    final tubePaint = Paint()
      ..color = activeWatering
          ? const Color(0xFF0284C7).withValues(alpha: 0.88)
          : const Color(0xFF1F2937).withValues(alpha: 0.72)
      ..strokeWidth = (proj.scale * 0.014).clamp(1.0, 1.8)
      ..strokeCap = StrokeCap.round;
    final emitterPaint = Paint()
      ..color = (wateringDone || activeWatering)
          ? const Color(0xFF38BDF8)
          : const Color(0xFF4B5563);
    final emitterR =
        (proj.scale * (activeWatering ? 0.014 : 0.011)).clamp(1.0, 2.2);
    final ringPaint = Paint()..style = PaintingStyle.stroke;

    for (var t = 0; t < tubeCount; t++) {
      final vt = tubeCount == 1
          ? (sv0 + sv1) * 0.5
          : sv0 + (sv1 - sv0) * (t == 0 ? 0.30 : 0.70);
      final pStart = proj.project(su0 + 0.02, vt, bedH + 0.016);
      final pEnd = proj.project(su1 - 0.02, vt, bedH + 0.016);
      canvas.drawLine(pStart, pEnd, tubePaint);

      // Các béc nhỏ giọt + hạt nước lấp lánh chạy dọc ống khi đã/đang tưới
      final emitters = isDenseGrid ? 3 : 4;
      for (var e = 0; e < emitters; e++) {
        final frac = (e + 0.5) / emitters;
        final eu = su0 + (su1 - su0) * frac;
        final ep = proj.project(eu, vt, bedH + 0.018);

        if (activeWatering) {
          final ringLife = (timeSec * 1.6 + e * 0.27 + t * 0.4) % 1.0;
          final ringR =
              (proj.scale * 0.052).clamp(2.6, 6.5) * (0.3 + ringLife * 0.9);
          ringPaint
            ..strokeWidth = 1.0 * (1.0 - ringLife)
            ..color = const Color(0xFF7DD3FC)
                .withValues(alpha: (1.0 - ringLife) * 0.72 * wateringIntensity);
          canvas.drawOval(
            Rect.fromCenter(center: ep, width: ringR * 1.8, height: ringR * 0.85),
            ringPaint,
          );
        }

        canvas.drawCircle(ep, emitterR, emitterPaint);
      }

      if (wateringDone || activeWatering) {
        final flowSpeed = activeWatering ? 1.15 : 0.45;
        final flowFrac = (timeSec * flowSpeed + t * 0.5) % 1.0;
        final pulseU = su0 + (su1 - su0) * flowFrac;
        final pulsePos = proj.project(pulseU, vt, bedH + 0.022);
        canvas.drawCircle(
          pulsePos,
          (proj.scale * (activeWatering ? 0.022 : 0.018)).clamp(1.4, 3.0),
          Paint()..color = const Color(0xFF7DD3FC).withValues(alpha: 0.94),
        );
      }
    }
  }

  double _plantBaseScaleForBedCount(int bedCount, int plantCount) {
    final bedFactor = bedCount <= 1
        ? 0.175
        : bedCount == 2
            ? 0.150
            : bedCount == 3
                ? 0.132
                : bedCount == 4
                    ? 0.118
                    : bedCount <= 6
                        ? 0.110
                        : 0.098;
    final densityFactor = plantCount >= 10
        ? 0.88
        : plantCount >= 6
            ? 0.95
            : 1.04;
    return bedFactor * densityFactor;
  }

  @override
  bool shouldRepaint(covariant _IsometricFarmDioramaPainter oldDelegate) {
    return oldDelegate.paintState != paintState ||
        oldDelegate.disableAnimations != disableAnimations ||
        oldDelegate.beds != beds ||
        oldDelegate.bedRects != bedRects ||
        oldDelegate.plantsByBed != plantsByBed ||
        oldDelegate.wateringDone != wateringDone ||
        oldDelegate.fertilizingDone != fertilizingDone ||
        oldDelegate.weatherMode != weatherMode ||
        oldDelegate.previousWeatherMode != previousWeatherMode ||
        oldDelegate.dayPhase != dayPhase ||
        oldDelegate.previousDayPhase != previousDayPhase ||
        oldDelegate.windSpeedKmh != windSpeedKmh ||
        oldDelegate.selectedBedId != selectedBedId;
  }
}

// =============================================================================
// ULTRA-SMOOTH SPRING MICRO-ANIMATION CONTROLS & WEATHER / BED BARS
// =============================================================================

/// Nút tương tác vật lý lò xo siêu mượt (SpringSimulation thật + ánh bóng specular + hào quang dịu)
/// dùng cho mọi thanh điều khiển quanh & trong sân khấu 3D, tuyệt đối không giật cục.
class SilkySpringPress extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final BorderRadius borderRadius;
  final bool showSheen;

  const SilkySpringPress({
    super.key,
    required this.child,
    required this.onTap,
    this.pressedScale = 0.92,
    this.borderRadius = const BorderRadius.all(Radius.circular(999)),
    this.showSheen = true,
  });

  @override
  State<SilkySpringPress> createState() => _SilkySpringPressState();
}

class _SilkySpringPressState extends State<SilkySpringPress>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scaleController;
  bool _isDown = false;

  static const SpringDescription _releaseSpring = SpringDescription(
    mass: 1.0,
    stiffness: 420.0,
    damping: 23.0,
  );

  @override
  void initState() {
    super.initState();
    _scaleController = AnimationController.unbounded(vsync: this, value: 1.0);
  }

  void _animateToPressed() {
    _isDown = true;
    _scaleController.animateTo(
      widget.pressedScale,
      duration: const Duration(milliseconds: 90),
      curve: Curves.easeOutCubic,
    );
  }

  void _springBack() {
    if (!_isDown) return;
    _isDown = false;
    final sim = SpringSimulation(
      _releaseSpring,
      _scaleController.value,
      1.0,
      0.8,
    );
    _scaleController.animateWith(sim);
  }

  @override
  void dispose() {
    _scaleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled
            ? (_) {
                HapticFeedback.selectionClick();
                _animateToPressed();
              }
            : null,
        onTapUp: enabled ? (_) => _springBack() : null,
        onTapCancel: enabled ? _springBack : null,
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _scaleController,
          child: widget.child,
          builder: (context, child) {
            final scale = _scaleController.value.clamp(0.84, 1.08);
            final sheenAlpha =
                ((1.0 - scale) / (1.0 - widget.pressedScale)).clamp(0.0, 1.0);
            return Transform.scale(
              scale: scale,
              child: widget.showSheen && sheenAlpha > 0.02
                  ? Stack(
                      children: [
                        child!,
                        Positioned.fill(
                          child: IgnorePointer(
                            child: ClipRRect(
                              borderRadius: widget.borderRadius,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Colors.white
                                          .withValues(alpha: 0.28 * sheenAlpha),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : child,
            );
          },
        ),
      ),
    );
  }
}

/// Nút biểu tượng kính mờ lò xo siêu mượt đặt nổi trên góc sân khấu 3D (zoom, xoay, góc nhìn, mở rộng).
class SilkySpringIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool darkGlass;
  final double size;

  const SilkySpringIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.darkGlass = false,
    this.size = 31.0,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: SilkySpringPress(
          onTap: onPressed,
          pressedScale: 0.88,
          borderRadius: BorderRadius.circular(size),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            width: size,
            height: size,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: darkGlass
                    ? [
                        const Color(0xFF334155).withValues(alpha: 0.86),
                        const Color(0xFF1E293B).withValues(alpha: 0.90),
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.95),
                        const Color(0xFFF1F7F3).withValues(alpha: 0.90),
                      ],
              ),
              shape: BoxShape.circle,
              border: Border.all(
                color: darkGlass
                    ? Colors.white.withValues(alpha: 0.24)
                    : PlantixTheme.primaryBorder.withValues(alpha: 0.90),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F261A).withValues(alpha: 0.14),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Icon(
              icon,
              size: size * 0.54,
              color: darkGlass ? Colors.white : PlantixTheme.primaryDark,
            ),
          ),
        ),
      ),
    );
  }
}

class _StageGlassBadge extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final bool darkSurface;

  const _StageGlassBadge({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.darkSurface,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: darkSurface
            ? const Color(0xFF1E293B).withValues(alpha: 0.80)
            : Colors.white.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: darkSurface
              ? Colors.white.withValues(alpha: 0.22)
              : PlantixTheme.primaryBorder.withValues(alpha: 0.85),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F261A).withValues(alpha: 0.10),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: iconColor),
          const SizedBox(width: 4.5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: darkSurface ? Colors.white : PlantixTheme.textPrimary,
                letterSpacing: -0.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayPhaseCyclePill extends StatelessWidget {
  final FarmDayPhase phase;
  final String label;
  final bool isAuto;
  final bool darkSurface;
  final VoidCallback onTap;

  const _DayPhaseCyclePill({
    super.key,
    required this.phase,
    required this.label,
    required this.isAuto,
    required this.darkSurface,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tooltip = isAuto
        ? 'Chu kỳ ngày đêm: Tự động (${phase.labelVi}) · Nhấn để chuyển'
        : 'Chu kỳ ngày đêm: ${phase.fullLabelVi} · Nhấn để chuyển';
    final iconColor = darkSurface
        ? (phase == FarmDayPhase.night
            ? const Color(0xFFFDE68A)
            : const Color(0xFFBAE6FD))
        : phase.accentColor;

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: SilkySpringPress(
          onTap: onTap,
          pressedScale: 0.90,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            height: 26,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: darkSurface
                    ? [
                        const Color(0xFF334155).withValues(alpha: 0.86),
                        const Color(0xFF1E293B).withValues(alpha: 0.90),
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.94),
                        const Color(0xFFF1F7F3).withValues(alpha: 0.88),
                      ],
              ),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: darkSurface
                    ? Colors.white.withValues(alpha: 0.24)
                    : (isAuto
                        ? PlantixTheme.primaryBorder.withValues(alpha: 0.88)
                        : phase.accentColor.withValues(alpha: 0.45)),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F261A).withValues(alpha: 0.12),
                  blurRadius: 7,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(phase.icon, size: 12.5, color: iconColor),
                const SizedBox(width: 4),
                Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.1,
                    color: darkSurface ? Colors.white : PlantixTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WateringHudButton extends StatelessWidget {
  final bool active;
  final bool darkGlass;
  final VoidCallback onPressed;

  const _WateringHudButton({
    super.key,
    required this.active,
    required this.darkGlass,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final tooltip =
        active ? 'Đang tưới phun sương 3D (nhấn để dừng)' : 'Tưới phun sương 3D';
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        toggled: active,
        label: tooltip,
        child: SilkySpringPress(
          onTap: onPressed,
          pressedScale: 0.86,
          borderRadius: BorderRadius.circular(26),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: active
                    ? const [Color(0xFF38BDF8), Color(0xFF0284C7)]
                    : darkGlass
                        ? [
                            const Color(0xFF334155).withValues(alpha: 0.86),
                            const Color(0xFF1E293B).withValues(alpha: 0.90),
                          ]
                        : [
                            Colors.white.withValues(alpha: 0.95),
                            const Color(0xFFEFF8FF).withValues(alpha: 0.92),
                          ],
              ),
              shape: BoxShape.circle,
              border: Border.all(
                color: active
                    ? const Color(0xFFBAE6FD)
                    : darkGlass
                        ? Colors.white.withValues(alpha: 0.24)
                        : const Color(0xFF7DD3FC).withValues(alpha: 0.85),
                width: active ? 1.3 : 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: (active
                          ? const Color(0xFF0284C7)
                          : const Color(0xFF0F261A))
                      .withValues(alpha: active ? 0.38 : 0.12),
                  blurRadius: active ? 10 : 7,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(
              Icons.water_drop_rounded,
              size: 14,
              color: active
                  ? Colors.white
                  : darkGlass
                      ? const Color(0xFF7DD3FC)
                      : const Color(0xFF0284C7),
            ),
          ),
        ),
      ),
    );
  }
}

/// Thẻ kính thanh tra nhanh thông tin luống cây 3D khi chạm luống hoặc chọn chip luống:
/// Huy hiệu cây 3D, tên & số cây, tuần sinh trưởng & giai đoạn, pH/EC mục tiêu,
/// nút `Chi tiết ›` mở `CropDetailScreen` và nút đóng `×`.
class FarmBedInspectorCard extends StatelessWidget {
  final FarmPlotBed bed;
  final FarmBedInspectorInfo info;
  final bool darkGlass;
  final bool compact;
  final VoidCallback? onOpenDetail;
  final VoidCallback onClose;

  const FarmBedInspectorCard({
    super.key,
    required this.bed,
    required this.info,
    this.darkGlass = false,
    this.compact = false,
    this.onOpenDetail,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final title =
        bed.bedName.trim().isNotEmpty ? bed.bedName.trim() : bed.cropNameVi;
    final companionCount = bed.companionCrops.length;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.fromLTRB(
        compact ? 8 : 10,
        compact ? 6 : 8,
        compact ? 6 : 8,
        compact ? 6 : 8,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: darkGlass
              ? [
                  const Color(0xFF0F172A).withValues(alpha: 0.90),
                  const Color(0xFF1E293B).withValues(alpha: 0.88),
                ]
              : [
                  const Color(0xFFF6FDF8).withValues(alpha: 0.97),
                  const Color(0xFFEAF7EF).withValues(alpha: 0.94),
                ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: darkGlass
              ? const Color(0xFF34D399).withValues(alpha: 0.55)
              : PlantixTheme.primaryBorder,
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: (darkGlass ? Colors.black : PlantixTheme.primaryDark)
                .withValues(alpha: darkGlass ? 0.28 : 0.10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Crop3DThumbnailBadge(
                cropId: bed.cropId,
                stageCode: bed.stageCode,
                size: compact ? 30 : 32,
                showSoilPlinth: false,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 12 : 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                        color: darkGlass
                            ? Colors.white
                            : PlantixTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 1.5),
                    Text(
                      'Tuần ${info.currentWeek}/${info.totalWeeks} · ${info.stageLabelVi}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: darkGlass
                            ? Colors.white70
                            : PlantixTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (onOpenDetail != null) ...[
                const SizedBox(width: 6),
                SilkySpringPress(
                  key: const Key('bed_inspector_detail_btn'),
                  onTap: onOpenDetail,
                  pressedScale: 0.92,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8.5,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF16A34A), PlantixTheme.primary],
                      ),
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: PlantixTheme.primary.withValues(alpha: 0.25),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Chi tiết',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(width: 1),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 14,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 3),
              Tooltip(
                message: 'Đóng thông tin luống',
                child: SilkySpringPress(
                  key: const Key('bed_inspector_close_btn'),
                  onTap: onClose,
                  pressedScale: 0.85,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: darkGlass
                          ? Colors.white70
                          : PlantixTheme.textMuted,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              _InspectorMetricPill(
                label: '${bed.totalPlantsInBed} cây',
                accent: darkGlass
                    ? const Color(0xFF86EFAC)
                    : PlantixTheme.primaryDark,
                darkGlass: darkGlass,
              ),
              _InspectorMetricPill(
                label: 'pH ${info.idealPh.toStringAsFixed(1)}',
                accent: darkGlass
                    ? const Color(0xFF7DD3FC)
                    : const Color(0xFF0369A1),
                darkGlass: darkGlass,
              ),
              _InspectorMetricPill(
                label: 'EC ${info.idealEc.toStringAsFixed(1)} mS/cm',
                accent: darkGlass
                    ? const Color(0xFFFDE68A)
                    : const Color(0xFFB45309),
                darkGlass: darkGlass,
              ),
              _InspectorMetricPill(
                label: '${bed.bedAreaM2.toStringAsFixed(0)} m²',
                accent: darkGlass
                    ? const Color(0xFFA7F3D0)
                    : PlantixTheme.textSecondary,
                darkGlass: darkGlass,
              ),
              if (companionCount > 0)
                _InspectorMetricPill(
                  label: '+$companionCount xen canh',
                  accent: darkGlass
                      ? const Color(0xFFC4B5FD)
                      : const Color(0xFF6D28D9),
                  darkGlass: darkGlass,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InspectorMetricPill extends StatelessWidget {
  final String label;
  final Color accent;
  final bool darkGlass;

  const _InspectorMetricPill({
    required this.label,
    required this.accent,
    required this.darkGlass,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 2.5),
      decoration: BoxDecoration(
        color: darkGlass
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: accent.withValues(alpha: darkGlass ? 0.35 : 0.28),
        ),
      ),
      child: Text(
        label,
        style: PlantixTheme.tabularValueStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: accent,
        ),
      ),
    );
  }
}

/// Thanh chọn 8 chế độ thời tiết 3D mượt mà với nút lò xo đàn hồi,
/// phát sáng dịu khi chọn và nút quay về đồng bộ GPS thực tế.
class FarmWeatherSelectorBar extends StatelessWidget {
  final FarmWeatherMode activeMode;
  final bool isAutoSynced;
  final ValueChanged<FarmWeatherMode> onSelectMode;
  final VoidCallback? onResetAuto;

  const FarmWeatherSelectorBar({
    super.key,
    required this.activeMode,
    required this.onSelectMode,
    this.isAutoSynced = true,
    this.onResetAuto,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        clipBehavior: Clip.none,
        child: Row(
          children: [
            if (!isAutoSynced && onResetAuto != null) ...[
              Center(
                child: SilkySpringPress(
                  onTap: onResetAuto,
                  pressedScale: 0.91,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: PlantixTheme.primaryTint,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: PlantixTheme.primaryBorder),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.gps_fixed_rounded,
                          size: 13,
                          color: PlantixTheme.primary,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'GPS',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: PlantixTheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            for (var i = 0; i < FarmWeatherMode.values.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Center(
                child: _WeatherModeChip(
                  mode: FarmWeatherMode.values[i],
                  selected: activeMode == FarmWeatherMode.values[i],
                  onTap: () => onSelectMode(FarmWeatherMode.values[i]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WeatherModeChip extends StatelessWidget {
  final FarmWeatherMode mode;
  final bool selected;
  final VoidCallback onTap;

  const _WeatherModeChip({
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = mode.accentColor;
    return Semantics(
      button: true,
      selected: selected,
      label: mode.labelVi,
      child: SilkySpringPress(
        onTap: onTap,
        pressedScale: 0.91,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 10.5, vertical: 6),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: selected
                  ? [
                      Color.lerp(accent, Colors.white, 0.12)!,
                      accent,
                    ]
                  : [
                      Colors.white,
                      PlantixTheme.surfaceSubtle,
                    ],
            ),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? accent.withValues(alpha: 0.9)
                  : PlantixTheme.border,
              width: 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.30),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: const Color(0xFF16221B).withValues(alpha: 0.045),
                      blurRadius: 4,
                      offset: const Offset(0, 1.5),
                    ),
                  ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: selected ? 1.14 : 1.0,
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                child: Icon(
                  mode.icon,
                  size: 13.5,
                  color: selected ? Colors.white : accent,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                mode.shortLabelVi,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.1,
                  color: selected ? Colors.white : PlantixTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dải chip luống cây 3D tương tác ngay dưới sân khấu 3D:
/// chạm để chọn sáng luống & kích hoạt gợn sóng vật lý lá/quả trên luống tương ứng.
class FarmBed3DChipStrip extends StatelessWidget {
  final List<FarmPlotBed> beds;
  final String? selectedBedId;
  final ValueChanged<FarmPlotBed?> onSelectBed;

  const FarmBed3DChipStrip({
    super.key,
    required this.beds,
    required this.selectedBedId,
    required this.onSelectBed,
  });

  @override
  Widget build(BuildContext context) {
    if (beds.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        clipBehavior: Clip.none,
        itemCount: beds.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          final bed = beds[index];
          final selected = bed.id == selectedBedId;
          return Center(
            child: SilkySpringPress(
              key: ValueKey<String>('bed_chip_${bed.id}'),
              onTap: () => onSelectBed(selected ? null : bed),
              pressedScale: 0.92,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.fromLTRB(4, 3.5, 9, 3.5),
                decoration: BoxDecoration(
                  color: selected
                      ? PlantixTheme.primaryTint
                      : Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: selected
                        ? PlantixTheme.primary
                        : PlantixTheme.border,
                    width: selected ? 1.25 : 1.0,
                  ),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: PlantixTheme.primary.withValues(alpha: 0.16),
                            blurRadius: 8,
                            offset: const Offset(0, 2.5),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Crop3DThumbnailBadge(
                      cropId: bed.cropId,
                      stageCode: bed.stageCode,
                      size: 22,
                      showSoilPlinth: false,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${bed.cropNameVi} (${bed.totalPlantsInBed})',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: selected
                            ? PlantixTheme.primaryDark
                            : PlantixTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
