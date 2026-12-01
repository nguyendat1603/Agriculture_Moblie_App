import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/datasources/local/plantix_library_database.dart';
import '../details/crop_detail_screen.dart';

/// Tab 2: Thư viện tra cứu Sâu bệnh & Cây trồng (tối giản, tìm kiếm nhanh).
class LibraryTab extends StatefulWidget {
  const LibraryTab({super.key});

  @override
  State<LibraryTab> createState() => _LibraryTabState();
}

class _LibraryTabState extends State<LibraryTab> {
  int _segmentIndex = 0; // 0: Sâu bệnh, 1: Cây trồng
  String _searchQuery = '';
  String _selectedCategory = 'Tất cả';

  static const _diseaseCategories = [
    'Tất cả',
    'Vi khuẩn',
    'Nấm hại',
    'Côn trùng',
    'Dinh dưỡng',
  ];

  @override
  Widget build(BuildContext context) {
    final query = _searchQuery.trim().toLowerCase();

    final filteredDiseases = PlantixLibraryDatabase.diseases.where((d) {
      final matchesCat =
          _selectedCategory == 'Tất cả' || d.category == _selectedCategory;
      final matchesText = query.isEmpty ||
          d.name.toLowerCase().contains(query) ||
          d.shortSymptom.toLowerCase().contains(query) ||
          d.affectedCrops.any((c) => c.toLowerCase().contains(query));
      return matchesCat && matchesText;
    }).toList();

    final filteredCrops = PlantixLibraryDatabase.crops.where((c) {
      return query.isEmpty ||
          c.name.toLowerCase().contains(query) ||
          c.category.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      backgroundColor: PlantixTheme.background,
      appBar: AppBar(
        title: const Text('Thư viện'),
      ),
      body: Column(
        children: [
          // Ô tìm kiếm gọn
          Container(
            color: PlantixTheme.surface,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              children: [
                TextField(
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: 'Tìm tên cây hoặc sâu bệnh...',
                    hintStyle: const TextStyle(
                      fontSize: 14,
                      color: PlantixTheme.textMuted,
                    ),
                    prefixIcon: const Icon(Icons.search_rounded,
                        color: PlantixTheme.textSecondary, size: 20),
                    filled: true,
                    fillColor: PlantixTheme.background,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Chuyển đổi 2 mục: Sâu bệnh | Cây trồng
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: PlantixTheme.background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      _segmentButton(0, 'Sâu bệnh hại'),
                      _segmentButton(1, 'Cây trồng'),
                    ],
                  ),
                ),
              ],
            ),
          ),

          if (_segmentIndex == 0)
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                children: _diseaseCategories.map((cat) {
                  final active = cat == _selectedCategory;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(cat),
                      selected: active,
                      onSelected: (_) =>
                          setState(() => _selectedCategory = cat),
                      selectedColor: PlantixTheme.primary,
                      backgroundColor: PlantixTheme.surface,
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: active ? Colors.white : PlantixTheme.textPrimary,
                      ),
                      side: BorderSide(
                        color:
                            active ? PlantixTheme.primary : PlantixTheme.border,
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
                ? _buildDiseaseList(filteredDiseases)
                : _buildCropGrid(filteredCrops),
          ),
        ],
      ),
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

  Widget _buildDiseaseList(List<LibraryDisease> diseases) {
    if (diseases.isEmpty) {
      return const Center(
        child: Text(
          'Không tìm thấy kết quả phù hợp',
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
        return InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => showDiseaseDetailSheet(context, d),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: PlantixTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: PlantixTheme.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: d.tintColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(d.icon, color: d.accentColor, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              d.name,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: PlantixTheme.textPrimary,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: d.tintColor,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              d.category,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: d.accentColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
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
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right_rounded,
                    color: PlantixTheme.textMuted),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCropGrid(List<LibraryCrop> crops) {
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
        childAspectRatio: 1.08,
      ),
      itemCount: crops.length,
      itemBuilder: (context, index) {
        final crop = crops[index];
        return InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CropDetailScreen(
                  crop: crop,
                  onOpenDisease: (d) => showDiseaseDetailSheet(context, d),
                ),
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
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: crop.tintColor,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(crop.emoji, style: const TextStyle(fontSize: 30)),
                ),
                const SizedBox(height: 10),
                Text(
                  crop.name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'pH ${crop.phRange}',
                  style: const TextStyle(
                    fontSize: 12,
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
