import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/plantix_theme.dart';
import '../../data/models/agri_models.dart';
import '../screens/tools/cultivation_tips_screen.dart';
import '../state/agri_library_controller.dart';
import 'tactile_3d/tactile_3d.dart';

/// Khối thông tin nông học chi tiết trong trang Chi tiết cây trồng (Soft 3D Clay + Liquid Glass):
/// - Tiến trình sinh trưởng các tuần dạng ống nước thủy tinh sóng sánh (`CropWeeklyProgressCard`)
/// - Điều kiện canh tác (°C, mm, %, ánh sáng + mức tưới nước dạng ống kính nước)
/// - Khoảng cách trồng & sơ đồ minh họa trên nền kính xanh lá trong suốt
/// - Cây đồng hành & Luân canh + nút 3D mở Mẹo canh tác
class CropAgronomySections extends StatelessWidget {
  final AgriCrop crop;
  final AgriLibraryController? library;
  final int? currentAgeDays;
  final bool showWeeklyProgress;

  const CropAgronomySections({
    super.key,
    required this.crop,
    this.library,
    this.currentAgeDays,
    this.showWeeklyProgress = true,
  });

  @override
  Widget build(BuildContext context) {
    final cond = crop.cultivationConditions;
    final guide = crop.plantingGuide;
    final comp = crop.companionCrops;
    final rot = crop.cropRotation;
    final hasWeeklyData =
        crop.weeklyTimeline.isNotEmpty || crop.stages.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Card 0: Tiến trình các tuần dạng ống nước thủy tinh trong suốt
        if (showWeeklyProgress && hasWeeklyData) ...[
          StaggeredFadeSlide(
            index: 1,
            child: CropWeeklyProgressCard(
              crop: crop,
              currentAgeDays: currentAgeDays,
              library: library,
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Card 1: Điều kiện canh tác (°C, mm, %, ánh sáng + mức tưới)
        StaggeredFadeSlide(
          index: 2,
          child: Clay3DCard(
            borderRadius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: _sectionTitle('Điều kiện canh tác')),
                    const SizedBox(width: 8),
                    _wateringLevelBadge(cond.wateringLevel),
                  ],
                ),
                const SizedBox(height: 12),
                _wateringLiquidTube(cond.wateringLevel, crop.watering),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _conditionTile(
                        icon: Icons.thermostat_rounded,
                        iconColor: PlantixTheme.amber,
                        tint: PlantixTheme.amberTint,
                        label: 'Nhiệt độ',
                        value: cond.tempRangeC,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _conditionTile(
                        icon: Icons.water_drop_outlined,
                        iconColor: PlantixTheme.emerald,
                        tint: PlantixTheme.emeraldTint,
                        label: 'Độ ẩm',
                        value: cond.humidityPct,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _conditionTile(
                  icon: Icons.water_rounded,
                  iconColor: PlantixTheme.skyBlue,
                  tint: PlantixTheme.skyTint,
                  label: 'Lượng mưa',
                  value: cond.rainfallMm,
                  maxLines: 2,
                ),
                const SizedBox(height: 10),
                _conditionTile(
                  icon: Icons.wb_sunny_outlined,
                  iconColor: PlantixTheme.soilOlive,
                  tint: PlantixTheme.soilOliveTint,
                  label: 'Ánh sáng',
                  value: cond.sunExposure,
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Card 2: Khoảng cách trồng & sơ đồ minh họa kỹ thuật trên nền sage sạch nét
        StaggeredFadeSlide(
          index: 3,
          child: Clay3DCard(
            borderRadius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionTitle('Khoảng cách trồng'),
                const SizedBox(height: 12),
                Container(
                  height: 144,
                  width: double.infinity,
                  clipBehavior: Clip.antiAlias,
                  decoration: PlantixTheme.sageCardDecoration(radius: 16),
                  child: CustomPaint(
                    key: const ValueKey('planting_spacing_diagram'),
                    size: Size.infinite,
                    painter: _PlantingSpacingDiagramPainter(
                      rowLabel: guide.rowSpacingM,
                      plantLabel: guide.plantSpacingCm,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 11,
                    horizontal: 6,
                  ),
                  decoration: BoxDecoration(
                    color: PlantixTheme.surfaceSubtle,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: PlantixTheme.border, width: 1),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        Expanded(
                          child: _spacingMetric('Hàng', guide.rowSpacingM),
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(
                          child: _spacingMetric('Cây', guide.plantSpacingCm),
                        ),
                        if (guide.sowingDepthCm.isNotEmpty) ...[
                          const VerticalDivider(width: 1),
                          Expanded(
                            child: _spacingMetric(
                              'Độ sâu',
                              guide.sowingDepthCm,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Card 3: Đồng hành & Luân canh + nút 3D mở Mẹo canh tác
        StaggeredFadeSlide(
          index: 4,
          child: Clay3DCard(
            borderRadius: 22,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionTitle('Đồng hành & Luân canh'),
                const SizedBox(height: 12),
                _pairChipGroup(
                  goodLabel: 'Trồng cùng tốt',
                  goodItems: comp.good,
                  badLabel: 'Kỵ nhau',
                  badItems: comp.bad,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Divider(height: 1),
                ),
                _pairChipGroup(
                  goodLabel: 'Luân canh tốt',
                  goodItems: rot.good,
                  badLabel: 'Tránh nối tiếp',
                  badItems: rot.bad,
                ),
                if (library != null) ...[
                  const SizedBox(height: 16),
                  Tactile3DButton(
                    label: 'Mẹo canh tác (${crop.nameVi})',
                    icon: Icons.menu_book_rounded,
                    variant: TactileButtonVariant.tonal,
                    fullWidth: true,
                    onPressed: () {
                      Navigator.of(context).push(
                        SmoothPageRoute<void>(
                          builder: (_) => CultivationTipsScreen(
                            library: library!,
                            initialCropId: crop.id,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _wateringLiquidTube(String level, String frequencyText) {
    final (progress, energy) = switch (level) {
      'Cao' => (0.88, 1.25),
      'Thấp' => (0.34, 0.8),
      _ => (0.62, 1.0),
    };

    return LiquidGlassSurface(
      borderRadius: 16,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
      tone: LiquidGlassTone.light,
      enableBlur: false,
      showBubbles: false,
      waveIntensity: 0.7,
      child: LiquidGlassProgressBar(
        progress: progress,
        height: 16,
        leadingLabel: 'Mức nước tưới khuyến nghị',
        trailingLabel: frequencyText.isNotEmpty ? frequencyText : level,
        showPercentage: false,
        waveIntensity: energy,
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: 16.5,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.2,
        color: PlantixTheme.textPrimary,
      ),
    );
  }

  Widget _conditionTile({
    required IconData icon,
    required Color iconColor,
    required Color tint,
    required String label,
    required String value,
    int maxLines = 1,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: BoxDecoration(
        color: PlantixTheme.surfaceSubtle,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: PlantixTheme.border, width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 17, color: iconColor),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: PlantixTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  maxLines: maxLines,
                  overflow: TextOverflow.ellipsis,
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _wateringLevelBadge(String level) {
    if (level != 'Cao' && level != 'Thấp') {
      return LiquidGlassSurface.badge(
        tone: LiquidGlassTone.light,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.opacity_rounded,
              size: 13,
              color: PlantixTheme.primaryDark,
            ),
            const SizedBox(width: 4),
            Text(
              'Tưới: $level',
              style: PlantixTheme.pillTextStyle(
                color: PlantixTheme.primaryDark,
              ),
            ),
          ],
        ),
      );
    }

    final isHigh = level == 'Cao';
    final bg = isHigh ? PlantixTheme.skyTint : PlantixTheme.amberTint;
    final fg = isHigh ? PlantixTheme.skyBlue : PlantixTheme.amberText;
    final bd = isHigh
        ? PlantixTheme.skyBlue.withValues(alpha: 0.22)
        : PlantixTheme.amber.withValues(alpha: 0.28);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: bd, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.opacity_rounded, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            'Tưới: $level',
            style: PlantixTheme.pillTextStyle(color: fg),
          ),
        ],
      ),
    );
  }

  Widget _spacingMetric(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              color: PlantixTheme.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          SmoothMetricText(
            value,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: PlantixTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _pairChipGroup({
    required String goodLabel,
    required List<String> goodItems,
    required String badLabel,
    required List<String> badItems,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.check_circle_outline_rounded,
              size: 15,
              color: PlantixTheme.primary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                goodLabel,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: PlantixTheme.primaryDark,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: goodItems
              .map(
                (e) => _tagChip(
                  e,
                  PlantixTheme.primaryTint,
                  PlantixTheme.primaryDark,
                  isLiquidGreen: true,
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 11),
        Row(
          children: [
            const Icon(
              Icons.cancel_outlined,
              size: 15,
              color: PlantixTheme.coral,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                badLabel,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: PlantixTheme.coral,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: badItems
              .map(
                (e) => _tagChip(
                  e,
                  PlantixTheme.coralTint,
                  PlantixTheme.coral,
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  Widget _tagChip(
    String label,
    Color bg,
    Color fg, {
    bool isLiquidGreen = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
      decoration: BoxDecoration(
        color: isLiquidGreen ? null : bg,
        gradient: isLiquidGreen ? PlantixTheme.liquidGreenGlassGradient : null,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isLiquidGreen
              ? PlantixTheme.liquidGreenBorder.withValues(alpha: 0.78)
              : fg.withValues(alpha: 0.18),
          width: 1,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

/// Thẻ Tiến trình các tuần tương tác với thanh ống nước thủy tinh sóng sánh
/// (`LiquidGlassProgressBar`) & hộp khuyến nghị chăm sóc nền kính nước xanh lá.
class CropWeeklyProgressCard extends StatefulWidget {
  final AgriCrop crop;
  final int? currentAgeDays;
  final AgriLibraryController? library;
  final ValueChanged<int>? onWeekSelected;

  const CropWeeklyProgressCard({
    super.key,
    required this.crop,
    this.currentAgeDays,
    this.library,
    this.onWeekSelected,
  });

  @override
  State<CropWeeklyProgressCard> createState() => _CropWeeklyProgressCardState();
}

class _CropWeeklyProgressCardState extends State<CropWeeklyProgressCard> {
  late int _selectedIndex;

  List<_WeeklyMilestoneEntry> get _entries {
    if (widget.crop.weeklyTimeline.isNotEmpty) {
      return widget.crop.weeklyTimeline.asMap().entries.map((entry) {
        final item = entry.value;
        return _WeeklyMilestoneEntry(
          shortLabel: _compactWeekLabel(item.weekLabel, entry.key),
          weekLabel: item.weekLabel,
          stageTitle: item.stageTitle,
          advice: item.advice,
          fertilizing: item.fertilizing,
        );
      }).toList(growable: false);
    }

    return widget.crop.stages.asMap().entries.map((entry) {
      final st = entry.value;
      final startWeek = math.max(1, ((st.dayStart - 1) ~/ 7) + 1);
      final endWeek = math.max(startWeek, ((st.dayEnd - 1) ~/ 7) + 1);
      final shortLabel =
          startWeek == endWeek ? 'T$startWeek' : 'T$startWeek–$endWeek';
      return _WeeklyMilestoneEntry(
        shortLabel: shortLabel,
        weekLabel: 'Tuần $startWeek – Tuần $endWeek (${st.duration})',
        stageTitle: st.title,
        advice: st.tips.isNotEmpty
            ? st.tips.join(' ')
            : 'Duy trì pH ${st.idealPh.toStringAsFixed(1)} và EC ${st.idealEc.toStringAsFixed(1)} mS/cm.',
        fertilizing:
            'NPK ${st.npkRatio} · ${st.nGramPerPlant}g N – ${st.pGramPerPlant}g P – ${st.kGramPerPlant}g K/cây',
      );
    }).toList(growable: false);
  }

  static String _compactWeekLabel(String raw, int fallbackIndex) {
    final matches = RegExp(r'\d+').allMatches(raw).toList();
    if (matches.isEmpty) return 'T$fallbackIndex';
    final first = matches.first.group(0)!;
    if (matches.length >= 2) {
      final second = matches[1].group(0)!;
      if (second != first) return 'T$first–$second';
    }
    return 'T$first';
  }

  int _initialIndexForCrop() {
    final items = _entries;
    if (items.isEmpty) return 0;
    final age = widget.currentAgeDays;
    if (age == null || widget.crop.cycleDaysMax <= 0) {
      return items.length > 1 ? 1 : 0;
    }
    final frac = (age / widget.crop.cycleDaysMax).clamp(0.0, 1.0);
    return (frac * (items.length - 1)).round().clamp(0, items.length - 1);
  }

  @override
  void initState() {
    super.initState();
    _selectedIndex = _initialIndexForCrop();
  }

  @override
  void didUpdateWidget(covariant CropWeeklyProgressCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.crop.id != widget.crop.id) {
      _selectedIndex = _initialIndexForCrop();
    } else {
      final maxIdx = math.max(0, _entries.length - 1);
      if (_selectedIndex > maxIdx) {
        _selectedIndex = maxIdx;
      }
    }
  }

  void _selectWeek(int index) {
    final maxIdx = math.max(0, _entries.length - 1);
    final next = index.clamp(0, maxIdx);
    if (next == _selectedIndex) return;
    setState(() => _selectedIndex = next);
    widget.onWeekSelected?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final entries = _entries;
    if (entries.isEmpty) return const SizedBox.shrink();

    final safeIdx = _selectedIndex.clamp(0, entries.length - 1);
    final active = entries[safeIdx];
    final progress = entries.length <= 1
        ? 1.0
        : ((safeIdx + 1) / entries.length).clamp(0.08, 1.0);

    final totalWeeks = math.max(1, (widget.crop.cycleDaysMax / 7).ceil());
    final trailingMeta = widget.currentAgeDays != null
        ? 'Ngày ${widget.currentAgeDays}/${widget.crop.cycleDaysMax} · $totalWeeks tuần'
        : 'Mốc ${safeIdx + 1}/${entries.length} · ~$totalWeeks tuần';

    return Clay3DCard(
      borderRadius: 22,
      elevated: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Flexible(
                child: LiquidGlassSurface.badge(
                  tone: LiquidGlassTone.deep,
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.water_drop_rounded,
                        size: 13.5,
                        color: PlantixTheme.liquidFoam,
                      ),
                      SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'Tiến trình các tuần',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Tactile3DIconButton(
                icon: Icons.chevron_left_rounded,
                tooltip: 'Tuần trước',
                circular: true,
                size: 30,
                iconSize: 18,
                lipHeight: 2,
                onPressed: safeIdx > 0 ? () => _selectWeek(safeIdx - 1) : null,
              ),
              const SizedBox(width: 6),
              Tactile3DIconButton(
                icon: Icons.chevron_right_rounded,
                tooltip: 'Tuần kế tiếp',
                circular: true,
                size: 30,
                iconSize: 18,
                lipHeight: 2,
                variant: safeIdx < entries.length - 1
                    ? TactileButtonVariant.tonal
                    : TactileButtonVariant.surface,
                onPressed: safeIdx < entries.length - 1
                    ? () => _selectWeek(safeIdx + 1)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 12),
          LiquidGlassProgressBar(
            progress: progress,
            height: 24,
            leadingLabel: active.weekLabel,
            trailingLabel: trailingMeta,
            showPercentage: true,
            shimmer: true,
            labels: entries.map((e) => e.shortLabel).toList(growable: false),
            currentStep: safeIdx,
            totalSteps: entries.length,
            onStepTap: _selectWeek,
          ),
          const SizedBox(height: 12),
          LiquidGlassSurface(
            borderRadius: 16,
            padding: const EdgeInsets.all(13),
            tone: LiquidGlassTone.light,
            enableBlur: false,
            waveIntensity: 0.85,
            child: AnimatedSwitcher(
              duration: PlantixTheme.smoothDuration,
              switchInCurve: PlantixTheme.smoothCurve,
              child: Column(
                key: ValueKey<String>('${widget.crop.id}_week_$safeIdx'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.eco_rounded,
                        size: 16,
                        color: PlantixTheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          active.stageTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: PlantixTheme.primaryDark,
                            height: 1.25,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (active.advice.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      active.advice,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.8,
                        fontWeight: FontWeight.w500,
                        color: PlantixTheme.textPrimary,
                        height: 1.42,
                      ),
                    ),
                  ],
                  if (active.fertilizing.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: PlantixTheme.liquidGreenBorder
                              .withValues(alpha: 0.7),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 1),
                            child: Icon(
                              Icons.science_outlined,
                              size: 14.5,
                              color: PlantixTheme.primary,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              active.fertilizing,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: PlantixTheme.primaryDark,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyMilestoneEntry {
  final String shortLabel;
  final String weekLabel;
  final String stageTitle;
  final String advice;
  final String fertilizing;

  const _WeeklyMilestoneEntry({
    required this.shortLabel,
    required this.weekLabel,
    required this.stageTitle,
    required this.advice,
    required this.fertilizing,
  });
}

/// Vẽ sơ đồ minh họa kỹ thuật khoảng cách Hàng cách hàng (m) & Cây sang cây (cm)
class _PlantingSpacingDiagramPainter extends CustomPainter {
  final String rowLabel;
  final String plantLabel;

  _PlantingSpacingDiagramPainter({
    required this.rowLabel,
    required this.plantLabel,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final bedFillPaint = Paint()
      ..color = PlantixTheme.primaryBorder.withValues(alpha: 0.72);
    final bedBorderPaint = Paint()
      ..color = PlantixTheme.primary.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    final linePaint = Paint()
      ..color = PlantixTheme.primary
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final stemPaint = Paint()..color = PlantixTheme.primaryDark;
    final leafPaint = Paint()..color = PlantixTheme.emeraldGlow;
    final leafHighlightPaint = Paint()
      ..color = const Color(0xFF5AD48A).withValues(alpha: 0.85);

    final row1Y = size.height * 0.40;
    final row2Y = size.height * 0.78;
    const bedInset = 16.0;
    const bedHalfH = 11.0;
    final bedWidth = math.max(0.0, size.width - bedInset * 2);

    // 2 luống đất nổi bo tròn đều nhau
    for (final rowY in [row1Y, row2Y]) {
      final bedRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(bedInset, rowY - bedHalfH, bedWidth, bedHalfH * 2),
        const Radius.circular(11),
      );
      canvas.drawRRect(bedRect, bedFillPaint);
      canvas.drawRRect(bedRect, bedBorderPaint);
    }

    // 3 cây xanh đều nhau trên mỗi hàng (chừa khoảng thoáng bên phải cho mũi tên khoảng cách hàng)
    final xs = [size.width * 0.18, size.width * 0.46, size.width * 0.74];
    for (final y in [row1Y, row2Y]) {
      for (final x in xs) {
        canvas.drawCircle(Offset(x, y), 6.4, stemPaint);
        canvas.drawCircle(Offset(x - 5.2, y - 2.6), 4.0, leafPaint);
        canvas.drawCircle(Offset(x + 5.2, y - 2.6), 4.0, leafPaint);
        canvas.drawCircle(Offset(x, y - 5.0), 3.4, leafHighlightPaint);
      }
    }

    // Mũi tên ngang: Cây sang cây (cm) nằm gọn phía trên hàng 1
    final arrowY = row1Y - 22;
    canvas.drawLine(Offset(xs[0], arrowY), Offset(xs[1], arrowY), linePaint);
    // Vạch chặn đầu cuối + đầu mũi tên hai chiều
    canvas.drawLine(
      Offset(xs[0], arrowY - 4.5),
      Offset(xs[0], arrowY + 4.5),
      linePaint,
    );
    canvas.drawLine(
      Offset(xs[1], arrowY - 4.5),
      Offset(xs[1], arrowY + 4.5),
      linePaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(xs[0] + 5.0, arrowY - 3.2)
        ..lineTo(xs[0] + 0.8, arrowY)
        ..lineTo(xs[0] + 5.0, arrowY + 3.2),
      linePaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(xs[1] - 5.0, arrowY - 3.2)
        ..lineTo(xs[1] - 0.8, arrowY)
        ..lineTo(xs[1] - 5.0, arrowY + 3.2),
      linePaint,
    );

    _drawCenteredText(
      canvas,
      'Cây: $plantLabel',
      Offset((xs[0] + xs[1]) / 2, arrowY - 14),
      minX: 12,
      maxX: size.width - 12,
      minY: 6,
      maxY: arrowY - 5,
    );

    // Mũi tên dọc: Hàng cách hàng (m) ở bên phải nối giữa row1Y và row2Y
    final arrowX = size.width * 0.89;
    canvas.drawLine(Offset(arrowX, row1Y), Offset(arrowX, row2Y), linePaint);
    canvas.drawLine(
      Offset(arrowX - 4.5, row1Y),
      Offset(arrowX + 4.5, row1Y),
      linePaint,
    );
    canvas.drawLine(
      Offset(arrowX - 4.5, row2Y),
      Offset(arrowX + 4.5, row2Y),
      linePaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(arrowX - 3.2, row1Y + 5.0)
        ..lineTo(arrowX, row1Y + 0.8)
        ..lineTo(arrowX + 3.2, row1Y + 5.0),
      linePaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(arrowX - 3.2, row2Y - 5.0)
        ..lineTo(arrowX, row2Y - 0.8)
        ..lineTo(arrowX + 3.2, row2Y - 5.0),
      linePaint,
    );

    _drawCenteredText(
      canvas,
      'Hàng: $rowLabel',
      Offset(size.width * 0.46, (row1Y + row2Y) / 2),
      minX: 12,
      maxX: arrowX - 10,
      minY: row1Y + bedHalfH + 2,
      maxY: row2Y - bedHalfH - 2,
    );
  }

  void _drawCenteredText(
    Canvas canvas,
    String text,
    Offset center, {
    required double minX,
    required double maxX,
    required double minY,
    required double maxY,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          color: PlantixTheme.primaryDark,
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: math.max(0.0, maxX - minX));

    final dx = (center.dx - tp.width / 2)
        .clamp(minX, math.max(minX, maxX - tp.width))
        .toDouble();
    final dy = (center.dy - tp.height / 2)
        .clamp(minY, math.max(minY, maxY - tp.height))
        .toDouble();
    tp.paint(canvas, Offset(dx, dy));
  }

  @override
  bool shouldRepaint(covariant _PlantingSpacingDiagramPainter oldDelegate) =>
      oldDelegate.rowLabel != rowLabel || oldDelegate.plantLabel != plantLabel;
}
