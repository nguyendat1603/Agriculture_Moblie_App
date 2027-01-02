import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';

double _tubeCornerRadius(double height) => (height * 0.36).clamp(5.0, 9.0);

class _LiquidPalette {
  final Color crest;
  final Color foam;
  final Color border;
  final Color ink;
  final Color cavityMid;
  final Color cavityLow;
  final Color cavityShadow;

  const _LiquidPalette({
    required this.crest,
    required this.foam,
    required this.border,
    required this.ink,
    required this.cavityMid,
    required this.cavityLow,
    required this.cavityShadow,
  });

  factory _LiquidPalette.fromPrimary(Color primary) {
    if (primary == PlantixTheme.pandanGreen ||
        primary == PlantixTheme.pandanDeep ||
        primary == PlantixTheme.canopyGreen ||
        primary == PlantixTheme.primary) {
      return const _LiquidPalette(
        crest: PlantixTheme.pandanLight,
        foam: PlantixTheme.pandanTint,
        border: PlantixTheme.pandanBorder,
        ink: PlantixTheme.pandanInk,
        cavityMid: Color(0xFFF1FBF4),
        cavityLow: Color(0xFFDFF4E5),
        cavityShadow: Color(0xFF0D4421),
      );
    }
    if (primary == PlantixTheme.liquidOceanBlue ||
        primary == PlantixTheme.liquidOceanDeep ||
        primary == const Color(0xFF0369A1)) {
      return const _LiquidPalette(
        crest: PlantixTheme.liquidSkyCrest,
        foam: PlantixTheme.liquidOceanFoam,
        border: PlantixTheme.liquidOceanBorder,
        ink: PlantixTheme.liquidOceanInk,
        cavityMid: Color(0xFFEFF8FE),
        cavityLow: Color(0xFFDCEEFB),
        cavityShadow: Color(0xFF0C4A6E),
      );
    }
    final hsl = HSLColor.fromColor(primary);
    final crest = Color.lerp(primary, Colors.white, 0.45)!;
    final foam = Color.lerp(primary, Colors.white, 0.84)!;
    final border = Color.lerp(primary, Colors.white, 0.54)!;
    final ink = hsl
        .withLightness((hsl.lightness - 0.28).clamp(0.10, 0.42))
        .withSaturation((hsl.saturation + 0.05).clamp(0.0, 1.0))
        .toColor();
    return _LiquidPalette(
      crest: crest,
      foam: foam,
      border: border,
      ink: ink,
      cavityMid: Color.lerp(Colors.white, foam, 0.65)!,
      cavityLow: Color.lerp(Colors.white, border, 0.42)!,
      cavityShadow: ink,
    );
  }
}

/// Thanh tiến trình dạng ống nước thủy tinh trong suốt (`LiquidGlassProgressBar`)
/// mặc định dùng màu xanh lá dứa (`PlantixTheme.pandanGreen`) với chuyển động sóng nhẹ:
/// - Thân ống thủy tinh trụ bo sắc trong suốt với viền pha lê, bóng lõm bên trong
///   và dải phản chiếu ánh sáng cong dọc mép trên
/// - Sóng tần số thấp cuộn êm dịu hai lớp, viền bọt sáng trong mờ tinh tế và hiệu ứng
///   sóng dâng nhẹ tự nhiên khi `progress` thay đổi
/// - Không có bong bóng/chấm tròn gây rối mắt, tối ưu dựng hình 60fps trên di động
/// - Tùy chọn các nút mốc tuần / giai đoạn (`labels`, `currentStep`, `totalSteps`, `onStepTap`).
class LiquidGlassProgressBar extends StatefulWidget {
  /// Tiến trình chuẩn hóa trong `[0.0, 1.0]`.
  final double progress;

  /// Chiều cao của ống thủy tinh (mặc định `22.0`).
  final double height;

  /// Màu nước trong suốt chính (mặc định `PlantixTheme.pandanGreen`).
  final Color liquidColor;

  /// Màu nước lớp sâu / sóng phụ (tự suy ra theo `liquidColor` nếu bỏ trống).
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
    this.liquidColor = PlantixTheme.pandanGreen,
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
    if (widget.secondaryLiquidColor != null) {
      return widget.secondaryLiquidColor!;
    }
    if (primary == PlantixTheme.pandanGreen) {
      return Color.lerp(primary, PlantixTheme.pandanDeep, 0.48)!;
    }
    if (primary == PlantixTheme.liquidOceanBlue) {
      return Color.lerp(primary, PlantixTheme.liquidOceanDeep, 0.48)!;
    }
    final hsl = HSLColor.fromColor(primary);
    return hsl
        .withLightness((hsl.lightness - 0.20).clamp(0.08, 0.85))
        .withSaturation((hsl.saturation + 0.06).clamp(0.0, 1.0))
        .toColor();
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
        final palette = _LiquidPalette.fromPrimary(primaryColor);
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
                _buildHeaderRow(
                  pctInt: pctInt,
                  primaryColor: primaryColor,
                  palette: palette,
                ),
                const SizedBox(height: 5),
              ],
              // Thân ống thủy tinh bo sắc tỷ lệ chuẩn kỹ thuật
              Container(
                height: clampedHeight,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(
                    _tubeCornerRadius(clampedHeight),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: primaryColor.withValues(
                        alpha: widget.onDarkSurface
                            ? (0.14 + 0.16 * animProgress)
                            : (0.08 + 0.12 * animProgress),
                      ),
                      blurRadius: 10,
                      spreadRadius: -2,
                      offset: const Offset(0, 3),
                    ),
                    BoxShadow(
                      color: palette.cavityShadow.withValues(
                        alpha: widget.onDarkSurface ? 0.22 : 0.05,
                      ),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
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
                      palette: palette,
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
                  palette: palette,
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
    required _LiquidPalette palette,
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
        ? Color.lerp(Colors.white, palette.crest, 0.45)!
            .withValues(alpha: 0.52)
        : primaryColor.withValues(alpha: 0.38);
    final pillTextColor = widget.onDarkSurface ? Colors.white : palette.ink;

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
            padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 2.5),
            decoration: BoxDecoration(
              color: pillBg,
              borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
              border: Border.all(color: pillBorder, width: 1.0),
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
    required _LiquidPalette palette,
  }) {
    final labels = widget.labels;
    final interactive = widget.onStepTap != null;
    final deepAccentInk = palette.ink;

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
                  Color.lerp(primaryColor, palette.foam, 0.50)!,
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
                        palette.foam,
                      ],
              );

        final dropletBorder = isCurrent
            ? (widget.onDarkSurface ? palette.foam : palette.ink)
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
              height: 14,
              child: Center(
                child: AnimatedContainer(
                  duration: PlantixTheme.fastSpringDuration,
                  curve: PlantixTheme.smoothCurve,
                  width: dropletSize,
                  height: dropletSize,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(isCurrent ? 3.5 : 3.0),
                    gradient: dropletFill,
                    border: Border.all(
                      color: dropletBorder,
                      width: isCurrent ? 1.4 : 1.0,
                    ),
                    boxShadow: isCurrent
                        ? [
                            BoxShadow(
                              color: primaryColor.withValues(
                                alpha: widget.onDarkSurface ? 0.42 : 0.24,
                              ),
                              blurRadius: 5,
                              spreadRadius: 0,
                            ),
                          ]
                        : null,
                  ),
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
  final _LiquidPalette palette;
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
    required this.palette,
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
    final radius = Radius.circular(_tubeCornerRadius(h));
    final tubeRect = Offset.zero & size;
    final tubeRRect = RRect.fromRectAndRadius(tubeRect, radius);
    final theta = phase * math.pi * 2.0;

    // 1. Vẽ thân ống thủy tinh rỗng (kính trong suốt & bóng lõm bên trong)
    canvas.save();
    canvas.clipRRect(tubeRRect);

    _paintGlassCavity(canvas, tubeRect);
    _paintCalibrationTicks(canvas, w, h);

    // 2. Vẽ làn nước dạng sóng nhẹ nhàng (không bong bóng)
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
            palette.cavityShadow.withValues(alpha: 0.40),
            palette.cavityShadow.withValues(alpha: 0.56),
            Colors.white.withValues(alpha: 0.14),
          ]
        : [
            Colors.white.withValues(alpha: 0.90),
            palette.cavityMid.withValues(alpha: 0.84),
            palette.cavityLow.withValues(alpha: 0.88),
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
          palette.cavityShadow.withValues(alpha: onDarkSurface ? 0.32 : 0.09),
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
      ..color = (onDarkSurface ? Colors.white : palette.ink)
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

    // Biên đầu sóng uốn cong mềm mại (14 đoạn nhẹ 60fps)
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

    // Cắt trong lòng sóng để mọi lớp sóng nằm gọn trong mực tiến trình
    canvas.save();
    canvas.clipPath(liquidBodyPath);

    // 2A. Nền nước theo bảng màu sóng tự nhiên
    final topCrest = Color.lerp(primaryColor, palette.crest, 0.48)!;
    final bottomRefract = Color.lerp(primaryColor, palette.crest, 0.30)!;
    final bodyPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(0, h),
        [
          topCrest.withValues(alpha: 0.90),
          primaryColor.withValues(alpha: 0.95),
          secondaryColor.withValues(alpha: 0.96),
          bottomRefract.withValues(alpha: 0.88),
        ],
        const [0.0, 0.38, 0.82, 1.0],
      );
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), bodyPaint);

    // 2B. Hai lớp sóng tần số thấp cuộn êm dịu + viền bọt sáng trong mờ
    _paintGentleOceanWaves(canvas, w, h, fillX, theta, energy);

    // 2C. Dải nắng phản chiếu êm dịu trôi nhẹ trên mặt sóng
    if (shimmer) {
      _paintSunlitShimmer(canvas, w, h, fillX, theta);
    }

    canvas.restore();

    // 2D. Viền sáng trong mờ ở đầu làn nước (không có chấm bong bóng)
    if (progress < 0.992 && fillX > 4.0) {
      final softSeaFoamGlow = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Color.lerp(primaryColor, palette.foam, 0.78)!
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
            palette.foam.withValues(alpha: 0.96),
            Colors.white.withValues(alpha: 0.48),
          ],
          const [0.0, 0.48, 1.0],
        );
      canvas.drawPath(leadingCrestPath, seaFoamRim);
    }
  }

  /// Vẽ 2 lớp sóng tần số thấp cuộn nhịp nhàng + dải sáng mờ dọc đỉnh sóng.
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

    // Lớp sóng sâu (cuộn chậm, tần số thấp)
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

    // Lớp sóng mặt êm dịu + dải sáng trong mờ dọc đỉnh sóng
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

    final crestTint = Color.lerp(primaryColor, palette.foam, 0.65)!;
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
            palette.foam.withValues(alpha: 0.22),
            Colors.white.withValues(alpha: 0.72),
            palette.foam.withValues(alpha: 0.56),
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
          palette.foam.withValues(alpha: 0.30),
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
    // Viền sáng mảnh tiết chế dọc mép trên thành ống thủy tinh sắc nét
    final topInset = (h * 0.24).clamp(4.0, 10.0);
    final streakW = math.max(0.0, w - topInset * 2.0);
    final streakH = (h * 0.13).clamp(1.5, 3.0);
    if (streakW > 6.0) {
      final streakRect = Rect.fromLTWH(topInset, 1.5, streakW, streakH);
      final streakPaint = Paint()
        ..shader = ui.Gradient.linear(
          streakRect.centerLeft,
          streakRect.centerRight,
          [
            Colors.white.withValues(alpha: 0.06),
            Colors.white.withValues(alpha: onDarkSurface ? 0.36 : 0.56),
            Colors.white.withValues(alpha: onDarkSurface ? 0.26 : 0.40),
            Colors.white.withValues(alpha: 0.06),
          ],
          const [0.0, 0.20, 0.80, 1.0],
        );
      canvas.drawRRect(
        RRect.fromRectAndRadius(streakRect, Radius.circular(streakH * 0.5)),
        streakPaint,
      );
    }

    // Dải sáng khúc xạ mảnh ở cạnh đáy
    final bottomInset = (h * 0.32).clamp(6.0, 14.0);
    final bottomW = math.max(0.0, w - bottomInset * 2.0);
    if (bottomW > 6.0) {
      final bottomRect = Rect.fromLTWH(bottomInset, h - 2.2, bottomW, 1.2);
      final bottomPaint = Paint()
        ..shader = ui.Gradient.linear(
          bottomRect.centerLeft,
          bottomRect.centerRight,
          [
            Colors.transparent,
            palette.foam.withValues(alpha: onDarkSurface ? 0.32 : 0.44),
            Colors.transparent,
          ],
          const [0.0, 0.5, 1.0],
        );
      canvas.drawRRect(
        RRect.fromRectAndRadius(bottomRect, const Radius.circular(1.0)),
        bottomPaint,
      );
    }
  }

  void _paintOuterCrystalRim(Canvas canvas, RRect rrect) {
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..shader = ui.Gradient.linear(
        Offset(0, rrect.top),
        Offset(0, rrect.bottom),
        onDarkSurface
            ? [
                Colors.white.withValues(alpha: 0.56),
                Colors.white.withValues(alpha: 0.22),
                palette.crest.withValues(alpha: 0.42),
              ]
            : [
                Colors.white.withValues(alpha: 0.88),
                palette.border.withValues(alpha: 0.82),
                primaryColor.withValues(alpha: 0.34),
              ],
        const [0.0, 0.55, 1.0],
      );
    canvas.drawRRect(rrect.deflate(0.5), rimPaint);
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
