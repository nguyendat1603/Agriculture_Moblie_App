import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../core/utils/image_attachment.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';

/// Tab 3: Cộng đồng hỏi đáp nông dân & chuyên gia (Enfarm × AgroLib Fusion).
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
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: PlantixTheme.primary,
            foregroundColor: Colors.white,
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            onPressed: _showComposer,
            icon: const Icon(Icons.edit_outlined, size: 20),
            label: const Text(
              'Đăng bài',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
            ),
          ),
          body: Column(
            children: [
              Container(
                height: 52,
                decoration: const BoxDecoration(
                  color: PlantixTheme.surface,
                  border: Border(
                    bottom: BorderSide(color: PlantixTheme.border, width: 1),
                  ),
                ),
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  children: _filters.map((f) {
                    final active = f == _selectedFilter;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(f),
                        selected: active,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _selectedFilter = f),
                        selectedColor: PlantixTheme.emerald,
                        backgroundColor: PlantixTheme.surfaceSubtle,
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: active
                              ? Colors.white
                              : PlantixTheme.textSecondary,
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
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: PlantixTheme.iconBadgeDecoration(
                  fill: PlantixTheme.emeraldSurface,
                  borderColor: PlantixTheme.emeraldBorder,
                  radius: 20,
                ),
                child: const Icon(
                  Icons.forum_outlined,
                  size: 32,
                  color: PlantixTheme.emerald,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Chưa có bài viết nào trong mục này',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: PlantixTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _showComposer,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Đăng bài đầu tiên'),
              ),
            ],
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.only(top: 8, bottom: 96),
      itemCount: posts.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) => _buildPostCard(posts[i]),
    );
  }

  Widget _buildPostCard(CommunityPostModel post) {
    return Material(
      color: PlantixTheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => _showPostDetailSheet(post.id),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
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
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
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
                    const SizedBox(height: 12),
                    Text(
                      post.content,
                      maxLines: 5,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w500,
                        color: PlantixTheme.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (post.imagesBase64.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
              child: _PhotoGrid(images: post.imagesBase64),
            ),
          if (post.hasExpertReply)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
              child: _pill(
                '✓ Chuyên gia đã trả lời',
                PlantixTheme.emeraldTint,
                PlantixTheme.primaryDark,
                borderColor: PlantixTheme.emeraldBorder,
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Row(
              children: [
                const Icon(
                  Icons.thumb_up_rounded,
                  size: 13.5,
                  color: PlantixTheme.emerald,
                ),
                const SizedBox(width: 5),
                Text(
                  '${post.likesCount}',
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: PlantixTheme.textMuted,
                  ),
                ),
                const Spacer(),
                Text(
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
          const Divider(height: 1, indent: 16, endIndent: 16),
          SizedBox(
            height: 44,
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => widget.library.toggleLikePost(post.id),
                    child: Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            post.likedByMe
                                ? Icons.thumb_up_rounded
                                : Icons.thumb_up_outlined,
                            size: 18,
                            color: post.likedByMe
                                ? PlantixTheme.emerald
                                : PlantixTheme.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Thích',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: post.likedByMe
                                  ? PlantixTheme.emerald
                                  : PlantixTheme.textSecondary,
                            ),
                          ),
                        ],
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
                  child: InkWell(
                    onTap: () => _showPostDetailSheet(post.id),
                    child: const Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                            color: PlantixTheme.textSecondary,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Bình luận',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: PlantixTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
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
                                      fontWeight: FontWeight.w700,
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
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                  color: PlantixTheme.textSecondary,
                                  height: 1.45,
                                ),
                              ),
                            if (post.imagesBase64.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              _PhotoGrid(images: post.imagesBase64),
                            ],
                            const Divider(height: 28),
                            if (post.comments.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 24),
                                child: Center(
                                  child: Text(
                                    'Chưa có bình luận. Hãy là người đầu tiên!',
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
                        padding: const EdgeInsets.fromLTRB(8, 8, 10, 10),
                        child: Row(
                          children: [
                            IconButton(
                              tooltip: 'Chụp ảnh',
                              color: PlantixTheme.textSecondary,
                              onPressed: () async {
                                final b = await pickImageBase64(
                                  ImageSource.camera,
                                );
                                if (b != null) setSheet(() => pendingImage = b);
                              },
                              icon: const Icon(Icons.photo_camera_outlined),
                            ),
                            IconButton(
                              tooltip: 'Chọn từ thư viện',
                              color: PlantixTheme.textSecondary,
                              onPressed: () async {
                                final b = await pickImageBase64(
                                  ImageSource.gallery,
                                );
                                if (b != null) setSheet(() => pendingImage = b);
                              },
                              icon: const Icon(Icons.photo_library_outlined),
                            ),
                            Expanded(
                              child: TextField(
                                controller: commentCtrl,
                                minLines: 1,
                                maxLines: 3,
                                style: const TextStyle(fontSize: 14.5),
                                decoration: InputDecoration(
                                  hintText: 'Viết bình luận...',
                                  filled: true,
                                  fillColor: PlantixTheme.surfaceSubtle,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(20),
                                    borderSide: const BorderSide(
                                      color: PlantixTheme.inputBorder,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(20),
                                    borderSide: const BorderSide(
                                      color: PlantixTheme.inputBorder,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(20),
                                    borderSide: const BorderSide(
                                      color: PlantixTheme.emerald,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton.filled(
                              style: IconButton.styleFrom(
                                backgroundColor: PlantixTheme.primary,
                                foregroundColor: Colors.white,
                              ),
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
                              icon: const Icon(Icons.send_rounded, size: 19),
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
      decoration: BoxDecoration(
        color: expert ? PlantixTheme.emeraldSurface : PlantixTheme.surfaceSubtle,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: expert ? PlantixTheme.emeraldBorder : PlantixTheme.border,
        ),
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
                    fontWeight: FontWeight.w700,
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
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 46),
                          ),
                          onPressed:
                              full ? null : () => pick(ImageSource.camera),
                          icon: const Icon(
                            Icons.photo_camera_outlined,
                            size: 19,
                          ),
                          label: const Text(
                            'Chụp ảnh',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 46),
                          ),
                          onPressed:
                              full ? null : () => pick(ImageSource.gallery),
                          icon: const Icon(
                            Icons.photo_library_outlined,
                            size: 19,
                          ),
                          label: const Text(
                            'Thư viện',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Chọn từ thư viện · tối đa 3 ảnh (${images.length}/3)',
                    style: const TextStyle(
                      fontSize: 12,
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
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 50),
                      ),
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
                      child: const Text(
                        'Đăng',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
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
              borderRadius: BorderRadius.circular(12),
              child: _memImage(base64),
            ),
          ),
          Positioned(
            top: 2,
            right: 2,
            child: InkWell(
              onTap: onRemove,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.close, size: 16, color: Colors.white),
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
      MaterialPageRoute<void>(
        fullscreenDialog: true,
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
