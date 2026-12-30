import 'package:flutter/foundation.dart';

import '../../core/utils/local_image_store.dart';
import '../../core/utils/vietnamese_text.dart';
import '../../data/models/agri_models.dart';
import '../../data/repositories/agri_library_repository.dart';

/// Bộ điều khiển trung tâm cho toàn bộ 6 nghiệp vụ Plantix (Offline-First + REST API Sync).
class AgriLibraryController extends ChangeNotifier {
  final AgriLibraryRepository _repo;

  bool _isReady = false;
  bool _isBackendOnline = false;
  bool _isDisposed = false;
  bool _isNewsRefreshing = false;
  String _newsSourceMode = 'preset_fallback';
  String? _newsCachedDate;

  List<AgriCrop> _crops = const [];
  List<AgriDisease> _diseases = const [];
  List<AgriTip> _tips = const [];
  List<MarketFertilizer> _fertilizers = const [];
  List<AgriNewsArticle> _newsArticles = const [];

  List<UserTrackedCrop> _trackedCrops = const [];
  Set<String> _bookmarkedDiseaseIds = {};
  Set<String> _bookmarkedNewsIds = {};
  List<DiagnosisHistoryRecord> _diagnosisHistory = const [];
  List<SavedNutritionRecipe> _savedRecipes = const [];
  List<RecentCalculationRecord> _recentCalculations = const [];
  List<CommunityPostModel> _communityPosts = const [];

  WeatherCity _selectedCity = WeatherCity.presets.first;
  WeatherAdvisory _weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');
  String _userDisplayName = AgriLibraryRepository.defaultUserDisplayName;
  String _userLocationName = AgriLibraryRepository.defaultUserLocationName;

  AgriLibraryController({
    AgriLibraryRepository repository = const AgriLibraryRepository(),
  }) : _repo = repository {
    _initialize();
  }

  bool get isReady => _isReady;
  bool get isBackendOnline => _isBackendOnline;
  bool get isNewsRefreshing => _isNewsRefreshing;
  String get newsSourceMode => _newsSourceMode;
  String? get newsCachedDate => _newsCachedDate;

  List<AgriCrop> get crops => List.unmodifiable(_crops);
  List<AgriDisease> get diseases => List.unmodifiable(_diseases);
  List<AgriTip> get tips => List.unmodifiable(_tips);
  List<MarketFertilizer> get fertilizers => List.unmodifiable(_fertilizers);
  List<AgriNewsArticle> get newsArticles => List.unmodifiable(_newsArticles);

  List<UserTrackedCrop> get trackedCrops => List.unmodifiable(_trackedCrops);
  Set<String> get bookmarkedDiseaseIds =>
      Set.unmodifiable(_bookmarkedDiseaseIds);
  Set<String> get bookmarkedNewsIds => Set.unmodifiable(_bookmarkedNewsIds);
  List<DiagnosisHistoryRecord> get diagnosisHistory =>
      List.unmodifiable(_diagnosisHistory);
  List<SavedNutritionRecipe> get savedRecipes =>
      List.unmodifiable(_savedRecipes);
  List<RecentCalculationRecord> get recentCalculations =>
      List.unmodifiable(_recentCalculations);
  List<CommunityPostModel> get communityPosts =>
      List.unmodifiable(_communityPosts);

  WeatherCity get selectedCity => _selectedCity;
  WeatherAdvisory get weather => _weather;
  String get userDisplayName => _userDisplayName;
  String get userLocationName => _userLocationName;
  String get userShortLocation {
    final first = _userLocationName.split(',').first.trim();
    return first.isNotEmpty ? first : _selectedCity.name.split(',').first;
  }

  Future<void> _initialize() async {
    try {
      final local = await _repo.loadLocalOpenLibrary();
      _crops = local.crops;
      _diseases = local.diseases;
      _tips = local.tips;
      _fertilizers = local.fertilizers;

      final profile = await _repo.loadUserProfile();
      _userDisplayName = profile.displayName;
      _userLocationName = profile.locationName;

      _trackedCrops = await _repo.loadTrackedCrops();
      _bookmarkedDiseaseIds = await _repo.loadBookmarkedDiseases();
      final newsState = await _repo.loadCachedNewsState();
      _newsArticles = newsState.items;
      _newsSourceMode = newsState.sourceMode;
      _newsCachedDate = newsState.cachedDate;
      _bookmarkedNewsIds = await _repo.loadBookmarkedNewsIds();
      _diagnosisHistory = await _repo.loadDiagnosisHistory();
      _savedRecipes = await _repo.loadSavedRecipes();
      _recentCalculations = await _repo.loadRecentCalculations();
      _isReady = true;
      _safeNotifyListeners();

      // Đồng bộ nền: kiểm tra REST API, tải cộng đồng và đồng bộ tin tức RSS
      _syncBackground();
    } catch (_) {
      _isReady = true;
      _safeNotifyListeners();
    }
  }

  void _safeNotifyListeners() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  Future<void> _syncBackground() async {
    _isBackendOnline = await _repo.apiClient.checkHealth();
    _communityPosts = await _repo.loadCommunityPosts();
    _safeNotifyListeners();
    if (_isBackendOnline) {
      await refreshNews(forceRefresh: false);
    }
  }

  Future<void> refreshNews({bool forceRefresh = false}) async {
    if (_isNewsRefreshing) return;
    _isNewsRefreshing = true;
    _safeNotifyListeners();
    try {
      final synced = await _repo.syncNewsFromBackend(
        forceRefresh: forceRefresh,
      );
      _newsArticles = synced.items;
      _newsSourceMode = synced.sourceMode;
      _newsCachedDate = synced.cachedDate;
      if (synced.syncedFromRemote) {
        _isBackendOnline = true;
      }
    } finally {
      _isNewsRefreshing = false;
      _safeNotifyListeners();
    }
  }

  AgriCrop? findCropById(String id) {
    for (final c in _crops) {
      if (c.id == id) return c;
    }
    return null;
  }

  AgriDisease? findDiseaseById(String id) {
    for (final d in _diseases) {
      if (d.id == id) return d;
    }
    return null;
  }

  List<AgriDisease> diseasesForCrop(String cropId) {
    return _diseases.where((d) => d.affectedCrops.contains(cropId)).toList();
  }

  List<MarketFertilizer> fertilizersForIds(List<String> ids) {
    final idSet = ids.toSet();
    final matched = _fertilizers.where((f) => idSet.contains(f.id)).toList();
    return matched.isNotEmpty ? matched : _fertilizers.take(3).toList();
  }

  List<MarketFertilizer> fertilizersForStage(String stageCode) {
    final matched = _fertilizers
        .where((f) => f.suitableStages.contains(stageCode))
        .toList();
    return matched.isNotEmpty ? matched : _fertilizers.take(3).toList();
  }

  AgriCrop? findCropByName(String nameVi) {
    for (final c in _crops) {
      if (c.nameVi == nameVi) return c;
    }
    return null;
  }

  // ---- Nghiệp vụ 1: Cây trồng của bạn ----

  bool isTrackingCrop(String cropId) =>
      _trackedCrops.any((t) => t.cropId == cropId);

  Future<void> toggleTrackCrop(String cropId) async {
    if (isTrackingCrop(cropId)) {
      if (_trackedCrops.length <= 1) return;
      _trackedCrops =
          _trackedCrops.where((t) => t.cropId != cropId).toList();
    } else {
      _trackedCrops = [
        ..._trackedCrops,
        UserTrackedCrop(
          id: 'uc_${cropId}_${DateTime.now().millisecondsSinceEpoch}',
          cropId: cropId,
          plantCount: 20,
          plantedDate: DateTime.now(),
        ),
      ];
    }
    notifyListeners();
    await _repo.saveTrackedCrops(_trackedCrops);
  }

  Future<void> updateTrackedCrop({
    required String cropId,
    int? plantCount,
    DateTime? plantedDate,
    bool? reminderEnabled,
  }) async {
    _trackedCrops = _trackedCrops.map((item) {
      if (item.cropId != cropId) return item;
      return item.copyWith(
        plantCount: plantCount,
        plantedDate: plantedDate,
        reminderEnabled: reminderEnabled,
      );
    }).toList();
    notifyListeners();
    await _repo.saveTrackedCrops(_trackedCrops);
  }

  // ---- Nghiệp vụ 2: Chẩn đoán Sâu bệnh (Triệu chứng & Ảnh) ----

  /// Danh sách thẻ triệu chứng phổ biến theo bộ phận cây trồng.
  List<String> symptomTagsForPart(String part, {String? cropId}) {
    final normPart = normalizeVietnamese(part);
    final set = <String>{};
    for (final d in _diseases) {
      if (cropId != null &&
          cropId.isNotEmpty &&
          !d.affectedCrops.contains(cropId)) {
        continue;
      }
      final matchesPart = d.affectedParts
          .any((p) => normalizeVietnamese(p) == normPart);
      if (matchesPart) {
        set.addAll(d.symptomTags);
      }
    }
    if (set.isEmpty) {
      for (final d in _diseases) {
        if (d.affectedParts.any((p) => normalizeVietnamese(p) == normPart)) {
          set.addAll(d.symptomTags);
        }
      }
    }
    return set.take(14).toList();
  }

  Future<DiagnosisHistoryRecord> runSymptomDiagnosis({
    required String? cropId,
    required String affectedPart,
    required List<String> selectedSymptoms,
    String freeText = '',
  }) async {
    // Tính điểm cục bộ ngay (hoạt động 100% offline, khớp thuật toán backend)
    final normPart = normalizeVietnamese(affectedPart);
    final normTags =
        selectedSymptoms.map(normalizeVietnamese).where((e) => e.isNotEmpty).toSet();
    final normWords = normalizeVietnamese(freeText)
        .split(' ')
        .where((w) => w.length >= 2)
        .toSet();

    final scored = <(double, AgriDisease, List<String>)>[];
    for (final d in _diseases) {
      double score = 0;
      final reasons = <String>[];

      if (cropId != null && d.affectedCrops.contains(cropId)) {
        score += 36;
        reasons.add('Thường gặp trên loại cây bạn chọn');
      }
      if (d.affectedParts.any((p) => normalizeVietnamese(p) == normPart)) {
        score += 22;
        reasons.add('Gây hại tại bộ phận: $affectedPart');
      }

      final matchedLabels = <String>[];
      for (final nt in normTags) {
        for (final orig in d.symptomTags) {
          final dn = normalizeVietnamese(orig);
          if (nt == dn || nt.contains(dn) || dn.contains(nt)) {
            matchedLabels.add(orig);
            break;
          }
        }
      }
      if (matchedLabels.isNotEmpty) {
        final ratio = matchedLabels.length / normTags.length;
        score += 38 * ratio + (matchedLabels.length * 2.5).clamp(0, 8);
        reasons.add('Khớp dấu hiệu: ${matchedLabels.take(2).join(', ')}');
      }

      if (normWords.isNotEmpty) {
        final hay = normalizeVietnamese(
            '${d.nameVi} ${d.shortSymptom} ${d.symptomTags.join(' ')}');
        final hits = normWords.where(hay.contains).length;
        if (hits > 0) {
          score += (hits * 6.0).clamp(0, 24);
          reasons.add('Khớp mô tả bổ sung');
        }
      }

      if (score > 0) {
        scored.add((score, d, reasons));
      }
    }

    scored.sort((a, b) => b.$1.compareTo(a.$1));
    final predictions = scored.take(3).map((e) {
      final conf = e.$1.clamp(28.0, 97.0);
      return DiagnosisPrediction(
        diseaseId: e.$2.id,
        nameVi: e.$2.nameVi,
        agentType: e.$2.agentType,
        confidence: double.parse(conf.toStringAsFixed(1)),
        matchedReasons: e.$3,
      );
    }).toList();

    final crop = cropId != null ? findCropById(cropId) : null;
    final record = DiagnosisHistoryRecord(
      id: 'diag_${DateTime.now().millisecondsSinceEpoch}',
      cropId: cropId,
      cropName: crop?.nameVi ?? 'Tất cả cây trồng',
      method: 'symptom',
      affectedPart: affectedPart,
      selectedSymptoms: selectedSymptoms,
      predictions: predictions,
      createdAt: DateTime.now(),
    );

    _diagnosisHistory = [record, ..._diagnosisHistory];
    notifyListeners();
    await _repo.saveDiagnosisHistory(_diagnosisHistory);

    // Gửi đồng bộ nền lên REST API nếu server đang chạy
    if (_isBackendOnline) {
      _repo.apiClient.postSymptomDiagnosis(
        cropId: cropId,
        affectedPart: affectedPart,
        symptomTags: selectedSymptoms,
        freeText: freeText,
      );
    }

    return record;
  }

  // ---- Nghiệp vụ 3: Đánh dấu (Bookmarks) ----

  bool isDiseaseBookmarked(String diseaseId) =>
      _bookmarkedDiseaseIds.contains(diseaseId);

  Future<void> toggleBookmarkDisease(String diseaseId) async {
    final next = {..._bookmarkedDiseaseIds};
    if (next.contains(diseaseId)) {
      next.remove(diseaseId);
    } else {
      next.add(diseaseId);
    }
    _bookmarkedDiseaseIds = next;
    notifyListeners();
    await _repo.saveBookmarkedDiseases(_bookmarkedDiseaseIds);
  }

  bool isNewsBookmarked(String id) => _bookmarkedNewsIds.contains(id);

  Future<void> toggleNewsBookmark(String id) async {
    final next = {..._bookmarkedNewsIds};
    if (next.contains(id)) {
      next.remove(id);
    } else {
      next.add(id);
    }
    _bookmarkedNewsIds = next;
    notifyListeners();
    await _repo.saveBookmarkedNewsIds(_bookmarkedNewsIds);
  }

  // ---- Nghiệp vụ 4: Khu vực mặc định cục bộ (không gọi mạng/SharedPreferences) ----

  Future<void> selectCity(WeatherCity city) async {
    _selectedCity = city;
    _weather = WeatherAdvisory.fallback(city.name);
    notifyListeners();
  }

  // ---- Nghiệp vụ 5: Lưu công thức pH & EC đã tính ----

  Future<void> saveNutritionRecipe(SavedNutritionRecipe recipe) async {
    _savedRecipes = [recipe, ..._savedRecipes];
    notifyListeners();
    await _repo.saveRecipes(_savedRecipes);
    if (_isBackendOnline) {
      _repo.apiClient.postSaveRecipe(recipe);
    }
  }

  Future<void> deleteNutritionRecipe(String id) async {
    _savedRecipes = _savedRecipes.where((r) => r.id != id).toList();
    notifyListeners();
    await _repo.saveRecipes(_savedRecipes);
  }

  // ---- Nghiệp vụ Tính toán Kinh tế & Liều lượng (Lưu đúng tối đa 20 kết quả gần nhất) ----

  Future<void> addRecentCalculation(RecentCalculationRecord record) async {
    _recentCalculations = [record, ..._recentCalculations].take(20).toList();
    notifyListeners();
    await _repo.saveRecentCalculations(_recentCalculations);
  }

  Future<void> deleteRecentCalculation(String id) async {
    _recentCalculations =
        _recentCalculations.where((r) => r.id != id).toList();
    notifyListeners();
    await _repo.saveRecentCalculations(_recentCalculations);
  }

  Future<void> clearRecentCalculations() async {
    _recentCalculations = const [];
    notifyListeners();
    await _repo.saveRecentCalculations(_recentCalculations);
  }

  // ---- Hồ sơ nông hộ cục bộ (tên hiển thị & địa phương) ----

  Future<void> updateUserProfile({
    required String displayName,
    required String locationName,
  }) async {
    final nextName = displayName.trim();
    final nextLocation = locationName.trim();
    if (nextName.isEmpty) return;
    _userDisplayName = nextName;
    if (nextLocation.isNotEmpty) {
      _userLocationName = nextLocation;
    }
    notifyListeners();
    await _repo.saveUserProfile(
      displayName: _userDisplayName,
      locationName: _userLocationName,
    );
    if (_isBackendOnline) {
      await _repo.apiClient.patchUserProfile(
        displayName: _userDisplayName,
        locationName: _userLocationName,
      );
    }
  }

  // ---- Nghiệp vụ 6: Cộng đồng hỏi đáp ----

  Future<void> createCommunityPost({
    required String content,
    String? cropId,
    List<String> imagesBase64 = const [],
  }) async {
    if (content.trim().isEmpty && imagesBase64.isEmpty) return;
    final crop = cropId != null ? findCropById(cropId) : null;
    final rawImages = imagesBase64
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .take(3)
        .toList();
    final storedImages = <String>[];
    for (final img in rawImages) {
      storedImages.add(await persistImageBase64ToLocalFile(img));
    }

    final localId = 'post_${DateTime.now().millisecondsSinceEpoch}';
    final newPost = CommunityPostModel(
      id: localId,
      author: _userDisplayName,
      location: userShortLocation,
      cropId: cropId,
      cropTag: crop?.nameVi ?? 'Chung',
      cropEmoji: crop?.emoji ?? '🌱',
      content: content.trim(),
      likesCount: 0,
      likedByMe: false,
      hasExpertReply: false,
      comments: const [],
      createdAt: DateTime.now(),
      imagesBase64: storedImages,
    );
    _communityPosts = [newPost, ..._communityPosts];
    notifyListeners();
    await _repo.saveCommunityPosts(_communityPosts);

    if (_isBackendOnline) {
      final uploadImages = <String>[];
      for (final img in rawImages) {
        final b64 = await resolveImageRefToBase64(img);
        if (b64 != null && b64.isNotEmpty) {
          uploadImages.add(b64);
        }
      }
      final res = await _repo.apiClient.postCommunityQuestion(
        cropId: cropId,
        location: newPost.location,
        content: newPost.content,
        imagesBase64: uploadImages,
      );
      final serverId = res?['id']?.toString().trim();
      if (serverId != null && serverId.isNotEmpty && serverId != localId) {
        _communityPosts = _communityPosts.map((p) {
          if (p.id != localId) return p;
          return p.copyWith(id: serverId);
        }).toList();
        notifyListeners();
        await _repo.saveCommunityPosts(_communityPosts);
      }
    }
  }

  Future<void> toggleLikePost(String postId) async {
    _communityPosts = _communityPosts.map((p) {
      if (p.id != postId) return p;
      final nextLiked = !p.likedByMe;
      return p.copyWith(
        likedByMe: nextLiked,
        likesCount: (p.likesCount + (nextLiked ? 1 : -1)).clamp(0, 99999),
      );
    }).toList();
    notifyListeners();
    await _repo.saveCommunityPosts(_communityPosts);
    if (_isBackendOnline) {
      _repo.apiClient.toggleCommunityLike(postId);
    }
  }

  Future<void> addCommentToPost({
    required String postId,
    required String content,
    String? imageBase64,
  }) async {
    final trimmed = content.trim();
    final rawImg = imageBase64?.trim();
    final hasImage = rawImg != null && rawImg.isNotEmpty;
    if (trimmed.isEmpty && !hasImage) return;

    final storedImg =
        hasImage ? await persistImageBase64ToLocalFile(rawImg) : null;
    final localCommentId = 'cmt_${DateTime.now().millisecondsSinceEpoch}';
    final comment = CommunityCommentModel(
      id: localCommentId,
      author: _userDisplayName,
      content: trimmed,
      isExpertAnswer: false,
      createdAt: DateTime.now(),
      imageBase64: storedImg,
    );
    _communityPosts = _communityPosts.map((p) {
      if (p.id != postId) return p;
      return p.copyWith(comments: [...p.comments, comment]);
    }).toList();
    notifyListeners();
    await _repo.saveCommunityPosts(_communityPosts);

    if (_isBackendOnline) {
      final uploadImg =
          hasImage ? await resolveImageRefToBase64(rawImg) : null;
      final res = await _repo.apiClient.postCommunityComment(
        postId: postId,
        content: trimmed,
        imageBase64: uploadImg,
      );
      final serverCommentId = res?['id']?.toString().trim();
      if (serverCommentId != null &&
          serverCommentId.isNotEmpty &&
          serverCommentId != localCommentId) {
        _communityPosts = _communityPosts.map((p) {
          if (p.id != postId) return p;
          return p.copyWith(
            comments: p.comments.map((c) {
              if (c.id != localCommentId) return c;
              return c.copyWith(id: serverCommentId);
            }).toList(),
          );
        }).toList();
        notifyListeners();
        await _repo.saveCommunityPosts(_communityPosts);
      }
    }
  }
}
