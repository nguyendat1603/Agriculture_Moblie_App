import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../core/utils/image_attachment.dart';
import '../../../core/utils/local_image_store.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../../state/community_reaction_controller.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';

/// Tab 4: Cộng đồng hỏi đáp nông dân & chuyên gia (Soft 3D Clay)
/// hỗ trợ thả 5 loại cảm xúc nông nghiệp trên cả bài chia sẻ của người khác
/// lẫn từng bình luận/câu trả lời.
class CommunityTab extends StatefulWidget {
  final AgriLibraryController library;
  final CommunityReactionController? reactionController;

  const CommunityTab({
    super.key,
    required this.library,
    this.reactionController,
  });

  @override
  State<CommunityTab> createState() => _CommunityTabState();
}

class _CommunityTabState extends State<CommunityTab> {
  String _selectedFilter = 'Tất cả';
  late final CommunityReactionController _reactions;
  late final bool _ownsReactionsController;
  final ScrollController _feedScrollController = ScrollController();
  bool _isFabCollapsed = false;
  OverlayEntry? _activePickerOverlay;
  final List<OverlayEntry> _activeParticleOverlays = [];

  static const _filters = [
    'Tất cả',
    'Chuyên gia trả lời',
    'Cà chua',
    'Rau xà lách',
    'Dâu tây',
  ];

  @override
  void initState() {
    super.initState();
    _feedScrollController.addListener(_handleFeedScroll);
    if (widget.reactionController != null) {
      _reactions = widget.reactionController!;
      _ownsReactionsController = false;
    } else {
      _reactions = CommunityReactionController();
      _ownsReactionsController = true;
    }
  }

  void _handleFeedScroll() {
    if (!_feedScrollController.hasClients) return;
    final shouldCollapse = _feedScrollController.offset > 48.0;
    if (shouldCollapse != _isFabCollapsed && mounted) {
      setState(() => _isFabCollapsed = shouldCollapse);
    }
  }

  void _selectFilter(String filter) {
    if (_selectedFilter == filter) return;
    setState(() {
      _selectedFilter = filter;
      _isFabCollapsed = false;
    });
    if (_feedScrollController.hasClients) {
      _feedScrollController.jumpTo(0);
    }
  }

  @override
  void dispose() {
    _feedScrollController.removeListener(_handleFeedScroll);
    _feedScrollController.dispose();
    _dismissReactionPicker();
    for (final entry in List<OverlayEntry>.of(_activeParticleOverlays)) {
      if (entry.mounted) {
        entry.remove();
      }
    }
    _activeParticleOverlays.clear();
    if (_ownsReactionsController) {
      _reactions.dispose();
    }
    super.dispose();
  }

  void _dismissReactionPicker() {
    final entry = _activePickerOverlay;
    _activePickerOverlay = null;
    if (entry != null && entry.mounted) {
      entry.remove();
    }
  }

  Future<void> _syncPostLibraryLike(
    CommunityPostModel post,
    CommunityReactionType? nextReaction,
  ) async {
    final shouldBeLiked = nextReaction != null;
    if (shouldBeLiked != post.likedByMe) {
      await widget.library.toggleLikePost(post.id);
    }
  }

  Future<void> _handlePostQuickToggle(
    BuildContext triggerCtx,
    CommunityPostModel post,
  ) async {
    _dismissReactionPicker();
    HapticFeedback.lightImpact();
    final origin = _centerOf(triggerCtx);
    final overlay = Overlay.maybeOf(triggerCtx, rootOverlay: true);
    final next = await _reactions.togglePostReaction(
      post.id,
      legacyLiked: post.likedByMe,
    );
    await _syncPostLibraryLike(post, next);
    if (next != null && mounted && overlay != null) {
      _spawnParticleBurst(overlay, origin, next);
    }
  }

  Future<void> _handlePostSelectReaction(
    BuildContext triggerCtx,
    CommunityPostModel post,
    CommunityReactionType reaction,
  ) async {
    _dismissReactionPicker();
    HapticFeedback.mediumImpact();
    final origin = _centerOf(triggerCtx);
    final overlay = Overlay.maybeOf(triggerCtx, rootOverlay: true);
    final next = await _reactions.selectPostReaction(
      post.id,
      reaction,
      legacyLiked: post.likedByMe,
    );
    await _syncPostLibraryLike(post, next);
    if (next != null && mounted && overlay != null) {
      _spawnParticleBurst(overlay, origin, next);
    }
  }

  Future<void> _handleCommentQuickToggle(
    BuildContext triggerCtx,
    CommunityCommentModel comment,
  ) async {
    _dismissReactionPicker();
    HapticFeedback.lightImpact();
    final origin = _centerOf(triggerCtx);
    final overlay = Overlay.maybeOf(triggerCtx, rootOverlay: true);
    final next = await _reactions.toggleCommentReaction(comment.id);
    if (next != null && mounted && overlay != null) {
      _spawnParticleBurst(overlay, origin, next);
    }
  }

  Future<void> _handleCommentSelectReaction(
    BuildContext triggerCtx,
    CommunityCommentModel comment,
    CommunityReactionType reaction,
  ) async {
    _dismissReactionPicker();
    HapticFeedback.mediumImpact();
    final origin = _centerOf(triggerCtx);
    final overlay = Overlay.maybeOf(triggerCtx, rootOverlay: true);
    final next = await _reactions.selectCommentReaction(comment.id, reaction);
    if (next != null && mounted && overlay != null) {
      _spawnParticleBurst(overlay, origin, next);
    }
  }

  Offset? _centerOf(BuildContext ctx) {
    final obj = ctx.findRenderObject();
    if (obj is RenderBox && obj.hasSize) {
      return obj.localToGlobal(Offset(obj.size.width / 2, obj.size.height / 2));
    }
    return null;
  }

  void _showReactionPicker({
    required BuildContext triggerContext,
    required CommunityReactionType? currentReaction,
    required ValueChanged<CommunityReactionType> onSelect,
  }) {
    _dismissReactionPicker();
    final overlay = Overlay.maybeOf(triggerContext, rootOverlay: true);
    if (overlay == null) return;

    final media = MediaQuery.of(triggerContext);
    final screenSize = media.size;
    final padding = media.padding;

    Rect anchorRect = Rect.fromCenter(
      center: Offset(screenSize.width / 2, screenSize.height / 2),
      width: 120,
      height: 44,
    );
    final renderObj = triggerContext.findRenderObject();
    if (renderObj is RenderBox && renderObj.hasSize) {
      final topLeft = renderObj.localToGlobal(Offset.zero);
      anchorRect = topLeft & renderObj.size;
    }

    const double horizontalMargin = 16.0;
    const double barHeight = 68.0;
    const double verticalGap = 10.0;
    final maxAllowedWidth =
        math.max(220.0, screenSize.width - horizontalMargin * 2);
    final barWidth = math.min(maxAllowedWidth, 358.0);

    final double left;
    if (screenSize.width <= barWidth + horizontalMargin * 2 + 4.0) {
      left = (screenSize.width - barWidth) / 2.0;
    } else {
      left = (anchorRect.center.dx - barWidth / 2.0)
          .clamp(
            horizontalMargin,
            math.max(horizontalMargin, screenSize.width - barWidth - horizontalMargin),
          )
          .toDouble();
    }

    final minTop = padding.top + 16.0;
    final maxTop = math.max(
      minTop,
      screenSize.height - padding.bottom - barHeight - 16.0,
    );

    double top = anchorRect.top - barHeight - verticalGap;
    bool opensAbove = true;
    if (top < padding.top + 56.0) {
      final belowTop = anchorRect.bottom + verticalGap;
      if (belowTop + barHeight <= screenSize.height - padding.bottom - 12.0) {
        top = belowTop;
        opensAbove = false;
      }
    }
    top = top.clamp(minTop, maxTop).toDouble();

    HapticFeedback.selectionClick();

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (overlayCtx) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                key: const ValueKey<String>('reaction_picker_backdrop'),
                behavior: HitTestBehavior.opaque,
                onTap: _dismissReactionPicker,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOut,
                  builder: (context, t, _) => ColoredBox(
                    color: Colors.black.withValues(alpha: 0.08 * t),
                  ),
                ),
              ),
            ),
            Positioned(
              left: left,
              top: top,
              width: barWidth,
              child: Material(
                color: Colors.transparent,
                child: _FloatingReactionBar(
                  key: const ValueKey<String>('floating_reaction_bar'),
                  opensAbove: opensAbove,
                  currentReaction: currentReaction,
                  onSelected: (type) {
                    _dismissReactionPicker();
                    onSelect(type);
                  },
                ),
              ),
            ),
          ],
        );
      },
    );

    _activePickerOverlay = entry;
    overlay.insert(entry);
  }

  void _spawnParticleBurst(
    OverlayState overlay,
    Offset? origin,
    CommunityReactionType reaction,
  ) {
    if (origin == null || !overlay.mounted) return;

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _ReactionParticleBurst(
        origin: origin,
        reaction: reaction,
        onComplete: () {
          _activeParticleOverlays.remove(entry);
          if (entry.mounted) {
            entry.remove();
          }
        },
      ),
    );
    _activeParticleOverlays.add(entry);
    overlay.insert(entry);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.library, _reactions]),
      builder: (context, _) {
        final posts = widget.library.communityPosts.where((p) {
          if (_selectedFilter == 'Tất cả') return true;
          if (_selectedFilter == 'Chuyên gia trả lời') {
            return p.hasExpertReply;
          }
          return p.cropTag == _selectedFilter;
        }).toList();

        return Scaffold(
          backgroundColor: PlantixTheme.background,
          appBar: AppBar(title: const Text('Cộng đồng')),
          floatingActionButton: _buildComposerFab(),
          body: NotificationListener<ScrollStartNotification>(
            onNotification: (_) {
              _dismissReactionPicker();
              return false;
            },
            child: Column(
              children: [
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 5,
                    ),
                    children: _filters.map((f) {
                      final active = f == _selectedFilter;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Center(
                          child: active
                              ? LiquidGlassSurface.badge(
                                  key: ValueKey<String>(
                                    'community_filter_active_$f',
                                  ),
                                  tone: LiquidGlassTone.deep,
                                  enableBlur: false,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 7,
                                  ),
                                  waveIntensity: 0.85,
                                  onTap: () => _selectFilter(f),
                                  child: Text(
                                    f,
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
                                  label: f,
                                  selected: false,
                                  compact: true,
                                  onTap: () => _selectFilter(f),
                                ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                Expanded(child: _buildBody(posts)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildComposerFab() {
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: PlantixTheme.smoothCurve,
      alignment: Alignment.centerRight,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        switchInCurve: PlantixTheme.smoothCurve,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.88, end: 1.0).animate(anim),
            alignment: Alignment.centerRight,
            child: child,
          ),
        ),
        child: _isFabCollapsed
            ? Tactile3DIconButton(
                key: const ValueKey<String>('community_fab_compact'),
                icon: Icons.edit_rounded,
                tooltip: 'Đăng bài',
                variant: TactileButtonVariant.primary,
                size: 50,
                iconSize: 22,
                circular: true,
                lipHeight: 3.5,
                onPressed: _showComposer,
              )
            : Tactile3DButton(
                key: const ValueKey<String>('community_fab_expanded'),
                label: 'Đăng bài',
                icon: Icons.edit_rounded,
                borderRadius: 20,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                onPressed: _showComposer,
              ),
      ),
    );
  }

  Widget _buildBody(List<CommunityPostModel> posts) {
    if (posts.isEmpty && !widget.library.isReady) {
      return const Center(
        child: CircularProgressIndicator(color: PlantixTheme.primary),
      );
    }
    if (posts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Clay3DCard(
            borderRadius: 24,
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: PlantixTheme.iconBadgeDecoration(
                    fill: PlantixTheme.emeraldSurface,
                    borderColor: PlantixTheme.emeraldBorder,
                    radius: 18,
                  ),
                  child: const Icon(
                    Icons.forum_outlined,
                    size: 30,
                    color: PlantixTheme.emerald,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Chưa có bài viết trong mục này',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                Tactile3DButton(
                  label: 'Đăng bài đầu tiên',
                  icon: Icons.edit_rounded,
                  compact: true,
                  onPressed: _showComposer,
                ),
              ],
            ),
          ),
        ),
      );
    }
    return ListView.separated(
      controller: _feedScrollController,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 132),
      itemCount: posts.length,
      separatorBuilder: (_, __) => const SizedBox(height: 14),
      itemBuilder: (context, i) => StaggeredFadeSlide(
        index: i,
        child: _buildPostCard(posts[i]),
      ),
    );
  }

  Widget _buildPostCard(CommunityPostModel post) {
    final summary = _reactions.summarizePost(post);
    final activeReaction = summary.myReaction;

    return Clay3DCard(
      padding: EdgeInsets.zero,
      borderRadius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _showPostDetailSheet(post.id),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(15, 14, 15, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: PlantixTheme.emeraldTint,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: PlantixTheme.emeraldBorder,
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF12261A)
                                  .withValues(alpha: 0.05),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          post.cropEmoji,
                          style: const TextStyle(fontSize: 20),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              post.author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: PlantixTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              '${post.location} · ${_relativeTime(post.createdAt)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: PlantixTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 108),
                        child: _pill(
                          post.cropTag,
                          PlantixTheme.emeraldSurface,
                          PlantixTheme.emerald,
                          borderColor: PlantixTheme.emeraldBorder,
                        ),
                      ),
                    ],
                  ),
                  if (post.content.isNotEmpty) ...[
                    const SizedBox(height: 11),
                    Text(
                      post.content,
                      maxLines: 5,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: PlantixTheme.textSecondary,
                        height: 1.44,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (post.imagesBase64.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
              child: _PhotoGrid(images: post.imagesBase64),
            ),
          if (post.hasExpertReply)
            Padding(
              padding: const EdgeInsets.fromLTRB(15, 2, 15, 6),
              child: LiquidGlassSurface.badge(
                tone: LiquidGlassTone.light,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10.5,
                  vertical: 4.5,
                ),
                waveIntensity: 0.78,
                child: Text(
                  '✓ Chuyên gia trả lời',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PlantixTheme.pillTextStyle(
                    color: PlantixTheme.primaryDark,
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 4, 15, 10),
            child: _buildPostReactionSummaryRow(post, summary),
          ),
          const Divider(height: 1, indent: 14, endIndent: 14),
          SizedBox(
            height: 48,
            child: Row(
              children: [
                Expanded(
                  flex: 12,
                  child: Builder(
                    builder: (btnCtx) => _ReactionActionCluster(
                      postId: post.id,
                      activeReaction: activeReaction,
                      onQuickTap: () => _handlePostQuickToggle(btnCtx, post),
                      onOpenPicker: () => _showReactionPicker(
                        triggerContext: btnCtx,
                        currentReaction: activeReaction,
                        onSelect: (type) =>
                            _handlePostSelectReaction(btnCtx, post, type),
                      ),
                    ),
                  ),
                ),
                Container(
                  width: 1,
                  height: 22,
                  color: PlantixTheme.border,
                ),
                Expanded(
                  flex: 10,
                  child: _TactileFeedAction(
                    icon: Icons.chat_bubble_outline_rounded,
                    label: 'Bình luận',
                    active: false,
                    onTap: () => _showPostDetailSheet(post.id),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPostReactionSummaryRow(
    CommunityPostModel post,
    CommunityReactionSummary summary,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: summary.hasAny
                  ? _ReactionSummaryPill(
                      summary: summary,
                      onTap: null,
                    )
                  : const Text(
                      'Chạm để thả cảm xúc',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: PlantixTheme.textMuted,
                      ),
                    ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => _showPostDetailSheet(post.id),
              child: SmoothMetricText(
                '${post.comments.length} bình luận',
                style: PlantixTheme.tabularValueStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: PlantixTheme.textMuted,
                ),
              ),
            ),
          ],
        ),
        if (summary.counts.isNotEmpty) ...[
          const SizedBox(height: 7),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: summary.counts.entries.take(4).map((entry) {
              final type = entry.key;
              final count = entry.value;
              final isMine = summary.myReaction == type;
              return Builder(
                builder: (pillCtx) => _ReactionCountChip(
                  type: type,
                  count: count,
                  isSelected: isMine,
                  onTap: () => _handlePostSelectReaction(pillCtx, post, type),
                ),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  Widget _pill(
    String text,
    Color bg,
    Color fg, {
    Color? borderColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: borderColor != null ? Border.all(color: borderColor) : null,
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: PlantixTheme.pillTextStyle(color: fg),
      ),
    );
  }

  // ---------------------------------------------------------------- detail

  void _showPostDetailSheet(String postId) {
    _dismissReactionPicker();
    final commentCtrl = TextEditingController();
    String? pendingImage;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) => AnimatedBuilder(
            animation: Listenable.merge([widget.library, _reactions]),
            builder: (_, __) {
              final matches = widget.library.communityPosts
                  .where((p) => p.id == postId)
                  .toList();
              if (matches.isEmpty) return const SizedBox.shrink();
              final post = matches.first;
              final postSummary = _reactions.summarizePost(post);

              return Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(ctx).viewInsets.bottom,
                ),
                child: SizedBox(
                  height: MediaQuery.of(ctx).size.height * 0.86,
                  child: Column(
                    children: [
                      const SizedBox(height: 10),
                      Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: PlantixTheme.inputBorder,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      Expanded(
                        child: NotificationListener<ScrollStartNotification>(
                          onNotification: (_) {
                            _dismissReactionPicker();
                            return false;
                          },
                          child: ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: PlantixTheme.emeraldTint,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: PlantixTheme.emeraldBorder,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      post.cropEmoji,
                                      style: const TextStyle(fontSize: 18),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${post.author} · ${post.location}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w800,
                                            color: PlantixTheme.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          _relativeTime(post.createdAt),
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w500,
                                            color: PlantixTheme.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  _pill(
                                    post.cropTag,
                                    PlantixTheme.emeraldSurface,
                                    PlantixTheme.emerald,
                                    borderColor: PlantixTheme.emeraldBorder,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (post.content.isNotEmpty)
                                Text(
                                  post.content,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w500,
                                    color: PlantixTheme.textSecondary,
                                    height: 1.45,
                                  ),
                                ),
                              if (post.imagesBase64.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                _PhotoGrid(images: post.imagesBase64),
                              ],
                              const SizedBox(height: 12),
                              // Thanh thả cảm xúc ngay trong chi tiết bài viết
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: PlantixTheme.surfaceSubtle,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: PlantixTheme.border),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildPostReactionSummaryRow(
                                      post,
                                      postSummary,
                                    ),
                                    const SizedBox(height: 8),
                                    const Divider(height: 1),
                                    const SizedBox(height: 4),
                                    SizedBox(
                                      height: 36,
                                      child: Builder(
                                        builder: (sheetBtnCtx) =>
                                            _ReactionActionCluster(
                                          postId: '${post.id}_sheet',
                                          activeReaction: postSummary.myReaction,
                                          onQuickTap: () =>
                                              _handlePostQuickToggle(
                                            sheetBtnCtx,
                                            post,
                                          ),
                                          onOpenPicker: () =>
                                              _showReactionPicker(
                                            triggerContext: sheetBtnCtx,
                                            currentReaction:
                                                postSummary.myReaction,
                                            onSelect: (type) =>
                                                _handlePostSelectReaction(
                                              sheetBtnCtx,
                                              post,
                                              type,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Divider(height: 26),
                              if (post.comments.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 24),
                                  child: Center(
                                    child: Text(
                                      'Chưa có bình luận nào',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: PlantixTheme.textMuted,
                                      ),
                                    ),
                                  ),
                                ),
                              ...post.comments.map(_commentTile),
                            ],
                          ),
                        ),
                      ),
                      if (pendingImage != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: _Thumb(
                              base64: pendingImage!,
                              onRemove: () =>
                                  setSheet(() => pendingImage = null),
                            ),
                          ),
                        ),
                      Container(
                        decoration: const BoxDecoration(
                          color: PlantixTheme.surface,
                          border: Border(
                            top: BorderSide(color: PlantixTheme.border),
                          ),
                        ),
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                        child: Row(
                          children: [
                            Tactile3DIconButton(
                              tooltip: 'Chụp ảnh',
                              size: 38,
                              iconSize: 19,
                              lipHeight: 2.5,
                              icon: Icons.photo_camera_outlined,
                              onPressed: () async {
                                final b = await pickImageBase64(
                                  ImageSource.camera,
                                );
                                if (b != null) setSheet(() => pendingImage = b);
                              },
                            ),
                            const SizedBox(width: 6),
                            Tactile3DIconButton(
                              tooltip: 'Chọn từ thư viện',
                              size: 38,
                              iconSize: 19,
                              lipHeight: 2.5,
                              icon: Icons.photo_library_outlined,
                              onPressed: () async {
                                final b = await pickImageBase64(
                                  ImageSource.gallery,
                                );
                                if (b != null) setSheet(() => pendingImage = b);
                              },
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: commentCtrl,
                                minLines: 1,
                                maxLines: 3,
                                style: const TextStyle(fontSize: 14),
                                decoration: InputDecoration(
                                  hintText: 'Viết bình luận...',
                                  filled: true,
                                  fillColor: PlantixTheme.surfaceSubtle,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    borderSide: const BorderSide(
                                      color: PlantixTheme.inputBorder,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    borderSide: const BorderSide(
                                      color: PlantixTheme.inputBorder,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    borderSide: const BorderSide(
                                      color: PlantixTheme.emeraldGlow,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Tactile3DIconButton(
                              tooltip: 'Gửi bình luận',
                              size: 40,
                              iconSize: 19,
                              lipHeight: 3.0,
                              variant: TactileButtonVariant.primary,
                              icon: Icons.send_rounded,
                              onPressed: () {
                                final txt = commentCtrl.text.trim();
                                if (txt.isEmpty && pendingImage == null) {
                                  return;
                                }
                                widget.library.addCommentToPost(
                                  postId: post.id,
                                  content: txt,
                                  imageBase64: pendingImage,
                                );
                                commentCtrl.clear();
                                setSheet(() => pendingImage = null);
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    ).whenComplete(() {
      _dismissReactionPicker();
      commentCtrl.dispose();
    });
  }

  Widget _commentTile(CommunityCommentModel cm) {
    final expert = cm.isExpertAnswer;
    final summary = _reactions.summarizeComment(cm);
    final activeReaction = summary.myReaction;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 10),
      decoration: expert
          ? PlantixTheme.sageCardDecoration(radius: 16)
          : PlantixTheme.soft3DDecoration(
              radius: 16,
              color: PlantixTheme.surfaceSubtle,
              borderColor: PlantixTheme.border,
              shadows: const [],
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (expert) ...[
                const Icon(
                  Icons.verified_rounded,
                  size: 16,
                  color: PlantixTheme.emerald,
                ),
                const SizedBox(width: 5),
              ],
              Expanded(
                child: Text(
                  cm.author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: expert
                        ? PlantixTheme.primaryDark
                        : PlantixTheme.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _relativeTime(cm.createdAt),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: PlantixTheme.textMuted,
                ),
              ),
            ],
          ),
          if (cm.content.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              cm.content,
              style: const TextStyle(
                fontSize: 14,
                color: PlantixTheme.textSecondary,
                height: 1.42,
              ),
            ),
          ],
          if (cm.imageBase64 != null) ...[
            const SizedBox(height: 8),
            _PhotoGrid(images: [cm.imageBase64!]),
          ],
          const SizedBox(height: 9),
          // Thanh thả cảm xúc cho từng bình luận/câu trả lời
          Row(
            children: [
              Builder(
                builder: (cmtBtnCtx) => _CommentReactionTrigger(
                  commentId: cm.id,
                  activeReaction: activeReaction,
                  onQuickTap: () => _handleCommentQuickToggle(cmtBtnCtx, cm),
                  onOpenPicker: () => _showReactionPicker(
                    triggerContext: cmtBtnCtx,
                    currentReaction: activeReaction,
                    onSelect: (type) =>
                        _handleCommentSelectReaction(cmtBtnCtx, cm, type),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Builder(
                builder: (pickerCtx) => Tooltip(
                  message: 'Chọn cảm xúc',
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      key: ValueKey<String>('comment_picker_${cm.id}'),
                      borderRadius: BorderRadius.circular(999),
                      onTap: () => _showReactionPicker(
                        triggerContext: pickerCtx,
                        currentReaction: activeReaction,
                        onSelect: (type) =>
                            _handleCommentSelectReaction(pickerCtx, cm, type),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: PlantixTheme.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: PlantixTheme.border),
                        ),
                        child: const Icon(
                          Icons.add_reaction_outlined,
                          size: 14.5,
                          color: PlantixTheme.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const Spacer(),
              if (summary.hasAny)
                Builder(
                  builder: (sumCtx) => _ReactionSummaryPill(
                    summary: summary,
                    compact: true,
                    onTap: () => _showReactionPicker(
                      triggerContext: sumCtx,
                      currentReaction: activeReaction,
                      onSelect: (type) =>
                          _handleCommentSelectReaction(sumCtx, cm, type),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------- composer

  void _showComposer() {
    _dismissReactionPicker();
    final textCtrl = TextEditingController();
    String? cropId =
        widget.library.crops.isNotEmpty ? widget.library.crops.first.id : null;
    final images = <String>[];

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> pick(ImageSource s) async {
            if (images.length >= 3) return;
            final b = await pickImageBase64(s);
            if (b != null && images.length < 3) setSheet(() => images.add(b));
          }

          final full = images.length >= 3;
          return Padding(
            padding:
                EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: PlantixTheme.inputBorder,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Đăng bài',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                      color: PlantixTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: cropId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Cây trồng'),
                    items: widget.library.crops
                        .map((c) => DropdownMenuItem(
                              value: c.id,
                              child: Text(
                                '${c.emoji} ${c.nameVi}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ))
                        .toList(),
                    onChanged: (v) => setSheet(() => cropId = v),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: textCtrl,
                    minLines: 3,
                    maxLines: 6,
                    style: const TextStyle(fontSize: 15),
                    decoration: const InputDecoration(
                      hintText: 'Mô tả tình trạng cây trồng...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Tactile3DButton(
                          label: 'Chụp ảnh',
                          icon: Icons.photo_camera_outlined,
                          variant: TactileButtonVariant.surface,
                          compact: true,
                          fullWidth: true,
                          enabled: !full,
                          onPressed:
                              full ? null : () => pick(ImageSource.camera),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Tactile3DButton(
                          label: 'Thư viện',
                          icon: Icons.photo_library_outlined,
                          variant: TactileButtonVariant.surface,
                          compact: true,
                          fullWidth: true,
                          enabled: !full,
                          onPressed:
                              full ? null : () => pick(ImageSource.gallery),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tối đa 3 ảnh (${images.length}/3)',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: PlantixTheme.textMuted,
                    ),
                  ),
                  if (images.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < images.length; i++)
                          _Thumb(
                            base64: images[i],
                            onRemove: () => setSheet(() => images.removeAt(i)),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  Tactile3DButton(
                    label: 'Đăng bài',
                    fullWidth: true,
                    variant: TactileButtonVariant.primary,
                    onPressed: () {
                      final txt = textCtrl.text.trim();
                      if (txt.isEmpty && images.isEmpty) return;
                      widget.library.createCommunityPost(
                        content: txt,
                        cropId: cropId,
                        imagesBase64: List<String>.of(images),
                      );
                      Navigator.of(ctx).pop();
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ).whenComplete(textCtrl.dispose);
  }

  String _relativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 2) return 'Vừa xong';
    if (diff.inMinutes < 60) return '${diff.inMinutes} phút trước';
    if (diff.inHours < 24) return '${diff.inHours} giờ trước';
    return '${diff.inDays} ngày trước';
  }
}

// =============================================================================
// Reaction UI Components
// =============================================================================

/// Nhóm nút thả cảm xúc cho bài viết: chạm nhanh để bật/tắt 👍 Hữu ích,
/// giữ lâu hoặc chạm icon cảm xúc nhỏ bên cạnh để bật thanh chọn 5 cảm xúc nổi.
class _ReactionActionCluster extends StatefulWidget {
  final String postId;
  final CommunityReactionType? activeReaction;
  final VoidCallback onQuickTap;
  final VoidCallback onOpenPicker;

  const _ReactionActionCluster({
    required this.postId,
    required this.activeReaction,
    required this.onQuickTap,
    required this.onOpenPicker,
  });

  @override
  State<_ReactionActionCluster> createState() => _ReactionActionClusterState();
}

class _ReactionActionClusterState extends State<_ReactionActionCluster> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.activeReaction;
    final fgColor = active?.accentColor ?? PlantixTheme.textSecondary;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Expanded(
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              key: ValueKey<String>('post_react_btn_${widget.postId}'),
              behavior: HitTestBehavior.opaque,
              onTapDown: (_) => setState(() => _pressed = true),
              onTapUp: (_) => setState(() => _pressed = false),
              onTapCancel: () => setState(() => _pressed = false),
              onTap: widget.onQuickTap,
              onLongPress: widget.onOpenPicker,
              child: AnimatedScale(
                scale: _pressed ? 0.92 : 1.0,
                duration: PlantixTheme.pressDuration,
                curve: PlantixTheme.smoothCurve,
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedSwitcher(
                        duration: PlantixTheme.fastSpringDuration,
                        switchInCurve: PlantixTheme.springCurve,
                        transitionBuilder: (child, anim) => ScaleTransition(
                          scale: anim,
                          child: child,
                        ),
                        child: active != null
                            ? Text(
                                active.emoji,
                                key: ValueKey<String>(active.id),
                                style: const TextStyle(fontSize: 17),
                              )
                            : const Icon(
                                Icons.thumb_up_outlined,
                                key: ValueKey<String>('none'),
                                size: 17.5,
                                color: PlantixTheme.textSecondary,
                              ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          active?.labelVi ?? 'Hữu ích',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: fgColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Tooltip(
            message: 'Chọn cảm xúc khác',
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: ValueKey<String>('post_picker_btn_${widget.postId}'),
                borderRadius: BorderRadius.circular(999),
                onTap: widget.onOpenPicker,
                child: AnimatedContainer(
                  duration: PlantixTheme.fastSpringDuration,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                  decoration: BoxDecoration(
                    color: active != null
                        ? active.tintColor
                        : PlantixTheme.surfaceSubtle,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: active != null
                          ? active.borderColor
                          : PlantixTheme.border,
                    ),
                  ),
                  child: Icon(
                    Icons.add_reaction_outlined,
                    size: 15.5,
                    color: active?.accentColor ?? PlantixTheme.textMuted,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Nút thả cảm xúc gọn gàng cho từng bình luận/câu trả lời.
class _CommentReactionTrigger extends StatefulWidget {
  final String commentId;
  final CommunityReactionType? activeReaction;
  final VoidCallback onQuickTap;
  final VoidCallback onOpenPicker;

  const _CommentReactionTrigger({
    required this.commentId,
    required this.activeReaction,
    required this.onQuickTap,
    required this.onOpenPicker,
  });

  @override
  State<_CommentReactionTrigger> createState() =>
      _CommentReactionTriggerState();
}

class _CommentReactionTriggerState extends State<_CommentReactionTrigger> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.activeReaction;

    return GestureDetector(
      key: ValueKey<String>('comment_react_btn_${widget.commentId}'),
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onQuickTap,
      onLongPress: widget.onOpenPicker,
      child: AnimatedScale(
        scale: _pressed ? 0.92 : 1.0,
        duration: PlantixTheme.pressDuration,
        curve: PlantixTheme.smoothCurve,
        child: AnimatedContainer(
          duration: PlantixTheme.fastSpringDuration,
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: active?.tintColor ?? PlantixTheme.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active?.borderColor ?? PlantixTheme.border,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (active != null)
                Text(active.emoji, style: const TextStyle(fontSize: 13))
              else
                const Icon(
                  Icons.thumb_up_outlined,
                  size: 13.5,
                  color: PlantixTheme.textSecondary,
                ),
              const SizedBox(width: 4),
              Text(
                active?.labelVi ?? 'Hữu ích',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: active?.accentColor ?? PlantixTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Viên thuốc tổng hợp Top cảm xúc (emoji xếp chồng + tổng lượt động mượt).
class _ReactionSummaryPill extends StatelessWidget {
  final CommunityReactionSummary summary;
  final bool compact;
  final VoidCallback? onTap;

  const _ReactionSummaryPill({
    required this.summary,
    this.compact = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final mine = summary.myReaction;
    final top = summary.topReactions;
    final badgeSize = compact ? 18.0 : 21.0;
    final overlap = compact ? 11.0 : 13.0;
    final stackWidth =
        top.isEmpty ? 0.0 : badgeSize + ((top.length - 1) * overlap);

    final innerRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (top.isNotEmpty) ...[
          SizedBox(
            width: stackWidth,
            height: badgeSize,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                for (int i = 0; i < top.length; i++)
                  Positioned(
                    left: i * overlap,
                    child: Container(
                      width: badgeSize,
                      height: badgeSize,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: top[i] == mine
                              ? top[i].borderColor
                              : PlantixTheme.surface,
                          width: 1.3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.07),
                            blurRadius: 3,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        top[i].emoji,
                        style: TextStyle(fontSize: compact ? 10 : 11.5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 5),
        ],
        SmoothMetricText(
          '${summary.totalCount}',
          style: PlantixTheme.tabularValueStyle(
            fontSize: compact ? 11.5 : 12.5,
            fontWeight: FontWeight.w800,
            color: mine?.accentColor ?? PlantixTheme.textSecondary,
          ),
        ),
      ],
    );

    final Widget content = mine != null
        ? ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 42),
            child: LiquidGlassSurface.badge(
              tone: LiquidGlassTone.light,
              tintColor: mine.accentColor,
              borderColor: mine.borderColor,
              enableBlur: false,
              waveIntensity: 0.75,
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 7.5 : 8.5,
                vertical: compact ? 3 : 3.5,
              ),
              child: Center(widthFactor: 1.0, child: innerRow),
            ),
          )
        : AnimatedContainer(
            duration: PlantixTheme.fastSpringDuration,
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 7 : 8,
              vertical: compact ? 3 : 3.5,
            ),
            decoration: BoxDecoration(
              color: PlantixTheme.surfaceSubtle,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: PlantixTheme.border,
                width: 1,
              ),
            ),
            child: innerRow,
          );

    if (onTap == null) {
      return Align(alignment: Alignment.centerLeft, child: content);
    }
    return GestureDetector(onTap: onTap, child: content);
  }
}

/// Viên thuốc hiển thị chi tiết số lượng của 1 cảm xúc cụ thể (chạm để thả/đổi nhanh).
class _ReactionCountChip extends StatefulWidget {
  final CommunityReactionType type;
  final int count;
  final bool isSelected;
  final VoidCallback onTap;

  const _ReactionCountChip({
    required this.type,
    required this.count,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_ReactionCountChip> createState() => _ReactionCountChipState();
}

class _ReactionCountChipState extends State<_ReactionCountChip> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.isSelected;
    final rowContent = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(widget.type.emoji, style: const TextStyle(fontSize: 12)),
        const SizedBox(width: 4),
        SmoothMetricText(
          '${widget.count}',
          style: PlantixTheme.tabularValueStyle(
            fontSize: 11.5,
            fontWeight: active ? FontWeight.w800 : FontWeight.w700,
            color: active
                ? widget.type.accentColor
                : PlantixTheme.textSecondary,
          ),
        ),
      ],
    );

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.90 : 1.0,
        duration: PlantixTheme.pressDuration,
        curve: PlantixTheme.smoothCurve,
        child: active
            ? ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 42),
                child: LiquidGlassSurface.badge(
                  tone: LiquidGlassTone.light,
                  tintColor: widget.type.accentColor,
                  borderColor: widget.type.borderColor,
                  enableBlur: false,
                  waveIntensity: 0.75,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8.5,
                    vertical: 3.5,
                  ),
                  child: Center(widthFactor: 1.0, child: rowContent),
                ),
              )
            : AnimatedContainer(
                duration: PlantixTheme.fastSpringDuration,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3.5,
                ),
                decoration: BoxDecoration(
                  color: PlantixTheme.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: PlantixTheme.border,
                    width: 1.0,
                  ),
                ),
                child: rowContent,
              ),
      ),
    );
  }
}

/// Thanh chọn 5 cảm xúc nông nghiệp nổi có hiệu ứng bật nảy lò xo (spring bounce),
/// bề mặt kính lỏng trong suốt dạng viên thuốc & nhãn tiếng Việt trực quan.
class _FloatingReactionBar extends StatefulWidget {
  final CommunityReactionType? currentReaction;
  final ValueChanged<CommunityReactionType> onSelected;
  final bool opensAbove;

  const _FloatingReactionBar({
    super.key,
    required this.currentReaction,
    required this.onSelected,
    this.opensAbove = true,
  });

  @override
  State<_FloatingReactionBar> createState() => _FloatingReactionBarState();
}

class _FloatingReactionBarState extends State<_FloatingReactionBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  CommunityReactionType? _highlighted;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final containerCurve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutBack,
    );

    return FadeTransition(
      opacity: CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
      ),
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.84, end: 1.0).animate(containerCurve),
        alignment:
            widget.opensAbove ? Alignment.bottomCenter : Alignment.topCenter,
        child: LiquidGlassSurface(
          borderRadius: 999,
          tone: LiquidGlassTone.light,
          elevated: true,
          enableBlur: false,
          showWaves: true,
          showBubbles: false,
          waveIntensity: 0.72,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          borderColor: PlantixTheme.liquidGreenBorder.withValues(alpha: 0.92),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFAFFFFFF),
              Color(0xF5ECFBF2),
              Color(0xF2E2F7EB),
            ],
            stops: [0.0, 0.52, 1.0],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (int i = 0; i < CommunityReactionType.values.length; i++)
                Expanded(
                  child: _buildReactionOption(
                    CommunityReactionType.values[i],
                    i,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReactionOption(CommunityReactionType type, int index) {
    final isSelected = widget.currentReaction == type;
    final isHovered = _highlighted == type;
    final start = (index * 0.08).clamp(0.0, 0.4);
    final end = (start + 0.6).clamp(0.2, 1.0);
    final itemAnim = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, end, curve: Curves.easeOutBack),
    );

    return AnimatedBuilder(
      animation: itemAnim,
      builder: (context, child) {
        final rawT = itemAnim.value.clamp(0.0, 1.25);
        final scale = (0.55 + 0.45 * rawT).clamp(0.55, 1.15);
        return Transform.translate(
          offset: Offset(0, (1.0 - rawT.clamp(0.0, 1.0)) * 10.0),
          child: Transform.scale(scale: scale, child: child),
        );
      },
      child: Tooltip(
        message: type.labelVi,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _highlighted = type),
          onExit: (_) {
            if (_highlighted == type) {
              setState(() => _highlighted = null);
            }
          },
          child: GestureDetector(
            key: ValueKey<String>('reaction_option_${type.id}'),
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => setState(() => _highlighted = type),
            onTapCancel: () => setState(() => _highlighted = null),
            onTap: () => widget.onSelected(type),
            child: AnimatedContainer(
              duration: PlantixTheme.fastSpringDuration,
              curve: PlantixTheme.springCurve,
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
              decoration: BoxDecoration(
                color: (isSelected || isHovered)
                    ? type.tintColor
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected
                      ? type.borderColor
                      : Colors.transparent,
                  width: 1,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedScale(
                    scale: isHovered ? 1.28 : (isSelected ? 1.12 : 1.0),
                    duration: PlantixTheme.fastSpringDuration,
                    curve: PlantixTheme.springCurve,
                    child: Text(
                      type.emoji,
                      style: const TextStyle(fontSize: 22),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    type.labelVi,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight:
                          isSelected ? FontWeight.w800 : FontWeight.w700,
                      color: isSelected
                          ? type.accentColor
                          : PlantixTheme.textSecondary,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Hiệu ứng hạt emoji mini bay bật lên mượt mà khi thả cảm xúc.
class _ReactionParticleBurst extends StatefulWidget {
  final Offset origin;
  final CommunityReactionType reaction;
  final VoidCallback onComplete;

  const _ReactionParticleBurst({
    required this.origin,
    required this.reaction,
    required this.onComplete,
  });

  @override
  State<_ReactionParticleBurst> createState() => _ReactionParticleBurstState();
}

class _ReactionParticleBurstState extends State<_ReactionParticleBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  static const List<({double dx, double dy, double scale, double spin})>
      _particles = [
    (dx: -34, dy: -56, scale: 0.92, spin: -0.22),
    (dx: -16, dy: -74, scale: 1.12, spin: -0.10),
    (dx: 4, dy: -82, scale: 1.20, spin: 0.06),
    (dx: 24, dy: -68, scale: 1.02, spin: 0.16),
    (dx: 38, dy: -48, scale: 0.86, spin: 0.24),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 660),
    )
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onComplete();
        }
      })
      ..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value;
          final easeOut = Curves.easeOutCubic.transform(t);
          final opacity = t < 0.2
              ? (t / 0.2)
              : (1.0 - ((t - 0.2) / 0.8)).clamp(0.0, 1.0);

          return Stack(
            children: [
              for (int i = 0; i < _particles.length; i++)
                Positioned(
                  left: widget.origin.dx + (_particles[i].dx * easeOut) - 10,
                  top: widget.origin.dy +
                      (_particles[i].dy * easeOut) +
                      (14.0 * t * t) -
                      10,
                  child: Opacity(
                    opacity: opacity,
                    child: Transform.rotate(
                      angle: _particles[i].spin * easeOut,
                      child: Transform.scale(
                        scale: (_particles[i].scale *
                                (0.55 + 0.65 * math.sin(t * math.pi * 0.78)))
                            .clamp(0.4, 1.35),
                        child: Text(
                          widget.reaction.emoji,
                          style: const TextStyle(
                            fontSize: 16,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _TactileFeedAction extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _TactileFeedAction({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  State<_TactileFeedAction> createState() => _TactileFeedActionState();
}

class _TactileFeedActionState extends State<_TactileFeedAction> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final color =
        widget.active ? PlantixTheme.primary : PlantixTheme.textSecondary;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          HapticFeedback.selectionClick();
          setState(() => _pressed = true);
        },
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.92 : 1.0,
          duration: PlantixTheme.pressDuration,
          curve: PlantixTheme.smoothCurve,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedScale(
                  scale: widget.active ? 1.12 : 1.0,
                  duration: PlantixTheme.fastSpringDuration,
                  curve: PlantixTheme.springCurve,
                  child: Icon(widget.icon, size: 18, color: color),
                ),
                const SizedBox(width: 6),
                Text(
                  widget.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget _memImage(String refOrBase64, {BoxFit fit = BoxFit.cover}) {
  final bytes = readImageRefBytesSync(refOrBase64);
  if (bytes == null || bytes.isEmpty) {
    return const ColoredBox(
      color: PlantixTheme.surfaceMuted,
      child: Center(child: Icon(Icons.broken_image_outlined)),
    );
  }
  return Image.memory(
    bytes,
    fit: fit,
    gaplessPlayback: true,
    errorBuilder: (_, __, ___) => const ColoredBox(
      color: PlantixTheme.surfaceMuted,
      child: Center(child: Icon(Icons.broken_image_outlined)),
    ),
  );
}

class _Thumb extends StatelessWidget {
  final String base64;
  final VoidCallback onRemove;
  const _Thumb({required this.base64, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 84,
      height: 84,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: _memImage(base64),
            ),
          ),
          Positioned(
            top: 3,
            right: 3,
            child: GestureDetector(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.close, size: 15, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoGrid extends StatelessWidget {
  final List<String> images;
  const _PhotoGrid({required this.images});

  void _open(BuildContext context, int index) {
    Navigator.of(context).push(
      SmoothPageRoute<void>(
        builder: (_) => _PhotoViewer(images: images, initial: index),
      ),
    );
  }

  Widget _tile(BuildContext context, int i) {
    return GestureDetector(
      onTap: () => _open(context, i),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox.expand(child: _memImage(images[i])),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = images.length > 3 ? 3 : images.length;
    if (n == 0) return const SizedBox.shrink();
    if (n == 1) {
      return AspectRatio(aspectRatio: 4 / 3, child: _tile(context, 0));
    }
    if (n == 2) {
      return AspectRatio(
        aspectRatio: 2,
        child: Row(
          children: [
            Expanded(child: _tile(context, 0)),
            const SizedBox(width: 6),
            Expanded(child: _tile(context, 1)),
          ],
        ),
      );
    }
    return AspectRatio(
      aspectRatio: 1.6,
      child: Row(
        children: [
          Expanded(flex: 3, child: _tile(context, 0)),
          const SizedBox(width: 6),
          Expanded(
            flex: 2,
            child: Column(
              children: [
                Expanded(child: _tile(context, 1)),
                const SizedBox(height: 6),
                Expanded(child: _tile(context, 2)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PhotoViewer extends StatelessWidget {
  final List<String> images;
  final int initial;
  const _PhotoViewer({required this.images, required this.initial});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: PageView.builder(
        controller: PageController(initialPage: initial),
        itemCount: images.length,
        itemBuilder: (_, i) => InteractiveViewer(
          minScale: 1,
          maxScale: 5,
          child: Center(child: _memImage(images[i], fit: BoxFit.contain)),
        ),
      ),
    );
  }
}
