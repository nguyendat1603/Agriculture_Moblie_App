import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../core/utils/vietnamese_text.dart';
import '../../../data/models/agri_models.dart';
import '../../../data/models/farm_plot_models.dart';
import '../../../domain/entities/crop_bed.dart';
import '../../../domain/services/agri_ai_agent_service.dart';
import '../../state/agri_library_controller.dart';
import '../../state/farm_nutrition_controller.dart';
import '../../state/farm_plot_controller.dart';
import '../../widgets/mam_xanh_logo.dart';
import '../../widgets/scientific_source_badge.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';
import '../details/crop_detail_screen.dart';
import '../tools/adaptive_feeding_calendar_screen.dart';
import '../tools/dosage_sprayer_calculator_screen.dart';
import '../tools/farm_economics_calculator_screen.dart';
import '../tools/fertilizer_substitution_screen.dart';
import '../tools/map_area_picker_screen.dart';
import '../tools/season_journal_screen.dart';
import '../tools/symptom_checker_screen.dart';
import '../tools/tank_mix_checker_screen.dart';

/// Tab 0: Trang trại — Giao diện Soft 3D Clay với sân khấu vườn 3D Isometric,
/// thời tiết 3D 8 chế độ đồng bộ GPS trực tiếp, thanh công cụ 3D, lịch chăm sóc hôm nay & luống cây.
class FarmManagementTab extends StatefulWidget {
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

  @override
  State<FarmManagementTab> createState() => _FarmManagementTabState();
}

class _FarmManagementTabState extends State<FarmManagementTab> {
  static const AgriAiAgentService _aiService = AgriAiAgentService();

  FarmWeatherMode? _manualWeatherOverride;
  FarmDayPhase _activeDayPhase = FarmDayPhase.fromDateTime();
  int _wateringPulseToken = 0;
  String? _selectedBedId;
  String? _lastPlotId;
  bool _showSatelliteMapView = false;

  FarmPlotController get farmController => widget.farmController;
  AgriLibraryController get library => widget.library;
  VoidCallback get onOpenAiTab => widget.onOpenAiTab;
  VoidCallback get onOpenLibraryTab => widget.onOpenLibraryTab;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([farmController, library]),
      builder: (context, _) {
        final plots = farmController.plots;
        final activePlot = farmController.activePlot;
        if (activePlot?.id != _lastPlotId) {
          _lastPlotId = activePlot?.id;
          _selectedBedId = null;
        }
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
                AgriLibLogo(size: 30, borderRadius: PlantixTheme.radiusControl),
                SizedBox(width: 9),
                Flexible(
                  child: Text(
                    'AgriLib',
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
                    borderRadius: PlantixTheme.radiusControl,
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
              : CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        4,
                        16,
                        activePlot.beds.isEmpty ? 28 : 0,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 1. Plot switcher chips (Tactile3DPillChip)
                            if (plots.isNotEmpty) ...[
                              SizedBox(
                                height: 44,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  clipBehavior: Clip.none,
                                  itemCount: plots.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(width: 8),
                                  itemBuilder: (context, idx) {
                                    final plot = plots[idx];
                                    final selected = plot.id == activePlot.id;
                                    return Center(
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 220,
                                        ),
                                        child: Tactile3DPillChip(
                                          label: plot.name,
                                          selected: selected,
                                          compact: true,
                                          icon: selected
                                              ? Icons.eco_rounded
                                              : Icons.grass_rounded,
                                          onTap: () => farmController
                                              .selectPlot(plot.id),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],

                            // 2. Hero: Interactive IsometricFarmStage3D + Weather + KPIs
                            _buildActiveFarmHero(context, activePlot, weather),

                            const SizedBox(height: 14),

                            // 3. Quick 3D Action Dock
                            _buildQuickActionDock(context, activePlot),

                            const SizedBox(height: 14),

                            // 3.5. Smart Nutrition Tools (Substitution, Tank-Mix, Adaptive Calendar, Season Journal)
                            _buildNutritionToolsCard(context, activePlot),

                            const SizedBox(height: 14),

                            // 4. Daily Checklist ("Hôm nay")
                            if (aiReport != null) ...[
                              _buildDailyCareChecklistCard(
                                aiReport,
                                weather,
                              ),
                              const SizedBox(height: 14),
                            ],

                            // 5. Compact Cultivation Mode Switcher
                            _buildCultivationModeSection(activePlot),

                            const SizedBox(height: 18),

                            // 6. Beds & Intercropping List
                            _buildBedsHeader(context, activePlot),
                            const SizedBox(height: 10),
                            if (activePlot.beds.isEmpty)
                              _buildEmptyBedsCard(context),
                          ],
                        ),
                      ),
                    ),
                    if (activePlot.beds.isNotEmpty)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                        sliver: SliverList.builder(
                          itemCount: activePlot.beds.length,
                          itemBuilder: (context, i) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _buildBedCard(context, activePlot.beds[i]),
                            );
                          },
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
                borderRadius: PlantixTheme.radiusCard,
                float: false,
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
            borderRadius: BorderRadius.circular(PlantixTheme.radiusCard),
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

  ({
    int stepIndex,
    double progress,
    int currentWeek,
    int totalWeeks,
  }) _bedCycleProgress(FarmPlotBed bed) {
    final stage = parseStageCode(bed.stageCode);
    final int stepIndex;
    final double progress;
    switch (stage) {
      case GrowthStage.seedling:
        stepIndex = 0;
        progress = 0.25;
        break;
      case GrowthStage.vegetative:
        stepIndex = 1;
        progress = 0.50;
        break;
      case GrowthStage.flowering:
        stepIndex = 2;
        progress = 0.75;
        break;
      case GrowthStage.fruiting:
        stepIndex = 3;
        progress = 1.0;
        break;
    }
    final crop = library.findCropById(bed.cropId);
    final cycleDays = crop?.cycleDaysMax ?? 60;
    final totalWeeks = (cycleDays / 7.0).ceil().clamp(4, 16);
    final currentWeek = (totalWeeks * progress).round().clamp(1, totalWeeks);
    return (
      stepIndex: stepIndex,
      progress: progress,
      currentWeek: currentWeek,
      totalWeeks: totalWeeks,
    );
  }

  FarmPlotBed? _focusBedForPlot(FarmPlot plot) {
    if (plot.beds.isEmpty) return null;
    if (_selectedBedId != null) {
      for (final bed in plot.beds) {
        if (bed.id == _selectedBedId) return bed;
      }
    }
    return plot.beds.first;
  }

  FarmPlotBed? _findSelectedBed(FarmPlot plot) {
    if (_selectedBedId == null) return null;
    for (final bed in plot.beds) {
      if (bed.id == _selectedBedId) return bed;
    }
    return null;
  }

  AgriCrop? _resolveCropForBed(FarmPlotBed bed) {
    return library.findCropById(bed.cropId) ??
        library.findCropById(Crop3DArchetype.fromCropId(bed.cropId).cropId);
  }

  FarmBedInspectorInfo _inspectorInfoForBed(FarmPlotBed bed) {
    final cycle = _bedCycleProgress(bed);
    final stage = parseStageCode(bed.stageCode);
    final crop = _resolveCropForBed(bed);
    final fallback = FarmBedInspectorInfo.fallbackForBed(bed);
    final (idealPh, idealEc) = crop != null
        ? crop.targetForStage(stage)
        : (fallback.idealPh, fallback.idealEc);
    return FarmBedInspectorInfo(
      currentWeek: cycle.currentWeek,
      totalWeeks: cycle.totalWeeks,
      stageLabelVi: shortStageLabelVi(stage),
      idealPh: idealPh,
      idealEc: idealEc,
    );
  }

  void _openCropDetailForBed(BuildContext context, FarmPlotBed bed) {
    final crop = _resolveCropForBed(bed);
    if (crop == null) return;
    Navigator.of(context).push(
      SmoothPageRoute<void>(
        builder: (_) => CropDetailScreen(
          crop: crop,
          library: library,
        ),
      ),
    );
  }

  Widget _buildActiveFarmHero(
    BuildContext context,
    FarmPlot plot,
    WeatherAdvisory weather,
  ) {
    final careLog = farmController.todayCareLog;
    final areaHa = plot.areaM2 / 10000.0;
    final autoWeatherMode = FarmWeatherMode.fromAdvisory(weather);
    final activeWeatherMode = _manualWeatherOverride ?? autoWeatherMode;
    final isPreviewingWeather = _manualWeatherOverride != null;
    final isDarkSky = activeWeatherMode.isDarkSky;
    final isDarkStage = isDarkSky || _activeDayPhase.isDarkAtmosphere;
    final effectiveWindKmh = isPreviewingWeather
        ? activeWeatherMode.defaultWindKmh
        : weather.windSpeedKmh;
    final displayTempC = isPreviewingWeather
        ? activeWeatherMode.previewTempC
        : weather.temperatureC;
    final displayHumidityPct = isPreviewingWeather
        ? activeWeatherMode.previewHumidityPct
        : weather.humidityPct;
    final (sprayDotColor, sprayLabel) = isPreviewingWeather
        ? (
            activeWeatherMode.previewStatusColor,
            activeWeatherMode.previewStatusVi,
          )
        : _sprayIndicator(weather);
    final selectedBed = _findSelectedBed(plot);

    return Clay3DCard(
      elevated: true,
      borderRadius: PlantixTheme.radiusCard,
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

          const SizedBox(height: 10),

          // Interactive Digital Twin 2.5D Farm Stage or Live Satellite Polygon View
          AnimatedContainer(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
              border: Border.all(
                color: isDarkStage && !_showSatelliteMapView
                    ? const Color(0xFF475569).withValues(alpha: 0.72)
                    : PlantixTheme.inputBorder,
                width: 1,
              ),
            ),
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(
                    PlantixTheme.radiusControl - 1,
                  ),
                  child: _showSatelliteMapView
                      ? _buildSatelliteFieldPreview(context, plot)
                      : IsometricFarmStage3D(
                          plot: plot,
                          wateringDone: careLog.wateringDone,
                          fertilizingDone: careLog.fertilizingDone,
                          isRaining: activeWeatherMode.isPrecipitation,
                          weatherMode: activeWeatherMode,
                          windSpeedKmh: effectiveWindKmh,
                          wateringPulseToken: _wateringPulseToken,
                          onDayPhaseChanged: (phase) {
                            if (_activeDayPhase != phase) {
                              setState(() => _activeDayPhase = phase);
                            }
                          },
                          selectedBedId: _selectedBedId,
                          onBedSelected: (bed) {
                            setState(() => _selectedBedId = bed?.id);
                          },
                          showInlineBedInspector: false,
                          bedInspectorResolver: _inspectorInfoForBed,
                          onOpenBedDetail: (bed) =>
                              _openCropDetailForBed(context, bed),
                          height: 204,
                          expandedHeight: 328,
                        ),
                ),
                // Minimal area & bed/plant telemetry badges along bottom edge (crisp architectural 6px corners)
                Positioned(
                  left: 8,
                  right: 8,
                  bottom: 8,
                  child: IgnorePointer(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: (isDarkStage || _showSatelliteMapView)
                                  ? const Color(0xFF0F172A)
                                      .withValues(alpha: 0.84)
                                  : Colors.white.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(
                                PlantixTheme.radiusBadge,
                              ),
                              border: Border.all(
                                color: (isDarkStage || _showSatelliteMapView)
                                    ? Colors.white.withValues(alpha: 0.22)
                                    : PlantixTheme.inputBorder,
                              ),
                            ),
                            child: SmoothMetricText(
                              '${plot.areaM2.toStringAsFixed(0)} m² · ${areaHa.toStringAsFixed(2)} ha',
                              style: PlantixTheme.tabularValueStyle(
                                fontSize: 11,
                                color: (isDarkStage || _showSatelliteMapView)
                                    ? const Color(0xFF86EFAC)
                                    : PlantixTheme.primary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: (isDarkStage || _showSatelliteMapView)
                                  ? const Color(0xFF0F172A)
                                      .withValues(alpha: 0.84)
                                  : Colors.white.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(
                                PlantixTheme.radiusBadge,
                              ),
                              border: Border.all(
                                color: (isDarkStage || _showSatelliteMapView)
                                    ? Colors.white.withValues(alpha: 0.22)
                                    : PlantixTheme.inputBorder,
                              ),
                            ),
                            child: SmoothMetricText(
                              '${plot.beds.length}/${FarmPlotController.maxBedsPerPlot} luống · ${plot.totalPlants} cây',
                              style: PlantixTheme.tabularValueStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: (isDarkStage || _showSatelliteMapView)
                                    ? Colors.white
                                    : PlantixTheme.textPrimary,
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

          const SizedBox(height: 8),

          // Precision Mode Switcher: Digital Twin 2.5D <-> Bản đồ vệ tinh thực địa
          Container(
            height: 32,
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              color: PlantixTheme.surfaceSubtle,
              borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
              border: Border.all(color: PlantixTheme.inputBorder, width: 1),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _StageModeSegmentButton(
                    key: const ValueKey<String>('farm_stage_mode_25d'),
                    icon: Icons.view_in_ar_outlined,
                    label: 'Mô hình 2.5D',
                    selected: !_showSatelliteMapView,
                    onTap: () {
                      if (_showSatelliteMapView) {
                        setState(() => _showSatelliteMapView = false);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 3),
                Expanded(
                  child: _StageModeSegmentButton(
                    key: const ValueKey<String>('farm_stage_mode_satellite'),
                    icon: Icons.satellite_alt_outlined,
                    label: 'Bản đồ vệ tinh',
                    selected: _showSatelliteMapView,
                    onTap: () {
                      if (!_showSatelliteMapView) {
                        setState(() => _showSatelliteMapView = true);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),

          // Interactive Floating Glass Bed Inspector Card (cleanly anchored right below 3D stage, zero overlap)
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            child: selectedBed == null
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: FarmBedInspectorCard(
                      key: ValueKey<String>('inspector_${selectedBed.id}'),
                      bed: selectedBed,
                      info: _inspectorInfoForBed(selectedBed),
                      onOpenDetail: () =>
                          _openCropDetailForBed(context, selectedBed),
                      onClose: () => setState(() => _selectedBedId = null),
                    ),
                  ),
          ),

          const SizedBox(height: 10),

          // Interactive 8-mode 3D Weather Selector Bar (silky spring animations + GPS auto sync)
          FarmWeatherSelectorBar(
            activeMode: activeWeatherMode,
            isAutoSynced: !isPreviewingWeather,
            onSelectMode: (mode) {
              setState(() {
                _manualWeatherOverride = mode == autoWeatherMode ? null : mode;
              });
            },
            onResetAuto: () {
              setState(() => _manualWeatherOverride = null);
            },
          ),

          // Interactive Bed Selector Chips (tap to focus, inspect & ripple plants on the 3D stage)
          if (plot.beds.isNotEmpty) ...[
            const SizedBox(height: 7),
            FarmBed3DChipStrip(
              beds: plot.beds,
              selectedBedId: _selectedBedId,
              onSelectBed: (bed) {
                setState(() => _selectedBedId = bed?.id);
              },
            ),
          ],

          const SizedBox(height: 10),

          // Live GPS / Preview Weather Metrics + Agronomic Status Pill + 1-Tap GPS Reset / Refresh
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: PlantixTheme.surfaceSubtle,
              borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
              border: Border.all(color: PlantixTheme.border, width: 1),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: !isPreviewingWeather
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              Container(
                                key: const Key('weather_strip_preview_pill'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: activeWeatherMode.accentColor
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(
                                    PlantixTheme.radiusBadge,
                                  ),
                                  border: Border.all(
                                    color: activeWeatherMode.accentColor
                                        .withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.visibility_rounded,
                                      size: 11,
                                      color: activeWeatherMode.accentColor,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Xem trước',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: activeWeatherMode.accentColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Mô phỏng · ${activeWeatherMode.labelVi}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: PlantixTheme.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SmoothMetricText(
                              '${displayTempC.toStringAsFixed(1)}°C',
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
                              '$displayHumidityPct%',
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
                              '${effectiveWindKmh.toStringAsFixed(0)} km/h',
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
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: PlantixTheme.surface,
                        borderRadius: BorderRadius.circular(
                          PlantixTheme.radiusBadge,
                        ),
                        border: Border.all(
                          color: sprayDotColor.withValues(alpha: 0.38),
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
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: Text(
                              sprayLabel,
                              key: ValueKey<String>(sprayLabel),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: sprayDotColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (!isPreviewingWeather && farmController.isLoadingWeather)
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
                      Tooltip(
                        message: isPreviewingWeather
                            ? 'Quay về thời tiết GPS thực'
                            : 'Làm mới thời tiết GPS',
                        child: SilkySpringPress(
                          key: isPreviewingWeather
                              ? const Key('weather_strip_gps_reset')
                              : const Key('weather_strip_refresh_btn'),
                          pressedScale: 0.86,
                          onTap: () {
                            if (isPreviewingWeather) {
                              setState(() => _manualWeatherOverride = null);
                            } else {
                              farmController.refreshActivePlotWeather();
                            }
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            padding: const EdgeInsets.all(4),
                            decoration: isPreviewingWeather
                                ? BoxDecoration(
                                    color: PlantixTheme.primaryTint,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: PlantixTheme.primaryBorder,
                                    ),
                                  )
                                : null,
                            child: Icon(
                              isPreviewingWeather
                                  ? Icons.gps_fixed_rounded
                                  : Icons.refresh_rounded,
                              size: 16,
                              color: isPreviewingWeather
                                  ? PlantixTheme.primary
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
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ScientificSourceBadge(
                      source: isPreviewingWeather
                          ? 'Open-Meteo · Mô phỏng'
                          : (weather.isLiveOpenMeteo
                              ? 'Open-Meteo Live'
                              : 'Open-Meteo · Khí hậu'),
                      icon: isPreviewingWeather
                          ? Icons.tune_rounded
                          : Icons.cloud_done_outlined,
                      tintColor: PlantixTheme.canopyTint,
                      borderColor: PlantixTheme.canopyBorder,
                      foregroundColor: PlantixTheme.pandanInk,
                      iconColor: PlantixTheme.canopyGreen,
                    ),
                    Text(
                      weather.fungalRiskLevel == 'Cao'
                          ? 'Nguy cơ nấm: Cao'
                          : 'Nấm bệnh: ${weather.fungalRiskLevel}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: PlantixTheme.mossGreen,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Weekly Growth / Cycle Progress Water-Tube synced with focused bed
          if (_focusBedForPlot(plot) != null) ...[
            const SizedBox(height: 10),
            Builder(
              builder: (_) {
                final focusBed = _focusBedForPlot(plot)!;
                final cycle = _bedCycleProgress(focusBed);
                return Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  decoration: BoxDecoration(
                    color: PlantixTheme.surfaceSubtle,
                    borderRadius: BorderRadius.circular(
                      PlantixTheme.radiusControl,
                    ),
                    border: Border.all(color: PlantixTheme.border, width: 1),
                  ),
                  child: LiquidGlassProgressBar(
                    progress: cycle.progress,
                    height: 18,
                    leadingLabel: 'Chu kỳ · ${focusBed.cropNameVi}',
                    trailingLabel:
                        'Tuần ${cycle.currentWeek}/${cycle.totalWeeks}',
                    labels: const [
                      'Cây con',
                      'Phát triển',
                      'Ra hoa',
                      'Thu hoạch',
                    ],
                    currentStep: cycle.stepIndex,
                    totalSteps: 4,
                    semanticsLabel:
                        'Tiến trình sinh trưởng ${focusBed.cropNameVi} tuần ${cycle.currentWeek} trên ${cycle.totalWeeks}',
                  ),
                );
              },
            ),
          ],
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
          return SilkySpringPress(
            onTap: item.onTap,
            pressedScale: 0.92,
            borderRadius: BorderRadius.circular(PlantixTheme.radiusCard),
            child: Clay3DCard(
              width: 76,
              borderRadius: PlantixTheme.radiusCard,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Clay3DIcon(
                    item.asset,
                    size: 44,
                    borderRadius: PlantixTheme.radiusControl,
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

  void _openSeasonJournal(BuildContext context) {
    Navigator.of(context).push(
      SmoothPageRoute<void>(
        builder: (_) => SeasonJournalScreen(
          farmController: widget.farmController,
        ),
      ),
    );
  }

  Widget _buildNutritionToolsCard(BuildContext context, FarmPlot activePlot) {
    final hasJournalData =
        activePlot.harvests.isNotEmpty || activePlot.expenses.isNotEmpty;
    final journalSubtitle = hasJournalData
        ? 'Thu ${formatSeasonVnd(activePlot.totalRevenueVnd)} · Lãi ${formatSeasonVnd(activePlot.netProfitVnd, showPlusSign: true)}'
        : 'Ghi thu hoạch, chi phí & lãi/lỗ thực tế của vườn';

    return Clay3DCard(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Clay3DIcon(
                'fertilizer_npk_3d.png',
                size: 28,
                borderRadius: PlantixTheme.radiusControl,
                showFrame: false,
              ),
              SizedBox(width: 8),
              Expanded(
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
              SizedBox(width: 8),
              ScientificSourceBadge(
                source: '0đ · FAO',
                icon: Icons.verified_outlined,
                tintColor: PlantixTheme.pandanTint,
                borderColor: PlantixTheme.pandanBorder,
                foregroundColor: PlantixTheme.pandanInk,
                iconColor: PlantixTheme.pandanDeep,
              ),
            ],
          ),
          const SizedBox(height: 6),
          _buildNutritionToolTile(
            key: const ValueKey<String>('farm_open_season_journal_tile'),
            icon: Icons.menu_book_rounded,
            iconColor: PlantixTheme.chlorophyllGreen,
            iconBg: PlantixTheme.chlorophyllTint,
            title: 'Nhật ký mùa vụ & Thu hoạch',
            subtitle: journalSubtitle,
            onTap: () => _openSeasonJournal(context),
          ),
          const Divider(height: 1, color: PlantixTheme.border),
          _buildNutritionToolTile(
            icon: Icons.swap_horiz_rounded,
            iconColor: PlantixTheme.canopyGreen,
            iconBg: PlantixTheme.canopyTint,
            title: 'Quy đổi phân bón',
            subtitle: 'Phối liều tối ưu từ phân sẵn có tại nhà',
            onTap: () => _openFertilizerSubstitution(context),
          ),
          const Divider(height: 1, color: PlantixTheme.border),
          _buildNutritionToolTile(
            icon: Icons.science_rounded,
            iconColor: PlantixTheme.mossGreen,
            iconBg: PlantixTheme.mossTint,
            title: 'Kiểm tra tương kỵ',
            subtitle: 'Tránh kết tủa tắc béc, tự tách Bồn A / Bồn B',
            onTap: () => _openTankMix(context),
          ),
          const Divider(height: 1, color: PlantixTheme.border),
          _buildNutritionToolTile(
            icon: Icons.event_repeat_rounded,
            iconColor: PlantixTheme.pandanDeep,
            iconBg: PlantixTheme.pandanTint,
            title: 'Lịch bón co giãn',
            subtitle: 'Tự dời lịch 14 ngày theo mưa, nắng & quá liều',
            onTap: () => _openAdaptiveCalendar(context),
          ),
        ],
      ),
    );
  }

  Widget _buildNutritionToolTile({
    Key? key,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      key: key,
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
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
                  borderRadius: BorderRadius.circular(
                    PlantixTheme.radiusControl,
                  ),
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
    final opt = report.optimizationResult;

    return Clay3DCard(
      color: allDone ? PlantixTheme.pandanTint : PlantixTheme.surface,
      borderColor: allDone ? PlantixTheme.pandanGreen : null,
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
                      ? PlantixTheme.surface
                      : PlantixTheme.chlorophyllTint,
                  borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
                  border: Border.all(
                    color: allDone
                        ? PlantixTheme.pandanBorder
                        : PlantixTheme.chlorophyllBorder,
                    width: 1,
                  ),
                ),
                child: SmoothMetricText(
                  '$doneCount/$totalCount',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: allDone
                        ? PlantixTheme.pandanInk
                        : PlantixTheme.chlorophyllGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: PlantixTheme.sageBg,
              borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
              border: Border.all(color: PlantixTheme.canopyBorder, width: 1),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 5,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                const ScientificSourceBadge(
                  source: 'FAO EcoCrop · Optimal Transport',
                  icon: Icons.hub_outlined,
                ),
                SmoothMetricText(
                  opt.isNightShutdown
                      ? 'Ngắt van ban đêm · ${report.timeBlock.timeRange}'
                      : 'pH* ${opt.singleBarycenter.ph.toStringAsFixed(2)} · EC* ${opt.singleBarycenter.ec.toStringAsFixed(2)} mS/cm',
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.primaryDark,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Sloshing Liquid Glass progress bar synced with today's care tasks
          LiquidGlassProgressBar(
            progress: progress,
            height: 16,
            showPercentage: true,
            leadingLabel: allDone ? 'Hoàn thành hôm nay' : 'Tiến độ chăm sóc',
            waveIntensity: allDone ? 1.15 : 0.9,
            semanticsLabel: 'Tiến độ chăm sóc hôm nay $doneCount trên $totalCount',
          ),
          const SizedBox(height: 8),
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
              onTap: () {
                final task = CareTaskType.values[i];
                final wasDone = careLog.isDone(task);
                farmController.toggleCareTask(task);
                if (task == CareTaskType.watering && !wasDone) {
                  setState(() => _wateringPulseToken++);
                }
              },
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
              color: PlantixTheme.mossTint,
              borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
              border: Border.all(color: PlantixTheme.sageBorder, width: 1),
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
                        color: PlantixTheme.mossGreen,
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

  void _showMaxBedsReachedNotice(BuildContext context) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: PlantixTheme.textPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
          ),
          content: const Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: Color(0xFFFDE68A),
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Đã đạt tối đa 9 loại cây trên 1 ruộng 3D',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }

  Widget _buildBedsHeader(BuildContext context, FarmPlot plot) {
    final usedPct = plot.areaM2 > 0
        ? (plot.usedBedAreaM2 / plot.areaM2 * 100).clamp(0, 999)
        : 0.0;
    final bedCount = plot.beds.length;
    const maxBeds = FarmPlotController.maxBedsPerPlot;
    final isAtMaxBeds = bedCount >= maxBeds;

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Flexible(
                    child: Text(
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
                  ),
                  const SizedBox(width: 7),
                  Container(
                    key: const Key('farm_beds_capacity_badge'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2.5,
                    ),
                    decoration: BoxDecoration(
                      color: isAtMaxBeds
                          ? PlantixTheme.amberTint
                          : PlantixTheme.primaryTint,
                      borderRadius: BorderRadius.circular(
                        PlantixTheme.radiusBadge,
                      ),
                      border: Border.all(
                        color: isAtMaxBeds
                            ? PlantixTheme.amber.withValues(alpha: 0.45)
                            : PlantixTheme.primaryBorder,
                      ),
                    ),
                    child: SmoothMetricText(
                      '$bedCount/$maxBeds loại cây',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: isAtMaxBeds
                            ? PlantixTheme.amberText
                            : PlantixTheme.primaryDark,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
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
          key: const Key('farm_add_bed_btn'),
          label: isAtMaxBeds ? 'Tối đa 9/9' : 'Luống',
          icon: isAtMaxBeds
              ? Icons.check_circle_outline_rounded
              : Icons.add_rounded,
          variant: isAtMaxBeds
              ? TactileButtonVariant.surface
              : TactileButtonVariant.tonal,
          compact: true,
          borderRadius: PlantixTheme.radiusControl,
          onPressed: () {
            if (isAtMaxBeds) {
              _showMaxBedsReachedNotice(context);
              return;
            }
            _showAddOrEditBedSheet(context);
          },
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
    final bedCycle = _bedCycleProgress(bed);
    final isSelectedBed = _selectedBedId == bed.id;

    return Clay3DCard(
      color: isSelectedBed ? PlantixTheme.primaryTint : PlantixTheme.surface,
      borderColor: isSelectedBed ? PlantixTheme.primary : null,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: 3D Botanical Crop Badge + Title & spacing + Big tabular plant count
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SilkySpringPress(
                onTap: () => setState(() => _selectedBedId = bed.id),
                pressedScale: 0.90,
                borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
                child: Crop3DThumbnailBadge(
                  cropId: bed.cropId,
                  stageCode: bed.stageCode,
                  size: 46,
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
                                ? PlantixTheme.chlorophyllTint
                                : PlantixTheme.mossTint,
                            borderRadius: BorderRadius.circular(
                              PlantixTheme.radiusBadge,
                            ),
                            border: Border.all(
                              color: isIntercrop
                                  ? PlantixTheme.chlorophyllBorder
                                  : PlantixTheme.border,
                              width: 1,
                            ),
                          ),
                          child: Text(
                            isIntercrop
                                ? 'Xen ${bed.allCrops.length}'
                                : 'Đơn canh',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: isIntercrop
                                  ? PlantixTheme.chlorophyllGreen
                                  : PlantixTheme.mossGreen,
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
              // Big tabular plant count flat badge (0 animations for 120fps bed scrolling)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: PlantixTheme.surfaceSubtle,
                  borderRadius: BorderRadius.circular(
                    PlantixTheme.radiusControl,
                  ),
                  border: Border.all(color: PlantixTheme.border, width: 1),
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

          const SizedBox(height: 10),

          // Slim liquid-glass weekly growth progress bar for this bed
          LiquidGlassProgressBar(
            progress: bedCycle.progress,
            height: 13,
            leadingLabel: 'Giai đoạn · $primaryStage',
            trailingLabel:
                'Tuần ${bedCycle.currentWeek}/${bedCycle.totalWeeks}',
            waveIntensity: 0.85,
          ),

          const SizedBox(height: 10),
          const Divider(height: 1, color: PlantixTheme.border),
          const SizedBox(height: 8),

          // Primary + companion crops
          _buildCropOnBedRow(
            cropId: bed.cropId,
            stageCode: bed.stageCode,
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
              cropId: comp.cropId,
              stageCode: comp.stageCode,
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
                borderRadius: PlantixTheme.radiusControl,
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
    required String cropId,
    required String stageCode,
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
          Crop3DThumbnailBadge(
            cropId: cropId,
            stageCode: stageCode,
            size: 24,
            showSoilPlinth: false,
          ),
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
              borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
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
              borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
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
                          borderRadius: BorderRadius.circular(
                            PlantixTheme.radiusControl,
                          ),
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
                          borderRadius: BorderRadius.circular(
                            PlantixTheme.radiusControl,
                          ),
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
    if (existingBed == null && !farmController.canAddBedToActivePlot) {
      _showMaxBedsReachedNotice(context);
      return;
    }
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
                          borderRadius: PlantixTheme.radiusControl,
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
                          final added =
                              await farmController.addBedToActivePlot(bed);
                          if (!added) {
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            if (context.mounted) {
                              _showMaxBedsReachedNotice(context);
                            }
                            return;
                          }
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

  Widget _buildSatelliteFieldPreview(BuildContext context, FarmPlot plot) {
    final center = LatLng(plot.centroidLat, plot.centroidLng);
    final polygonPoints = plot.polygon
        .map((p) => LatLng(p.lat, p.lng))
        .toList(growable: false);

    return SizedBox(
      height: 204,
      width: double.infinity,
      child: Stack(
        children: [
          ColoredBox(
            color: const Color(0xFF13221C),
            child: FlutterMap(
              key: ValueKey<String>('farm_satellite_map_${plot.id}'),
              options: MapOptions(
                initialCenter: center,
                initialZoom: polygonPoints.length >= 3 ? 17.2 : 16.0,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
                  userAgentPackageName: 'vn.agrilib.agro_ot_mobile',
                ),
                if (polygonPoints.length >= 3)
                  PolygonLayer(
                    polygons: [
                      Polygon(
                        points: polygonPoints,
                        color: const Color(0xFF22C55E).withValues(alpha: 0.24),
                        borderColor: const Color(0xFF86EFAC),
                        borderStrokeWidth: 2.2,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: center,
                      width: 28,
                      height: 28,
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A).withValues(alpha: 0.86),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: const Color(0xFF86EFAC),
                            width: 1.5,
                          ),
                        ),
                        child: const Icon(
                          Icons.my_location_rounded,
                          size: 14,
                          color: Color(0xFF86EFAC),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Top-left GPS coordinate telemetry badge
          Positioned(
            top: 8,
            left: 8,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.84),
                  borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.20),
                  ),
                ),
                child: Text(
                  'GPS ${plot.centroidLat.toStringAsFixed(4)}, ${plot.centroidLng.toStringAsFixed(4)}',
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFE2E8F0),
                  ),
                ),
              ),
            ),
          ),
          // Top-right button to open full MapAreaPickerScreen
          Positioned(
            top: 8,
            right: 8,
            child: Material(
              color: const Color(0xFF0F172A).withValues(alpha: 0.86),
              borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
              child: InkWell(
                borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
                onTap: () => _remeasurePlotOnMap(context, plot),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8.5,
                    vertical: 4.5,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
                    border: Border.all(
                      color: const Color(0xFF86EFAC).withValues(alpha: 0.55),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.crop_free_rounded,
                        size: 13,
                        color: Color(0xFF86EFAC),
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Đo lại GPS',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static double _parseFirstDouble(String raw, double fallback) {
    final match = RegExp(r'(\d+(?:[.,]\d+)?)').firstMatch(raw);
    if (match == null) return fallback;
    final normalized = match.group(1)!.replaceAll(',', '.');
    return double.tryParse(normalized) ?? fallback;
  }
}

class _StageModeSegmentButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _StageModeSegmentButton({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: PlantixTheme.fastSpringDuration,
        curve: PlantixTheme.smoothCurve,
        decoration: BoxDecoration(
          color: selected ? PlantixTheme.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
          border: selected
              ? Border.all(color: PlantixTheme.primaryBorder, width: 1)
              : null,
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? PlantixTheme.primary : PlantixTheme.textMuted,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected
                      ? PlantixTheme.primaryDark
                      : PlantixTheme.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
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
                  borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
                  border: Border.all(
                    color: widget.isDone
                        ? PlantixTheme.primaryDark
                        : PlantixTheme.inputBorder,
                    width: 1.4,
                  ),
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
