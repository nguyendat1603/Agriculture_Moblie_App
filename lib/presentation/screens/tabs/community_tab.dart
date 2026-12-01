import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/datasources/local/plantix_library_database.dart';

/// Tab 3: Cộng đồng hỏi đáp nông dân & chuyên gia (gọn gàng, thoáng mắt).
class CommunityTab extends StatefulWidget {
  const CommunityTab({super.key});

  @override
  State<CommunityTab> createState() => _CommunityTabState();
}

class _CommunityTabState extends State<CommunityTab> {
  String _selectedCropFilter = 'Tất cả';
  final Set<String> _likedPostIds = {};

  static const _filters = ['Tất cả', 'Cà chua', 'Rau xà lách', 'Dâu tây'];

  @override
  Widget build(BuildContext context) {
    final posts = PlantixLibraryDatabase.communityPosts.where((p) {
      return _selectedCropFilter == 'Tất cả' ||
          p.cropTag == _selectedCropFilter;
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
        label: const Text('Đặt câu hỏi',
            style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: _filters.map((f) {
                final active = f == _selectedCropFilter;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(f),
                    selected: active,
                    onSelected: (_) =>
                        setState(() => _selectedCropFilter = f),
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
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 88),
              itemCount: posts.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) => _buildPostCard(posts[index]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPostCard(CommunityPost post) {
    final liked = _likedPostIds.contains(post.id);

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _showPostDetailSheet(post),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: PlantixTheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: PlantixTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: post.bannerTint,
                  child: Text(post.cropEmoji,
                      style: const TextStyle(fontSize: 18)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.author,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: PlantixTheme.textPrimary,
                        ),
                      ),
                      Text(
                        '${post.location} · ${post.timeAgo}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: PlantixTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: PlantixTheme.primaryTint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    post.cropTag,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: PlantixTheme.primaryDark,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              post.question,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                color: PlantixTheme.textPrimary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    setState(() {
                      if (liked) {
                        _likedPostIds.remove(post.id);
                      } else {
                        _likedPostIds.add(post.id);
                      }
                    });
                  },
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    child: Row(
                      children: [
                        Icon(
                          liked
                              ? Icons.thumb_up_rounded
                              : Icons.thumb_up_outlined,
                          size: 16,
                          color: liked
                              ? PlantixTheme.primary
                              : PlantixTheme.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${post.likes + (liked ? 1 : 0)}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: PlantixTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Row(
                  children: [
                    const Icon(Icons.chat_bubble_outline_rounded,
                        size: 16, color: PlantixTheme.textSecondary),
                    const SizedBox(width: 4),
                    Text(
                      '${post.comments}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: PlantixTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                if (post.expertName != null)
                  const Row(
                    children: [
                      Icon(Icons.verified_rounded,
                          size: 15, color: PlantixTheme.primary),
                      SizedBox(width: 4),
                      Text(
                        'Chuyên gia đã trả lời',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: PlantixTheme.primary,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showPostDetailSheet(CommunityPost post) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PlantixTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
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
                post.question,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: PlantixTheme.textPrimary,
                  height: 1.45,
                ),
              ),
              if (post.expertReply != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: PlantixTheme.primaryTint,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.verified_rounded,
                              size: 16, color: PlantixTheme.primary),
                          const SizedBox(width: 6),
                          Text(
                            post.expertName ?? 'Chuyên gia nông học',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: PlantixTheme.primaryDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        post.expertReply!,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: PlantixTheme.textPrimary,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  void _showAskQuestionDialog(BuildContext context) {
    final textCtrl = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Đặt câu hỏi mới',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        content: TextField(
          controller: textCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Mô tả ngắn tình trạng cây của bạn...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: PlantixTheme.primary),
            onPressed: () {
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Đã gửi câu hỏi tới cộng đồng (dữ liệu mẫu).'),
                ),
              );
            },
            child: const Text('Đăng'),
          ),
        ],
      ),
    );
  }
}
