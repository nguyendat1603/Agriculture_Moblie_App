import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/farm_plot_models.dart';
import '../../../domain/services/adaptive_feeding_schedule_service.dart';
import '../../state/agri_library_controller.dart';
import '../../state/farm_plot_controller.dart';
import '../../widgets/expandable_text.dart';
import '../../widgets/scientific_source_badge.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';

/// Màn hình Lịch bón phân tự co giãn theo thời tiết & sự cố quá liều (Adaptive Feeding Calendar).
/// Đồng bộ trực tiếp với mảnh vườn đang chọn, thẻ cảnh báo quá liều trong `bed.notes`,
/// thời tiết thực địa và nhật ký chăm sóc hàng ngày (`DailyCareLog`).
class AdaptiveFeedingCalendarScreen extends StatefulWidget {
  final FarmPlotController farmController;
  final AgriLibraryController library;
  final VoidCallback? onOpenSubstitution;
  final VoidCallback? onOpenAiTab;

  const AdaptiveFeedingCalendarScreen({
    super.key,
    required this.farmController,
    required this.library,
    this.onOpenSubstitution,
    this.onOpenAiTab,
  });

  @override
  State<AdaptiveFeedingCalendarScreen> createState() =>
      _AdaptiveFeedingCalendarScreenState();
}

class _AdaptiveFeedingCalendarScreenState
    extends State<AdaptiveFeedingCalendarScreen> {
  final AdaptiveFeedingScheduleService _scheduleService =
      const AdaptiveFeedingScheduleService();

  /// `null` => Thời tiết thực tế hiện tại; hoặc `'heavyRain'` / `'extremeSunny'`.
  String? _simulatedWeatherScenario;

  /// Bật/tắt chế độ xem trước `+3 ngày tạm ngưng quá liều`.
  bool _previewOverdosePause = false;

  void _selectRealMode() {
    setState(() {
      _simulatedWeatherScenario = null;
      _previewOverdosePause = false;
    });
  }

  void _selectWeatherPreview(String scenario) {
    setState(() {
      _simulatedWeatherScenario =
          _simulatedWeatherScenario == scenario ? null : scenario;
    });
  }

  void _toggleOverdosePreview() {
    setState(() {
      _previewOverdosePause = !_previewOverdosePause;
    });
  }

  Future<void> _handleToggleTodayCareTask(
    BuildContext context,
    FeedingScheduleEvent event,
  ) async {
    final task = event.linkedCareTask;
    if (task == null) return;
    final wasDone = widget.farmController.isCareTaskDoneToday(task);
    await widget.farmController.setCareTaskDone(task, !wasDone);
    if (!context.mounted) return;
    final statusMsg = !wasDone
        ? 'Đã đánh dấu hoàn thành: ${task.labelVi}'
        : 'Đã bỏ đánh dấu: ${task.labelVi}';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(statusMsg),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.farmController, widget.library]),
      builder: (context, _) {
        final plot = widget.farmController.activePlot;
        final weather = widget.farmController.activeWeather;

        if (plot == null) {
          return Scaffold(
            backgroundColor: PlantixTheme.background,
            appBar: AppBar(
              title: const Text('Lịch bón phân tự co giãn'),
            ),
            body: _buildEmptyPlotState(),
          );
        }

        final detectedPause = _scheduleService.parseActivePauseFromPlot(plot);
        final int? overridePauseDays = _previewOverdosePause
            ? ((detectedPause?.remainingPauseDays ?? 0) + 3).clamp(3, 14)
            : null;

        final plan = _scheduleService.generatePlan(
          plot: plot,
          library: widget.library,
          weather: weather,
          todayCareLog: widget.farmController.todayCareLog,
          overridePauseDays: overridePauseDays,
          simulatedWeatherScenario: _simulatedWeatherScenario,
        );

        return Scaffold(
          backgroundColor: PlantixTheme.background,
          appBar: AppBar(
            title: const Text('Lịch bón phân tự co giãn'),
            actions: [
              if (widget.onOpenSubstitution != null)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Tactile3DIconButton(
                    icon: Icons.swap_horiz_rounded,
                    tooltip: 'Quy đổi phân bón có sẵn',
                    variant: TactileButtonVariant.tonal,
                    size: 38,
                    onPressed: widget.onOpenSubstitution,
                  ),
                ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
            children: [
              if (widget.farmController.plots.length > 1) ...[
                _buildPlotSwitcher(plot),
                const SizedBox(height: 8),
              ],
              StaggeredFadeSlide(
                index: 0,
                child: _buildSummaryHeroBanner(plot, plan),
              ),
              if (plan.hasActivePause) ...[
                const SizedBox(height: 8),
                StaggeredFadeSlide(
                  index: 1,
                  child: _buildOverdosePauseBanner(plan.activePause!),
                ),
              ],
              const SizedBox(height: 8),
              StaggeredFadeSlide(
                index: 2,
                child: _buildSimulationPreviewCard(plan),
              ),
              if (widget.onOpenSubstitution != null ||
                  widget.onOpenAiTab != null) ...[
                const SizedBox(height: 7),
                StaggeredFadeSlide(
                  index: 3,
                  child: _buildQuickToolShortcuts(),
                ),
              ],
              const SizedBox(height: 14),
              _buildTimelineHeader(plan),
              const SizedBox(height: 8),
              _buildElasticMilestonesStrip(plan),
              const SizedBox(height: 10),
              if (plan.events.isEmpty)
                _buildNoBedsCard()
              else
                ...List.generate(plan.events.length, (idx) {
                  final event = plan.events[idx];
                  final isLast = idx == plan.events.length - 1;
                  return StaggeredFadeSlide(
                    index: idx.clamp(0, 6),
                    child: _buildTimelineEventRow(
                      context: context,
                      event: event,
                      isLast: isLast,
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPlotSwitcher(FarmPlot activePlot) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: widget.farmController.plots.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final p = widget.farmController.plots[index];
          final selected = p.id == activePlot.id;
          return GestureDetector(
            behavior: HitTestBehavior.translucent,
            onLongPress: () => PressToExpandText.showFullTextSheet(
              context,
              text: p.name,
              title: 'Tên mảnh vườn',
            ),
            child: Tactile3DPillChip(
              label: p.name,
              icon: selected ? Icons.eco_rounded : Icons.grass_rounded,
              selected: selected,
              compact: true,
              onTap: () => widget.farmController.selectPlot(p.id),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSummaryHeroBanner(FarmPlot plot, AdaptiveFeedingPlan plan) {
    final (badgeBg, badgeBorder, badgeText, badgeIcon, iconAsset) =
        switch (plan.weatherImpact) {
      WeatherImpactLevel.heavyRain => (
          const Color(0xFFE0F2FE),
          const Color(0xFF7DD3FC),
          PlantixTheme.skyBlue,
          Icons.thunderstorm_rounded,
          'weather_rain_3d.png',
        ),
      WeatherImpactLevel.extremeHeat => (
          PlantixTheme.amberTint,
          const Color(0xFFFCD34D),
          PlantixTheme.amberText,
          Icons.wb_sunny_rounded,
          'weather_sun_3d.png',
        ),
      WeatherImpactLevel.favorable => (
          PlantixTheme.emeraldTint,
          PlantixTheme.emeraldBorder,
          PlantixTheme.healthyText,
          Icons.eco_rounded,
          'fertilizer_npk_3d.png',
        ),
    };

    final ecDisplay = plan.effectiveTargetEc != plan.targetEc
        ? '${plan.targetEc.toStringAsFixed(2)} → ${plan.effectiveTargetEc.toStringAsFixed(2)}'
        : plan.targetEc.toStringAsFixed(2);

    final elasticState = _computeElasticCycleState(plan);

    return Clay3DCard(
      elevated: true,
      isLiquidGreen: true,
      liquidTone: LiquidGlassTone.deep,
      liquidTintColor: elasticState.heroTint,
      liquidSecondaryTintColor: elasticState.heroSecondaryTint,
      liquidWaveIntensity: elasticState.waveIntensity,
      borderColor: Colors.white.withValues(alpha: 0.24),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Clay3DIcon(
                iconAsset,
                size: 42,
                fallbackIcon: badgeIcon,
                fallbackColor: PlantixTheme.primary,
                backgroundColor: Colors.white.withValues(alpha: 0.94),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PressToExpandText(
                      plot.name,
                      maxLines: 2,
                      softWrap: true,
                      expandOnTap: true,
                      sheetTitle: 'Tên mảnh vườn',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.25,
                        color: Colors.white,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3.5),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8.5,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: BorderRadius.circular(
                              PlantixTheme.radiusBadge,
                            ),
                            border: Border.all(color: badgeBorder, width: 1),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(badgeIcon, size: 13, color: badgeText),
                              const SizedBox(width: 4),
                              PressToExpandText(
                                plan.weatherImpactBadge,
                                maxLines: 1,
                                expandOnTap: true,
                                sheetTitle: 'Ảnh hưởng thời tiết',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: badgeText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ScientificSourceBadge(
                          source: plan.isWeatherSimulated
                              ? 'FAO EcoCrop · Mô phỏng'
                              : 'Optimal Transport · Open-Meteo',
                          icon: Icons.verified_outlined,
                          onDarkSurface: true,
                        ),
                        PressToExpandText(
                          '${plot.beds.length} luống · ${plot.totalPlants} cây · ${plot.areaM2.toStringAsFixed(0)} m²',
                          maxLines: null,
                          overflow: TextOverflow.visible,
                          softWrap: true,
                          expandOnTap: true,
                          sheetTitle: 'Thông số mảnh vườn',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.90),
                            height: 1.22,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: PlantixTheme.glassPillDecoration(
              radius: PlantixTheme.radiusControl,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1.5),
                  child: Icon(
                    plan.isWeatherSimulated
                        ? Icons.science_rounded
                        : Icons.cloud_outlined,
                    size: 14.5,
                    color: Colors.white.withValues(alpha: 0.94),
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: PressToExpandText(
                    plan.weatherSummary,
                    maxLines: null,
                    overflow: TextOverflow.visible,
                    softWrap: true,
                    expandOnTap: true,
                    sheetTitle: 'Nhận định thời tiết thực địa',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          // Thanh tiến trình ống nước thủy tinh co giãn theo thời tiết & chu kỳ bón
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(10, 5.5, 10, 6.5),
            decoration: BoxDecoration(
              color: const Color(0xFF082417).withValues(alpha: 0.26),
              borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.22),
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildWaterTubeHeader(
                  title: 'Chu kỳ co giãn',
                  statusCaption: elasticState.statusCaption,
                  statusIcon: elasticState.statusIcon,
                  progress: elasticState.progress,
                  accentColor: elasticState.liquidColor,
                  onDarkSurface: true,
                ),
                const SizedBox(height: 4.5),
                LiquidGlassProgressBar(
                  progress: elasticState.progress,
                  height: 16,
                  liquidColor: elasticState.liquidColor,
                  secondaryLiquidColor: elasticState.secondaryLiquidColor,
                  showPercentage: false,
                  shimmer: true,
                  onDarkSurface: true,
                  waveIntensity: elasticState.waveIntensity,
                  semanticsLabel:
                      'Chu kỳ co giãn (${plan.horizonDays}N) · ${elasticState.statusCaption}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: _buildHeroMetricTile(
                  label: 'pH* Mục tiêu',
                  value: plan.targetPh.toStringAsFixed(2),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildHeroMetricTile(
                  label: 'EC* (mS/cm)',
                  value: ecDisplay,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildHeroMetricTile(
                  label: 'Đợt bón / 14N',
                  value: '${plan.fertilizeEvents.length} kỳ',
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1.5),
                child: Icon(
                  Icons.inventory_2_outlined,
                  size: 14.5,
                  color: Colors.white.withValues(alpha: 0.88),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: PressToExpandText(
                  _formatPrimaryFertilizerLabel(plan),
                  maxLines: 2,
                  softWrap: true,
                  expandOnTap: true,
                  sheetTitle: 'Phân bón chủ lực',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.96),
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
          if (plan.ecAdjustmentNote != null) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: PlantixTheme.amberTint.withValues(alpha: 0.96),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: PlantixTheme.amber.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.thermostat_rounded,
                      size: 15,
                      color: PlantixTheme.amberText,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: PressToExpandText(
                      plan.ecAdjustmentNote!,
                      maxLines: null,
                      overflow: TextOverflow.visible,
                      softWrap: true,
                      expandOnTap: true,
                      sheetTitle: 'Điều chỉnh EC theo thời tiết',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: PlantixTheme.amberText,
                        height: 1.32,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Tránh lặp lại tỉ lệ NPK trong ngoặc nếu tên phân bón đã chứa sẵn tỉ lệ đó.
  String _formatPrimaryFertilizerLabel(AdaptiveFeedingPlan plan) {
    final name = plan.primaryFertilizerName.trim();
    final npk = plan.primaryFertilizerNpk.trim();
    if (npk.isEmpty) {
      return 'Phân chủ lực: $name';
    }
    final normalizedName = name.toLowerCase().replaceAll(RegExp(r'\s+'), '');
    final normalizedNpk = npk.toLowerCase().replaceAll(RegExp(r'\s+'), '');
    final coreNpk = RegExp(r'\d+-\d+-\d+').firstMatch(normalizedNpk)?.group(0);
    final alreadyIncluded = normalizedName.contains(normalizedNpk) ||
        (coreNpk != null && normalizedName.contains(coreNpk));
    if (alreadyIncluded) {
      return 'Phân chủ lực: $name';
    }
    return 'Phân chủ lực: $name ($npk)';
  }

  Color _resolveHeaderInk(Color accentColor) {
    if (accentColor == PlantixTheme.pandanGreen) {
      return PlantixTheme.pandanInk;
    }
    if (accentColor == PlantixTheme.liquidOceanBlue ||
        accentColor == const Color(0xFF0369A1)) {
      return PlantixTheme.liquidOceanInk;
    }
    final hsl = HSLColor.fromColor(accentColor);
    return hsl
        .withLightness((hsl.lightness - 0.26).clamp(0.10, 0.42))
        .toColor();
  }

  /// Tiêu đề linh hoạt (`Wrap`) cho thanh ống nước co giãn: hiển thị gọn trên 1 hàng
  /// khi đủ chỗ và tự động xuống dòng sạch sẽ trên màn hình hẹp 360px–390px với 0 cắt chữ `...`.
  Widget _buildWaterTubeHeader({
    required String title,
    required String statusCaption,
    required IconData statusIcon,
    required double progress,
    required Color accentColor,
    required bool onDarkSurface,
  }) {
    final pctInt = (progress.clamp(0.0, 1.0) * 100).round().clamp(0, 100);
    final headerInk = _resolveHeaderInk(accentColor);
    final titleColor = onDarkSurface
        ? Colors.white.withValues(alpha: 0.96)
        : PlantixTheme.textPrimary;
    final captionColor =
        onDarkSurface ? Colors.white.withValues(alpha: 0.92) : headerInk;
    final pillBg = onDarkSurface
        ? Colors.white.withValues(alpha: 0.18)
        : Color.lerp(Colors.white, accentColor, 0.14)!;
    final pillBorder = onDarkSurface
        ? Colors.white.withValues(alpha: 0.34)
        : accentColor.withValues(alpha: 0.34);
    final pillTextColor = onDarkSurface ? Colors.white : headerInk;
    final statusBg = onDarkSurface
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.white.withValues(alpha: 0.74);
    final statusBorder = onDarkSurface
        ? Colors.white.withValues(alpha: 0.22)
        : accentColor.withValues(alpha: 0.28);

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: [
        PressToExpandText(
          title,
          maxLines: null,
          overflow: TextOverflow.visible,
          softWrap: true,
          expandOnTap: true,
          sheetTitle: 'Tiêu đề chu kỳ co giãn',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.15,
            color: titleColor,
            height: 1.2,
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7.5, vertical: 2),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
                  border: Border.all(color: statusBorder, width: 0.9),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(statusIcon, size: 12, color: captionColor),
                    const SizedBox(width: 4),
                    Flexible(
                      child: PressToExpandText(
                        statusCaption,
                        maxLines: null,
                        overflow: TextOverflow.visible,
                        softWrap: true,
                        expandOnTap: true,
                        sheetTitle: 'Trạng thái chu kỳ',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: captionColor,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: pillBg,
                borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
                border: Border.all(color: pillBorder, width: 1),
              ),
              child: SmoothMetricText(
                '$pctInt%',
                overflow: TextOverflow.visible,
                style: PlantixTheme.tabularValueStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: pillTextColor,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  _ElasticCycleVisualState _computeElasticCycleState(AdaptiveFeedingPlan plan) {
    final horizon = plan.horizonDays > 0 ? plan.horizonDays : 14;
    final completedTotal = plan.events.where((e) => e.isCompleted).length;
    final todayTasks =
        plan.todayEvents.where((e) => e.linkedCareTask != null).length;
    final todayDone = plan.todayEvents.where((e) => e.isCompleted).length;
    final todayBonus = todayTasks > 0 ? (todayDone / todayTasks) * 0.20 : 0.0;
    final nextFertOffset = plan.nextFertilizeEvent?.dayOffset;

    if (plan.hasActivePause) {
      final pauseDays = plan.remainingPauseDays;
      final pauseSpanFrac = (pauseDays / horizon).clamp(0.08, 0.65);
      final progress =
          (0.20 + pauseSpanFrac * 0.42 + todayBonus * 0.85).clamp(0.18, 0.84);
      final activeStep = (pauseDays / 3.2).round().clamp(1, 3);
      return _ElasticCycleVisualState(
        progress: progress,
        activeStep: activeStep,
        liquidColor: const Color(0xFF64748B),
        secondaryLiquidColor: const Color(0xFF334155),
        heroTint: const Color(0xFF145E52),
        heroSecondaryTint: const Color(0xFF22A699),
        waveIntensity: 1.35,
        statusCaption: 'Tưới xả · Bón lại +${pauseDays}N',
        statusIcon: Icons.water_drop_rounded,
      );
    }

    if (plan.weatherImpact == WeatherImpactLevel.heavyRain) {
      final shift = nextFertOffset ?? 2;
      final progress =
          (0.36 + (shift / horizon) * 0.60 + todayBonus * 0.75).clamp(0.32, 0.78);
      return _ElasticCycleVisualState(
        progress: progress,
        activeStep: shift >= 2 ? 1 : 0,
        liquidColor: const Color(0xFF0369A1),
        secondaryLiquidColor: const Color(0xFF1E3A8A),
        heroTint: const Color(0xFF115E59),
        heroSecondaryTint: const Color(0xFF0EA5B7),
        waveIntensity: 1.65,
        statusCaption: 'Co giãn +${shift}N tránh mưa',
        statusIcon: Icons.thunderstorm_rounded,
      );
    }

    if (plan.weatherImpact == WeatherImpactLevel.extremeHeat) {
      final progress = (0.72 + todayBonus * 0.90).clamp(0.65, 0.96);
      return _ElasticCycleVisualState(
        progress: progress,
        activeStep: 2,
        liquidColor: const Color(0xFFF59E0B),
        secondaryLiquidColor: const Color(0xFFEA580C),
        heroTint: const Color(0xFF1B643D),
        heroSecondaryTint: const Color(0xFF2FA364),
        waveIntensity: 1.30,
        statusCaption: 'Hạ EC 12% · Khối 1/3',
        statusIcon: Icons.wb_sunny_rounded,
      );
    }

    final eventFrac = plan.events.isNotEmpty
        ? (completedTotal / plan.events.length).clamp(0.0, 1.0)
        : 0.0;
    final progress = (0.56 + eventFrac * 0.20 + todayBonus).clamp(0.50, 1.0);
    final activeStep =
        (todayTasks > 0 && todayDone >= todayTasks) ? 3 : 2;

    return _ElasticCycleVisualState(
      progress: progress,
      activeStep: activeStep,
      liquidColor: PlantixTheme.pandanGreen,
      secondaryLiquidColor: PlantixTheme.pandanDeep,
      heroTint: PlantixTheme.primary,
      heroSecondaryTint: PlantixTheme.pandanGreen,
      waveIntensity: 1.0,
      statusCaption: todayDone > 0
          ? 'Xong $todayDone/$todayTasks việc hôm nay'
          : 'Ổn định · 2 tuần',
      statusIcon: todayDone > 0 ? Icons.task_alt_rounded : Icons.eco_rounded,
    );
  }

  Widget _buildHeroMetricTile({
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.86),
              ),
            ),
          ),
          const SizedBox(height: 1),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: SmoothMetricText(
              value,
              overflow: TextOverflow.visible,
              style: PlantixTheme.tabularValueStyle(
                fontSize: 13,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverdosePauseBanner(ActivePauseWindow pause) {
    final resumeDateStr = _formatDateShort(pause.resumeDate);
    final badgeTitle = pause.isManualOverride
        ? 'Mô phỏng tạm ngưng quá liều'
        : 'Đang tạm ngưng bón (Nhật ký sự cố)';

    return Clay3DCard(
      color: PlantixTheme.coralTint,
      borderColor: PlantixTheme.coral.withValues(alpha: 0.35),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: PlantixTheme.coral.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: PlantixTheme.coral.withValues(alpha: 0.28),
                  ),
                ),
                child: const Icon(
                  Icons.pause_circle_filled_rounded,
                  color: PlantixTheme.coral,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PressToExpandText(
                      badgeTitle,
                      maxLines: null,
                      overflow: TextOverflow.visible,
                      expandOnTap: true,
                      sheetTitle: 'Cảnh báo tạm ngưng bón',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: PlantixTheme.coralText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    PressToExpandText(
                      'Còn ${pause.remainingPauseDays} ngày ngưng phân · Dự kiến bón lại $resumeDateStr',
                      maxLines: null,
                      overflow: TextOverflow.visible,
                      expandOnTap: true,
                      sheetTitle: 'Thời gian tạm ngưng',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: PlantixTheme.coral,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: PlantixTheme.coral,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${pause.remainingPauseDays} ngày',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          PressToExpandText(
            pause.reason,
            maxLines: null,
            overflow: TextOverflow.visible,
            expandOnTap: true,
            sheetTitle: 'Chi tiết sự cố & Lý do tạm ngưng',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: PlantixTheme.coralText,
              height: 1.38,
            ),
          ),
          if (pause.affectedBedNames.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: pause.affectedBedNames.take(4).map((name) {
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: PlantixTheme.coral.withValues(alpha: 0.25),
                    ),
                  ),
                  child: PressToExpandText(
                    name,
                    maxLines: 1,
                    expandOnTap: true,
                    sheetTitle: 'Luống bị ảnh hưởng',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: PlantixTheme.coralText,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 8),
          const PressToExpandText(
            'Tất cả đợt bón hóa học đã được tự động dời qua cửa sổ tạm ngưng và thay bằng lịch tưới xả loãng + đo pH/EC.',
            maxLines: null,
            overflow: TextOverflow.visible,
            expandOnTap: true,
            sheetTitle: 'Quy trình phục hồi rễ',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: PlantixTheme.textSecondary,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSimulationPreviewCard(AdaptiveFeedingPlan plan) {
    final isRealSelected =
        _simulatedWeatherScenario == null && !_previewOverdosePause;
    final isRainSelected =
        _simulatedWeatherScenario == AdaptiveFeedingScheduleService.scenarioHeavyRain;
    final isHeatSelected = _simulatedWeatherScenario ==
        AdaptiveFeedingScheduleService.scenarioExtremeSunny;

    return Clay3DCard(
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  gradient: PlantixTheme.liquidGreenGlassGradient,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: PlantixTheme.liquidGreenBorder.withValues(alpha: 0.85),
                    width: 1,
                  ),
                ),
                child: const Icon(
                  Icons.tune_rounded,
                  size: 14.5,
                  color: PlantixTheme.primary,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Xem trước độ co giãn lịch theo tình huống',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                    height: 1.22,
                  ),
                ),
              ),
              if (!isRealSelected)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: GestureDetector(
                    onTap: _selectRealMode,
                    child: const Text(
                      'Đặt lại',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: PlantixTheme.primary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 7,
            runSpacing: 6,
            children: [
              Tactile3DPillChip(
                label: 'Thực tế hiện tại',
                icon: Icons.my_location_rounded,
                selected: isRealSelected,
                compact: true,
                onTap: _selectRealMode,
              ),
              Tactile3DPillChip(
                label: 'Giả lập mưa to >80%',
                icon: Icons.thunderstorm_rounded,
                selected: isRainSelected,
                selectedColor: PlantixTheme.skyBlue,
                compact: true,
                onTap: () => _selectWeatherPreview(
                  AdaptiveFeedingScheduleService.scenarioHeavyRain,
                ),
              ),
              Tactile3DPillChip(
                label: 'Giả lập nắng 37°C',
                icon: Icons.wb_sunny_rounded,
                selected: isHeatSelected,
                selectedColor: PlantixTheme.amber,
                compact: true,
                onTap: () => _selectWeatherPreview(
                  AdaptiveFeedingScheduleService.scenarioExtremeSunny,
                ),
              ),
              Tactile3DPillChip(
                label: '+3 ngày tạm ngưng quá liều',
                icon: Icons.pause_circle_rounded,
                selected: _previewOverdosePause,
                selectedColor: PlantixTheme.coral,
                compact: true,
                onTap: _toggleOverdosePreview,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickToolShortcuts() {
    return Row(
      children: [
        if (widget.onOpenSubstitution != null)
          Expanded(
            child: Tactile3DButton(
              label: 'Quy đổi phân có sẵn',
              icon: Icons.swap_horiz_rounded,
              variant: TactileButtonVariant.tonal,
              compact: true,
              fullWidth: true,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8.5),
              onPressed: widget.onOpenSubstitution,
            ),
          ),
        if (widget.onOpenSubstitution != null && widget.onOpenAiTab != null)
          const SizedBox(width: 8),
        if (widget.onOpenAiTab != null)
          Expanded(
            child: Tactile3DButton(
              label: 'Báo sự cố / Hỏi AI',
              icon: Icons.auto_awesome_rounded,
              variant: TactileButtonVariant.surface,
              compact: true,
              fullWidth: true,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8.5),
              onPressed: widget.onOpenAiTab,
            ),
          ),
      ],
    );
  }

  Widget _buildTimelineHeader(AdaptiveFeedingPlan plan) {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Lộ trình dinh dưỡng 14 ngày',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.25,
              color: PlantixTheme.textPrimary,
            ),
          ),
        ),
        LiquidGlassSurface.badge(
          tone: LiquidGlassTone.light,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Text(
            '${plan.events.length} mốc',
            style: PlantixTheme.tabularValueStyle(
              fontSize: 12,
              color: PlantixTheme.primaryDark,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildElasticMilestonesStrip(AdaptiveFeedingPlan plan) {
    final elasticState = _computeElasticCycleState(plan);
    return LiquidGlassSurface(
      borderRadius: PlantixTheme.radiusCard,
      padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
      tone: LiquidGlassTone.light,
      enableBlur: false,
      animate: false,
      showWaves: false,
      waveIntensity: elasticState.waveIntensity * 0.85,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildWaterTubeHeader(
            title: 'Mốc co giãn ${plan.horizonDays} ngày',
            statusCaption: elasticState.statusCaption,
            statusIcon: elasticState.statusIcon,
            progress: elasticState.progress,
            accentColor: elasticState.liquidColor,
            onDarkSurface: false,
          ),
          const SizedBox(height: 7),
          LiquidGlassProgressBar(
            progress: elasticState.progress,
            height: 20,
            liquidColor: elasticState.liquidColor,
            secondaryLiquidColor: elasticState.secondaryLiquidColor,
            showPercentage: false,
            shimmer: true,
            waveIntensity: elasticState.waveIntensity,
            labels: const ['N1', 'N4', 'N7', 'N10', 'N14'],
            currentStep: elasticState.activeStep,
            totalSteps: 5,
            semanticsLabel:
                'Mốc co giãn ${plan.horizonDays} ngày · ${elasticState.statusCaption}',
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineEventRow({
    required BuildContext context,
    required FeedingScheduleEvent event,
    required bool isLast,
  }) {
    final style = _resolveEventVisualStyle(event);
    final dayLabel = _formatDayHeader(event);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Cột đường trục thời gian bên trái
          SizedBox(
            width: 30,
            child: Column(
              children: [
                const SizedBox(height: 16),
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: style.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2.5),
                    boxShadow: [
                      BoxShadow(
                        color: style.accent.withValues(alpha: 0.28),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: PlantixTheme.border,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          // Thẻ sự kiện Soft 3D Clay
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Clay3DCard(
                isLiquidGreen: event.isCompleted,
                liquidTone: LiquidGlassTone.light,
                enableLiquidBlur: false,
                liquidWaveIntensity: 0.75,
                color: event.isCompleted
                    ? PlantixTheme.emeraldSurface
                    : PlantixTheme.surface,
                borderColor: event.isToday
                    ? style.accent.withValues(alpha: 0.45)
                    : PlantixTheme.border,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Hàng ngày & nhãn màu phân loại sự kiện
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: event.isToday
                                ? PlantixTheme.primary
                                : PlantixTheme.surfaceSubtle,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            dayLabel,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: event.isToday
                                  ? Colors.white
                                  : PlantixTheme.textSecondary,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: style.tint,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: style.accent.withValues(alpha: 0.28),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(style.icon, size: 13, color: style.text),
                              const SizedBox(width: 4),
                              Text(
                                style.badgeLabel,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: style.text,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Tiêu đề sự kiện
                    PressToExpandText(
                      event.title,
                      maxLines: 2,
                      expandOnTap: true,
                      sheetTitle: 'Công việc lịch bón',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                        color: PlantixTheme.textPrimary,
                        decoration: event.isCompleted
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    const SizedBox(height: 5),
                    // Chi tiết nông học
                    PressToExpandText(
                      event.detail,
                      maxLines: 3,
                      expandOnTap: true,
                      sheetTitle: 'Chi tiết khuyến nghị',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: PlantixTheme.textSecondary,
                        height: 1.42,
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Khung giờ khuyến nghị
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 15,
                          color: style.accent,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: PressToExpandText(
                            event.recommendedTimeWindow,
                            maxLines: 2,
                            expandOnTap: true,
                            sheetTitle: 'Khung giờ khuyến nghị',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: style.text,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Khung định lượng NPK & phân bón VN
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: PlantixTheme.surfaceSubtle,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: PlantixTheme.border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            event.eventType == FeedingEventType.fertilize
                                ? Icons.science_outlined
                                : Icons.analytics_outlined,
                            size: 15,
                            color: PlantixTheme.primary,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: PressToExpandText(
                              event.estimatedNpkSummary,
                              maxLines: 2,
                              expandOnTap: true,
                              sheetTitle: 'Định lượng NPK & Phân bón VN',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: PlantixTheme.textPrimary,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Ghi chú pha loãng EC / phục hồi nếu có
                    if (event.ecAdjustmentNote != null &&
                        event.ecAdjustmentNote!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: PlantixTheme.amberTint,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: PlantixTheme.amber.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.water_drop_outlined,
                              size: 15,
                              color: PlantixTheme.amberText,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: PressToExpandText(
                                event.ecAdjustmentNote!,
                                maxLines: 2,
                                expandOnTap: true,
                                sheetTitle: 'Ghi chú điều chỉnh EC',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: PlantixTheme.amberText,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    // Danh sách luống áp dụng
                    if (event.bedNames.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ...event.bedNames.take(3).map(
                                (name) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3.5,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient:
                                        PlantixTheme.liquidGreenGlassGradient,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: PlantixTheme.liquidGreenBorder
                                          .withValues(alpha: 0.78),
                                    ),
                                  ),
                                  child: PressToExpandText(
                                    name,
                                    maxLines: 1,
                                    expandOnTap: true,
                                    sheetTitle: 'Luống cây áp dụng',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: PlantixTheme.healthyText,
                                    ),
                                  ),
                                ),
                              ),
                          if (event.bedNames.length > 3)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3.5,
                              ),
                              decoration: BoxDecoration(
                                color: PlantixTheme.surfaceSubtle,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '+${event.bedNames.length - 3} luống',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: PlantixTheme.textSecondary,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                    // Nút hành động 1 chạm cho việc hôm nay hoặc mở công cụ liên quan
                    if (_hasCardActions(event)) ...[
                      const SizedBox(height: 12),
                      _buildCardActions(context, event),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _hasCardActions(FeedingScheduleEvent event) {
    if (event.isToday && event.linkedCareTask != null) return true;
    if (event.eventType == FeedingEventType.fertilize &&
        widget.onOpenSubstitution != null) {
      return true;
    }
    if (event.eventType == FeedingEventType.flushRecovery &&
        event.isToday &&
        widget.onOpenAiTab != null) {
      return true;
    }
    return false;
  }

  Widget _buildCardActions(BuildContext context, FeedingScheduleEvent event) {
    final actions = <Widget>[];

    if (event.isToday && event.linkedCareTask != null) {
      final task = event.linkedCareTask!;
      final isDone = event.isCompleted;
      final label = isDone
          ? 'Đã hoàn thành'
          : switch (task) {
              CareTaskType.fertilizing => 'Đánh dấu đã bón hôm nay',
              CareTaskType.phEcCheck => 'Đánh dấu đã đo pH/EC',
              CareTaskType.watering => 'Đánh dấu đã tưới xả',
              CareTaskType.pestControl => 'Đánh dấu đã hoàn thành',
            };
      actions.add(
        Tactile3DButton(
          label: label,
          icon: isDone
              ? Icons.check_circle_rounded
              : Icons.task_alt_rounded,
          variant: isDone
              ? TactileButtonVariant.tonal
              : TactileButtonVariant.primary,
          compact: true,
          onPressed: () => _handleToggleTodayCareTask(context, event),
        ),
      );
    }

    if (event.eventType == FeedingEventType.fertilize &&
        widget.onOpenSubstitution != null) {
      actions.add(
        Tactile3DButton(
          label: 'Đổi phân có sẵn',
          icon: Icons.swap_horiz_rounded,
          variant: TactileButtonVariant.surface,
          compact: true,
          onPressed: widget.onOpenSubstitution,
        ),
      );
    }

    if (event.eventType == FeedingEventType.flushRecovery &&
        event.isToday &&
        widget.onOpenAiTab != null) {
      actions.add(
        Tactile3DButton(
          label: 'Hỏi AI phục hồi',
          icon: Icons.auto_awesome_rounded,
          variant: TactileButtonVariant.surface,
          compact: true,
          onPressed: widget.onOpenAiTab,
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: actions,
    );
  }

  _EventVisualStyle _resolveEventVisualStyle(FeedingScheduleEvent event) {
    if (event.status == FeedingEventStatus.completed) {
      return const _EventVisualStyle(
        badgeLabel: 'Đã hoàn thành',
        accent: PlantixTheme.healthy,
        tint: PlantixTheme.healthyTint,
        text: PlantixTheme.healthyText,
        icon: Icons.check_circle_rounded,
      );
    }
    if (event.eventType == FeedingEventType.deferredRain ||
        event.status == FeedingEventStatus.deferred) {
      return const _EventVisualStyle(
        badgeLabel: 'Dời do mưa',
        accent: PlantixTheme.skyBlue,
        tint: PlantixTheme.skyTint,
        text: PlantixTheme.skyBlue,
        icon: Icons.thunderstorm_rounded,
      );
    }
    if (event.status == FeedingEventStatus.adjusted) {
      return const _EventVisualStyle(
        badgeLabel: 'Điều chỉnh nắng',
        accent: PlantixTheme.amber,
        tint: PlantixTheme.amberTint,
        text: PlantixTheme.amberText,
        icon: Icons.wb_sunny_rounded,
      );
    }
    if (event.eventType == FeedingEventType.flushRecovery ||
        event.status == FeedingEventStatus.recovery) {
      return const _EventVisualStyle(
        badgeLabel: 'Tưới xả / Đo pH-EC',
        accent: PlantixTheme.coral,
        tint: PlantixTheme.coralTint,
        text: PlantixTheme.coralText,
        icon: Icons.water_drop_rounded,
      );
    }
    if (event.eventType == FeedingEventType.phEcCheck) {
      return const _EventVisualStyle(
        badgeLabel: 'Tưới xả / Đo pH-EC',
        accent: PlantixTheme.soilOlive,
        tint: PlantixTheme.soilOliveTint,
        text: PlantixTheme.soilOlive,
        icon: Icons.science_rounded,
      );
    }
    return const _EventVisualStyle(
      badgeLabel: 'Bón thúc',
      accent: PlantixTheme.primary,
      tint: PlantixTheme.emeraldTint,
      text: PlantixTheme.healthyText,
      icon: Icons.eco_rounded,
    );
  }

  Widget _buildEmptyPlotState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Clay3DCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Clay3DIcon(
                'farm_plot_3d.png',
                size: 56,
                fallbackIcon: Icons.landscape_rounded,
                fallbackColor: PlantixTheme.primary,
              ),
              const SizedBox(height: 12),
              const Text(
                'Chưa có mảnh vườn nào',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: PlantixTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Hãy tạo mảnh vườn và thêm luống cây để hệ thống tự động lập lịch bón phân thích ứng 14 ngày.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: PlantixTheme.textSecondary,
                  height: 1.4,
                ),
              ),
              if (widget.onOpenAiTab != null) ...[
                const SizedBox(height: 14),
                Tactile3DButton(
                  label: 'Mở Trợ lý AI tạo vườn',
                  icon: Icons.auto_awesome_rounded,
                  onPressed: widget.onOpenAiTab,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNoBedsCard() {
    return Clay3DCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          const Icon(
            Icons.calendar_today_rounded,
            size: 32,
            color: PlantixTheme.textMuted,
          ),
          const SizedBox(height: 8),
          const Text(
            'Mảnh vườn chưa có luống cây trồng',
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: PlantixTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Thêm ít nhất 1 luống cây để tự động tính lịch bón thúc NPK và điều chỉnh theo thời tiết.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: PlantixTheme.textSecondary,
            ),
          ),
          if (widget.onOpenAiTab != null) ...[
            const SizedBox(height: 12),
            Tactile3DButton(
              label: 'Thêm cây qua Trợ lý AI',
              icon: Icons.auto_awesome_rounded,
              compact: true,
              onPressed: widget.onOpenAiTab,
            ),
          ],
        ],
      ),
    );
  }

  String _formatDayHeader(FeedingScheduleEvent event) {
    final dateStr = _formatDateShort(event.date);
    if (event.dayOffset == 0) return 'Hôm nay · $dateStr';
    if (event.dayOffset == 1) return 'Ngày mai · $dateStr';
    return '+${event.dayOffset} ngày · $dateStr';
  }

  String _formatDateShort(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd/$mm';
  }
}

class _EventVisualStyle {
  final String badgeLabel;
  final Color accent;
  final Color tint;
  final Color text;
  final IconData icon;

  const _EventVisualStyle({
    required this.badgeLabel,
    required this.accent,
    required this.tint,
    required this.text,
    required this.icon,
  });
}

class _ElasticCycleVisualState {
  final double progress;
  final int activeStep;
  final Color liquidColor;
  final Color secondaryLiquidColor;
  final Color heroTint;
  final Color heroSecondaryTint;
  final double waveIntensity;
  final String statusCaption;
  final IconData statusIcon;

  const _ElasticCycleVisualState({
    required this.progress,
    required this.activeStep,
    required this.liquidColor,
    required this.secondaryLiquidColor,
    required this.heroTint,
    required this.heroSecondaryTint,
    required this.waveIntensity,
    required this.statusCaption,
    required this.statusIcon,
  });
}
