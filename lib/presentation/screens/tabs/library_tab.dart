import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../core/utils/vietnamese_text.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../../widgets/disease_visual_banner.dart';
import '../details/crop_detail_screen.dart';

/// Tab 2: Thư viện tra cứu Sâu bệnh (40 bệnh) & Cây trồng (25 cây)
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

  String _selectedCropCategory = 'Tất cả';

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
              Container(
                color: PlantixTheme.surface,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Column(
                  children: [
                    TextField(
                      onChanged: (v) => setState(() => _searchQuery = v),
                      decoration: InputDecoration(
                        hintText: 'Tìm cây hoặc sâu bệnh (vd: ca chua, suong mai)...',
                        hintStyle: const TextStyle(
                          fontSize: 13.5,
                          color: PlantixTheme.textMuted,
                        ),
                        prefixIcon: const Icon(Icons.search_rounded,
                            color: PlantixTheme.textSecondary, size: 20),
                        filled: true,
                        fillColor: PlantixTheme.background,
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: PlantixTheme.background,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          _segmentButton(
                              0, 'Sâu bệnh (${lib.diseases.length})'),
                          _segmentButton(1, 'Cây trồng (${lib.crops.length})'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
                        onSelected: (_) => setState(() {
                          if (_segmentIndex == 0) {
                            _selectedCategory = cat;
                          } else {
                            _selectedCropCategory = cat;
                          }
                        }),
                        selectedColor: PlantixTheme.primary,
                        backgroundColor: PlantixTheme.surface,
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: active
                              ? Colors.white
                              : PlantixTheme.textPrimary,
                        ),
                        side: BorderSide(
                          color: active
                              ? PlantixTheme.primary
                              : PlantixTheme.border,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),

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

  Widget _segmentButton(int index, String label) {
    final active = _segmentIndex == index;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: () => setState(() => _segmentIndex = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? PlantixTheme.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: active
                ? const [
                    BoxShadow(
                      color: Color(0x0F000000),
                      blurRadius: 4,
                      offset: Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color:
                  active ? PlantixTheme.primary : PlantixTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDiseaseList(
      List<AgriDisease> diseases, AgriLibraryController lib) {
    if (diseases.isEmpty) {
      return const Center(
        child: Text(
          'Không tìm thấy bệnh phù hợp',
          style: TextStyle(color: PlantixTheme.textSecondary),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      itemCount: diseases.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final d = diseases[index];
        final bookmarked = lib.isDiseaseBookmarked(d.id);
        return InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () =>
              showDiseaseDetailSheet(context, disease: d, library: lib),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: PlantixTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: PlantixTheme.border),
            ),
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
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              d.nameVi,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: PlantixTheme.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: d.tintColor,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              d.agentType,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: d.accentColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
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
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.06,
      ),
      itemCount: crops.length,
      itemBuilder: (context, index) {
        final crop = crops[index];
        return InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CropDetailScreen(crop: crop, library: lib),
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: PlantixTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: PlantixTheme.border),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: crop.tintColor,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(crop.emoji, style: const TextStyle(fontSize: 28)),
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
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: PlantixTheme.textSecondary,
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
