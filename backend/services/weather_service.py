"""
Tích hợp REST API thời tiết mở Open-Meteo (miễn phí 100%, không cần API key)
và suy luận nghiệp vụ Nông nghiệp chuẩn Plantix:
  - Cửa sổ phun thuốc / tưới phân (Spray Window)
  - Cảnh báo nguy cơ nấm bệnh theo độ ẩm
  - Kịch bản thời tiết đầu vào cho Công cụ Tính pH & EC chung
"""

from __future__ import annotations

import copy
from datetime import datetime, timedelta, timezone
import json
import threading
import time
import urllib.parse
import urllib.request
from typing import Any

CITY_COORDS: dict[str, tuple[float, float, str]] = {
    "da_lat": (11.9404, 108.4583, "Đà Lạt, Lâm Đồng"),
    "ha_noi": (21.0285, 105.8542, "Hà Nội"),
    "ho_chi_minh": (10.8231, 106.6297, "TP. Hồ Chí Minh"),
    "moc_chau": (20.8442, 104.6406, "Mộc Châu, Sơn La"),
    "can_tho": (10.0452, 105.7469, "Cần Thơ"),
    "buon_ma_thuot": (12.6667, 108.0500, "Buôn Ma Thuột, Đắk Lắk"),
}

_VN_TZ = timezone(timedelta(hours=7))
_WEATHER_CACHE_LOCK = threading.Lock()
_WEATHER_CACHE: dict[str, tuple[float, dict[str, Any]]] = {}
CACHE_TTL_SECONDS = 900  # 15 phút
CACHE_MAX_ENTRIES = 128


def clear_weather_cache() -> None:
    with _WEATHER_CACHE_LOCK:
        _WEATHER_CACHE.clear()


def _get_cached_weather(cache_key: str, now: float) -> dict[str, Any] | None:
    with _WEATHER_CACHE_LOCK:
        cached = _WEATHER_CACHE.get(cache_key)
        if not cached:
            return None
        if (now - cached[0]) >= CACHE_TTL_SECONDS:
            _WEATHER_CACHE.pop(cache_key, None)
            return None
        return copy.deepcopy(cached[1])


def _store_cached_weather(cache_key: str, now: float, result: dict[str, Any]) -> None:
    with _WEATHER_CACHE_LOCK:
        expired = [k for k, (ts, _) in _WEATHER_CACHE.items() if (now - ts) >= CACHE_TTL_SECONDS]
        for k in expired:
            _WEATHER_CACHE.pop(k, None)
        while len(_WEATHER_CACHE) >= CACHE_MAX_ENTRIES:
            _WEATHER_CACHE.pop(next(iter(_WEATHER_CACHE)), None)
        _WEATHER_CACHE[cache_key] = (now, copy.deepcopy(result))


def _current_hour_rain_prob(probs: list[Any], now_utc: datetime | None = None) -> float:
    if not probs:
        return 15.0
    ref = now_utc or datetime.now(timezone.utc)
    vn_hour = ref.astimezone(_VN_TZ).hour
    idx = max(0, min(vn_hour, len(probs) - 1))
    val = probs[idx]
    return float(val) if val is not None else 15.0


def _describe_wmo_code(code: int) -> tuple[str, str]:
    if code == 0:
        return ("Trời quang nắng", "sunny")
    if code in {1, 2}:
        return ("Nắng nhẹ, ít mây", "partly_cloudy")
    if code == 3:
        return ("Nhiều mây", "cloudy")
    if code in {45, 48}:
        return ("Có sương mù", "fog")
    if code in {51, 53, 55, 61, 63, 65, 80, 81, 82}:
        return ("Có mưa", "rain")
    if code in {95, 96, 99}:
        return ("Mưa dông", "storm")
    return ("Thời tiết ổn định", "partly_cloudy")


def _compute_advisory(
    *,
    location_name: str,
    lat: float,
    lon: float,
    temp_c: float,
    humidity_pct: float,
    wind_kmh: float,
    rain_prob_pct: float,
    wmo_code: int,
    is_live: bool,
) -> dict[str, Any]:
    condition_vi, icon_code = _describe_wmo_code(wmo_code)

    # 1. Nghiệp vụ Cửa sổ phun thuốc / tưới phân (Spray Window)
    if rain_prob_pct >= 55 or icon_code in {"rain", "storm"}:
        spray_status = "Không nên phun"
        spray_level = "bad"
        spray_advice = "Nguy cơ mưa cao dễ rửa trôi phân bón lá và chế phẩm sinh học."
    elif wind_kmh >= 16:
        spray_status = "Cẩn trọng"
        spray_level = "caution"
        spray_advice = f"Gió khá mạnh ({wind_kmh:.0f} km/h), dễ bay tạt; nên tưới gốc thay vì phun lá."
    elif temp_c >= 33:
        spray_status = "Cẩn trọng"
        spray_level = "caution"
        spray_advice = "Trời nắng gắt, nên đợi sau 16h30 và pha loãng EC 15–20% để bảo vệ rễ."
    else:
        spray_status = "Thuận lợi"
        spray_level = "good"
        spray_advice = "Gió nhẹ, ít mưa — rất thích hợp để tưới phân và phun chế phẩm sinh học."

    # 2. Cảnh báo nguy cơ nấm bệnh theo độ ẩm
    if humidity_pct >= 84 or (humidity_pct >= 78 and rain_prob_pct >= 50):
        fungal_risk = "Cao"
        fungal_alert = "Độ ẩm cao dễ bùng phát nấm sương mai & thối rễ; hạn chế tưới vào chiều tối."
    elif humidity_pct >= 72:
        fungal_risk = "Trung bình"
        fungal_alert = "Theo dõi mặt dưới lá già và giữ tán cây thông thoáng."
    else:
        fungal_risk = "Thấp"
        fungal_alert = "Nguy cơ nấm thấp; chú ý bọ trĩ và nhện đỏ nếu trời khô nóng."

    # 3. Mapping sang kịch bản thời tiết cho bộ giải Optimal Transport (pH, EC)
    if icon_code in {"rain", "storm"} or rain_prob_pct >= 60:
        ot_weather = "heavyRain"
    elif temp_c >= 32:
        ot_weather = "extremeSunny"
    else:
        ot_weather = "mild"

    return {
        "locationName": location_name,
        "latitude": lat,
        "longitude": lon,
        "temperatureC": round(temp_c, 1),
        "humidityPct": round(humidity_pct),
        "windSpeedKmh": round(wind_kmh, 1),
        "rainProbabilityPct": round(rain_prob_pct),
        "conditionVi": condition_vi,
        "iconCode": icon_code,
        "sprayWindow": {
            "status": spray_status,
            "level": spray_level,
            "advice": spray_advice,
        },
        "fungalRisk": {
            "level": fungal_risk,
            "alert": fungal_alert,
        },
        "recommendedWeatherScenario": ot_weather,
        "isLiveOpenMeteo": is_live,
        "source": "Open-Meteo Open Weather API" if is_live else "Offline Fallback Estimate",
    }


def fetch_weather_advisory(
    *,
    lat: float | None = None,
    lon: float | None = None,
    city: str | None = None,
    allow_network: bool = True,
) -> dict[str, Any]:
    if city and city in CITY_COORDS:
        lat, lon, loc_name = CITY_COORDS[city]
    else:
        lat = 11.9404 if lat is None else lat
        lon = 108.4583 if lon is None else lon
        loc_name = "Đà Lạt, Lâm Đồng" if abs(lat - 11.94) < 0.2 else f"Vị trí ({lat:.2f}, {lon:.2f})"

    cache_key = f"{lat:.2f},{lon:.2f}"
    now = time.monotonic()
    cached = _get_cached_weather(cache_key, now)
    if cached is not None:
        return cached

    if allow_network:
        params = urllib.parse.urlencode(
            {
                "latitude": f"{lat:.4f}",
                "longitude": f"{lon:.4f}",
                "current": "temperature_2m,relative_humidity_2m,wind_speed_10m,weather_code",
                "hourly": "precipitation_probability",
                "forecast_days": 1,
                "timezone": "Asia/Bangkok",
            }
        )
        url = f"https://api.open-meteo.com/v1/forecast?{params}"
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "AgroLibraryApp/1.0"})
            with urllib.request.urlopen(req, timeout=4.0) as resp:
                data = json.loads(resp.read().decode("utf-8"))
                cur = data.get("current", {})
                probs = data.get("hourly", {}).get("precipitation_probability", [])
                rain_prob = _current_hour_rain_prob(probs if isinstance(probs, list) else [])
                result = _compute_advisory(
                    location_name=loc_name,
                    lat=lat,
                    lon=lon,
                    temp_c=float(cur.get("temperature_2m", 26.0)),
                    humidity_pct=float(cur.get("relative_humidity_2m", 68.0)),
                    wind_kmh=float(cur.get("wind_speed_10m", 9.0)),
                    rain_prob_pct=rain_prob,
                    wmo_code=int(cur.get("weather_code", 1)),
                    is_live=True,
                )
                _store_cached_weather(cache_key, now, result)
                return result
        except Exception:
            pass

    # Fallback mượt khi ngoại tuyến hoặc sandbox không có internet
    fallback = _compute_advisory(
        location_name=loc_name,
        lat=lat,
        lon=lon,
        temp_c=24.5 if "Đà Lạt" in loc_name else 28.5,
        humidity_pct=70.0,
        wind_kmh=8.5,
        rain_prob_pct=20.0,
        wmo_code=1,
        is_live=False,
    )
    return fallback
