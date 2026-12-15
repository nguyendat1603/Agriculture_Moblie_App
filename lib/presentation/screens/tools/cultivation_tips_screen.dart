import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../details/crop_detail_screen.dart';

/// Màn hình Mẹo canh tác chuẩn Plantix:
/// - Cho chọn loại cây canh tác tương ứng trong 25 loại cây.
/// - Tab 1: Mẹo theo chủ đề (9 mục: Chọn giống, Gieo trồng, Theo dõi, Địa điểm,
///   Uốn cây, Làm cỏ, Thủy lợi, Thu hoạch, Sau thu hoạch).
/// - Tab 2: Chọn theo giai đoạn (Lộ trình chi tiết từ Tuần 0 Trước khi gieo -> Thu hoạch,
///   kèm lời khuyên, cách bón phân & bệnh thường gặp từng tuần).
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Chọn cây canh tác:',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: PlantixTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 40,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: crops.map((crop) {
                                final selected = crop.id == activeCrop.id;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    avatar: Text(crop.emoji,
                                        style: const TextStyle(fontSize: 14)),
                                    label: Text(crop.nameVi),
                                    selected: selected,
                                    showCheckmark: false,
                                    selectedColor: PlantixTheme.primaryTint,
                                    backgroundColor: PlantixTheme.background,
                                    side: BorderSide(
                                      color: selected
                                          ? PlantixTheme.primary
                                          : PlantixTheme.border,
                                      width: selected ? 1.5 : 1,
                                    ),
                                    labelStyle: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: selected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: selected
                                          ? PlantixTheme.primaryDark
                                          : PlantixTheme.textPrimary,
                                    ),
                                    onSelected: (_) {
                                      setState(() => _selectedCropId = crop.id);
                                    },
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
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

  /// Tab 1: 9 chủ đề mẹo canh tác đầy đủ cho cây đã chọn
  Widget _buildTopicTipsTab(AgriCrop crop) {
    final t = crop.topicTips;
    final items = [
      (
        'Chọn giống cây',
        Icons.verified_outlined,
        PlantixTheme.primary,
        PlantixTheme.primaryTint,
        t.seedSelection,
      ),
      (
        'Gieo trồng (Ngâm ủ, độ sâu & theo mùa)',
        Icons.grass_rounded,
        const Color(0xFF15803D),
        const Color(0xFFECFDF3),
        t.sowingGuide,
      ),
      (
        'Theo dõi tình trạng cây',
        Icons.visibility_outlined,
        PlantixTheme.skyBlue,
        PlantixTheme.skyTint,
        t.monitoring,
      ),
      (
        'Chọn địa điểm trồng cây',
        Icons.place_outlined,
        PlantixTheme.amber,
        PlantixTheme.amberTint,
        t.siteSelection,
      ),
      (
        'Uốn cây / Làm giàn & tỉa cành',
        Icons.content_cut_rounded,
        const Color(0xFF7C3AED),
        const Color(0xFFF3EEFF),
        t.trainingAndPruning,
      ),
      (
        'Làm cỏ',
        Icons.cleaning_services_outlined,
        const Color(0xFFB45309),
        const Color(0xFFFEF3C7),
        t.weeding,
      ),
      (
        'Thủy lợi (Tưới tiêu)',
        Icons.water_drop_outlined,
        PlantixTheme.skyBlue,
        PlantixTheme.skyTint,
        t.irrigation,
      ),
      (
        'Thu hoạch',
        Icons.shopping_basket_outlined,
        PlantixTheme.primary,
        PlantixTheme.primaryTint,
        t.harvesting,
      ),
      (
        'Sau thu hoạch',
        Icons.inventory_2_outlined,
        const Color(0xFF475569),
        const Color(0xFFF1F5F9),
        t.postHarvest,
      ),
    ];

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      itemCount: items.length,
      itemBuilder: (_, idx) {
        final item = items[idx];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: PlantixTheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: PlantixTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: item.$4,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(item.$2, color: item.$3, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item.$1,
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
              Text(
                item.$5.isNotEmpty
                    ? item.$5
                    : 'Đang cập nhật hướng dẫn chi tiết cho ${crop.nameVi}.',
                style: const TextStyle(
                  fontSize: 13,
                  color: PlantixTheme.textPrimary,
                  height: 1.5,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Tab 2: Chọn theo giai đoạn (Lộ trình từng tuần từ Trước khi gieo -> Thu hoạch)
  Widget _buildWeeklyStageTab(BuildContext context, AgriCrop crop) {
    final timeline = crop.weeklyTimeline;
    if (timeline.isEmpty) {
      return const Center(
        child: Text('Chưa có lộ trình theo tuần cho cây này.'),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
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
              // Đường kẻ timeline dọc bên trái
              SizedBox(
                width: 28,
                child: Column(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: idx == 0
                            ? PlantixTheme.amber
                            : PlantixTheme.primary,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '$idx',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (!isLast)
                      Expanded(
                        child: Container(
                          width: 2,
                          color: PlantixTheme.primary.withValues(alpha: 0.25),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Nội dung thẻ giai đoạn tuần
              Expanded(
                child: Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: PlantixTheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: PlantixTheme.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(
                          color: PlantixTheme.primaryTint,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          step.weekLabel,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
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
                          color: PlantixTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Lời khuyên chăm sóc:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: PlantixTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        step.advice,
                        style: const TextStyle(
                          fontSize: 13,
                          color: PlantixTheme.textPrimary,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: PlantixTheme.background,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.science_outlined,
                                size: 17, color: PlantixTheme.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Bón phân & Dinh dưỡng:',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: PlantixTheme.primaryDark,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    step.fertilizing,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: PlantixTheme.textPrimary,
                                      height: 1.38,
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
                        const Text(
                          'Sâu bệnh cần lưu ý ở tuần này:',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: PlantixTheme.coral,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: relatedDiseases.map((dis) {
                            return ActionChip(
                              avatar: Icon(dis.icon,
                                  size: 15, color: dis.accentColor),
                              label: Text(
                                dis.nameVi,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              backgroundColor: dis.tintColor,
                              side: BorderSide.none,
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
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
