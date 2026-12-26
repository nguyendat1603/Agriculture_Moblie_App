import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../core/utils/vietnamese_text.dart';
import '../../../data/models/agri_models.dart';
import '../../../data/models/farm_plot_models.dart';
import '../../../domain/services/agri_ai_agent_service.dart';
import '../../state/agri_library_controller.dart';
import '../../state/farm_nutrition_controller.dart';
import '../../state/farm_plot_controller.dart';
import '../../widgets/mam_xanh_logo.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';
import '../tools/adaptive_feeding_calendar_screen.dart';
import '../tools/dosage_sprayer_calculator_screen.dart';
import '../tools/farm_economics_calculator_screen.dart';
import '../tools/fertilizer_substitution_screen.dart';
import '../tools/map_area_picker_screen.dart';
import '../tools/symptom_checker_screen.dart';
import '../tools/tank_mix_checker_screen.dart';

/// Tab 0: Trang trại — Giao diện Soft 3D Clay với sân khấu vườn 3D Isometric,
/// thời tiết GPS trực tiếp, thanh công cụ 3D, lịch chăm sóc hôm nay & luống cây.
class FarmManagementTab extends StatelessWidget {
  final FarmPlotController farmController;
  final AgriLibraryController library;
  final FarmNutritionController nutritionController;
  final VoidCallback onOpenAiTab;
  final VoidCallback onOpenLibraryTab;

  const FarmManagementTab({
    super.key,
    required this.farmController,
    required this.library,
    required this.nutritionController,
    required this.onOpenAiTab,
    required this.onOpenLibraryTab,
  });

  static const AgriAiAgentService _aiService = AgriAiAgentService();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([farmController, library, nutritionController]),
      builder: (context, _) {
        final plots = farmController.plots;
        final activePlot = farmController.activePlot;
        final weather = farmController.activeWeather;
        final AiFarmReport? aiReport = activePlot == null
            ? null
            : _aiService.analyzePlot(
                plot: activePlot,
                library: library,
                weather: weather,
              );

        return Scaffold(
          backgroundColor: PlantixTheme.background,
          appBar: AppBar(
            backgroundColor: PlantixTheme.background,
            surfaceTintColor: Colors.transparent,
            titleSpacing: 16,
            title: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                MamXanhLogo(size: 30, borderRadius: 10),
                SizedBox(width: 9),
                Flexible(
                  child: Text(
                    'Mầm Xanh',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Center(
                  child: Tactile3DButton(
                    label: 'Tạo ruộng',
                    icon: Icons.add_rounded,
                    compact: true,
                    borderRadius: 999,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    onPressed: () => _showCreatePlotSheet(context),
                  ),
                ),
              ),
            ],
          ),
          body: activePlot == null
              ? _buildEmptyState(context)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                  children: [
                    // 1. Plot switcher chips (Tactile3DPillChip)
                    if (plots.isNotEmpty) ...[
                      SizedBox(
                        height: 44,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          clipBehavior: Clip.none,
                          itemCount: plots.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, idx) {
                            final plot = plots[idx];
                            final selected = plot.id == activePlot.id;
                            return Center(
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 220),
                                child: Tactile3DPillChip(
                                  label: plot.name,
                                  selected: selected,
                                  compact: true,
                                  icon: selected
                                      ? Icons.eco_rounded
                                      : Icons.grass_rounded,
                                  onTap: () =>
                                      farmController.selectPlot(plot.id),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],

                    // 2. Hero: Interactive IsometricFarmStage3D + Floating Weather + KPIs
                    StaggeredFadeSlide(
                      index: 0,
                      child: _buildActiveFarmHero(context, activePlot, weather),
                    ),

                    const SizedBox(height: 14),

                    // 3. Quick 3D Action Dock
                    StaggeredFadeSlide(
                      index: 1,
                      child: _buildQuickActionDock(context, activePlot),
                    ),

                    const SizedBox(height: 14),

                    // 3.5. Smart Nutrition Tools (Substitution, Tank-Mix, Adaptive Calendar)
                    StaggeredFadeSlide(
                      index: 2,
                      child: _buildNutritionToolsCard(context),
                    ),

                    const SizedBox(height: 14),

                    // 4. Daily Checklist ("Hôm nay")
                    if (aiReport != null) ...[
                      StaggeredFadeSlide(
                        index: 3,
                        child: _buildDailyCareChecklistCard(
                          aiReport,
                          weather,
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // 5. Compact Cultivation Mode Switcher
                    StaggeredFadeSlide(
                      index: 4,
                      child: _buildCultivationModeSection(activePlot),
                    ),

                    const SizedBox(height: 18),

                    // 6. Beds & Intercropping List
                    StaggeredFadeSlide(
                      index: 5,
                      child: _buildBedsHeader(context, activePlot),
                    ),
                    const SizedBox(height: 10),
                    if (activePlot.beds.isEmpty)
                      StaggeredFadeSlide(
                        index: 6,
                        child: _buildEmptyBedsCard(context),
                      )
                    else
                      for (var i = 0; i < activePlot.beds.length; i++)
                        StaggeredFadeSlide(
                          index: 6 + i,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _buildBedCard(context, activePlot.beds[i]),
                          ),
                        ),
                  ],
                ),
        );
      },
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Clay3DCard(
          elevated: true,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Clay3DIcon(
                'farm_plot_3d.png',
                size: 86,
                borderRadius: 24,
                float: true,
              ),
              const SizedBox(height: 16),
              const Text(
                'Chưa có thửa ruộng',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: PlantixTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Khoanh vùng bản đồ GPS để bắt đầu.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: PlantixTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 20),
              Tactile3DButton(
                label: 'Tạo ruộng mới',
                icon: Icons.add_location_alt_rounded,
                fullWidth: true,
                onPressed: () => _showCreatePlotSheet(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDeletePlot(BuildContext context, FarmPlot plot) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text(
            'Xóa thửa ruộng?',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          ),
          content: Text(
            '"${plot.name}" (${plot.areaM2.toStringAsFixed(0)} m², ${plot.beds.length} luống) sẽ bị xóa vĩnh viễn.',
            style: const TextStyle(fontSize: 13.5),
          ),
          actions: [
            Tactile3DButton(
              label: 'Hủy',
              variant: TactileButtonVariant.surface,
              compact: true,
              onPressed: () => Navigator.of(dialogCtx).pop(false),
            ),
            Tactile3DButton(
              label: 'Xóa',
              variant: TactileButtonVariant.danger,
              compact: true,
              onPressed: () => Navigator.of(dialogCtx).pop(true),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await farmController.deletePlot(plot.id);
    }
  }

  (Color, String) _sprayIndicator(WeatherAdvisory weather) {
    if (weather.sprayLevel == 'bad' ||
        weather.sprayLevel == 'avoid' ||
        weather.rainProbabilityPct >= 65) {
      return (PlantixTheme.coral, 'Tránh phun');
    }
    if (weather.sprayLevel == 'good' || weather.rainProbabilityPct < 35) {
      return (PlantixTheme.healthy, 'Tốt');
    }
    return (PlantixTheme.amber, 'Cân nhắc');
  }

  bool _isRainyWeather(WeatherAdvisory weather) {
    return weather.rainProbabilityPct >= 50 ||
        weather.recommendedWeatherScenario == 'heavyRain' ||
        weather.conditionVi.toLowerCase().contains('mưa');
  }

  Widget _buildActiveFarmHero(
    BuildContext context,
    FarmPlot plot,
    WeatherAdvisory weather,
  ) {
    final careLog = farmController.todayCareLog;
    final areaHa = plot.areaM2 / 10000.0;
    final isRaining = _isRainyWeather(weather);
    final (sprayDotColor, sprayLabel) = _sprayIndicator(weather);

    return Clay3DCard(
      elevated: true,
      borderRadius: 24,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Plot name + concise location/mode + Delete 3D icon button
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plot.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: PlantixTheme.textPrimary,
                        fontSize: 18.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.35,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_rounded,
                          size: 13,
                          color: PlantixTheme.primary,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            '${plot.locationLabel} · ${plot.cultivationMode.labelVi}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: PlantixTheme.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Tactile3DIconButton(
                icon: Icons.delete_outline_rounded,
                variant: TactileButtonVariant.surface,
                size: 36,
                iconSize: 18,
                circular: true,
                lipHeight: 2.5,
                tooltip: 'Xóa thửa ruộng',
                customIconColor: PlantixTheme.textMuted,
                onPressed: () => _confirmDeletePlot(context, plot),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Interactive 3D Isometric Farm Stage + Floating Weather 3D Clay Icon
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isRaining
                    ? const [Color(0xFFEEF6FB), Color(0xFFE7F2EE)]
                    : const [Color(0xFFF3FAF1), Color(0xFFE8F4EC)],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: PlantixTheme.primaryBorder.withValues(alpha: 0.75),
                width: 1,
              ),
            ),
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(17),
                  child: IsometricFarmStage3D(
                    plot: plot,
                    wateringDone: careLog.wateringDone,
                    fertilizingDone: careLog.fertilizingDone,
                    isRaining: isRaining,
                    height: 174,
                  ),
                ),
                // Floating 3D Clay Weather Icon badge
                Positioned(
                  top: 8,
                  right: 8,
                  child: GestureDetector(
                    onTap: farmController.isLoadingWeather
                        ? null
                        : () => farmController.refreshActivePlotWeather(),
                    child: Clay3DIcon(
                      isRaining ? 'weather_rain_3d.png' : 'weather_sun_3d.png',
                      size: 46,
                      circular: true,
                      float: true,
                    ),
                  ),
                ),
                // Minimal area & bed/plant floating chips along bottom edge (zero overlap)
                Positioned(
                  left: 8,
                  right: 8,
                  bottom: 8,
                  child: IgnorePointer(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: PlantixTheme.border),
                            ),
                            child: SmoothMetricText(
                              '${plot.areaM2.toStringAsFixed(0)} m² · ${areaHa.toStringAsFixed(2)} ha',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: PlantixTheme.primary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: PlantixTheme.border),
                            ),
                            child: SmoothMetricText(
                              '${plot.beds.length} luống · ${plot.totalPlants} cây',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: PlantixTheme.textPrimary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Live GPS Weather Metrics + 1-word Spray Status Dot + Refresh
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: PlantixTheme.surfaceSubtle,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: PlantixTheme.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SmoothMetricText(
                          '${weather.temperatureC.toStringAsFixed(1)}°C',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: PlantixTheme.textPrimary,
                          ),
                        ),
                        const Text(
                          ' · ',
                          style: TextStyle(
                            color: PlantixTheme.textMuted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SmoothMetricText(
                          '${weather.humidityPct}%',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: PlantixTheme.textSecondary,
                          ),
                        ),
                        const Text(
                          ' · ',
                          style: TextStyle(
                            color: PlantixTheme.textMuted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SmoothMetricText(
                          '${weather.windSpeedKmh.toStringAsFixed(0)} km/h',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: PlantixTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: sprayDotColor.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: sprayDotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        sprayLabel,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: sprayDotColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                if (farmController.isLoadingWeather)
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: Padding(
                      padding: EdgeInsets.all(4),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: PlantixTheme.primary,
                      ),
                    ),
                  )
                else
                  InkWell(
                    onTap: () => farmController.refreshActivePlotWeather(),
                    borderRadius: BorderRadius.circular(999),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(
                        Icons.refresh_rounded,
                        size: 16,
                        color: PlantixTheme.textMuted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionDock(BuildContext context, FarmPlot plot) {
    final actions = [
      (
        asset: 'farm_plot_3d.png',
        label: 'Bản đồ',
        onTap: () => _remeasurePlotOnMap(context, plot),
      ),
      (
        asset: 'ai_sprout_3d.png',
        label: 'Trợ lý AI',
        onTap: onOpenAiTab,
      ),
      (
        asset: 'economics_3d.png',
        label: 'Kinh tế',
        onTap: () => Navigator.of(context).push(
          SmoothPageRoute<void>(
            builder: (_) => FarmEconomicsCalculatorScreen(library: library),
          ),
        ),
      ),
      (
        asset: 'sprayer_3d.png',
        label: 'Bình phun',
        onTap: () => Navigator.of(context).push(
          SmoothPageRoute<void>(
            builder: (_) => DosageSprayerCalculatorScreen(library: library),
          ),
        ),
      ),
      (
        asset: 'leaf_scan_3d.png',
        label: 'Bệnh hại',
        onTap: () => Navigator.of(context).push(
          SmoothPageRoute<void>(
            builder: (_) => SymptomCheckerScreen(
              library: library,
              initialCropId:
                  plot.beds.isNotEmpty ? plot.beds.first.cropId : null,
            ),
          ),
        ),
      ),
    ];

    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: actions.length,
        separatorBuilder: (_, __) => const SizedBox(width: 9),
        itemBuilder: (context, index) {
          final item = actions[index];
          return Clay3DCard(
            width: 76,
            borderRadius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            onTap: item.onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Clay3DIcon(
                  item.asset,
                  size: 44,
                  borderRadius: 13,
                ),
                const SizedBox(height: 6),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.1,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _openTankMix(
    BuildContext context, {
    List<String> initialItemIds = const [],
  }) {
    Navigator.of(context).push(
      SmoothPageRoute<void>(
        builder: (_) => TankMixCheckerScreen(
          library: library,
          initialItemIds: initialItemIds,
        ),
      ),
    );
  }

  void _openFertilizerSubstitution(BuildContext context) {
    Navigator.of(context).push(
      SmoothPageRoute<void>(
        builder: (routeCtx) => FertilizerSubstitutionScreen(
          library: library,
          farmController: farmController,
          onOpenTankMix: (ids) => _openTankMix(routeCtx, initialItemIds: ids),
        ),
      ),
    );
  }

  void _openAdaptiveCalendar(BuildContext context) {
    Navigator.of(context).push(
      SmoothPageRoute<void>(
        builder: (routeCtx) => AdaptiveFeedingCalendarScreen(
          farmController: farmController,
          library: library,
          onOpenSubstitution: () => _openFertilizerSubstitution(routeCtx),
          onOpenAiTab: () {
            Navigator.of(routeCtx).popUntil((route) => route.isFirst);
            onOpenAiTab();
          },
        ),
      ),
    );
  }

  Widget _buildNutritionToolsCard(BuildContext context) {
    return Clay3DCard(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Clay3DIcon(
                'fertilizer_npk_3d.png',
                size: 28,
                borderRadius: 9,
                showFrame: false,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Công cụ dinh dưỡng',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: PlantixTheme.emeraldTint,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: PlantixTheme.emeraldBorder),
                ),
                child: const Text(
                  '0đ Offline',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.emerald,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _buildNutritionToolTile(
            icon: Icons.swap_horiz_rounded,
            iconColor: PlantixTheme.primary,
            iconBg: PlantixTheme.primaryTint,
            title: 'Quy đổi phân bón',
            subtitle: 'Phối liều tối ưu từ phân sẵn có tại nhà',
            onTap: () => _openFertilizerSubstitution(context),
          ),
          const Divider(height: 1, color: PlantixTheme.border),
          _buildNutritionToolTile(
            icon: Icons.science_rounded,
            iconColor: PlantixTheme.amberText,
            iconBg: PlantixTheme.amberTint,
            title: 'Kiểm tra tương kỵ',
            subtitle: 'Tránh kết tủa tắc béc, tự tách Bồn A / Bồn B',
            onTap: () => _openTankMix(context),
          ),
          const Divider(height: 1, color: PlantixTheme.border),
          _buildNutritionToolTile(
            icon: Icons.event_repeat_rounded,
            iconColor: PlantixTheme.skyBlue,
            iconBg: PlantixTheme.skyTint,
            title: 'Lịch bón co giãn',
            subtitle: 'Tự dời lịch 14 ngày theo mưa, nắng & quá liều',
            onTap: () => _openAdaptiveCalendar(context),
          ),
        ],
      ),
    );
  }

  Widget _buildNutritionToolTile({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: iconColor.withValues(alpha: 0.18),
                    width: 1,
                  ),
                ),
                child: Icon(icon, size: 20, color: iconColor),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 1.5),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: PlantixTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: PlantixTheme.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDailyCareChecklistCard(
    AiFarmReport report,
    WeatherAdvisory weather,
  ) {
    final careLog = farmController.todayCareLog;
    final doneCount = careLog.completedCount;
    final totalCount = CareTaskType.values.length;
    final allDone = doneCount == totalCount;
    final progress = totalCount > 0 ? doneCount / totalCount : 0.0;

    return Clay3DCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Hôm nay',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: allDone
                      ? PlantixTheme.primaryTint
                      : PlantixTheme.surfaceSubtle,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: allDone
                        ? PlantixTheme.primaryBorder
                        : PlantixTheme.border,
                  ),
                ),
                child: SmoothMetricText(
                  '$doneCount/$totalCount',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: allDone
                        ? PlantixTheme.primary
                        : PlantixTheme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Smooth animated progress bar
          TweenAnimationBuilder<double>(
            tween: Tween<double>(end: progress),
            duration: PlantixTheme.smoothDuration,
            curve: PlantixTheme.smoothCurve,
            builder: (context, value, _) {
              return Container(
                height: 7,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: PlantixTheme.surfaceMuted,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: value.clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          PlantixTheme.primary,
                          PlantixTheme.emeraldGlow,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < CareTaskType.values.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: PlantixTheme.border),
            _TactileCareTaskRow(
              title: _conciseTaskLabel(CareTaskType.values[i]),
              isDone: careLog.isDone(CareTaskType.values[i]),
              hint: _recommendationForCareTask(
                CareTaskType.values[i],
                report,
                weather,
              ),
              onTap: () => farmController.toggleCareTask(CareTaskType.values[i]),
            ),
          ],
        ],
      ),
    );
  }

  String _conciseTaskLabel(CareTaskType task) {
    switch (task) {
      case CareTaskType.watering:
        return 'Tưới nước';
      case CareTaskType.fertilizing:
        return 'Bón phân';
      case CareTaskType.pestControl:
        return 'Phòng sâu bệnh';
      case CareTaskType.phEcCheck:
        return 'Đo pH & EC';
    }
  }

  String _recommendationForCareTask(
    CareTaskType task,
    AiFarmReport report,
    WeatherAdvisory weather,
  ) {
    final opt = report.optimizationResult;
    final (_, sprayShort) = _sprayIndicator(weather);
    switch (task) {
      case CareTaskType.watering:
        if (opt.isNightShutdown) {
          return 'Ngắt van ban đêm';
        }
        if (opt.isMultiBarycenterActive) {
          return '${opt.clusters.length} cụm EC · ${report.timeBlock.timeRange}';
        }
        return '${report.timeBlock.timeRange} · Tiết kiệm ${opt.costSavings.savedCleanWaterLiters.toStringAsFixed(0)}L';
      case CareTaskType.fertilizing:
        if (report.fertilizerRecommendations.isNotEmpty) {
          final top = report.fertilizerRecommendations.first;
          return '${top.fertilizer.name} ${top.recommendedGrams.toStringAsFixed(0)}g';
        }
        return 'N ${report.totalNGrams.toStringAsFixed(0)}g · P ${report.totalPGrams.toStringAsFixed(0)}g · K ${report.totalKGrams.toStringAsFixed(0)}g';
      case CareTaskType.pestControl:
        return 'Phun: $sprayShort · Mưa ${weather.rainProbabilityPct}% · ${weather.windSpeedKmh.toStringAsFixed(0)} km/h';
      case CareTaskType.phEcCheck:
        if (opt.isNightShutdown) {
          return 'Ngắt van · Đo sáng mai';
        }
        return 'pH* ${opt.singleBarycenter.ph.toStringAsFixed(2)} · EC* ${opt.singleBarycenter.ec.toStringAsFixed(2)} mS/cm';
    }
  }

  Widget _buildCultivationModeSection(FarmPlot plot) {
    return Clay3DCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Canh tác',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
              color: PlantixTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: CultivationMode.values.map((mode) {
              return Tactile3DPillChip(
                label: mode.labelVi,
                selected: plot.cultivationMode == mode,
                compact: true,
                onTap: () => farmController.setCultivationMode(mode),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: PlantixTheme.surfaceSubtle,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: PlantixTheme.border),
            ),
            child: _buildModeGuidanceContent(plot),
          ),
        ],
      ),
    );
  }

  Widget _buildModeGuidanceContent(FarmPlot plot) {
    switch (plot.cultivationMode) {
      case CultivationMode.monoculture:
        return const Text(
          '1 giống chủ lực · Đồng bộ pH* & EC* toàn vườn.',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: PlantixTheme.textSecondary,
          ),
        );

      case CultivationMode.intercropping:
        final cropNames = plot.beds
            .expand((b) => b.allCrops.map((c) => c.cropNameVi))
            .toSet()
            .toList();
        final tips = <String>[];
        for (final bed in plot.beds) {
          final crop = library.findCropById(bed.cropId);
          if (crop != null && crop.companionCrops.good.isNotEmpty) {
            tips.add(
              '${bed.cropNameVi} + ${crop.companionCrops.good.take(2).join(", ")}',
            );
          }
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              cropNames.length >= 2
                  ? '${cropNames.length} loại: ${cropNames.join(", ")}'
                  : 'Xen canh đa tầng',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: PlantixTheme.primaryDark,
              ),
            ),
            if (tips.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                'Hợp: ${tips.take(2).join(' · ')}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: PlantixTheme.textSecondary,
                ),
              ),
            ],
          ],
        );

      case CultivationMode.rotation:
        final steps = plot.rotationPlan;
        if (steps.isEmpty) {
          return const Text(
            'Luân phiên họ Cà / Bầu bí với họ Đậu để phục hồi đất.',
            style: TextStyle(
              fontSize: 12.5,
              color: PlantixTheme.textSecondary,
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < steps.length; i++)
              Padding(
                padding: EdgeInsets.only(bottom: i < steps.length - 1 ? 4 : 0),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: PlantixTheme.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        '${steps[i].seasonName}: ${steps[i].cropNameVi} (${steps[i].durationDays} ngày)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: PlantixTheme.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
    }
  }

  Widget _buildBedsHeader(BuildContext context, FarmPlot plot) {
    final usedPct = plot.areaM2 > 0
        ? (plot.usedBedAreaM2 / plot.areaM2 * 100).clamp(0, 999)
        : 0.0;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Luống cây',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                  color: PlantixTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 1),
              SmoothMetricText(
                '${plot.usedBedAreaM2.toStringAsFixed(0)} / ${plot.areaM2.toStringAsFixed(0)} m² (${usedPct.toStringAsFixed(0)}%)',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: PlantixTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Tactile3DButton(
          label: 'Luống',
          icon: Icons.add_rounded,
          variant: TactileButtonVariant.tonal,
          compact: true,
          borderRadius: 999,
          onPressed: () => _showAddOrEditBedSheet(context),
        ),
      ],
    );
  }

  Widget _buildEmptyBedsCard(BuildContext context) {
    return Clay3DCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          const Text(
            'Chưa có luống cây',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: PlantixTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Tactile3DButton(
            label: 'Thêm luống',
            icon: Icons.add_rounded,
            compact: true,
            onPressed: () => _showAddOrEditBedSheet(context),
          ),
        ],
      ),
    );
  }

  Widget _buildBedCard(BuildContext context, FarmPlotBed bed) {
    final isIntercrop = bed.isIntercroppedBed;
    final bedTitle =
        bed.bedName.trim().isNotEmpty ? bed.bedName.trim() : bed.cropNameVi;
    final primaryStage = shortStageLabelVi(parseStageCode(bed.stageCode));

    return Clay3DCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Emoji badge + Title & spacing + Big tabular plant count
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: PlantixTheme.surfaceSubtle,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: PlantixTheme.border),
                ),
                child: Text(
                  bed.emoji,
                  style: const TextStyle(fontSize: 21),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            bedTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                              color: PlantixTheme.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isIntercrop
                                ? PlantixTheme.primaryTint
                                : PlantixTheme.surfaceSubtle,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            isIntercrop
                                ? 'Xen ${bed.allCrops.length}'
                                : 'Đơn canh',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: isIntercrop
                                  ? PlantixTheme.primary
                                  : PlantixTheme.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${bed.bedAreaM2.toStringAsFixed(0)} m² · ${bed.rowSpacingM.toStringAsFixed(2)}m × ${bed.plantSpacingCm.toStringAsFixed(0)}cm',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PlantixTheme.tabularValueStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: PlantixTheme.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Big tabular plant count pill
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: PlantixTheme.primaryTint,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: PlantixTheme.primaryBorder),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SmoothMetricText(
                      '${bed.totalPlantsInBed}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: PlantixTheme.primary,
                        height: 1.05,
                      ),
                    ),
                    const Text(
                      'cây',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: PlantixTheme.primaryDark,
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 11),
          const Divider(height: 1, color: PlantixTheme.border),
          const SizedBox(height: 8),

          // Primary + companion crops
          _buildCropOnBedRow(
            emoji: bed.emoji,
            name: bed.cropNameVi,
            plantCount: bed.plantCount,
            stageLabel: primaryStage,
            isPrimary: true,
          ),
          for (final comp in bed.companionCrops) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 5),
              child: Divider(height: 1, color: PlantixTheme.border),
            ),
            _buildCropOnBedRow(
              emoji: comp.emoji,
              name: comp.cropNameVi,
              plantCount: comp.plantCount,
              stageLabel: shortStageLabelVi(parseStageCode(comp.stageCode)),
              isPrimary: false,
              onRemove: () => farmController.removeIntercropFromBed(
                bed.id,
                comp.cropId,
              ),
            ),
          ],

          const SizedBox(height: 10),

          // Tactile bottom controls: + Xen canh | Edit | Delete
          Row(
            children: [
              Tactile3DButton(
                label: 'Xen canh',
                icon: Icons.add_rounded,
                variant: TactileButtonVariant.tonal,
                compact: true,
                borderRadius: 12,
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                onPressed: () => _showAddIntercropSheet(context, bed),
              ),
              const Spacer(),
              Tactile3DIconButton(
                icon: Icons.edit_outlined,
                variant: TactileButtonVariant.surface,
                size: 34,
                iconSize: 16,
                lipHeight: 2.5,
                tooltip: 'Sửa luống',
                customIconColor: PlantixTheme.textSecondary,
                onPressed: () =>
                    _showAddOrEditBedSheet(context, existingBed: bed),
              ),
              const SizedBox(width: 8),
              Tactile3DIconButton(
                icon: Icons.delete_outline_rounded,
                variant: TactileButtonVariant.surface,
                size: 34,
                iconSize: 16,
                lipHeight: 2.5,
                tooltip: 'Xóa luống',
                customIconColor: PlantixTheme.coral,
                onPressed: () => farmController.removeBedFromActivePlot(bed.id),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCropOnBedRow({
    required String emoji,
    required String name,
    required int plantCount,
    required String stageLabel,
    required bool isPrimary,
    VoidCallback? onRemove,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 15.5)),
          const SizedBox(width: 8),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: isPrimary ? FontWeight.w700 : FontWeight.w600,
                      color: PlantixTheme.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$plantCount cây',
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: PlantixTheme.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
            decoration: BoxDecoration(
              color: PlantixTheme.surfaceSubtle,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              stageLabel,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: PlantixTheme.textSecondary,
              ),
            ),
          ),
          if (onRemove != null) ...[
            const SizedBox(width: 4),
            InkWell(
              onTap: onRemove,
              borderRadius: BorderRadius.circular(999),
              child: const Tooltip(
                message: 'Gỡ cây xen canh',
                child: Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.close_rounded,
                    size: 15,
                    color: PlantixTheme.textMuted,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String? _findIntercropConflictReason(FarmPlotBed bed, AgriCrop candidate) {
    final candNorm = normalizeVietnamese(candidate.nameVi);
    final candBadNorm =
        candidate.companionCrops.bad.map(normalizeVietnamese).toList();

    for (final existing in bed.allCrops) {
      if (existing.cropId == candidate.id) continue;
      final existingNorm = normalizeVietnamese(existing.cropNameVi);
      final existingCrop = library.findCropById(existing.cropId);
      final existingBadNorm = existingCrop?.companionCrops.bad
              .map(normalizeVietnamese)
              .toList() ??
          const <String>[];

      final conflictA = existingBadNorm.any(
        (b) => b.isNotEmpty && (b.contains(candNorm) || candNorm.contains(b)),
      );
      final conflictB = candBadNorm.any(
        (b) =>
            b.isNotEmpty &&
            (b.contains(existingNorm) || existingNorm.contains(b)),
      );
      if (conflictA || conflictB) {
        return 'Xung đột: ${candidate.nameVi} kỵ xen với ${existing.cropNameVi}.';
      }
    }
    return null;
  }

  bool _isGoodIntercropCompanion(FarmPlotBed bed, AgriCrop candidate) {
    final candNorm = normalizeVietnamese(candidate.nameVi);
    final primaryCrop = library.findCropById(bed.cropId);
    if (primaryCrop == null) return false;
    final goodNorm =
        primaryCrop.companionCrops.good.map(normalizeVietnamese).toList();
    return goodNorm.any(
      (g) => g.isNotEmpty && (g.contains(candNorm) || candNorm.contains(g)),
    );
  }

  Future<void> _showAddIntercropSheet(
    BuildContext context,
    FarmPlotBed bed,
  ) async {
    final crops = library.crops;
    if (crops.isEmpty) return;

    final existingIds = bed.allCrops.map((c) => c.cropId).toSet();
    final availableCrops =
        crops.where((c) => !existingIds.contains(c.id)).toList();
    final selectableCrops = availableCrops.isNotEmpty ? availableCrops : crops;

    AgriCrop selectedCrop = selectableCrops.first;
    String stageCode = 'vegetative';
    final countCtrl = TextEditingController(
      text: (bed.plantCount ~/ 2).clamp(10, 500).toString(),
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final conflictWarning =
                _findIntercropConflictReason(bed, selectedCrop);
            final isGoodMatch = conflictWarning == null &&
                _isGoodIntercropCompanion(bed, selectedCrop);

            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Xen canh · ${bed.cropNameVi}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedCrop.id,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Cây xen canh',
                      ),
                      items: selectableCrops.map((c) {
                        return DropdownMenuItem<String>(
                          value: c.id,
                          child: Text(
                            '${c.emoji} ${c.nameVi}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (cropId) {
                        if (cropId == null) return;
                        final found = library.findCropById(cropId);
                        if (found == null) return;
                        setSheetState(() => selectedCrop = found);
                      },
                    ),
                    if (conflictWarning != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: PlantixTheme.coralTint,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: PlantixTheme.coral.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              size: 17,
                              color: PlantixTheme.coral,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                conflictWarning,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: PlantixTheme.coral,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else if (isGoodMatch) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: PlantixTheme.emeraldTint,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: PlantixTheme.emerald.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.verified_outlined,
                              size: 17,
                              color: PlantixTheme.emerald,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Tương thích tốt với ${bed.cropNameVi}.',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: PlantixTheme.emerald,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: stageCode,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Giai đoạn',
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'seedling',
                                child: Text('Cây con'),
                              ),
                              DropdownMenuItem(
                                value: 'vegetative',
                                child: Text('Thân lá'),
                              ),
                              DropdownMenuItem(
                                value: 'flowering',
                                child: Text('Ra hoa'),
                              ),
                              DropdownMenuItem(
                                value: 'fruiting',
                                child: Text('Nuôi quả'),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setSheetState(() => stageCode = val);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: countCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Số cây',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Tactile3DButton(
                      label: 'Thêm xen canh',
                      icon: Icons.add_rounded,
                      fullWidth: true,
                      onPressed: () async {
                        final count = int.tryParse(countCtrl.text.trim()) ?? 20;
                        final entry = IntercropEntry(
                          cropId: selectedCrop.id,
                          cropNameVi: selectedCrop.nameVi,
                          emoji: selectedCrop.emoji,
                          stageCode: stageCode,
                          plantCount: count > 0 ? count : 1,
                        );
                        await farmController.addIntercropToBed(bed.id, entry);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _remeasurePlotOnMap(BuildContext context, FarmPlot plot) async {
    final result = await Navigator.of(context).push<MapAreaPickerResult>(
      SmoothPageRoute<MapAreaPickerResult>(
        builder: (_) => MapAreaPickerScreen(
          initialPolygon: plot.polygon,
          initialLat: plot.centroidLat,
          initialLng: plot.centroidLng,
          initialLocationLabel: plot.locationLabel,
        ),
      ),
    );
    if (result == null) return;
    final updated = plot.copyWith(
      polygon: result.polygon,
      areaM2: result.areaM2,
      centroidLat: result.lat,
      centroidLng: result.lng,
      locationLabel: result.locationLabel,
    );
    await farmController.updatePlot(updated);
  }

  Future<void> _showCreatePlotSheet(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final locationCtrl = TextEditingController(text: 'Đà Lạt, Lâm Đồng');
    final areaCtrl = TextEditingController(text: '1000');
    var mode = CultivationMode.intercropping;
    List<LatLngPoint> polygon = const [];
    double lat = 11.9404;
    double lng = 108.4583;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tạo thửa ruộng',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Tên ruộng',
                        hintText: 'VD: Vườn rau số 2',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Tactile3DButton(
                      label: polygon.length >= 3
                          ? '${polygon.length} điểm (${areaCtrl.text} m²)'
                          : 'Khoanh bản đồ vệ tinh',
                      icon: Icons.satellite_alt_rounded,
                      variant: TactileButtonVariant.tonal,
                      fullWidth: true,
                      onPressed: () async {
                        final res = await Navigator.of(ctx)
                            .push<MapAreaPickerResult>(
                          SmoothPageRoute<MapAreaPickerResult>(
                            builder: (_) => MapAreaPickerScreen(
                              initialPolygon: polygon,
                              initialLat: lat,
                              initialLng: lng,
                              initialLocationLabel: locationCtrl.text,
                            ),
                          ),
                        );
                        if (res != null) {
                          setSheetState(() {
                            polygon = res.polygon;
                            lat = res.lat;
                            lng = res.lng;
                            locationCtrl.text = res.locationLabel;
                            areaCtrl.text = res.areaM2.toStringAsFixed(0);
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: areaCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Diện tích (m²)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: locationCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Khu vực',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: CultivationMode.values.map((m) {
                        return Tactile3DPillChip(
                          label: m.labelVi,
                          selected: mode == m,
                          compact: true,
                          onTap: () => setSheetState(() => mode = m),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Tactile3DButton(
                      label: 'Lưu ruộng',
                      icon: Icons.check_rounded,
                      fullWidth: true,
                      onPressed: () async {
                        final name = nameCtrl.text.trim().isEmpty
                            ? 'Thửa ruộng ${farmController.plots.length + 1}'
                            : nameCtrl.text.trim();
                        final area =
                            double.tryParse(areaCtrl.text.trim()) ?? 1000.0;
                        final newPlot = FarmPlot(
                          id: 'plot_${DateTime.now().millisecondsSinceEpoch}',
                          name: name,
                          locationLabel: locationCtrl.text.trim().isEmpty
                              ? 'Việt Nam'
                              : locationCtrl.text.trim(),
                          polygon: polygon,
                          areaM2: area > 0 ? area : 1000.0,
                          centroidLat: lat,
                          centroidLng: lng,
                          cultivationMode: mode,
                          beds: const [],
                          rotationPlan: const [],
                          createdAt: DateTime.now(),
                        );
                        await farmController.addPlot(newPlot);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showAddOrEditBedSheet(
    BuildContext context, {
    FarmPlotBed? existingBed,
  }) async {
    final crops = library.crops;
    if (crops.isEmpty) return;

    AgriCrop selectedCrop = existingBed != null
        ? (library.findCropById(existingBed.cropId) ?? crops.first)
        : crops.first;

    String stageCode = existingBed?.stageCode ?? 'vegetative';
    final areaCtrl = TextEditingController(
      text: (existingBed?.bedAreaM2 ?? 200.0).toStringAsFixed(0),
    );
    final rowSpacingCtrl = TextEditingController(
      text: (existingBed?.rowSpacingM ??
              _parseFirstDouble(selectedCrop.plantingGuide.rowSpacingM, 0.6))
          .toStringAsFixed(2),
    );
    final plantSpacingCtrl = TextEditingController(
      text: (existingBed?.plantSpacingCm ??
              _parseFirstDouble(
                selectedCrop.plantingGuide.plantSpacingCm,
                35.0,
              ))
          .toStringAsFixed(0),
    );

    final int initialSuggested = existingBed?.plantCount ??
        FarmPlotBed.suggestPlantCount(
          areaM2: double.tryParse(areaCtrl.text) ?? 200.0,
          rowSpacingM: double.tryParse(rowSpacingCtrl.text) ?? 0.6,
          plantSpacingCm: double.tryParse(plantSpacingCtrl.text) ?? 35.0,
        );
    final plantCountCtrl =
        TextEditingController(text: initialSuggested.toString());
    bool manualPlantCountOverride = existingBed != null;

    void recalcSuggested(StateSetter setSheetState) {
      final area = double.tryParse(areaCtrl.text) ?? 0;
      final rowM = double.tryParse(rowSpacingCtrl.text) ?? 0.6;
      final plantCm = double.tryParse(plantSpacingCtrl.text) ?? 35.0;
      final suggested = FarmPlotBed.suggestPlantCount(
        areaM2: area,
        rowSpacingM: rowM,
        plantSpacingCm: plantCm,
      );
      setSheetState(() {
        if (!manualPlantCountOverride) {
          plantCountCtrl.text = suggested.toString();
        }
      });
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final area = double.tryParse(areaCtrl.text) ?? 0;
            final rowM = double.tryParse(rowSpacingCtrl.text) ?? 0.6;
            final plantCm = double.tryParse(plantSpacingCtrl.text) ?? 35.0;
            final suggestedCount = FarmPlotBed.suggestPlantCount(
              areaM2: area,
              rowSpacingM: rowM,
              plantSpacingCm: plantCm,
            );

            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      existingBed == null ? 'Thêm luống' : 'Sửa luống',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedCrop.id,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Cây trồng',
                      ),
                      items: crops.map((c) {
                        return DropdownMenuItem<String>(
                          value: c.id,
                          child: Text(
                            '${c.emoji} ${c.nameVi}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (cropId) {
                        if (cropId == null) return;
                        final found = library.findCropById(cropId);
                        if (found == null) return;
                        setSheetState(() {
                          selectedCrop = found;
                          rowSpacingCtrl.text = _parseFirstDouble(
                            found.plantingGuide.rowSpacingM,
                            0.6,
                          ).toStringAsFixed(2);
                          plantSpacingCtrl.text = _parseFirstDouble(
                            found.plantingGuide.plantSpacingCm,
                            35.0,
                          ).toStringAsFixed(0);
                          manualPlantCountOverride = false;
                        });
                        recalcSuggested(setSheetState);
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: stageCode,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Giai đoạn',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'seedling',
                          child: Text('Cây con'),
                        ),
                        DropdownMenuItem(
                          value: 'vegetative',
                          child: Text('Thân lá'),
                        ),
                        DropdownMenuItem(
                          value: 'flowering',
                          child: Text('Ra hoa'),
                        ),
                        DropdownMenuItem(
                          value: 'fruiting',
                          child: Text('Nuôi quả'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setSheetState(() => stageCode = val);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: areaCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Diện tích (m²)',
                            ),
                            onChanged: (_) => recalcSuggested(setSheetState),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: rowSpacingCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Hàng (m)',
                            ),
                            onChanged: (_) => recalcSuggested(setSheetState),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: plantSpacingCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Cây (cm)',
                            ),
                            onChanged: (_) => recalcSuggested(setSheetState),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: plantCountCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Số cây',
                            ),
                            onChanged: (_) {
                              manualPlantCountOverride = true;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Gợi ý: $suggestedCount cây',
                            style: PlantixTheme.tabularValueStyle(
                              fontSize: 12.5,
                              color: PlantixTheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Tactile3DButton(
                          label: 'Dùng gợi ý',
                          variant: TactileButtonVariant.tonal,
                          compact: true,
                          borderRadius: 10,
                          onPressed: () {
                            setSheetState(() {
                              manualPlantCountOverride = false;
                              plantCountCtrl.text = suggestedCount.toString();
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Tactile3DButton(
                      label: existingBed == null ? 'Thêm luống' : 'Lưu luống',
                      icon: Icons.check_rounded,
                      fullWidth: true,
                      onPressed: () async {
                        final bedArea =
                            double.tryParse(areaCtrl.text.trim()) ?? 200.0;
                        final rSpacing =
                            double.tryParse(rowSpacingCtrl.text.trim()) ?? 0.6;
                        final pSpacing =
                            double.tryParse(plantSpacingCtrl.text.trim()) ??
                                35.0;
                        final pCount =
                            int.tryParse(plantCountCtrl.text.trim()) ??
                                suggestedCount;

                        final bed = FarmPlotBed(
                          id: existingBed?.id ??
                              'bed_${DateTime.now().millisecondsSinceEpoch}',
                          bedName: existingBed?.bedName ?? '',
                          cropId: selectedCrop.id,
                          cropNameVi: selectedCrop.nameVi,
                          emoji: selectedCrop.emoji,
                          stageCode: stageCode,
                          bedAreaM2: bedArea > 0 ? bedArea : 100.0,
                          rowSpacingM: rSpacing > 0 ? rSpacing : 0.6,
                          plantSpacingCm: pSpacing > 0 ? pSpacing : 35.0,
                          plantCount: pCount > 0 ? pCount : 1,
                          companionCrops:
                              existingBed?.companionCrops ?? const [],
                          notes: existingBed?.notes ?? '',
                        );

                        if (existingBed == null) {
                          await farmController.addBedToActivePlot(bed);
                        } else {
                          await farmController.updateBedInActivePlot(bed);
                        }
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  static double _parseFirstDouble(String raw, double fallback) {
    final match = RegExp(r'(\d+(?:[.,]\d+)?)').firstMatch(raw);
    if (match == null) return fallback;
    final normalized = match.group(1)!.replaceAll(',', '.');
    return double.tryParse(normalized) ?? fallback;
  }
}

/// Dòng kiểm tra công việc hàng ngày có độ nảy xúc giác mượt khi chạm.
class _TactileCareTaskRow extends StatefulWidget {
  final String title;
  final bool isDone;
  final String hint;
  final VoidCallback onTap;

  const _TactileCareTaskRow({
    required this.title,
    required this.isDone,
    required this.hint,
    required this.onTap,
  });

  @override
  State<_TactileCareTaskRow> createState() => _TactileCareTaskRowState();
}

class _TactileCareTaskRowState extends State<_TactileCareTaskRow> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        HapticFeedback.selectionClick();
        setState(() => _isPressed = true);
      },
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _isPressed ? 0.985 : 1.0,
        duration: PlantixTheme.pressDuration,
        curve: PlantixTheme.smoothCurve,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Tactile 3D-feel animated checkbox badge
              AnimatedContainer(
                duration: PlantixTheme.fastSpringDuration,
                curve: PlantixTheme.springCurve,
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: widget.isDone
                      ? PlantixTheme.primary
                      : PlantixTheme.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: widget.isDone
                        ? PlantixTheme.primaryLip
                        : PlantixTheme.inputBorder,
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: widget.isDone
                          ? PlantixTheme.primaryLip.withValues(alpha: 0.45)
                          : PlantixTheme.surfaceLip.withValues(alpha: 0.8),
                      blurRadius: 0,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: AnimatedScale(
                  scale: widget.isDone ? 1.0 : 0.0,
                  duration: PlantixTheme.fastSpringDuration,
                  curve: PlantixTheme.springCurve,
                  child: const Icon(
                    Icons.check_rounded,
                    size: 15,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: widget.isDone
                            ? PlantixTheme.textMuted
                            : PlantixTheme.textPrimary,
                        decoration:
                            widget.isDone ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    if (!widget.isDone) ...[
                      const SizedBox(height: 1.5),
                      Text(
                        widget.hint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PlantixTheme.tabularValueStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: PlantixTheme.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
