import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/agri_models.dart';
import '../../models/auth_models.dart';
import 'http_transport.dart';

/// Kết quả tìm kiếm địa điểm (đường phố / phường xã / vùng trồng) từ Google Maps,
/// Photon hoặc OpenStreetMap Nominatim.
class PlaceSearchResult {
  final String name;
  final String formattedAddress;
  final double lat;
  final double lng;
  final String placeType;
  final String provider;

  const PlaceSearchResult({
    required this.name,
    required this.formattedAddress,
    required this.lat,
    required this.lng,
    this.placeType = '',
    this.provider = '',
  });

  factory PlaceSearchResult.fromJson(
    Map<String, dynamic> json, {
    String defaultProvider = '',
  }) {
    final rawProvider = (json['provider'] as String?)?.trim() ?? '';
    return PlaceSearchResult(
      name: (json['name'] as String?)?.trim() ?? '',
      formattedAddress: (json['formattedAddress'] as String?)?.trim() ?? '',
      lat: (json['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0.0,
      placeType: (json['placeType'] as String?)?.trim() ?? '',
      provider: rawProvider.isNotEmpty ? rawProvider : defaultProvider,
    );
  }
}

/// Client gọi REST API nội bộ (`/api/v1`) khi được cấu hình `API_BASE_URL`
/// và gọi trực tiếp Open-Meteo / Google Places / Photon / Nominatim.
class AgroApiClient {
  static const String _googleMapsApiKey =
      String.fromEnvironment('GOOGLE_MAPS_API_KEY');

  static const String kApiBaseUrlStorageKey = 'agrilib_api_base_url_v1';
  static const String kOnlineModeStorageKey = 'agrilib_online_mode_v1';

  static String? runtimeBaseUrlOverride;
  static bool onlineModeEnabled = true;

  static String get defaultSuggestedServerUrl {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080';
    }
    return 'http://127.0.0.1:8080';
  }

  static String _normalizeBaseUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  static Future<void> configureOnlineServer(
    String url, {
    bool online = true,
  }) async {
    final normalized = _normalizeBaseUrl(url);
    runtimeBaseUrlOverride = normalized.isEmpty ? null : normalized;
    onlineModeEnabled = online;
    final prefs = await SharedPreferences.getInstance();
    if (normalized.isEmpty) {
      await prefs.remove(kApiBaseUrlStorageKey);
    } else {
      await prefs.setString(kApiBaseUrlStorageKey, normalized);
    }
    await prefs.setBool(kOnlineModeStorageKey, online);
  }

  static Future<void> setOnlineModeEnabled(bool enabled) async {
    onlineModeEnabled = enabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kOnlineModeStorageKey, enabled);
  }

  static Future<void> loadPersistedOnlineConfig({
    bool applySuggestedDefaultIfUnset = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    onlineModeEnabled = prefs.getBool(kOnlineModeStorageKey) ?? true;
    final savedUrl = _normalizeBaseUrl(
      prefs.getString(kApiBaseUrlStorageKey) ?? '',
    );
    if (savedUrl.isNotEmpty) {
      runtimeBaseUrlOverride = savedUrl;
    } else if (applySuggestedDefaultIfUnset &&
        const String.fromEnvironment('API_BASE_URL').trim().isEmpty &&
        (runtimeBaseUrlOverride?.trim().isNotEmpty != true)) {
      runtimeBaseUrlOverride = defaultSuggestedServerUrl;
    }
  }

  static void resetRuntimeConfig() {
    runtimeBaseUrlOverride = null;
    onlineModeEnabled = true;
  }

  final String baseUrl;

  const AgroApiClient({
    this.baseUrl = const String.fromEnvironment('API_BASE_URL'),
  });

  bool get hasBackend => onlineModeEnabled && _resolvedBaseUrl.isNotEmpty;

  String get resolvedBaseUrl => _resolvedBaseUrl;

  String get _resolvedBaseUrl {
    final raw = (runtimeBaseUrlOverride?.trim().isNotEmpty == true
            ? runtimeBaseUrlOverride!
            : baseUrl)
        .trim();
    if (raw.endsWith('/')) {
      return raw.substring(0, raw.length - 1);
    }
    return raw;
  }

  Future<bool> checkHealth() async {
    if (!hasBackend) return false;
    final res = await httpRequestJson(
      method: 'GET',
      url: '$_resolvedBaseUrl/api/v1/health',
      timeout: const Duration(milliseconds: 1800),
    );
    return res != null && res['status'] == 'ok';
  }

  Future<Map<String, dynamic>?> fetchLibrarySync() async {
    if (!hasBackend) return null;
    return httpRequestJson(
      method: 'GET',
      url: '$_resolvedBaseUrl/api/v1/library/sync',
    );
  }

  /// Tải bản tin nông nghiệp trực tuyến từ backend (`GET /api/v1/news`).
  /// Khi [forceRefresh] là true sẽ gửi `?refresh=true` để làm mới cache RSS trong ngày.
  Future<
      ({
        List<AgriNewsArticle> items,
        String sourceMode,
        String? cachedDate,
      })?> fetchNewsArticles({bool forceRefresh = false}) async {
    if (!hasBackend) return null;
    final url = forceRefresh
        ? '$_resolvedBaseUrl/api/v1/news?refresh=true'
        : '$_resolvedBaseUrl/api/v1/news';
    final res = await httpRequestJson(
      method: 'GET',
      url: url,
      timeout: const Duration(milliseconds: 6500),
    );
    if (res == null || res['items'] is! List) return null;
    final items = (res['items'] as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(AgriNewsArticle.fromJson)
        .where((article) => article.id.isNotEmpty && article.title.isNotEmpty)
        .toList();
    if (items.isEmpty) return null;

    final rawMode = (res['sourceMode'] as String?)?.trim() ?? '';
    final sourceMode = rawMode == 'rss_live' ? 'rss_live' : 'preset_fallback';
    final rawDate = (res['cachedDate'] as String?)?.trim();
    return (
      items: items,
      sourceMode: sourceMode,
      cachedDate: (rawDate != null && rawDate.isNotEmpty) ? rawDate : null,
    );
  }

  /// Gọi trực tiếp Open-Meteo theo tọa độ (lat, lon) với múi giờ Việt Nam (Asia/Bangkok),
  /// lấy đúng xác suất mưa ở giờ hiện tại và có fallback ngoại tuyến mượt.
  Future<WeatherAdvisory> fetchWeatherByCoordinates({
    required double lat,
    required double lon,
    required String locationName,
    Duration timeout = const Duration(milliseconds: 4500),
    DateTime? nowUtc,
  }) async {
    final openMeteoUrl =
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=${lat.toStringAsFixed(5)}&longitude=${lon.toStringAsFixed(5)}'
        '&current=temperature_2m,relative_humidity_2m,wind_speed_10m,weather_code'
        '&hourly=precipitation_probability&forecast_days=1&timezone=Asia%2FBangkok';
    final omRes = await httpRequestJson(
      method: 'GET',
      url: openMeteoUrl,
      timeout: timeout,
    );
    if (omRes != null) {
      final parsed = parseOpenMeteoAdvisory(
        omRes,
        locationName: locationName,
        nowUtc: nowUtc,
      );
      if (parsed != null) return parsed;
    }

    return WeatherAdvisory.fallback(locationName);
  }

  /// Parse JSON trả về từ Open-Meteo (đã gắn timezone=Asia/Bangkok) sang [WeatherAdvisory].
  static WeatherAdvisory? parseOpenMeteoAdvisory(
    Map<String, dynamic> omRes, {
    required String locationName,
    DateTime? nowUtc,
  }) {
    final cur = omRes['current'];
    if (cur is! Map<String, dynamic>) return null;

    final hourly = omRes['hourly'] as Map<String, dynamic>? ?? const {};
    final probs =
        hourly['precipitation_probability'] as List<dynamic>? ?? const [];
    final temp = (cur['temperature_2m'] as num?)?.toDouble() ?? 26.0;
    final hum = (cur['relative_humidity_2m'] as num?)?.toInt() ?? 68;
    final wind = (cur['wind_speed_10m'] as num?)?.toDouble() ?? 9.0;
    final wmo = (cur['weather_code'] as num?)?.toInt() ?? 1;

    int rainProb = 20;
    if (probs.isNotEmpty) {
      // Open-Meteo trả 24 giờ 00:00..23:00 theo Asia/Bangkok (UTC+7, không có DST).
      final vnNow = (nowUtc ?? DateTime.now().toUtc()).add(
        const Duration(hours: 7),
      );
      final hourIdx = vnNow.hour.clamp(0, probs.length - 1);
      final rawProb = probs[hourIdx];
      if (rawProb is num) {
        rainProb = rawProb.toInt();
      }
    }

    return _buildAdvisoryFromRaw(
      locationName: locationName,
      tempC: temp,
      humidityPct: hum,
      windKmh: wind,
      rainProbPct: rainProb,
      wmoCode: wmo,
      isLive: true,
    );
  }

  Future<Map<String, dynamic>?> postSymptomDiagnosis({
    required String? cropId,
    required String affectedPart,
    required List<String> symptomTags,
    String freeText = '',
  }) async {
    if (!hasBackend) return null;
    return httpRequestJson(
      method: 'POST',
      url: '$_resolvedBaseUrl/api/v1/diagnose/symptoms',
      body: {
        'cropId': cropId,
        'affectedPart': affectedPart,
        'symptomTags': symptomTags,
        'freeText': freeText,
      },
    );
  }

  Future<Map<String, dynamic>?> postSaveRecipe(
    SavedNutritionRecipe recipe,
  ) async {
    if (!hasBackend) return null;
    return httpRequestJson(
      method: 'POST',
      url: '$_resolvedBaseUrl/api/v1/nutrition/recipes',
      body: {
        'title': recipe.title,
        'totalPlants': recipe.totalPlants,
        'result': {
          'ph': recipe.ph,
          'ec': recipe.ec,
          'isMultiCluster': recipe.isMultiCluster,
          'summary': recipe.summary,
        },
      },
    );
  }

  Future<List<CommunityPostModel>?> fetchCommunityPosts() async {
    if (!hasBackend) return null;
    final res = await httpRequestJson(
      method: 'GET',
      url: '$_resolvedBaseUrl/api/v1/community/posts',
      timeout: const Duration(milliseconds: 2200),
    );
    if (res == null || res['items'] is! List) return null;
    return (res['items'] as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(CommunityPostModel.fromJson)
        .toList();
  }

  Future<Map<String, dynamic>?> postCommunityQuestion({
    required String? cropId,
    required String location,
    required String content,
    List<String> imagesBase64 = const [],
  }) async {
    if (!hasBackend) return null;
    return httpRequestJson(
      method: 'POST',
      url: '$_resolvedBaseUrl/api/v1/community/posts',
      body: {
        'cropId': cropId,
        'location': location,
        'content': content,
        if (imagesBase64.isNotEmpty)
          'imagesBase64': imagesBase64.take(3).toList(),
      },
    );
  }

  Future<Map<String, dynamic>?> postCommunityComment({
    required String postId,
    required String content,
    String? imageBase64,
  }) async {
    if (!hasBackend) return null;
    final trimmedImg = imageBase64?.trim();
    return httpRequestJson(
      method: 'POST',
      url: '$_resolvedBaseUrl/api/v1/community/posts/$postId/comments',
      body: {
        'content': content,
        if (trimmedImg != null && trimmedImg.isNotEmpty)
          'imageBase64': trimmedImg,
      },
    );
  }

  Map<String, String>? _authHeaders(String? token) {
    final trimmed = token?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    return {'Authorization': 'Bearer $trimmed'};
  }

  // ---- Tài khoản, Email OTP, Google OAuth & Đổi mật khẩu ----

  Future<OtpDispatchResult?> requestEmailOtp({
    required String email,
    required String purpose,
    String? token,
  }) async {
    if (!hasBackend) return null;
    final res = await httpRequestJson(
      method: 'POST',
      url: '$_resolvedBaseUrl/api/v1/auth/otp/request',
      headers: _authHeaders(token),
      body: {
        'email': email.trim(),
        'purpose': purpose.trim(),
      },
      timeout: const Duration(milliseconds: 6500),
    );
    if (res == null) return null;
    return OtpDispatchResult.fromJson(res);
  }

  Future<AuthOperationResult?> verifyEmailOtp({
    required String email,
    required String purpose,
    required String otpCode,
  }) async {
    if (!hasBackend) return null;
    final res = await httpRequestJson(
      method: 'POST',
      url: '$_resolvedBaseUrl/api/v1/auth/otp/verify',
      body: {
        'email': email.trim(),
        'purpose': purpose.trim(),
        'otpCode': otpCode.trim(),
      },
    );
    if (res == null) return null;
    final error = (res['error'] as String?)?.trim();
    if (error != null && error.isNotEmpty) {
      return AuthOperationResult.failure(
        error,
        attemptsRemaining: (res['attemptsRemaining'] as num?)?.toInt(),
        retryAfterSeconds: (res['retryAfterSeconds'] as num?)?.toInt(),
      );
    }
    if (res['verified'] == true) {
      return AuthOperationResult.success(message: 'Đã xác thực mã OTP');
    }
    return AuthOperationResult.failure('Mã OTP chưa được xác thực');
  }

  Future<AuthOperationResult?> registerAccount({
    required String email,
    required String password,
    required String displayName,
    String locationName = 'Đà Lạt, Lâm Đồng',
    required String otpCode,
  }) async {
    if (!hasBackend) return null;
    final res = await httpRequestJson(
      method: 'POST',
      url: '$_resolvedBaseUrl/api/v1/auth/register',
      body: {
        'email': email.trim(),
        'password': password,
        'displayName': displayName.trim(),
        'locationName': locationName.trim(),
        'otpCode': otpCode.trim(),
        'requireOtp': true,
      },
      timeout: const Duration(milliseconds: 6500),
    );
    return _parseAuthAccountResponse(
      res,
      successMessage: 'Đăng ký tài khoản AgriLib thành công',
    );
  }

  Future<AuthOperationResult?> registerWithUsername({
    required String username,
    required String password,
    String displayName = '',
    String locationName = 'Đà Lạt, Lâm Đồng',
  }) async {
    if (!hasBackend) return null;
    final res = await httpRequestJson(
      method: 'POST',
      url: '$_resolvedBaseUrl/api/v1/auth/register-username',
      body: {
        'username': username.trim(),
        'password': password,
        if (displayName.trim().isNotEmpty) 'displayName': displayName.trim(),
        'locationName': locationName.trim(),
      },
      timeout: const Duration(milliseconds: 6500),
    );
    return _parseAuthAccountResponse(
      res,
      successMessage: 'Tạo tài khoản AgriLib thành công',
    );
  }

  Future<AuthOperationResult?> loginAccount({
    String email = '',
    String? identifier,
    required String password,
    String? otpCode,
  }) async {
    if (!hasBackend) return null;
    final rawId = (identifier ?? email).trim();
    final cleanOtp = otpCode?.trim() ?? '';
    final res = await httpRequestJson(
      method: 'POST',
      url: '$_resolvedBaseUrl/api/v1/auth/login',
      body: {
        'identifier': rawId,
        if (rawId.contains('@')) 'email': rawId,
        if (!rawId.contains('@') && rawId.isNotEmpty) 'username': rawId,
        'password': password,
        if (cleanOtp.isNotEmpty) 'otpCode': cleanOtp,
      },
      timeout: const Duration(milliseconds: 6500),
    );
    return _parseAuthAccountResponse(
      res,
      successMessage: 'Đăng nhập thành công',
    );
  }

  Future<AuthOperationResult?> loginWithFacebook({
    required String facebookId,
    required String displayName,
    String email = '',
    String avatarUrl = '',
  }) async {
    if (!hasBackend) return null;
    final res = await httpRequestJson(
      method: 'POST',
      url: '$_resolvedBaseUrl/api/v1/auth/facebook',
      body: {
        'facebookId': facebookId.trim(),
        'displayName': displayName.trim(),
        if (email.trim().isNotEmpty) 'email': email.trim(),
        if (avatarUrl.trim().isNotEmpty) 'avatarUrl': avatarUrl.trim(),
      },
      timeout: const Duration(milliseconds: 8000),
    );
    return _parseAuthAccountResponse(
      res,
      successMessage: 'Đăng nhập Facebook thành công',
    );
  }

  Future<AuthOperationResult?> loginWithGoogle({
    required String idToken,
    String? otpCode,
    bool requireOtp = false,
  }) async {
    if (!hasBackend) return null;
    final cleanOtp = otpCode?.trim() ?? '';
    final res = await httpRequestJson(
      method: 'POST',
      url: '$_resolvedBaseUrl/api/v1/auth/google',
      body: {
        'idToken': idToken.trim(),
        if (cleanOtp.isNotEmpty) 'otpCode': cleanOtp,
        if (requireOtp) 'requireOtp': true,
      },
      timeout: const Duration(milliseconds: 8000),
    );
    return _parseAuthAccountResponse(
      res,
      successMessage: 'Đăng nhập Google thành công',
    );
  }

  Future<AuthOperationResult?> loginWithPhoneOtp({
    required String phone,
    required String email,
    required String otpCode,
    String displayName = '',
  }) async {
    if (!hasBackend) return null;
    final res = await httpRequestJson(
      method: 'POST',
      url: '$_resolvedBaseUrl/api/v1/auth/phone',
      body: {
        'phone': phone.trim(),
        'email': email.trim(),
        'otpCode': otpCode.trim(),
        if (displayName.trim().isNotEmpty) 'displayName': displayName.trim(),
      },
      timeout: const Duration(milliseconds: 8000),
    );
    return _parseAuthAccountResponse(
      res,
      successMessage: 'Đăng nhập Số điện thoại thành công',
    );
  }

  Future<AuthOperationResult?> changePassword({
    required String token,
    required String currentPassword,
    required String newPassword,
    required String otpCode,
  }) async {
    if (!hasBackend || token.trim().isEmpty) return null;
    final res = await httpRequestJson(
      method: 'POST',
      url: '$_resolvedBaseUrl/api/v1/auth/change-password',
      headers: _authHeaders(token),
      body: {
        'currentPassword': currentPassword,
        'newPassword': newPassword,
        'otpCode': otpCode.trim(),
      },
      timeout: const Duration(milliseconds: 6500),
    );
    return _parseAuthAccountResponse(
      res,
      successMessage: 'Đã đổi mật khẩu thành công',
      fallbackToken: token,
    );
  }

  Future<AuthOperationResult?> resetPasswordWithOtp({
    required String email,
    required String otpCode,
    required String newPassword,
  }) async {
    if (!hasBackend) return null;
    final res = await httpRequestJson(
      method: 'POST',
      url: '$_resolvedBaseUrl/api/v1/auth/reset-password',
      body: {
        'email': email.trim(),
        'otpCode': otpCode.trim(),
        'newPassword': newPassword,
      },
      timeout: const Duration(milliseconds: 6500),
    );
    return _parseAuthAccountResponse(
      res,
      successMessage: 'Đã đặt lại mật khẩu thành công',
    );
  }

  Future<AuthUserAccount?> fetchCurrentAccount({
    required String token,
  }) async {
    if (!hasBackend || token.trim().isEmpty) return null;
    final res = await httpRequestJson(
      method: 'GET',
      url: '$_resolvedBaseUrl/api/v1/auth/me',
      headers: _authHeaders(token),
    );
    if (res == null || res['error'] != null) return null;
    return AuthUserAccount.fromJson(res, fallbackToken: token.trim());
  }

  Future<AuthOperationResult?> logoutAccount({
    required String token,
  }) async {
    if (!hasBackend || token.trim().isEmpty) return null;
    final res = await httpRequestJson(
      method: 'POST',
      url: '$_resolvedBaseUrl/api/v1/auth/logout',
      headers: _authHeaders(token),
      body: const {},
    );
    if (res == null) return null;
    final error = (res['error'] as String?)?.trim();
    if (error != null && error.isNotEmpty) {
      return AuthOperationResult.failure(error);
    }
    return AuthOperationResult.success(message: 'Đã đăng xuất tài khoản');
  }

  AuthOperationResult? _parseAuthAccountResponse(
    Map<String, dynamic>? res, {
    required String successMessage,
    String? fallbackToken,
  }) {
    if (res == null) return null;
    final error = (res['error'] as String?)?.trim();
    if (error != null && error.isNotEmpty) {
      return AuthOperationResult.failure(
        error,
        attemptsRemaining: (res['attemptsRemaining'] as num?)?.toInt(),
        retryAfterSeconds: (res['retryAfterSeconds'] as num?)?.toInt(),
      );
    }
    final userId = (res['userId'] as String?)?.trim() ??
        (res['id'] as String?)?.trim() ??
        '';
    if (userId.isEmpty) {
      return AuthOperationResult.failure('Phản hồi tài khoản không hợp lệ');
    }
    final account = AuthUserAccount.fromJson(
      res,
      fallbackToken: fallbackToken,
    );
    return AuthOperationResult.success(
      message: successMessage,
      account: account,
    );
  }

  Future<Map<String, dynamic>?> patchUserProfile({
    String? displayName,
    String? locationName,
    double? latitude,
    double? longitude,
  }) async {
    if (!hasBackend) return null;
    return httpRequestJson(
      method: 'PATCH',
      url: '$_resolvedBaseUrl/api/v1/me/profile',
      body: {
        if (displayName != null) 'displayName': displayName,
        if (locationName != null) 'locationName': locationName,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
      },
    );
  }

  Future<Map<String, dynamic>?> toggleCommunityLike(String postId) async {
    if (!hasBackend) return null;
    return httpRequestJson(
      method: 'POST',
      url: '$_resolvedBaseUrl/api/v1/community/posts/$postId/like',
      body: const {},
    );
  }

  /// Gọi Trợ lý AI Gemini qua backend (`POST /api/v1/ai/chat`).
  /// Trả về `null` nếu backend không được cấu hình hoặc mất kết nối.
  Future<Map<String, dynamic>?> postAiChat({
    required String message,
    required List<Map<String, String>> history,
    required Map<String, dynamic> appContext,
  }) async {
    if (!hasBackend) return null;
    return httpRequestJson(
      method: 'POST',
      url: '$_resolvedBaseUrl/api/v1/ai/chat',
      body: {
        'message': message,
        'history': history,
        'appContext': appContext,
      },
      timeout: const Duration(seconds: 18),
    );
  }

  /// Tìm kiếm địa điểm chính xác đến tên đường/phường Việt Nam:
  /// 1) Google Maps Places trực tiếp nếu có `--dart-define=GOOGLE_MAPS_API_KEY`
  /// 2) Photon (`photon.komoot.io`, hỗ trợ CORS trên Web) + OpenStreetMap Nominatim.
  Future<List<PlaceSearchResult>> searchPlaces(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    // 1. Gọi trực tiếp Google Maps Places API nếu đã truyền GOOGLE_MAPS_API_KEY
    if (_googleMapsApiKey.isNotEmpty) {
      final googleItems = await _searchGooglePlacesDirect(trimmed);
      if (googleItems.isNotEmpty) {
        return googleItems;
      }
    }

    // 2. Fallback trực tiếp sang Photon (CORS sạch trên Chrome Web + địa chỉ đường VN chuẩn)
    final photonItems = await _searchPhotonDirect(trimmed);
    if (photonItems.length >= 3) {
      return photonItems.take(6).toList();
    }

    // 3. Bổ sung / fallback OpenStreetMap Nominatim (countrycodes=vn&addressdetails=1)
    final nominatimItems = await _searchNominatimDirect(trimmed);
    if (photonItems.isEmpty) {
      return nominatimItems.take(6).toList();
    }
    final merged = <PlaceSearchResult>[...photonItems];
    for (final item in nominatimItems) {
      final isDup = merged.any(
        (existing) =>
            (existing.lat - item.lat).abs() < 0.0012 &&
            (existing.lng - item.lng).abs() < 0.0012,
      );
      if (!isDup) {
        merged.add(item);
      }
    }
    return merged.take(6).toList();
  }

  /// Chuyển tọa độ (lat, lng) thành tên đường / phường / quận / tỉnh dễ đọc.
  Future<String?> reverseGeocode(double lat, double lng) async {
    // 1. Gọi trực tiếp Photon reverse (hỗ trợ CORS trên Web)
    final photonUri = Uri.https('photon.komoot.io', '/reverse', {
      'lat': lat.toString(),
      'lon': lng.toString(),
    });
    final photonRes = await httpRequestJson(
      method: 'GET',
      url: photonUri.toString(),
      timeout: const Duration(milliseconds: 3500),
    );
    final photonFeatures = photonRes?['features'];
    if (photonFeatures is List && photonFeatures.isNotEmpty) {
      final first = photonFeatures.first;
      if (first is Map<String, dynamic> &&
          first['properties'] is Map<String, dynamic>) {
        final props = first['properties'] as Map<String, dynamic>;
        final label = _formatPhotonAddress(props, includeName: true);
        if (label.isNotEmpty) return label;
      }
    }

    // 2. Fallback Nominatim reverse
    final nomUri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
      'format': 'jsonv2',
      'lat': lat.toString(),
      'lon': lng.toString(),
      'addressdetails': '1',
    });
    final nomRes = await httpRequestJson(
      method: 'GET',
      url: nomUri.toString(),
      timeout: const Duration(milliseconds: 3500),
    );
    if (nomRes != null) {
      final addrMap = nomRes['address'];
      if (addrMap is Map<String, dynamic>) {
        final parts = _dedupeParts([
          addrMap['road'] as String?,
          addrMap['suburb'] as String? ??
              addrMap['quarter'] as String? ??
              addrMap['village'] as String?,
          addrMap['city_district'] as String? ??
              addrMap['county'] as String? ??
              addrMap['town'] as String?,
          addrMap['city'] as String? ?? addrMap['state'] as String?,
        ]);
        if (parts.isNotEmpty) {
          return parts.join(', ');
        }
      }
      final displayName = (nomRes['display_name'] as String?)?.trim() ?? '';
      if (displayName.isNotEmpty) {
        final parts = displayName
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .take(3)
            .toList();
        if (parts.isNotEmpty) return parts.join(', ');
      }
    }

    return null;
  }

  Future<List<PlaceSearchResult>> _searchGooglePlacesDirect(String query) async {
    final uri = Uri.https(
      'maps.googleapis.com',
      '/maps/api/place/textsearch/json',
      {
        'query': query,
        'region': 'vn',
        'language': 'vi',
        'key': _googleMapsApiKey,
      },
    );
    final res = await httpRequestJson(
      method: 'GET',
      url: uri.toString(),
      timeout: const Duration(milliseconds: 4000),
    );
    final rawResults = res?['results'];
    if (rawResults is! List) return const [];

    final items = <PlaceSearchResult>[];
    for (final entry in rawResults.take(6)) {
      if (entry is! Map<String, dynamic>) continue;
      final geom = entry['geometry'];
      final loc = geom is Map<String, dynamic> ? geom['location'] : null;
      if (loc is! Map<String, dynamic>) continue;
      final lat = (loc['lat'] as num?)?.toDouble();
      final lng = (loc['lng'] as num?)?.toDouble();
      if (lat == null || lng == null) continue;

      final name = (entry['name'] as String?)?.trim() ?? '';
      final formatted = (entry['formatted_address'] as String?)?.trim() ?? '';
      final types = entry['types'];
      final placeType = (types is List && types.isNotEmpty)
          ? (types.first?.toString() ?? '')
          : '';
      if (name.isEmpty && formatted.isEmpty) continue;
      items.add(
        PlaceSearchResult(
          name: name.isNotEmpty ? name : formatted.split(',').first.trim(),
          formattedAddress: formatted.isNotEmpty ? formatted : name,
          lat: lat,
          lng: lng,
          placeType: placeType,
          provider: 'google_maps',
        ),
      );
    }
    return items;
  }

  Future<List<PlaceSearchResult>> _searchPhotonDirect(String query) async {
    final uri = Uri.https('photon.komoot.io', '/api/', {
      'q': query,
      'lat': '16.0',
      'lon': '106.0',
      'limit': '6',
    });
    final res = await httpRequestJson(
      method: 'GET',
      url: uri.toString(),
      timeout: const Duration(milliseconds: 4000),
    );
    final features = res?['features'];
    if (features is! List) return const [];

    final vnItems = <PlaceSearchResult>[];
    final otherItems = <PlaceSearchResult>[];

    for (final feat in features) {
      if (feat is! Map<String, dynamic>) continue;
      final geom = feat['geometry'];
      final props = feat['properties'];
      if (geom is! Map<String, dynamic> || props is! Map<String, dynamic>) {
        continue;
      }
      final coords = geom['coordinates'];
      if (coords is! List || coords.length < 2) continue;
      final lng = (coords[0] as num?)?.toDouble();
      final lat = (coords[1] as num?)?.toDouble();
      if (lat == null || lng == null) continue;

      final rawName = (props['name'] as String?)?.trim() ?? '';
      final street = (props['street'] as String?)?.trim() ?? '';
      final name = rawName.isNotEmpty
          ? rawName
          : (street.isNotEmpty ? street : query);
      final formatted = _formatPhotonAddress(props, includeName: true);
      final placeType =
          (props['osm_value'] as String?)?.trim() ??
          (props['type'] as String?)?.trim() ??
          '';

      final item = PlaceSearchResult(
        name: name,
        formattedAddress: formatted.isNotEmpty ? formatted : name,
        lat: lat,
        lng: lng,
        placeType: placeType,
        provider: 'photon',
      );

      final countryCode =
          (props['countrycode'] as String?)?.trim().toUpperCase() ?? '';
      if (countryCode == 'VN' ||
          (lat >= 8.0 && lat <= 23.6 && lng >= 102.0 && lng <= 110.5)) {
        vnItems.add(item);
      } else {
        otherItems.add(item);
      }
    }

    return vnItems.isNotEmpty ? vnItems : otherItems;
  }

  Future<List<PlaceSearchResult>> _searchNominatimDirect(String query) async {
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'format': 'geojson',
      'countrycodes': 'vn',
      'addressdetails': '1',
      'limit': '6',
      'q': query,
    });
    final res = await httpRequestJson(
      method: 'GET',
      url: uri.toString(),
      timeout: const Duration(milliseconds: 4000),
    );
    final features = res?['features'];
    if (features is! List) return const [];

    final items = <PlaceSearchResult>[];
    for (final feat in features) {
      if (feat is! Map<String, dynamic>) continue;
      final geom = feat['geometry'];
      final props = feat['properties'];
      if (geom is! Map<String, dynamic> || props is! Map<String, dynamic>) {
        continue;
      }
      final coords = geom['coordinates'];
      if (coords is! List || coords.length < 2) continue;
      final lng = (coords[0] as num?)?.toDouble();
      final lat = (coords[1] as num?)?.toDouble();
      if (lat == null || lng == null) continue;

      final displayName = (props['display_name'] as String?)?.trim() ?? '';
      final rawName = (props['name'] as String?)?.trim() ?? '';
      final addrMap = props['address'];

      String formatted = displayName;
      if (addrMap is Map<String, dynamic>) {
        final structured = _dedupeParts([
          rawName.isNotEmpty ? rawName : addrMap['road'] as String?,
          addrMap['road'] as String?,
          addrMap['suburb'] as String? ??
              addrMap['quarter'] as String? ??
              addrMap['village'] as String?,
          addrMap['city_district'] as String? ??
              addrMap['county'] as String? ??
              addrMap['town'] as String?,
          addrMap['city'] as String? ?? addrMap['state'] as String?,
        ]);
        if (structured.isNotEmpty) {
          formatted = structured.join(', ');
        }
      }

      final displayParts = displayName
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      final name = rawName.isNotEmpty
          ? rawName
          : (displayParts.isNotEmpty ? displayParts.first : query);
      final placeType =
          (props['type'] as String?)?.trim() ??
          (props['category'] as String?)?.trim() ??
          '';

      items.add(
        PlaceSearchResult(
          name: name,
          formattedAddress: formatted.isNotEmpty ? formatted : name,
          lat: lat,
          lng: lng,
          placeType: placeType,
          provider: 'nominatim',
        ),
      );
    }
    return items;
  }

  String _formatPhotonAddress(
    Map<String, dynamic> props, {
    required bool includeName,
  }) {
    final houseNumber = (props['housenumber'] as String?)?.trim() ?? '';
    final street = (props['street'] as String?)?.trim() ?? '';
    final streetLine = houseNumber.isNotEmpty && street.isNotEmpty
        ? '$houseNumber $street'
        : street;

    final parts = _dedupeParts([
      if (includeName) props['name'] as String?,
      streetLine.isNotEmpty ? streetLine : null,
      props['locality'] as String?,
      props['district'] as String? ?? props['suburb'] as String?,
      props['county'] as String?,
      props['city'] as String?,
      props['state'] as String?,
    ]);
    return parts.join(', ');
  }

  List<String> _dedupeParts(List<String?> rawParts) {
    final out = <String>[];
    final seen = <String>{};
    for (final raw in rawParts) {
      final trimmed = raw?.trim() ?? '';
      if (trimmed.isEmpty) continue;
      final key = trimmed.toLowerCase();
      if (seen.add(key)) {
        out.add(trimmed);
      }
    }
    return out;
  }

  static WeatherAdvisory _buildAdvisoryFromRaw({
    required String locationName,
    required double tempC,
    required int humidityPct,
    required double windKmh,
    required int rainProbPct,
    required int wmoCode,
    required bool isLive,
  }) {
    String cond = 'Nắng nhẹ, ít mây';
    bool isRain = false;
    if (wmoCode == 0) {
      cond = 'Trời quang nắng';
    } else if (wmoCode == 3) {
      cond = 'Nhiều mây';
    } else if (wmoCode >= 51) {
      cond = 'Có mưa';
      isRain = true;
    }

    String sprayStatus = 'Thuận lợi';
    String sprayLevel = 'good';
    String sprayAdvice =
        'Gió nhẹ, ít mưa — rất thích hợp để tưới phân và phun chế phẩm sinh học.';
    if (isRain || rainProbPct >= 55) {
      sprayStatus = 'Không nên phun';
      sprayLevel = 'bad';
      sprayAdvice = 'Khả năng mưa cao dễ rửa trôi phân bón lá và thuốc sinh học.';
    } else if (windKmh >= 16) {
      sprayStatus = 'Cẩn trọng';
      sprayLevel = 'caution';
      sprayAdvice =
          'Gió khá mạnh (${windKmh.toStringAsFixed(0)} km/h); nên tưới gốc thay vì phun lá.';
    } else if (tempC >= 33) {
      sprayStatus = 'Cẩn trọng';
      sprayLevel = 'caution';
      sprayAdvice =
          'Trời nắng gắt, nên đợi sau 16h30 và giảm EC 15–20% để bảo vệ rễ.';
    }

    String fungalLevel = 'Thấp';
    String fungalAlert = 'Nguy cơ nấm thấp; chú ý bọ trĩ và nhện đỏ nếu trời hanh.';
    if (humidityPct >= 84 || (humidityPct >= 78 && rainProbPct >= 50)) {
      fungalLevel = 'Cao';
      fungalAlert =
          'Độ ẩm cao dễ phát sinh sương mai & thối rễ; hạn chế tưới buổi tối.';
    } else if (humidityPct >= 72) {
      fungalLevel = 'Trung bình';
      fungalAlert = 'Theo dõi mặt dưới lá già và giữ vườn thông thoáng.';
    }

    String otWeather = 'mild';
    if (isRain || rainProbPct >= 60) {
      otWeather = 'heavyRain';
    } else if (tempC >= 32) {
      otWeather = 'extremeSunny';
    }

    return WeatherAdvisory(
      locationName: locationName,
      temperatureC: double.parse(tempC.toStringAsFixed(1)),
      humidityPct: humidityPct,
      windSpeedKmh: double.parse(windKmh.toStringAsFixed(1)),
      rainProbabilityPct: rainProbPct,
      conditionVi: cond,
      sprayStatus: sprayStatus,
      sprayLevel: sprayLevel,
      sprayAdvice: sprayAdvice,
      fungalRiskLevel: fungalLevel,
      fungalAlert: fungalAlert,
      recommendedWeatherScenario: otWeather,
      isLiveOpenMeteo: isLive,
    );
  }
}
