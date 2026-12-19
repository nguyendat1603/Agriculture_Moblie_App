import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../details/crop_detail_screen.dart';

/// Màn hình Mẹo canh tác chuẩn Plantix:
/// - Chọn loại cây canh tác tương ứng trong 25 loại cây.
/// - Tab 1: Mẹo theo chủ đề (9 mục chia theo 3 giai đoạn canh tác).
/// - Tab 2: Chọn theo giai đoạn (Lộ trình chi tiết từng tuần -> Thu hoạch).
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
            title: const Text('Mẹo canh tác'),
            bottom: TabBar(
              controller: _tabController,
              labelColor: PlantixTheme.primary,
              unselectedLabelColor: PlantixTheme.textSecondary,
              indicatorColor: PlantixTheme.primary,
              indicatorWeight: 3,
              dividerColor: PlantixTheme.border,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
              tabs: const [
                Tab(text: 'Mẹo theo chủ đề'),
                Tab(text: 'Chọn theo giai đoạn'),
              ],
            ),
          ),
          body: activeCrop == null
              ? const Center(child: Text('Đang tải dữ liệu cây trồng...'))
              : Column(
                  children: [
                    // Thanh chọn cây canh tác tương ứng
                    Container(
                      color: PlantixTheme.surface,
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                      child: SizedBox(
                        height: 40,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: crops.map((crop) {
                            final selected = crop.id == activeCrop.id;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                avatar: Text(
                                  crop.emoji,
                                  style: const TextStyle(fontSize: 14),
                                ),
                                label: Text(crop.nameVi),
                                selected: selected,
                                showCheckmark: false,
                                selectedColor: PlantixTheme.primary,
                                backgroundColor: PlantixTheme.surfaceSubtle,
                                side: selected
                                    ? BorderSide.none
                                    : const BorderSide(
                                        color: PlantixTheme.inputBorder,
                                      ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                labelStyle: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: selected
                                      ? Colors.white
                                      : PlantixTheme.textSecondary,
                                ),
                                onSelected: (_) {
                                  setState(() => _selectedCropId = crop.id);
                                },
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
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

  /// Tab 1: 9 chủ đề mẹo canh tác nhóm theo 3 pha (có bộ lọc nhanh dạng pill)
  Widget _buildTopicTipsTab(AgriCrop crop) {
    final t = crop.topicTips;
    final groups = [
      (
        'Chuẩn bị & Gieo trồng',
        [
          ('Chọn giống cây', Icons.verified_outlined, t.seedSelection),
          ('Chọn địa điểm trồng cây', Icons.place_outlined, t.siteSelection),
          (
            'Gieo trồng (Ngâm ủ, độ sâu & theo mùa)',
            Icons.grass_rounded,
            t.sowingGuide,
          ),
        ],
      ),
      (
        'Chăm sóc & Thủy lợi',
        [
          ('Theo dõi tình trạng cây', Icons.visibility_outlined, t.monitoring),
          ('Thủy lợi (Tưới tiêu)', Icons.water_drop_outlined, t.irrigation),
          ('Làm cỏ', Icons.cleaning_services_outlined, t.weeding),
          (
            'Uốn cây / Làm giàn & tỉa cành',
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

    final filterLabels = [
      'Tất cả (9)',
      'Chuẩn bị & Gieo trồng',
      'Chăm sóc & Thủy lợi',
      'Thu hoạch & Bảo quản',
    ];
    final visibleGroups = _selectedTopicGroup == 0
        ? groups
        : [groups[_selectedTopicGroup - 1]];

    return ListView(
      padding: const EdgeInsets.only(bottom: 36),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: filterLabels.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final active = _selectedTopicGroup == idx;
                return ChoiceChip(
                  label: Text(filterLabels[idx]),
                  selected: active,
                  showCheckmark: false,
                  selectedColor: PlantixTheme.emerald,
                  backgroundColor: PlantixTheme.surface,
                  side: active
                      ? BorderSide.none
                      : const BorderSide(color: PlantixTheme.inputBorder),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : PlantixTheme.textSecondary,
                  ),
                  onSelected: (_) => setState(() => _selectedTopicGroup = idx),
                );
              },
            ),
          ),
        ),
        for (var groupIdx = 0; groupIdx < visibleGroups.length; groupIdx++) ...[
          if (groupIdx > 0) const SizedBox(height: 8),
          Container(
            width: double.infinity,
            color: PlantixTheme.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
                  child: Text(
                    visibleGroups[groupIdx].$1,
                    style: const TextStyle(
                      fontSize: 15.5,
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
                    ),
                  ExpansionTile(
                    key: ValueKey('${crop.id}_${groupIdx}_$i'),
                    initiallyExpanded: groupIdx == 0 && i == 0,
                    shape: const Border(),
                    collapsedShape: const Border(),
                    tilePadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 2,
                    ),
                    childrenPadding: const EdgeInsets.fromLTRB(52, 0, 16, 14),
                    leading: Icon(
                      visibleGroups[groupIdx].$2[i].$2,
                      color: PlantixTheme.emerald,
                      size: 20,
                    ),
                    iconColor: PlantixTheme.primary,
                    collapsedIconColor: PlantixTheme.textMuted,
                    title: Text(
                      visibleGroups[groupIdx].$2[i].$1,
                      style: const TextStyle(
                        fontSize: 14.5,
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
                              : 'Đang cập nhật hướng dẫn chi tiết cho ${crop.nameVi}.',
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: PlantixTheme.textSecondary,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// Tab 2: Chọn theo giai đoạn (Lộ trình từng tuần dạng timeline rail tối giản)
  Widget _buildWeeklyStageTab(BuildContext context, AgriCrop crop) {
    final timeline = crop.weeklyTimeline;
    if (timeline.isEmpty) {
      return const Center(
        child: Text('Chưa có lộ trình theo tuần cho cây này.'),
      );
    }

    return Container(
      color: PlantixTheme.surface,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 36),
        itemCount: timeline.length,
        itemBuilder: (_, idx) {
          final step = timeline[idx];
          final isLast = idx == timeline.length - 1;
          final relatedDiseases = step.diseaseIds
              .map((id) => widget.library.findDiseaseById(id))
              .whereType<AgriDisease>()
              .toList();

          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Đường kẻ timeline dọc tối giản
                SizedBox(
                  width: 28,
                  child: Column(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: idx == 0
                              ? PlantixTheme.amberTint
                              : PlantixTheme.emeraldTint,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: idx == 0
                                ? PlantixTheme.amber
                                : PlantixTheme.emerald,
                            width: 1.5,
                          ),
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
                            color: PlantixTheme.emeraldBorder,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                // Nội dung giai đoạn phẳng, phân tách bằng đường kẻ mảnh
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: isLast ? 0 : 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          step.weekLabel.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                            color: PlantixTheme.emerald,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          step.stageTitle,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: PlantixTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          step.advice,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: PlantixTheme.textSecondary,
                            height: 1.48,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: PlantixTheme.sageCardDecoration(
                            radius: 12,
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Bón phân & Dinh dưỡng',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: PlantixTheme.primaryDark,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      step.fertilizing,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: PlantixTheme.textSecondary,
                                        height: 1.42,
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
                              return ActionChip(
                                avatar: Icon(
                                  dis.icon,
                                  size: 14,
                                  color: dis.accentColor,
                                ),
                                label: Text(
                                  dis.nameVi,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: PlantixTheme.textPrimary,
                                  ),
                                ),
                                backgroundColor: dis.tintColor,
                                side: BorderSide(
                                  color:
                                      dis.accentColor.withValues(alpha: 0.25),
                                  width: 1,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                onPressed: () {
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
                        if (!isLast) ...[
                          const SizedBox(height: 16),
                          const Divider(height: 1),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
