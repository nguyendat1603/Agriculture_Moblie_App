import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';

/// Tab 3: Cộng đồng hỏi đáp nông dân & chuyên gia.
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
          appBar: AppBar(
            title: const Text('Cộng đồng'),
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: PlantixTheme.primary,
            foregroundColor: Colors.white,
            onPressed: () => _showAskQuestionDialog(context),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text(
              'Đặt câu hỏi',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          body: Column(
            children: [
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  children: _filters.map((f) {
                    final active = f == _selectedFilter;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(f),
                        selected: active,
                        showCheckmark: false,
                        onSelected: (_) =>
                            setState(() => _selectedFilter = f),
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
              Expanded(
                child: posts.isEmpty
                    ? const Center(
                        child: Text(
                          'Chưa có câu hỏi nào trong mục này',
                          style: TextStyle(color: PlantixTheme.textSecondary),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 88),
                        itemCount: posts.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) =>
                            _buildPostCard(posts[index]),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPostCard(CommunityPostModel post) {
    return Material(
      color: PlantixTheme.surface,
      borderRadius: BorderRadius.circular(22),
      child: Ink(
        decoration: BoxDecoration(
          color: PlantixTheme.surface,
          borderRadius: BorderRadius.circular(22),
          boxShadow: PlantixTheme.cardShadow,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => _showPostDetailSheet(post.id),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 19,
                      backgroundColor: PlantixTheme.surfaceSubtle,
                      child: Text(
                        post.cropEmoji,
                        style: const TextStyle(fontSize: 18),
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
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: PlantixTheme.textPrimary,
                            ),
                          ),
                          Text(
                            '${post.location} · ${_relativeTime(post.createdAt)}',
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
                    const SizedBox(width: 8),
                    Flexible(
                      flex: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: PlantixTheme.surfaceSubtle,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          post.cropTag,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: PlantixTheme.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  post.content,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    color: PlantixTheme.textPrimary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => widget.library.toggleLikePost(post.id),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              post.likedByMe
                                  ? Icons.thumb_up_rounded
                                  : Icons.thumb_up_outlined,
                              size: 16,
                              color: post.likedByMe
                                  ? PlantixTheme.primary
                                  : PlantixTheme.textSecondary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '${post.likesCount}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: PlantixTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 16,
                          color: PlantixTheme.textSecondary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '${post.comments.length}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: PlantixTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: post.hasExpertReply
                          ? const Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Icon(
                                  Icons.verified_rounded,
                                  size: 15,
                                  color: PlantixTheme.primary,
                                ),
                                SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    'Chuyên gia đã trả lời',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: PlantixTheme.primary,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showPostDetailSheet(String postId) {
    final commentCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: AnimatedBuilder(
            animation: widget.library,
            builder: (_, __) {
              final matches = widget.library.communityPosts
                  .where((p) => p.id == postId)
                  .toList();
              if (matches.isEmpty) return const SizedBox.shrink();
              final post = matches.first;
              return Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  14,
                  20,
                  MediaQuery.of(ctx).viewInsets.bottom + 20,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: PlantixTheme.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '${post.author} · ${post.location}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: PlantixTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      post.content,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: PlantixTheme.textPrimary,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 14),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 240),
                      child: ListView(
                        shrinkWrap: true,
                        children: post.comments.map((cm) {
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: cm.isExpertAnswer
                                  ? PlantixTheme.primaryTint
                                  : PlantixTheme.surfaceSubtle,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    if (cm.isExpertAnswer) ...[
                                      const Icon(
                                        Icons.verified_rounded,
                                        size: 15,
                                        color: PlantixTheme.primary,
                                      ),
                                      const SizedBox(width: 5),
                                    ],
                                    Expanded(
                                      child: Text(
                                        cm.author,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: cm.isExpertAnswer
                                              ? PlantixTheme.primaryDark
                                              : PlantixTheme.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  cm.content,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: PlantixTheme.textPrimary,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: commentCtrl,
                            decoration: InputDecoration(
                              hintText: 'Viết bình luận...',
                              hintStyle: const TextStyle(fontSize: 13.5),
                              filled: true,
                              fillColor: PlantixTheme.surfaceSubtle,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide.none,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          style: IconButton.styleFrom(
                            backgroundColor: PlantixTheme.primary,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () {
                            final txt = commentCtrl.text.trim();
                            if (txt.isNotEmpty) {
                              widget.library.addCommentToPost(
                                postId: post.id,
                                content: txt,
                              );
                              commentCtrl.clear();
                            }
                          },
                          icon: const Icon(Icons.send_rounded, size: 18),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  void _showAskQuestionDialog(BuildContext context) {
    final textCtrl = TextEditingController();
    String? selectedCropId =
        widget.library.crops.isNotEmpty ? widget.library.crops.first.id : null;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: PlantixTheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: const Text(
            'Đặt câu hỏi mới',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selectedCropId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Cây trồng',
                ),
                items: widget.library.crops
                    .map(
                      (c) => DropdownMenuItem(
                        value: c.id,
                        child: Text(
                          '${c.emoji} ${c.nameVi}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setDialogState(() => selectedCropId = v),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: textCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Mô tả tình trạng cây trồng...',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () {
                final txt = textCtrl.text.trim();
                if (txt.isEmpty) return;
                widget.library.createCommunityPost(
                  content: txt,
                  cropId: selectedCropId,
                );
                Navigator.of(ctx).pop();
              },
              child: const Text('Đăng'),
            ),
          ],
        ),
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
