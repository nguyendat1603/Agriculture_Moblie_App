#!/usr/bin/env python3
"""
REST API Server (/api/v1) cho Ứng dụng Thư viện Nông học chuẩn Plantix + Tính pH/EC chung.
Chạy trực tiếp bằng Python 3 standard library (không cần cài thêm package ngoài):
    python backend/server.py --port 8080
"""

from __future__ import annotations

import argparse
import json
import os
import secrets
import sqlite3
import sys
import urllib.parse
import uuid
from datetime import date
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any

BACKEND_DIR = Path(__file__).resolve().parent
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))


def _load_dotenv() -> None:
    """Đọc backend/.env và .env ở thư mục gốc vào os.environ (không ghi đè biến đã có)."""
    for env_path in (BACKEND_DIR / ".env", BACKEND_DIR.parent / ".env"):
        if not env_path.is_file():
            continue
        try:
            for raw_line in env_path.read_text(encoding="utf-8").splitlines():
                line = raw_line.strip()
                if not line or line.startswith("#"):
                    continue
                if line.startswith("export "):
                    line = line[7:].strip()
                if "=" not in line:
                    continue
                key, val = line.split("=", 1)
                key = key.strip()
                val = val.strip()
                if not key:
                    continue
                if len(val) >= 2 and val[0] == val[-1] and val[0] in {"'", '"'}:
                    val = val[1:-1]
                os.environ.setdefault(key, val)
        except OSError:
            continue


_load_dotenv()

from db import (
    DEFAULT_USER_ID,
    Database,
    hash_password,
    strip_vn_accents,
    utc_now_iso,
    verify_password,
)

MAX_BODY_BYTES = 2 * 1024 * 1024  # 2 MB


class _BadRequestError(Exception):
    pass


class _UnauthorizedError(Exception):
    pass


class _PayloadTooLargeError(Exception):
    pass
from services.diagnosis_service import diagnose_by_image, diagnose_by_symptoms
from services.gemini_service import (
    chat_with_gemini,
    get_gemini_fallback_model,
    get_gemini_model,
    is_gemini_configured,
)
from services.maps_service import is_google_maps_configured, reverse_geocode, search_places
from services.weather_service import CITY_COORDS, fetch_weather_advisory


def _serialize_crop_row(conn: Any, row: Any, include_details: bool = False) -> dict[str, Any]:
    item: dict[str, Any] = {
        "id": row["id"],
        "slug": row["slug"],
        "nameVi": row["name_vi"],
        "nameEn": row["name_en"],
        "scientificName": row["scientific_name"],
        "category": row["category"],
        "emoji": row["emoji"],
        "cycleDaysMin": row["cycle_days_min"],
        "cycleDaysMax": row["cycle_days_max"],
        "phMin": row["ph_min"],
        "phMax": row["ph_max"],
        "ecMin": row["ec_min"],
        "ecMax": row["ec_max"],
        "sensitivityFactor": row["sensitivity_factor"],
        "expertPhHighPenalty": row["expert_ph_high_pen"],
        "sunlight": row["sunlight"],
        "watering": row["watering"],
        "shortSummary": row["short_summary"],
        "accentHex": row["accent_hex"],
        "tintHex": row["tint_hex"],
        "sourceRef": row["source_ref"],
    }
    if include_details:
        stages = conn.execute(
            "SELECT * FROM crop_stages WHERE crop_id = ? ORDER BY day_start ASC",
            (row["id"],),
        ).fetchall()
        item["stages"] = [
            {
                "stageCode": s["stage_code"],
                "title": s["title_vi"],
                "dayStart": s["day_start"],
                "dayEnd": s["day_end"],
                "duration": s["duration"],
                "idealPh": s["ideal_ph"],
                "idealEc": s["ideal_ec"],
                "npkRatio": s["npk_ratio"],
                "nGramPerPlant": s["n_gram_plant"],
                "pGramPerPlant": s["p_gram_plant"],
                "kGramPerPlant": s["k_gram_plant"],
                "organicGramPerPlant": s["organic_gram_plant"],
                "recommendedFertilizerIds": json.loads(s["recommended_ferts_json"]),
                "tips": json.loads(s["tips_json"]),
            }
            for s in stages
        ]
        diseases = conn.execute(
            """
            SELECT d.* FROM diseases d
            JOIN crop_diseases cd ON cd.disease_id = d.id
            WHERE cd.crop_id = ?
            ORDER BY d.name_vi ASC
            """,
            (row["id"],),
        ).fetchall()
        item["relatedDiseases"] = [_serialize_disease_row(conn, d) for d in diseases]
    return item


def _serialize_disease_row(conn: Any, row: Any) -> dict[str, Any]:
    links = conn.execute(
        "SELECT crop_id FROM crop_diseases WHERE disease_id = ?",
        (row["id"],),
    ).fetchall()
    return {
        "id": row["id"],
        "slug": row["slug"],
        "eppoCode": row["eppo_code"],
        "nameVi": row["name_vi"],
        "scientificName": row["scientific_name"],
        "agentType": row["agent_type"],
        "severity": row["severity"],
        "affectedCrops": [r["crop_id"] for r in links],
        "affectedParts": json.loads(row["affected_parts_json"]),
        "symptomTags": json.loads(row["symptom_tags_json"]),
        "shortSymptom": row["short_symptom"],
        "symptoms": json.loads(row["symptoms_json"]),
        "bioTreatments": json.loads(row["bio_treatments_json"]),
        "chemTreatments": json.loads(row["chem_treatments_json"]),
        "preventions": json.loads(row["preventions_json"]),
        "visualPattern": row["visual_pattern"],
        "imageUrl": row["image_url"],
        "accentHex": row["accent_hex"],
        "tintHex": row["tint_hex"],
        "sourceRef": row["source_ref"],
    }


def _compute_crop_age_stage(planted_date_str: str, stages: list[dict[str, Any]]) -> tuple[int, str]:
    try:
        planted = date.fromisoformat(planted_date_str)
        age_days = max(1, (date.today() - planted).days + 1)
    except ValueError:
        age_days = 1
    for st in stages:
        if st["dayStart"] <= age_days <= st["dayEnd"]:
            return age_days, st["stageCode"]
    return age_days, (stages[-1]["stageCode"] if stages else "vegetative")


def make_handler(
    db: Database,
    *,
    allow_weather_network: bool = True,
    allow_maps_network: bool | None = None,
    allow_ai_network: bool | None = None,
) -> type[BaseHTTPRequestHandler]:
    maps_net = allow_weather_network if allow_maps_network is None else allow_maps_network
    ai_net = allow_weather_network if allow_ai_network is None else allow_ai_network

    class AgroApiHandler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, format: str, *args: Any) -> None:
            # Gọn gàng trên console
            sys.stdout.write(f"[API] {self.address_string()} - {format % args}\n")

        def _send_json(self, payload: Any, status: int = HTTPStatus.OK) -> None:
            body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header("Access-Control-Allow-Methods", "GET, POST, PATCH, DELETE, OPTIONS")
            self.send_header("Access-Control-Allow-Headers", "Content-Type, Authorization")
            self.end_headers()
            self.wfile.write(body)

        def _handle_exception(self, exc: Exception) -> None:
            if isinstance(exc, _BadRequestError):
                return self._send_json({"error": str(exc)}, HTTPStatus.BAD_REQUEST)
            if isinstance(exc, _UnauthorizedError):
                return self._send_json({"error": str(exc)}, HTTPStatus.UNAUTHORIZED)
            if isinstance(exc, _PayloadTooLargeError):
                return self._send_json(
                    {"error": str(exc)}, HTTPStatus.REQUEST_ENTITY_TOO_LARGE
                )
            sys.stderr.write(f"[API ERROR] {type(exc).__name__}: {exc}\n")
            return self._send_json(
                {"error": "Lỗi máy chủ nội bộ"}, HTTPStatus.INTERNAL_SERVER_ERROR
            )

        def _read_json_body(self) -> dict[str, Any]:
            raw_len = (self.headers.get("Content-Length") or "0").strip()
            try:
                length = int(raw_len)
            except ValueError as exc:
                raise _BadRequestError("Header Content-Length không hợp lệ") from exc
            if length < 0:
                raise _BadRequestError("Header Content-Length không hợp lệ")
            if length > MAX_BODY_BYTES:
                raise _PayloadTooLargeError(
                    f"Dữ liệu gửi lên vượt quá giới hạn {MAX_BODY_BYTES // (1024 * 1024)}MB"
                )
            if length == 0:
                return {}
            try:
                raw = self.rfile.read(length).decode("utf-8")
                parsed = json.loads(raw) if raw.strip() else {}
            except (UnicodeDecodeError, json.JSONDecodeError) as exc:
                raise _BadRequestError("Nội dung JSON không hợp lệ") from exc
            if not isinstance(parsed, dict):
                raise _BadRequestError("Body phải là một JSON object")
            return parsed

        def _resolve_user_id(self) -> str:
            auth = (self.headers.get("Authorization") or "").strip()
            if not auth:
                return DEFAULT_USER_ID
            if not auth.startswith("Bearer "):
                raise _UnauthorizedError("Header Authorization phải theo chuẩn Bearer")
            token = auth[7:].strip()
            if not token:
                raise _UnauthorizedError("Thiếu token xác thực")
            with db.connect() as conn:
                row = conn.execute(
                    "SELECT id FROM users_profiles WHERE token = ?", (token,)
                ).fetchone()
                if row:
                    return str(row["id"])
            raise _UnauthorizedError("Token xác thực không hợp lệ")

        def do_OPTIONS(self) -> None:
            self.send_response(HTTPStatus.NO_CONTENT)
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header("Access-Control-Allow-Methods", "GET, POST, PATCH, DELETE, OPTIONS")
            self.send_header("Access-Control-Allow-Headers", "Content-Type, Authorization")
            self.send_header("Content-Length", "0")
            self.end_headers()

        def do_GET(self) -> None:
            parsed = urllib.parse.urlparse(self.path)
            path = parsed.path.rstrip("/")
            qs = urllib.parse.parse_qs(parsed.query)

            try:
                if path == "/api/v1/health":
                    with db.connect() as conn:
                        crops_cnt = conn.execute("SELECT COUNT(*) FROM crops").fetchone()[0]
                        dis_cnt = conn.execute("SELECT COUNT(*) FROM diseases").fetchone()[0]
                    return self._send_json(
                        {
                            "status": "ok",
                            "service": "AgroLibrary REST API v1",
                            "cropsCount": crops_cnt,
                            "diseasesCount": dis_cnt,
                            "geminiConfigured": is_gemini_configured(),
                            "geminiModel": get_gemini_model(),
                            "geminiFallbackModel": get_gemini_fallback_model(),
                            "googleMapsConfigured": is_google_maps_configured(),
                            "timestamp": utc_now_iso(),
                        }
                    )

                if path == "/api/v1/maps/search":
                    q = (qs.get("q") or [""])[0].strip()
                    result = search_places(q, allow_network=maps_net)
                    return self._send_json(result)

                if path == "/api/v1/maps/reverse":
                    lat_s = (qs.get("lat") or [""])[0].strip()
                    lng_s = (qs.get("lng") or qs.get("lon") or [""])[0].strip()
                    if not lat_s or not lng_s:
                        return self._send_json(
                            {"error": "Thiếu tham số lat và lng"},
                            HTTPStatus.BAD_REQUEST,
                        )
                    try:
                        lat_v = float(lat_s)
                        lng_v = float(lng_s)
                    except ValueError:
                        return self._send_json(
                            {"error": "Tham số lat hoặc lng không hợp lệ"},
                            HTTPStatus.BAD_REQUEST,
                        )
                    result = reverse_geocode(lat_v, lng_v, allow_network=maps_net)
                    return self._send_json(result)

                if path == "/api/v1/library/sync":
                    with db.connect() as conn:
                        crops = [
                            _serialize_crop_row(conn, r, include_details=True)
                            for r in conn.execute("SELECT * FROM crops ORDER BY name_vi ASC").fetchall()
                        ]
                        diseases = [
                            _serialize_disease_row(conn, r)
                            for r in conn.execute("SELECT * FROM diseases ORDER BY name_vi ASC").fetchall()
                        ]
                        tips = [
                            {
                                "id": t["id"],
                                "cropId": t["crop_id"],
                                "topic": t["topic"],
                                "title": t["title"],
                                "subtitle": t["subtitle"],
                                "details": json.loads(t["details_json"]),
                                "iconKey": t["icon_key"],
                                "colorHex": t["color_hex"],
                                "tintHex": t["tint_hex"],
                            }
                            for t in conn.execute("SELECT * FROM cultivation_tips").fetchall()
                        ]
                    return self._send_json(
                        {
                            "syncedAt": utc_now_iso(),
                            "crops": crops,
                            "diseases": diseases,
                            "tips": tips,
                        }
                    )

                if path == "/api/v1/news":
                    q = strip_vn_accents((qs.get("q") or [""])[0]).strip()
                    category = (qs.get("category") or [""])[0].strip()
                    news_path = BACKEND_DIR.parent / "assets" / "presets" / "news_library.json"
                    raw_items: list[dict[str, Any]] = []
                    if news_path.exists():
                        data = json.loads(news_path.read_text(encoding="utf-8"))
                        raw_items = data.get("items", [])
                    items = []
                    for item in raw_items:
                        if category and category != "Tất cả":
                            if item.get("category", "") != category and strip_vn_accents(
                                item.get("category", "")
                            ) != strip_vn_accents(category):
                                continue
                        if q:
                            hay = strip_vn_accents(
                                " ".join(
                                    [
                                        str(item.get("title", "")),
                                        str(item.get("summary", "")),
                                        str(item.get("content", "")),
                                        str(item.get("category", "")),
                                        str(item.get("source", "")),
                                        " ".join(str(t) for t in item.get("tags", [])),
                                    ]
                                )
                            )
                            if q not in hay:
                                continue
                        items.append(item)
                    return self._send_json({"count": len(items), "items": items})

                if path == "/api/v1/crops":
                    q = strip_vn_accents((qs.get("q") or [""])[0])
                    category = (qs.get("category") or [""])[0].strip()
                    with db.connect() as conn:
                        rows = conn.execute("SELECT * FROM crops ORDER BY name_vi ASC").fetchall()
                        items = []
                        for r in rows:
                            if category and category != "Tất cả" and r["category"] != category:
                                continue
                            if q and q not in r["search_norm"]:
                                continue
                            items.append(_serialize_crop_row(conn, r, include_details=True))
                    return self._send_json({"count": len(items), "items": items})

                if path.startswith("/api/v1/crops/"):
                    crop_id = path.split("/")[-1]
                    with db.connect() as conn:
                        row = conn.execute(
                            "SELECT * FROM crops WHERE id = ? OR slug = ?", (crop_id, crop_id)
                        ).fetchone()
                        if not row:
                            return self._send_json({"error": "Không tìm thấy cây trồng"}, HTTPStatus.NOT_FOUND)
                        return self._send_json(_serialize_crop_row(conn, row, include_details=True))

                if path == "/api/v1/diseases":
                    q = strip_vn_accents((qs.get("q") or [""])[0])
                    agent = (qs.get("agent_type") or [""])[0].strip()
                    crop_id = (qs.get("crop_id") or [""])[0].strip()
                    with db.connect() as conn:
                        if crop_id:
                            rows = conn.execute(
                                """
                                SELECT d.* FROM diseases d
                                JOIN crop_diseases cd ON cd.disease_id = d.id
                                WHERE cd.crop_id = ?
                                ORDER BY d.name_vi ASC
                                """,
                                (crop_id,),
                            ).fetchall()
                        else:
                            rows = conn.execute("SELECT * FROM diseases ORDER BY name_vi ASC").fetchall()
                        items = []
                        for r in rows:
                            if agent and agent != "Tất cả" and r["agent_type"] != agent:
                                continue
                            if q and q not in r["search_norm"]:
                                continue
                            items.append(_serialize_disease_row(conn, r))
                    return self._send_json({"count": len(items), "items": items})

                if path.startswith("/api/v1/diseases/"):
                    dis_id = path.split("/")[-1]
                    with db.connect() as conn:
                        row = conn.execute(
                            "SELECT * FROM diseases WHERE id = ? OR slug = ?", (dis_id, dis_id)
                        ).fetchone()
                        if not row:
                            return self._send_json({"error": "Không tìm thấy bệnh hại"}, HTTPStatus.NOT_FOUND)
                        return self._send_json(_serialize_disease_row(conn, row))

                if path == "/api/v1/fertilizers":
                    q = strip_vn_accents((qs.get("q") or [""])[0])
                    stage = (qs.get("stage") or [""])[0].strip()
                    with db.connect() as conn:
                        rows = conn.execute("SELECT * FROM market_fertilizers").fetchall()
                        items = []
                        for f in rows:
                            stages_list = json.loads(f["suitable_stages_json"])
                            if stage and stage not in stages_list:
                                continue
                            if q and q not in f["search_norm"]:
                                continue
                            items.append(
                                {
                                    "id": f["id"],
                                    "name": f["name"],
                                    "brand": f["brand"],
                                    "npkLabel": f["npk_label"],
                                    "nPct": f["n_pct"],
                                    "pPct": f["p_pct"],
                                    "kPct": f["k_pct"],
                                    "fertilizerType": f["fertilizer_type"],
                                    "suitableStages": stages_list,
                                    "usageGuide": f["usage_guide"],
                                    "priceRangeVnd": f["price_range_vnd"],
                                    "packUnit": f["pack_unit"],
                                    "highlights": f["highlights"],
                                }
                            )
                    return self._send_json({"count": len(items), "items": items})

                if path == "/api/v1/tips":
                    crop_id = (qs.get("crop_id") or [""])[0].strip()
                    with db.connect() as conn:
                        if crop_id:
                            rows = conn.execute(
                                "SELECT * FROM cultivation_tips WHERE crop_id = ? OR crop_id IS NULL",
                                (crop_id,),
                            ).fetchall()
                        else:
                            rows = conn.execute("SELECT * FROM cultivation_tips").fetchall()
                        items = [
                            {
                                "id": t["id"],
                                "cropId": t["crop_id"],
                                "topic": t["topic"],
                                "title": t["title"],
                                "subtitle": t["subtitle"],
                                "details": json.loads(t["details_json"]),
                                "iconKey": t["icon_key"],
                                "colorHex": t["color_hex"],
                                "tintHex": t["tint_hex"],
                            }
                            for t in rows
                        ]
                    return self._send_json({"count": len(items), "items": items})

                if path == "/api/v1/weather/advisory":
                    city = (qs.get("city") or [""])[0].strip() or None
                    lat_s = (qs.get("lat") or [""])[0].strip()
                    lon_s = (qs.get("lon") or [""])[0].strip()
                    try:
                        lat = float(lat_s) if lat_s else None
                        lon = float(lon_s) if lon_s else None
                    except ValueError as exc:
                        raise _BadRequestError("Tham số lat hoặc lon không hợp lệ") from exc
                    advisory = fetch_weather_advisory(
                        lat=lat,
                        lon=lon,
                        city=city,
                        allow_network=allow_weather_network,
                    )
                    advisory["supportedCities"] = [
                        {"key": k, "name": v[2], "lat": v[0], "lon": v[1]}
                        for k, v in CITY_COORDS.items()
                    ]
                    return self._send_json(advisory)

                if path == "/api/v1/diagnose/history":
                    uid = self._resolve_user_id()
                    with db.connect() as conn:
                        rows = conn.execute(
                            """
                            SELECT dr.*, c.name_vi AS crop_name, d.name_vi AS disease_name
                            FROM diagnosis_records dr
                            LEFT JOIN crops c ON c.id = dr.crop_id
                            LEFT JOIN diseases d ON d.id = dr.predicted_disease_id
                            WHERE dr.user_id = ?
                            ORDER BY dr.created_at DESC
                            LIMIT 50
                            """,
                            (uid,),
                        ).fetchall()
                        items = [
                            {
                                "id": r["id"],
                                "cropId": r["crop_id"],
                                "cropName": r["crop_name"],
                                "method": r["method"],
                                "imageUrl": r["image_url"],
                                "affectedPart": r["affected_part"],
                                "selectedSymptoms": json.loads(r["selected_symptoms_json"]),
                                "predictedDiseaseId": r["predicted_disease_id"],
                                "predictedDiseaseName": r["disease_name"],
                                "confidence": r["confidence"],
                                "predictions": json.loads(r["alternatives_json"]),
                                "createdAt": r["created_at"],
                            }
                            for r in rows
                        ]
                    return self._send_json({"count": len(items), "items": items})

                if path == "/api/v1/me/profile":
                    uid = self._resolve_user_id()
                    with db.connect() as conn:
                        u = conn.execute(
                            "SELECT id, email, display_name, location_name, latitude, longitude, role, is_verified_expert FROM users_profiles WHERE id = ?",
                            (uid,),
                        ).fetchone()
                        if not u:
                            return self._send_json({"error": "User not found"}, HTTPStatus.NOT_FOUND)
                        return self._send_json(
                            {
                                "id": u["id"],
                                "email": u["email"],
                                "displayName": u["display_name"],
                                "locationName": u["location_name"],
                                "latitude": u["latitude"],
                                "longitude": u["longitude"],
                                "role": u["role"],
                                "isVerifiedExpert": bool(u["is_verified_expert"]),
                            }
                        )

                if path == "/api/v1/me/crops":
                    uid = self._resolve_user_id()
                    with db.connect() as conn:
                        rows = conn.execute(
                            """
                            SELECT uc.*, c.name_vi, c.emoji, c.category
                            FROM user_crops uc
                            JOIN crops c ON c.id = uc.crop_id
                            WHERE uc.user_id = ?
                            ORDER BY uc.created_at ASC
                            """,
                            (uid,),
                        ).fetchall()
                        items = []
                        for r in rows:
                            stages = conn.execute(
                                "SELECT stage_code, day_start, day_end FROM crop_stages WHERE crop_id = ? ORDER BY day_start ASC",
                                (r["crop_id"],),
                            ).fetchall()
                            st_list = [
                                {"stageCode": s["stage_code"], "dayStart": s["day_start"], "dayEnd": s["day_end"]}
                                for s in stages
                            ]
                            age_days, computed_stage = _compute_crop_age_stage(r["planted_date"], st_list)
                            items.append(
                                {
                                    "id": r["id"],
                                    "cropId": r["crop_id"],
                                    "cropName": r["name_vi"],
                                    "emoji": r["emoji"],
                                    "category": r["category"],
                                    "plantCount": r["plant_count"],
                                    "plantedDate": r["planted_date"],
                                    "ageDays": age_days,
                                    "computedStage": computed_stage,
                                    "currentStage": r["current_stage"],
                                    "reminderEnabled": bool(r["reminder_enabled"]),
                                    "notes": r["notes"],
                                }
                            )
                    return self._send_json({"count": len(items), "items": items})

                if path == "/api/v1/me/bookmarks":
                    uid = self._resolve_user_id()
                    with db.connect() as conn:
                        rows = conn.execute(
                            "SELECT * FROM user_bookmarks WHERE user_id = ? ORDER BY created_at DESC",
                            (uid,),
                        ).fetchall()
                        items = [
                            {
                                "id": r["id"],
                                "targetType": r["target_type"],
                                "targetId": r["target_id"],
                                "createdAt": r["created_at"],
                            }
                            for r in rows
                        ]
                    return self._send_json({"count": len(items), "items": items})

                if path == "/api/v1/nutrition/recipes":
                    uid = self._resolve_user_id()
                    with db.connect() as conn:
                        rows = conn.execute(
                            "SELECT * FROM nutrition_recipes WHERE user_id = ? ORDER BY created_at DESC",
                            (uid,),
                        ).fetchall()
                        items = [
                            {
                                "id": r["id"],
                                "title": r["title"],
                                "timeBlock": r["time_block"],
                                "weatherCode": r["weather_code"],
                                "weightingMode": r["weighting_mode"],
                                "totalPlants": r["total_plants"],
                                "items": json.loads(r["items_json"]),
                                "result": json.loads(r["result_json"]),
                                "createdAt": r["created_at"],
                            }
                            for r in rows
                        ]
                    return self._send_json({"count": len(items), "items": items})

                if path == "/api/v1/community/posts":
                    uid = self._resolve_user_id()
                    crop_id = (qs.get("crop_id") or [""])[0].strip()
                    expert_only = (qs.get("expert_only") or [""])[0].lower() == "true"
                    with db.connect() as conn:
                        rows = conn.execute(
                            """
                            SELECT p.*, u.display_name, u.is_verified_expert,
                                   c.name_vi AS crop_name, c.emoji AS crop_emoji
                            FROM community_posts p
                            JOIN users_profiles u ON u.id = p.user_id
                            LEFT JOIN crops c ON c.id = p.crop_id
                            ORDER BY p.created_at DESC
                            """
                        ).fetchall()
                        liked_ids = {
                            r["post_id"]
                            for r in conn.execute(
                                "SELECT post_id FROM community_likes WHERE user_id = ?",
                                (uid,),
                            ).fetchall()
                        }
                        items = []
                        for r in rows:
                            if crop_id and r["crop_id"] != crop_id:
                                continue
                            if expert_only and not r["has_expert_reply"]:
                                continue
                            comments = conn.execute(
                                """
                                SELECT cc.*, u.display_name, u.is_verified_expert
                                FROM community_comments cc
                                JOIN users_profiles u ON u.id = cc.user_id
                                WHERE cc.post_id = ?
                                ORDER BY cc.created_at ASC
                                """,
                                (r["id"],),
                            ).fetchall()
                            items.append(
                                {
                                    "id": r["id"],
                                    "author": r["display_name"],
                                    "location": r["location_name"],
                                    "cropId": r["crop_id"],
                                    "cropTag": r["crop_name"] or "Chung",
                                    "cropEmoji": r["crop_emoji"] or "🌱",
                                    "content": r["content"],
                                    "imagesBase64": json.loads(r["image_urls_json"] or "[]")[:3],
                                    "likesCount": r["likes_count"],
                                    "likedByMe": r["id"] in liked_ids,
                                    "commentsCount": len(comments),
                                    "hasExpertReply": bool(r["has_expert_reply"]),
                                    "comments": [
                                        {
                                            "id": cm["id"],
                                            "author": cm["display_name"],
                                            "content": cm["content"],
                                            "isExpertAnswer": bool(cm["is_expert_answer"] or cm["is_verified_expert"]),
                                            "createdAt": cm["created_at"],
                                        }
                                        for cm in comments
                                    ],
                                    "createdAt": r["created_at"],
                                }
                            )
                    return self._send_json({"count": len(items), "items": items})

                return self._send_json({"error": f"Endpoint không tồn tại: {path}"}, HTTPStatus.NOT_FOUND)
            except Exception as exc:
                return self._handle_exception(exc)

        def do_POST(self) -> None:
            parsed = urllib.parse.urlparse(self.path)
            path = parsed.path.rstrip("/")
            try:
                body = self._read_json_body()
                uid = self._resolve_user_id()

                if path == "/api/v1/ai/chat":
                    message = str(body.get("message") or "").strip()
                    if not message:
                        return self._send_json(
                            {"error": "Thiếu nội dung tin nhắn (message)"},
                            HTTPStatus.BAD_REQUEST,
                        )
                    history = body.get("history")
                    app_context = body.get("appContext")
                    result = chat_with_gemini(
                        message,
                        history if isinstance(history, list) else [],
                        app_context if isinstance(app_context, dict) else {},
                        allow_network=ai_net,
                    )
                    return self._send_json(result)

                if path == "/api/v1/auth/register":
                    email = (body.get("email") or "").strip().lower()
                    password = body.get("password") or ""
                    display_name = (body.get("displayName") or "Người làm vườn").strip()
                    if not email or len(password) < 4:
                        return self._send_json(
                            {"error": "Email và mật khẩu (>= 4 ký tự) là bắt buộc"},
                            HTTPStatus.BAD_REQUEST,
                        )
                    new_id = str(uuid.uuid4())
                    token = secrets.token_hex(24)
                    try:
                        with db.connect() as conn:
                            conn.execute(
                                """
                                INSERT INTO users_profiles (
                                    id, email, password_hash, token, display_name,
                                    location_name, role, is_verified_expert, created_at
                                ) VALUES (?, ?, ?, ?, ?, ?, 'farmer', 0, ?)
                                """,
                                (
                                    new_id, email, hash_password(password), token,
                                    display_name, body.get("locationName") or "Việt Nam",
                                    utc_now_iso(),
                                ),
                            )
                    except sqlite3.IntegrityError:
                        return self._send_json({"error": "Email đã được đăng ký"}, HTTPStatus.CONFLICT)
                    return self._send_json(
                        {"userId": new_id, "token": token, "displayName": display_name},
                        HTTPStatus.CREATED,
                    )

                if path == "/api/v1/auth/login":
                    email = (body.get("email") or "").strip().lower()
                    password = body.get("password") or ""
                    with db.connect() as conn:
                        u = conn.execute(
                            "SELECT * FROM users_profiles WHERE email = ?",
                            (email,),
                        ).fetchone()
                        if not u or not verify_password(password, u["password_hash"]):
                            return self._send_json({"error": "Sai email hoặc mật khẩu"}, HTTPStatus.UNAUTHORIZED)
                        return self._send_json(
                            {
                                "userId": u["id"],
                                "token": u["token"],
                                "displayName": u["display_name"],
                                "role": u["role"],
                            }
                        )

                if path == "/api/v1/diagnose/symptoms":
                    result = diagnose_by_symptoms(
                        db,
                        user_id=uid,
                        crop_id=body.get("cropId"),
                        affected_part=body.get("affectedPart"),
                        symptom_tags=body.get("symptomTags") or [],
                        free_text=body.get("freeText") or "",
                    )
                    return self._send_json(result, HTTPStatus.CREATED)

                if path == "/api/v1/diagnose/image":
                    result = diagnose_by_image(
                        db,
                        user_id=uid,
                        crop_id=body.get("cropId"),
                        image_base64=body.get("imageBase64"),
                        filename=body.get("filename") or "leaf.jpg",
                        hint_symptoms=body.get("hintSymptoms") or [],
                    )
                    return self._send_json(result, HTTPStatus.CREATED)

                if path == "/api/v1/me/crops":
                    crop_id = body.get("cropId")
                    if not crop_id:
                        return self._send_json({"error": "Thiếu cropId"}, HTTPStatus.BAD_REQUEST)
                    rec_id = str(uuid.uuid4())
                    now = utc_now_iso()
                    planted = body.get("plantedDate") or date.today().isoformat()
                    plant_count = max(1, int(body.get("plantCount") or 20))
                    stage = body.get("currentStage") or "vegetative"
                    with db.connect() as conn:
                        conn.execute(
                            """
                            INSERT INTO user_crops (
                                id, user_id, crop_id, plant_count, planted_date,
                                current_stage, reminder_enabled, notes, created_at, updated_at
                            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                            """,
                            (
                                rec_id, uid, crop_id, plant_count, planted, stage,
                                1 if body.get("reminderEnabled") else 0,
                                body.get("notes") or "", now, now,
                            ),
                        )
                    return self._send_json({"id": rec_id, "cropId": crop_id, "plantCount": plant_count}, HTTPStatus.CREATED)

                if path == "/api/v1/me/bookmarks":
                    ttype = body.get("targetType")
                    tid = body.get("targetId")
                    if ttype not in {"crop", "disease", "tip"} or not tid:
                        return self._send_json({"error": "targetType hoặc targetId không hợp lệ"}, HTTPStatus.BAD_REQUEST)
                    rec_id = str(uuid.uuid4())
                    with db.connect() as conn:
                        conn.execute(
                            """
                            INSERT OR IGNORE INTO user_bookmarks (id, user_id, target_type, target_id, created_at)
                            VALUES (?, ?, ?, ?, ?)
                            """,
                            (rec_id, uid, ttype, tid, utc_now_iso()),
                        )
                    return self._send_json({"status": "bookmarked", "targetType": ttype, "targetId": tid}, HTTPStatus.CREATED)

                if path == "/api/v1/nutrition/recipes":
                    rec_id = str(uuid.uuid4())
                    title = (body.get("title") or "Công thức pH & EC chung").strip()
                    now = utc_now_iso()
                    with db.connect() as conn:
                        conn.execute(
                            """
                            INSERT INTO nutrition_recipes (
                                id, user_id, title, time_block, weather_code,
                                weighting_mode, total_plants, items_json, result_json, created_at
                            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                            """,
                            (
                                rec_id,
                                uid,
                                title,
                                int(body.get("timeBlock") or 1),
                                body.get("weatherCode") or "mild",
                                body.get("weightingMode") or "plant_count",
                                int(body.get("totalPlants") or 0),
                                json.dumps(body.get("items") or [], ensure_ascii=False),
                                json.dumps(body.get("result") or {}, ensure_ascii=False),
                                now,
                            ),
                        )
                    return self._send_json({"id": rec_id, "title": title, "createdAt": now}, HTTPStatus.CREATED)

                if path == "/api/v1/community/posts":
                    content = (body.get("content") or "").strip()
                    raw_images = body.get("imagesBase64")
                    images = (
                        [img for img in raw_images if isinstance(img, str) and img.strip()][:3]
                        if isinstance(raw_images, list)
                        else []
                    )
                    if not content and not images:
                        return self._send_json({"error": "Nội dung câu hỏi không được để trống"}, HTTPStatus.BAD_REQUEST)
                    post_id = str(uuid.uuid4())
                    now = utc_now_iso()
                    with db.connect() as conn:
                        conn.execute(
                            """
                            INSERT INTO community_posts (
                                id, user_id, crop_id, location_name, content, image_urls_json,
                                likes_count, comments_count, has_expert_reply, created_at
                            ) VALUES (?, ?, ?, ?, ?, ?, 0, 0, 0, ?)
                            """,
                            (
                                post_id,
                                uid,
                                body.get("cropId"),
                                body.get("location") or "Việt Nam",
                                content,
                                json.dumps(images, ensure_ascii=False),
                                now,
                            ),
                        )
                    return self._send_json(
                        {"id": post_id, "content": content, "imagesBase64": images, "createdAt": now},
                        HTTPStatus.CREATED,
                    )

                if path.startswith("/api/v1/community/posts/") and path.endswith("/comments"):
                    post_id = path.split("/")[-2]
                    content = (body.get("content") or "").strip()
                    if not content:
                        return self._send_json({"error": "Nội dung bình luận trống"}, HTTPStatus.BAD_REQUEST)
                    cid = str(uuid.uuid4())
                    now = utc_now_iso()
                    with db.connect() as conn:
                        post_exists = conn.execute(
                            "SELECT 1 FROM community_posts WHERE id = ?", (post_id,)
                        ).fetchone()
                        if not post_exists:
                            return self._send_json({"error": "Không tìm thấy bài viết"}, HTTPStatus.NOT_FOUND)
                        u = conn.execute(
                            "SELECT is_verified_expert FROM users_profiles WHERE id = ?", (uid,)
                        ).fetchone()
                        is_expert = 1 if (u and u["is_verified_expert"]) else 0
                        conn.execute(
                            """
                            INSERT INTO community_comments (
                                id, post_id, user_id, content, is_expert_answer, is_accepted, created_at
                            ) VALUES (?, ?, ?, ?, ?, 0, ?)
                            """,
                            (cid, post_id, uid, content, is_expert, now),
                        )
                        conn.execute(
                            """
                            UPDATE community_posts
                            SET comments_count = comments_count + 1,
                                has_expert_reply = CASE WHEN ? = 1 THEN 1 ELSE has_expert_reply END
                            WHERE id = ?
                            """,
                            (is_expert, post_id),
                        )
                    return self._send_json({"id": cid, "postId": post_id, "content": content}, HTTPStatus.CREATED)

                if path.startswith("/api/v1/community/posts/") and path.endswith("/like"):
                    post_id = path.split("/")[-2]
                    with db.connect() as conn:
                        post_exists = conn.execute(
                            "SELECT 1 FROM community_posts WHERE id = ?", (post_id,)
                        ).fetchone()
                        if not post_exists:
                            return self._send_json({"error": "Không tìm thấy bài viết"}, HTTPStatus.NOT_FOUND)
                        deleted = conn.execute(
                            "DELETE FROM community_likes WHERE post_id = ? AND user_id = ?",
                            (post_id, uid),
                        )
                        if deleted.rowcount > 0:
                            conn.execute(
                                "UPDATE community_posts SET likes_count = MAX(0, likes_count - 1) WHERE id = ?",
                                (post_id,),
                            )
                            liked = False
                        else:
                            inserted = conn.execute(
                                "INSERT OR IGNORE INTO community_likes (post_id, user_id, created_at) VALUES (?, ?, ?)",
                                (post_id, uid, utc_now_iso()),
                            )
                            if inserted.rowcount > 0:
                                conn.execute(
                                    "UPDATE community_posts SET likes_count = likes_count + 1 WHERE id = ?",
                                    (post_id,),
                                )
                            liked = True
                        row = conn.execute(
                            "SELECT likes_count FROM community_posts WHERE id = ?", (post_id,)
                        ).fetchone()
                        likes_count = row["likes_count"] if row else 0
                    return self._send_json({"postId": post_id, "liked": liked, "likesCount": likes_count})

                return self._send_json({"error": f"Endpoint không tồn tại: {path}"}, HTTPStatus.NOT_FOUND)
            except Exception as exc:
                return self._handle_exception(exc)

        def do_PATCH(self) -> None:
            parsed = urllib.parse.urlparse(self.path)
            path = parsed.path.rstrip("/")
            try:
                body = self._read_json_body()
                uid = self._resolve_user_id()

                if path == "/api/v1/me/profile":
                    with db.connect() as conn:
                        conn.execute(
                            """
                            UPDATE users_profiles
                            SET display_name = COALESCE(?, display_name),
                                location_name = COALESCE(?, location_name),
                                latitude = COALESCE(?, latitude),
                                longitude = COALESCE(?, longitude)
                            WHERE id = ?
                            """,
                            (
                                body.get("displayName"),
                                body.get("locationName"),
                                body.get("latitude"),
                                body.get("longitude"),
                                uid,
                            ),
                        )
                    return self._send_json({"status": "updated"})

                if path.startswith("/api/v1/me/crops/"):
                    rec_id = path.split("/")[-1]
                    with db.connect() as conn:
                        conn.execute(
                            """
                            UPDATE user_crops
                            SET plant_count = COALESCE(?, plant_count),
                                planted_date = COALESCE(?, planted_date),
                                current_stage = COALESCE(?, current_stage),
                                reminder_enabled = COALESCE(?, reminder_enabled),
                                notes = COALESCE(?, notes),
                                updated_at = ?
                            WHERE id = ? AND user_id = ?
                            """,
                            (
                                body.get("plantCount"),
                                body.get("plantedDate"),
                                body.get("currentStage"),
                                (1 if body["reminderEnabled"] else 0) if "reminderEnabled" in body else None,
                                body.get("notes"),
                                utc_now_iso(),
                                rec_id,
                                uid,
                            ),
                        )
                    return self._send_json({"status": "updated", "id": rec_id})

                return self._send_json({"error": f"Endpoint không tồn tại: {path}"}, HTTPStatus.NOT_FOUND)
            except Exception as exc:
                return self._handle_exception(exc)

        def do_DELETE(self) -> None:
            parsed = urllib.parse.urlparse(self.path)
            path = parsed.path.rstrip("/")
            try:
                uid = self._resolve_user_id()
                if path.startswith("/api/v1/me/crops/"):
                    rec_id = path.split("/")[-1]
                    with db.connect() as conn:
                        conn.execute("DELETE FROM user_crops WHERE id = ? AND user_id = ?", (rec_id, uid))
                    return self._send_json({"status": "deleted", "id": rec_id})

                if path.startswith("/api/v1/nutrition/recipes/"):
                    rec_id = path.split("/")[-1]
                    with db.connect() as conn:
                        conn.execute("DELETE FROM nutrition_recipes WHERE id = ? AND user_id = ?", (rec_id, uid))
                    return self._send_json({"status": "deleted", "id": rec_id})

                if path.startswith("/api/v1/me/bookmarks/"):
                    parts = path.split("/")
                    if len(parts) >= 6:
                        ttype, tid = parts[-2], parts[-1]
                        with db.connect() as conn:
                            conn.execute(
                                "DELETE FROM user_bookmarks WHERE user_id = ? AND target_type = ? AND target_id = ?",
                                (uid, ttype, tid),
                            )
                        return self._send_json({"status": "removed"})

                return self._send_json({"error": f"Endpoint không tồn tại: {path}"}, HTTPStatus.NOT_FOUND)
            except Exception as exc:
                return self._handle_exception(exc)

    return AgroApiHandler


def create_server(
    host: str = "127.0.0.1",
    port: int = 8080,
    db: Database | None = None,
    *,
    allow_weather_network: bool = True,
    allow_maps_network: bool | None = None,
    allow_ai_network: bool | None = None,
) -> ThreadingHTTPServer:
    database = db or Database()
    handler = make_handler(
        database,
        allow_weather_network=allow_weather_network,
        allow_maps_network=allow_maps_network,
        allow_ai_network=allow_ai_network,
    )
    return ThreadingHTTPServer((host, port), handler)


def main() -> None:
    parser = argparse.ArgumentParser(description="Chạy Backend REST API Thư viện Nông học")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8080)
    args = parser.parse_args()

    server = create_server(args.host, args.port)
    print(f"AgroLibrary REST API đang chạy tại http://{args.host}:{args.port}/api/v1/health")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nĐã dừng server.")
        server.server_close()


if __name__ == "__main__":
    main()
