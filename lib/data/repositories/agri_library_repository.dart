import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/local_image_store.dart';
import '../models/agri_models.dart';
import '../datasources/remote/agro_api_client.dart';

/// Repository Offline-First:
/// - Nạp ngay bộ thư viện mở 25 cây + 40 sâu bệnh + 24 mẹo từ `assets/presets/*.json`.
/// - Lưu bền vững dữ liệu người dùng (Hồ sơ nông hộ, Cây theo dõi, Đánh dấu, Lịch sử chẩn đoán, Công thức pH/EC, Cộng đồng) vào SharedPreferences,
///   riêng ảnh cộng đồng được tách lưu ra tệp cục bộ gọn nhẹ thay vì nhét base64 vào SharedPreferences.
/// - Tự đồng bộ nền với Backend REST API (`/api/v1`) khi có mạng.
class AgriLibraryRepository {
  static const _kTrackedCropsKey = 'agro_tracked_crops_v1';
  static const _kBookmarksKey = 'agro_bookmarked_diseases_v1';
  static const _kDiagnosisHistoryKey = 'agro_diagnosis_history_v1';
  static const _kSavedRecipesKey = 'agro_saved_recipes_v1';
  static const _kRecentCalcsKey = 'agro_recent_calculations_v1';
  static const _kCommunityPostsKey = 'agro_community_posts_v1';
  static const _kBookmarkedNewsKey = 'agro_bookmarked_news_v1';
  static const _kCachedNewsKey = 'agro_cached_news_v1';
  static const _kCachedNewsDateKey = 'agro_cached_news_date_v1';
  static const _kCachedNewsModeKey = 'agro_cached_news_mode_v1';
  static const _kUserDisplayNameKey = 'agro_user_display_name_v1';
  static const _kUserLocationNameKey = 'agro_user_location_name_v1';

  static const String defaultUserDisplayName = 'Người làm vườn';
  static const String defaultUserLocationName = 'Đà Lạt, Lâm Đồng';
  static List<AgriNewsArticle>? _presetNewsCache;

  final AgroApiClient apiClient;

  const AgriLibraryRepository({
    this.apiClient = const AgroApiClient(),
  });

  Future<
      ({
        List<AgriCrop> crops,
        List<AgriDisease> diseases,
        List<AgriTip> tips,
        List<MarketFertilizer> fertilizers,
      })> loadLocalOpenLibrary() async {
    final cropsRaw =
        await rootBundle.loadString('assets/presets/crops_library.json');
    final diseasesRaw =
        await rootBundle.loadString('assets/presets/diseases_library.json');
    final tipsRaw =
        await rootBundle.loadString('assets/presets/tips_library.json');
    final fertsRaw =
        await rootBundle.loadString('assets/presets/fertilizers_library.json');

    final cropsJson =
        (jsonDecode(cropsRaw) as Map<String, dynamic>)['items'] as List<dynamic>;
    final diseasesJson = (jsonDecode(diseasesRaw) as Map<String, dynamic>)['items']
        as List<dynamic>;
    final tipsJson =
        (jsonDecode(tipsRaw) as Map<String, dynamic>)['items'] as List<dynamic>;
    final fertsJson =
        (jsonDecode(fertsRaw) as Map<String, dynamic>)['items'] as List<dynamic>;

    return (
      crops: cropsJson
          .whereType<Map<String, dynamic>>()
          .map(AgriCrop.fromJson)
          .toList(),
      diseases: diseasesJson
          .whereType<Map<String, dynamic>>()
          .map(AgriDisease.fromJson)
          .toList(),
      tips: tipsJson
          .whereType<Map<String, dynamic>>()
          .map(AgriTip.fromJson)
          .toList(),
      fertilizers: fertsJson
          .whereType<Map<String, dynamic>>()
          .map(MarketFertilizer.fromJson)
          .toList(),
    );
  }

  List<dynamic>? _decodeJsonList(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is List<dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _safeGetString(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(key);
    } catch (_) {
      return null;
    }
  }

  Future<List<String>> _safeGetStringList(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(key) ?? const [];
    } catch (_) {
      return const [];
    }
  }

  List<UserTrackedCrop> _defaultTrackedCrops() {
    final now = DateTime.now();
    return [
      UserTrackedCrop(
        id: 'uc_tomato',
        cropId: 'tomato',
        plantCount: 30,
        plantedDate: now.subtract(const Duration(days: 28)),
      ),
      UserTrackedCrop(
        id: 'uc_lettuce',
        cropId: 'lettuce',
        plantCount: 50,
        plantedDate: now.subtract(const Duration(days: 15)),
      ),
      UserTrackedCrop(
        id: 'uc_strawberry',
        cropId: 'strawberry',
        plantCount: 25,
        plantedDate: now.subtract(const Duration(days: 42)),
      ),
      UserTrackedCrop(
        id: 'uc_mustard',
        cropId: 'mustard',
        plantCount: 40,
        plantedDate: now.subtract(const Duration(days: 12)),
      ),
    ];
  }

  Future<List<UserTrackedCrop>> loadTrackedCrops() async {
    final list = _decodeJsonList(await _safeGetString(_kTrackedCropsKey));
    if (list == null) {
      return _defaultTrackedCrops();
    }
    final parsed = list
        .whereType<Map<String, dynamic>>()
        .map(UserTrackedCrop.fromJson)
        .toList();
    return parsed.isNotEmpty ? parsed : _defaultTrackedCrops();
  }

  Future<void> saveTrackedCrops(List<UserTrackedCrop> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kTrackedCropsKey,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  Future<Set<String>> loadBookmarkedDiseases() async {
    return (await _safeGetStringList(_kBookmarksKey)).toSet();
  }

  Future<void> saveBookmarkedDiseases(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kBookmarksKey, ids.toList());
  }

  Future<List<DiagnosisHistoryRecord>> loadDiagnosisHistory() async {
    final list = _decodeJsonList(await _safeGetString(_kDiagnosisHistoryKey));
    if (list == null) return [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(DiagnosisHistoryRecord.fromJson)
        .toList();
  }

  Future<void> saveDiagnosisHistory(List<DiagnosisHistoryRecord> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kDiagnosisHistoryKey,
      jsonEncode(items.take(40).map((e) => e.toJson()).toList()),
    );
  }

  Future<List<SavedNutritionRecipe>> loadSavedRecipes() async {
    final list = _decodeJsonList(await _safeGetString(_kSavedRecipesKey));
    if (list == null) return [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(SavedNutritionRecipe.fromJson)
        .toList();
  }

  Future<void> saveRecipes(List<SavedNutritionRecipe> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kSavedRecipesKey,
      jsonEncode(items.take(30).map((e) => e.toJson()).toList()),
    );
  }

  /// Tải danh sách "Tính toán gần đây" (giới hạn đúng tối đa 20 kết quả gần nhất).
  Future<List<RecentCalculationRecord>> loadRecentCalculations() async {
    final list = _decodeJsonList(await _safeGetString(_kRecentCalcsKey));
    if (list == null) return [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(RecentCalculationRecord.fromJson)
        .take(20)
        .toList();
  }

  /// Lưu danh sách "Tính toán gần đây" (tự động cắt giữ đúng 20 kết quả mới nhất).
  Future<void> saveRecentCalculations(
      List<RecentCalculationRecord> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kRecentCalcsKey,
      jsonEncode(items.take(20).map((e) => e.toJson()).toList()),
    );
  }

  List<CommunityPostModel> _mergeRemoteAndLocalPosts(
    List<CommunityPostModel> remote,
    List<CommunityPostModel> local,
  ) {
    if (local.isEmpty) return remote;

    final localById = <String, CommunityPostModel>{
      for (final p in local) p.id: p,
    };
    final matchedLocalIds = <String>{};

    final merged = <CommunityPostModel>[];
    for (final rp in remote) {
      CommunityPostModel? match = localById[rp.id];
      if (match == null) {
        for (final lp in local) {
          if (matchedLocalIds.contains(lp.id)) continue;
          if (lp.content.trim() == rp.content.trim() &&
              lp.location.trim() == rp.location.trim()) {
            match = lp;
            break;
          }
        }
      }
      if (match != null) {
        matchedLocalIds.add(match.id);
        final preservedImages =
            rp.imagesBase64.isNotEmpty ? rp.imagesBase64 : match.imagesBase64;
        final remoteCommentIds = rp.comments.map((c) => c.id).toSet();
        final extraLocalComments = match.comments
            .where(
              (c) =>
                  !remoteCommentIds.contains(c.id) &&
                  !rp.comments.any((rc) => rc.content.trim() == c.content.trim()),
            )
            .toList();
        final mergedComments = <CommunityCommentModel>[
          for (final rc in rp.comments)
            if (rc.imageBase64 != null)
              rc
            else
              (() {
                final localMatch = match!.comments.where(
                  (lc) =>
                      lc.imageBase64 != null &&
                      (lc.id == rc.id || lc.content.trim() == rc.content.trim()),
                );
                if (localMatch.isEmpty) return rc;
                return CommunityCommentModel(
                  id: rc.id,
                  author: rc.author,
                  content: rc.content,
                  isExpertAnswer: rc.isExpertAnswer,
                  createdAt: rc.createdAt,
                  imageBase64: localMatch.first.imageBase64,
                );
              })(),
          ...extraLocalComments,
        ];
        merged.add(
          CommunityPostModel(
            id: rp.id,
            author: rp.author,
            location: rp.location,
            cropId: rp.cropId,
            cropTag: rp.cropTag,
            cropEmoji: rp.cropEmoji,
            content: rp.content,
            likesCount: rp.likesCount,
            likedByMe: rp.likedByMe,
            hasExpertReply: rp.hasExpertReply,
            comments: mergedComments,
            createdAt: rp.createdAt,
            imagesBase64: preservedImages,
          ),
        );
      } else {
        merged.add(rp);
      }
    }

    // Giữ lại các bài viết tạo cục bộ chưa kịp lên server (không giữ bài seed mẫu cũ).
    final unsyncedLocal = local
        .where(
          (lp) =>
              !matchedLocalIds.contains(lp.id) && !lp.id.startsWith('seed_'),
        )
        .toList();
    return [...unsyncedLocal, ...merged];
  }

  Future<List<CommunityPostModel>> loadCommunityPosts() async {
    final localRaw = _decodeJsonList(await _safeGetString(_kCommunityPostsKey));
    final localPosts = localRaw == null
        ? const <CommunityPostModel>[]
        : localRaw
            .whereType<Map<String, dynamic>>()
            .map(CommunityPostModel.fromJson)
            .toList();

    // Ưu tiên đồng bộ bài mới từ REST API nếu backend đang chạy nhưng vẫn giữ ảnh & bài cục bộ
    final remote = await apiClient.fetchCommunityPosts();
    if (remote != null && remote.isNotEmpty) {
      final merged = _mergeRemoteAndLocalPosts(remote, localPosts);
      await saveCommunityPosts(merged);
      return merged;
    }

    if (localPosts.isNotEmpty) {
      return localPosts;
    }

    final now = DateTime.now();
    return [
      CommunityPostModel(
        id: 'seed_post_1',
        author: 'Nguyễn Văn Nam',
        location: 'Đà Lạt',
        cropId: 'tomato',
        cropTag: 'Cà chua',
        cropEmoji: '🍅',
        content:
            'Lá cà chua nhà mình xuất hiện đốm nâu viền vàng ở tầng dưới, có phải đốm lá vi khuẩn không mọi người?',
        likesCount: 24,
        likedByMe: false,
        hasExpertReply: true,
        createdAt: now.subtract(const Duration(hours: 2)),
        comments: [
          CommunityCommentModel(
            id: 'seed_c1',
            author: 'KS. Mai Hoàng',
            content:
                'Đúng dấu hiệu đốm lá vi khuẩn rồi bạn nhé. Tỉa bỏ lá bệnh, tránh tưới lên lá buổi chiều và phun chế phẩm gốc Đồng sinh học sau 5–7 ngày sẽ ổn.',
            isExpertAnswer: true,
            createdAt: now.subtract(const Duration(hours: 1)),
          ),
        ],
      ),
      CommunityPostModel(
        id: 'seed_post_2',
        author: 'Trần Thu Hà',
        location: 'Mộc Châu',
        cropId: 'lettuce',
        cropTag: 'Rau xà lách',
        cropEmoji: '🥬',
        content:
            'Trồng chung 50 cây xà lách và 50 cây cải ngọt thì nên pha mức pH với EC khoảng bao nhiêu để không bị cháy lá xà lách?',
        likesCount: 31,
        likedByMe: false,
        hasExpertReply: true,
        createdAt: now.subtract(const Duration(hours: 5)),
        comments: [
          CommunityCommentModel(
            id: 'seed_c2',
            author: 'ThS. Lê Trọng',
            content:
                'Với 50 cây xà lách và 50 cây cải ngọt vào sáng mát, mức pH 6.1 và EC 1.2 mS/cm sẽ an toàn tuyệt đối cho bộ rễ xà lách.',
            isExpertAnswer: true,
            createdAt: now.subtract(const Duration(hours: 4)),
          ),
        ],
      ),
      CommunityPostModel(
        id: 'seed_post_3',
        author: 'Lê Minh Quân',
        location: 'Lâm Đồng',
        cropId: 'strawberry',
        cropTag: 'Dâu tây',
        cropEmoji: '🍓',
        content:
            'Dâu tây lá non ngọn bị vàng nhưng gân lá vẫn xanh đậm là bị bệnh gì hay thiếu chất ạ?',
        likesCount: 18,
        likedByMe: false,
        hasExpertReply: true,
        createdAt: now.subtract(const Duration(days: 1)),
        comments: [
          CommunityCommentModel(
            id: 'seed_c3',
            author: 'KS. Quốc Bảo',
            content:
                'Đây là dấu hiệu thiếu Sắt do pH hơi cao (bó rễ). Bạn hạ pH về quanh 5.8 và bổ sung Sắt chelate nhé.',
            isExpertAnswer: true,
            createdAt: now.subtract(const Duration(hours: 20)),
          ),
        ],
      ),
    ];
  }

  Future<({String displayName, String locationName})> loadUserProfile() async {
    final savedName = (await _safeGetString(_kUserDisplayNameKey))?.trim();
    final savedLocation = (await _safeGetString(_kUserLocationNameKey))?.trim();
    return (
      displayName: (savedName != null && savedName.isNotEmpty)
          ? savedName
          : defaultUserDisplayName,
      locationName: (savedLocation != null && savedLocation.isNotEmpty)
          ? savedLocation
          : defaultUserLocationName,
    );
  }

  Future<void> saveUserProfile({
    required String displayName,
    required String locationName,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kUserDisplayNameKey, displayName.trim());
    await prefs.setString(_kUserLocationNameKey, locationName.trim());
  }

  Future<List<CommunityPostModel>> offloadCommunityImages(
    List<CommunityPostModel> items,
  ) async {
    final out = <CommunityPostModel>[];
    for (final post in items.take(50)) {
      final compactPostImgs = <String>[];
      for (final img in post.imagesBase64.take(3)) {
        compactPostImgs.add(await persistImageBase64ToLocalFile(img));
      }
      final compactComments = <CommunityCommentModel>[];
      for (final cm in post.comments) {
        final rawImg = cm.imageBase64;
        if (rawImg != null && rawImg.isNotEmpty) {
          final storedRef = await persistImageBase64ToLocalFile(rawImg);
          compactComments.add(cm.copyWith(imageBase64: storedRef));
        } else {
          compactComments.add(cm);
        }
      }
      out.add(
        post.copyWith(
          imagesBase64: compactPostImgs,
          comments: compactComments,
        ),
      );
    }
    return out;
  }

  Future<void> saveCommunityPosts(List<CommunityPostModel> items) async {
    final compactItems = await offloadCommunityImages(items);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kCommunityPostsKey,
      jsonEncode(compactItems.map((e) => e.toJson()).toList()),
    );
  }

  Map<String, dynamic> _newsArticleToJson(AgriNewsArticle article) => {
        'id': article.id,
        'title': article.title,
        'summary': article.summary,
        'content': article.content,
        'category': article.category,
        'source': article.source,
        'publishedAt': article.publishedAt,
        'readMinutes': article.readMinutes,
        'localImageAsset': article.localImageAsset,
        'tags': article.tags,
        'isFeatured': article.isFeatured,
      };

  List<AgriNewsArticle> _mergeNewsArticles(
    List<AgriNewsArticle> primary,
    List<AgriNewsArticle> fallback,
  ) {
    final merged = <AgriNewsArticle>[];
    final seenIds = <String>{};
    for (final article in primary) {
      if (article.id.isEmpty || !seenIds.add(article.id)) continue;
      merged.add(article);
    }
    for (final article in fallback) {
      if (article.id.isEmpty || !seenIds.add(article.id)) continue;
      merged.add(article);
    }
    return merged;
  }

  Future<List<AgriNewsArticle>> _loadPresetNewsArticles() async {
    final cached = _presetNewsCache;
    if (cached != null) return cached;
    final raw =
        await rootBundle.loadString('assets/presets/news_library.json');
    final list =
        (jsonDecode(raw) as Map<String, dynamic>)['items'] as List<dynamic>;
    final parsed = List<AgriNewsArticle>.unmodifiable(
      list
          .whereType<Map<String, dynamic>>()
          .map(AgriNewsArticle.fromJson)
          .toList(),
    );
    _presetNewsCache = parsed;
    return parsed;
  }

  Future<
      ({
        List<AgriNewsArticle> items,
        String sourceMode,
        String? cachedDate,
      })> loadCachedNewsState() async {
    final presets = await _loadPresetNewsArticles();
    final cachedList = _decodeJsonList(await _safeGetString(_kCachedNewsKey));
    final savedDate = (await _safeGetString(_kCachedNewsDateKey))?.trim();
    final savedMode = (await _safeGetString(_kCachedNewsModeKey))?.trim();

    if (cachedList != null) {
      final cachedArticles = cachedList
          .whereType<Map<String, dynamic>>()
          .map(AgriNewsArticle.fromJson)
          .where((a) => a.id.isNotEmpty && a.title.isNotEmpty)
          .toList();
      if (cachedArticles.isNotEmpty) {
        final merged = _mergeNewsArticles(cachedArticles, presets);
        final resolvedMode = savedMode == 'rss_live' ||
                (savedMode == null &&
                    cachedArticles.any((a) => a.id.startsWith('rss_')))
            ? 'rss_live'
            : 'preset_fallback';
        return (
          items: merged,
          sourceMode: resolvedMode,
          cachedDate:
              (savedDate != null && savedDate.isNotEmpty) ? savedDate : null,
        );
      }
    }

    return (
      items: presets,
      sourceMode: 'preset_fallback',
      cachedDate: null,
    );
  }

  Future<List<AgriNewsArticle>> loadNewsArticles() async {
    final state = await loadCachedNewsState();
    return state.items;
  }

  Future<void> _saveCachedNews({
    required List<AgriNewsArticle> items,
    required String sourceMode,
    required String cachedDate,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kCachedNewsKey,
      jsonEncode(items.take(32).map(_newsArticleToJson).toList()),
    );
    await prefs.setString(_kCachedNewsDateKey, cachedDate);
    await prefs.setString(_kCachedNewsModeKey, sourceMode);
  }

  /// Đồng bộ tin tức nông nghiệp từ backend (ưu tiên RSS theo ngày) và lưu cache vào SharedPreferences.
  /// Nếu ngoại tuyến hoặc lỗi mạng sẽ tự rơi về cache gần nhất hoặc 12 bài tuyển chọn.
  Future<
      ({
        List<AgriNewsArticle> items,
        String sourceMode,
        String? cachedDate,
        bool syncedFromRemote,
      })> syncNewsFromBackend({bool forceRefresh = false}) async {
    final remote = await apiClient.fetchNewsArticles(
      forceRefresh: forceRefresh,
    );
    if (remote != null && remote.items.isNotEmpty) {
      final presets = await _loadPresetNewsArticles();
      final merged = _mergeNewsArticles(remote.items, presets);
      final resolvedDate = remote.cachedDate ??
          DateTime.now().toIso8601String().split('T').first;
      await _saveCachedNews(
        items: merged,
        sourceMode: remote.sourceMode,
        cachedDate: resolvedDate,
      );
      return (
        items: merged,
        sourceMode: remote.sourceMode,
        cachedDate: resolvedDate,
        syncedFromRemote: true,
      );
    }

    final fallback = await loadCachedNewsState();
    return (
      items: fallback.items,
      sourceMode: fallback.sourceMode,
      cachedDate: fallback.cachedDate,
      syncedFromRemote: false,
    );
  }

  Future<Set<String>> loadBookmarkedNewsIds() async {
    return (await _safeGetStringList(_kBookmarkedNewsKey)).toSet();
  }

  Future<void> saveBookmarkedNewsIds(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kBookmarkedNewsKey, ids.toList());
  }
}
