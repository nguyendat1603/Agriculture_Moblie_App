import '../../models/agri_models.dart';
import 'http_transport.dart';

/// Client gọi REST API nội bộ (`/api/v1`) và fallback trực tiếp sang Open-Meteo API
/// khi chạy thuần client không bật backend local.
class AgroApiClient {
  final String baseUrl;

  const AgroApiClient({
    this.baseUrl = 'http://127.0.0.1:8080',
  });

  Future<bool> checkHealth() async {
    final res = await httpRequestJson(
      method: 'GET',
      url: '$baseUrl/api/v1/health',
      timeout: const Duration(milliseconds: 1800),
    );
    return res != null && res['status'] == 'ok';
  }

  Future<Map<String, dynamic>?> fetchLibrarySync() {
    return httpRequestJson(
      method: 'GET',
      url: '$baseUrl/api/v1/library/sync',
    );
  }

  Future<WeatherAdvisory> fetchWeatherAdvisory(WeatherCity city) async {
    // 1. Ưu tiên gọi Backend REST API nếu đang chạy
    final backendRes = await httpRequestJson(
      method: 'GET',
      url: '$baseUrl/api/v1/weather/advisory?city=${city.key}',
      timeout: const Duration(milliseconds: 2200),
    );
    if (backendRes != null && backendRes['locationName'] != null) {
      return WeatherAdvisory.fromApiJson(backendRes);
    }

    // 2. Gọi trực tiếp Open-Meteo REST API miễn phí (không cần API key)
    final openMeteoUrl =
        'https://api.open-meteo.com/v1/forecast'
        '?latitude=${city.lat}&longitude=${city.lon}'
        '&current=temperature_2m,relative_humidity_2m,wind_speed_10m,weather_code'
        '&hourly=precipitation_probability&forecast_days=1&timezone=Asia%2FBangkok';
    final omRes = await httpRequestJson(
      method: 'GET',
      url: openMeteoUrl,
      timeout: const Duration(milliseconds: 3500),
    );
    if (omRes != null && omRes['current'] is Map<String, dynamic>) {
      final cur = omRes['current'] as Map<String, dynamic>;
      final hourly = omRes['hourly'] as Map<String, dynamic>? ?? const {};
      final probs = hourly['precipitation_probability'] as List<dynamic>? ?? const [];
      final temp = (cur['temperature_2m'] as num?)?.toDouble() ?? 26.0;
      final hum = (cur['relative_humidity_2m'] as num?)?.toInt() ?? 68;
      final wind = (cur['wind_speed_10m'] as num?)?.toDouble() ?? 9.0;
      final wmo = (cur['weather_code'] as num?)?.toInt() ?? 1;
      final rainProb = probs.isNotEmpty ? ((probs.first as num?)?.toInt() ?? 20) : 20;

      return _buildAdvisoryFromRaw(
        locationName: city.name,
        tempC: temp,
        humidityPct: hum,
        windKmh: wind,
        rainProbPct: rainProb,
        wmoCode: wmo,
        isLive: true,
      );
    }

    // 3. Fallback ngoại tuyến mượt
    return WeatherAdvisory.fallback(city.name);
  }

  Future<Map<String, dynamic>?> postSymptomDiagnosis({
    required String? cropId,
    required String affectedPart,
    required List<String> symptomTags,
    String freeText = '',
  }) {
    return httpRequestJson(
      method: 'POST',
      url: '$baseUrl/api/v1/diagnose/symptoms',
      body: {
        'cropId': cropId,
        'affectedPart': affectedPart,
        'symptomTags': symptomTags,
        'freeText': freeText,
      },
    );
  }

  Future<Map<String, dynamic>?> postSaveRecipe(SavedNutritionRecipe recipe) {
    return httpRequestJson(
      method: 'POST',
      url: '$baseUrl/api/v1/nutrition/recipes',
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
    final res = await httpRequestJson(
      method: 'GET',
      url: '$baseUrl/api/v1/community/posts',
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
  }) {
    return httpRequestJson(
      method: 'POST',
      url: '$baseUrl/api/v1/community/posts',
      body: {
        'cropId': cropId,
        'location': location,
        'content': content,
      },
    );
  }

  Future<Map<String, dynamic>?> postCommunityComment({
    required String postId,
    required String content,
  }) {
    return httpRequestJson(
      method: 'POST',
      url: '$baseUrl/api/v1/community/posts/$postId/comments',
      body: {'content': content},
    );
  }

  Future<Map<String, dynamic>?> toggleCommunityLike(String postId) {
    return httpRequestJson(
      method: 'POST',
      url: '$baseUrl/api/v1/community/posts/$postId/like',
      body: const {},
    );
  }

  WeatherAdvisory _buildAdvisoryFromRaw({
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
