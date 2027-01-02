import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../../widgets/expandable_text.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';
import '../details/crop_detail_screen.dart';

/// Màn hình Mẹo canh tác (Soft 3D Clay):
/// - Chọn loại cây canh tác trong 25 loại cây qua Tactile3DPillChip.
/// - Tab 1 (Chủ đề): Bộ thẻ trực quan gồm ảnh cây trồng + thao tác thực tế,
///   bộ lọc chủ đề, xem chi tiết phóng to ảnh (InteractiveViewer) + các bước thực hiện,
///   kèm sổ tay 9 chủ đề theo từng loại cây.
/// - Tab 2 (Theo tuần): Lộ trình từng tuần dạng timeline + ảnh mẹo minh họa & liên kết sâu bệnh.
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
  String _selectedTipTopic = 'Tất cả';
  bool _onlyMatchingSelectedCrop = false;
  int _selectedHandbookGroup = 0; // 0: Tất cả, 1..3: 3 pha
  int? _selectedWeekIndex;
  String? _weekSyncedCropId;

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

  int _defaultWeekIndexForCrop(AgriCrop crop) {
    final timeline = crop.weeklyTimeline;
    if (timeline.isEmpty) return 0;
    UserTrackedCrop? tracked;
    for (final item in widget.library.trackedCrops) {
      if (item.cropId == crop.id) {
        tracked = item;
        break;
      }
    }
    if (tracked != null && crop.cycleDaysMax > 0) {
      final frac = (tracked.ageDays / crop.cycleDaysMax).clamp(0.0, 1.0);
      return (frac * (timeline.length - 1)).round().clamp(0, timeline.length - 1);
    }
    return timeline.length > 1 ? 1 : 0;
  }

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

  void _selectCrop(AgriCrop crop) {
    setState(() {
      _selectedCropId = crop.id;
      _weekSyncedCropId = null;
      _selectedWeekIndex = null;
    });
  }

  List<String> _buildTopics(List<AgriTip> tips) {
    const preferredOrder = [
      'Tưới nước',
      'Dinh dưỡng',
      'Chăm sóc',
      'Tạo hình & Giàn',
      'Phòng bệnh',
      'Đất & Giá thể',
      'Thu hoạch',
      'Canh tác',
    ];
    final available = tips.map((t) => t.topic).toSet();
    final ordered = <String>['Tất cả'];
    for (final topic in preferredOrder) {
      if (available.contains(topic)) {
        ordered.add(topic);
      }
    }
    for (final topic in available) {
      if (!ordered.contains(topic)) {
        ordered.add(topic);
      }
    }
    return ordered;
  }

  bool _tipMatchesCrop(AgriTip tip, AgriCrop? crop) {
    if (crop == null) return false;
    return tip.appliesToCrop(crop);
  }

  List<AgriTip> _orderedFilteredTips(List<AgriTip> tips, AgriCrop? activeCrop) {
    final topicFiltered = _selectedTipTopic == 'Tất cả'
        ? List<AgriTip>.from(tips)
        : tips.where((t) => t.topic == _selectedTipTopic).toList();
    if (activeCrop == null) return topicFiltered;

    final filtered = _onlyMatchingSelectedCrop
        ? topicFiltered.where((t) => t.appliesToCrop(activeCrop)).toList()
        : topicFiltered;

    final primaryMatch = <AgriTip>[];
    final multiCropSpecificMatch = <AgriTip>[];
    final universalMatch = <AgriTip>[];
    final others = <AgriTip>[];
    for (final tip in filtered) {
      if (tip.cropId != null && tip.cropId == activeCrop.id) {
        primaryMatch.add(tip);
      } else if (tip.appliesToCrop(activeCrop)) {
        if (tip.applicableCropIds.isNotEmpty &&
            tip.applicableCropIds.length < 24) {
          multiCropSpecificMatch.add(tip);
        } else {
          universalMatch.add(tip);
        }
      } else {
        others.add(tip);
      }
    }
    return [
      ...primaryMatch,
      ...multiCropSpecificMatch,
      ...universalMatch,
      ...others,
    ];
  }

  AgriTip? _findTipById(List<AgriTip> tips, String id) {
    for (final tip in tips) {
      if (tip.id == id) return tip;
    }
    return null;
  }

  List<AgriTip> _matchingTipsForWeeklyStep(
    CropWeeklyStageGuide step,
    AgriCrop crop,
    List<AgriTip> allTips,
    int weekIndex,
  ) {
    if (allTips.isEmpty) return const [];
    final applicableTips =
        allTips.where((t) => t.appliesToCrop(crop)).toList();
    final pool = applicableTips.isNotEmpty ? applicableTips : allTips;
    final text =
        '${step.weekLabel} ${step.stageTitle} ${step.advice} ${step.fertilizing}'
            .toLowerCase();
    final ids = <String>[];

    void addIfApplicable(String id) {
      if (!ids.contains(id) && pool.any((t) => t.id == id)) {
        ids.add(id);
      }
    }

    if (weekIndex == 0 ||
        text.contains('chuẩn bị') ||
        text.contains('làm đất') ||
        text.contains('phơi ải') ||
        text.contains('vôi') ||
        text.contains('bón lót')) {
      addIfApplicable('tip_soil_lime_solarize');
      addIfApplicable('tip_organic_compost_base');
      addIfApplicable('tip_raised_bed_drainage');
      addIfApplicable('tip_trichoderma');
      addIfApplicable('tip_crop_rotation');
    }
    if (text.contains('gieo') ||
        text.contains('ngâm') ||
        text.contains('ủ hạt') ||
        text.contains('nảy mầm') ||
        text.contains('cây con')) {
      addIfApplicable('tip_seed_soaking');
      addIfApplicable('tip_shade_net_summer');
    }
    if (text.contains('giàn') ||
        text.contains('leo') ||
        text.contains('cọc') ||
        text.contains('lưới leo')) {
      addIfApplicable('tip_trellis_setup');
    }
    if (text.contains('chồi nách') || text.contains('tỉa nhánh')) {
      addIfApplicable('tip_side_shoot_pruning');
    }
    if (text.contains('bấm ngọn') ||
        text.contains('cành cấp') ||
        text.contains('tạo tán')) {
      addIfApplicable('tip_pinching_branching');
    }
    if (text.contains('tỉa') || text.contains('lá già') || text.contains('cắt lá')) {
      addIfApplicable('tip_prune_lower');
      addIfApplicable('tip_side_shoot_pruning');
    }
    if (text.contains('vun gốc') ||
        text.contains('xới') ||
        text.contains('củ') ||
        text.contains('rễ nổi')) {
      addIfApplicable('tip_hilling_root_zone');
    }
    if (text.contains('thụ phấn') ||
        text.contains('ra hoa') ||
        text.contains('đậu quả') ||
        text.contains('đậu trái')) {
      addIfApplicable('tip_hand_pollination');
      addIfApplicable('tip_foliar_calcium_boron');
    }
    if (text.contains('phủ rơm') ||
        text.contains('màng phủ') ||
        (crop.id == 'strawberry' && weekIndex >= 1)) {
      addIfApplicable('tip_mulching');
    }
    if (text.contains('bao trái') ||
        text.contains('ruồi vàng') ||
        (crop.id == 'bitter_melon' && weekIndex >= 2)) {
      addIfApplicable('tip_bagging_fruit');
    }
    if (text.contains('canxi') ||
        text.contains('thối đáy') ||
        text.contains('nuôi quả') ||
        text.contains('nứt trái')) {
      addIfApplicable('tip_foliar_calcium_boron');
      addIfApplicable('tip_calcium_consistency');
    }
    if (text.contains('thu hoạch') ||
        text.contains('ngưng bón') ||
        text.contains('hái')) {
      addIfApplicable('tip_staggered_harvest');
      addIfApplicable('tip_harvest_morning');
    }
    if (text.contains('bọ trĩ') ||
        text.contains('bọ phấn') ||
        text.contains('rệp') ||
        text.contains('bẫy')) {
      addIfApplicable('tip_sticky_trap');
    }
    if (text.contains('phun') ||
        text.contains('nấm') ||
        text.contains('phòng bệnh')) {
      addIfApplicable('tip_spray_window');
    }
    if (text.contains('che nắng') ||
        text.contains('nắng') ||
        text.contains('ec ')) {
      addIfApplicable('tip_shade_net_summer');
      addIfApplicable('tip_ec_sunny');
    }
    if (text.contains('ph ')) {
      addIfApplicable('tip_ph_window');
    }
    if (text.contains('tưới') || text.contains('thoát nước')) {
      addIfApplicable('tip_water_morning');
      addIfApplicable('tip_raised_bed_drainage');
    }

    // Bổ sung thao tác phù hợp theo giai đoạn để mỗi tuần luôn có 2–3 thao tác minh họa
    final stageFallbacks = weekIndex == 0
        ? const [
            'tip_soil_lime_solarize',
            'tip_organic_compost_base',
            'tip_seed_soaking',
            'tip_trichoderma',
            'tip_raised_bed_drainage',
          ]
        : weekIndex == 1
            ? const [
                'tip_water_morning',
                'tip_trellis_setup',
                'tip_hilling_root_zone',
                'tip_shade_net_summer',
                'tip_mulching',
                'tip_ph_window',
              ]
            : weekIndex == 2
                ? const [
                    'tip_side_shoot_pruning',
                    'tip_pinching_branching',
                    'tip_hand_pollination',
                    'tip_foliar_calcium_boron',
                    'tip_sticky_trap',
                    'tip_spray_window',
                  ]
                : const [
                    'tip_calcium_consistency',
                    'tip_bagging_fruit',
                    'tip_staggered_harvest',
                    'tip_harvest_morning',
                    'tip_ec_sunny',
                    'tip_spray_window',
                  ];
    for (final fallbackId in stageFallbacks) {
      if (ids.length >= 2) break;
      addIfApplicable(fallbackId);
    }
    if (ids.length < 2) {
      for (final tip in pool) {
        if (ids.length >= 2) break;
        addIfApplicable(tip.id);
      }
    }

    return ids
        .take(3)
        .map((id) => _findTipById(allTips, id))
        .whereType<AgriTip>()
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.library,
      builder: (context, _) {
        final crops = widget.library.crops;
        final tips = widget.library.tips;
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
                Clay3DIcon(
                  'care_book_3d.png',
                  size: 30,
                  borderRadius: PlantixTheme.radiusControl,
                ),
                SizedBox(width: 9),
                Flexible(
                  child: PressToExpandText(
                    'Mẹo canh tác',
                    maxLines: 1,
                    expandOnTap: true,
                    sheetTitle: 'Mẹo canh tác',
                  ),
                ),
              ],
            ),
          ),
          body: activeCrop == null && tips.isEmpty
              ? const Center(
                  child: Text(
                    'Đang tải dữ liệu...',
                    style: TextStyle(color: PlantixTheme.textMuted),
                  ),
                )
              : Column(
                  children: [
                    // 1. Tactile 3D crop selector
                    if (crops.isNotEmpty && activeCrop != null)
                      SizedBox(
                        height: 46,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          clipBehavior: Clip.none,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          itemCount: crops.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (_, idx) {
                            final crop = crops[idx];
                            final selected = crop.id == activeCrop.id;
                            return Tactile3DPillChip(
                              emoji: crop.emoji,
                              label: crop.nameVi,
                              selected: selected,
                              compact: true,
                              onTap: () => setState(() {
                                _selectedCropId = crop.id;
                                _weekSyncedCropId = null;
                                _selectedWeekIndex = null;
                              }),
                            );
                          },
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
                            topicCount: tips.length,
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
                          _buildTopicTipsTab(context, activeCrop, tips),
                          activeCrop == null
                              ? const Center(
                                  child: Text(
                                    'Chưa có lộ trình theo tuần.',
                                    style: TextStyle(
                                      color: PlantixTheme.textMuted,
                                    ),
                                  ),
                                )
                              : _buildWeeklyStageTab(context, activeCrop, tips),
                        ],
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }

  /// Tab 1: Thẻ mẹo canh tác trực quan (Ảnh cây trồng + thao tác thực tế)
  /// áp dụng đa loài & đa họ cây, kèm Sổ tay 9 chủ đề riêng cho loại cây đang chọn.
  Widget _buildTopicTipsTab(
    BuildContext context,
    AgriCrop? crop,
    List<AgriTip> allTips,
  ) {
    final topics = _buildTopics(allTips);
    if (!topics.contains(_selectedTipTopic)) {
      _selectedTipTopic = 'Tất cả';
    }
    final matchingCount = crop == null
        ? allTips.length
        : allTips.where((t) => t.appliesToCrop(crop)).length;
    final visibleTips = _orderedFilteredTips(allTips, crop);
    final tipsSlotCount = visibleTips.isEmpty ? 1 : visibleTips.length;
    final totalItemCount = 1 + tipsSlotCount + (crop != null ? 1 : 0);

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
      itemCount: totalItemCount,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Crop match summary & toggle ("Phù hợp cây này" vs "Tất cả (24)")
              if (crop != null && allTips.isNotEmpty) ...[
                Clay3DCard(
                  borderRadius: PlantixTheme.radiusCard,
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: PlantixTheme.emeraldTint,
                              borderRadius: BorderRadius.circular(
                                PlantixTheme.radiusControl,
                              ),
                              border: Border.all(
                                color: PlantixTheme.emeraldBorder,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              crop.emoji,
                              style: const TextStyle(fontSize: 15),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                PressToExpandText(
                                  '$matchingCount thao tác áp dụng cho ${crop.nameVi}',
                                  maxLines: 1,
                                  expandOnTap: true,
                                  sheetTitle: 'Thao tác phù hợp cây trồng',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.15,
                                    color: PlantixTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                const PressToExpandText(
                                  'Mỗi kỹ thuật minh họa dùng chung cho nhiều loài & họ cây',
                                  maxLines: 1,
                                  expandOnTap: true,
                                  sheetTitle: 'Phạm vi áp dụng kỹ thuật',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: PlantixTheme.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Tactile3DPillChip(
                            label: 'Phù hợp cây này ($matchingCount)',
                            selected: _onlyMatchingSelectedCrop,
                            compact: true,
                            onTap: () => setState(() {
                              _onlyMatchingSelectedCrop = true;
                            }),
                          ),
                          Tactile3DPillChip(
                            label: 'Tất cả (${allTips.length})',
                            selected: !_onlyMatchingSelectedCrop,
                            compact: true,
                            onTap: () => setState(() {
                              _onlyMatchingSelectedCrop = false;
                            }),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],

              // Topic filter strip
              if (topics.length > 1)
                SizedBox(
                  height: 42,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    itemCount: topics.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) {
                      final topic = topics[idx];
                      final label =
                          topic == 'Tất cả' ? 'Tất cả chủ đề' : topic;
                      return Tactile3DPillChip(
                        label: label,
                        selected: _selectedTipTopic == topic,
                        compact: true,
                        onTap: () => setState(() => _selectedTipTopic = topic),
                      );
                    },
                  ),
                ),

              const SizedBox(height: 12),
            ],
          );
        }

        if (visibleTips.isEmpty) {
          if (index == 1) {
            return Clay3DCard(
              borderRadius: PlantixTheme.radiusCard,
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text(
                    crop != null && _onlyMatchingSelectedCrop
                        ? 'Chưa có thao tác thuộc mục "$_selectedTipTopic" riêng cho ${crop.nameVi}.'
                        : 'Chưa có mẹo canh tác cho chủ đề này.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: PlantixTheme.textMuted),
                  ),
                  if (_onlyMatchingSelectedCrop) ...[
                    const SizedBox(height: 10),
                    Tactile3DPillChip(
                      label: 'Xem tất cả (${allTips.length})',
                      compact: true,
                      onTap: () => setState(() {
                        _onlyMatchingSelectedCrop = false;
                      }),
                    ),
                  ],
                ],
              ),
            );
          }
          return Padding(
            padding: const EdgeInsets.only(top: 22),
            child: _buildCropHandbookSection(context, crop!, allTips),
          );
        }

        final tipIndex = index - 1;
        if (tipIndex < visibleTips.length) {
          final tip = visibleTips[tipIndex];
          return Padding(
            padding: EdgeInsets.only(top: tipIndex == 0 ? 0 : 14),
            child: _CultivationTipVisualCard(
              tip: tip,
              highlightedCropName:
                  _tipMatchesCrop(tip, crop) ? crop?.nameVi : null,
              onTap: () => showCultivationTipDetailSheet(
                context,
                tip: tip,
                library: widget.library,
                activeCrop: crop,
                onSelectCrop: _selectCrop,
              ),
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.only(top: 22),
          child: _buildCropHandbookSection(context, crop!, allTips),
        );
      },
    );
  }

  AgriTip? _firstApplicableTip(
    List<AgriTip> allTips,
    AgriCrop crop,
    List<String> preferredIds,
  ) {
    for (final id in preferredIds) {
      final tip = _findTipById(allTips, id);
      if (tip != null && tip.appliesToCrop(crop)) return tip;
    }
    for (final tip in allTips) {
      if (tip.appliesToCrop(crop)) return tip;
    }
    return allTips.isNotEmpty ? allTips.first : null;
  }

  Widget _buildCropHandbookSection(
    BuildContext context,
    AgriCrop crop,
    List<AgriTip> allTips,
  ) {
    final t = crop.topicTips;
    final groups = [
      (
        'Chuẩn bị & Gieo trồng',
        _firstApplicableTip(allTips, crop, const [
          'tip_seed_soaking',
          'tip_soil_lime_solarize',
          'tip_organic_compost_base',
          'tip_trichoderma',
        ]),
        [
          ('Chọn giống cây', Icons.verified_outlined, t.seedSelection),
          ('Chọn địa điểm trồng', Icons.place_outlined, t.siteSelection),
          ('Gieo trồng & ngâm ủ', Icons.grass_rounded, t.sowingGuide),
        ],
      ),
      (
        'Chăm sóc & Thủy lợi',
        _firstApplicableTip(allTips, crop, const [
          'tip_trellis_setup',
          'tip_mulching',
          'tip_hilling_root_zone',
          'tip_shade_net_summer',
          'tip_water_morning',
        ]),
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
        _firstApplicableTip(allTips, crop, const [
          'tip_staggered_harvest',
          'tip_harvest_morning',
          'tip_bagging_fruit',
        ]),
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
    final visibleGroups = _selectedHandbookGroup == 0
        ? groups
        : [groups[_selectedHandbookGroup - 1]];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: PlantixTheme.emeraldTint,
                borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
                border: Border.all(color: PlantixTheme.emeraldBorder),
              ),
              alignment: Alignment.center,
              child: Text(crop.emoji, style: const TextStyle(fontSize: 16)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PressToExpandText(
                    'Sổ tay chi tiết cho ${crop.nameVi}',
                    maxLines: 1,
                    expandOnTap: true,
                    sheetTitle: 'Sổ tay canh tác',
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: PlantixTheme.textPrimary,
                    ),
                  ),
                  const Text(
                    '9 mục kỹ thuật từ chọn giống đến sau thu hoạch',
                    style: TextStyle(
                      fontSize: 12,
                      color: PlantixTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            padding: const EdgeInsets.symmetric(vertical: 2),
            itemCount: filterLabels.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, idx) {
              return Tactile3DPillChip(
                label: filterLabels[idx],
                selected: _selectedHandbookGroup == idx,
                compact: true,
                onTap: () => setState(() => _selectedHandbookGroup = idx),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        for (var groupIdx = 0; groupIdx < visibleGroups.length; groupIdx++) ...[
          if (groupIdx > 0) const SizedBox(height: 12),
          Clay3DCard(
            borderRadius: PlantixTheme.radiusCard,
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
                      padding: const EdgeInsets.fromLTRB(16, 10, 14, 6),
                      child: Row(
                        children: [
                          if (visibleGroups[groupIdx].$2 != null) ...[
                            GestureDetector(
                              onTap: () => showCultivationTipDetailSheet(
                                context,
                                tip: visibleGroups[groupIdx].$2!,
                                library: widget.library,
                                activeCrop: crop,
                                onSelectCrop: _selectCrop,
                              ),
                              child: _TipThumbnailImage(
                                tip: visibleGroups[groupIdx].$2!,
                                width: 44,
                                height: 32,
                                borderRadius: PlantixTheme.radiusControl,
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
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
                        ],
                      ),
                    ),
                    for (var i = 0;
                        i < visibleGroups[groupIdx].$3.length;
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
                        initiallyExpanded: false,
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
                            borderRadius: BorderRadius.circular(
                              PlantixTheme.radiusControl,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            visibleGroups[groupIdx].$3[i].$2,
                            color: PlantixTheme.emerald,
                            size: 17,
                          ),
                        ),
                        iconColor: PlantixTheme.primary,
                        collapsedIconColor: PlantixTheme.textMuted,
                        title: Text(
                          visibleGroups[groupIdx].$3[i].$1,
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
                              visibleGroups[groupIdx].$3[i].$3.isNotEmpty
                                  ? visibleGroups[groupIdx].$3[i].$3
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
        ],
      ],
    );
  }

  /// Tab 2: Lộ trình từng tuần dạng timeline + thanh ống nước thủy tinh Liquid Glass
  /// + ảnh mẹo minh họa & liên kết sâu bệnh
  Widget _buildWeeklyStageTab(
    BuildContext context,
    AgriCrop crop,
    List<AgriTip> allTips,
  ) {
    final timeline = crop.weeklyTimeline;
    if (timeline.isEmpty) {
      return const Center(
        child: Text(
          'Chưa có lộ trình theo tuần.',
          style: TextStyle(color: PlantixTheme.textMuted),
        ),
      );
    }

    final int selectedIdx = (_weekSyncedCropId == crop.id &&
            _selectedWeekIndex != null)
        ? _selectedWeekIndex!.clamp(0, timeline.length - 1)
        : _defaultWeekIndexForCrop(crop);
    final selectedStep = timeline[selectedIdx];
    final weekProgress = (selectedIdx + 1) / timeline.length;
    final milestoneLabels = [
      for (var i = 0; i < timeline.length; i++)
        _compactWeekLabel(timeline[i].weekLabel, i),
    ];

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
      itemCount: timeline.length + 1,
      itemBuilder: (_, rawIndex) {
        if (rawIndex == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: LiquidGlassSurface(
              tone: LiquidGlassTone.light,
              elevated: true,
              borderRadius: PlantixTheme.radiusCard,
              enableBlur: false,
              animate: false,
              showWaves: false,
              padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        crop.emoji,
                        style: const TextStyle(fontSize: 18),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: PressToExpandText(
                          'Tiến trình tuần · ${crop.nameVi}',
                          maxLines: 1,
                          expandOnTap: true,
                          sheetTitle: 'Tiến trình tuần',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            color: PlantixTheme.primaryDark,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      LiquidGlassSurface.badge(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3.5,
                        ),
                        child: Text(
                          'Mốc ${selectedIdx + 1}/${timeline.length}',
                          style: PlantixTheme.tabularValueStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: PlantixTheme.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  LiquidGlassProgressBar(
                    progress: weekProgress,
                    height: 20,
                    leadingLabel: selectedStep.stageTitle,
                    trailingLabel: milestoneLabels[selectedIdx],
                    labels: milestoneLabels,
                    currentStep: selectedIdx,
                    totalSteps: timeline.length,
                    onStepTap: (stepIdx) {
                      setState(() {
                        _weekSyncedCropId = crop.id;
                        _selectedWeekIndex = stepIdx;
                      });
                    },
                    semanticsLabel:
                        'Tiến trình lộ trình theo tuần ${crop.nameVi} mốc ${selectedIdx + 1} trên ${timeline.length}',
                  ),
                ],
              ),
            ),
          );
        }

        final idx = rawIndex - 1;
        final step = timeline[idx];
        final isLast = idx == timeline.length - 1;
        final isSelectedWeek = idx == selectedIdx;
        final isCompletedWeek = idx <= selectedIdx;
        final relatedDiseases = step.diseaseIds
            .map((id) => widget.library.findDiseaseById(id))
            .whereType<AgriDisease>()
            .toList();
        final matchedTips = _matchingTipsForWeeklyStep(
          step,
          crop,
          allTips,
          idx,
        );

        return Stack(
          children: [
            // Clay3DCard content (syncs weekly LiquidGlassProgressBar on tap)
            Padding(
              padding: EdgeInsets.only(left: 38, bottom: isLast ? 0 : 12),
              child: Clay3DCard(
                color: isSelectedWeek
                    ? PlantixTheme.primaryTint
                    : PlantixTheme.surface,
                borderColor: isSelectedWeek
                    ? PlantixTheme.primary
                    : PlantixTheme.border,
                borderRadius: PlantixTheme.radiusCard,
                padding: const EdgeInsets.all(14),
                onTap: () {
                  setState(() {
                    _weekSyncedCropId = crop.id;
                    _selectedWeekIndex = idx;
                  });
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LiquidGlassSurface.badge(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      child: Text(
                        step.weekLabel.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                          color: PlantixTheme.primaryDark,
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
                        radius: PlantixTheme.radiusControl,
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
                    if (matchedTips.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      const Text(
                        'Thao tác minh họa nên áp dụng',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: PlantixTheme.textMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Column(
                        children: [
                          for (var tIdx = 0;
                              tIdx < matchedTips.length;
                              tIdx++) ...[
                            if (tIdx > 0) const SizedBox(height: 6),
                            _WeeklyTipThumbnailTile(
                              tip: matchedTips[tIdx],
                              onTap: () => showCultivationTipDetailSheet(
                                context,
                                tip: matchedTips[tIdx],
                                library: widget.library,
                                activeCrop: crop,
                                onSelectCrop: _selectCrop,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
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
            // Timeline rail (single layout pass)
            Positioned(
              left: 0,
              top: 0,
              bottom: isLast ? null : 0,
              width: 28,
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: isSelectedWeek
                          ? PlantixTheme.liquidEmerald
                          : idx == 0
                              ? PlantixTheme.amberTint
                              : isCompletedWeek
                                  ? PlantixTheme.emeraldTint
                                  : PlantixTheme.surfaceSubtle,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelectedWeek
                            ? PlantixTheme.primaryDark
                            : idx == 0
                                ? PlantixTheme.amber
                                : PlantixTheme.emerald,
                        width: isSelectedWeek ? 2.0 : 1.6,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '$idx',
                      style: PlantixTheme.tabularValueStyle(
                        fontSize: 11,
                        color: isSelectedWeek
                            ? Colors.white
                            : idx == 0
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
                        color: isCompletedWeek
                            ? PlantixTheme.liquidEmerald.withValues(alpha: 0.6)
                            : PlantixTheme.emeraldBorder,
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Thẻ mẹo canh tác trực quan: ảnh banner 16:10 rõ cây trồng + thao tác thực hiện,
/// pill nổi đa loài & họ cây + caption thao tác sắc nét + số bước thực hiện.
class _CultivationTipVisualCard extends StatelessWidget {
  final AgriTip tip;
  final String? highlightedCropName;
  final VoidCallback onTap;

  const _CultivationTipVisualCard({
    required this.tip,
    this.highlightedCropName,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final stepCount = tip.actionSteps.isNotEmpty
        ? tip.actionSteps.length
        : tip.details.length;

    return Clay3DCard(
      borderRadius: PlantixTheme.radiusCard,
      padding: EdgeInsets.zero,
      showTopBevel: false,
      borderColor: highlightedCropName != null
          ? PlantixTheme.emeraldBorder
          : PlantixTheme.border,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 16:10 Hero photo banner showing BOTH crop AND hands-on farming operation
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(PlantixTheme.radiusCard - 1),
            ),
            child: AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _TipHeroAssetImage(tip: tip),
                  // Subtle top & bottom scrim for badge & caption clarity
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.0, 0.28, 0.56, 1.0],
                        colors: [
                          Color(0x520D1F15),
                          Color(0x000D1F15),
                          Color(0x180D1F15),
                          Color(0xD80D1F15),
                        ],
                      ),
                    ),
                  ),
                  // Top row: Floating multi-crop / family applicability badge + topic pill
                  Positioned(
                    top: 10,
                    left: 10,
                    right: 10,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(
                                PlantixTheme.radiusBadge,
                              ),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.8),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  tip.cropEmoji,
                                  style: const TextStyle(fontSize: 13),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: PressToExpandText(
                                    tip.applicabilitySummary,
                                    maxLines: 1,
                                    sheetTitle: 'Cây trồng áp dụng',
                                    style: const TextStyle(
                                      fontSize: 11.2,
                                      fontWeight: FontWeight.w800,
                                      color: PlantixTheme.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: tip.color.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(
                              PlantixTheme.radiusBadge,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(tip.icon, size: 12.5, color: Colors.white),
                              const SizedBox(width: 4),
                              PressToExpandText(
                                tip.topic,
                                maxLines: 1,
                                sheetTitle: 'Chủ đề canh tác',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Bottom crisp action overlay caption
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0E2619).withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(
                          PlantixTheme.radiusControl,
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            tip.icon,
                            size: 15,
                            color: PlantixTheme.liquidFoam,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: PressToExpandText(
                              'Thao tác: ${tip.displayActionLabel}',
                              maxLines: 2,
                              sheetTitle: 'Thao tác thực hiện',
                              style: const TextStyle(
                                fontSize: 12.2,
                                fontWeight: FontWeight.w700,
                                height: 1.28,
                                color: Colors.white,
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
          ),

          // Card text body
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 13, 15, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (highlightedCropName != null ||
                    tip.applicableFamilies.isNotEmpty) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 5,
                    children: [
                      if (highlightedCropName != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: PlantixTheme.emeraldTint,
                            borderRadius: BorderRadius.circular(
                              PlantixTheme.radiusBadge,
                            ),
                            border: Border.all(
                              color: PlantixTheme.emeraldBorder,
                            ),
                          ),
                          child: PressToExpandText(
                            'Phù hợp $highlightedCropName',
                            maxLines: 1,
                            sheetTitle: 'Cây trồng phù hợp',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: PlantixTheme.primary,
                            ),
                          ),
                        ),
                      for (final family in tip.applicableFamilies.take(3))
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: PlantixTheme.surfaceSubtle,
                            borderRadius: BorderRadius.circular(
                              PlantixTheme.radiusBadge,
                            ),
                            border: Border.all(color: PlantixTheme.border),
                          ),
                          child: PressToExpandText(
                            family,
                            maxLines: 1,
                            sheetTitle: 'Họ thực vật áp dụng',
                            style: const TextStyle(
                              fontSize: 10.8,
                              fontWeight: FontWeight.w700,
                              color: PlantixTheme.textSecondary,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                PressToExpandText(
                  tip.title,
                  maxLines: 2,
                  sheetTitle: 'Tiêu đề mẹo canh tác',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.25,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                PressToExpandText(
                  tip.subtitle,
                  maxLines: 2,
                  sheetTitle: 'Tóm tắt kỹ thuật',
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: PlantixTheme.textSecondary,
                    height: 1.38,
                  ),
                ),
                const SizedBox(height: 11),
                Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: tip.tint,
                            borderRadius: BorderRadius.circular(
                              PlantixTheme.radiusBadge,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.format_list_numbered_rounded,
                                size: 13.5,
                                color: tip.color,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: PressToExpandText(
                                  '$stepCount bước hướng dẫn',
                                  maxLines: 1,
                                  sheetTitle: 'Hướng dẫn thực hiện',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: tip.color,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Xem chi tiết',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: PlantixTheme.primary,
                      ),
                    ),
                    const SizedBox(width: 3),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      size: 15,
                      color: PlantixTheme.primary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TipHeroAssetImage extends StatelessWidget {
  final AgriTip tip;
  final BoxFit fit;

  const _TipHeroAssetImage({
    required this.tip,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    if (!tip.hasImageAsset) {
      return _buildFallback();
    }
    return Image.asset(
      tip.imageAsset,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, __, ___) => _buildFallback(),
    );
  }

  Widget _buildFallback() {
    return Container(
      color: tip.tint,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(tip.cropEmoji, style: const TextStyle(fontSize: 34)),
          const SizedBox(height: 6),
          Icon(tip.icon, size: 28, color: tip.color),
        ],
      ),
    );
  }
}

class _TipThumbnailImage extends StatelessWidget {
  final AgriTip tip;
  final double width;
  final double height;
  final double borderRadius;

  const _TipThumbnailImage({
    required this.tip,
    this.width = 64,
    this.height = 46,
    this.borderRadius = PlantixTheme.radiusControl,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: PlantixTheme.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular((borderRadius - 1).clamp(4, 99)),
        child: _TipHeroAssetImage(tip: tip),
      ),
    );
  }
}

class _WeeklyTipThumbnailTile extends StatelessWidget {
  final AgriTip tip;
  final VoidCallback onTap;

  const _WeeklyTipThumbnailTile({
    required this.tip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PlantixTheme.surfaceSubtle,
      borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
      child: InkWell(
        borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
            border: Border.all(color: PlantixTheme.border),
          ),
          child: Row(
            children: [
              _TipThumbnailImage(
                tip: tip,
                width: 68,
                height: 48,
                borderRadius: PlantixTheme.radiusControl,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PressToExpandText(
                      '${tip.cropEmoji} ${tip.title}',
                      maxLines: 1,
                      sheetTitle: 'Mẹo canh tác theo tuần',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    PressToExpandText(
                      tip.displayActionLabel,
                      maxLines: 2,
                      sheetTitle: 'Thao tác thực hiện',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: PlantixTheme.textSecondary,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: PlantixTheme.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mở hộp thoại chi tiết mẹo canh tác với ảnh lớn (hỗ trợ phóng to InteractiveViewer),
/// callout "Cây trồng áp dụng" + "Thao tác thực hiện", danh sách nhiều loài & họ cây,
/// và các bước đánh số rõ ràng.
Future<void> showCultivationTipDetailSheet(
  BuildContext context, {
  required AgriTip tip,
  required AgriLibraryController library,
  AgriCrop? activeCrop,
  ValueChanged<AgriCrop>? onSelectCrop,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) => _TipDetailBottomSheet(
      tip: tip,
      library: library,
      activeCrop: activeCrop,
      onSelectCrop: onSelectCrop,
    ),
  );
}

class _TipDetailBottomSheet extends StatelessWidget {
  final AgriTip tip;
  final AgriLibraryController library;
  final AgriCrop? activeCrop;
  final ValueChanged<AgriCrop>? onSelectCrop;

  const _TipDetailBottomSheet({
    required this.tip,
    required this.library,
    this.activeCrop,
    this.onSelectCrop,
  });

  void _openFullscreenZoom(BuildContext context) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.90),
      builder: (dialogCtx) => _ZoomableTipImageDialog(tip: tip),
    );
  }

  @override
  Widget build(BuildContext context) {
    final matchedCrop =
        tip.cropId != null ? library.findCropById(tip.cropId!) : null;
    final rawApplicableCrops =
        library.crops.where((c) => tip.appliesToCrop(c)).toList();
    final applicableCrops = <AgriCrop>[
      if (activeCrop != null && tip.appliesToCrop(activeCrop!)) activeCrop!,
      ...rawApplicableCrops.where((c) => c.id != activeCrop?.id),
    ];
    final primaryCrop = (activeCrop != null && tip.appliesToCrop(activeCrop!))
        ? activeCrop
        : (matchedCrop ??
            (applicableCrops.isNotEmpty ? applicableCrops.first : null));
    final steps = tip.actionSteps.isNotEmpty ? tip.actionSteps : tip.details;

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.55,
      maxChildSize: 0.96,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: PlantixTheme.surface,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(PlantixTheme.radiusSheet),
            ),
          ),
          child: Column(
            children: [
              // Drag handle + header row
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 10, 6),
                child: Column(
                  children: [
                    Container(
                      width: 40,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: PlantixTheme.inputBorder,
                        borderRadius: BorderRadius.circular(
                          PlantixTheme.radiusBadge,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: tip.tint,
                            borderRadius: BorderRadius.circular(
                              PlantixTheme.radiusBadge,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(tip.icon, size: 14, color: tip.color),
                              const SizedBox(width: 5),
                              Text(
                                tip.topic,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: tip.color,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Đóng',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: PlantixTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                  children: [
                    // Large clear crop + action photo with InteractiveViewer & tap-to-zoom fullscreen
                    GestureDetector(
                      onTap: () => _openFullscreenZoom(context),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            PlantixTheme.radiusCard,
                          ),
                          border: Border.all(color: PlantixTheme.border),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(
                            PlantixTheme.radiusCard - 1,
                          ),
                          child: AspectRatio(
                            aspectRatio: 16 / 10,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                InteractiveViewer(
                                  minScale: 1.0,
                                  maxScale: 3.5,
                                  child: _TipHeroAssetImage(tip: tip),
                                ),
                                Positioned(
                                  right: 10,
                                  bottom: 10,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.68),
                                      borderRadius: BorderRadius.circular(
                                        PlantixTheme.radiusBadge,
                                      ),
                                      border: Border.all(
                                        color:
                                            Colors.white.withValues(alpha: 0.28),
                                      ),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.zoom_in_rounded,
                                          size: 14,
                                          color: Colors.white,
                                        ),
                                        SizedBox(width: 5),
                                        Text(
                                          'Chạm để phóng to',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Title & subtitle
                    PressToExpandText(
                      tip.title,
                      maxLines: null,
                      overflow: TextOverflow.visible,
                      expandOnTap: true,
                      sheetTitle: 'Tiêu đề mẹo canh tác',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.35,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    PressToExpandText(
                      tip.subtitle,
                      maxLines: null,
                      overflow: TextOverflow.visible,
                      expandOnTap: true,
                      sheetTitle: 'Tóm tắt kỹ thuật',
                      style: const TextStyle(
                        fontSize: 14,
                        color: PlantixTheme.textSecondary,
                        height: 1.42,
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Explicit "Cây trồng áp dụng" + "Thao tác thực hiện" visual callout
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: PlantixTheme.sageCardDecoration(
                        radius: PlantixTheme.radiusCard,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _DetailCalloutRow(
                            iconWidget: Text(
                              tip.cropEmoji,
                              style: const TextStyle(fontSize: 18),
                            ),
                            label: 'Cây trồng áp dụng',
                            value: tip.applicabilitySummary,
                            badgeColor: Colors.white,
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 10),
                            child: Divider(
                              height: 1,
                              color: PlantixTheme.sageBorder,
                            ),
                          ),
                          _DetailCalloutRow(
                            iconWidget: Icon(
                              tip.icon,
                              size: 16,
                              color: tip.color,
                            ),
                            label: 'Thao tác thực hiện',
                            value: tip.displayActionLabel,
                            badgeColor: Colors.white,
                          ),
                        ],
                      ),
                    ),

                    // Multi-crop & botanical families section
                    if (tip.applicableFamilies.isNotEmpty ||
                        applicableCrops.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          const Expanded(
                            child: PressToExpandText(
                              'Áp dụng cho nhiều loài & họ cây',
                              maxLines: 1,
                              expandOnTap: true,
                              sheetTitle: 'Phạm vi áp dụng',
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
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: PlantixTheme.emeraldTint,
                              borderRadius: BorderRadius.circular(
                                PlantixTheme.radiusBadge,
                              ),
                              border: Border.all(
                                color: PlantixTheme.emeraldBorder,
                              ),
                            ),
                            child: Text(
                              '${applicableCrops.isNotEmpty ? applicableCrops.length : tip.applicableCropIds.length} loài',
                              style: PlantixTheme.tabularValueStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: PlantixTheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: PlantixTheme.background,
                          borderRadius: BorderRadius.circular(
                            PlantixTheme.radiusCard,
                          ),
                          border: Border.all(color: PlantixTheme.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (tip.applicableFamilies.isNotEmpty) ...[
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final family in tip.applicableFamilies)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 4.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: tip.tint,
                                        borderRadius: BorderRadius.circular(
                                          PlantixTheme.radiusBadge,
                                        ),
                                        border: Border.all(
                                          color:
                                              tip.color.withValues(alpha: 0.28),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.eco_rounded,
                                            size: 12.5,
                                            color: tip.color,
                                          ),
                                          const SizedBox(width: 4),
                                          PressToExpandText(
                                            family,
                                            maxLines: 1,
                                            expandOnTap: true,
                                            sheetTitle: 'Họ thực vật áp dụng',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                              color: tip.color,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ],
                            if (applicableCrops.isNotEmpty) ...[
                              if (tip.applicableFamilies.isNotEmpty)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 10),
                                  child: Divider(
                                    height: 1,
                                    color: PlantixTheme.border,
                                  ),
                                ),
                              Text(
                                onSelectCrop != null
                                    ? 'Chạm vào loại cây để chuyển lọc & xem lịch tuần:'
                                    : 'Chạm vào loại cây để mở hồ sơ nông học:',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: PlantixTheme.textMuted,
                                ),
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                height: 40,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  clipBehavior: Clip.none,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 2),
                                  itemCount: applicableCrops.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(width: 7),
                                  itemBuilder: (_, idx) {
                                    final crop = applicableCrops[idx];
                                    return Tactile3DPillChip(
                                      emoji: crop.emoji,
                                      label: crop.nameVi,
                                      selected: activeCrop?.id == crop.id,
                                      compact: true,
                                      onTap: () {
                                        Navigator.of(context).pop();
                                        if (onSelectCrop != null) {
                                          onSelectCrop!(crop);
                                        } else {
                                          Navigator.of(context).push(
                                            SmoothPageRoute<void>(
                                              builder: (_) => CropDetailScreen(
                                                crop: crop,
                                                library: library,
                                              ),
                                            ),
                                          );
                                        }
                                      },
                                    );
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 18),

                    // Clear numbered action steps
                    const Text(
                      'Các bước thực hiện',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    for (var i = 0; i < steps.length; i++) ...[
                      if (i > 0) const SizedBox(height: 9),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: PlantixTheme.background,
                          borderRadius: BorderRadius.circular(
                            PlantixTheme.radiusCard,
                          ),
                          border: Border.all(color: PlantixTheme.border),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: tip.color,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '${i + 1}',
                                style: PlantixTheme.tabularValueStyle(
                                  fontSize: 12.5,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  steps[i],
                                  style: const TextStyle(
                                    fontSize: 13.8,
                                    color: PlantixTheme.textPrimary,
                                    height: 1.45,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Agronomic rationale / details
                    if (tip.details.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      const Text(
                        'Lưu ý nông học',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                          color: PlantixTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: tip.tint.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(
                            PlantixTheme.radiusCard,
                          ),
                          border: Border.all(
                            color: tip.color.withValues(alpha: 0.22),
                          ),
                        ),
                        child: Column(
                          children: [
                            for (var i = 0; i < tip.details.length; i++) ...[
                              if (i > 0) const SizedBox(height: 9),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Icon(
                                      Icons.check_circle_rounded,
                                      size: 16,
                                      color: tip.color,
                                    ),
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Text(
                                      tip.details[i],
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        color: PlantixTheme.textSecondary,
                                        height: 1.45,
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

                    const SizedBox(height: 20),

                    // Bottom CTA buttons
                    Row(
                      children: [
                        if (primaryCrop != null) ...[
                          Expanded(
                            child: Tactile3DButton(
                              label: 'Hồ sơ ${primaryCrop.nameVi}',
                              icon: Icons.eco_rounded,
                              variant: TactileButtonVariant.tonal,
                              compact: true,
                              onPressed: () {
                                Navigator.of(context).pop();
                                Navigator.of(context).push(
                                  SmoothPageRoute<void>(
                                    builder: (_) => CropDetailScreen(
                                      crop: primaryCrop,
                                      library: library,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Tactile3DButton(
                            label: 'Đã hiểu',
                            icon: Icons.check_rounded,
                            variant: TactileButtonVariant.primary,
                            compact: true,
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DetailCalloutRow extends StatelessWidget {
  final Widget iconWidget;
  final String label;
  final String value;
  final Color badgeColor;

  const _DetailCalloutRow({
    required this.iconWidget,
    required this.label,
    required this.value,
    required this.badgeColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: badgeColor,
            borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
            border: Border.all(color: PlantixTheme.sageBorder),
          ),
          alignment: Alignment.center,
          child: iconWidget,
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2,
                  color: PlantixTheme.primaryDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 13.8,
                  fontWeight: FontWeight.w700,
                  color: PlantixTheme.textPrimary,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ZoomableTipImageDialog extends StatelessWidget {
  final AgriTip tip;

  const _ZoomableTipImageDialog({required this.tip});

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      backgroundColor: Colors.black.withValues(alpha: 0.94),
      child: SafeArea(
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 1.0,
                maxScale: 4.5,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: AspectRatio(
                    aspectRatio: 16 / 10,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(
                        PlantixTheme.radiusCard,
                      ),
                      child: _TipHeroAssetImage(
                        tip: tip,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 12,
              left: 16,
              right: 12,
              child: Row(
                children: [
                  Expanded(
                    child: PressToExpandText(
                      '${tip.cropEmoji} ${tip.displayCropFocus}',
                      maxLines: 1,
                      expandOnTap: true,
                      sheetTitle: 'Nhóm cây minh họa',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Đóng phóng to',
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.16),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 18,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(
                    PlantixTheme.radiusControl,
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.22),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        tip.icon,
                        size: 15,
                        color: PlantixTheme.liquidFoam,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Thao tác: ${tip.displayActionLabel}\nChụm hoặc kéo 2 ngón tay để phóng to chi tiết.',
                        style: const TextStyle(
                          fontSize: 12.8,
                          color: Colors.white,
                          height: 1.4,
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
    );
  }
}

class _TipsSegmentBar extends StatelessWidget {
  final int selectedIndex;
  final int topicCount;
  final ValueChanged<int> onChanged;

  const _TipsSegmentBar({
    required this.selectedIndex,
    required this.topicCount,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final topicLabel = topicCount > 0 ? 'Chủ đề ($topicCount)' : 'Chủ đề';
    return Container(
      height: 42,
      padding: const EdgeInsets.all(3.5),
      decoration: BoxDecoration(
        color: PlantixTheme.surfaceSubtle,
        borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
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
                    color: PlantixTheme.primary,
                    borderRadius: BorderRadius.circular(
                      PlantixTheme.radiusBadge,
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  _slot(topicLabel, 0),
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
            child: PressToExpandText(
              label,
              maxLines: 1,
              sheetTitle: 'Chế độ hiển thị',
            ),
          ),
        ),
      ),
    );
  }
}
