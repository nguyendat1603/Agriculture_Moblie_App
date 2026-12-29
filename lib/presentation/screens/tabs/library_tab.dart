import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../core/utils/vietnamese_text.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../../widgets/disease_visual_banner.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';
import '../details/crop_detail_screen.dart';
import '../tools/cultivation_tips_screen.dart';
import '../tools/news_screen.dart';

/// Tab 3: Thư viện tra cứu Sâu bệnh & Cây trồng (Soft 3D Clay)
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
                    // 1. Translucent frosted Liquid Glass search pill
                    LiquidGlassSurface(
                      borderRadius: 18,
                      padding: EdgeInsets.zero,
                      tone: LiquidGlassTone.light,
                      enableBlur: false,
                      showBubbles: false,
                      waveIntensity: 0.65,
                      borderColor: PlantixTheme.liquidGreenBorder
                          .withValues(alpha: 0.90),
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: PlantixTheme.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Tìm cây trồng, sâu bệnh...',
                          hintStyle: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: PlantixTheme.textMuted,
                          ),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: PlantixTheme.primary,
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
                          fillColor: Colors.transparent,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // 2. Quick-access 3D tactile shortcut pair
                    Row(
                      children: [
                        Expanded(
                          child: _QuickAccessClayCard(
                            assetName: 'care_book_3d.png',
                            label: 'Mẹo canh tác',
                            onTap: () {
                              Navigator.of(context).push(
                                SmoothPageRoute<void>(
                                  builder: (_) =>
                                      CultivationTipsScreen(library: lib),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _QuickAccessClayCard(
                            assetName: 'farm_plot_3d.png',
                            label: 'Tin tức nông vụ',
                            onTap: () {
                              Navigator.of(context).push(
                                SmoothPageRoute<void>(
                                  builder: (_) => NewsScreen(library: lib),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // 3. Soft 3D Clay Segmented Toggle
                    _ClaySegmentSwitch(
                      selectedIndex: _segmentIndex,
                      leftLabel: 'Sâu bệnh (${lib.diseases.length})',
                      rightLabel: 'Cây trồng (${lib.crops.length})',
                      onChanged: (idx) => setState(() => _segmentIndex = idx),
                    ),
                  ],
                ),
              ),

              // 4. Filter pills: watery-green Liquid Glass active pill + crisp 3D clay inactive chips
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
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
                    void onSelect() => setState(() {
                          if (_segmentIndex == 0) {
                            _selectedCategory = cat;
                          } else {
                            _selectedCropCategory = cat;
                          }
                        });
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Center(
                        child: active
                            ? LiquidGlassSurface.badge(
                                tone: LiquidGlassTone.deep,
                                tintColor: PlantixTheme.liquidEmerald,
                                secondaryTintColor: PlantixTheme.liquidAqua,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6.5,
                                ),
                                waveIntensity: 0.85,
                                onTap: onSelect,
                                child: Text(
                                  cat,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.1,
                                    color: Colors.white,
                                    height: 1.15,
                                  ),
                                ),
                              )
                            : Tactile3DPillChip(
                                label: cat,
                                selected: false,
                                compact: true,
                                onTap: onSelect,
                              ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 4),

              // 5. Content view
              Expanded(
                child: AnimatedSwitcher(
                  duration: PlantixTheme.smoothDuration,
                  switchInCurve: PlantixTheme.smoothCurve,
                  switchOutCurve: Curves.easeInCubic,
                  child: _segmentIndex == 0
                      ? KeyedSubtree(
                          key: const ValueKey<String>('diseases_view'),
                          child: _buildDiseaseList(filteredDiseases, lib),
                        )
                      : KeyedSubtree(
                          key: const ValueKey<String>('crops_view'),
                          child: _buildCropGrid(filteredCrops, lib),
                        ),
                ),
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
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: PlantixTheme.textMuted,
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      itemCount: diseases.length,
      separatorBuilder: (_, __) => const SizedBox(height: 14),
      itemBuilder: (context, index) {
        final d = diseases[index];
        final bookmarked = lib.isDiseaseBookmarked(d.id);

        return StaggeredFadeSlide(
          index: index,
          child: Clay3DCard(
            onTap: () =>
                showDiseaseDetailSheet(context, disease: d, library: lib),
            padding: EdgeInsets.zero,
            borderRadius: 22,
            showTopBevel: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Crisp unobstructed full-width field photo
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
                          vertical: 4.5,
                        ),
                        decoration: BoxDecoration(
                          color: PlantixTheme.surface.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: d.accentColor.withValues(alpha: 0.2),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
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
                      top: 8,
                      right: 8,
                      child: Tactile3DIconButton(
                        tooltip: bookmarked ? 'Bỏ lưu' : 'Lưu bệnh',
                        circular: true,
                        size: 34,
                        iconSize: 17,
                        lipHeight: 2.5,
                        icon: bookmarked
                            ? Icons.bookmark_rounded
                            : Icons.bookmark_border_rounded,
                        customFaceColor: bookmarked
                            ? PlantixTheme.primary
                            : Colors.white.withValues(alpha: 0.94),
                        customLipColor: bookmarked
                            ? PlantixTheme.primaryLip
                            : const Color(0xFFD2DDD5),
                        customIconColor:
                            bookmarked ? Colors.white : PlantixTheme.textPrimary,
                        onPressed: () => lib.toggleBookmarkDisease(d.id),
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
                          letterSpacing: -0.25,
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
                          height: 1.38,
                          color: PlantixTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: d.tintColor,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.warning_amber_rounded,
                                  size: 13,
                                  color: d.accentColor,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  d.severity,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: d.accentColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              d.scientificName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontStyle: FontStyle.italic,
                                fontWeight: FontWeight.w500,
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
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: PlantixTheme.textMuted,
          ),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.96,
      ),
      itemCount: crops.length,
      itemBuilder: (context, index) {
        final crop = crops[index];
        return StaggeredFadeSlide(
          index: index,
          child: Clay3DCard(
            borderRadius: 22,
            padding: const EdgeInsets.all(12),
            onTap: () {
              Navigator.of(context).push(
                SmoothPageRoute<void>(
                  builder: (_) => CropDetailScreen(crop: crop, library: lib),
                ),
              );
            },
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Hero(
                  tag: 'crop-3d-${crop.id}',
                  child: Crop3DThumbnailBadge(
                    cropId: crop.id,
                    size: 58,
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
                    letterSpacing: -0.2,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3.5,
                  ),
                  decoration: BoxDecoration(
                    color: PlantixTheme.surfaceSubtle,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: PlantixTheme.border),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'pH ${crop.phMin.toStringAsFixed(1)}–${crop.phMax.toStringAsFixed(1)} · EC ${crop.ecMin.toStringAsFixed(1)}–${crop.ecMax.toStringAsFixed(1)}',
                      maxLines: 1,
                      style: PlantixTheme.tabularValueStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: PlantixTheme.textSecondary,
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

class _QuickAccessClayCard extends StatelessWidget {
  final String assetName;
  final String label;
  final VoidCallback onTap;

  const _QuickAccessClayCard({
    required this.assetName,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return LiquidGlassSurface(
      onTap: onTap,
      borderRadius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      tone: LiquidGlassTone.light,
      enableBlur: false,
      showBubbles: false,
      waveIntensity: 0.72,
      borderColor: PlantixTheme.liquidGreenBorder.withValues(alpha: 0.88),
      child: Row(
        children: [
          Clay3DIcon(
            assetName,
            size: 36,
            borderRadius: 11,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.15,
                color: PlantixTheme.primaryDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ClaySegmentSwitch extends StatelessWidget {
  final int selectedIndex;
  final String leftLabel;
  final String rightLabel;
  final ValueChanged<int> onChanged;

  const _ClaySegmentSwitch({
    required this.selectedIndex,
    required this.leftLabel,
    required this.rightLabel,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(3.5),
      decoration: BoxDecoration(
        color: PlantixTheme.liquidSurfaceTint.withValues(alpha: 0.50),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: PlantixTheme.liquidGreenBorder.withValues(alpha: 0.78),
          width: 1,
        ),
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
                child: const LiquidGlassSurface(
                  borderRadius: 12.5,
                  padding: EdgeInsets.zero,
                  tone: LiquidGlassTone.deep,
                  tintColor: PlantixTheme.liquidEmerald,
                  secondaryTintColor: PlantixTheme.liquidAqua,
                  enableBlur: false,
                  showBubbles: false,
                  waveIntensity: 0.88,
                  child: SizedBox.expand(),
                ),
              ),
              Row(
                children: [
                  _segmentSlot(label: leftLabel, index: 0),
                  _segmentSlot(label: rightLabel, index: 1),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _segmentSlot({required String label, required int index}) {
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
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: AnimatedDefaultTextStyle(
              duration: PlantixTheme.fastSpringDuration,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.1,
                color: active ? Colors.white : PlantixTheme.textSecondary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
