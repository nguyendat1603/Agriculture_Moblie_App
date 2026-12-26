import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';
import '../details/crop_detail_screen.dart';

/// Màn hình Mẹo canh tác (Soft 3D Clay):
/// - Chọn loại cây canh tác trong 25 loại cây qua Tactile3DPillChip.
/// - Tab 1: 9 chủ đề dạng accordion gọn gàng (nhóm theo 3 giai đoạn).
/// - Tab 2: Lộ trình từng tuần dạng timeline + liên kết bệnh hại.
class CultivationTipsScreen extends StatefulWidget {
  final AgriLibraryController library;
  final String? initialCropId;

  const CultivationTipsScreen({
    super.key,
    required this.library,
    this.initialCropId,
  });

  @override
  State<CultivationTipsScreen> createState() => _CultivationTipsScreenState();
}

class _CultivationTipsScreenState extends State<CultivationTipsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String? _selectedCropId;
  int _selectedTopicGroup = 0; // 0: Tất cả, 1..3: 3 pha

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _selectedCropId = widget.initialCropId ??
        (widget.library.crops.isNotEmpty ? widget.library.crops.first.id : null);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.library,
      builder: (context, _) {
        final crops = widget.library.crops;
        final activeCrop = crops.isEmpty
            ? null
            : crops.firstWhere(
                (c) => c.id == _selectedCropId,
                orElse: () => crops.first,
              );

        return Scaffold(
          backgroundColor: PlantixTheme.background,
          appBar: AppBar(
            title: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Clay3DIcon('care_book_3d.png', size: 30, borderRadius: 9),
                SizedBox(width: 9),
                Flexible(
                  child: Text(
                    'Mẹo canh tác',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          body: activeCrop == null
              ? const Center(
                  child: Text(
                    'Đang tải dữ liệu...',
                    style: TextStyle(color: PlantixTheme.textMuted),
                  ),
                )
              : Column(
                  children: [
                    // 1. Tactile 3D crop selector
                    SizedBox(
                      height: 46,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        clipBehavior: Clip.none,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        children: crops.map((crop) {
                          final selected = crop.id == activeCrop.id;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Tactile3DPillChip(
                              emoji: crop.emoji,
                              label: crop.nameVi,
                              selected: selected,
                              compact: true,
                              onTap: () =>
                                  setState(() => _selectedCropId = crop.id),
                            ),
                          );
                        }).toList(),
                      ),
                    ),

                    // 2. Compact 3D segmented tab switcher (Chủ đề / Theo tuần)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                      child: AnimatedBuilder(
                        animation: _tabController,
                        builder: (context, _) {
                          final currentIdx = _tabController.index;
                          return _TipsSegmentBar(
                            selectedIndex: currentIdx,
                            onChanged: (idx) => _tabController.animateTo(idx),
                          );
                        },
                      ),
                    ),

                    // 3. Tab content
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          _buildTopicTipsTab(activeCrop),
                          _buildWeeklyStageTab(context, activeCrop),
                        ],
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }

  /// Tab 1: 9 chủ đề mẹo canh tác nhóm theo 3 pha (accordion gọn nhẹ)
  Widget _buildTopicTipsTab(AgriCrop crop) {
    final t = crop.topicTips;
    final groups = [
      (
        'Chuẩn bị & Gieo trồng',
        [
          ('Chọn giống cây', Icons.verified_outlined, t.seedSelection),
          ('Chọn địa điểm trồng', Icons.place_outlined, t.siteSelection),
          ('Gieo trồng & ngâm ủ', Icons.grass_rounded, t.sowingGuide),
        ],
      ),
      (
        'Chăm sóc & Thủy lợi',
        [
          ('Theo dõi cây trồng', Icons.visibility_outlined, t.monitoring),
          ('Tưới tiêu & thủy lợi', Icons.water_drop_outlined, t.irrigation),
          ('Làm cỏ', Icons.cleaning_services_outlined, t.weeding),
          (
            'Làm giàn & tỉa cành',
            Icons.content_cut_rounded,
            t.trainingAndPruning,
          ),
        ],
      ),
      (
        'Thu hoạch & Bảo quản',
        [
          ('Thu hoạch', Icons.shopping_basket_outlined, t.harvesting),
          ('Sau thu hoạch', Icons.inventory_2_outlined, t.postHarvest),
        ],
      ),
    ];

    const filterLabels = [
      'Tất cả (9)',
      'Chuẩn bị',
      'Chăm sóc',
      'Thu hoạch',
    ];
    final visibleGroups = _selectedTopicGroup == 0
        ? groups
        : [groups[_selectedTopicGroup - 1]];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
      children: [
        SizedBox(
          height: 42,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            padding: const EdgeInsets.symmetric(vertical: 2),
            itemCount: filterLabels.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, idx) {
              return Tactile3DPillChip(
                label: filterLabels[idx],
                selected: _selectedTopicGroup == idx,
                compact: true,
                onTap: () => setState(() => _selectedTopicGroup = idx),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        for (var groupIdx = 0; groupIdx < visibleGroups.length; groupIdx++) ...[
          if (groupIdx > 0) const SizedBox(height: 12),
          StaggeredFadeSlide(
            index: groupIdx,
            child: Clay3DCard(
              borderRadius: 22,
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Material(
                color: Colors.transparent,
                child: Theme(
                  data: Theme.of(context).copyWith(
                    dividerColor: Colors.transparent,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                        child: Text(
                          visibleGroups[groupIdx].$1,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            color: PlantixTheme.primaryDark,
                          ),
                        ),
                      ),
                      for (var i = 0;
                          i < visibleGroups[groupIdx].$2.length;
                          i++) ...[
                        if (i > 0)
                          const Divider(
                            height: 1,
                            indent: 52,
                            endIndent: 16,
                            color: PlantixTheme.border,
                          ),
                        ExpansionTile(
                          key: ValueKey('${crop.id}_${groupIdx}_$i'),
                          initiallyExpanded: groupIdx == 0 && i == 0,
                          tilePadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 1,
                          ),
                          childrenPadding:
                              const EdgeInsets.fromLTRB(50, 0, 16, 12),
                          leading: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: PlantixTheme.emeraldTint,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              visibleGroups[groupIdx].$2[i].$2,
                              color: PlantixTheme.emerald,
                              size: 17,
                            ),
                          ),
                          iconColor: PlantixTheme.primary,
                          collapsedIconColor: PlantixTheme.textMuted,
                          title: Text(
                            visibleGroups[groupIdx].$2[i].$1,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: PlantixTheme.textPrimary,
                            ),
                          ),
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                visibleGroups[groupIdx].$2[i].$3.isNotEmpty
                                    ? visibleGroups[groupIdx].$2[i].$3
                                    : 'Đang cập nhật cho ${crop.nameVi}.',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  color: PlantixTheme.textSecondary,
                                  height: 1.48,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// Tab 2: Lộ trình từng tuần dạng timeline + Clay3DCard & liên kết sâu bệnh
  Widget _buildWeeklyStageTab(BuildContext context, AgriCrop crop) {
    final timeline = crop.weeklyTimeline;
    if (timeline.isEmpty) {
      return const Center(
        child: Text(
          'Chưa có lộ trình theo tuần.',
          style: TextStyle(color: PlantixTheme.textMuted),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
      itemCount: timeline.length,
      itemBuilder: (_, idx) {
        final step = timeline[idx];
        final isLast = idx == timeline.length - 1;
        final relatedDiseases = step.diseaseIds
            .map((id) => widget.library.findDiseaseById(id))
            .whereType<AgriDisease>()
            .toList();

        return StaggeredFadeSlide(
          index: idx,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Timeline rail
                SizedBox(
                  width: 28,
                  child: Column(
                    children: [
                      const SizedBox(height: 12),
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: idx == 0
                              ? PlantixTheme.amberTint
                              : PlantixTheme.emeraldTint,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: idx == 0
                                ? PlantixTheme.amber
                                : PlantixTheme.emerald,
                            width: 1.6,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: (idx == 0
                                      ? PlantixTheme.amber
                                      : PlantixTheme.emerald)
                                  .withValues(alpha: 0.16),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '$idx',
                          style: PlantixTheme.tabularValueStyle(
                            fontSize: 11,
                            color: idx == 0
                                ? PlantixTheme.amberText
                                : PlantixTheme.emerald,
                          ),
                        ),
                      ),
                      if (!isLast)
                        Expanded(
                          child: Container(
                            width: 2,
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            color: PlantixTheme.emeraldBorder,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                // Clay3DCard content
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
                    child: Clay3DCard(
                      borderRadius: 20,
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: PlantixTheme.emeraldTint,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              step.weekLabel.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                                color: PlantixTheme.emerald,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            step.stageTitle,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.15,
                              color: PlantixTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            step.advice,
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: PlantixTheme.textSecondary,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 9,
                            ),
                            decoration: PlantixTheme.sageCardDecoration(
                              radius: 14,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 1),
                                  child: Icon(
                                    Icons.science_outlined,
                                    size: 16,
                                    color: PlantixTheme.primary,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Dinh dưỡng',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: PlantixTheme.primaryDark,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        step.fertilizing,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: PlantixTheme.textSecondary,
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (relatedDiseases.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: relatedDiseases.map((dis) {
                                return Tactile3DPillChip(
                                  leading: Icon(
                                    dis.icon,
                                    size: 14,
                                    color: dis.accentColor,
                                  ),
                                  label: dis.nameVi,
                                  compact: true,
                                  onTap: () {
                                    showDiseaseDetailSheet(
                                      context,
                                      disease: dis,
                                      library: widget.library,
                                    );
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TipsSegmentBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const _TipsSegmentBar({
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      padding: const EdgeInsets.all(3.5),
      decoration: BoxDecoration(
        color: PlantixTheme.surfaceSubtle,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: PlantixTheme.border, width: 1),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final slotWidth = constraints.maxWidth / 2;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 220),
                curve: PlantixTheme.smoothCurve,
                left: selectedIndex * slotWidth,
                top: 0,
                bottom: 0,
                width: slotWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: PlantixTheme.primaryLip,
                    borderRadius: BorderRadius.circular(11.5),
                    boxShadow: [
                      BoxShadow(
                        color: PlantixTheme.primary.withValues(alpha: 0.16),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF267247), PlantixTheme.primary],
                        ),
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  _slot('Chủ đề (9)', 0),
                  _slot('Theo tuần', 1),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _slot(String label, int index) {
    final active = selectedIndex == index;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (active) return;
          HapticFeedback.selectionClick();
          onChanged(index);
        },
        child: Center(
          child: AnimatedDefaultTextStyle(
            duration: PlantixTheme.fastSpringDuration,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: active ? Colors.white : PlantixTheme.textSecondary,
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }
}
