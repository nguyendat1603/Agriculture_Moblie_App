import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../core/utils/vietnamese_text.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../../widgets/disease_visual_banner.dart';
import '../details/crop_detail_screen.dart';

/// Tab 2: Thư viện tra cứu Sâu bệnh & Cây trồng
/// hỗ trợ tìm kiếm tiếng Việt không dấu và lọc mục đã lưu.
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
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Column(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: PlantixTheme.surface,
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: PlantixTheme.cardShadow,
                      ),
                      child: TextField(
                        onChanged: (v) => setState(() => _searchQuery = v),
                        decoration: InputDecoration(
                          hintText: 'Tìm cây trồng hoặc sâu bệnh...',
                          hintStyle: const TextStyle(
                            fontSize: 13.5,
                            color: PlantixTheme.textMuted,
                          ),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: PlantixTheme.primary,
                            size: 21,
                          ),
                          filled: true,
                          fillColor: PlantixTheme.surface,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(28),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(28),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(28),
                            borderSide: const BorderSide(
                              color: PlantixTheme.primary,
                              width: 1.4,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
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
                        onSelectionChanged: (sel) =>
                            setState(() => _segmentIndex = sel.first),
                        style: SegmentedButton.styleFrom(
                          backgroundColor: PlantixTheme.surface,
                          selectedBackgroundColor: PlantixTheme.primaryTint,
                          foregroundColor: PlantixTheme.textSecondary,
                          selectedForegroundColor: PlantixTheme.primaryDark,
                          side: const BorderSide(color: PlantixTheme.border),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 46,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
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
                        selectedColor: PlantixTheme.primaryTint,
                        backgroundColor: PlantixTheme.surface,
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight:
                              active ? FontWeight.w700 : FontWeight.w500,
                          color: active
                              ? PlantixTheme.primaryDark
                              : PlantixTheme.textPrimary,
                        ),
                        side: active
                            ? BorderSide.none
                            : const BorderSide(color: PlantixTheme.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 4),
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
          style: TextStyle(color: PlantixTheme.textSecondary),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      itemCount: diseases.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final d = diseases[index];
        final bookmarked = lib.isDiseaseBookmarked(d.id);
        return Material(
          color: PlantixTheme.surface,
          borderRadius: BorderRadius.circular(20),
          child: Ink(
            decoration: BoxDecoration(
              color: PlantixTheme.surface,
              borderRadius: BorderRadius.circular(20),
              boxShadow: PlantixTheme.cardShadow,
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () =>
                  showDiseaseDetailSheet(context, disease: d, library: lib),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
                child: Row(
                  children: [
                    DiseaseVisualCard(
                      disease: d,
                      width: 58,
                      height: 58,
                      borderRadius: 14,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            d.agentType,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: d.accentColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            d.nameVi,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: PlantixTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            d.shortSymptom,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: PlantixTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: bookmarked ? 'Bỏ lưu' : 'Lưu bệnh',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => lib.toggleBookmarkDisease(d.id),
                      icon: Icon(
                        bookmarked
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        size: 20,
                        color: bookmarked
                            ? PlantixTheme.primary
                            : PlantixTheme.textMuted,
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

  Widget _buildCropGrid(List<AgriCrop> crops, AgriLibraryController lib) {
    if (crops.isEmpty) {
      return const Center(
        child: Text(
          'Không tìm thấy loại cây phù hợp',
          style: TextStyle(color: PlantixTheme.textSecondary),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.08,
      ),
      itemCount: crops.length,
      itemBuilder: (context, index) {
        final crop = crops[index];
        return Material(
          color: PlantixTheme.surface,
          borderRadius: BorderRadius.circular(20),
          child: Ink(
            decoration: BoxDecoration(
              color: PlantixTheme.surface,
              borderRadius: BorderRadius.circular(20),
              boxShadow: PlantixTheme.cardShadow,
            ),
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
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: crop.tintColor,
                      child: Text(
                        crop.emoji,
                        style: const TextStyle(fontSize: 27),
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
                        fontWeight: FontWeight.w700,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'pH ${crop.phRange} · EC ${crop.ecRange}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: PlantixTheme.textSecondary,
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
