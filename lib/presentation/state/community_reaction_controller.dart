import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/plantix_theme.dart';
import '../../data/models/agri_models.dart';

/// 5 loại cảm xúc cộng đồng nông nghiệp chuẩn Mầm Xanh.
enum CommunityReactionType {
  useful(
    id: 'useful',
    emoji: '👍',
    labelVi: 'Hữu ích',
    accentColor: PlantixTheme.primary,
    tintColor: PlantixTheme.emeraldTint,
    borderColor: PlantixTheme.emeraldBorder,
  ),
  love(
    id: 'love',
    emoji: '❤️',
    labelVi: 'Yêu thích',
    accentColor: Color(0xFFD93848),
    tintColor: Color(0xFFFEEFF1),
    borderColor: Color(0xFFF6C4CB),
  ),
  fresh(
    id: 'fresh',
    emoji: '🌿',
    labelVi: 'Tuyệt vời',
    accentColor: PlantixTheme.emeraldGlow,
    tintColor: Color(0xFFEAF7EF),
    borderColor: Color(0xFFBFE5CE),
  ),
  insight(
    id: 'insight',
    emoji: '💡',
    labelVi: 'Học hỏi',
    accentColor: PlantixTheme.amber,
    tintColor: PlantixTheme.amberTint,
    borderColor: Color(0xFFF2D29B),
  ),
  care(
    id: 'care',
    emoji: '💧',
    labelVi: 'Đồng cảm',
    accentColor: PlantixTheme.skyBlue,
    tintColor: PlantixTheme.skyTint,
    borderColor: Color(0xFFC4DAFB),
  );

  final String id;
  final String emoji;
  final String labelVi;
  final Color accentColor;
  final Color tintColor;
  final Color borderColor;

  const CommunityReactionType({
    required this.id,
    required this.emoji,
    required this.labelVi,
    required this.accentColor,
    required this.tintColor,
    required this.borderColor,
  });

  static CommunityReactionType? fromId(String? rawId) {
    if (rawId == null || rawId.isEmpty) return null;
    for (final item in values) {
      if (item.id == rawId) return item;
    }
    return null;
  }
}

/// Tổng hợp số lượng cảm xúc và trạng thái của người dùng trên 1 bài viết hoặc bình luận.
class CommunityReactionSummary {
  final Map<CommunityReactionType, int> counts;
  final int totalCount;
  final List<CommunityReactionType> topReactions;
  final CommunityReactionType? myReaction;

  const CommunityReactionSummary({
    required this.counts,
    required this.totalCount,
    required this.topReactions,
    required this.myReaction,
  });

  bool get hasAny => totalCount > 0;
}

/// Bộ điều khiển quản lý & lưu bền vững cảm xúc (react) trên cả bài chia sẻ của
/// người khác lẫn từng bình luận/câu trả lời bằng `SharedPreferences`
/// (không làm thay đổi cấu trúc model trong `agri_models.dart`).
class CommunityReactionController extends ChangeNotifier {
  static const String storageKey = 'agro_community_reactions_v1';

  final Map<String, CommunityReactionType> _postReactions = {};
  final Set<String> _explicitlyClearedPostIds = {};
  final Map<String, CommunityReactionType> _commentReactions = {};

  bool _isReady = false;
  bool _disposed = false;
  late final Future<void> _loadFuture;

  CommunityReactionController() {
    _loadFuture = _loadFromPrefs();
  }

  bool get isReady => _isReady;

  /// Chờ nạp xong dữ liệu từ `SharedPreferences` (hữu ích cho test & khởi tạo).
  Future<void> get ready => _loadFuture;

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final postsRaw = decoded['posts'];
          if (postsRaw is Map<dynamic, dynamic>) {
            postsRaw.forEach((key, val) {
              final id = key.toString();
              if (val == null || val == '') {
                _explicitlyClearedPostIds.add(id);
              } else {
                final type = CommunityReactionType.fromId(val.toString());
                if (type != null) {
                  _postReactions[id] = type;
                }
              }
            });
          }
          final commentsRaw = decoded['comments'];
          if (commentsRaw is Map<dynamic, dynamic>) {
            commentsRaw.forEach((key, val) {
              final type = CommunityReactionType.fromId(val?.toString());
              if (type != null) {
                _commentReactions[key.toString()] = type;
              }
            });
          }
        }
      }
    } catch (_) {
      // Bỏ qua dữ liệu hỏng trong SharedPreferences và khởi tạo sạch.
    } finally {
      _isReady = true;
      _safeNotify();
    }
  }

  Future<void> _persistToPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final postsMap = <String, String?>{
        for (final entry in _postReactions.entries) entry.key: entry.value.id,
        for (final clearedId in _explicitlyClearedPostIds) clearedId: null,
      };
      final commentsMap = <String, String>{
        for (final entry in _commentReactions.entries)
          entry.key: entry.value.id,
      };
      await prefs.setString(
        storageKey,
        jsonEncode({
          'posts': postsMap,
          'comments': commentsMap,
        }),
      );
    } catch (_) {
      // Không để lỗi lưu đĩa làm gián đoạn thao tác UI.
    }
  }

  /// Cảm xúc hiện tại của người dùng trên 1 bài viết (tương thích ngược với `likedByMe`).
  CommunityReactionType? reactionForPost(
    String postId, {
    bool legacyLiked = false,
  }) {
    final stored = _postReactions[postId];
    if (stored != null) return stored;
    if (_explicitlyClearedPostIds.contains(postId)) return null;
    if (legacyLiked) return CommunityReactionType.useful;
    return null;
  }

  /// Cảm xúc hiện tại của người dùng trên 1 bình luận/câu trả lời.
  CommunityReactionType? reactionForComment(String commentId) {
    return _commentReactions[commentId];
  }

  /// Đặt, đổi hoặc gỡ cảm xúc trên bài viết.
  /// Nếu chọn đúng loại đang thả thì tự động gỡ (trả về `null`).
  Future<CommunityReactionType?> selectPostReaction(
    String postId,
    CommunityReactionType reaction, {
    bool legacyLiked = false,
  }) async {
    final current = reactionForPost(postId, legacyLiked: legacyLiked);
    if (current == reaction) {
      return setPostReaction(postId, null);
    }
    return setPostReaction(postId, reaction);
  }

  /// Bật/tắt nhanh cảm xúc mặc định (👍 Hữu ích) khi chạm 1 lần vào nút thả cảm xúc.
  Future<CommunityReactionType?> togglePostReaction(
    String postId, {
    CommunityReactionType defaultReaction = CommunityReactionType.useful,
    bool legacyLiked = false,
  }) async {
    final current = reactionForPost(postId, legacyLiked: legacyLiked);
    if (current != null) {
      return setPostReaction(postId, null);
    }
    return setPostReaction(postId, defaultReaction);
  }

  /// Ghi trực tiếp trạng thái cảm xúc của bài viết (`null` để gỡ).
  Future<CommunityReactionType?> setPostReaction(
    String postId,
    CommunityReactionType? reaction,
  ) async {
    if (reaction == null) {
      _postReactions.remove(postId);
      _explicitlyClearedPostIds.add(postId);
    } else {
      _explicitlyClearedPostIds.remove(postId);
      _postReactions[postId] = reaction;
    }
    _safeNotify();
    await _persistToPrefs();
    return reaction;
  }

  /// Chọn, đổi hoặc gỡ cảm xúc trên một bình luận / câu trả lời.
  Future<CommunityReactionType?> selectCommentReaction(
    String commentId,
    CommunityReactionType reaction,
  ) async {
    final current = _commentReactions[commentId];
    if (current == reaction) {
      return setCommentReaction(commentId, null);
    }
    return setCommentReaction(commentId, reaction);
  }

  /// Bật/tắt nhanh cảm xúc mặc định trên một bình luận / câu trả lời.
  Future<CommunityReactionType?> toggleCommentReaction(
    String commentId, {
    CommunityReactionType defaultReaction = CommunityReactionType.useful,
  }) async {
    final current = _commentReactions[commentId];
    if (current != null) {
      return setCommentReaction(commentId, null);
    }
    return setCommentReaction(commentId, defaultReaction);
  }

  /// Ghi trực tiếp trạng thái cảm xúc của một bình luận (`null` để gỡ).
  Future<CommunityReactionType?> setCommentReaction(
    String commentId,
    CommunityReactionType? reaction,
  ) async {
    if (reaction == null) {
      _commentReactions.remove(commentId);
    } else {
      _commentReactions[commentId] = reaction;
    }
    _safeNotify();
    await _persistToPrefs();
    return reaction;
  }

  /// Tổng hợp phân bổ cảm xúc của cộng đồng + cảm xúc hiện tại của người dùng trên 1 bài viết.
  CommunityReactionSummary summarizePost(CommunityPostModel post) {
    final myReaction = reactionForPost(post.id, legacyLiked: post.likedByMe);
    final otherPeopleCount =
        (post.likesCount - (post.likedByMe ? 1 : 0)).clamp(0, 99999);

    final counts = _distributeCommunityCounts(
      seedKey: post.id,
      baseCount: otherPeopleCount,
      isExpert: post.hasExpertReply,
    );

    if (myReaction != null) {
      counts[myReaction] = (counts[myReaction] ?? 0) + 1;
    }

    return _buildSummary(counts, myReaction);
  }

  /// Tổng hợp cảm xúc trên 1 bình luận/câu trả lời (hỗ trợ cả câu trả lời chuyên gia & nông dân khác).
  CommunityReactionSummary summarizeComment(CommunityCommentModel comment) {
    final myReaction = reactionForComment(comment.id);
    final isOwnNewComment =
        comment.author == 'Người làm vườn' && !comment.isExpertAnswer;
    final int baseCount;
    if (isOwnNewComment) {
      baseCount = 0;
    } else if (comment.isExpertAnswer) {
      baseCount = 3 + (_stableHash(comment.id) % 5); // 3..7 cảm xúc hữu ích
    } else {
      baseCount = 1 + (_stableHash(comment.id) % 2); // 1..2 cảm xúc từ nhà nông khác
    }

    final counts = _distributeCommunityCounts(
      seedKey: comment.id,
      baseCount: baseCount,
      isExpert: comment.isExpertAnswer,
    );

    if (myReaction != null) {
      counts[myReaction] = (counts[myReaction] ?? 0) + 1;
    }

    return _buildSummary(counts, myReaction);
  }

  CommunityReactionSummary _buildSummary(
    Map<CommunityReactionType, int> counts,
    CommunityReactionType? myReaction,
  ) {
    final nonZero = counts.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) {
        final cmp = b.value.compareTo(a.value);
        if (cmp != 0) return cmp;
        if (a.key == myReaction) return -1;
        if (b.key == myReaction) return 1;
        return a.key.index.compareTo(b.key.index);
      });

    final total = nonZero.fold<int>(0, (sum, e) => sum + e.value);
    final top = nonZero.take(3).map((e) => e.key).toList(growable: false);
    final cleanMap = <CommunityReactionType, int>{
      for (final e in nonZero) e.key: e.value,
    };

    return CommunityReactionSummary(
      counts: cleanMap,
      totalCount: total,
      topReactions: top,
      myReaction: myReaction,
    );
  }

  Map<CommunityReactionType, int> _distributeCommunityCounts({
    required String seedKey,
    required int baseCount,
    required bool isExpert,
  }) {
    final counts = <CommunityReactionType, int>{
      for (final t in CommunityReactionType.values) t: 0,
    };
    if (baseCount <= 0) return counts;

    if (baseCount == 1) {
      final pick = isExpert
          ? CommunityReactionType.useful
          : CommunityReactionType.values[_stableHash(seedKey) % 3];
      counts[pick] = 1;
      return counts;
    }

    final hash = _stableHash(seedKey);
    final secondaryPool = isExpert
        ? const [
            CommunityReactionType.insight,
            CommunityReactionType.fresh,
            CommunityReactionType.love,
            CommunityReactionType.care,
          ]
        : const [
            CommunityReactionType.love,
            CommunityReactionType.fresh,
            CommunityReactionType.care,
            CommunityReactionType.insight,
          ];

    final primary = (baseCount * 0.56).round().clamp(1, baseCount);
    counts[CommunityReactionType.useful] = primary;
    var remaining = baseCount - primary;

    if (remaining > 0) {
      final secondType = secondaryPool[hash % secondaryPool.length];
      final secondAmt =
          remaining <= 2 ? remaining : (remaining * 0.58).round().clamp(1, remaining);
      counts[secondType] = (counts[secondType] ?? 0) + secondAmt;
      remaining -= secondAmt;
    }
    if (remaining > 0) {
      final thirdType = secondaryPool[(hash + 1) % secondaryPool.length];
      counts[thirdType] = (counts[thirdType] ?? 0) + remaining;
    }
    return counts;
  }

  int _stableHash(String input) {
    int hash = 5381;
    for (int i = 0; i < input.length; i++) {
      hash = ((hash << 5) + hash + input.codeUnitAt(i)) & 0x7fffffff;
    }
    return hash;
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
