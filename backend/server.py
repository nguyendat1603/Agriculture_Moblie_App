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
import sys
import urllib.parse
import uuid
from collections.abc import Callable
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
    strip_vn_accents,
    utc_now_iso,
)

MAX_BODY_BYTES = 2 * 1024 * 1024  # 2 MB


class _BadRequestError(Exception):
    pass


class _UnauthorizedError(Exception):
    pass


class _PayloadTooLargeError(Exception):
    pass


from services.auth_service import (
    AuthError,
    change_password,
    get_authenticated_user,
    login_or_register_facebook,
    login_or_register_google,
    login_or_register_phone,
    login_with_password,
    logout_user,
    register_with_password,
    register_with_username,
    request_email_otp,
    reset_password_with_otp,
    verify_email_otp,
    verify_google_id_token,
)
from services.diagnosis_service import diagnose_by_image, diagnose_by_symptoms
from services.gemini_service import (
    chat_with_gemini,
    get_gemini_fallback_model,
    get_gemini_model,
    is_gemini_configured,
)
from services.news_rss_service import fetch_daily_news


def _serialize_stage_row(s: Any) -> dict[str, Any]:
    return {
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


def _serialize_disease_row(row: Any, affected_crops: list[str]) -> dict[str, Any]:
    return {
        "id": row["id"],
        "slug": row["slug"],
        "eppoCode": row["eppo_code"],
        "nameVi": row["name_vi"],
        "scientificName": row["scientific_name"],
        "agentType": row["agent_type"],
        "severity": row["severity"],
        "affectedCrops": affected_crops,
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


def _serialize_tip_row(t: Any) -> dict[str, Any]:
    keys = t.keys()
    image_asset = (t["image_asset"] if "image_asset" in keys else "") or None
    applicable_crop_ids = (
        json.loads(t["applicable_crop_ids_json"])
        if "applicable_crop_ids_json" in keys and t["applicable_crop_ids_json"]
        else []
    )
    applicable_families = (
        json.loads(t["applicable_families_json"])
        if "applicable_families_json" in keys and t["applicable_families_json"]
        else []
    )
    return {
        "id": t["id"],
        "cropId": t["crop_id"],
        "topic": t["topic"],
        "title": t["title"],
        "subtitle": t["subtitle"],
        "details": json.loads(t["details_json"]),
        "iconKey": t["icon_key"],
        "colorHex": t["color_hex"],
        "tintHex": t["tint_hex"],
        "imageAsset": image_asset,
        "applicableCropIds": applicable_crop_ids,
        "applicableFamilies": applicable_families,
    }


def _serialize_crop_row(
    row: Any,
    *,
    stages: list[dict[str, Any]] | None = None,
    related_diseases: list[dict[str, Any]] | None = None,
) -> dict[str, Any]:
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
    if stages is not None:
        item["stages"] = stages
    if related_diseases is not None:
        item["relatedDiseases"] = related_diseases
    return item


def _load_affected_crops_by_disease(
    conn: Any, disease_ids: list[str] | None = None
) -> dict[str, list[str]]:
    if disease_ids is not None:
        if not disease_ids:
            return {}
        placeholders = ",".join("?" for _ in disease_ids)
        rows = conn.execute(
            f"SELECT crop_id, disease_id FROM crop_diseases WHERE disease_id IN ({placeholders})",
            disease_ids,
        ).fetchall()
    else:
        rows = conn.execute("SELECT crop_id, disease_id FROM crop_diseases").fetchall()
    mapping: dict[str, list[str]] = {}
    for r in rows:
        mapping.setdefault(r["disease_id"], []).append(r["crop_id"])
    return mapping


def _load_crop_library_relations(
    conn: Any,
) -> tuple[
    dict[str, list[dict[str, Any]]],
    list[dict[str, Any]],
    dict[str, list[dict[str, Any]]],
]:
    stages_by_crop: dict[str, list[dict[str, Any]]] = {}
    for s in conn.execute("SELECT * FROM crop_stages ORDER BY day_start ASC").fetchall():
        stages_by_crop.setdefault(s["crop_id"], []).append(_serialize_stage_row(s))

    affected_by_disease = _load_affected_crops_by_disease(conn)
    disease_rows = conn.execute("SELECT * FROM diseases ORDER BY name_vi ASC").fetchall()
    serialized_diseases = [
        _serialize_disease_row(d, affected_by_disease.get(d["id"], []))
        for d in disease_rows
    ]
    related_by_crop: dict[str, list[dict[str, Any]]] = {}
    for dis in serialized_diseases:
        for cid in dis["affectedCrops"]:
            related_by_crop.setdefault(cid, []).append(dis)

    return stages_by_crop, serialized_diseases, related_by_crop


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
    allow_ai_network: bool = True,
    google_token_verifier: Callable[[str], dict[str, Any]] | None = None,
) -> type[BaseHTTPRequestHandler]:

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
            if isinstance(exc, AuthError):
                return self._send_json(
                    {"error": exc.message, **exc.extra}, exc.status_code
                )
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

        def _resolve_user_id(self, *, require_auth: bool = False) -> str:
            auth = (self.headers.get("Authorization") or "").strip()
            if not auth:
                if require_auth:
                    raise _UnauthorizedError("Yêu cầu đăng nhập (thiếu Bearer token)")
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
                    uid = str(row["id"])
                    if require_auth and uid == DEFAULT_USER_ID:
                        raise _UnauthorizedError(
                            "Tài khoản Khách không thể thực hiện thao tác này"
                        )
                    return uid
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
                            "timestamp": utc_now_iso(),
                        }
                    )

                if path == "/api/v1/library/sync":
                    with db.connect() as conn:
                        crop_rows = conn.execute("SELECT * FROM crops ORDER BY name_vi ASC").fetchall()
                        stages_by_crop, diseases, related_by_crop = _load_crop_library_relations(conn)
                        crops = [
                            _serialize_crop_row(
                                r,
                                stages=stages_by_crop.get(r["id"], []),
                                related_diseases=related_by_crop.get(r["id"], []),
                            )
                            for r in crop_rows
                        ]
                        tips = [
                            _serialize_tip_row(t)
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
                    force_refresh = (qs.get("refresh") or [""])[0].strip().lower() in {
                        "1",
                        "true",
                        "yes",
                    }
                    allow_live_rss = (
                        os.environ.get("AGRO_ALLOW_LIVE_RSS", "1").strip() != "0"
                    )
                    news_path = BACKEND_DIR.parent / "assets" / "presets" / "news_library.json"
                    news_payload = fetch_daily_news(
                        news_path,
                        allow_network=allow_live_rss,
                        force_refresh=force_refresh,
                    )
                    raw_items: list[dict[str, Any]] = news_payload.get("items", [])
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
                    return self._send_json(
                        {
                            "count": len(items),
                            "sourceMode": news_payload.get("sourceMode", "preset_fallback"),
                            "cachedDate": news_payload.get("cachedDate"),
                            "liveCount": news_payload.get("liveCount", 0),
                            "presetCount": news_payload.get("presetCount", len(raw_items)),
                            "items": items,
                        }
                    )

                if path == "/api/v1/crops":
                    q = strip_vn_accents((qs.get("q") or [""])[0])
                    category = (qs.get("category") or [""])[0].strip()
                    with db.connect() as conn:
                        rows = conn.execute("SELECT * FROM crops ORDER BY name_vi ASC").fetchall()
                        filtered_rows = [
                            r
                            for r in rows
                            if (not category or category == "Tất cả" or r["category"] == category)
                            and (not q or q in r["search_norm"])
                        ]
                        if filtered_rows:
                            stages_by_crop, _, related_by_crop = _load_crop_library_relations(conn)
                            items = [
                                _serialize_crop_row(
                                    r,
                                    stages=stages_by_crop.get(r["id"], []),
                                    related_diseases=related_by_crop.get(r["id"], []),
                                )
                                for r in filtered_rows
                            ]
                        else:
                            items = []
                    return self._send_json({"count": len(items), "items": items})

                if path.startswith("/api/v1/crops/"):
                    crop_id = path.split("/")[-1]
                    with db.connect() as conn:
                        row = conn.execute(
                            "SELECT * FROM crops WHERE id = ? OR slug = ?", (crop_id, crop_id)
                        ).fetchone()
                        if not row:
                            return self._send_json({"error": "Không tìm thấy cây trồng"}, HTTPStatus.NOT_FOUND)
                        stage_rows = conn.execute(
                            "SELECT * FROM crop_stages WHERE crop_id = ? ORDER BY day_start ASC",
                            (row["id"],),
                        ).fetchall()
                        disease_rows = conn.execute(
                            """
                            SELECT d.* FROM diseases d
                            JOIN crop_diseases cd ON cd.disease_id = d.id
                            WHERE cd.crop_id = ?
                            ORDER BY d.name_vi ASC
                            """,
                            (row["id"],),
                        ).fetchall()
                        affected_by_disease = _load_affected_crops_by_disease(
                            conn, [d["id"] for d in disease_rows]
                        )
                        return self._send_json(
                            _serialize_crop_row(
                                row,
                                stages=[_serialize_stage_row(s) for s in stage_rows],
                                related_diseases=[
                                    _serialize_disease_row(d, affected_by_disease.get(d["id"], []))
                                    for d in disease_rows
                                ],
                            )
                        )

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
                        filtered_rows = [
                            r
                            for r in rows
                            if (not agent or agent == "Tất cả" or r["agent_type"] == agent)
                            and (not q or q in r["search_norm"])
                        ]
                        affected_by_disease = (
                            _load_affected_crops_by_disease(conn) if filtered_rows else {}
                        )
                        items = [
                            _serialize_disease_row(r, affected_by_disease.get(r["id"], []))
                            for r in filtered_rows
                        ]
                    return self._send_json({"count": len(items), "items": items})

                if path.startswith("/api/v1/diseases/"):
                    dis_id = path.split("/")[-1]
                    with db.connect() as conn:
                        row = conn.execute(
                            "SELECT * FROM diseases WHERE id = ? OR slug = ?", (dis_id, dis_id)
                        ).fetchone()
                        if not row:
                            return self._send_json({"error": "Không tìm thấy bệnh hại"}, HTTPStatus.NOT_FOUND)
                        links = conn.execute(
                            "SELECT crop_id FROM crop_diseases WHERE disease_id = ?",
                            (row["id"],),
                        ).fetchall()
                        return self._send_json(
                            _serialize_disease_row(row, [r["crop_id"] for r in links])
                        )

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
                        rows = conn.execute("SELECT * FROM cultivation_tips").fetchall()
                        items = [_serialize_tip_row(t) for t in rows]
                        if crop_id:
                            items = [
                                item
                                for item in items
                                if (
                                    crop_id in item["applicableCropIds"]
                                    if item["applicableCropIds"]
                                    else (item["cropId"] is None or item["cropId"] == crop_id)
                                )
                            ]
                    return self._send_json({"count": len(items), "items": items})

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

                if path == "/api/v1/auth/me":
                    uid = self._resolve_user_id(require_auth=True)
                    return self._send_json(get_authenticated_user(db, uid))

                if path == "/api/v1/me/profile":
                    uid = self._resolve_user_id()
                    with db.connect() as conn:
                        u = conn.execute(
                            """
                            SELECT id, email, username, phone, display_name, location_name, latitude, longitude,
                                   role, is_verified_expert, auth_provider, email_verified,
                                   avatar_url, password_hash
                            FROM users_profiles WHERE id = ?
                            """,
                            (uid,),
                        ).fetchone()
                        if not u:
                            return self._send_json({"error": "User not found"}, HTTPStatus.NOT_FOUND)
                        return self._send_json(
                            {
                                "id": u["id"],
                                "email": u["email"] or "",
                                "username": u["username"] or "",
                                "phone": u["phone"] or "",
                                "displayName": u["display_name"],
                                "locationName": u["location_name"],
                                "latitude": u["latitude"],
                                "longitude": u["longitude"],
                                "role": u["role"],
                                "isVerifiedExpert": bool(u["is_verified_expert"]),
                                "authProvider": u["auth_provider"] or "local",
                                "emailVerified": bool(u["email_verified"]),
                                "avatarUrl": u["avatar_url"] or "",
                                "hasPassword": bool(u["password_hash"]),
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
                        crop_ids = list(dict.fromkeys(r["crop_id"] for r in rows))
                        stages_by_crop: dict[str, list[dict[str, Any]]] = {}
                        if crop_ids:
                            placeholders = ",".join("?" for _ in crop_ids)
                            stage_rows = conn.execute(
                                f"SELECT crop_id, stage_code, day_start, day_end FROM crop_stages WHERE crop_id IN ({placeholders}) ORDER BY day_start ASC",
                                crop_ids,
                            ).fetchall()
                            for s in stage_rows:
                                stages_by_crop.setdefault(s["crop_id"], []).append(
                                    {
                                        "stageCode": s["stage_code"],
                                        "dayStart": s["day_start"],
                                        "dayEnd": s["day_end"],
                                    }
                                )
                        items = []
                        for r in rows:
                            st_list = stages_by_crop.get(r["crop_id"], [])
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
                        filtered_rows = [
                            r
                            for r in rows
                            if (not crop_id or r["crop_id"] == crop_id)
                            and (not expert_only or r["has_expert_reply"])
                        ]
                        post_ids = [r["id"] for r in filtered_rows]
                        comments_by_post: dict[str, list[dict[str, Any]]] = {}
                        if post_ids:
                            placeholders = ",".join("?" for _ in post_ids)
                            comment_rows = conn.execute(
                                f"""
                                SELECT cc.*, u.display_name, u.is_verified_expert
                                FROM community_comments cc
                                JOIN users_profiles u ON u.id = cc.user_id
                                WHERE cc.post_id IN ({placeholders})
                                ORDER BY cc.created_at ASC
                                """,
                                post_ids,
                            ).fetchall()
                            for cm in comment_rows:
                                img_b64 = cm["image_base64"] or ""
                                cm_payload: dict[str, Any] = {
                                    "id": cm["id"],
                                    "author": cm["display_name"],
                                    "content": cm["content"],
                                    "isExpertAnswer": bool(
                                        cm["is_expert_answer"] or cm["is_verified_expert"]
                                    ),
                                    "createdAt": cm["created_at"],
                                }
                                if img_b64:
                                    cm_payload["imageBase64"] = img_b64
                                comments_by_post.setdefault(cm["post_id"], []).append(cm_payload)
                        items = []
                        for r in filtered_rows:
                            comments = comments_by_post.get(r["id"], [])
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
                                    "comments": comments,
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
                        allow_network=allow_ai_network,
                    )
                    return self._send_json(result)

                if path == "/api/v1/auth/otp/request":
                    purpose = str(body.get("purpose") or "").strip()
                    email = str(body.get("email") or "").strip()
                    if purpose == "change_password" and (
                        not email or (self.headers.get("Authorization") or "").strip()
                    ):
                        auth_uid = self._resolve_user_id(require_auth=not email)
                        if auth_uid != DEFAULT_USER_ID:
                            me = get_authenticated_user(db, auth_uid)
                            if not email:
                                email = str(me.get("email") or "")
                            elif email.strip().lower() != str(me.get("email") or "").lower():
                                raise _UnauthorizedError(
                                    "Email không khớp với tài khoản đang đăng nhập"
                                )
                    res = request_email_otp(db, email, purpose)
                    return self._send_json(res)

                if path == "/api/v1/auth/otp/verify":
                    email = str(body.get("email") or "").strip()
                    purpose = str(body.get("purpose") or "").strip()
                    otp_code = str(body.get("otpCode") or body.get("code") or "").strip()
                    res = verify_email_otp(db, email, purpose, otp_code, consume=False)
                    return self._send_json(res)

                if path == "/api/v1/auth/register":
                    res = register_with_password(
                        db,
                        email=str(body.get("email") or ""),
                        password=str(body.get("password") or ""),
                        display_name=str(body.get("displayName") or "Người làm vườn"),
                        location_name=str(body.get("locationName") or "Đà Lạt, Lâm Đồng"),
                        otp_code=str(body.get("otpCode") or body.get("code") or ""),
                        require_otp=bool(body.get("requireOtp")),
                    )
                    return self._send_json(res, HTTPStatus.CREATED)

                if path == "/api/v1/auth/register-username":
                    res = register_with_username(
                        db,
                        username=str(body.get("username") or ""),
                        password=str(body.get("password") or ""),
                        display_name=str(body.get("displayName") or ""),
                        location_name=str(body.get("locationName") or "Đà Lạt, Lâm Đồng"),
                    )
                    return self._send_json(res, HTTPStatus.CREATED)

                if path == "/api/v1/auth/login":
                    identifier = str(
                        body.get("username")
                        or body.get("identifier")
                        or body.get("email")
                        or ""
                    )
                    res = login_with_password(
                        db,
                        identifier=identifier,
                        password=str(body.get("password") or ""),
                        otp_code=str(body.get("otpCode") or body.get("code") or ""),
                    )
                    return self._send_json(res)

                if path == "/api/v1/auth/facebook":
                    res = login_or_register_facebook(
                        db,
                        facebook_id=str(
                            body.get("facebookId") or body.get("facebook_id") or ""
                        ),
                        display_name=str(body.get("displayName") or ""),
                        email=str(body.get("email") or ""),
                        avatar_url=str(body.get("avatarUrl") or ""),
                    )
                    return self._send_json(res)

                if path == "/api/v1/auth/google":
                    id_token = str(body.get("idToken") or body.get("id_token") or "").strip()
                    claims = verify_google_id_token(
                        id_token,
                        token_verifier=google_token_verifier,
                    )
                    res = login_or_register_google(
                        db,
                        claims,
                        otp_code=str(body.get("otpCode") or body.get("code") or ""),
                        require_otp=bool(body.get("requireOtp")),
                    )
                    return self._send_json(res)

                if path == "/api/v1/auth/phone":
                    res = login_or_register_phone(
                        db,
                        phone=str(body.get("phone") or ""),
                        email=str(body.get("email") or ""),
                        otp_code=str(body.get("otpCode") or body.get("code") or ""),
                        display_name=str(body.get("displayName") or ""),
                    )
                    return self._send_json(res)

                if path == "/api/v1/auth/change-password":
                    uid = self._resolve_user_id(require_auth=True)
                    res = change_password(
                        db,
                        uid,
                        str(body.get("currentPassword") or ""),
                        str(body.get("newPassword") or ""),
                        str(body.get("otpCode") or body.get("code") or ""),
                    )
                    return self._send_json({"status": "password_changed", **res})

                if path == "/api/v1/auth/reset-password":
                    res = reset_password_with_otp(
                        db,
                        str(body.get("email") or ""),
                        str(body.get("otpCode") or body.get("code") or ""),
                        str(body.get("newPassword") or ""),
                    )
                    return self._send_json({"status": "password_reset", **res})

                if path == "/api/v1/auth/logout":
                    uid = self._resolve_user_id(require_auth=True)
                    return self._send_json(logout_user(db, uid))

                uid = self._resolve_user_id()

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
                    raw_img = body.get("imageBase64")
                    image_base64 = raw_img.strip() if isinstance(raw_img, str) else ""
                    if len(image_base64) > 2_000_000:
                        return self._send_json(
                            {"error": "Ảnh bình luận vượt quá giới hạn 2MB"},
                            HTTPStatus.REQUEST_ENTITY_TOO_LARGE,
                        )
                    if not content and not image_base64:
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
                                id, post_id, user_id, content, image_base64, is_expert_answer, is_accepted, created_at
                            ) VALUES (?, ?, ?, ?, ?, ?, 0, ?)
                            """,
                            (cid, post_id, uid, content, image_base64, is_expert, now),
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
                    resp_payload: dict[str, Any] = {
                        "id": cid,
                        "postId": post_id,
                        "content": content,
                        "createdAt": now,
                    }
                    if image_base64:
                        resp_payload["imageBase64"] = image_base64
                    return self._send_json(resp_payload, HTTPStatus.CREATED)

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
                                longitude = COALESCE(?, longitude),
                                updated_at = ?
                            WHERE id = ?
                            """,
                            (
                                body.get("displayName"),
                                body.get("locationName"),
                                body.get("latitude"),
                                body.get("longitude"),
                                utc_now_iso(),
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
    allow_ai_network: bool = True,
    google_token_verifier: Callable[[str], dict[str, Any]] | None = None,
) -> ThreadingHTTPServer:
    database = db or Database()
    handler = make_handler(
        database,
        allow_ai_network=allow_ai_network,
        google_token_verifier=google_token_verifier,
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
