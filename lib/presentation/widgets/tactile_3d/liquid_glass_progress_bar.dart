import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';

/// Thanh tiến trình dạng ống nước thủy tinh trong suốt (`LiquidGlassProgressBar`)
/// chứa nước xanh da trời / xanh đại dương với chuyển động sóng biển nhẹ nhàng:
/// - Thân ống thủy tinh trụ tròn trong suốt với viền pha lê, bóng lõm bên trong
///   và dải phản chiếu ánh sáng cong dọc mép trên
/// - Sóng biển tần số thấp cuộn êm dịu hai lớp, viền bọt sóng biển trắng-xanh
///   trong mờ tinh tế và hiệu ứng sóng dâng nhẹ tự nhiên khi `progress` thay đổi
/// - Không có bong bóng/chấm tròn gây rối mắt, tối ưu dựng hình 60fps trên di động
/// - Tùy chọn các nút mốc tuần / giai đoạn dạng giọt nước pha lê (`labels`,
///   `currentStep`, `totalSteps`, `onStepTap`).
class LiquidGlassProgressBar extends StatefulWidget {
  /// Tiến trình chuẩn hóa trong `[0.0, 1.0]`.
  final double progress;

  /// Chiều cao của ống thủy tinh (mặc định `22.0`).
  final double height;

  /// Màu nước trong suốt chính (mặc định `PlantixTheme.liquidOceanBlue`).
  final Color liquidColor;

  /// Màu nước lớp sâu / sóng phụ (tự suy ra theo `PlantixTheme.liquidOceanDeep` nếu bỏ trống).
  final Color? secondaryLiquidColor;

  /// Nhãn tiêu đề bên trái phía trên ống nước.
  final String? leadingLabel;

  /// Nhãn phụ bên phải phía trên ống nước (hiển thị cạnh `%` nếu bật).
  final String? trailingLabel;

  /// Hiển thị phần trăm dạng số thẳng hàng (tabular figures).
  final bool showPercentage;

  /// Bật dải ánh sáng mặt trời phản chiếu nhẹ trôi dọc mặt sóng.
  final bool shimmer;

  /// Danh sách nhãn mốc tuần / giai đoạn (ví dụ `['T0', 'T1-2', 'T3-4', 'T5']`).
  final List<String>? labels;

  /// Chỉ số bước hiện tại (0-based). Nếu bỏ trống sẽ tự suy ra từ `progress`.
  final int? currentStep;

  /// Tổng số bước mốc khi không truyền `labels`.
  final int? totalSteps;

  /// Callback tương tác khi chạm vào một mốc tuần / giai đoạn (trả về index 0-based).
  final ValueChanged<int>? onStepTap;

  /// Đặt `true` khi hiển thị trên nền hero tối / xanh lục đậm để tối ưu tương phản.
  final bool onDarkSurface;

  /// Hệ số năng lượng sóng (`1.0` = sóng biển êm dịu, `1.5+` = sóng mạnh hơn khi mưa).
  final double waveIntensity;

  /// Cho phép chạy chuyển động sóng biển (luôn tôn trọng `MediaQuery.disableAnimations`).
  final bool animate;

  /// Nhãn ngữ nghĩa hỗ trợ trình đọc màn hình.
  final String? semanticsLabel;

  /// Cho phép bật vòng lặp sóng liên tục trong `AutomatedTestWidgetsFlutterBinding`
  /// khi chạy test kiểm chứng khung hình.
  @visibleForTesting
  static bool allowAmbientLoopInTests = false;

  const LiquidGlassProgressBar({
    super.key,
    required this.progress,
    this.height = 22.0,
    this.liquidColor = PlantixTheme.liquidOceanBlue,
    this.secondaryLiquidColor,
    this.leadingLabel,
    this.trailingLabel,
    this.showPercentage = true,
    this.shimmer = true,
    this.labels,
    this.currentStep,
    this.totalSteps,
    this.onStepTap,
    this.onDarkSurface = false,
    this.waveIntensity = 1.0,
    this.animate = true,
    this.semanticsLabel,
  });

  @override
  State<LiquidGlassProgressBar> createState() => _LiquidGlassProgressBarState();
}

class _LiquidGlassProgressBarState extends State<LiquidGlassProgressBar>
    with TickerProviderStateMixin {
  late final AnimationController _ambientController;
  late final AnimationController _transitionController;

  double _fromProgress = 0.0;
  double _toProgress = 0.0;
  double _surgeStrength = 0.0;

  late Color _fromPrimaryColor;
  late Color _toPrimaryColor;
  late Color _fromSecondaryColor;
  late Color _toSecondaryColor;

  static bool get _isAutomatedTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('AutomatedTest');

  Color _deriveSecondary(Color primary) {
    return widget.secondaryLiquidColor ??
        Color.lerp(primary, PlantixTheme.liquidOceanDeep, 0.48)!;
  }

  @override
  void initState() {
    super.initState();
    final initialProgress = widget.progress.clamp(0.0, 1.0);
    _fromProgress = initialProgress;
    _toProgress = initialProgress;

    _toPrimaryColor = widget.liquidColor;
    _fromPrimaryColor = _toPrimaryColor;
    _toSecondaryColor = _deriveSecondary(widget.liquidColor);
    _fromSecondaryColor = _toSecondaryColor;

    // Chu kỳ sóng biển dài, cuộn êm dịu và tiết kiệm tài nguyên khung hình
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4800),
      value: 0.25,
    );

    _transitionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 760),
      value: 1.0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAmbientTicker();
  }

  @override
  void didUpdateWidget(covariant LiquidGlassProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.animate != widget.animate) {
      _syncAmbientTicker();
    }

    final nextProgress = widget.progress.clamp(0.0, 1.0);
    final nextPrimary = widget.liquidColor;
    final nextSecondary = _deriveSecondary(nextPrimary);

    final progressChanged = (nextProgress - _toProgress).abs() > 0.001;
    final colorChanged =
        nextPrimary != _toPrimaryColor || nextSecondary != _toSecondaryColor;

    if (progressChanged || colorChanged) {
      final disableAnimations =
          MediaQuery.maybeDisableAnimationsOf(context) ?? false;

      _fromProgress = _currentAnimatedProgress();
      _toProgress = nextProgress;
      _fromPrimaryColor = _currentPrimaryColor();
      _toPrimaryColor = nextPrimary;
      _fromSecondaryColor = _currentSecondaryColor();
      _toSecondaryColor = nextSecondary;

      if (!widget.animate || disableAnimations) {
        _surgeStrength = 0.0;
        _transitionController.value = 1.0;
      } else {
        final delta = (_toProgress - _fromProgress).abs();
        _surgeStrength = progressChanged
            ? (0.28 + delta * 1.10).clamp(0.28, 1.10) *
                (_toProgress >= _fromProgress ? 1.0 : -1.0)
            : 0.18;
        _transitionController
          ..reset()
          ..forward();
      }
    }
  }

  void _syncAmbientTicker() {
    final disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final allowLoop = widget.animate &&
        !disableAnimations &&
        (!_isAutomatedTestBinding ||
            LiquidGlassProgressBar.allowAmbientLoopInTests);

    if (allowLoop) {
      if (!_ambientController.isAnimating) {
        _ambientController.repeat();
      }
    } else {
      if (_ambientController.isAnimating) {
        _ambientController.stop();
      }
    }
  }

  double _currentAnimatedProgress() {
    final eased = Curves.easeOutCubic.transform(_transitionController.value);
    return ui.lerpDouble(_fromProgress, _toProgress, eased)!.clamp(0.0, 1.0);
  }

  Color _currentPrimaryColor() {
    final eased = Curves.easeOutCubic.transform(_transitionController.value);
    return Color.lerp(_fromPrimaryColor, _toPrimaryColor, eased) ??
        _toPrimaryColor;
  }

  Color _currentSecondaryColor() {
    final eased = Curves.easeOutCubic.transform(_transitionController.value);
    return Color.lerp(_fromSecondaryColor, _toSecondaryColor, eased) ??
        _toSecondaryColor;
  }

  /// Tính sóng dâng tắt dần êm nhẹ (gentle damped swell) khi tiến trình thay đổi.
  double _currentSloshSurge() {
    final t = _transitionController.value;
    if (t >= 0.999 || _surgeStrength.abs() < 0.001) return 0.0;
    final decay = math.exp(-3.4 * t) * math.sin(t * math.pi * 2.0);
    return decay * _surgeStrength;
  }

  int _milestoneCount() {
    if (widget.labels != null && widget.labels!.isNotEmpty) {
      return widget.labels!.length;
    }
    if (widget.totalSteps != null && widget.totalSteps! > 0) {
      return widget.totalSteps!;
    }
    return 0;
  }

  int _activeStepIndex(int count, double currentProgress) {
    if (count <= 0) return -1;
    if (widget.currentStep != null) {
      return widget.currentStep!.clamp(0, count - 1);
    }
    if (count == 1) return 0;
    return (currentProgress * (count - 1)).round().clamp(0, count - 1);
  }

  @override
  void dispose() {
    _ambientController.dispose();
    _transitionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clampedHeight = widget.height.clamp(12.0, 44.0);
    final milestoneCount = _milestoneCount();
    final hasHeader = widget.leadingLabel != null ||
        widget.trailingLabel != null ||
        widget.showPercentage;

    return AnimatedBuilder(
      animation: Listenable.merge([_ambientController, _transitionController]),
      builder: (context, _) {
        final animProgress = _currentAnimatedProgress();
        final primaryColor = _currentPrimaryColor();
        final secondaryColor = _currentSecondaryColor();
        final sloshSurge = _currentSloshSurge();
        final activeIdx = _activeStepIndex(milestoneCount, animProgress);
        final pctInt = (animProgress * 100).round().clamp(0, 100);

        return Semantics(
          label: widget.semanticsLabel ?? widget.leadingLabel ?? 'Tiến trình',
          value: '$pctInt%',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (hasHeader) ...[
                _buildHeaderRow(pctInt: pctInt, primaryColor: primaryColor),
                const SizedBox(height: 5),
              ],
              // Thân ống thủy tinh trụ tròn + bóng khúc xạ ánh xanh đại dương phía dưới
              Container(
                height: clampedHeight,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(clampedHeight / 2),
                  boxShadow: [
                    BoxShadow(
                      color: primaryColor.withValues(
                        alpha: widget.onDarkSurface
                            ? (0.16 + 0.20 * animProgress)
                            : (0.10 + 0.16 * animProgress),
                      ),
                      blurRadius: 12,
                      spreadRadius: -2,
                      offset: const Offset(0, 4),
                    ),
                    BoxShadow(
                      color: const Color(0xFF082F49).withValues(
                        alpha: widget.onDarkSurface ? 0.24 : 0.06,
                      ),
                      blurRadius: 4,
                      offset: const Offset(0, 1.5),
                    ),
                  ],
                ),
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _LiquidGlassTubePainter(
                      progress: animProgress,
                      phase: _ambientController.value,
                      sloshSurge: sloshSurge,
                      primaryColor: primaryColor,
                      secondaryColor: secondaryColor,
                      shimmer: widget.shimmer,
                      onDarkSurface: widget.onDarkSurface,
                      waveIntensity: widget.waveIntensity.clamp(0.4, 2.2),
                      tickCount: milestoneCount > 1 ? milestoneCount : 4,
                    ),
                    size: Size(double.infinity, clampedHeight),
                  ),
                ),
              ),
              if (milestoneCount > 0) ...[
                const SizedBox(height: 6),
                _buildMilestonesRow(
                  count: milestoneCount,
                  activeIdx: activeIdx,
                  primaryColor: primaryColor,
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeaderRow({
    required int pctInt,
    required Color primaryColor,
  }) {
    final titleColor = widget.onDarkSurface
        ? Colors.white.withValues(alpha: 0.96)
        : PlantixTheme.textPrimary;
    final trailingColor = widget.onDarkSurface
        ? Colors.white.withValues(alpha: 0.86)
        : PlantixTheme.textSecondary;

    final pillBg = widget.onDarkSurface
        ? Color.lerp(
            Colors.white.withValues(alpha: 0.18),
            primaryColor.withValues(alpha: 0.36),
            0.35,
          )!
        : Color.lerp(Colors.white, primaryColor, 0.13)!;
    final pillBorder = widget.onDarkSurface
        ? Color.lerp(Colors.white, PlantixTheme.liquidSkyCrest, 0.45)!
            .withValues(alpha: 0.52)
        : primaryColor.withValues(alpha: 0.38);
    final pillTextColor = widget.onDarkSurface
        ? Colors.white
        : Color.lerp(primaryColor, const Color(0xFF082F49), 0.42)!;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (widget.leadingLabel != null)
          Expanded(
            child: Text(
              widget.leadingLabel!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.15,
                color: titleColor,
              ),
            ),
          )
        else
          const Spacer(),
        if (widget.trailingLabel != null) ...[
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              widget.trailingLabel!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: trailingColor,
              ),
            ),
          ),
        ],
        if (widget.showPercentage) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 2.5),
            decoration: BoxDecoration(
              color: pillBg,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: pillBorder, width: 1),
            ),
            child: Text(
              '$pctInt%',
              style: PlantixTheme.tabularValueStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: pillTextColor,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMilestonesRow({
    required int count,
    required int activeIdx,
    required Color primaryColor,
  }) {
    final labels = widget.labels;
    final interactive = widget.onStepTap != null;
    final deepAccentInk =
        Color.lerp(primaryColor, const Color(0xFF082F49), 0.44)!;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(count, (index) {
        final isCompleted = index < activeIdx;
        final isCurrent = index == activeIdx;
        final label = (labels != null && index < labels.length)
            ? labels[index]
            : 'B${index + 1}';

        final dropletSize = isCurrent ? 12.0 : (isCompleted ? 9.5 : 8.5);
        final dropletFill = isCurrent || isCompleted
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(primaryColor, PlantixTheme.liquidOceanFoam, 0.50)!,
                  primaryColor,
                ],
              )
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: widget.onDarkSurface
                    ? [
                        Colors.white.withValues(alpha: 0.30),
                        Colors.white.withValues(alpha: 0.14),
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.94),
                        const Color(0xFFE6F2FA),
                      ],
              );

        final dropletBorder = isCurrent
            ? (widget.onDarkSurface
                ? PlantixTheme.liquidOceanFoam
                : Color.lerp(primaryColor, const Color(0xFF082F49), 0.28)!)
            : isCompleted
                ? primaryColor.withValues(alpha: 0.62)
                : (widget.onDarkSurface
                    ? Colors.white.withValues(alpha: 0.38)
                    : PlantixTheme.inputBorder);

        final textColor = isCurrent
            ? (widget.onDarkSurface ? Colors.white : deepAccentInk)
            : isCompleted
                ? (widget.onDarkSurface
                    ? Colors.white.withValues(alpha: 0.90)
                    : PlantixTheme.textSecondary)
                : (widget.onDarkSurface
                    ? Colors.white.withValues(alpha: 0.64)
                    : PlantixTheme.textMuted);

        final node = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 15,
              child: Center(
                child: AnimatedContainer(
                  duration: PlantixTheme.fastSpringDuration,
                  curve: PlantixTheme.smoothCurve,
                  width: dropletSize,
                  height: dropletSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: dropletFill,
                    border: Border.all(
                      color: dropletBorder,
                      width: isCurrent ? 1.6 : 1.0,
                    ),
                    boxShadow: isCurrent
                        ? [
                            BoxShadow(
                              color: primaryColor.withValues(
                                alpha: widget.onDarkSurface ? 0.60 : 0.38,
                              ),
                              blurRadius: 8,
                              spreadRadius: 1,
                            ),
                          ]
                        : null,
                  ),
                  child: (isCurrent || isCompleted)
                      ? Align(
                          alignment: const Alignment(-0.35, -0.35),
                          child: Container(
                            width: isCurrent ? 3.5 : 2.6,
                            height: isCurrent ? 3.5 : 2.6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.92),
                            ),
                          ),
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: isCurrent ? 11.0 : 10.5,
                fontWeight: isCurrent
                    ? FontWeight.w800
                    : (isCompleted ? FontWeight.w700 : FontWeight.w600),
                color: textColor,
                height: 1.15,
              ),
            ),
          ],
        );

        return Expanded(
          child: interactive
              ? MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      widget.onStepTap!(index);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 2,
                        vertical: 2,
                      ),
                      child: node,
                    ),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: node,
                ),
        );
      }),
    );
  }
}

class _LiquidGlassTubePainter extends CustomPainter {
  final double progress;
  final double phase;
  final double sloshSurge;
  final Color primaryColor;
  final Color secondaryColor;
  final bool shimmer;
  final bool onDarkSurface;
  final double waveIntensity;
  final int tickCount;

  const _LiquidGlassTubePainter({
    required this.progress,
    required this.phase,
    required this.sloshSurge,
    required this.primaryColor,
    required this.secondaryColor,
    required this.shimmer,
    required this.onDarkSurface,
    required this.waveIntensity,
    required this.tickCount,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 2 || size.height <= 2) return;

    final w = size.width;
    final h = size.height;
    final radius = Radius.circular(h / 2);
    final tubeRect = Offset.zero & size;
    final tubeRRect = RRect.fromRectAndRadius(tubeRect, radius);
    final theta = phase * math.pi * 2.0;

    // 1. Vẽ thân ống thủy tinh rỗng (kính trong suốt & bóng lõm bên trong)
    canvas.save();
    canvas.clipRRect(tubeRRect);

    _paintGlassCavity(canvas, tubeRect);
    _paintCalibrationTicks(canvas, w, h);

    // 2. Vẽ làn nước xanh da trời dạng sóng biển nhẹ nhàng (không bong bóng)
    if (progress > 0.002) {
      _paintOceanWaveLiquid(canvas, w, h, theta);
    }

    // 3. Dải phản chiếu ánh sáng pha lê dọc mặt kính
    _paintGlassOverlayReflections(canvas, w, h);

    canvas.restore();

    // 4. Viền pha lê ngoài cùng sắc nét
    _paintOuterCrystalRim(canvas, tubeRRect);
  }

  void _paintGlassCavity(Canvas canvas, Rect rect) {
    final cavityColors = onDarkSurface
        ? [
            Colors.white.withValues(alpha: 0.22),
            const Color(0xFF092A3D).withValues(alpha: 0.40),
            const Color(0xFF051C2B).withValues(alpha: 0.54),
            Colors.white.withValues(alpha: 0.14),
          ]
        : [
            Colors.white.withValues(alpha: 0.90),
            const Color(0xFFEFF8FE).withValues(alpha: 0.84),
            const Color(0xFFDCEEFB).withValues(alpha: 0.88),
            Colors.white.withValues(alpha: 0.72),
          ];

    final bgPaint = Paint()
      ..shader = ui.Gradient.linear(
        rect.topCenter,
        rect.bottomCenter,
        cavityColors,
        const [0.0, 0.34, 0.80, 1.0],
      );
    canvas.drawRect(rect, bgPaint);

    // Bóng lõm nhẹ dọc mép trên bên trong thành ống thủy tinh
    final innerShadowPaint = Paint()
      ..shader = ui.Gradient.linear(
        rect.topCenter,
        Offset(rect.center.dx, rect.top + rect.height * 0.32),
        [
          const Color(0xFF0C4A6E).withValues(alpha: onDarkSurface ? 0.32 : 0.09),
          Colors.transparent,
        ],
      );
    canvas.drawRect(
      Rect.fromLTWH(rect.left, rect.top, rect.width, rect.height * 0.34),
      innerShadowPaint,
    );
  }

  void _paintCalibrationTicks(Canvas canvas, double w, double h) {
    if (tickCount < 2) return;
    final tickPaint = Paint()
      ..color = (onDarkSurface ? Colors.white : PlantixTheme.liquidOceanInk)
          .withValues(alpha: onDarkSurface ? 0.18 : 0.11)
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round;

    for (int i = 1; i < tickCount; i++) {
      final tx = w * (i / tickCount);
      canvas.drawLine(
        Offset(tx, h * 0.27),
        Offset(tx, h * 0.73),
        tickPaint,
      );
    }
  }

  void _paintOceanWaveLiquid(
    Canvas canvas,
    double w,
    double h,
    double theta,
  ) {
    final energy =
        (waveIntensity + sloshSurge.abs() * 0.95).clamp(0.45, 2.3);
    final fillX = (w * progress).clamp(0.0, w);
    final edgeFactor = progress >= 0.992 ? 0.0 : 1.0;
    final edgeAmp = (h * 0.095 * energy * edgeFactor).clamp(0.0, 3.2);
    final tiltLean = sloshSurge * (h * 0.18) * edgeFactor;

    // Biên đầu sóng biển uốn cong mềm mại (14 đoạn nhẹ 60fps)
    const edgeSteps = 14;
    double edgeXFor(double yFrac) {
      if (progress >= 0.995) return w + 1.0;
      final swellDx =
          math.sin(yFrac * math.pi * 1.4 - theta + 0.5) * edgeAmp +
              math.sin(yFrac * math.pi * 2.4 + theta) * (edgeAmp * 0.22);
      final leanDx = (0.5 - yFrac) * tiltLean;
      return (fillX + swellDx + leanDx).clamp(1.5, w + 1.0);
    }

    final liquidBodyPath = Path()..moveTo(-1, 0);
    final leadingCrestPath = Path();

    for (int i = 0; i <= edgeSteps; i++) {
      final yFrac = i / edgeSteps;
      final y = yFrac * h;
      final x = edgeXFor(yFrac);
      liquidBodyPath.lineTo(x, y);
      if (i == 0) {
        leadingCrestPath.moveTo(x, y);
      } else {
        leadingCrestPath.lineTo(x, y);
      }
    }
    liquidBodyPath
      ..lineTo(-1, h)
      ..close();

    // Cắt trong lòng sóng để mọi lớp sóng biển nằm gọn trong mực tiến trình
    canvas.save();
    canvas.clipPath(liquidBodyPath);

    // 2A. Nền nước xanh da trời -> xanh đại dương trong suốt nổi bật
    final topSky = Color.lerp(primaryColor, PlantixTheme.liquidSkyCrest, 0.48)!;
    final bottomRefract =
        Color.lerp(primaryColor, PlantixTheme.liquidSkyCrest, 0.30)!;
    final bodyPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(0, h),
        [
          topSky.withValues(alpha: 0.90),
          primaryColor.withValues(alpha: 0.95),
          secondaryColor.withValues(alpha: 0.96),
          bottomRefract.withValues(alpha: 0.88),
        ],
        const [0.0, 0.38, 0.82, 1.0],
      );
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bodyPaint);

    // 2B. Hai lớp sóng biển tần số thấp cuộn êm dịu + viền bọt sóng biển trắng-xanh
    _paintGentleOceanWaves(canvas, w, h, fillX, theta, energy);

    // 2C. Dải nắng phản chiếu êm dịu trôi nhẹ trên mặt sóng
    if (shimmer) {
      _paintSunlitShimmer(canvas, w, h, fillX, theta);
    }

    canvas.restore();

    // 2D. Viền bọt sóng biển trong mờ ở đầu làn nước (không có chấm bong bóng)
    if (progress < 0.992 && fillX > 4.0) {
      final softSeaFoamGlow = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Color.lerp(primaryColor, PlantixTheme.liquidOceanFoam, 0.78)!
            .withValues(alpha: 0.46);
      canvas.drawPath(leadingCrestPath, softSeaFoamGlow);

      final seaFoamRim = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.45
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = ui.Gradient.linear(
          Offset(fillX, 0),
          Offset(fillX, h),
          [
            Colors.white.withValues(alpha: 0.42),
            PlantixTheme.liquidOceanFoam.withValues(alpha: 0.96),
            Colors.white.withValues(alpha: 0.48),
          ],
          const [0.0, 0.48, 1.0],
        );
      canvas.drawPath(leadingCrestPath, seaFoamRim);
    }
  }

  /// Vẽ 2 lớp sóng biển tần số thấp cuộn nhịp nhàng + dải bọt sóng mờ dọc đỉnh sóng.
  void _paintGentleOceanWaves(
    Canvas canvas,
    double w,
    double h,
    double fillX,
    double theta,
    double energy,
  ) {
    final drawW = (fillX + 8.0).clamp(0.0, w);
    if (drawW <= 2.0) return;

    // 24 đoạn mượt mà, siêu nhẹ cho CPU/GPU 60fps
    const steps = 24;
    final backAmp = (h * 0.115 * energy).clamp(1.4, 3.8);
    final frontAmp = (h * 0.10 * energy).clamp(1.2, 3.3);
    final refSpan = math.max(w, 72.0);

    // Lớp sóng biển sâu (cuộn chậm, tần số thấp)
    final backSwell = Path()..moveTo(0, h);
    for (int i = 0; i <= steps; i++) {
      final x = drawW * (i / steps);
      final xNorm = x / refSpan;
      final y = h * 0.54 +
          math.sin(xNorm * math.pi * 2.2 - theta + 0.55) * backAmp;
      backSwell.lineTo(x, y);
    }
    backSwell
      ..lineTo(drawW, h)
      ..close();

    canvas.drawPath(
      backSwell,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, h * 0.36),
          Offset(0, h),
          [
            secondaryColor.withValues(alpha: 0.36),
            secondaryColor.withValues(alpha: 0.14),
          ],
        ),
    );

    // Lớp sóng mặt biển êm dịu + dải bọt sóng trắng-xanh trong mờ dọc đỉnh sóng
    final frontSwell = Path()..moveTo(0, 0);
    final seaFoamCrest = Path();
    for (int i = 0; i <= steps; i++) {
      final x = drawW * (i / steps);
      final xNorm = x / refSpan;
      final y = h * 0.42 +
          math.sin(xNorm * math.pi * 1.85 + theta) * frontAmp +
          math.sin(xNorm * math.pi * 3.1 - theta + 0.8) * (frontAmp * 0.22);
      frontSwell.lineTo(x, y);
      if (i == 0) {
        seaFoamCrest.moveTo(x, y);
      } else {
        seaFoamCrest.lineTo(x, y);
      }
    }
    frontSwell
      ..lineTo(drawW, 0)
      ..close();

    final crestTint =
        Color.lerp(primaryColor, PlantixTheme.liquidOceanFoam, 0.65)!;
    canvas.drawPath(
      frontSwell,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, h * 0.62),
          [
            crestTint.withValues(alpha: 0.42),
            Colors.white.withValues(alpha: 0.04),
          ],
        ),
    );

    canvas.drawPath(
      seaFoamCrest,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.35
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(drawW, 0),
          [
            PlantixTheme.liquidOceanFoam.withValues(alpha: 0.22),
            Colors.white.withValues(alpha: 0.72),
            PlantixTheme.liquidOceanFoam.withValues(alpha: 0.56),
          ],
          const [0.0, 0.55, 1.0],
        ),
    );
  }

  void _paintSunlitShimmer(
    Canvas canvas,
    double w,
    double h,
    double fillX,
    double theta,
  ) {
    final cx = (phase % 1.0) * (w + 96.0) - 48.0;
    if (cx > fillX + 36.0) return;

    final bandW = (h * 2.5).clamp(32.0, 66.0);
    final bandH = h * 0.64;
    final paint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(-bandW * 0.5, 0),
        Offset(bandW * 0.5, 0),
        [
          Colors.white.withValues(alpha: 0.0),
          PlantixTheme.liquidOceanFoam.withValues(alpha: 0.30),
          Colors.white.withValues(alpha: 0.0),
        ],
        const [0.0, 0.5, 1.0],
      );

    canvas.save();
    canvas.translate(cx, h * (0.44 + 0.04 * math.sin(theta)));
    canvas.rotate(-0.26);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: bandW, height: bandH),
      paint,
    );
    canvas.restore();
  }

  void _paintGlassOverlayReflections(Canvas canvas, double w, double h) {
    // Dải phản chiếu thủy tinh cong sắc nét dọc mép trên
    final topInset = (h * 0.34).clamp(6.0, 16.0);
    final streakW = math.max(0.0, w - topInset * 2.0);
    final streakH = (h * 0.24).clamp(2.4, 6.5);
    if (streakW > 6.0) {
      final streakRect = Rect.fromLTWH(topInset, h * 0.11, streakW, streakH);
      final streakPaint = Paint()
        ..shader = ui.Gradient.linear(
          streakRect.centerLeft,
          streakRect.centerRight,
          [
            Colors.white.withValues(alpha: 0.10),
            Colors.white.withValues(alpha: onDarkSurface ? 0.60 : 0.78),
            Colors.white.withValues(alpha: onDarkSurface ? 0.40 : 0.54),
            Colors.white.withValues(alpha: 0.10),
          ],
          const [0.0, 0.22, 0.78, 1.0],
        );
      canvas.drawRRect(
        RRect.fromRectAndRadius(streakRect, Radius.circular(streakH)),
        streakPaint,
      );
    }

    // Vệt sáng phản xạ mảnh ở cạnh đáy ống thủy tinh
    final bottomInset = (h * 0.46).clamp(8.0, 20.0);
    final bottomW = math.max(0.0, w - bottomInset * 2.0);
    if (bottomW > 6.0) {
      final bottomRect = Rect.fromLTWH(bottomInset, h * 0.81, bottomW, 1.6);
      final bottomPaint = Paint()
        ..shader = ui.Gradient.linear(
          bottomRect.centerLeft,
          bottomRect.centerRight,
          [
            Colors.transparent,
            PlantixTheme.liquidOceanFoam
                .withValues(alpha: onDarkSurface ? 0.45 : 0.58),
            Colors.transparent,
          ],
          const [0.0, 0.5, 1.0],
        );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bottomRect, const Radius.circular(999)),
        bottomPaint,
      );
    }
  }

  void _paintOuterCrystalRim(Canvas canvas, RRect rrect) {
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..shader = ui.Gradient.linear(
        Offset(0, rrect.top),
        Offset(0, rrect.bottom),
        onDarkSurface
            ? [
                Colors.white.withValues(alpha: 0.68),
                Colors.white.withValues(alpha: 0.24),
                PlantixTheme.liquidSkyCrest.withValues(alpha: 0.52),
              ]
            : [
                Colors.white.withValues(alpha: 0.96),
                PlantixTheme.liquidOceanBorder.withValues(alpha: 0.78),
                primaryColor.withValues(alpha: 0.38),
              ],
        const [0.0, 0.55, 1.0],
      );
    canvas.drawRRect(rrect.deflate(0.6), rimPaint);
  }

  @override
  bool shouldRepaint(covariant _LiquidGlassTubePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.phase != phase ||
        oldDelegate.sloshSurge != sloshSurge ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.secondaryColor != secondaryColor ||
        oldDelegate.shimmer != shimmer ||
        oldDelegate.onDarkSurface != onDarkSurface ||
        oldDelegate.waveIntensity != waveIntensity ||
        oldDelegate.tickCount != tickCount;
  }
}
