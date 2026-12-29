import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../data/models/agri_models.dart';

/// 4 pha chu kỳ ngày đêm cho sân khấu vườn 3D Isometric:
/// Sáng (5–10h), Trưa (11–15h), Hoàng hôn (16–18h), Đêm (19–4h).
enum FarmDayPhase {
  morning(
    code: 'morning',
    labelVi: 'Sáng',
    fullLabelVi: 'Buổi sáng',
    icon: Icons.wb_sunny_outlined,
    accentColor: Color(0xFFEA580C),
    skyTopTint: Color(0xFF7FA6DC),
    skyMidTint: Color(0xFFF6C69C),
    skyBottomTint: Color(0xFFFFE8CC),
    skyBlendStrength: 0.56,
    hillBackTint: Color(0xFFCCA382),
    hillFrontTint: Color(0xFF88B48B),
    hillBlendStrength: 0.34,
    ambientTint: Color(0xFFFFDDB8),
    ambientAlpha: 0.11,
    sunXFraction: 0.15,
    sunYFraction: 0.31,
    sunCoreColor: Color(0xFFFFFDF4),
    sunMidColor: Color(0xFFFFDDA6),
    sunRayColor: Color(0xFFFFD39A),
    shadowOffsetU: 0.088,
    shadowOffsetV: 0.044,
    shadowStrengthScale: 0.94,
    lightDirU: -0.82,
    lightDirV: 0.57,
    grassTint: Color(0xFFFFE4BE),
    grassTintStrength: 0.12,
    isDarkAtmosphere: false,
  ),
  noon(
    code: 'noon',
    labelVi: 'Trưa',
    fullLabelVi: 'Ban trưa',
    icon: Icons.wb_sunny_rounded,
    accentColor: Color(0xFF0284C7),
    skyTopTint: Color(0xFF38BDF8),
    skyMidTint: Color(0xFFBAE6FD),
    skyBottomTint: Color(0xFFF4FBFF),
    skyBlendStrength: 0.10,
    hillBackTint: Color(0xFF86EFAC),
    hillFrontTint: Color(0xFF4ADE80),
    hillBlendStrength: 0.0,
    ambientTint: Color(0xFFFFFFFF),
    ambientAlpha: 0.0,
    sunXFraction: 0.48,
    sunYFraction: 0.14,
    sunCoreColor: Color(0xFFFFFFFF),
    sunMidColor: Color(0xFFFFF4B8),
    sunRayColor: Color(0xFFFFF6C7),
    shadowOffsetU: 0.022,
    shadowOffsetV: 0.032,
    shadowStrengthScale: 1.14,
    lightDirU: -0.35,
    lightDirV: 0.93,
    grassTint: Color(0xFFFFFFFF),
    grassTintStrength: 0.0,
    isDarkAtmosphere: false,
  ),
  sunset(
    code: 'sunset',
    labelVi: 'Chiều',
    fullLabelVi: 'Hoàng hôn',
    icon: Icons.wb_twilight_rounded,
    accentColor: Color(0xFFD9482B),
    skyTopTint: Color(0xFF423676),
    skyMidTint: Color(0xFFDA6B50),
    skyBottomTint: Color(0xFFFCC36E),
    skyBlendStrength: 0.78,
    hillBackTint: Color(0xFF7D4B69),
    hillFrontTint: Color(0xFF5D4652),
    hillBlendStrength: 0.52,
    ambientTint: Color(0xFFFB923C),
    ambientAlpha: 0.17,
    sunXFraction: 0.80,
    sunYFraction: 0.33,
    sunCoreColor: Color(0xFFFFF2C2),
    sunMidColor: Color(0xFFFB923C),
    sunRayColor: Color(0xFFFDBA74),
    shadowOffsetU: -0.145,
    shadowOffsetV: 0.072,
    shadowStrengthScale: 1.06,
    lightDirU: 0.86,
    lightDirV: 0.51,
    grassTint: Color(0xFFF59E0B),
    grassTintStrength: 0.22,
    isDarkAtmosphere: false,
  ),
  night(
    code: 'night',
    labelVi: 'Đêm',
    fullLabelVi: 'Ban đêm',
    icon: Icons.nights_stay_rounded,
    accentColor: Color(0xFF6366F1),
    skyTopTint: Color(0xFF070C1F),
    skyMidTint: Color(0xFF131E42),
    skyBottomTint: Color(0xFF23325C),
    skyBlendStrength: 0.88,
    hillBackTint: Color(0xFF162445),
    hillFrontTint: Color(0xFF0F1B33),
    hillBlendStrength: 0.82,
    ambientTint: Color(0xFF0F172A),
    ambientAlpha: 0.32,
    sunXFraction: 0.56,
    sunYFraction: 0.20,
    sunCoreColor: Color(0xFFE0E7FF),
    sunMidColor: Color(0xFFA5B4FC),
    sunRayColor: Color(0xFF818CF8),
    shadowOffsetU: 0.055,
    shadowOffsetV: 0.055,
    shadowStrengthScale: 0.62,
    lightDirU: 0.42,
    lightDirV: 0.90,
    grassTint: Color(0xFF0E1A38),
    grassTintStrength: 0.46,
    isDarkAtmosphere: true,
  );

  final String code;
  final String labelVi;
  final String fullLabelVi;
  final IconData icon;
  final Color accentColor;
  final Color skyTopTint;
  final Color skyMidTint;
  final Color skyBottomTint;
  final double skyBlendStrength;
  final Color hillBackTint;
  final Color hillFrontTint;
  final double hillBlendStrength;
  final Color ambientTint;
  final double ambientAlpha;
  final double sunXFraction;
  final double sunYFraction;
  final Color sunCoreColor;
  final Color sunMidColor;
  final Color sunRayColor;
  final double shadowOffsetU;
  final double shadowOffsetV;
  final double shadowStrengthScale;
  final double lightDirU;
  final double lightDirV;
  final Color grassTint;
  final double grassTintStrength;
  final bool isDarkAtmosphere;

  const FarmDayPhase({
    required this.code,
    required this.labelVi,
    required this.fullLabelVi,
    required this.icon,
    required this.accentColor,
    required this.skyTopTint,
    required this.skyMidTint,
    required this.skyBottomTint,
    required this.skyBlendStrength,
    required this.hillBackTint,
    required this.hillFrontTint,
    required this.hillBlendStrength,
    required this.ambientTint,
    required this.ambientAlpha,
    required this.sunXFraction,
    required this.sunYFraction,
    required this.sunCoreColor,
    required this.sunMidColor,
    required this.sunRayColor,
    required this.shadowOffsetU,
    required this.shadowOffsetV,
    required this.shadowStrengthScale,
    required this.lightDirU,
    required this.lightDirV,
    required this.grassTint,
    required this.grassTintStrength,
    required this.isDarkAtmosphere,
  });

  /// Tự nhận diện pha ngày đêm theo giờ địa phương:
  /// Sáng 5–10h, Trưa 11–15h, Hoàng hôn 16–18h, Đêm 19–4h.
  static FarmDayPhase fromHour(int hour) {
    final h = ((hour % 24) + 24) % 24;
    if (h >= 5 && h <= 10) return FarmDayPhase.morning;
    if (h >= 11 && h <= 15) return FarmDayPhase.noon;
    if (h >= 16 && h <= 18) return FarmDayPhase.sunset;
    return FarmDayPhase.night;
  }

  static FarmDayPhase fromDateTime([DateTime? dateTime]) =>
      fromHour((dateTime ?? DateTime.now()).hour);

  FarmDayPhase get next =>
      FarmDayPhase.values[(index + 1) % FarmDayPhase.values.length];
}

/// Thông số ánh sáng nội suy mượt giữa 2 pha ngày đêm (dùng chung cho bầu trời & mặt luống 3D).
class FarmDayLightingSample {
  final Color skyTopTint;
  final Color skyMidTint;
  final Color skyBottomTint;
  final double skyBlendStrength;
  final Color hillBackTint;
  final Color hillFrontTint;
  final double hillBlendStrength;
  final Color ambientTint;
  final double ambientAlpha;
  final double sunXFraction;
  final double sunYFraction;
  final Color sunCoreColor;
  final Color sunMidColor;
  final Color sunRayColor;
  final double shadowOffsetU;
  final double shadowOffsetV;
  final double shadowStrengthScale;
  final double lightDirU;
  final double lightDirV;
  final Color grassTint;
  final double grassTintStrength;
  final double morningStrength;
  final double sunsetStrength;
  final double nightStrength;

  const FarmDayLightingSample({
    required this.skyTopTint,
    required this.skyMidTint,
    required this.skyBottomTint,
    required this.skyBlendStrength,
    required this.hillBackTint,
    required this.hillFrontTint,
    required this.hillBlendStrength,
    required this.ambientTint,
    required this.ambientAlpha,
    required this.sunXFraction,
    required this.sunYFraction,
    required this.sunCoreColor,
    required this.sunMidColor,
    required this.sunRayColor,
    required this.shadowOffsetU,
    required this.shadowOffsetV,
    required this.shadowStrengthScale,
    required this.lightDirU,
    required this.lightDirV,
    required this.grassTint,
    required this.grassTintStrength,
    required this.morningStrength,
    required this.sunsetStrength,
    required this.nightStrength,
  });

  double get lanternGlow =>
      (nightStrength + sunsetStrength * 0.24).clamp(0.0, 1.0);

  double get fireflyStrength =>
      (nightStrength + sunsetStrength * 0.14).clamp(0.0, 1.0);

  double get daylightFactor => (1.0 - nightStrength).clamp(0.0, 1.0);

  static FarmDayLightingSample lerp(
    FarmDayPhase from,
    FarmDayPhase to,
    double t,
  ) {
    final f = t.clamp(0.0, 1.0);
    double d(double a, double b) => a + (b - a) * f;
    double indicator(FarmDayPhase target) =>
        d(from == target ? 1.0 : 0.0, to == target ? 1.0 : 0.0);

    return FarmDayLightingSample(
      skyTopTint: Color.lerp(from.skyTopTint, to.skyTopTint, f)!,
      skyMidTint: Color.lerp(from.skyMidTint, to.skyMidTint, f)!,
      skyBottomTint: Color.lerp(from.skyBottomTint, to.skyBottomTint, f)!,
      skyBlendStrength: d(from.skyBlendStrength, to.skyBlendStrength),
      hillBackTint: Color.lerp(from.hillBackTint, to.hillBackTint, f)!,
      hillFrontTint: Color.lerp(from.hillFrontTint, to.hillFrontTint, f)!,
      hillBlendStrength: d(from.hillBlendStrength, to.hillBlendStrength),
      ambientTint: Color.lerp(from.ambientTint, to.ambientTint, f)!,
      ambientAlpha: d(from.ambientAlpha, to.ambientAlpha),
      sunXFraction: d(from.sunXFraction, to.sunXFraction),
      sunYFraction: d(from.sunYFraction, to.sunYFraction),
      sunCoreColor: Color.lerp(from.sunCoreColor, to.sunCoreColor, f)!,
      sunMidColor: Color.lerp(from.sunMidColor, to.sunMidColor, f)!,
      sunRayColor: Color.lerp(from.sunRayColor, to.sunRayColor, f)!,
      shadowOffsetU: d(from.shadowOffsetU, to.shadowOffsetU),
      shadowOffsetV: d(from.shadowOffsetV, to.shadowOffsetV),
      shadowStrengthScale: d(from.shadowStrengthScale, to.shadowStrengthScale),
      lightDirU: d(from.lightDirU, to.lightDirU),
      lightDirV: d(from.lightDirV, to.lightDirV),
      grassTint: Color.lerp(from.grassTint, to.grassTint, f)!,
      grassTintStrength: d(from.grassTintStrength, to.grassTintStrength),
      morningStrength: indicator(FarmDayPhase.morning),
      sunsetStrength: indicator(FarmDayPhase.sunset),
      nightStrength: indicator(FarmDayPhase.night),
    );
  }
}

/// 8 chế độ thời tiết trực quan cho sân khấu vườn 3D Isometric,
/// đồng bộ trực tiếp với cảm biến Open-Meteo thực địa và phản ứng vật lý gió/lá/quả.
enum FarmWeatherMode {
  sunny(
    code: 'sunny',
    labelVi: 'Nắng đẹp',
    shortLabelVi: 'Nắng đẹp',
    icon: Icons.wb_sunny_rounded,
    accentColor: Color(0xFFD97706),
    chipTint: Color(0xFFFFF8E6),
    skyTop: Color(0xFF5FB4F5),
    skyMid: Color(0xFFADE0FF),
    skyBottom: Color(0xFFFFF7E2),
    horizonHillBack: Color(0xFF9ACFA8),
    horizonHillFront: Color(0xFF7EC193),
    ambientOverlay: Color(0xFFFFF3C4),
    ambientAlpha: 0.08,
    shadowStrength: 1.0,
    soilWetness: 0.0,
    sunIntensity: 1.0,
    windBase: 0.28,
    gustAmplitude: 0.16,
    gustFrequency: 1.35,
    turbulence: 0.18,
    rainDropWeight: 0.0,
    defaultWindKmh: 7.5,
    previewTempC: 26.5,
    previewHumidityPct: 62,
    previewStatusVi: 'Tốt',
    previewStatusColor: Color(0xFF16A34A),
  ),
  hotSunny(
    code: 'hotSunny',
    labelVi: 'Nắng gắt',
    shortLabelVi: 'Nắng gắt',
    icon: Icons.wb_incandescent_rounded,
    accentColor: Color(0xFFEA580C),
    chipTint: Color(0xFFFFEFE6),
    skyTop: Color(0xFFE9963A),
    skyMid: Color(0xFFF9CA7A),
    skyBottom: Color(0xFFFFF4D6),
    horizonHillBack: Color(0xFFB5B781),
    horizonHillFront: Color(0xFF98A96B),
    ambientOverlay: Color(0xFFFFB74D),
    ambientAlpha: 0.14,
    shadowStrength: 1.15,
    soilWetness: 0.0,
    sunIntensity: 1.35,
    windBase: 0.22,
    gustAmplitude: 0.20,
    gustFrequency: 1.15,
    turbulence: 0.26,
    rainDropWeight: 0.0,
    defaultWindKmh: 9.0,
    previewTempC: 36.5,
    previewHumidityPct: 42,
    previewStatusVi: 'Giảm EC',
    previewStatusColor: Color(0xFFEA580C),
  ),
  partlyCloudy(
    code: 'partlyCloudy',
    labelVi: 'Có mây',
    shortLabelVi: 'Có mây',
    icon: Icons.cloud_queue_rounded,
    accentColor: Color(0xFF2563EB),
    chipTint: Color(0xFFEFF6FF),
    skyTop: Color(0xFF7BB3DF),
    skyMid: Color(0xFFBCDCF2),
    skyBottom: Color(0xFFEDF6FB),
    horizonHillBack: Color(0xFF91BDAA),
    horizonHillFront: Color(0xFF74AC96),
    ambientOverlay: Color(0xFFDCEEFB),
    ambientAlpha: 0.06,
    shadowStrength: 0.72,
    soilWetness: 0.08,
    sunIntensity: 0.65,
    windBase: 0.42,
    gustAmplitude: 0.24,
    gustFrequency: 1.55,
    turbulence: 0.28,
    rainDropWeight: 0.0,
    defaultWindKmh: 12.0,
    previewTempC: 24.5,
    previewHumidityPct: 70,
    previewStatusVi: 'Tốt',
    previewStatusColor: Color(0xFF16A34A),
  ),
  drizzle(
    code: 'drizzle',
    labelVi: 'Mưa phùn',
    shortLabelVi: 'Mưa phùn',
    icon: Icons.grain_rounded,
    accentColor: Color(0xFF0E7490),
    chipTint: Color(0xFFECFEFF),
    skyTop: Color(0xFF83A2B3),
    skyMid: Color(0xFFB0C8D4),
    skyBottom: Color(0xFFDDEAEF),
    horizonHillBack: Color(0xFF80A59B),
    horizonHillFront: Color(0xFF699187),
    ambientOverlay: Color(0xFFC7E2EB),
    ambientAlpha: 0.14,
    shadowStrength: 0.45,
    soilWetness: 0.48,
    sunIntensity: 0.15,
    windBase: 0.34,
    gustAmplitude: 0.18,
    gustFrequency: 1.45,
    turbulence: 0.22,
    rainDropWeight: 0.22,
    defaultWindKmh: 10.0,
    previewTempC: 21.5,
    previewHumidityPct: 86,
    previewStatusVi: 'Cân nhắc',
    previewStatusColor: Color(0xFFD97706),
  ),
  rain(
    code: 'rain',
    labelVi: 'Mưa rào',
    shortLabelVi: 'Mưa rào',
    icon: Icons.water_drop_rounded,
    accentColor: Color(0xFF0284C7),
    chipTint: Color(0xFFE0F2FE),
    skyTop: Color(0xFF567692),
    skyMid: Color(0xFF809EB7),
    skyBottom: Color(0xFFBDD0DF),
    horizonHillBack: Color(0xFF668A86),
    horizonHillFront: Color(0xFF527875),
    ambientOverlay: Color(0xFF93C5FD),
    ambientAlpha: 0.13,
    shadowStrength: 0.32,
    soilWetness: 0.78,
    sunIntensity: 0.05,
    windBase: 0.62,
    gustAmplitude: 0.36,
    gustFrequency: 2.0,
    turbulence: 0.45,
    rainDropWeight: 0.55,
    defaultWindKmh: 16.0,
    previewTempC: 22.0,
    previewHumidityPct: 90,
    previewStatusVi: 'Tránh phun',
    previewStatusColor: Color(0xFFDC2626),
  ),
  heavyRain(
    code: 'heavyRain',
    labelVi: 'Mưa nặng hạt',
    shortLabelVi: 'Mưa to',
    icon: Icons.cloudy_snowing,
    accentColor: Color(0xFF1D4ED8),
    chipTint: Color(0xFFE0E7FF),
    skyTop: Color(0xFF394F66),
    skyMid: Color(0xFF59738D),
    skyBottom: Color(0xFF8DA5BA),
    horizonHillBack: Color(0xFF4D6A6B),
    horizonHillFront: Color(0xFF3C585A),
    ambientOverlay: Color(0xFF64748B),
    ambientAlpha: 0.18,
    shadowStrength: 0.22,
    soilWetness: 1.0,
    sunIntensity: 0.0,
    windBase: 0.88,
    gustAmplitude: 0.54,
    gustFrequency: 2.45,
    turbulence: 0.68,
    rainDropWeight: 0.85,
    defaultWindKmh: 22.0,
    previewTempC: 20.5,
    previewHumidityPct: 95,
    previewStatusVi: 'Tránh phun',
    previewStatusColor: Color(0xFFDC2626),
  ),
  storm(
    code: 'storm',
    labelVi: 'Bão giông',
    shortLabelVi: 'Bão giông',
    icon: Icons.thunderstorm_rounded,
    accentColor: Color(0xFF4F46E5),
    chipTint: Color(0xFFEDE9FE),
    skyTop: Color(0xFF1D283A),
    skyMid: Color(0xFF31445E),
    skyBottom: Color(0xFF596F89),
    horizonHillBack: Color(0xFF33494D),
    horizonHillFront: Color(0xFF25393E),
    ambientOverlay: Color(0xFF334155),
    ambientAlpha: 0.24,
    shadowStrength: 0.16,
    soilWetness: 1.0,
    sunIntensity: 0.0,
    windBase: 1.38,
    gustAmplitude: 0.96,
    gustFrequency: 3.15,
    turbulence: 1.0,
    rainDropWeight: 1.0,
    defaultWindKmh: 38.0,
    previewTempC: 19.5,
    previewHumidityPct: 96,
    previewStatusVi: 'Cảnh báo bão',
    previewStatusColor: Color(0xFFDC2626),
  ),
  fog(
    code: 'fog',
    labelVi: 'Sương sớm',
    shortLabelVi: 'Sương sớm',
    icon: Icons.foggy,
    accentColor: Color(0xFF0F766E),
    chipTint: Color(0xFFF0FDFA),
    skyTop: Color(0xFF93B1BE),
    skyMid: Color(0xFFC5DAE0),
    skyBottom: Color(0xFFEAF3F2),
    horizonHillBack: Color(0xFF9DB9B6),
    horizonHillFront: Color(0xFF84A7A4),
    ambientOverlay: Color(0xFFE2F1F3),
    ambientAlpha: 0.22,
    shadowStrength: 0.35,
    soilWetness: 0.38,
    sunIntensity: 0.28,
    windBase: 0.14,
    gustAmplitude: 0.08,
    gustFrequency: 0.85,
    turbulence: 0.10,
    rainDropWeight: 0.05,
    defaultWindKmh: 4.0,
    previewTempC: 17.5,
    previewHumidityPct: 93,
    previewStatusVi: 'Phòng nấm',
    previewStatusColor: Color(0xFFD97706),
  );

  final String code;
  final String labelVi;
  final String shortLabelVi;
  final IconData icon;
  final Color accentColor;
  final Color chipTint;
  final Color skyTop;
  final Color skyMid;
  final Color skyBottom;
  final Color horizonHillBack;
  final Color horizonHillFront;
  final Color ambientOverlay;
  final double ambientAlpha;
  final double shadowStrength;
  final double soilWetness;
  final double sunIntensity;
  final double windBase;
  final double gustAmplitude;
  final double gustFrequency;
  final double turbulence;
  final double rainDropWeight;
  final double defaultWindKmh;
  final double previewTempC;
  final int previewHumidityPct;
  final String previewStatusVi;
  final Color previewStatusColor;

  const FarmWeatherMode({
    required this.code,
    required this.labelVi,
    required this.shortLabelVi,
    required this.icon,
    required this.accentColor,
    required this.chipTint,
    required this.skyTop,
    required this.skyMid,
    required this.skyBottom,
    required this.horizonHillBack,
    required this.horizonHillFront,
    required this.ambientOverlay,
    required this.ambientAlpha,
    required this.shadowStrength,
    required this.soilWetness,
    required this.sunIntensity,
    required this.windBase,
    required this.gustAmplitude,
    required this.gustFrequency,
    required this.turbulence,
    required this.rainDropWeight,
    required this.defaultWindKmh,
    required this.previewTempC,
    required this.previewHumidityPct,
    required this.previewStatusVi,
    required this.previewStatusColor,
  });

  bool get isDarkSky =>
      this == FarmWeatherMode.heavyRain || this == FarmWeatherMode.storm;

  bool get isPrecipitation =>
      this == FarmWeatherMode.drizzle ||
      this == FarmWeatherMode.rain ||
      this == FarmWeatherMode.heavyRain ||
      this == FarmWeatherMode.storm;

  /// Ánh xạ tự động dữ liệu thời tiết thực địa Open-Meteo sang 1 trong 8 chế độ 3D.
  static FarmWeatherMode fromAdvisory(WeatherAdvisory? weather) {
    if (weather == null) return FarmWeatherMode.sunny;
    final cond = weather.conditionVi.toLowerCase();
    final rainPct = weather.rainProbabilityPct;
    final wind = weather.windSpeedKmh;
    final temp = weather.temperatureC;
    final hum = weather.humidityPct;

    if (cond.contains('bão') ||
        cond.contains('giông') ||
        cond.contains('dông') ||
        cond.contains('sấm') ||
        wind >= 30.0 ||
        (rainPct >= 75 && wind >= 22.0)) {
      return FarmWeatherMode.storm;
    }
    if (cond.contains('mưa to') ||
        cond.contains('mưa nặng') ||
        cond.contains('mưa lớn') ||
        (weather.recommendedWeatherScenario == 'heavyRain' && rainPct >= 75)) {
      return FarmWeatherMode.heavyRain;
    }
    if (cond.contains('mưa phùn') ||
        cond.contains('lất phất') ||
        (rainPct >= 38 && rainPct < 55 && hum >= 82)) {
      return FarmWeatherMode.drizzle;
    }
    if (cond.contains('mưa') ||
        weather.recommendedWeatherScenario == 'heavyRain' ||
        rainPct >= 55) {
      return FarmWeatherMode.rain;
    }
    if (cond.contains('sương') ||
        (hum >= 88 && wind < 8.5 && rainPct < 42 && temp <= 24.0)) {
      return FarmWeatherMode.fog;
    }
    if (weather.recommendedWeatherScenario == 'extremeSunny' ||
        temp >= 32.5 ||
        cond.contains('nắng gắt')) {
      return FarmWeatherMode.hotSunny;
    }
    if (cond.contains('nhiều mây') ||
        (cond.contains('mây') && !cond.contains('ít mây')) ||
        (rainPct >= 28 && rainPct < 55)) {
      return FarmWeatherMode.partlyCloudy;
    }
    return FarmWeatherMode.sunny;
  }
}

/// Dữ liệu gió tức thời tại một tọa độ `(u, v)` trên vườn 3D.
class WindSample3D {
  /// Độ uốn ngang theo hướng gió (px cơ bản ở đơn vị chuẩn).
  final double swayX;

  /// Độ rung dọc / trĩu nhẹ do gió & hạt mưa.
  final double swayY;

  /// Cường độ cơn gió giật tức thời `[0..2.2]`.
  final double gustIntensity;

  /// Độ trĩu xuống do sức nặng giọt mưa `[0..1]`.
  final double rainDroop;

  const WindSample3D({
    required this.swayX,
    required this.swayY,
    required this.gustIntensity,
    required this.rainDroop,
  });
}

/// Bộ tính toán vật lý gió liên tục + trường sóng giật lan truyền trên luống cây.
class WeatherWindPhysics {
  WeatherWindPhysics._();

  /// Tính trường gió tại vị trí `(u, v)` tại thời điểm `timeSec` (giây liên tục).
  /// Kết hợp sóng gió di chuyển theo không gian, đa điều hòa bất đồng bộ và gió giật bão.
  static WindSample3D sampleAt({
    required double u,
    required double v,
    required double timeSec,
    required FarmWeatherMode mode,
    double? liveWindKmh,
    int plantSeed = 0,
  }) {
    final effectiveKmh = liveWindKmh ?? mode.defaultWindKmh;
    final kmhFactor = (0.72 + (effectiveKmh / 24.0)).clamp(0.75, 1.85);
    final phaseShift = (plantSeed % 97) * 0.137;

    // Hướng gió chủ đạo thổi chéo từ trái-sau sang phải-trước trong mặt phẳng 3D
    final spatialCoord = u * 1.65 - v * 1.15;

    // Sóng gió chính di chuyển qua khu vườn
    final primaryWave = math.sin(
      timeSec * mode.gustFrequency - spatialCoord * 1.9 + phaseShift * 0.45,
    );
    // Sóng điều hòa phụ tạo cảm giác gió tự nhiên không bao giờ lặp máy móc
    final secondaryWave = math.sin(
      timeSec * (mode.gustFrequency * 1.79 + 0.35) -
          spatialCoord * 2.8 +
          phaseShift * 1.15,
    );
    // Sóng chậm tạo chu kỳ lặng - mạnh
    final slowEnvelope =
        0.65 + 0.35 * math.sin(timeSec * 0.52 - spatialCoord * 0.65);

    // Trong bão giông: bổ sung các đợt gió giật sắc nét (squall bursts)
    double squall = 0.0;
    if (mode == FarmWeatherMode.storm) {
      final rawSquall = math.sin(timeSec * 1.18 - spatialCoord * 0.9);
      if (rawSquall > 0) {
        squall = rawSquall * rawSquall * rawSquall * 0.95;
      }
    } else if (mode == FarmWeatherMode.heavyRain) {
      final rawSquall = math.sin(timeSec * 0.95 - spatialCoord * 0.8);
      if (rawSquall > 0) {
        squall = rawSquall * rawSquall * 0.35;
      }
    }

    final gustCombined = (primaryWave * 0.62 + secondaryWave * 0.38) *
            mode.gustAmplitude *
            slowEnvelope +
        squall;

    // Biên độ nghiêng theo hướng gió chính (luôn có thành phần đẩy theo gió + dao động ngược nhẹ)
    final steadyLean = mode.windBase * 0.48 * slowEnvelope;
    final totalHorizontal = (steadyLean + gustCombined) * kmhFactor;

    // Thành phần rung dọc và trĩu nhẹ khi mưa đập lên tán lá
    final rainImpactJitter = mode.rainDropWeight > 0
        ? math.sin(timeSec * 9.5 + phaseShift * 3.7).abs() *
            mode.rainDropWeight *
            0.22
        : 0.0;
    final swayY = (math.cos(timeSec * mode.gustFrequency * 1.3 + phaseShift) *
            0.12 *
            mode.turbulence) +
        rainImpactJitter;

    return WindSample3D(
      swayX: totalHorizontal,
      swayY: swayY,
      gustIntensity: (steadyLean.abs() + gustCombined.abs()).clamp(0.0, 2.4),
      rainDroop: mode.rainDropWeight,
    );
  }

  /// Tính cường độ chớp sáng sấm sét `[0..1]` trong chế độ `storm` (chu kỳ tự nhiên, nháy kép).
  static double lightningFlashAt(double timeSec) {
    const cycle = 5.6;
    final phase = timeSec % cycle;
    // Nháy chính ở 1.25s và nháy hồi âm nhỏ ở 1.46s
    if (phase >= 1.22 && phase <= 1.38) {
      final local = (phase - 1.22) / 0.16;
      return math.sin(local * math.pi).clamp(0.0, 1.0);
    }
    if (phase >= 1.43 && phase <= 1.56) {
      final local = (phase - 1.43) / 0.13;
      return (math.sin(local * math.pi) * 0.68).clamp(0.0, 1.0);
    }
    return 0.0;
  }

  /// Chỉ số tia sét hiện tại để thay đổi hình nhánh mỗi chu kỳ chớp.
  static int lightningBoltSeedAt(double timeSec) => (timeSec / 5.6).floor();
}

/// Dữ liệu hạt thời tiết định trước (không cấp phát lại mỗi khung hình).
class _WeatherParticleSeed {
  final double x;
  final double y;
  final double speed;
  final double size;
  final double phase;
  final double depth; // 0.0 = xa, 1.0 = gần

  const _WeatherParticleSeed({
    required this.x,
    required this.y,
    required this.speed,
    required this.size,
    required this.phase,
    required this.depth,
  });
}

/// Bộ vẽ thời tiết 3D nhiều lớp cho sân khấu vườn Isometric.
/// Tách rõ 3 lớp để sân khấu kẹp mô hình luống cây vào giữa:
/// 1) `paintBackdrop` — bầu trời, mặt trời/tia sáng, mây, đồi xa, sương sau, mưa xa
/// 2) `paintSurfaceOverlay` — bóng mây trôi, vũng nước phản chiếu, vòng sóng mưa bắn, sóng nhiệt, sương đọng
/// 3) `paintForeground` — hạt phấn/bụi nắng, màn mưa gần, tia sét phân nhánh, dải gió xoáy, lá bay, sương tiền cảnh
class WeatherEffects3DRenderer {
  WeatherEffects3DRenderer._();

  static final List<_WeatherParticleSeed> _rainSeeds = List.generate(42, (i) {
    final r1 = _hash(i * 17 + 3);
    final r2 = _hash(i * 31 + 11);
    final r3 = _hash(i * 47 + 7);
    final r4 = _hash(i * 61 + 19);
    final depth = (i % 3) / 2.0; // 0.0, 0.5, 1.0
    return _WeatherParticleSeed(
      x: r1,
      y: r2,
      speed: 0.72 + r3 * 0.55 + depth * 0.48,
      size: 0.7 + r4 * 0.65 + depth * 0.45,
      phase: r3 * math.pi * 2.0,
      depth: depth,
    );
  });

  static final List<_WeatherParticleSeed> _moteSeeds = List.generate(18, (i) {
    return _WeatherParticleSeed(
      x: _hash(i * 23 + 5),
      y: _hash(i * 41 + 13),
      speed: 0.25 + _hash(i * 59 + 2) * 0.45,
      size: 1.4 + _hash(i * 71 + 9) * 2.4,
      phase: _hash(i * 83 + 17) * math.pi * 2.0,
      depth: _hash(i * 19 + 29),
    );
  });

  static final List<_WeatherParticleSeed> _leafSeeds = List.generate(9, (i) {
    return _WeatherParticleSeed(
      x: _hash(i * 37 + 1),
      y: 0.14 + _hash(i * 53 + 6) * 0.74,
      speed: 0.58 + _hash(i * 67 + 14) * 0.55,
      size: 4.5 + _hash(i * 79 + 21) * 4.2,
      phase: _hash(i * 89 + 4) * math.pi * 2.0,
      depth: _hash(i * 29 + 11),
    );
  });

  static final List<_WeatherParticleSeed> _splashSeeds = List.generate(14, (i) {
    return _WeatherParticleSeed(
      x: -0.82 + _hash(i * 43 + 9) * 1.64,
      y: -0.82 + _hash(i * 67 + 3) * 1.64,
      speed: 1.15 + _hash(i * 29 + 17) * 0.75,
      size: 0.75 + _hash(i * 13 + 7) * 0.6,
      phase: _hash(i * 97 + 5),
      depth: _hash(i * 31 + 2),
    );
  });

  static final List<_WeatherParticleSeed> _starSeeds = List.generate(24, (i) {
    return _WeatherParticleSeed(
      x: 0.03 + _hash(i * 29 + 7) * 0.94,
      y: 0.04 + _hash(i * 53 + 19) * 0.50,
      speed: 1.2 + _hash(i * 71 + 3) * 2.4,
      size: 0.65 + _hash(i * 37 + 11) * 1.45,
      phase: _hash(i * 83 + 5) * math.pi * 2.0,
      depth: _hash(i * 19 + 41),
    );
  });

  static final List<_WeatherParticleSeed> _fireflySeeds = List.generate(12, (i) {
    return _WeatherParticleSeed(
      x: 0.12 + _hash(i * 41 + 13) * 0.76,
      y: 0.34 + _hash(i * 61 + 23) * 0.44,
      speed: 0.38 + _hash(i * 23 + 7) * 0.52,
      size: 1.6 + _hash(i * 47 + 3) * 1.8,
      phase: _hash(i * 89 + 17) * math.pi * 2.0,
      depth: _hash(i * 31 + 29),
    );
  });

  static double _hash(int n) {
    final s = math.sin(n * 12.9898 + 78.233) * 43758.5453;
    return s - s.floorToDouble();
  }

  /// Lớp 1: Bầu trời 4 pha ngày đêm + thời tiết, sao/trăng, mặt trời/tia sáng, mây, đồi xa, sương & mưa hậu cảnh.
  static void paintBackdrop({
    required Canvas canvas,
    required Size size,
    required FarmWeatherMode mode,
    required FarmWeatherMode previousMode,
    required double transitionT,
    required double timeSec,
    FarmDayPhase dayPhase = FarmDayPhase.noon,
    FarmDayPhase? previousDayPhase,
    double dayPhaseTransitionT = 1.0,
  }) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    final t = transitionT.clamp(0.0, 1.0);
    final lighting = FarmDayLightingSample.lerp(
      previousDayPhase ?? dayPhase,
      dayPhase,
      dayPhaseTransitionT,
    );

    final baseSkyTop = Color.lerp(previousMode.skyTop, mode.skyTop, t)!;
    final baseSkyMid = Color.lerp(previousMode.skyMid, mode.skyMid, t)!;
    final baseSkyBottom =
        Color.lerp(previousMode.skyBottom, mode.skyBottom, t)!;
    final baseHillBack =
        Color.lerp(previousMode.horizonHillBack, mode.horizonHillBack, t)!;
    final baseHillFront =
        Color.lerp(previousMode.horizonHillFront, mode.horizonHillFront, t)!;

    // Hòa sắc bầu trời hài hòa giữa pha ngày đêm và thời tiết (trời mưa/bão giữ mây u ám tự nhiên)
    final precipSkyDamp = mode.isPrecipitation
        ? (mode == FarmWeatherMode.storm ? 0.56 : 0.68)
        : (mode == FarmWeatherMode.fog ? 0.66 : 1.0);
    final effectiveSkyBlend = lighting.nightStrength > 0.05
        ? math
            .max(
              lighting.skyBlendStrength * precipSkyDamp,
              lighting.nightStrength * 0.80,
            )
            .clamp(0.0, 0.94)
        : (lighting.skyBlendStrength * precipSkyDamp).clamp(0.0, 0.88);

    final skyTop = Color.lerp(baseSkyTop, lighting.skyTopTint, effectiveSkyBlend)!;
    final skyMid = Color.lerp(baseSkyMid, lighting.skyMidTint, effectiveSkyBlend)!;
    final skyBottom =
        Color.lerp(baseSkyBottom, lighting.skyBottomTint, effectiveSkyBlend)!;

    final hillBlend =
        (lighting.hillBlendStrength * (mode.isPrecipitation ? 0.82 : 1.0))
            .clamp(0.0, 0.88);
    final hillBack =
        Color.lerp(baseHillBack, lighting.hillBackTint, hillBlend)!;
    final hillFront =
        Color.lerp(baseHillFront, lighting.hillFrontTint, hillBlend)!;

    // 1. Nền bầu trời gradient 3 điểm
    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0.0, 0.54, 1.0],
        colors: [skyTop, skyMid, skyBottom],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), skyPaint);

    // Dải hào quang chân trời bình minh đào-vàng / hoàng hôn san hô-hổ phách
    final horizonGlowStrength =
        (lighting.morningStrength * 0.42 + lighting.sunsetStrength * 0.64) *
            (mode.isPrecipitation ? 0.42 : 1.0);
    if (horizonGlowStrength > 0.02) {
      final glowColor = Color.lerp(
        const Color(0xFFFFD8A8),
        const Color(0xFFFB923C),
        lighting.sunsetStrength.clamp(0.0, 1.0),
      )!;
      final glowCenter = Offset(
        w * (lighting.sunsetStrength > lighting.morningStrength ? 0.78 : 0.18),
        h * 0.60,
      );
      canvas.drawRect(
        Rect.fromLTWH(0, 0, w, h),
        Paint()
          ..shader = RadialGradient(
            center: Alignment(
              (glowCenter.dx / w) * 2.0 - 1.0,
              (glowCenter.dy / h) * 2.0 - 1.0,
            ),
            radius: 0.92,
            colors: [
              glowColor.withValues(alpha: horizonGlowStrength * 0.52),
              glowColor.withValues(alpha: horizonGlowStrength * 0.18),
              Colors.transparent,
            ],
            stops: const [0.0, 0.52, 1.0],
          ).createShader(Rect.fromLTWH(0, 0, w, h)),
      );
    }

    // 1.5. Bầu trời sao lấp lánh + trăng lưỡi liềm ban đêm (mờ dịu tự nhiên khi nhiều mây/mưa)
    if (lighting.nightStrength > 0.02) {
      final skyClarity = mode == FarmWeatherMode.storm
          ? 0.18
          : mode == FarmWeatherMode.heavyRain
              ? 0.24
              : mode == FarmWeatherMode.rain
                  ? 0.36
                  : mode == FarmWeatherMode.drizzle ||
                          mode == FarmWeatherMode.fog
                      ? 0.54
                      : mode == FarmWeatherMode.partlyCloudy
                          ? 0.76
                          : 1.0;
      _paintNightSkyStarsAndMoon(
        canvas: canvas,
        size: size,
        timeSec: timeSec,
        nightAlpha: lighting.nightStrength * skyClarity,
        moonAlpha: lighting.nightStrength *
            (mode == FarmWeatherMode.storm ? 0.32 : skyClarity),
      );
    }

    // Chớp sáng bầu trời khi bão giông
    final flash = mode == FarmWeatherMode.storm
        ? WeatherWindPhysics.lightningFlashAt(timeSec) * t
        : 0.0;
    if (flash > 0.01) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, w, h),
        Paint()
          ..color = const Color(0xFFE0F2FE).withValues(alpha: flash * 0.44),
      );
    }

    // 2. Đồi xa mờ tạo chiều sâu không gian (atmospheric depth)
    _paintHorizonHills(canvas, size, hillBack, hillFront, mode, lighting);

    // 3. Hiệu ứng mặt trời & tia nắng (chỉnh góc/màu theo Sáng / Trưa / Hoàng hôn, tắt dần về Đêm)
    final sunPower = _lerpDouble(
          previousMode.sunIntensity,
          mode.sunIntensity,
          t,
        ) *
        lighting.daylightFactor;
    if (sunPower > 0.05) {
      _paintSunAndGodRays(
        canvas: canvas,
        size: size,
        timeSec: timeSec,
        mode: mode,
        sunPower: sunPower,
        lighting: lighting,
      );
    }

    // 4. Mây 3D trôi nhiều tầng (hòa sắc theo Sáng / Trưa / Hoàng hôn / Đêm)
    if (mode == FarmWeatherMode.partlyCloudy ||
        mode == FarmWeatherMode.drizzle ||
        mode == FarmWeatherMode.rain ||
        mode == FarmWeatherMode.heavyRain ||
        mode == FarmWeatherMode.storm) {
      _paintSkyClouds(
        canvas: canvas,
        size: size,
        timeSec: timeSec,
        mode: mode,
        opacity: t,
        lightningFlash: flash,
        lighting: lighting,
      );
    }

    // 5. Lớp sương sớm nền (fog / drizzle)
    if (mode == FarmWeatherMode.fog || mode == FarmWeatherMode.drizzle) {
      _paintMistLayer(
        canvas: canvas,
        size: size,
        timeSec: timeSec,
        isForeground: false,
        strength: (mode == FarmWeatherMode.fog ? 0.65 : 0.30) * t,
        lighting: lighting,
      );
    }

    // 6. Màn mưa hậu cảnh (depth == 0.0)
    if (mode.isPrecipitation) {
      _paintRainLayer(
        canvas: canvas,
        size: size,
        timeSec: timeSec,
        mode: mode,
        foreground: false,
        opacity: t,
        lighting: lighting,
      );
    }
  }

  /// Lớp 2: Hiệu ứng phủ trực tiếp lên mặt đảo cỏ & luống đất (bóng mây, vũng nước, sóng mưa bắn, sóng nhiệt, sương đọng).
  static void paintSurfaceOverlay({
    required Canvas canvas,
    required Size size,
    required FarmWeatherMode mode,
    required double timeSec,
    required Offset Function(double u, double v, [double z]) project,
    required double scale,
    required bool wateringDone,
    FarmDayPhase dayPhase = FarmDayPhase.noon,
    FarmDayPhase? previousDayPhase,
    double dayPhaseTransitionT = 1.0,
    double wateringIntensity = 0.0,
    double islandExtent = 1.0,
  }) {
    final lighting = FarmDayLightingSample.lerp(
      previousDayPhase ?? dayPhase,
      dayPhase,
      dayPhaseTransitionT,
    );

    // 1. Bóng mây trôi loang nhẹ trên mặt vườn (partlyCloudy ban ngày)
    if (mode == FarmWeatherMode.partlyCloudy && lighting.daylightFactor > 0.2) {
      _paintDriftingCloudShadows(
        canvas,
        timeSec,
        project,
        scale,
        strength: lighting.daylightFactor,
        islandExtent: islandExtent,
      );
    }

    // 2. Vũng nước phản chiếu ánh trời / hoàng hôn / ánh trăng (rain / heavyRain / storm)
    if (mode == FarmWeatherMode.rain ||
        mode == FarmWeatherMode.heavyRain ||
        mode == FarmWeatherMode.storm) {
      _paintWetPuddles(
        canvas,
        mode,
        timeSec,
        project,
        scale,
        lighting,
        islandExtent: islandExtent,
      );
    }

    // 3. Sóng vòng bắn giọt mưa trên mặt đất & lá (drizzle / rain / heavyRain / storm)
    if (mode.isPrecipitation) {
      _paintRainSplashes(
        canvas,
        mode,
        timeSec,
        project,
        scale,
        islandExtent: islandExtent,
      );
    }

    // 4. Sóng nhiệt bốc lên từ mặt luống (hotSunny ban ngày)
    if (mode == FarmWeatherMode.hotSunny && lighting.daylightFactor > 0.35) {
      _paintHeatShimmerWaves(
        canvas,
        timeSec,
        project,
        scale,
        strength: lighting.daylightFactor,
      );
    }

    // 5. Hạt sương mai lấp lánh trên tán & luống (morning / fog / drizzle / watering)
    if (mode == FarmWeatherMode.fog ||
        mode == FarmWeatherMode.drizzle ||
        wateringDone ||
        wateringIntensity > 0.08 ||
        lighting.morningStrength > 0.25) {
      _paintMorningDewGlints(
        canvas: canvas,
        timeSec: timeSec,
        project: project,
        scale: scale,
        intense: mode == FarmWeatherMode.fog || wateringIntensity > 0.35,
        warmTint: lighting.morningStrength > 0.35 && wateringIntensity < 0.2,
        islandExtent: islandExtent,
      );
    }
  }

  /// Lớp 3: Tiền cảnh trước cây trồng — phấn hoa, đom đóm đêm, màn mưa trước, sét đánh, gió xoáy, lá bay, sương tiền cảnh.
  static void paintForeground({
    required Canvas canvas,
    required Size size,
    required FarmWeatherMode mode,
    required double timeSec,
    FarmDayPhase dayPhase = FarmDayPhase.noon,
    FarmDayPhase? previousDayPhase,
    double dayPhaseTransitionT = 1.0,
  }) {
    final lighting = FarmDayLightingSample.lerp(
      previousDayPhase ?? dayPhase,
      dayPhase,
      dayPhaseTransitionT,
    );

    // 1. Hạt phấn hoa / bụi nắng trôi nhẹ trong nắng đẹp & nắng gắt (ban ngày)
    if ((mode == FarmWeatherMode.sunny || mode == FarmWeatherMode.hotSunny) &&
        lighting.daylightFactor > 0.15) {
      _paintFloatingMotes(
        canvas,
        size,
        timeSec,
        mode,
        opacityScale: lighting.daylightFactor,
        warmSunset: lighting.sunsetStrength,
      );
    }

    // 1.5. Đom đóm xanh ngọc - vàng óng bay lượn nhẹ phía trên tán cây lúc hoàng hôn/ban đêm
    if (lighting.fireflyStrength > 0.02) {
      final stormDamp = mode == FarmWeatherMode.storm
          ? 0.28
          : mode == FarmWeatherMode.heavyRain
              ? 0.42
              : mode == FarmWeatherMode.rain
                  ? 0.65
                  : 1.0;
      _paintFireflies(
        canvas: canvas,
        size: size,
        timeSec: timeSec,
        strength: lighting.fireflyStrength * stormDamp,
      );
    }

    // 2. Màn mưa tiền cảnh dày & sắc nét
    if (mode.isPrecipitation) {
      _paintRainLayer(
        canvas: canvas,
        size: size,
        timeSec: timeSec,
        mode: mode,
        foreground: true,
        opacity: 1.0,
        lighting: lighting,
      );
    }

    // 3. Bão giông: tia sét phân nhánh + dải gió xoáy + lá cây cuốn bay
    if (mode == FarmWeatherMode.storm) {
      _paintWindRibbons(canvas, size, timeSec);
      _paintFlyingLeaves(canvas, size, timeSec);
      final flash = WeatherWindPhysics.lightningFlashAt(timeSec);
      if (flash > 0.05) {
        _paintForkedLightning(
          canvas: canvas,
          size: size,
          seed: WeatherWindPhysics.lightningBoltSeedAt(timeSec),
          intensity: flash,
        );
      }
    }

    // 4. Sương sớm tiền cảnh trôi cuộn + hào quang bình minh mát
    if (mode == FarmWeatherMode.fog) {
      _paintMistLayer(
        canvas: canvas,
        size: size,
        timeSec: timeSec,
        isForeground: true,
        strength: 0.72,
        lighting: lighting,
      );
    }

    // 5. Lớp hòa sắc môi trường gắn kết toàn cảnh (thời tiết + pha ngày đêm)
    if (mode.ambientAlpha > 0 && lighting.nightStrength < 0.85) {
      final weatherAmbientAlpha =
          mode.ambientAlpha * (1.0 - lighting.nightStrength * 0.65);
      if (weatherAmbientAlpha > 0.005) {
        canvas.drawRect(
          Rect.fromLTWH(0, 0, size.width, size.height),
          Paint()
            ..color = mode.ambientOverlay.withValues(alpha: weatherAmbientAlpha),
        );
      }
    }
    if (lighting.ambientAlpha > 0.005) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width, size.height),
        Paint()
          ..color = lighting.ambientTint.withValues(alpha: lighting.ambientAlpha),
      );
    }
  }

  static void _paintNightSkyStarsAndMoon({
    required Canvas canvas,
    required Size size,
    required double timeSec,
    required double nightAlpha,
    required double moonAlpha,
  }) {
    final w = size.width;
    final h = size.height;

    // 1. Những ngôi sao lấp lánh trên bầu trời chạng vạng - đêm
    if (nightAlpha > 0.02) {
      final dotPaint = Paint();
      final crossPaint = Paint()
        ..strokeWidth = 0.75
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < _starSeeds.length; i++) {
        final s = _starSeeds[i];
        final twinkle =
            0.42 + 0.58 * (0.5 + 0.5 * math.sin(timeSec * s.speed + s.phase));
        final alpha = (twinkle * nightAlpha * (0.55 + s.depth * 0.45))
            .clamp(0.0, 0.96);
        final pos = Offset(s.x * w, s.y * h);
        final starColor = i % 5 == 0
            ? const Color(0xFFFEF08A)
            : i % 4 == 0
                ? const Color(0xFFBAE6FD)
                : const Color(0xFFF8FAFC);

        dotPaint.color = starColor.withValues(alpha: alpha);
        canvas.drawCircle(pos, s.size * 0.85, dotPaint);

        // Chữ thập phát sáng mảnh cho các ngôi sao lớn nhất
        if (i < 6 && twinkle > 0.68) {
          final rayR = s.size * 2.2;
          crossPaint.color = starColor.withValues(alpha: alpha * 0.52);
          canvas.drawLine(
            Offset(pos.dx - rayR, pos.dy),
            Offset(pos.dx + rayR, pos.dy),
            crossPaint,
          );
          canvas.drawLine(
            Offset(pos.dx, pos.dy - rayR),
            Offset(pos.dx, pos.dy + rayR),
            crossPaint,
          );
        }
      }
    }

    // 2. Mặt trăng lưỡi liềm (Crescent Moon) đặt ở khoảng trời thoáng trên giữa-phải
    if (moonAlpha > 0.02) {
      final moonCenter = Offset(w * 0.58, h * 0.20);
      final moonR = (math.min(w, h) * 0.068).clamp(11.0, 18.0);

      // Hào quang ánh trăng dịu
      canvas.drawCircle(
        moonCenter,
        moonR * 3.1,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFE0E7FF).withValues(alpha: 0.34 * moonAlpha),
              const Color(0xFF818CF8).withValues(alpha: 0.14 * moonAlpha),
              Colors.transparent,
            ],
            stops: const [0.0, 0.45, 1.0],
          ).createShader(
            Rect.fromCircle(center: moonCenter, radius: moonR * 3.1),
          ),
      );

      // Hình trăng lưỡi liềm sắc nét bằng Path (không dùng saveLayer để giữ 60fps)
      final crescent = Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: moonCenter, radius: moonR)),
        Path()
          ..addOval(
            Rect.fromCircle(
              center: Offset(moonCenter.dx + moonR * 0.44, moonCenter.dy - moonR * 0.24),
              radius: moonR * 0.90,
            ),
          ),
      );
      canvas.drawPath(
        crescent,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFFFFFBEB).withValues(alpha: 0.98 * moonAlpha),
              const Color(0xFFFEF3C7).withValues(alpha: 0.92 * moonAlpha),
              const Color(0xFFC7D2FE).withValues(alpha: 0.85 * moonAlpha),
            ],
          ).createShader(Rect.fromCircle(center: moonCenter, radius: moonR)),
      );
    }
  }

  static void _paintFireflies({
    required Canvas canvas,
    required Size size,
    required double timeSec,
    required double strength,
  }) {
    final w = size.width;
    final h = size.height;
    final count = _fireflySeeds.length;
    final circlePaint = Paint();

    for (var i = 0; i < count; i++) {
      final s = _fireflySeeds[i];
      final driftX =
          s.x * w + math.sin(timeSec * (0.65 + s.speed * 0.4) + s.phase) * 18.0;
      final driftY = s.y * h +
          math.cos(timeSec * (0.52 + s.speed * 0.35) + s.phase * 1.4) * 12.0;
      final pulse = 0.20 +
          0.80 *
              math.pow(
                0.5 + 0.5 * math.sin(timeSec * (1.8 + s.speed * 1.7) + s.phase),
                1.6,
              );
      final alpha = (pulse * strength).clamp(0.0, 0.95);
      if (alpha < 0.04) continue;

      final pos = Offset(driftX, driftY);
      // Xen kẽ ánh đom đóm xanh ngọc (emerald) và vàng chanh (gold) bằng vòng tròn xếp lớp nhanh (không blur/shader trong vòng lặp)
      final glowColor =
          i.isEven ? const Color(0xFF6EE7B7) : const Color(0xFFFDE047);
      final coreColor =
          i.isEven ? const Color(0xFFD9F99D) : const Color(0xFFFFFBEB);

      circlePaint.color = glowColor.withValues(alpha: alpha * 0.16);
      canvas.drawCircle(pos, s.size * 3.1, circlePaint);

      circlePaint.color = glowColor.withValues(alpha: alpha * 0.38);
      canvas.drawCircle(pos, s.size * 1.65, circlePaint);

      circlePaint.color = coreColor.withValues(alpha: alpha);
      canvas.drawCircle(pos, s.size * 0.72, circlePaint);
    }
  }

  static void _paintHorizonHills(
    Canvas canvas,
    Size size,
    Color backColor,
    Color frontColor,
    FarmWeatherMode mode,
    FarmDayLightingSample lighting,
  ) {
    final w = size.width;
    final h = size.height;
    final baseAlpha = mode == FarmWeatherMode.fog ? 0.24 : 0.34;
    final alphaScale = (baseAlpha + lighting.nightStrength * 0.22 + lighting.sunsetStrength * 0.08)
        .clamp(0.18, 0.62);

    final backPath = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.68)
      ..quadraticBezierTo(w * 0.26, h * 0.54, w * 0.54, h * 0.65)
      ..quadraticBezierTo(w * 0.80, h * 0.74, w, h * 0.58)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      backPath,
      Paint()..color = backColor.withValues(alpha: alphaScale),
    );

    final frontPath = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.76)
      ..quadraticBezierTo(w * 0.32, h * 0.66, w * 0.66, h * 0.76)
      ..quadraticBezierTo(w * 0.86, h * 0.82, w, h * 0.70)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      frontPath,
      Paint()..color = frontColor.withValues(alpha: (alphaScale * 0.88).clamp(0.0, 0.72)),
    );
  }

  static void _paintSunAndGodRays({
    required Canvas canvas,
    required Size size,
    required double timeSec,
    required FarmWeatherMode mode,
    required double sunPower,
    required FarmDayLightingSample lighting,
  }) {
    final w = size.width;
    final h = size.height;
    final isHot = mode == FarmWeatherMode.hotSunny;
    final isFog = mode == FarmWeatherMode.fog;
    final sunCenter = Offset(
      w * lighting.sunXFraction,
      h * (lighting.sunYFraction + (isFog ? 0.05 : 0.0)),
    );
    final phaseRadiusBoost =
        1.0 + lighting.sunsetStrength * 0.16 + lighting.morningStrength * 0.08;
    final sunRadius =
        (math.min(w, h) * (isHot ? 0.105 : 0.082) * phaseRadiusBoost)
            .clamp(13.0, 28.0);

    // 1. Tia nắng volumetric god rays (đổi góc chiếu từ trái-thấp sáng -> trên đỉnh trưa -> raking chiều)
    if (mode == FarmWeatherMode.sunny ||
        mode == FarmWeatherMode.hotSunny ||
        mode == FarmWeatherMode.partlyCloudy ||
        lighting.morningStrength > 0.3 ||
        lighting.sunsetStrength > 0.3) {
      final rayCount = isHot ? 8 : 6;
      final baseRot = timeSec * (isHot ? 0.075 : 0.055);
      final rayLength = math.max(w, h) * 1.18;
      final rayColor = Color.lerp(
        isHot ? const Color(0xFFFFC145) : lighting.sunRayColor,
        const Color(0xFFFB923C),
        lighting.sunsetStrength * 0.55,
      )!;

      // Góc quạt tia nắng xoay theo vị trí mặt trời (trái sang phải buổi sáng, phải sang trái hoàng hôn)
      final startAngle = lighting.sunsetStrength > 0.45
          ? 1.55
          : (lighting.morningStrength > 0.45 ? 0.08 : 0.45);
      final sweepAngle = lighting.sunsetStrength > 0.45
          ? 1.48
          : (lighting.morningStrength > 0.45 ? 1.32 : 2.20);

      for (var i = 0; i < rayCount; i++) {
        final angle = startAngle +
            (i / (rayCount - 1)) * sweepAngle +
            math.sin(baseRot + i) * 0.055;
        final spread = isHot ? 0.105 : 0.084;
        final pulse = 0.72 + 0.28 * math.sin(timeSec * 0.9 + i * 1.3);
        final phaseRayBoost =
            1.0 + lighting.morningStrength * 0.22 + lighting.sunsetStrength * 0.34;
        final alpha =
            ((isHot ? 0.15 : 0.11) * sunPower * pulse * phaseRayBoost)
                .clamp(0.0, 0.26);

        final p1 = Offset(
          sunCenter.dx + math.cos(angle - spread) * rayLength,
          sunCenter.dy + math.sin(angle - spread) * rayLength,
        );
        final p2 = Offset(
          sunCenter.dx + math.cos(angle + spread) * rayLength,
          sunCenter.dy + math.sin(angle + spread) * rayLength,
        );
        final rayPath = Path()
          ..moveTo(sunCenter.dx, sunCenter.dy)
          ..lineTo(p1.dx, p1.dy)
          ..lineTo(p2.dx, p2.dy)
          ..close();

        final rayPaint = Paint()
          ..shader = RadialGradient(
            center: Alignment.center,
            radius: 1.0,
            colors: [
              rayColor.withValues(alpha: alpha),
              rayColor.withValues(alpha: alpha * 0.28),
              Colors.transparent,
            ],
            stops: const [0.0, 0.55, 1.0],
          ).createShader(
            Rect.fromCircle(center: sunCenter, radius: rayLength * 0.74),
          );
        canvas.drawPath(rayPath, rayPaint);
      }
    }

    // 2. Hào quang ngoài của mặt trời
    final clampedPower = sunPower.clamp(0.0, 1.0);
    final haloRadius = sunRadius *
        (isHot
            ? 4.4
            : lighting.sunsetStrength > 0.4
                ? 4.1
                : 3.3);
    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: isFog
            ? [
                lighting.sunCoreColor.withValues(alpha: 0.52 * clampedPower),
                lighting.sunMidColor.withValues(alpha: 0.24 * clampedPower),
                Colors.transparent,
              ]
            : [
                lighting.sunCoreColor.withValues(alpha: 0.84 * clampedPower),
                lighting.sunMidColor.withValues(alpha: 0.42 * clampedPower),
                Color.lerp(
                  const Color(0xFFF97316),
                  const Color(0xFFFBBF24),
                  1.0 - lighting.sunsetStrength,
                )!
                    .withValues(alpha: 0.16 * clampedPower),
                Colors.transparent,
              ],
      ).createShader(Rect.fromCircle(center: sunCenter, radius: haloRadius));
    canvas.drawCircle(sunCenter, haloRadius, haloPaint);

    // 3. Quả cầu mặt trời 3D phát sáng
    if (!isFog) {
      final orbOuter = Color.lerp(
        isHot ? const Color(0xFFF59E0B) : const Color(0xFFFBBF24),
        const Color(0xFFEA580C),
        lighting.sunsetStrength * 0.75,
      )!;
      final orbPaint = Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.25, -0.25),
          colors: [
            lighting.sunCoreColor.withValues(alpha: clampedPower),
            lighting.sunMidColor.withValues(alpha: clampedPower),
            orbOuter.withValues(alpha: clampedPower),
          ],
        ).createShader(Rect.fromCircle(center: sunCenter, radius: sunRadius));
      canvas.drawCircle(sunCenter, sunRadius, orbPaint);

      // Vòng chói lóa (amber glare ring) khi nắng gắt hoặc hoàng hôn rực rỡ
      if (isHot || lighting.sunsetStrength > 0.5) {
        final glarePulse = 1.0 + 0.09 * math.sin(timeSec * 2.4);
        canvas.drawCircle(
          sunCenter,
          sunRadius * 1.48 * glarePulse,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0
            ..color = Color.lerp(
              const Color(0xFFFFE082),
              const Color(0xFFFDBA74),
              lighting.sunsetStrength,
            )!
                .withValues(alpha: 0.48 * clampedPower),
        );
      }
    }
  }

  static void _paintSkyClouds({
    required Canvas canvas,
    required Size size,
    required double timeSec,
    required FarmWeatherMode mode,
    required double opacity,
    required double lightningFlash,
    required FarmDayLightingSample lighting,
  }) {
    final w = size.width;
    final h = size.height;

    final isStorm = mode == FarmWeatherMode.storm;
    final isHeavy = mode == FarmWeatherMode.heavyRain;
    final isRain = mode == FarmWeatherMode.rain;
    final isDrizzle = mode == FarmWeatherMode.drizzle;

    final cloudCount = isStorm || isHeavy ? 5 : (isRain ? 4 : 3);
    final driftSpeed = isStorm
        ? 34.0
        : isHeavy
            ? 22.0
            : isRain
                ? 15.0
                : 9.5;

    var topColor = isStorm
        ? Color.lerp(
            const Color(0xFF475569),
            const Color(0xFFCBD5E1),
            lightningFlash * 0.65,
          )!
        : isHeavy
            ? const Color(0xFF64748B)
            : isRain
                ? const Color(0xFF94A3B8)
                : isDrizzle
                    ? const Color(0xFFCBD5E1)
                    : const Color(0xFFFFFFFF);
    var baseColor = isStorm
        ? const Color(0xFF1E293B)
        : isHeavy
            ? const Color(0xFF334155)
            : isRain
                ? const Color(0xFF64748B)
                : isDrizzle
                    ? const Color(0xFF94A3B8)
                    : const Color(0xFFDCEBFA);

    // Hòa sắc mây theo Sáng (đào ấm) / Hoàng hôn (san hô-vàng đồng) / Đêm (chàm ánh trăng)
    if (lighting.morningStrength > 0.02) {
      topColor = Color.lerp(
        topColor,
        const Color(0xFFFFF1E0),
        lighting.morningStrength * (isStorm ? 0.14 : 0.34),
      )!;
      baseColor = Color.lerp(
        baseColor,
        const Color(0xFFE7BA9A),
        lighting.morningStrength * (isStorm ? 0.12 : 0.28),
      )!;
    }
    if (lighting.sunsetStrength > 0.02) {
      topColor = Color.lerp(
        topColor,
        const Color(0xFFFDA4AF),
        lighting.sunsetStrength * (isStorm ? 0.22 : 0.44),
      )!;
      baseColor = Color.lerp(
        baseColor,
        const Color(0xFF7C3AED),
        lighting.sunsetStrength * (isStorm ? 0.28 : 0.32),
      )!;
      baseColor = Color.lerp(
        baseColor,
        const Color(0xFFEA580C),
        lighting.sunsetStrength * (isStorm ? 0.18 : 0.36),
      )!;
    }
    if (lighting.nightStrength > 0.02) {
      topColor = Color.lerp(
        topColor,
        const Color(0xFF334155),
        lighting.nightStrength * 0.78,
      )!;
      baseColor = Color.lerp(
        baseColor,
        const Color(0xFF0F172A),
        lighting.nightStrength * 0.84,
      )!;
    }

    for (var i = 0; i < cloudCount; i++) {
      final span = w + 160.0;
      final x0 = ((i * (span / cloudCount) +
                  timeSec * driftSpeed * (0.78 + (i % 3) * 0.16)) %
              span) -
          80.0;
      final y0 = h * (0.11 + (i % 3) * 0.065);
      final cw = (68.0 + (i % 3) * 24.0) * (isStorm || isHeavy ? 1.25 : 1.0);
      final ch = cw * 0.42;

      _drawSculptedCloud(
        canvas: canvas,
        center: Offset(x0, y0),
        width: cw,
        height: ch,
        topColor: topColor.withValues(alpha: (0.92 * opacity).clamp(0.0, 1.0)),
        bottomColor:
            baseColor.withValues(alpha: (0.94 * opacity).clamp(0.0, 1.0)),
      );
    }
  }

  static void _drawSculptedCloud({
    required Canvas canvas,
    required Offset center,
    required double width,
    required double height,
    required Color topColor,
    required Color bottomColor,
  }) {
    final bounds = Rect.fromCenter(center: center, width: width, height: height * 1.4);
    final cloudPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [topColor, bottomColor],
      ).createShader(bounds);

    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(center.dx, center.dy + height * 0.16),
            width: width * 0.88,
            height: height * 0.56,
          ),
          Radius.circular(height * 0.3),
        ),
      )
      ..addOval(
        Rect.fromCircle(
          center: Offset(center.dx - width * 0.22, center.dy + height * 0.02),
          radius: height * 0.42,
        ),
      )
      ..addOval(
        Rect.fromCircle(
          center: Offset(center.dx + width * 0.02, center.dy - height * 0.14),
          radius: height * 0.52,
        ),
      )
      ..addOval(
        Rect.fromCircle(
          center: Offset(center.dx + width * 0.26, center.dy + height * 0.04),
          radius: height * 0.36,
        ),
      );
    canvas.drawPath(path, cloudPaint);
  }

  static void _paintDriftingCloudShadows(
    Canvas canvas,
    double timeSec,
    Offset Function(double u, double v, [double z]) project,
    double scale, {
    double strength = 1.0,
    double islandExtent = 1.0,
  }) {
    final e = islandExtent;
    final islandPath = Path()
      ..moveTo(project(-e, -e, 0.0).dx, project(-e, -e, 0.0).dy)
      ..lineTo(project(e, -e, 0.0).dx, project(e, -e, 0.0).dy)
      ..lineTo(project(e, e, 0.0).dx, project(e, e, 0.0).dy)
      ..lineTo(project(-e, e, 0.0).dx, project(-e, e, 0.0).dy)
      ..close();

    canvas.save();
    canvas.clipPath(islandPath);
    final shadowPaint = Paint();

    for (var i = 0; i < 3; i++) {
      final u = (((timeSec * 0.22 + i * 0.95) % 3.0) - 1.5) * e;
      final v = (-0.55 + i * 0.52 + math.sin(timeSec * 0.3 + i) * 0.14) * e;
      final c = project(u, v, 0.02);
      final ovalRect = Rect.fromCenter(
        center: c,
        width: scale * (1.35 + i * 0.22),
        height: scale * (0.58 + i * 0.08),
      );
      shadowPaint.shader = RadialGradient(
        colors: [
          const Color(0xFF1D3E4E).withValues(alpha: 0.15 * strength),
          const Color(0xFF1D3E4E).withValues(alpha: 0.07 * strength),
          Colors.transparent,
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(ovalRect);
      canvas.drawOval(ovalRect, shadowPaint);
    }
    canvas.restore();
  }

  static void _paintWetPuddles(
    Canvas canvas,
    FarmWeatherMode mode,
    double timeSec,
    Offset Function(double u, double v, [double z]) project,
    double scale,
    FarmDayLightingSample lighting, {
    double islandExtent = 1.0,
  }) {
    final intensity = mode == FarmWeatherMode.rain ? 0.55 : 0.95;
    final topReflect = Color.lerp(
      Color.lerp(
        const Color(0xFF93C5FD),
        const Color(0xFFFDBA74),
        lighting.sunsetStrength * 0.65,
      )!,
      const Color(0xFF6366F1),
      lighting.nightStrength * 0.55,
    )!;
    const puddleCoords = [
      (-0.84, 0.82, 0.22),
      (0.84, -0.80, 0.20),
      (0.02, 0.88, 0.25),
      (0.86, 0.80, 0.22),
    ];
    final ripplePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    for (var i = 0; i < puddleCoords.length; i++) {
      final (u, v, r) = puddleCoords[i];
      final pos = project(u * islandExtent, v * islandExtent, 0.008);
      final rect = Rect.fromCenter(
        center: pos,
        width: scale * r * 1.45,
        height: scale * r * 0.68,
      );
      canvas.drawOval(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              topReflect.withValues(alpha: 0.36 * intensity),
              const Color(0xFF38BDF8).withValues(alpha: 0.22 * intensity),
              const Color(0xFF1E3A5F).withValues(alpha: 0.30 * intensity),
            ],
          ).createShader(rect),
      );
      // Gợn sóng nhỏ trên mặt vũng nước
      final ripplePhase = (timeSec * 1.3 + i * 0.37) % 1.0;
      ripplePaint.color = Colors.white
          .withValues(alpha: (1.0 - ripplePhase) * 0.48 * intensity);
      canvas.drawOval(
        Rect.fromCenter(
          center: pos,
          width: scale * r * (0.3 + ripplePhase * 0.95),
          height: scale * r * (0.14 + ripplePhase * 0.42),
        ),
        ripplePaint,
      );
    }
  }

  static void _paintRainSplashes(
    Canvas canvas,
    FarmWeatherMode mode,
    double timeSec,
    Offset Function(double u, double v, [double z]) project,
    double scale, {
    double islandExtent = 1.0,
  }) {
    final count = mode == FarmWeatherMode.drizzle
        ? 6
        : mode == FarmWeatherMode.rain
            ? 10
            : 14;
    final hasCrown =
        mode == FarmWeatherMode.heavyRain || mode == FarmWeatherMode.storm;
    final maxRingR = (scale *
            (mode == FarmWeatherMode.drizzle
                ? 0.07
                : hasCrown
                    ? 0.135
                    : 0.105))
        .clamp(4.0, 14.0);

    final ringPaint = Paint()..style = PaintingStyle.stroke;
    final crownPaint = Paint();

    for (var i = 0; i < count; i++) {
      final seed = _splashSeeds[i];
      final life = (timeSec * seed.speed + seed.phase) % 1.0;
      final fade = (1.0 - life).clamp(0.0, 1.0);
      final pos = project(
        seed.x * islandExtent,
        seed.y * islandExtent,
        0.15,
      );
      final r = maxRingR * seed.size * (0.22 + life * 0.85);

      ringPaint
        ..strokeWidth = (hasCrown ? 1.35 : 1.0) * fade
        ..color = const Color(0xFFE0F2FE).withValues(alpha: fade * 0.68);
      canvas.drawOval(
        Rect.fromCenter(center: pos, width: r * 2.0, height: r * 0.92),
        ringPaint,
      );

      // Vương miện giọt nước bắn tung (splash crown) cho mưa to / bão
      if (hasCrown && life < 0.45) {
        final crownT = life / 0.45;
        final jumpH = math.sin(crownT * math.pi) * r * 1.15;
        crownPaint.color =
            const Color(0xFFF0F9FF).withValues(alpha: (1.0 - crownT) * 0.85);
        final dropR = 1.1 + (1.0 - crownT) * 0.75;
        final dx = r * (0.38 + crownT * 0.42);
        canvas.drawCircle(
          Offset(pos.dx - dx, pos.dy - jumpH * 0.86),
          dropR,
          crownPaint,
        );
        canvas.drawCircle(
          Offset(pos.dx + dx, pos.dy - jumpH * 0.96),
          dropR,
          crownPaint,
        );
      }
    }
  }

  static void _paintHeatShimmerWaves(
    Canvas canvas,
    double timeSec,
    Offset Function(double u, double v, [double z]) project,
    double scale, {
    double strength = 1.0,
  }) {
    final shimmerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < 6; i++) {
      final life = (timeSec * 0.42 + i * 0.18) % 1.0;
      final u = -0.68 + (i % 3) * 0.66;
      final v = -0.42 + (i ~/ 3) * 0.82;
      final base = project(u, v, 0.24 + life * 0.65);
      final alpha = math.sin(life * math.pi) * 0.28 * strength;
      if (alpha <= 0.01) continue;

      final path = Path();
      final waveW = scale * 0.42;
      for (var s = 0; s <= 12; s++) {
        final frac = s / 12.0;
        final px = base.dx + (frac - 0.5) * waveW;
        final py = base.dy +
            math.sin(frac * math.pi * 3.0 + timeSec * 5.0 + i) * 2.6;
        if (s == 0) {
          path.moveTo(px, py);
        } else {
          path.lineTo(px, py);
        }
      }
      shimmerPaint.color = const Color(0xFFFFF4C2).withValues(alpha: alpha);
      canvas.drawPath(path, shimmerPaint);
    }
  }

  static void _paintMorningDewGlints({
    required Canvas canvas,
    required double timeSec,
    required Offset Function(double u, double v, [double z]) project,
    required double scale,
    required bool intense,
    bool warmTint = false,
    double islandExtent = 1.0,
  }) {
    final count = intense ? 10 : 7;
    final coreColor =
        warmTint ? const Color(0xFFFFF3C4) : const Color(0xFFE0F7FA);
    final linePaint = Paint()
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    final corePaint = Paint();
    for (var i = 0; i < count; i++) {
      final s = _splashSeeds[i];
      final twinkle =
          0.5 + 0.5 * math.sin(timeSec * (2.6 + s.depth * 2.0) + s.phase * 9.0);
      if (twinkle < 0.35) continue;
      final strength = ((twinkle - 0.35) / 0.65) * (intense ? 0.92 : 0.66);
      final pos = project(
        s.x * 0.85 * islandExtent,
        s.y * 0.85 * islandExtent,
        0.24 + s.depth * 0.24,
      );
      final r = (scale * 0.032).clamp(1.6, 3.4) * (0.7 + strength * 0.55);

      linePaint.color = Colors.white.withValues(alpha: strength);
      corePaint.color = coreColor.withValues(alpha: strength);
      canvas.drawCircle(pos, r * 0.45, corePaint);
      canvas.drawLine(
        Offset(pos.dx - r, pos.dy),
        Offset(pos.dx + r, pos.dy),
        linePaint,
      );
      canvas.drawLine(
        Offset(pos.dx, pos.dy - r),
        Offset(pos.dx, pos.dy + r),
        linePaint,
      );
    }
  }

  static void _paintFloatingMotes(
    Canvas canvas,
    Size size,
    double timeSec,
    FarmWeatherMode mode, {
    double opacityScale = 1.0,
    double warmSunset = 0.0,
  }) {
    final w = size.width;
    final h = size.height;
    final isHot = mode == FarmWeatherMode.hotSunny;
    final moteColor = Color.lerp(
      isHot ? const Color(0xFFFDE68A) : const Color(0xFFFFFBE6),
      const Color(0xFFFDBA74),
      warmSunset * 0.65,
    )!;
    final count = isHot ? 16 : 14;
    final circlePaint = Paint();

    for (var i = 0; i < count; i++) {
      final s = _moteSeeds[i];
      final driftX = ((s.x + timeSec * 0.035 * s.speed) % 1.0) * w;
      final driftY = ((s.y - timeSec * (isHot ? 0.045 : 0.018) * s.speed) % 1.0 +
              1.0) %
          1.0 *
          h;
      final bobX = math.sin(timeSec * 1.4 + s.phase) * 7.0;
      final bobY = math.cos(timeSec * 1.1 + s.phase) * 5.0;
      final alpha = ((0.32 + 0.45 * (0.5 + 0.5 * math.sin(timeSec * 2.1 + s.phase))) *
              opacityScale)
          .clamp(0.0, 0.85);
      final pos = Offset(driftX + bobX, driftY + bobY);

      circlePaint.color = moteColor.withValues(alpha: alpha * 0.25);
      canvas.drawCircle(pos, s.size * 1.65, circlePaint);
      circlePaint.color = moteColor.withValues(alpha: alpha);
      canvas.drawCircle(pos, s.size * 0.72, circlePaint);
    }
  }

  static void _paintRainLayer({
    required Canvas canvas,
    required Size size,
    required double timeSec,
    required FarmWeatherMode mode,
    required bool foreground,
    required double opacity,
    required FarmDayLightingSample lighting,
  }) {
    final w = size.width;
    final h = size.height;
    final isDrizzle = mode == FarmWeatherMode.drizzle;
    final isRain = mode == FarmWeatherMode.rain;
    final isStorm = mode == FarmWeatherMode.storm;

    // Tối ưu số tia mưa (20..38) giữ trọn kịch tính bão/mưa mà cực mượt trên Android
    final maxCount = isDrizzle
        ? 20
        : isRain
            ? 28
            : isStorm
                ? 38
                : 34;
    final slant = isDrizzle
        ? 0.14
        : isRain
            ? 0.25
            : isStorm
                ? 0.54
                : 0.34;
    final speedMult = isDrizzle
        ? 0.65
        : isRain
            ? 1.35
            : isStorm
                ? 2.25
                : 1.80;
    final baseLen = isDrizzle
        ? 10.0
        : isRain
            ? 17.5
            : isStorm
                ? 28.0
                : 23.0;

    final rainColor = Color.lerp(
      Color.lerp(
        isStorm ? const Color(0xFFDBEAFE) : const Color(0xFFE0F2FE),
        const Color(0xFFFED7AA),
        lighting.sunsetStrength * 0.26,
      )!,
      const Color(0xFF93C5FD),
      lighting.nightStrength * 0.45,
    )!;

    final nightScale = 1.0 - lighting.nightStrength * 0.18;
    final alpha =
        ((isDrizzle ? 0.38 : (foreground ? 0.58 : 0.32)) * opacity * nightScale)
            .clamp(0.0, 1.0);
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = isDrizzle ? 0.9 : (foreground ? 1.55 : 1.0)
      ..color = rainColor.withValues(alpha: alpha);

    for (var i = 0; i < maxCount; i++) {
      final s = _rainSeeds[i];
      final isBackParticle = s.depth < 0.35;
      if (foreground && isBackParticle) continue;
      if (!foreground && !isBackParticle) continue;

      final progress = (s.y + timeSec * s.speed * speedMult) % 1.18;
      final py = (progress - 0.12) * h;
      final px = ((s.x * w + py * slant) % (w + 60.0)) - 30.0;
      final len = baseLen * s.size;
      final dx = len * slant;
      final dy = len;

      canvas.drawLine(Offset(px, py), Offset(px + dx, py + dy), paint);
    }
  }

  static void _paintWindRibbons(Canvas canvas, Size size, double timeSec) {
    final w = size.width;
    final h = size.height;
    final ribbonPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < 4; i++) {
      final cycle = (timeSec * (0.68 + i * 0.11) + i * 0.29) % 1.0;
      final alpha = math.sin(cycle * math.pi) * 0.34;
      if (alpha <= 0.01) continue;

      final startX = -w * 0.2 + cycle * (w * 1.15);
      final baseY = h * (0.24 + i * 0.19);
      final len = w * (0.28 + (i % 2) * 0.12);

      final path = Path()..moveTo(startX, baseY);
      path.cubicTo(
        startX + len * 0.35,
        baseY - 14.0 - i * 2.5,
        startX + len * 0.68,
        baseY + 15.0,
        startX + len,
        baseY - 6.0,
      );
      ribbonPaint
        ..strokeWidth = 1.6 + (i % 2) * 0.8
        ..color = const Color(0xFFE0F2FE).withValues(alpha: alpha);
      canvas.drawPath(path, ribbonPaint);
    }
  }

  static void _paintFlyingLeaves(Canvas canvas, Size size, double timeSec) {
    final w = size.width;
    final h = size.height;
    final leafPaint = Paint();
    final veinPaint = Paint()
      ..color = const Color(0xFFC8F7B5).withValues(alpha: 0.7)
      ..strokeWidth = 0.7;

    for (var i = 0; i < _leafSeeds.length; i++) {
      final s = _leafSeeds[i];
      final t = (timeSec * s.speed * 0.55 + s.x) % 1.2;
      final px = (t - 0.1) * w;
      final py = s.y * h +
          math.sin(timeSec * 4.2 + s.phase) * 18.0 +
          math.cos(timeSec * 2.3 + s.phase) * 8.0;
      final angle = timeSec * (5.2 + s.depth * 3.5) + s.phase;

      canvas.save();
      canvas.translate(px, py);
      canvas.rotate(angle);
      final leafPath = Path()
        ..moveTo(-s.size, 0)
        ..quadraticBezierTo(0, -s.size * 0.65, s.size, 0)
        ..quadraticBezierTo(0, s.size * 0.65, -s.size, 0)
        ..close();
      final color = i.isEven
          ? const Color(0xFF34A853)
          : const Color(0xFF65B741);
      leafPaint.color = color.withValues(alpha: 0.86);
      canvas.drawPath(leafPath, leafPaint);
      canvas.drawLine(
        Offset(-s.size * 0.75, 0),
        Offset(s.size * 0.75, 0),
        veinPaint,
      );
      canvas.restore();
    }
  }

  static void _paintForkedLightning({
    required Canvas canvas,
    required Size size,
    required int seed,
    required double intensity,
  }) {
    final w = size.width;
    final h = size.height;
    final startX = w * (0.24 + _hash(seed * 13 + 7) * 0.54);
    final startY = h * 0.06;
    final endY = h * 0.58;

    final mainBolt = Path()..moveTo(startX, startY);
    final branchBolt = Path();
    var cx = startX;
    var cy = startY;
    const segments = 7;

    for (var i = 1; i <= segments; i++) {
      final frac = i / segments;
      final jitter = (_hash(seed * 41 + i * 17) - 0.5) * 32.0;
      cx += jitter;
      cy = startY + (endY - startY) * frac;
      mainBolt.lineTo(cx, cy);

      if (i == 3 || i == 4) {
        final dir = i == 3 ? 1.0 : -1.0;
        branchBolt
          ..moveTo(cx, cy)
          ..lineTo(cx + dir * 18.0, cy + 16.0)
          ..lineTo(cx + dir * 32.0, cy + 34.0);
      }
    }

    // Hào quang xanh điện xếp lớp nhanh (không dùng MaskFilter.blur gây tụt FPS)
    canvas.drawPath(
      mainBolt,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 11.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF60A5FA).withValues(alpha: intensity * 0.22),
    );
    canvas.drawPath(
      mainBolt,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF93C5FD).withValues(alpha: intensity * 0.48),
    );
    // Lõi trắng sắc nét
    canvas.drawPath(
      mainBolt,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white.withValues(alpha: intensity * 0.96),
    );
    // Nhánh sét phụ
    canvas.drawPath(
      branchBolt,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFE0F2FE).withValues(alpha: intensity * 0.82),
    );
  }

  static void _paintMistLayer({
    required Canvas canvas,
    required Size size,
    required double timeSec,
    required bool isForeground,
    required double strength,
    required FarmDayLightingSample lighting,
  }) {
    final w = size.width;
    final h = size.height;
    final bankCount = isForeground ? 4 : 3;
    final speed = isForeground ? 14.0 : 8.5;

    var mistCore = const Color(0xFFF6FBFC);
    var mistEdge = const Color(0xFFDCEEEF);
    if (lighting.morningStrength > 0.02) {
      mistCore = Color.lerp(
        mistCore,
        const Color(0xFFFFF3E6),
        lighting.morningStrength * 0.55,
      )!;
      mistEdge = Color.lerp(
        mistEdge,
        const Color(0xFFFCE2C8),
        lighting.morningStrength * 0.45,
      )!;
    }
    if (lighting.sunsetStrength > 0.02) {
      mistCore = Color.lerp(
        mistCore,
        const Color(0xFFFED7AA),
        lighting.sunsetStrength * 0.52,
      )!;
      mistEdge = Color.lerp(
        mistEdge,
        const Color(0xFFFDA4AF),
        lighting.sunsetStrength * 0.36,
      )!;
    }
    if (lighting.nightStrength > 0.02) {
      mistCore = Color.lerp(
        mistCore,
        const Color(0xFF475569),
        lighting.nightStrength * 0.72,
      )!;
      mistEdge = Color.lerp(
        mistEdge,
        const Color(0xFF1E293B),
        lighting.nightStrength * 0.75,
      )!;
    }

    for (var i = 0; i < bankCount; i++) {
      final span = w + 240.0;
      final cx =
          ((i * (span / bankCount) + timeSec * speed * (0.8 + i * 0.14)) % span) -
              120.0;
      final cy = isForeground
          ? h * (0.64 + (i % 2) * 0.18)
          : h * (0.42 + (i % 3) * 0.10);
      final bw = w * (0.58 + (i % 2) * 0.18);
      final bh = h * (isForeground ? 0.30 : 0.24);
      final rect = Rect.fromCenter(center: Offset(cx, cy), width: bw, height: bh);

      final mistPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            mistCore.withValues(alpha: strength * (isForeground ? 0.56 : 0.48)),
            mistEdge.withValues(alpha: strength * 0.24),
            Colors.transparent,
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(rect);
      canvas.drawOval(rect, mistPaint);
    }
  }

  static double _lerpDouble(double a, double b, double t) => a + (b - a) * t;
}
