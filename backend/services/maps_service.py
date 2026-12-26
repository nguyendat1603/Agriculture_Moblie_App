"""
Dịch vụ Tìm kiếm Địa điểm (Places Search) & Giải mã Tọa độ ngược (Reverse Geocoding)
cho ứng dụng Mầm Xanh:
  1. Nếu có GOOGLE_MAPS_API_KEY: dùng Google Maps Places Text Search & Geocoding API.
  2. Nếu không có key: tự động fallback sang OpenStreetMap Nominatim (chuẩn cấp tên đường/phường VN)
     và Photon (Komoot), không cần API key.
  3. Nếu ngoại tuyến / mất mạng: fallback sang danh mục địa điểm, tuyến đường & vùng nông nghiệp VN.
"""

from __future__ import annotations

import json
import math
import os
import unicodedata
import urllib.parse
import urllib.request
from typing import Any

USER_AGENT = "MamXanhAgriApp/2.0"

# Danh mục ngoại tuyến gồm các tuyến đường, địa danh và vùng nông nghiệp phổ biến tại Việt Nam
OFFLINE_VN_PLACES: list[dict[str, Any]] = [
    {
        "name": "Đường Tạ Quang Bửu",
        "formattedAddress": "Đường Tạ Quang Bửu, Bách Khoa, Hai Bà Trưng, Hà Nội, Việt Nam",
        "lat": 21.0045,
        "lng": 105.8467,
        "placeType": "route",
    },
    {
        "name": "Đại học Bách khoa Hà Nội (Giải Phóng / Đại Cồ Việt)",
        "formattedAddress": "Số 1 Đại Cồ Việt, Bách Khoa, Hai Bà Trưng, Hà Nội, Việt Nam",
        "lat": 21.0070,
        "lng": 105.8431,
        "placeType": "university",
    },
    {
        "name": "Đường Giải Phóng",
        "formattedAddress": "Đường Giải Phóng, Đồng Tâm, Hai Bà Trưng, Hà Nội, Việt Nam",
        "lat": 20.9986,
        "lng": 105.8414,
        "placeType": "route",
    },
    {
        "name": "Đường Nguyễn Trãi",
        "formattedAddress": "Đường Nguyễn Trãi, Thanh Xuân Trung, Thanh Xuân, Hà Nội, Việt Nam",
        "lat": 20.9949,
        "lng": 105.8067,
        "placeType": "route",
    },
    {
        "name": "Hà Nội (Trung tâm)",
        "formattedAddress": "Hoàn Kiếm, Hà Nội, Việt Nam",
        "lat": 21.0285,
        "lng": 105.8542,
        "placeType": "locality",
    },
    {
        "name": "Đà Lạt, Lâm Đồng",
        "formattedAddress": "Thành phố Đà Lạt, Tỉnh Lâm Đồng, Việt Nam",
        "lat": 11.9404,
        "lng": 108.4583,
        "placeType": "locality",
    },
    {
        "name": "Làng hoa Vạn Thành, Đà Lạt",
        "formattedAddress": "Phường 5, Thành phố Đà Lạt, Lâm Đồng, Việt Nam",
        "lat": 11.9369,
        "lng": 108.4119,
        "placeType": "agriculture",
    },
    {
        "name": "Đơn Dương, Lâm Đồng",
        "formattedAddress": "Huyện Đơn Dương, Tỉnh Lâm Đồng, Việt Nam",
        "lat": 11.7972,
        "lng": 108.5186,
        "placeType": "agriculture",
    },
    {
        "name": "TP. Hồ Chí Minh (Quận 1)",
        "formattedAddress": "Đường Lê Lợi, Bến Nghé, Quận 1, TP. Hồ Chí Minh, Việt Nam",
        "lat": 10.7731,
        "lng": 106.7010,
        "placeType": "locality",
    },
    {
        "name": "Củ Chi, TP. Hồ Chí Minh",
        "formattedAddress": "Huyện Củ Chi, Thành phố Hồ Chí Minh, Việt Nam",
        "lat": 11.0067,
        "lng": 106.5132,
        "placeType": "agriculture",
    },
    {
        "name": "Mộc Châu, Sơn La",
        "formattedAddress": "Thị xã Mộc Châu, Tỉnh Sơn La, Việt Nam",
        "lat": 20.8442,
        "lng": 104.6406,
        "placeType": "agriculture",
    },
    {
        "name": "Cần Thơ",
        "formattedAddress": "Quận Ninh Kiều, Thành phố Cần Thơ, Việt Nam",
        "lat": 10.0452,
        "lng": 105.7469,
        "placeType": "locality",
    },
    {
        "name": "Buôn Ma Thuột, Đắk Lắk",
        "formattedAddress": "Thành phố Buôn Ma Thuột, Tỉnh Đắk Lắk, Việt Nam",
        "lat": 12.6667,
        "lng": 108.0500,
        "placeType": "locality",
    },
    {
        "name": "Đà Nẵng",
        "formattedAddress": "Quận Hải Châu, Thành phố Đà Nẵng, Việt Nam",
        "lat": 16.0544,
        "lng": 108.2022,
        "placeType": "locality",
    },
    {
        "name": "Nha Trang, Khánh Hòa",
        "formattedAddress": "Thành phố Nha Trang, Tỉnh Khánh Hòa, Việt Nam",
        "lat": 12.2388,
        "lng": 109.1967,
        "placeType": "locality",
    },
    {
        "name": "Tiền Giang (Mỹ Tho)",
        "formattedAddress": "Thành phố Mỹ Tho, Tỉnh Tiền Giang, Việt Nam",
        "lat": 10.3600,
        "lng": 106.3600,
        "placeType": "agriculture",
    },
    {
        "name": "Đồng Nai (Biên Hòa)",
        "formattedAddress": "Thành phố Biên Hòa, Tỉnh Đồng Nai, Việt Nam",
        "lat": 10.9574,
        "lng": 106.8427,
        "placeType": "locality",
    },
]


def _normalize_vi(text: str) -> str:
    s = (text or "").strip().lower().replace("đ", "d")
    s = unicodedata.normalize("NFD", s)
    s = "".join(ch for ch in s if unicodedata.category(ch) != "Mn")
    return " ".join(s.split())


def is_google_maps_configured() -> bool:
    return bool(os.environ.get("GOOGLE_MAPS_API_KEY", "").strip())


def _http_get_json(url: str, *, headers: dict[str, str] | None = None, timeout: float = 5.0) -> Any:
    req = urllib.request.Request(url, headers=headers or {"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8"))


def _search_google_places(query: str, api_key: str) -> list[dict[str, Any]]:
    params = urllib.parse.urlencode(
        {
            "query": query,
            "region": "vn",
            "language": "vi",
            "key": api_key,
        }
    )
    url = f"https://maps.googleapis.com/maps/api/place/textsearch/json?{params}"
    data = _http_get_json(url)
    if data.get("status") not in {"OK", "ZERO_RESULTS"}:
        raise RuntimeError(f"Google Places API status: {data.get('status')}")
    items: list[dict[str, Any]] = []
    for row in (data.get("results") or [])[:6]:
        loc = (row.get("geometry") or {}).get("location") or {}
        if "lat" not in loc or "lng" not in loc:
            continue
        types = row.get("types") or ["place"]
        items.append(
            {
                "name": str(row.get("name") or query),
                "formattedAddress": str(row.get("formatted_address") or row.get("name") or ""),
                "lat": float(loc["lat"]),
                "lng": float(loc["lng"]),
                "placeType": str(types[0]),
            }
        )
    return items


def _format_nominatim_address(row: dict[str, Any]) -> tuple[str, str]:
    addr = row.get("address") or {}
    road = addr.get("road") or addr.get("pedestrian") or addr.get("footway") or ""
    suburb = (
        addr.get("suburb")
        or addr.get("quarter")
        or addr.get("neighbourhood")
        or addr.get("village")
        or addr.get("hamlet")
        or ""
    )
    district = (
        addr.get("city_district")
        or addr.get("district")
        or addr.get("county")
        or addr.get("town")
        or ""
    )
    city = addr.get("city") or addr.get("state") or addr.get("province") or ""

    name = str(row.get("name") or road or suburb or district or city or "").strip()
    parts = [p for p in [name if name != road else "", road, suburb, district, city] if p]
    # Loại bỏ trùng lặp liền kề
    deduped: list[str] = []
    for p in parts:
        if not deduped or _normalize_vi(deduped[-1]) != _normalize_vi(p):
            deduped.append(p)
    formatted = ", ".join(deduped) if deduped else str(row.get("display_name") or name)
    return (name or formatted, formatted)


def _search_nominatim(query: str) -> list[dict[str, Any]]:
    params = urllib.parse.urlencode(
        {
            "format": "json",
            "countrycodes": "vn",
            "addressdetails": 1,
            "limit": 6,
            "q": query,
        }
    )
    url = f"https://nominatim.openstreetmap.org/search?{params}"
    rows = _http_get_json(
        url,
        headers={
            "User-Agent": USER_AGENT,
            "Accept-Language": "vi",
        },
    )
    items: list[dict[str, Any]] = []
    for row in rows or []:
        if "lat" not in row or "lon" not in row:
            continue
        name, formatted = _format_nominatim_address(row)
        place_type = str(row.get("type") or row.get("class") or "place")
        items.append(
            {
                "name": name,
                "formattedAddress": formatted,
                "lat": float(row["lat"]),
                "lng": float(row["lon"]),
                "placeType": place_type,
            }
        )
    return items


def _search_photon(query: str) -> list[dict[str, Any]]:
    params = urllib.parse.urlencode(
        {
            "q": query,
            "lat": "16.0",
            "lon": "106.0",
            "limit": 6,
        }
    )
    url = f"https://photon.komoot.io/api/?{params}"
    data = _http_get_json(
        url,
        headers={
            "User-Agent": USER_AGENT,
            "Accept-Language": "vi",
        },
    )
    items: list[dict[str, Any]] = []
    for feat in (data.get("features") or [])[:6]:
        coords = (feat.get("geometry") or {}).get("coordinates") or []
        if len(coords) < 2:
            continue
        props = feat.get("properties") or {}
        name = str(props.get("name") or props.get("street") or query).strip()
        parts = [
            str(props.get(k) or "").strip()
            for k in ("name", "street", "district", "locality", "city", "state", "country")
        ]
        deduped: list[str] = []
        for p in parts:
            if p and (not deduped or _normalize_vi(deduped[-1]) != _normalize_vi(p)):
                deduped.append(p)
        formatted = ", ".join(deduped) if deduped else name
        items.append(
            {
                "name": name or formatted,
                "formattedAddress": formatted,
                "lat": float(coords[1]),
                "lng": float(coords[0]),
                "placeType": str(props.get("osm_value") or props.get("type") or "place"),
            }
        )
    return items


def _search_offline(query: str) -> list[dict[str, Any]]:
    norm_q = _normalize_vi(query)
    if not norm_q:
        return []
    tokens = [t for t in norm_q.split() if t]
    scored: list[tuple[int, dict[str, Any]]] = []
    for place in OFFLINE_VN_PLACES:
        hay = _normalize_vi(f"{place['name']} {place['formattedAddress']}")
        score = 0
        if norm_q in hay:
            score += 10
        matched_tokens = sum(1 for t in tokens if t in hay)
        if matched_tokens > 0:
            score += matched_tokens * 2
        if score > 0:
            scored.append((score, dict(place)))
    scored.sort(key=lambda pair: pair[0], reverse=True)
    return [item for _, item in scored[:6]]


def search_places(query: str, *, allow_network: bool = True) -> dict[str, Any]:
    q = (query or "").strip()
    if not q:
        return {
            "provider": "offline_fallback",
            "query": "",
            "count": 0,
            "items": [],
        }

    api_key = os.environ.get("GOOGLE_MAPS_API_KEY", "").strip()
    if api_key and allow_network:
        try:
            items = _search_google_places(q, api_key)
            if items:
                return {
                    "provider": "google_maps",
                    "query": q,
                    "count": len(items),
                    "items": items,
                }
        except Exception:
            pass

    if allow_network:
        # Ưu tiên Nominatim (countrycodes=vn, addressdetails=1) cho độ chính xác cấp tên đường/phường VN
        try:
            items = _search_nominatim(q)
            if items:
                return {
                    "provider": "nominatim",
                    "query": q,
                    "count": len(items),
                    "items": items,
                }
        except Exception:
            pass

        # Fallback tiếp sang Photon nếu Nominatim lỗi hoặc không có kết quả
        try:
            items = _search_photon(q)
            if items:
                return {
                    "provider": "photon",
                    "query": q,
                    "count": len(items),
                    "items": items,
                }
        except Exception:
            pass

    offline_items = _search_offline(q)
    return {
        "provider": "offline_fallback",
        "query": q,
        "count": len(offline_items),
        "items": offline_items,
    }


def _nearest_offline_place(lat: float, lng: float, max_dist_deg: float = 0.08) -> dict[str, Any] | None:
    best: dict[str, Any] | None = None
    best_dist = max_dist_deg
    for place in OFFLINE_VN_PLACES:
        dist = math.hypot(place["lat"] - lat, place["lng"] - lng)
        if dist < best_dist:
            best_dist = dist
            best = place
    return best


def reverse_geocode(lat: float, lng: float, *, allow_network: bool = True) -> dict[str, Any]:
    api_key = os.environ.get("GOOGLE_MAPS_API_KEY", "").strip()
    if api_key and allow_network:
        try:
            params = urllib.parse.urlencode(
                {
                    "latlng": f"{lat},{lng}",
                    "language": "vi",
                    "key": api_key,
                }
            )
            url = f"https://maps.googleapis.com/maps/api/geocode/json?{params}"
            data = _http_get_json(url)
            results = data.get("results") or []
            if data.get("status") == "OK" and results:
                formatted = str(results[0].get("formatted_address") or "")
                short_name = formatted.split(",")[0].strip() if formatted else f"{lat:.5f}, {lng:.5f}"
                return {
                    "provider": "google_maps",
                    "lat": lat,
                    "lng": lng,
                    "name": short_name,
                    "formattedAddress": formatted or short_name,
                }
        except Exception:
            pass

    if allow_network:
        try:
            params = urllib.parse.urlencode(
                {
                    "format": "json",
                    "lat": f"{lat:.6f}",
                    "lon": f"{lng:.6f}",
                    "addressdetails": 1,
                }
            )
            url = f"https://nominatim.openstreetmap.org/reverse?{params}"
            row = _http_get_json(
                url,
                headers={
                    "User-Agent": USER_AGENT,
                    "Accept-Language": "vi",
                },
            )
            if isinstance(row, dict) and not row.get("error"):
                name, formatted = _format_nominatim_address(row)
                return {
                    "provider": "nominatim",
                    "lat": lat,
                    "lng": lng,
                    "name": name,
                    "formattedAddress": formatted,
                }
        except Exception:
            pass

    nearest = _nearest_offline_place(lat, lng)
    if nearest is not None:
        return {
            "provider": "offline_fallback",
            "lat": lat,
            "lng": lng,
            "name": nearest["name"],
            "formattedAddress": nearest["formattedAddress"],
        }

    coord_label = f"Vị trí ({lat:.5f}, {lng:.5f})"
    return {
        "provider": "offline_fallback",
        "lat": lat,
        "lng": lng,
        "name": coord_label,
        "formattedAddress": coord_label,
    }
