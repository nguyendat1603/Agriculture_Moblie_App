import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../core/utils/vietnamese_text.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../../widgets/disease_visual_banner.dart';
import '../details/crop_detail_screen.dart';
import '../tools/cultivation_tips_screen.dart';
import '../tools/news_screen.dart';

/// Tab 3: Thư viện tra cứu Sâu bệnh & Cây trồng
/// hỗ trợ tìm kiếm tiếng Việt không dấu, lọc mục đã lưu và lối tắt nhanh.
class LibraryTab extends StatefulWidget {
  final AgriLibraryController library;

  const LibraryTab({
    super.key,
    required this.library,
  });

  @override
  State<LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends State<LibraryTab> {
  final TextEditingController _searchCtrl = TextEditingController();
  int _segmentIndex = 0; // 0: Sâu bệnh, 1: Cây trồng
  String _searchQuery = '';
  String _selectedCategory = 'Tất cả';
  String _selectedCropCategory = 'Tất cả';

  static const _diseaseCategories = [
    'Tất cả',
    'Đã lưu',
    'Vi khuẩn',
    'Nấm hại',
    'Virus',
    'Côn trùng',
    'Dinh dưỡng',
  ];

  static const _cropCategories = [
    'Tất cả',
    'Rau ăn lá',
    'Cây ăn quả',
    'Củ & Gia vị',
    'Lương thực & Khác',
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.library,
      builder: (context, _) {
        final lib = widget.library;
        final queryNorm = normalizeVietnamese(_searchQuery);

        final filteredDiseases = lib.diseases.where((d) {
          final matchesCat = _selectedCategory == 'Tất cả' ||
              (_selectedCategory == 'Đã lưu' &&
                  lib.isDiseaseBookmarked(d.id)) ||
              d.agentType == _selectedCategory;
          if (!matchesCat) return false;
          if (queryNorm.isEmpty) return true;
          final hay = normalizeVietnamese(
            '${d.nameVi} ${d.scientificName} ${d.shortSymptom} ${d.symptomTags.join(' ')}',
          );
          return hay.contains(queryNorm);
        }).toList();

        final filteredCrops = lib.crops.where((c) {
          final matchesCat = _selectedCropCategory == 'Tất cả' ||
              c.category == _selectedCropCategory;
          if (!matchesCat) return false;
          if (queryNorm.isEmpty) return true;
          final hay = normalizeVietnamese(
            '${c.nameVi} ${c.nameEn} ${c.scientificName} ${c.category}',
          );
          return hay.contains(queryNorm);
        }).toList();

        return Scaffold(
          backgroundColor: PlantixTheme.background,
          appBar: AppBar(
            title: const Text('Thư viện'),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Column(
                  children: [
                    // Ô tìm kiếm Enfarm radius 16 + viền hairline #E2E8F0
                    Container(
                      decoration: PlantixTheme.cardDecoration(
                        radius: 16,
                        borderColor: PlantixTheme.inputBorder,
                      ),
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: PlantixTheme.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Tìm cây trồng hoặc sâu bệnh...',
                          hintStyle: const TextStyle(
                            fontSize: 13.5,
                            color: PlantixTheme.textMuted,
                          ),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: PlantixTheme.emerald,
                            size: 21,
                          ),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  tooltip: 'Xóa tìm kiếm',
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: PlantixTheme.textMuted,
                                  ),
                                )
                              : null,
                          filled: true,
                          fillColor: PlantixTheme.surface,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                              color: PlantixTheme.emerald,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    // Lối tắt nhanh: Mẹo canh tác & Tin tức nông vụ
                    Row(
                      children: [
                        Expanded(
                          child: _QuickAccessPill(
                            icon: Icons.tips_and_updates_rounded,
                            iconColor: PlantixTheme.emerald,
                            tintColor: PlantixTheme.emeraldTint,
                            label: 'Mẹo canh tác',
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      CultivationTipsScreen(library: lib),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _QuickAccessPill(
                            icon: Icons.newspaper_rounded,
                            iconColor: const Color(0xFF0284C7),
                            tintColor: const Color(0xFFE0F2FE),
                            label: 'Tin tức nông vụ',
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => NewsScreen(library: lib),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // M3 SegmentedButton (Sâu bệnh / Cây trồng)
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<int>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment<int>(
                            value: 0,
                            label: Text(
                              'Sâu bệnh (${lib.diseases.length})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ButtonSegment<int>(
                            value: 1,
                            label: Text(
                              'Cây trồng (${lib.crops.length})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        selected: {_segmentIndex},
                        onSelectionChanged: (selection) {
                          setState(() => _segmentIndex = selection.first);
                        },
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 3,
                  ),
                  children: (_segmentIndex == 0
                          ? _diseaseCategories
                          : _cropCategories)
                      .map((cat) {
                    final active = _segmentIndex == 0
                        ? cat == _selectedCategory
                        : cat == _selectedCropCategory;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(cat),
                        selected: active,
                        showCheckmark: false,
                        onSelected: (_) => setState(() {
                          if (_segmentIndex == 0) {
                            _selectedCategory = cat;
                          } else {
                            _selectedCropCategory = cat;
                          }
                        }),
                        selectedColor: PlantixTheme.emerald,
                        backgroundColor: PlantixTheme.surfaceSubtle,
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color:
                              active ? Colors.white : PlantixTheme.textSecondary,
                        ),
                        side: active
                            ? BorderSide.none
                            : const BorderSide(color: PlantixTheme.inputBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: _segmentIndex == 0
                    ? _buildDiseaseList(filteredDiseases, lib)
                    : _buildCropGrid(filteredCrops, lib),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDiseaseList(
    List<AgriDisease> diseases,
    AgriLibraryController lib,
  ) {
    if (diseases.isEmpty) {
      return const Center(
        child: Text(
          'Không tìm thấy bệnh phù hợp',
          style: TextStyle(color: PlantixTheme.textMuted),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      itemCount: diseases.length,
      separatorBuilder: (_, __) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        final d = diseases[index];
        final bookmarked = lib.isDiseaseBookmarked(d.id);
        return Material(
          color: PlantixTheme.surface,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () =>
                showDiseaseDetailSheet(context, disease: d, library: lib),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Full-width editorial image
                Stack(
                  children: [
                    DiseaseVisualCard(
                      disease: d,
                      width: double.infinity,
                      height: 164,
                      borderRadius: 0,
                    ),
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: PlantixTheme.surface.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          d.agentType,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: d.accentColor,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Material(
                        color: Colors.black.withValues(alpha: 0.36),
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: bookmarked ? 'Bỏ lưu' : 'Lưu bệnh',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => lib.toggleBookmarkDisease(d.id),
                          icon: Icon(
                            bookmarked
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            size: 20,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        d.nameVi,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                          color: PlantixTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        d.shortSymptom,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: PlantixTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 14,
                            color: d.accentColor,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Mức độ: ${d.severity} · ${d.scientificName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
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
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCropGrid(List<AgriCrop> crops, AgriLibraryController lib) {
    if (crops.isEmpty) {
      return const Center(
        child: Text(
          'Không tìm thấy loại cây phù hợp',
          style: TextStyle(color: PlantixTheme.textMuted),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.02,
      ),
      itemCount: crops.length,
      itemBuilder: (context, index) {
        final crop = crops[index];
        return Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          child: Ink(
            decoration: PlantixTheme.cardDecoration(radius: 20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CropDetailScreen(crop: crop, library: lib),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: crop.tintColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: PlantixTheme.border,
                          width: 1,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        crop.emoji,
                        style: const TextStyle(fontSize: 26),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      crop.nameVi,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: PlantixTheme.surfaceSubtle,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: PlantixTheme.border),
                      ),
                      child: Text(
                        'pH ${crop.phRange} · EC ${crop.ecRange}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PlantixTheme.tabularValueStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: PlantixTheme.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _QuickAccessPill extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color tintColor;
  final String label;
  final VoidCallback onTap;

  const _QuickAccessPill({
    required this.icon,
    required this.iconColor,
    required this.tintColor,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PlantixTheme.surface,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: PlantixTheme.border),
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: tintColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 17, color: iconColor),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: PlantixTheme.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
