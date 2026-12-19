import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../core/utils/vietnamese_text.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';

/// Màn hình Tin tức nông vụ theo phong cách biên tập Enfarm Editorial.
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
      MaterialPageRoute<void>(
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
            title: const Text('Tin tức nông vụ'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              // 1. Clean Search Bar
              TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Tìm tin nông vụ, giá nông sản, kỹ thuật...',
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: PlantixTheme.textMuted,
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
                  fillColor: PlantixTheme.surface,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // 2. Horizontal Category Pills
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final category = _categories[index];
                    final selected = _selectedCategory == category;
                    return InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => setState(() => _selectedCategory = category),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? PlantixTheme.primary
                              : PlantixTheme.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: selected
                                ? PlantixTheme.primary
                                : PlantixTheme.border,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          category,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? Colors.white
                                : PlantixTheme.textSecondary,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 16),

              if (heroArticle == null)
                _buildEmptyState()
              else ...[
                // 3. Featured Hero News Card
                _buildHeroCard(heroArticle),

                if (remainingArticles.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const Text(
                    'Tin mới cập nhật',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: PlantixTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  // 4. Flat Editorial List separated by hairline dividers
                  ...List.generate(remainingArticles.length, (index) {
                    final article = remainingArticles[index];
                    return Column(
                      children: [
                        _buildEditorialRow(article),
                        if (index < remainingArticles.length - 1)
                          const Divider(
                            height: 1,
                            color: PlantixTheme.border,
                          ),
                      ],
                    );
                  }),
                ],
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeroCard(AgriNewsArticle article) {
    final bookmarked = widget.library.isNewsBookmarked(article.id);
    final colors = _categoryColors(article.category);

    return Material(
      color: PlantixTheme.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openDetail(article),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: PlantixTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image.asset(
                      article.localImageAsset,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: PlantixTheme.sageBg,
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.agriculture_rounded,
                          size: 40,
                          color: PlantixTheme.primary,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: colors.bg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        article.category,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: colors.fg,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      article.title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                        letterSpacing: -0.25,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      article.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 1.45,
                        color: PlantixTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${article.source} · ${article.readMinutes} phút đọc',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: PlantixTheme.textMuted,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: bookmarked ? 'Bỏ lưu' : 'Lưu bài viết',
                          visualDensity: VisualDensity.compact,
                          onPressed: () =>
                              widget.library.toggleNewsBookmark(article.id),
                          icon: Icon(
                            bookmarked
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            size: 21,
                            color: bookmarked
                                ? PlantixTheme.primary
                                : PlantixTheme.textMuted,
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
      ),
    );
  }

  Widget _buildEditorialRow(AgriNewsArticle article) {
    final bookmarked = widget.library.isNewsBookmarked(article.id);
    final colors = _categoryColors(article.category);

    return InkWell(
      onTap: () => _openDetail(article),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    article.category.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                      color: colors.fg,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    article.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      height: 1.3,
                      letterSpacing: -0.15,
                      color: PlantixTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    article.summary,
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
                      Expanded(
                        child: Text(
                          '${_formatNewsDate(article.publishedAt)} · ${article.readMinutes} phút đọc',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: PlantixTheme.textMuted,
                          ),
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(999),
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
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 92,
                height: 92,
                child: Image.asset(
                  article.localImageAsset,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: PlantixTheme.sageBg,
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.article_outlined,
                      color: PlantixTheme.primary,
                      size: 26,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final isSavedTab = _selectedCategory == 'Đã lưu';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: PlantixTheme.iconBadgeDecoration(
              fill: PlantixTheme.sageBg,
              borderColor: PlantixTheme.sageBorder,
              radius: 16,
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
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: PlantixTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isSavedTab
                ? 'Nhấn biểu tượng đánh dấu ở bài viết để đọc lại khi cần.'
                : 'Thử đổi từ khóa hoặc chọn danh mục khác để xem thêm tin nông vụ.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.45,
              color: PlantixTheme.textMuted,
            ),
          ),
          if (_query.isNotEmpty || _selectedCategory != 'Tất cả') ...[
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () {
                _searchController.clear();
                setState(() {
                  _query = '';
                  _selectedCategory = 'Tất cả';
                });
              },
              child: const Text('Xem tất cả tin tức'),
            ),
          ],
        ],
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
                padding: const EdgeInsets.only(right: 8),
                child: IconButton(
                  tooltip: bookmarked ? 'Bỏ lưu' : 'Lưu bài viết',
                  onPressed: () => library.toggleNewsBookmark(article.id),
                  icon: Icon(
                    bookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    color: bookmarked
                        ? PlantixTheme.primary
                        : PlantixTheme.textSecondary,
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
                child: Image.asset(
                  article.localImageAsset,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: PlantixTheme.sageBg,
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.agriculture_rounded,
                      size: 44,
                      color: PlantixTheme.primary,
                    ),
                  ),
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
                        borderRadius: BorderRadius.circular(999),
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
                    Text(
                      article.title,
                      style: const TextStyle(
                        fontSize: 22,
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
                        Text(
                          article.source,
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
                    Text(
                      article.summary,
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
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: PlantixTheme.border,
                                  ),
                                ),
                                child: Text(
                                  '#$tag',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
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
