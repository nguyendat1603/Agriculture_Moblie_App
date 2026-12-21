import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../core/utils/vietnamese_text.dart';
import '../../../data/models/agri_models.dart';
import '../../../data/models/farm_plot_models.dart';
import '../../../domain/services/agri_ai_agent_service.dart';
import '../../state/agri_library_controller.dart';
import '../../state/farm_nutrition_controller.dart';
import '../../state/farm_plot_controller.dart';
import '../../widgets/mam_xanh_logo.dart';
import '../tools/dosage_sprayer_calculator_screen.dart';
import '../tools/farm_economics_calculator_screen.dart';
import '../tools/map_area_picker_screen.dart';
import '../tools/symptom_checker_screen.dart';

/// Tab 0: Trang trại (Smart Farm Management) — Quản lý thửa ruộng GPS,
/// Thời tiết tọa độ trực tiếp, Đơn canh / Xen canh / Luân canh & Luống cây.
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
            title: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                MamXanhLogo(size: 30, borderRadius: 9),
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
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: PlantixTheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: () => _showCreatePlotSheet(context),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Tạo ruộng'),
                ),
              ),
            ],
          ),
          body: activePlot == null
              ? _buildEmptyState(context)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
                  children: [
                    // 1. Horizontal plot selector chips
                    if (plots.isNotEmpty) ...[
                      SizedBox(
                        height: 40,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: plots.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, idx) {
                            final plot = plots[idx];
                            final selected = plot.id == activePlot.id;
                            return ChoiceChip(
                              label: Text(
                                plot.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              selected: selected,
                              onSelected: (_) =>
                                  farmController.selectPlot(plot.id),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // 2. Active Farm Hero Card (Gradient + GPS Area + Live GPS Weather + Delete Plot)
                    _buildActiveFarmHero(context, activePlot, weather),

                    const SizedBox(height: 14),

                    // 3. Daily Field Care Checklist ("Chăm sóc hôm nay")
                    if (aiReport != null) ...[
                      _buildDailyCareChecklistCard(
                        context,
                        activePlot,
                        aiReport,
                        weather,
                      ),
                      const SizedBox(height: 16),
                    ],

                    // 4. Quick Shortcut Bar
                    _buildQuickShortcutBar(context, activePlot),

                    const SizedBox(height: 18),

                    // 5. Cultivation Mode Switcher & Guidance
                    _buildCultivationModeSection(context, activePlot),

                    const SizedBox(height: 20),

                    // 6. Beds & Crops List (Single-crop & Intercropped Beds)
                    _buildBedsHeader(context, activePlot),
                    const SizedBox(height: 10),
                    if (activePlot.beds.isEmpty)
                      _buildEmptyBedsCard(context)
                    else
                      ...activePlot.beds.map(
                        (bed) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _buildBedCard(context, bed),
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
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: PlantixTheme.surfaceSubtle,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.agriculture_rounded,
                size: 30,
                color: PlantixTheme.primary,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Chưa có mảnh ruộng nào',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: PlantixTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Khoanh vùng thửa ruộng trên bản đồ vệ tinh để theo dõi thời tiết GPS, lịch chăm sóc hàng ngày và đơn phân bón AI.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: PlantixTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                shape: const StadiumBorder(),
              ),
              onPressed: () => _showCreatePlotSheet(context),
              icon: const Icon(Icons.add_location_alt_outlined, size: 18),
              label: const Text('+ Tạo ruộng trên bản đồ'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeletePlot(BuildContext context, FarmPlot plot) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          title: const Text(
            'Xóa mảnh ruộng này?',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Text(
            'Bạn có chắc muốn xóa "${plot.name}" (${plot.areaM2.toStringAsFixed(0)} m², ${plot.beds.length} luống cây)? Hành động này không thể hoàn tác.',
            style: const TextStyle(fontSize: 13.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: PlantixTheme.coral,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: const Text('Xóa ruộng'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await farmController.deletePlot(plot.id);
    }
  }

  Widget _buildActiveFarmHero(
    BuildContext context,
    FarmPlot plot,
    WeatherAdvisory weather,
  ) {
    final areaHa = plot.areaM2 / 10000.0;
    final Color sprayDotColor;
    final String sprayLabel;
    if (weather.sprayLevel == 'bad' ||
        weather.sprayLevel == 'avoid' ||
        weather.rainProbabilityPct >= 65) {
      sprayDotColor = PlantixTheme.coral;
      sprayLabel = 'Tránh phun';
    } else if (weather.sprayLevel == 'good' ||
        weather.rainProbabilityPct < 35) {
      sprayDotColor = PlantixTheme.healthy;
      sprayLabel = 'Phun thuốc tốt';
    } else {
      sprayDotColor = PlantixTheme.amber;
      sprayLabel = 'Cân nhắc phun';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: PlantixTheme.cardDecoration(radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row: Plot name + location + subtle delete icon button
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plot.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: PlantixTheme.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: PlantixTheme.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${plot.locationLabel} • ${plot.cultivationMode.labelVi}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: PlantixTheme.textSecondary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Xóa mảnh ruộng này',
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(
                  minWidth: 34,
                  minHeight: 34,
                ),
                padding: EdgeInsets.zero,
                onPressed: () => _confirmDeletePlot(context, plot),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: PlantixTheme.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // GPS area badge + bed/plant count (crisp editorial metadata)
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: PlantixTheme.primaryTint,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: PlantixTheme.primaryBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.square_foot_rounded,
                      size: 13.5,
                      color: PlantixTheme.primary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${plot.areaM2.toStringAsFixed(0)} m² (${areaHa.toStringAsFixed(2)} ha)',
                      style: PlantixTheme.tabularValueStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: PlantixTheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${plot.beds.length} luống • ${plot.totalPlants} cây',
                style: PlantixTheme.tabularValueStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: PlantixTheme.textSecondary,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),
          const Divider(height: 1, color: PlantixTheme.border),
          const SizedBox(height: 12),

          // Clean inline GPS Weather + spray status strip (high contrast outdoors)
          Row(
            children: [
              const Icon(
                Icons.wb_sunny_outlined,
                size: 16,
                color: PlantixTheme.textSecondary,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  '${weather.temperatureC.toStringAsFixed(1)}°C  •  Ẩm ${weather.humidityPct}%  •  Gió ${weather.windSpeedKmh.toStringAsFixed(0)} km/h',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
              ),
              if (farmController.isLoadingWeather)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: PlantixTheme.primary,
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
          const SizedBox(height: 6),
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: sprayDotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Text(
                sprayLabel,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: PlantixTheme.textPrimary,
                ),
              ),
              const Text(
                '  ·  ',
                style: TextStyle(
                  fontSize: 12,
                  color: PlantixTheme.textMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Expanded(
                child: Text(
                  weather.sprayAdvice,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: PlantixTheme.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDailyCareChecklistCard(
    BuildContext context,
    FarmPlot plot,
    AiFarmReport report,
    WeatherAdvisory weather,
  ) {
    final careLog = farmController.todayCareLog;
    final doneCount = careLog.completedCount;
    final totalCount = CareTaskType.values.length;
    final allDone = doneCount == totalCount;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: PlantixTheme.cardDecoration(radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Chăm sóc hôm nay',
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
              const SizedBox(width: 8),
              Text(
                '$doneCount/$totalCount',
                style: PlantixTheme.tabularValueStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: allDone
                      ? PlantixTheme.primary
                      : PlantixTheme.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: doneCount / totalCount,
              minHeight: 3,
              backgroundColor: PlantixTheme.surfaceMuted,
              valueColor: const AlwaysStoppedAnimation<Color>(
                PlantixTheme.primary,
              ),
            ),
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < CareTaskType.values.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: PlantixTheme.border),
            _buildCareTaskRow(
              task: CareTaskType.values[i],
              isDone: careLog.isDone(CareTaskType.values[i]),
              advice: _recommendationForCareTask(
                CareTaskType.values[i],
                report,
                weather,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCareTaskRow({
    required CareTaskType task,
    required bool isDone,
    required String advice,
  }) {
    return InkWell(
      onTap: () => farmController.toggleCareTask(task),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(
                isDone
                    ? Icons.check_box_rounded
                    : Icons.check_box_outline_blank_rounded,
                size: 20,
                color: isDone
                    ? PlantixTheme.primary
                    : PlantixTheme.textMuted,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.labelVi,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isDone
                          ? PlantixTheme.textMuted
                          : PlantixTheme.textPrimary,
                      decoration: isDone ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  if (!isDone) ...[
                    const SizedBox(height: 2),
                    Text(
                      advice,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: PlantixTheme.textSecondary,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _recommendationForCareTask(
    CareTaskType task,
    AiFarmReport report,
    WeatherAdvisory weather,
  ) {
    final opt = report.optimizationResult;
    switch (task) {
      case CareTaskType.watering:
        if (opt.isNightShutdown) {
          return 'Khối 4 ban đêm: Ngắt van cấp dịch & xả ống bảo vệ rễ.';
        }
        if (opt.isMultiBarycenterActive) {
          return 'Tưới cuốn chiếu ${opt.clusters.length} cụm EC tăng dần (${report.timeBlock.timeRange}).';
        }
        return 'Tưới ${report.timeBlock.name} (${report.timeBlock.timeRange}) • Tiết kiệm ${opt.costSavings.savedCleanWaterLiters.toStringAsFixed(0)}L nước.';
      case CareTaskType.fertilizing:
        final npkStr =
            'N ${report.totalNGrams.toStringAsFixed(0)}g • P ${report.totalPGrams.toStringAsFixed(0)}g • K ${report.totalKGrams.toStringAsFixed(0)}g';
        if (report.fertilizerRecommendations.isNotEmpty) {
          final top = report.fertilizerRecommendations.first;
          return '${top.fertilizer.name} ~${top.recommendedGrams.toStringAsFixed(0)}g ($npkStr)';
        }
        return 'Nhu cầu hôm nay: $npkStr';
      case CareTaskType.pestControl:
        return '${weather.sprayStatus}: ${weather.sprayAdvice}';
      case CareTaskType.phEcCheck:
        if (opt.isNightShutdown) {
          return 'Đang ngắt van ban đêm — đo lại pH/EC đầu giờ sáng mai.';
        }
        return 'Mục tiêu bể 100: pH* ${opt.singleBarycenter.ph.toStringAsFixed(2)} • EC* ${opt.singleBarycenter.ec.toStringAsFixed(2)} mS/cm.';
    }
  }

  Widget _buildQuickShortcutBar(BuildContext context, FarmPlot plot) {
    final shortcuts = [
      (
        icon: Icons.satellite_alt_rounded,
        label: 'Đo lại Maps',
        onTap: () => _remeasurePlotOnMap(context, plot),
      ),
      (
        icon: Icons.auto_awesome_outlined,
        label: 'Hỏi Trợ lý AI',
        onTap: onOpenAiTab,
      ),
      (
        icon: Icons.calculate_outlined,
        label: 'Tính kinh tế',
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => FarmEconomicsCalculatorScreen(library: library),
          ),
        ),
      ),
      (
        icon: Icons.science_outlined,
        label: 'Tính liều lượng',
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => DosageSprayerCalculatorScreen(library: library),
          ),
        ),
      ),
      (
        icon: Icons.medical_services_outlined,
        label: 'Kiểm tra bệnh',
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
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
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: shortcuts.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final item = shortcuts[index];
          return Material(
            color: PlantixTheme.surface,
            shape: const StadiumBorder(
              side: BorderSide(color: PlantixTheme.border, width: 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: item.onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 13),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(item.icon, size: 16, color: PlantixTheme.primary),
                    const SizedBox(width: 6),
                    Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: PlantixTheme.textPrimary,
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

  Widget _buildCultivationModeSection(BuildContext context, FarmPlot plot) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: PlantixTheme.cardDecoration(radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Chế độ canh tác',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
              color: PlantixTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<CultivationMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: CultivationMode.monoculture,
                  label: Text(
                    'Đơn canh',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ButtonSegment(
                  value: CultivationMode.intercropping,
                  label: Text(
                    'Xen canh',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ButtonSegment(
                  value: CultivationMode.rotation,
                  label: Text(
                    'Luân canh',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              selected: {plot.cultivationMode},
              onSelectionChanged: (selection) {
                if (selection.isNotEmpty) {
                  farmController.setCultivationMode(selection.first);
                }
              },
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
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
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Gợi ý Đơn canh đồng bộ',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: PlantixTheme.primaryDark,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              plot.cultivationMode.descriptionVi,
              style: const TextStyle(
                fontSize: 12.5,
                color: PlantixTheme.textSecondary,
              ),
            ),
          ],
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
              '${bed.cropNameVi}: hợp xen với ${crop.companionCrops.good.take(3).join(", ")}',
            );
          }
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              cropNames.length >= 2
                  ? 'Đang xen canh ${cropNames.length} loại cây (${cropNames.join(", ")})'
                  : 'Gợi ý Xen canh đa tầng',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: PlantixTheme.primaryDark,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              tips.isNotEmpty
                  ? tips.take(2).join('\n')
                  : 'Thêm từ 2 luống cây khác nhau để Trợ lý AI kiểm tra tương thích rễ và tối ưu pH/EC chung.',
              style: const TextStyle(
                fontSize: 12.5,
                color: PlantixTheme.textSecondary,
              ),
            ),
          ],
        );

      case CultivationMode.rotation:
        final steps = plot.rotationPlan;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Kế hoạch Luân canh cắt mầm bệnh',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: PlantixTheme.primaryDark,
              ),
            ),
            const SizedBox(height: 6),
            if (steps.isEmpty)
              const Text(
                'Luân phiên cây họ Cà / Bầu bí với cây họ Đậu hoặc Rau ăn lá sau mỗi vụ để phục hồi đạm và giảm tuyến trùng.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: PlantixTheme.textSecondary,
                ),
              )
            else
              ...steps.map(
                (step) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '• ',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: PlantixTheme.primary,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${step.seasonName}: ${step.cropNameVi} (${step.durationDays} ngày)${step.note.isNotEmpty ? ' — ${step.note}' : ''}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: PlantixTheme.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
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
                'Luống cây trong ruộng',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                  color: PlantixTheme.textPrimary,
                ),
              ),
              Text(
                'Đã bố trí ${plot.usedBedAreaM2.toStringAsFixed(0)} / ${plot.areaM2.toStringAsFixed(0)} m² (${usedPct.toStringAsFixed(0)}%)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PlantixTheme.tabularValueStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: PlantixTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: const StadiumBorder(),
          ),
          onPressed: () => _showAddOrEditBedSheet(context),
          icon: const Icon(Icons.add_rounded, size: 16),
          label: const Text('Thêm luống'),
        ),
      ],
    );
  }

  Widget _buildEmptyBedsCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: PlantixTheme.cardDecoration(radius: 20),
      child: Column(
        children: [
          const Text(
            'Chưa có luống cây nào trong thửa ruộng này.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: PlantixTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(shape: const StadiumBorder()),
            onPressed: () => _showAddOrEditBedSheet(context),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Thêm luống cây đầu tiên'),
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

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      decoration: PlantixTheme.cardDecoration(radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row: clean emoji + title + single/intercrop label + edit/delete
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Text(
                  bed.emoji,
                  style: const TextStyle(fontSize: 22),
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
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                              color: PlantixTheme.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isIntercrop
                                ? PlantixTheme.primaryTint
                                : PlantixTheme.surfaceSubtle,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            isIntercrop
                                ? 'Xen canh ${bed.allCrops.length} cây'
                                : 'Đơn canh',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isIntercrop
                                  ? PlantixTheme.primary
                                  : PlantixTheme.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${bed.totalPlantsInBed} cây  •  ${bed.bedAreaM2.toStringAsFixed(0)} m²  •  ${bed.rowSpacingM.toStringAsFixed(2)}m × ${bed.plantSpacingCm.toStringAsFixed(0)}cm',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PlantixTheme.tabularValueStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: PlantixTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Sửa luống',
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: () =>
                        _showAddOrEditBedSheet(context, existingBed: bed),
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 18,
                      color: PlantixTheme.textMuted,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Xóa luống',
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: () =>
                        farmController.removeBedFromActivePlot(bed.id),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: PlantixTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 12),
          const Divider(height: 1, color: PlantixTheme.border),
          const SizedBox(height: 8),

          // Flat crop list on this bed (primary + companion crops)
          _buildCropOnBedRow(
            emoji: bed.emoji,
            name: bed.cropNameVi,
            plantCount: bed.plantCount,
            stageLabel: primaryStage,
            isPrimary: true,
          ),
          for (final comp in bed.companionCrops) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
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

          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: PlantixTheme.primary,
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: () => _showAddIntercropSheet(context, bed),
              icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
              label: const Text('+ Xen canh thêm cây'),
            ),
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
          Text(emoji, style: const TextStyle(fontSize: 16)),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                Text(
                  '${isPrimary ? 'Cây chính' : 'Cây xen canh'} • $plantCount cây',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: PlantixTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            stageLabel,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: PlantixTheme.textSecondary,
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
                    size: 16,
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
        return 'Cảnh báo xung đột: ${candidate.nameVi} không nên trồng xen canh sát ${existing.cropNameVi} (dễ cạnh tranh dinh dưỡng hoặc lây chéo sâu bệnh).';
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
                      'Xen canh thêm cây vào luống ${bed.cropNameVi}',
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
                        labelText: 'Chọn cây trồng xen canh',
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
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              size: 18,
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
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.verified_outlined,
                              size: 18,
                              color: PlantixTheme.emerald,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Tương thích tốt: ${selectedCrop.nameVi} hỗ trợ xen canh hiệu quả với ${bed.cropNameVi}.',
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
                              labelText: 'Số lượng cây',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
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
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Thêm vào luống xen canh'),
                      ),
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
      MaterialPageRoute(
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
                      'Tạo thửa ruộng mới',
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
                        labelText: 'Tên thửa ruộng',
                        hintText: 'VD: Vườn rau nhà màng số 2',
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final res = await Navigator.of(ctx)
                              .push<MapAreaPickerResult>(
                            MaterialPageRoute(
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
                        icon: const Icon(Icons.satellite_alt_rounded, size: 18),
                        label: Text(
                          polygon.length >= 3
                              ? 'Đã khoanh ${polygon.length} điểm (${areaCtrl.text} m²)'
                              : 'Khoanh vùng trên bản đồ vệ tinh',
                        ),
                      ),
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
                    SegmentedButton<CultivationMode>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: CultivationMode.monoculture,
                          label: Text('Đơn canh'),
                        ),
                        ButtonSegment(
                          value: CultivationMode.intercropping,
                          label: Text('Xen canh'),
                        ),
                        ButtonSegment(
                          value: CultivationMode.rotation,
                          label: Text('Luân canh'),
                        ),
                      ],
                      selected: {mode},
                      onSelectionChanged: (s) {
                        if (s.isNotEmpty) setSheetState(() => mode = s.first);
                      },
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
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
                        child: const Text('Lưu thửa ruộng'),
                      ),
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
                      existingBed == null
                          ? 'Thêm luống cây mới'
                          : 'Chỉnh sửa luống cây',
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
                        labelText: 'Chọn cây trồng (Thư viện 25 cây)',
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
                        labelText: 'Giai đoạn sinh trưởng',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'seedling',
                          child: Text('Cây con'),
                        ),
                        DropdownMenuItem(
                          value: 'vegetative',
                          child: Text('Sinh trưởng thân lá'),
                        ),
                        DropdownMenuItem(
                          value: 'flowering',
                          child: Text('Ra hoa'),
                        ),
                        DropdownMenuItem(
                          value: 'fruiting',
                          child: Text('Nuôi quả / Thu hoạch'),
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
                              labelText: 'Diện tích luống (m²)',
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
                              labelText: 'Hàng cách hàng (m)',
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
                              labelText: 'Cây cách cây (cm)',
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
                              labelText: 'Số lượng cây',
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
                            'Gợi ý tự động theo mật độ: $suggestedCount cây',
                            style: const TextStyle(
                              fontSize: 12,
                              color: PlantixTheme.emerald,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setSheetState(() {
                              manualPlantCountOverride = false;
                              plantCountCtrl.text = suggestedCount.toString();
                            });
                          },
                          child: const Text('Dùng gợi ý'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () async {
                          final bedArea =
                              double.tryParse(areaCtrl.text.trim()) ?? 200.0;
                          final rSpacing =
                              double.tryParse(rowSpacingCtrl.text.trim()) ??
                                  0.6;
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
                        child: Text(
                          existingBed == null ? 'Thêm luống cây' : 'Lưu thay đổi',
                        ),
                      ),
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
