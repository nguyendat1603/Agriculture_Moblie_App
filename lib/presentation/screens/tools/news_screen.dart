import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../core/utils/vietnamese_text.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../../widgets/expandable_text.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';

/// Màn hình Tin tức nông vụ (Soft 3D Clay Editorial).
class NewsScreen extends StatefulWidget {
  final AgriLibraryController library;

  const NewsScreen({
    super.key,
    required this.library,
  });

  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> {
  static const List<String> _categories = [
    'Tất cả',
    'Đã lưu',
    'Giá nông sản',
    'Kỹ thuật mới',
    'Cảnh báo dịch hại',
    'Thời tiết mùa vụ',
  ];

  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  String _selectedCategory = 'Tất cả';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<AgriNewsArticle> _filteredArticles() {
    final normalizedQuery = normalizeVietnamese(_query);
    return widget.library.newsArticles.where((article) {
      if (_selectedCategory == 'Đã lưu') {
        if (!widget.library.isNewsBookmarked(article.id)) return false;
      } else if (_selectedCategory != 'Tất cả') {
        if (article.category != _selectedCategory) return false;
      }

      if (normalizedQuery.isEmpty) return true;
      return normalizeVietnamese(article.title).contains(normalizedQuery) ||
          normalizeVietnamese(article.summary).contains(normalizedQuery) ||
          normalizeVietnamese(article.category).contains(normalizedQuery) ||
          normalizeVietnamese(article.source).contains(normalizedQuery) ||
          article.tags
              .any((tag) => normalizeVietnamese(tag).contains(normalizedQuery));
    }).toList();
  }

  void _openDetail(AgriNewsArticle article) {
    Navigator.of(context).push(
      SmoothPageRoute<void>(
        builder: (_) => NewsDetailScreen(
          article: article,
          library: widget.library,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.library,
      builder: (context, _) {
        final articles = _filteredArticles();
        final AgriNewsArticle? heroArticle = articles.isEmpty
            ? null
            : articles.firstWhere(
                (a) => a.isFeatured,
                orElse: () => articles.first,
              );
        final remainingArticles = heroArticle == null
            ? const <AgriNewsArticle>[]
            : articles.where((a) => a.id != heroArticle.id).toList();

        return Scaffold(
          backgroundColor: PlantixTheme.background,
          appBar: AppBar(
            backgroundColor: PlantixTheme.background,
            title: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Clay3DIcon(
                  'farm_plot_3d.png',
                  size: 30,
                  borderRadius: PlantixTheme.radiusControl,
                ),
                SizedBox(width: 9),
                Flexible(
                  child: PressToExpandText(
                    'Tin tức nông vụ',
                    maxLines: 1,
                    expandOnTap: true,
                    sheetTitle: 'Tin tức nông vụ',
                  ),
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: widget.library.isNewsRefreshing
                      ? Container(
                          key: const ValueKey<String>('news_refresh_button'),
                          width: 38,
                          height: 38,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: PlantixTheme.surface,
                            borderRadius: BorderRadius.circular(
                              PlantixTheme.radiusControl,
                            ),
                            border: Border.all(color: PlantixTheme.border),
                          ),
                          child: const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: PlantixTheme.primary,
                            ),
                          ),
                        )
                      : Tactile3DIconButton(
                          key: const ValueKey<String>('news_refresh_button'),
                          tooltip: 'Làm mới bản tin',
                          size: 38,
                          iconSize: 19,
                          lipHeight: 2.5,
                          icon: Icons.refresh_rounded,
                          onPressed: () =>
                              widget.library.refreshNews(forceRefresh: true),
                        ),
                ),
              ),
            ],
          ),
          body: RefreshIndicator(
            color: PlantixTheme.primary,
            onRefresh: () => widget.library.refreshNews(forceRefresh: true),
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              itemCount:
                  heroArticle == null ? 1 : 1 + remainingArticles.length,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Crisp Search Input
                      Container(
                        decoration: BoxDecoration(
                          color: PlantixTheme.surface,
                          borderRadius: BorderRadius.circular(
                            PlantixTheme.radiusControl,
                          ),
                          border: Border.all(
                            color: PlantixTheme.inputBorder,
                            width: 1,
                          ),
                        ),
                        child: TextField(
                          controller: _searchController,
                          onChanged: (value) =>
                              setState(() => _query = value),
                          textInputAction: TextInputAction.search,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: PlantixTheme.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Tìm tin tức, giá nông sản...',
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
                            suffixIcon: _query.isNotEmpty
                                ? IconButton(
                                    tooltip: 'Xóa tìm kiếm',
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _query = '');
                                    },
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      color: PlantixTheme.textMuted,
                                      size: 19,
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

                      const SizedBox(height: 12),

                      // 2. Tactile 3D Category Pills
                      SizedBox(
                        height: 44,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          clipBehavior: Clip.none,
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          itemCount: _categories.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 8),
                          itemBuilder: (context, catIdx) {
                            final category = _categories[catIdx];
                            return GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onLongPress: () =>
                                  PressToExpandText.showFullTextSheet(
                                context,
                                text: category,
                                title: 'Chuyên mục tin tức',
                              ),
                              child: Tactile3DPillChip(
                                label: category,
                                selected: _selectedCategory == category,
                                compact: true,
                                onTap: () => setState(
                                  () => _selectedCategory = category,
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                      const SizedBox(height: 10),

                      // 2.5 Subtle RSS / Offline Source Status Pill
                      _buildSourceStatusStrip(articles.length),

                      const SizedBox(height: 10),

                      if (heroArticle == null)
                        _buildEmptyState()
                      else ...[
                        // 3. Featured Hero News Clay3DCard
                        _buildHeroCard(heroArticle),
                        if (remainingArticles.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          const Padding(
                            padding: EdgeInsets.only(left: 2, bottom: 10),
                            child: Text(
                              'Mới cập nhật',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                                color: PlantixTheme.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ],
                  );
                }

                final articleIdx = index - 1;
                final isLast = articleIdx == remainingArticles.length - 1;
                return Padding(
                  padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
                  child: _buildEditorialCard(remainingArticles[articleIdx]),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildSourceStatusStrip(int visibleCount) {
    final isLive = widget.library.newsSourceMode == 'rss_live';
    final isRefreshing = widget.library.isNewsRefreshing;
    final cachedDate = widget.library.newsCachedDate;

    final Color pillBg =
        isLive ? PlantixTheme.emeraldTint : PlantixTheme.surfaceSubtle;
    final Color pillBorder =
        isLive ? PlantixTheme.sageBorder : PlantixTheme.border;
    final Color pillFg =
        isLive ? PlantixTheme.emerald : PlantixTheme.textSecondary;
    final String pillLabel = isLive ? 'RSS hôm nay' : 'Bản tin ngoại tuyến';
    final String trailingText = isRefreshing
        ? 'Đang cập nhật...'
        : (cachedDate != null && cachedDate.isNotEmpty)
            ? 'Cập nhật ${_formatNewsDate(cachedDate)}'
            : '$visibleCount bản tin';

    return Row(
      children: [
        Flexible(
          child: Container(
            key: const ValueKey<String>('news_source_pill'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: pillBg,
              borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
              border: Border.all(color: pillBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isLive
                      ? Icons.rss_feed_rounded
                      : Icons.cloud_off_rounded,
                  size: 13.5,
                  color: pillFg,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: PressToExpandText(
                    pillLabel,
                    maxLines: 1,
                    expandOnTap: true,
                    sheetTitle: 'Nguồn bản tin',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: pillFg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Align(
            alignment: Alignment.centerRight,
            child: PressToExpandText(
              trailingText,
              maxLines: 1,
              expandOnTap: true,
              sheetTitle: 'Thời điểm cập nhật',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: PlantixTheme.textMuted,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeroCard(AgriNewsArticle article) {
    final bookmarked = widget.library.isNewsBookmarked(article.id);
    final colors = _categoryColors(article.category);

    return Clay3DCard(
      onTap: () => _openDetail(article),
      padding: EdgeInsets.zero,
      borderRadius: PlantixTheme.radiusCard,
      elevated: true,
      showTopBevel: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: _buildNewsImage(
                  article.localImageAsset,
                  iconSize: 40,
                  fallbackIcon: Icons.agriculture_rounded,
                ),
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
                    color: colors.bg,
                    borderRadius: BorderRadius.circular(
                      PlantixTheme.radiusBadge,
                    ),
                  ),
                  child: PressToExpandText(
                    article.category,
                    maxLines: 1,
                    sheetTitle: 'Chuyên mục bài viết',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: colors.fg,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Tactile3DIconButton(
                  tooltip: bookmarked ? 'Bỏ lưu' : 'Lưu bài viết',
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
                  onPressed: () =>
                      widget.library.toggleNewsBookmark(article.id),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 13, 15, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PressToExpandText(
                  article.title,
                  maxLines: 3,
                  sheetTitle: 'Tiêu đề bài viết',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                    letterSpacing: -0.25,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                PressToExpandText(
                  article.summary,
                  maxLines: 2,
                  sheetTitle: 'Tóm tắt bài viết',
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.42,
                    color: PlantixTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 9),
                PressToExpandText(
                  '${article.source} · ${article.readMinutes} phút đọc',
                  maxLines: 1,
                  sheetTitle: 'Nguồn tin & Thời lượng đọc',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: PlantixTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditorialCard(AgriNewsArticle article) {
    final bookmarked = widget.library.isNewsBookmarked(article.id);
    final colors = _categoryColors(article.category);

    return Clay3DCard(
      onTap: () => _openDetail(article),
      borderRadius: PlantixTheme.radiusCard,
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PressToExpandText(
                  article.category.toUpperCase(),
                  maxLines: 1,
                  sheetTitle: 'Chuyên mục bài viết',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                    color: colors.fg,
                  ),
                ),
                const SizedBox(height: 4),
                PressToExpandText(
                  article.title,
                  maxLines: 2,
                  sheetTitle: 'Tiêu đề bài viết',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                    letterSpacing: -0.15,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                PressToExpandText(
                  article.summary,
                  maxLines: 2,
                  sheetTitle: 'Tóm tắt bài viết',
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.38,
                    color: PlantixTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: PressToExpandText(
                        '${_formatNewsDate(article.publishedAt)} · ${article.readMinutes} phút',
                        maxLines: 1,
                        sheetTitle: 'Ngày đăng & Thời lượng đọc',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: PlantixTheme.textMuted,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () =>
                          widget.library.toggleNewsBookmark(article.id),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          bookmarked
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          size: 19,
                          color: bookmarked
                              ? PlantixTheme.primary
                              : PlantixTheme.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
            child: SizedBox(
              width: 88,
              height: 88,
              child: _buildNewsImage(
                article.localImageAsset,
                iconSize: 26,
                fallbackIcon: Icons.article_outlined,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    final isSavedTab = _selectedCategory == 'Đã lưu';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Clay3DCard(
        borderRadius: PlantixTheme.radiusCard,
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: PlantixTheme.iconBadgeDecoration(
                fill: PlantixTheme.sageBg,
                borderColor: PlantixTheme.sageBorder,
                radius: PlantixTheme.radiusControl,
              ),
              child: Icon(
                isSavedTab
                    ? Icons.bookmark_border_rounded
                    : Icons.article_outlined,
                color: PlantixTheme.primary,
                size: 28,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              isSavedTab
                  ? 'Chưa có bài viết đã lưu'
                  : 'Không tìm thấy bài viết phù hợp',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: PlantixTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isSavedTab
                  ? 'Nhấn biểu tượng lưu ở bài viết để đọc lại sau.'
                  : 'Thử từ khóa hoặc danh mục khác.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.4,
                color: PlantixTheme.textMuted,
              ),
            ),
            if (_query.isNotEmpty || _selectedCategory != 'Tất cả') ...[
              const SizedBox(height: 16),
              Tactile3DButton(
                label: 'Xem tất cả tin tức',
                variant: TactileButtonVariant.tonal,
                compact: true,
                onPressed: () {
                  _searchController.clear();
                  setState(() {
                    _query = '';
                    _selectedCategory = 'Tất cả';
                  });
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Màn hình chi tiết bài viết Tin tức nông vụ.
class NewsDetailScreen extends StatelessWidget {
  final AgriNewsArticle article;
  final AgriLibraryController library;

  const NewsDetailScreen({
    super.key,
    required this.article,
    required this.library,
  });

  @override
  Widget build(BuildContext context) {
    final colors = _categoryColors(article.category);
    final paragraphs = article.content
        .split(RegExp(r'\n\s*\n'))
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .toList();

    return AnimatedBuilder(
      animation: library,
      builder: (context, _) {
        final bookmarked = library.isNewsBookmarked(article.id);
        return Scaffold(
          backgroundColor: PlantixTheme.surface,
          appBar: AppBar(
            backgroundColor: PlantixTheme.surface,
            title: const Text(
              'Chi tiết tin tức',
              style: TextStyle(fontSize: 18),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: Tactile3DIconButton(
                    tooltip: bookmarked ? 'Bỏ lưu' : 'Lưu bài viết',
                    size: 38,
                    iconSize: 19,
                    lipHeight: 2.5,
                    isActive: bookmarked,
                    icon: bookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    onPressed: () => library.toggleNewsBookmark(article.id),
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.zero,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: _buildNewsImage(
                  article.localImageAsset,
                  iconSize: 44,
                  fallbackIcon: Icons.agriculture_rounded,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 36),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: colors.bg,
                        borderRadius: BorderRadius.circular(
                          PlantixTheme.radiusBadge,
                        ),
                      ),
                      child: Text(
                        article.category,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: colors.fg,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    PressToExpandText(
                      article.title,
                      maxLines: null,
                      overflow: TextOverflow.visible,
                      expandOnTap: true,
                      sheetTitle: 'Tiêu đề bài viết',
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                        letterSpacing: -0.35,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        PressToExpandText(
                          article.source,
                          maxLines: null,
                          overflow: TextOverflow.visible,
                          expandOnTap: true,
                          sheetTitle: 'Nguồn tin',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: PlantixTheme.primary,
                          ),
                        ),
                        const Text(
                          '·',
                          style: TextStyle(color: PlantixTheme.textMuted),
                        ),
                        Text(
                          _formatNewsDate(article.publishedAt),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: PlantixTheme.textMuted,
                          ),
                        ),
                        const Text(
                          '·',
                          style: TextStyle(color: PlantixTheme.textMuted),
                        ),
                        Text(
                          '${article.readMinutes} phút đọc',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: PlantixTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1, color: PlantixTheme.border),
                    const SizedBox(height: 16),
                    PressToExpandText(
                      article.summary,
                      maxLines: null,
                      overflow: TextOverflow.visible,
                      expandOnTap: true,
                      sheetTitle: 'Tóm tắt bài viết',
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        height: 1.55,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    ...paragraphs.map(
                      (paragraph) => Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Text(
                          paragraph,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w400,
                            height: 1.6,
                            color: PlantixTheme.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    if (article.tags.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      const Divider(height: 1, color: PlantixTheme.border),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: article.tags
                            .map(
                              (tag) => Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: PlantixTheme.surfaceSubtle,
                                  borderRadius: BorderRadius.circular(
                                    PlantixTheme.radiusBadge,
                                  ),
                                  border: Border.all(
                                    color: PlantixTheme.border,
                                  ),
                                ),
                                child: Text(
                                  '#$tag',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: PlantixTheme.textSecondary,
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                    ],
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

Widget _buildNewsImage(
  String localImageAsset, {
  required double iconSize,
  required IconData fallbackIcon,
}) {
  Widget fallback() => Container(
        color: PlantixTheme.sageBg,
        alignment: Alignment.center,
        child: Icon(
          fallbackIcon,
          size: iconSize,
          color: PlantixTheme.primary,
        ),
      );

  if (localImageAsset.trim().isEmpty) {
    return fallback();
  }
  return Image.asset(
    localImageAsset,
    fit: BoxFit.cover,
    errorBuilder: (_, __, ___) => fallback(),
  );
}

({Color fg, Color bg}) _categoryColors(String category) {
  switch (category) {
    case 'Giá nông sản':
      return (fg: PlantixTheme.emerald, bg: PlantixTheme.emeraldTint);
    case 'Kỹ thuật mới':
      return (fg: PlantixTheme.primary, bg: PlantixTheme.primaryTint);
    case 'Cảnh báo dịch hại':
      return (fg: PlantixTheme.coral, bg: PlantixTheme.coralTint);
    case 'Thời tiết mùa vụ':
      return (fg: PlantixTheme.skyBlue, bg: PlantixTheme.skyTint);
    default:
      return (fg: PlantixTheme.primary, bg: PlantixTheme.primaryTint);
  }
}

String _formatNewsDate(String isoDate) {
  final parsed = DateTime.tryParse(isoDate);
  if (parsed == null) return isoDate;
  final day = parsed.day.toString().padLeft(2, '0');
  final month = parsed.month.toString().padLeft(2, '0');
  return '$day/$month/${parsed.year}';
}
