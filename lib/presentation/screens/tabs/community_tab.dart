import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../core/utils/image_attachment.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';

/// Tab 4: Cộng đồng hỏi đáp nông dân & chuyên gia (Soft 3D Clay).
class CommunityTab extends StatefulWidget {
  final AgriLibraryController library;

  const CommunityTab({
    super.key,
    required this.library,
  });

  @override
  State<CommunityTab> createState() => _CommunityTabState();
}

class _CommunityTabState extends State<CommunityTab> {
  String _selectedFilter = 'Tất cả';

  static const _filters = [
    'Tất cả',
    'Chuyên gia trả lời',
    'Cà chua',
    'Rau xà lách',
    'Dâu tây',
  ];

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.library,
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
          floatingActionButton: Tactile3DButton(
            label: 'Đăng bài',
            icon: Icons.edit_rounded,
            borderRadius: 18,
            onPressed: _showComposer,
          ),
          body: Column(
            children: [
              SizedBox(
                height: 46,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  children: _filters.map((f) {
                    final active = f == _selectedFilter;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Tactile3DPillChip(
                        label: f,
                        selected: active,
                        compact: true,
                        onTap: () => setState(() => _selectedFilter = f),
                      ),
                    );
                  }).toList(),
                ),
              ),
              Expanded(child: _buildBody(posts)),
            ],
          ),
        );
      },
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
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      itemCount: posts.length,
      separatorBuilder: (_, __) => const SizedBox(height: 14),
      itemBuilder: (context, i) => StaggeredFadeSlide(
        index: i,
        child: _buildPostCard(posts[i]),
      ),
    );
  }

  Widget _buildPostCard(CommunityPostModel post) {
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
              child: _pill(
                '✓ Chuyên gia trả lời',
                PlantixTheme.emeraldTint,
                PlantixTheme.primaryDark,
                borderColor: PlantixTheme.emeraldBorder,
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 4, 15, 10),
            child: Row(
              children: [
                const Icon(
                  Icons.thumb_up_rounded,
                  size: 13.5,
                  color: PlantixTheme.emerald,
                ),
                const SizedBox(width: 5),
                SmoothMetricText(
                  '${post.likesCount}',
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: PlantixTheme.textMuted,
                  ),
                ),
                const Spacer(),
                SmoothMetricText(
                  '${post.comments.length} bình luận',
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: PlantixTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, indent: 14, endIndent: 14),
          SizedBox(
            height: 46,
            child: Row(
              children: [
                Expanded(
                  child: _TactileFeedAction(
                    icon: post.likedByMe
                        ? Icons.thumb_up_rounded
                        : Icons.thumb_up_outlined,
                    label: 'Thích',
                    active: post.likedByMe,
                    onTap: () => widget.library.toggleLikePost(post.id),
                  ),
                ),
                Container(
                  width: 1,
                  height: 22,
                  color: PlantixTheme.border,
                ),
                Expanded(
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
    final commentCtrl = TextEditingController();
    String? pendingImage;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) => AnimatedBuilder(
            animation: widget.library,
            builder: (_, __) {
              final matches = widget.library.communityPosts
                  .where((p) => p.id == postId)
                  .toList();
              if (matches.isEmpty) return const SizedBox.shrink();
              final post = matches.first;
              return Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(ctx).viewInsets.bottom,
                ),
                child: SizedBox(
                  height: MediaQuery.of(ctx).size.height * 0.85,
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
                                  child: Text(
                                    '${post.author} · ${post.location}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: PlantixTheme.textPrimary,
                                    ),
                                  ),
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
    );
  }

  Widget _commentTile(CommunityCommentModel cm) {
    final expert = cm.isExpertAnswer;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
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
        ],
      ),
    );
  }

  // -------------------------------------------------------------- composer

  void _showComposer() {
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
    );
  }

  String _relativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 2) return 'Vừa xong';
    if (diff.inMinutes < 60) return '${diff.inMinutes} phút trước';
    if (diff.inHours < 24) return '${diff.inHours} giờ trước';
    return '${diff.inDays} ngày trước';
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
                    fontSize: 13.5,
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

Widget _memImage(String b64, {BoxFit fit = BoxFit.cover}) {
  Uint8List bytes;
  try {
    bytes = base64Decode(b64);
  } catch (_) {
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
