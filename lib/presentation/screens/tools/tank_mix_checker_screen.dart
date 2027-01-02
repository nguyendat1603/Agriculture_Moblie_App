import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/agri_models.dart';
import '../../../domain/services/tank_mix_compatibility_service.dart';
import '../../state/agri_library_controller.dart';
import '../../widgets/scientific_source_badge.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';

/// Màn hình Kiểm tra Tương kỵ khi pha chung phân bón (Tank-Mix Compatibility)
/// theo phong cách Soft 3D Clay của AgriLib — 100% offline 0đ.
class TankMixCheckerScreen extends StatefulWidget {
  final AgriLibraryController? library;
  final List<String> initialItemIds;

  const TankMixCheckerScreen({
    super.key,
    this.library,
    this.initialItemIds = const [],
  });

  @override
  State<TankMixCheckerScreen> createState() => _TankMixCheckerScreenState();
}

class _TankMixCheckerScreenState extends State<TankMixCheckerScreen> {
  static const TankMixCompatibilityService _service =
      TankMixCompatibilityService();

  final Set<String> _selectedIds = <String>{};
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _verdictKey = GlobalKey();

  String? _activeScenarioId;
  bool _userModifiedSelection = false;
  List<String> _importedMarketNames = const [];

  @override
  void initState() {
    super.initState();
    _applyInitialItems();
    widget.library?.addListener(_handleLibraryUpdate);
  }

  @override
  void dispose() {
    widget.library?.removeListener(_handleLibraryUpdate);
    _scrollController.dispose();
    super.dispose();
  }

  void _handleLibraryUpdate() {
    if (!mounted) return;
    if (!_userModifiedSelection && widget.initialItemIds.isNotEmpty) {
      setState(_applyInitialItems);
    } else {
      setState(() {});
    }
  }

  void _applyInitialItems() {
    if (widget.initialItemIds.isEmpty) return;
    final marketFerts = widget.library?.fertilizers ?? const <MarketFertilizer>[];
    final mapped = _service.mapMarketFertilizerIds(
      widget.initialItemIds,
      marketFerts,
    );
    _selectedIds
      ..clear()
      ..addAll(mapped);
    _activeScenarioId = _detectMatchingScenario(_selectedIds);

    final names = <String>[];
    for (final rawId in widget.initialItemIds) {
      for (final f in marketFerts) {
        if (f.id == rawId) {
          names.add(f.name);
          break;
        }
      }
    }
    _importedMarketNames = names;
  }

  String? _detectMatchingScenario(Set<String> ids) {
    for (final scenario in TankMixCompatibilityService.presetScenarios) {
      if (ids.length == scenario.itemIds.length &&
          ids.containsAll(scenario.itemIds)) {
        return scenario.id;
      }
    }
    return null;
  }

  void _toggleItem(String id) {
    setState(() {
      _userModifiedSelection = true;
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
      _activeScenarioId = _detectMatchingScenario(_selectedIds);
    });
  }

  void _applyScenario(TankMixPresetScenario scenario) {
    setState(() {
      _userModifiedSelection = true;
      _importedMarketNames = const [];
      _selectedIds
        ..clear()
        ..addAll(scenario.itemIds);
      _activeScenarioId = scenario.id;
    });
  }

  void _toggleMarketFertilizer(MarketFertilizer fert) {
    final mapped = _service.mapMarketFertilizerIds(
      [fert.id],
      widget.library?.fertilizers ?? [fert],
    );
    if (mapped.isEmpty) return;
    _toggleItem(mapped.first);
  }

  void _clearSelection() {
    setState(() {
      _userModifiedSelection = true;
      _importedMarketNames = const [];
      _selectedIds.clear();
      _activeScenarioId = null;
    });
  }

  Future<void> _scrollToVerdict() async {
    final targetContext = _verdictKey.currentContext;
    if (targetContext == null) return;
    await Scrollable.ensureVisible(
      targetContext,
      duration: PlantixTheme.smoothDuration,
      curve: PlantixTheme.smoothCurve,
      alignment: 0.08,
    );
  }

  String _chipLabelFor(TankMixItem item) {
    switch (item.id) {
      case 'ca_no3':
        return 'Canxi Nitrat · Ca(NO₃)₂';
      case 'mg_so4':
        return 'Magie Sunfat · MgSO₄';
      case 'k2_so4':
        return 'Kali Trắng · SOP';
      case 'kno3':
        return 'Kali Nitrat · KNO₃';
      case 'kcl':
        return 'Kali Đỏ · KCl';
      case 'h3po4':
        return 'Axit H₃PO₄';
      case 'hno3':
        return 'Axit HNO₃';
      default:
        return item.shortName;
    }
  }

  _LevelVisuals _visualsFor(MixCompatibilityLevel level) {
    switch (level) {
      case MixCompatibilityLevel.compatible:
        return const _LevelVisuals(
          accent: PlantixTheme.healthy,
          darkText: PlantixTheme.healthyText,
          tint: PlantixTheme.healthyTint,
          border: PlantixTheme.primaryBorder,
          icon: Icons.verified_rounded,
          gradient: PlantixTheme.emeraldHeroGradient,
          buttonVariant: TactileButtonVariant.primary,
        );
      case MixCompatibilityLevel.caution:
        return const _LevelVisuals(
          accent: PlantixTheme.amber,
          darkText: PlantixTheme.amberText,
          tint: PlantixTheme.amberTint,
          border: Color(0xFFF3D19C),
          icon: Icons.warning_amber_rounded,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF9A4E04),
              Color(0xFFC26408),
              Color(0xFFD97706),
            ],
          ),
          buttonVariant: TactileButtonVariant.primary,
        );
      case MixCompatibilityLevel.incompatible:
        return const _LevelVisuals(
          accent: PlantixTheme.coral,
          darkText: PlantixTheme.coralText,
          tint: PlantixTheme.coralTint,
          border: Color(0xFFF5C2C2),
          icon: Icons.dangerous_rounded,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF881818),
              Color(0xFFB32020),
              Color(0xFFC62828),
            ],
          ),
          buttonVariant: TactileButtonVariant.danger,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedItems = TankMixCompatibilityService.catalog
        .where((item) => _selectedIds.contains(item.id))
        .toList();
    final report = _service.evaluateItems(selectedItems);
    final hasEnoughItems = selectedItems.length >= 2;
    final visuals = _visualsFor(report.overallLevel);
    final marketFerts = widget.library?.fertilizers ?? const <MarketFertilizer>[];

    return Scaffold(
      backgroundColor: PlantixTheme.background,
      appBar: AppBar(
        title: const Text('Kiểm tra tương kỵ pha phân'),
        actions: [
          if (_selectedIds.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: TextButton.icon(
                onPressed: _clearSelection,
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: const Text(
                  'Làm mới',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: _buildBottomStatusBar(
        report: report,
        hasEnoughItems: hasEnoughItems,
        visuals: visuals,
      ),
      body: ListView(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          // 1. Header Soft 3D Clay
          StaggeredFadeSlide(
            index: 0,
            child: Clay3DCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Clay3DIcon(
                    'fertilizer_npk_3d.png',
                    size: 48,
                    fallbackIcon: Icons.science_rounded,
                    fallbackColor: PlantixTheme.primary,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kiểm tra tương kỵ bồn pha',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.25,
                            color: PlantixTheme.textPrimary,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Chống kết tủa tắc béc · Tách Bồn A / Bồn B tự động',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: PlantixTheme.textMuted,
                            height: 1.3,
                          ),
                        ),
                        SizedBox(height: 5),
                        ScientificSourceBadge(
                          source: 'AgriLib Tank-Mix Chemistry',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: PlantixTheme.primaryTint,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: PlantixTheme.primaryBorder,
                        width: 1,
                      ),
                    ),
                    child: SmoothMetricText(
                      '${selectedItems.length} chất',
                      style: PlantixTheme.tabularValueStyle(
                        fontSize: 12.5,
                        color: PlantixTheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 2. Kịch bản kiểm tra nhanh
          StaggeredFadeSlide(
            index: 1,
            child: Clay3DCard(
              padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.bolt_rounded,
                        size: 17,
                        color: PlantixTheme.amber,
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Kịch bản kiểm tra nhanh',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: PlantixTheme.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Chạm chọn mẫu thực tế để xem ngay kết quả và cách tách bồn:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: PlantixTheme.textMuted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: TankMixCompatibilityService.presetScenarios
                        .map((scenario) {
                      final active = _activeScenarioId == scenario.id;
                      final scVisuals = _visualsFor(scenario.expectedLevel);
                      return Tactile3DPillChip(
                        label: scenario.title,
                        icon: scVisuals.icon,
                        selected: active,
                        compact: true,
                        selectedColor: scVisuals.accent,
                        onTap: () => _applyScenario(scenario),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 3. Chọn phân bón phân nhóm theo danh mục hóa học
          StaggeredFadeSlide(
            index: 2,
            child: Clay3DCard(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Chọn phân bón & chế phẩm pha chung',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: PlantixTheme.textPrimary,
                          ),
                        ),
                      ),
                      if (_selectedIds.isNotEmpty)
                        GestureDetector(
                          onTap: _clearSelection,
                          child: const Text(
                            'Bỏ chọn hết',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: PlantixTheme.coral,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (_importedMarketNames.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: PlantixTheme.sageBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: PlantixTheme.sageBorder,
                          width: 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.link_rounded,
                            size: 16,
                            color: PlantixTheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Đã quy đổi từ công thức: ${_importedMarketNames.join(', ')}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: PlantixTheme.healthyText,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  ...TankMixCompatibilityService.categories.map((category) {
                    final groupItems = TankMixCompatibilityService.catalog
                        .where((item) => item.category == category)
                        .toList();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            category,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.1,
                              color: PlantixTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Wrap(
                            spacing: 7,
                            runSpacing: 7,
                            children: groupItems.map((item) {
                              final selected = _selectedIds.contains(item.id);
                              final accentColor =
                                  item.group == MixChemicalGroup.limeAlkaline
                                      ? PlantixTheme.amber
                                      : item.group ==
                                                  MixChemicalGroup
                                                      .acidPhosphoric ||
                                              item.group ==
                                                  MixChemicalGroup.acidNitric
                                          ? PlantixTheme.coral
                                          : item.group ==
                                                  MixChemicalGroup
                                                      .calciumNitrate
                                              ? PlantixTheme.skyBlue
                                              : PlantixTheme.primary;
                              return Tactile3DPillChip(
                                emoji: item.emoji,
                                label: _chipLabelFor(item),
                                selected: selected,
                                compact: true,
                                selectedColor: accentColor,
                                onTap: () => _toggleItem(item.id),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    );
                  }),
                  if (marketFerts.isNotEmpty) ...[
                    const Divider(height: 16),
                    const Text(
                      'Chọn nhanh từ phân bón thị trường VN',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: PlantixTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 40,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        itemCount: marketFerts.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 7),
                        itemBuilder: (context, index) {
                          final fert = marketFerts[index];
                          final mapped = _service.mapMarketFertilizerIds(
                            [fert.id],
                            marketFerts,
                          );
                          final isSelected = mapped.isNotEmpty &&
                              _selectedIds.contains(mapped.first);
                          return Tactile3DPillChip(
                            label: fert.name,
                            icon: Icons.storefront_outlined,
                            selected: isSelected,
                            compact: true,
                            selectedColor: PlantixTheme.emeraldGlow,
                            onTap: () => _toggleMarketFertilizer(fert),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 4. Banner Kết luận tổng thể (Xanh / Vàng / Đỏ)
          Container(
            key: _verdictKey,
            child: _buildVerdictBanner(
              report: report,
              hasEnoughItems: hasEnoughItems,
              visuals: visuals,
            ),
          ),

          // 5. Sơ đồ tách Bồn A / Bồn B (hiển thị khi tương kỵ hoặc cần tách bồn)
          if (hasEnoughItems && report.requiresTankSplit) ...[
            const SizedBox(height: 14),
            _buildAbTankSplitCard(report),
          ],

          // 6. Phân tích chi tiết từng cặp
          if (hasEnoughItems && report.pairResults.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildPairBreakdownCard(report),
          ],

          // 7. Thứ tự hòa tan chuẩn
          const SizedBox(height: 14),
          _buildMixingOrderCard(report),
        ],
      ),
    );
  }

  Widget _buildBottomStatusBar({
    required TankMixReport report,
    required bool hasEnoughItems,
    required _LevelVisuals visuals,
  }) {
    final String statusText;
    final Color dotColor;
    if (!hasEnoughItems) {
      statusText = 'Chọn ≥ 2 loại phân để phân tích';
      dotColor = PlantixTheme.textMuted;
    } else if (report.overallLevel == MixCompatibilityLevel.incompatible) {
      statusText =
          'Tương kỵ · ${report.incompatiblePairs.length} cặp kết tủa';
      dotColor = PlantixTheme.coral;
    } else if (report.overallLevel == MixCompatibilityLevel.caution) {
      statusText = 'Thận trọng · ${report.cautionPairs.length} cặp lưu ý';
      dotColor = PlantixTheme.amber;
    } else {
      statusText = 'An toàn · ${report.pairResults.length} cặp đạt chuẩn';
      dotColor = PlantixTheme.healthy;
    }

    return Container(
      decoration: BoxDecoration(
        color: PlantixTheme.surface,
        border: const Border(
          top: BorderSide(color: PlantixTheme.border, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF12261A).withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SmoothMetricText(
                  statusText,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: hasEnoughItems
                        ? visuals.darkText
                        : PlantixTheme.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              if (hasEnoughItems)
                Tactile3DButton(
                  label: 'Xem kết quả',
                  icon: Icons.arrow_downward_rounded,
                  compact: true,
                  variant: visuals.buttonVariant,
                  customFaceColor:
                      report.overallLevel == MixCompatibilityLevel.caution
                          ? PlantixTheme.amber
                          : null,
                  onPressed: _scrollToVerdict,
                )
              else
                Tactile3DButton(
                  label: 'Thử Ca + MgSO₄',
                  icon: Icons.science_rounded,
                  compact: true,
                  variant: TactileButtonVariant.tonal,
                  onPressed: () {
                    _applyScenario(
                      TankMixCompatibilityService.presetScenarios[1],
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVerdictBanner({
    required TankMixReport report,
    required bool hasEnoughItems,
    required _LevelVisuals visuals,
  }) {
    if (!hasEnoughItems) {
      return Clay3DCard(
        padding: const EdgeInsets.all(16),
        color: PlantixTheme.sageBg,
        borderColor: PlantixTheme.sageBorder,
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: PlantixTheme.sageBorder),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.science_outlined,
                color: PlantixTheme.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    report.summaryHeadlineVi,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: PlantixTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    report.summaryDetailVi,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: PlantixTheme.textSecondary,
                      height: 1.38,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final incompatibleCount = report.incompatiblePairs.length;
    final cautionCount = report.cautionPairs.length;
    final compatibleCount = report.compatiblePairs.length;

    return Clay3DCard(
      padding: EdgeInsets.zero,
      elevated: true,
      borderColor: visuals.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            decoration: BoxDecoration(
              gradient: visuals.gradient,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: PlantixTheme.glassPillDecoration(radius: 14),
                      alignment: Alignment.center,
                      child: Icon(
                        visuals.icon,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            report.summaryHeadlineVi,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.2,
                              color: Colors.white,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            report.summaryDetailVi,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.92),
                              height: 1.38,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _verdictStatPill('$incompatibleCount tương kỵ'),
                    _verdictStatPill('$cautionCount thận trọng'),
                    _verdictStatPill('$compatibleCount an toàn'),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: report.selectedItems.map((item) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: visuals.tint,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: visuals.border, width: 1),
                  ),
                  child: Text(
                    '${item.emoji} ${item.shortName} (${item.formula})',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: visuals.darkText,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _verdictStatPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: PlantixTheme.glassPillDecoration(),
      child: SmoothMetricText(
        text,
        style: PlantixTheme.tabularValueStyle(
          fontSize: 12,
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildAbTankSplitCard(TankMixReport report) {
    final isWarningOnly = report.overallLevel == MixCompatibilityLevel.caution;

    return Clay3DCard(
      padding: const EdgeInsets.all(15),
      borderColor: isWarningOnly
          ? const Color(0xFFF3D19C)
          : const Color(0xFFF5C2C2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: PlantixTheme.iconBadgeDecoration(
                  fill: PlantixTheme.skyTint,
                  borderColor: PlantixTheme.skyBlue.withValues(alpha: 0.25),
                  radius: 12,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.hub_rounded,
                  size: 19,
                  color: PlantixTheme.skyBlue,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isWarningOnly
                          ? 'Gợi ý tách Bồn A / Bồn B an toàn hơn'
                          : 'Sơ đồ tách Bồn A / Bồn B bắt buộc',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Tương thích hệ thống châm phân Bồn trộn 100 & van 107–113',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: PlantixTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildTankColumn(
                  title: 'BỒN A',
                  subtitle: 'Canxi & Đạm Nitrat',
                  accentColor: PlantixTheme.skyBlue,
                  bgColor: PlantixTheme.skyTint,
                  items: report.tankAItems,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildTankColumn(
                  title: 'BỒN B',
                  subtitle: 'Lân, Sunfat & Vi lượng',
                  accentColor: PlantixTheme.primary,
                  bgColor: PlantixTheme.emeraldTint,
                  items: report.tankBItems,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: PlantixTheme.surfaceSubtle,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: PlantixTheme.border),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.water_drop_outlined,
                  size: 16,
                  color: PlantixTheme.primary,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Bơm châm Bồn A và Bồn B riêng biệt vào đường ống chính đã pha loãng (Bồn 100, tỉ lệ 1:100) để hai nhóm chỉ gặp nhau khi đã loãng hoàn toàn.',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: PlantixTheme.textSecondary,
                      height: 1.38,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (report.separateApplicationItems.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: PlantixTheme.coralTint,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: PlantixTheme.coral.withValues(alpha: 0.30),
                  width: 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.block_rounded,
                        size: 16,
                        color: PlantixTheme.coral,
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Tách riêng hoàn toàn — Không nạp vào Bồn A hay Bồn B',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: PlantixTheme.coralText,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: report.separateApplicationItems.map((item) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: PlantixTheme.coral.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Text(
                          '${item.emoji} ${item.nameVi}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: PlantixTheme.coralText,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Bón trực tiếp vào đất hoặc tưới riêng đợt cách các phân hòa tan khác tối thiểu 7–14 ngày.',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: PlantixTheme.coralText,
                      height: 1.35,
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

  Widget _buildTankColumn({
    required String title,
    required String subtitle,
    required Color accentColor,
    required Color bgColor,
    required List<TankMixItem> items,
  }) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.24),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accentColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${items.length} chất',
                  textAlign: TextAlign.right,
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 11.5,
                    color: accentColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: accentColor.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Không có chất nào',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: PlantixTheme.textMuted,
                ),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: items.map((item) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: accentColor.withValues(alpha: 0.16),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${item.emoji} ${item.shortName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: PlantixTheme.textPrimary,
                        ),
                      ),
                      Text(
                        item.formula,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: accentColor,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildPairBreakdownCard(TankMixReport report) {
    return Clay3DCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.compare_arrows_rounded,
                size: 19,
                color: PlantixTheme.primary,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Chi tiết tương tác từng cặp (${report.pairResults.length} cặp)',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...report.pairResults.map(_buildPairTile),
        ],
      ),
    );
  }

  Widget _buildPairTile(TankMixPairResult pair) {
    final v = _visualsFor(pair.level);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: v.tint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: v.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(v.icon, size: 18, color: v.accent),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  '${pair.itemA.shortName} + ${pair.itemB.shortName}',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: v.darkText,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: v.accent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  pair.level.shortBadgeVi,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          if (pair.reactionTag != null && pair.reactionTag!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: v.border),
              ),
              child: Text(
                'Phản ứng: ${pair.reactionTag}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: v.darkText,
                ),
              ),
            ),
          ],
          const SizedBox(height: 7),
          Text(
            pair.chemicalReasonVi,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: PlantixTheme.textPrimary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 7),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.80),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.tips_and_updates_outlined,
                  size: 15,
                  color: v.accent,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    pair.recommendationVi,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: v.darkText,
                      height: 1.38,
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

  Widget _buildMixingOrderCard(TankMixReport report) {
    return Clay3DCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.format_list_numbered_rounded,
                size: 19,
                color: PlantixTheme.primary,
              ),
              SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Thứ tự hòa tan chuẩn',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Tuân thủ trình tự hòa tan giúp dung dịch trong suốt, không vón cục và bảo vệ béc tưới.',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: PlantixTheme.textMuted,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          ...report.mixingOrderSteps.asMap().entries.map((entry) {
            final stepNumber = entry.key + 1;
            final stepText = entry.value;
            final isLast = stepNumber == report.mixingOrderSteps.length;
            return Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: PlantixTheme.primaryTint,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: PlantixTheme.primaryBorder,
                        width: 1,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '$stepNumber',
                      style: PlantixTheme.tabularValueStyle(
                        fontSize: 12,
                        color: PlantixTheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      stepText,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: PlantixTheme.textPrimary,
                        height: 1.42,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _LevelVisuals {
  final Color accent;
  final Color darkText;
  final Color tint;
  final Color border;
  final IconData icon;
  final Gradient gradient;
  final TactileButtonVariant buttonVariant;

  const _LevelVisuals({
    required this.accent,
    required this.darkText,
    required this.tint,
    required this.border,
    required this.icon,
    required this.gradient,
    required this.buttonVariant,
  });
}
