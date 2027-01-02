"""
Lớp quản lý Database cục bộ (SQLite) phản chiếu đầy đủ 12 bảng chuẩn hóa
của `supabase/migrations/001_initial_schema.sql`.
Tự động nạp bộ dữ liệu mở (25 cây, 100 giai đoạn, 40 bệnh, 24 mẹo, cộng đồng mẫu).
"""

from __future__ import annotations

import contextlib
import hashlib
import hmac
import json
import secrets
import sqlite3
import unicodedata
import uuid
from collections.abc import Iterator
from datetime import date, datetime, timezone
from pathlib import Path
from typing import Any

ROOT_DIR = Path(__file__).resolve().parent.parent
ASSETS_DIR = ROOT_DIR / "assets" / "presets"
DEFAULT_DB_PATH = Path(__file__).resolve().parent / "data" / "agro_library.db"

DEFAULT_USER_ID = "00000000-0000-0000-0000-000000000001"
_PBKDF2_ITERATIONS = 200_000


def utc_now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def strip_vn_accents(text: str) -> str:
    """Chuẩn hóa tiếng Việt không dấu phục vụ tìm kiếm toàn văn."""
    if not text:
        return ""
    s = text.replace("đ", "d").replace("Đ", "D")
    nfkd = unicodedata.normalize("NFKD", s)
    return "".join(ch for ch in nfkd if not unicodedata.combining(ch)).lower().strip()


def hash_password(raw: str) -> str:
    salt = secrets.token_bytes(16)
    digest = hashlib.pbkdf2_hmac(
        "sha256", raw.encode("utf-8"), salt, _PBKDF2_ITERATIONS
    )
    return f"pbkdf2_sha256${_PBKDF2_ITERATIONS}${salt.hex()}${digest.hex()}"


def verify_password(raw: str, stored: str | None) -> bool:
    if not stored:
        return False
    if stored.startswith("pbkdf2_sha256$"):
        parts = stored.split("$")
        if len(parts) != 4:
            return False
        try:
            iterations = int(parts[1])
            salt = bytes.fromhex(parts[2])
            expected = bytes.fromhex(parts[3])
        except ValueError:
            return False
        actual = hashlib.pbkdf2_hmac("sha256", raw.encode("utf-8"), salt, iterations)
        return hmac.compare_digest(actual, expected)
    # Tương thích ngược với DB SQLite cũ nếu đã seed trước đó
    legacy = hashlib.sha256(f"agro_salt_v1::{raw}".encode("utf-8")).hexdigest()
    return hmac.compare_digest(legacy, stored)


class Database:
    def __init__(self, db_path: Path | str = DEFAULT_DB_PATH) -> None:
        self.db_path = Path(db_path)
        self.db_path.parent.mkdir(parents=True, exist_ok=True)
        self._init_schema()
        self._seed_if_empty()

    @contextlib.contextmanager
    def connect(self) -> Iterator[sqlite3.Connection]:
        conn = sqlite3.connect(str(self.db_path), timeout=5.0, check_same_thread=False)
        conn.row_factory = sqlite3.Row
        conn.execute("PRAGMA foreign_keys = ON;")
        conn.execute("PRAGMA busy_timeout = 5000;")
        try:
            yield conn
            conn.commit()
        except Exception:
            conn.rollback()
            raise
        finally:
            conn.close()

    def _init_schema(self) -> None:
        with self.connect() as conn:
            conn.execute("PRAGMA journal_mode = WAL;")
            conn.executescript(
                """
                CREATE TABLE IF NOT EXISTS crops (
                    id TEXT PRIMARY KEY,
                    slug TEXT NOT NULL UNIQUE,
                    name_vi TEXT NOT NULL,
                    name_en TEXT NOT NULL,
                    scientific_name TEXT NOT NULL,
                    category TEXT NOT NULL,
                    emoji TEXT NOT NULL,
                    cycle_days_min INTEGER NOT NULL,
                    cycle_days_max INTEGER NOT NULL,
                    ph_min REAL NOT NULL,
                    ph_max REAL NOT NULL,
                    ec_min REAL NOT NULL,
                    ec_max REAL NOT NULL,
                    sensitivity_factor REAL NOT NULL DEFAULT 1.0,
                    expert_ph_high_pen REAL NOT NULL DEFAULT 0.0,
                    sunlight TEXT NOT NULL,
                    watering TEXT NOT NULL,
                    short_summary TEXT NOT NULL,
                    accent_hex TEXT NOT NULL,
                    tint_hex TEXT NOT NULL,
                    source_ref TEXT NOT NULL,
                    search_norm TEXT NOT NULL,
                    updated_at TEXT NOT NULL
                );

                CREATE TABLE IF NOT EXISTS crop_stages (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    crop_id TEXT NOT NULL REFERENCES crops(id) ON DELETE CASCADE,
                    stage_code TEXT NOT NULL,
                    title_vi TEXT NOT NULL,
                    day_start INTEGER NOT NULL,
                    day_end INTEGER NOT NULL,
                    duration TEXT NOT NULL,
                    ideal_ph REAL NOT NULL,
                    ideal_ec REAL NOT NULL,
                    npk_ratio TEXT NOT NULL DEFAULT '16-16-8',
                    n_gram_plant REAL NOT NULL DEFAULT 1.0,
                    p_gram_plant REAL NOT NULL DEFAULT 0.8,
                    k_gram_plant REAL NOT NULL DEFAULT 1.0,
                    organic_gram_plant REAL NOT NULL DEFAULT 25.0,
                    recommended_ferts_json TEXT NOT NULL DEFAULT '[]',
                    tips_json TEXT NOT NULL,
                    UNIQUE(crop_id, stage_code)
                );

                CREATE TABLE IF NOT EXISTS diseases (
                    id TEXT PRIMARY KEY,
                    slug TEXT NOT NULL UNIQUE,
                    eppo_code TEXT,
                    name_vi TEXT NOT NULL,
                    scientific_name TEXT NOT NULL,
                    agent_type TEXT NOT NULL,
                    severity TEXT NOT NULL,
                    affected_parts_json TEXT NOT NULL,
                    symptom_tags_json TEXT NOT NULL,
                    short_symptom TEXT NOT NULL,
                    symptoms_json TEXT NOT NULL,
                    bio_treatments_json TEXT NOT NULL,
                    chem_treatments_json TEXT NOT NULL,
                    preventions_json TEXT NOT NULL,
                    visual_pattern TEXT NOT NULL DEFAULT 'spots_halo',
                    image_url TEXT NOT NULL DEFAULT '',
                    accent_hex TEXT NOT NULL,
                    tint_hex TEXT NOT NULL,
                    source_ref TEXT NOT NULL,
                    search_norm TEXT NOT NULL,
                    updated_at TEXT NOT NULL
                );

                CREATE TABLE IF NOT EXISTS market_fertilizers (
                    id TEXT PRIMARY KEY,
                    name TEXT NOT NULL,
                    brand TEXT NOT NULL,
                    npk_label TEXT NOT NULL,
                    n_pct REAL NOT NULL,
                    p_pct REAL NOT NULL,
                    k_pct REAL NOT NULL,
                    fertilizer_type TEXT NOT NULL,
                    suitable_stages_json TEXT NOT NULL,
                    usage_guide TEXT NOT NULL,
                    price_range_vnd TEXT NOT NULL,
                    pack_unit TEXT NOT NULL,
                    highlights TEXT NOT NULL,
                    search_norm TEXT NOT NULL
                );

                CREATE TABLE IF NOT EXISTS crop_diseases (
                    crop_id TEXT NOT NULL REFERENCES crops(id) ON DELETE CASCADE,
                    disease_id TEXT NOT NULL REFERENCES diseases(id) ON DELETE CASCADE,
                    risk_level TEXT NOT NULL DEFAULT 'Cao',
                    PRIMARY KEY (crop_id, disease_id)
                );

                CREATE TABLE IF NOT EXISTS cultivation_tips (
                    id TEXT PRIMARY KEY,
                    crop_id TEXT REFERENCES crops(id) ON DELETE SET NULL,
                    topic TEXT NOT NULL,
                    title TEXT NOT NULL,
                    subtitle TEXT NOT NULL,
                    details_json TEXT NOT NULL,
                    icon_key TEXT NOT NULL,
                    color_hex TEXT NOT NULL,
                    tint_hex TEXT NOT NULL,
                    image_asset TEXT NOT NULL DEFAULT '',
                    applicable_crop_ids_json TEXT NOT NULL DEFAULT '[]',
                    applicable_families_json TEXT NOT NULL DEFAULT '[]',
                    updated_at TEXT NOT NULL
                );

                CREATE TABLE IF NOT EXISTS users_profiles (
                    id TEXT PRIMARY KEY,
                    email TEXT UNIQUE,
                    username TEXT,
                    phone TEXT,
                    facebook_id TEXT,
                    password_hash TEXT,
                    token TEXT UNIQUE,
                    display_name TEXT NOT NULL,
                    location_name TEXT NOT NULL DEFAULT 'Đà Lạt, Lâm Đồng',
                    latitude REAL NOT NULL DEFAULT 11.940419,
                    longitude REAL NOT NULL DEFAULT 108.458313,
                    role TEXT NOT NULL DEFAULT 'farmer',
                    is_verified_expert INTEGER NOT NULL DEFAULT 0,
                    google_sub TEXT,
                    auth_provider TEXT NOT NULL DEFAULT 'local',
                    email_verified INTEGER NOT NULL DEFAULT 0,
                    avatar_url TEXT NOT NULL DEFAULT '',
                    updated_at TEXT NOT NULL DEFAULT '',
                    created_at TEXT NOT NULL
                );

                CREATE TABLE IF NOT EXISTS auth_otps (
                    id TEXT PRIMARY KEY,
                    email TEXT NOT NULL,
                    purpose TEXT NOT NULL,
                    code_hash TEXT NOT NULL,
                    expires_at TEXT NOT NULL,
                    attempts INTEGER NOT NULL DEFAULT 0,
                    max_attempts INTEGER NOT NULL DEFAULT 5,
                    used_at TEXT,
                    created_at TEXT NOT NULL
                );

                CREATE INDEX IF NOT EXISTS idx_auth_otps_email_purpose_created
                    ON auth_otps(email, purpose, created_at DESC);

                CREATE TABLE IF NOT EXISTS user_crops (
                    id TEXT PRIMARY KEY,
                    user_id TEXT NOT NULL REFERENCES users_profiles(id) ON DELETE CASCADE,
                    crop_id TEXT NOT NULL REFERENCES crops(id) ON DELETE CASCADE,
                    plant_count INTEGER NOT NULL DEFAULT 20,
                    planted_date TEXT NOT NULL,
                    current_stage TEXT NOT NULL DEFAULT 'vegetative',
                    reminder_enabled INTEGER NOT NULL DEFAULT 0,
                    notes TEXT NOT NULL DEFAULT '',
                    created_at TEXT NOT NULL,
                    updated_at TEXT NOT NULL
                );

                CREATE TABLE IF NOT EXISTS diagnosis_records (
                    id TEXT PRIMARY KEY,
                    user_id TEXT NOT NULL REFERENCES users_profiles(id) ON DELETE CASCADE,
                    crop_id TEXT REFERENCES crops(id) ON DELETE SET NULL,
                    method TEXT NOT NULL,
                    image_url TEXT,
                    affected_part TEXT,
                    selected_symptoms_json TEXT NOT NULL,
                    predicted_disease_id TEXT REFERENCES diseases(id) ON DELETE SET NULL,
                    confidence REAL NOT NULL DEFAULT 0.0,
                    alternatives_json TEXT NOT NULL,
                    created_at TEXT NOT NULL
                );

                CREATE TABLE IF NOT EXISTS nutrition_recipes (
                    id TEXT PRIMARY KEY,
                    user_id TEXT NOT NULL REFERENCES users_profiles(id) ON DELETE CASCADE,
                    title TEXT NOT NULL,
                    time_block INTEGER NOT NULL DEFAULT 1,
                    weather_code TEXT NOT NULL DEFAULT 'mild',
                    weighting_mode TEXT NOT NULL DEFAULT 'plant_count',
                    total_plants INTEGER NOT NULL DEFAULT 0,
                    items_json TEXT NOT NULL,
                    result_json TEXT NOT NULL,
                    created_at TEXT NOT NULL
                );

                CREATE TABLE IF NOT EXISTS user_bookmarks (
                    id TEXT PRIMARY KEY,
                    user_id TEXT NOT NULL REFERENCES users_profiles(id) ON DELETE CASCADE,
                    target_type TEXT NOT NULL,
                    target_id TEXT NOT NULL,
                    created_at TEXT NOT NULL,
                    UNIQUE(user_id, target_type, target_id)
                );

                CREATE TABLE IF NOT EXISTS community_posts (
                    id TEXT PRIMARY KEY,
                    user_id TEXT NOT NULL REFERENCES users_profiles(id) ON DELETE CASCADE,
                    crop_id TEXT REFERENCES crops(id) ON DELETE SET NULL,
                    location_name TEXT NOT NULL DEFAULT 'Việt Nam',
                    content TEXT NOT NULL,
                    image_urls_json TEXT NOT NULL DEFAULT '[]',
                    likes_count INTEGER NOT NULL DEFAULT 0,
                    comments_count INTEGER NOT NULL DEFAULT 0,
                    has_expert_reply INTEGER NOT NULL DEFAULT 0,
                    created_at TEXT NOT NULL
                );

                CREATE TABLE IF NOT EXISTS community_comments (
                    id TEXT PRIMARY KEY,
                    post_id TEXT NOT NULL REFERENCES community_posts(id) ON DELETE CASCADE,
                    user_id TEXT NOT NULL REFERENCES users_profiles(id) ON DELETE CASCADE,
                    content TEXT NOT NULL,
                    image_base64 TEXT NOT NULL DEFAULT '',
                    is_expert_answer INTEGER NOT NULL DEFAULT 0,
                    is_accepted INTEGER NOT NULL DEFAULT 0,
                    created_at TEXT NOT NULL
                );

                CREATE TABLE IF NOT EXISTS community_likes (
                    post_id TEXT NOT NULL REFERENCES community_posts(id) ON DELETE CASCADE,
                    user_id TEXT NOT NULL REFERENCES users_profiles(id) ON DELETE CASCADE,
                    created_at TEXT NOT NULL,
                    PRIMARY KEY (post_id, user_id)
                );
                """
            )
            tip_cols = {
                row["name"]
                for row in conn.execute("PRAGMA table_info(cultivation_tips)").fetchall()
            }
            if "image_asset" not in tip_cols:
                conn.execute(
                    "ALTER TABLE cultivation_tips ADD COLUMN image_asset TEXT NOT NULL DEFAULT ''"
                )
            if "applicable_crop_ids_json" not in tip_cols:
                conn.execute(
                    "ALTER TABLE cultivation_tips ADD COLUMN applicable_crop_ids_json TEXT NOT NULL DEFAULT '[]'"
                )
            if "applicable_families_json" not in tip_cols:
                conn.execute(
                    "ALTER TABLE cultivation_tips ADD COLUMN applicable_families_json TEXT NOT NULL DEFAULT '[]'"
                )
            comment_cols = {
                row["name"]
                for row in conn.execute("PRAGMA table_info(community_comments)").fetchall()
            }
            if "image_base64" not in comment_cols:
                conn.execute(
                    "ALTER TABLE community_comments ADD COLUMN image_base64 TEXT NOT NULL DEFAULT ''"
                )
            user_cols = {
                row["name"]
                for row in conn.execute("PRAGMA table_info(users_profiles)").fetchall()
            }
            if "google_sub" not in user_cols:
                conn.execute("ALTER TABLE users_profiles ADD COLUMN google_sub TEXT")
            if "auth_provider" not in user_cols:
                conn.execute(
                    "ALTER TABLE users_profiles ADD COLUMN auth_provider TEXT NOT NULL DEFAULT 'local'"
                )
            if "email_verified" not in user_cols:
                conn.execute(
                    "ALTER TABLE users_profiles ADD COLUMN email_verified INTEGER NOT NULL DEFAULT 0"
                )
            if "avatar_url" not in user_cols:
                conn.execute(
                    "ALTER TABLE users_profiles ADD COLUMN avatar_url TEXT NOT NULL DEFAULT ''"
                )
            if "updated_at" not in user_cols:
                conn.execute(
                    "ALTER TABLE users_profiles ADD COLUMN updated_at TEXT NOT NULL DEFAULT ''"
                )
            if "username" not in user_cols:
                conn.execute("ALTER TABLE users_profiles ADD COLUMN username TEXT")
            if "phone" not in user_cols:
                conn.execute("ALTER TABLE users_profiles ADD COLUMN phone TEXT")
            if "facebook_id" not in user_cols:
                conn.execute("ALTER TABLE users_profiles ADD COLUMN facebook_id TEXT")
            conn.execute(
                """
                CREATE UNIQUE INDEX IF NOT EXISTS idx_users_profiles_google_sub
                ON users_profiles(google_sub)
                WHERE google_sub IS NOT NULL
                """
            )
            conn.execute(
                """
                CREATE UNIQUE INDEX IF NOT EXISTS idx_users_profiles_username
                ON users_profiles(username)
                WHERE username IS NOT NULL AND username != ''
                """
            )
            conn.execute(
                """
                CREATE UNIQUE INDEX IF NOT EXISTS idx_users_profiles_phone
                ON users_profiles(phone)
                WHERE phone IS NOT NULL AND phone != ''
                """
            )
            conn.execute(
                """
                CREATE UNIQUE INDEX IF NOT EXISTS idx_users_profiles_facebook_id
                ON users_profiles(facebook_id)
                WHERE facebook_id IS NOT NULL AND facebook_id != ''
                """
            )
            conn.execute(
                """
                UPDATE cultivation_tips
                SET image_asset = substr(image_asset, 1, length(image_asset) - 4) || '.webp'
                WHERE image_asset LIKE 'assets/images/tips/%.png'
                """
            )

    def _seed_if_empty(self) -> None:
        with self.connect() as conn:
            count = conn.execute("SELECT COUNT(*) FROM crops").fetchone()[0]
            if count > 0:
                return

            now = utc_now_iso()
            crops_data = json.loads(
                (ASSETS_DIR / "crops_library.json").read_text(encoding="utf-8")
            )["items"]
            diseases_data = json.loads(
                (ASSETS_DIR / "diseases_library.json").read_text(encoding="utf-8")
            )["items"]
            tips_data = json.loads(
                (ASSETS_DIR / "tips_library.json").read_text(encoding="utf-8")
            )["items"]

            valid_crop_ids: set[str] = set()
            for c in crops_data:
                valid_crop_ids.add(c["id"])
                search_norm = strip_vn_accents(
                    f"{c['nameVi']} {c['nameEn']} {c['scientificName']} {c['category']}"
                )
                conn.execute(
                    """
                    INSERT INTO crops (
                        id, slug, name_vi, name_en, scientific_name, category, emoji,
                        cycle_days_min, cycle_days_max, ph_min, ph_max, ec_min, ec_max,
                        sensitivity_factor, expert_ph_high_pen, sunlight, watering,
                        short_summary, accent_hex, tint_hex, source_ref, search_norm, updated_at
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        c["id"], c["slug"], c["nameVi"], c["nameEn"], c["scientificName"],
                        c["category"], c["emoji"], c["cycleDaysMin"], c["cycleDaysMax"],
                        c["phMin"], c["phMax"], c["ecMin"], c["ecMax"],
                        c["sensitivityFactor"], c["expertPhHighPenalty"],
                        c["sunlight"], c["watering"], c["shortSummary"],
                        c["accentHex"], c["tintHex"], c["sourceRef"], search_norm, now,
                    ),
                )
                for st in c["stages"]:
                    conn.execute(
                        """
                        INSERT INTO crop_stages (
                            crop_id, stage_code, title_vi, day_start, day_end,
                            duration, ideal_ph, ideal_ec, npk_ratio, n_gram_plant,
                            p_gram_plant, k_gram_plant, organic_gram_plant,
                            recommended_ferts_json, tips_json
                        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                        """,
                        (
                            c["id"], st["stageCode"], st["title"], st["dayStart"],
                            st["dayEnd"], st["duration"], st["idealPh"], st["idealEc"],
                            st.get("npkRatio", "16-16-8"),
                            st.get("nGramPerPlant", 1.0),
                            st.get("pGramPerPlant", 0.8),
                            st.get("kGramPerPlant", 1.0),
                            st.get("organicGramPerPlant", 25.0),
                            json.dumps(st.get("recommendedFertilizerIds", []), ensure_ascii=False),
                            json.dumps(st["tips"], ensure_ascii=False),
                        ),
                    )

            for d in diseases_data:
                search_norm = strip_vn_accents(
                    f"{d['nameVi']} {d['scientificName']} {d['agentType']} "
                    f"{d['shortSymptom']} {' '.join(d['symptomTags'])}"
                )
                conn.execute(
                    """
                    INSERT INTO diseases (
                        id, slug, eppo_code, name_vi, scientific_name, agent_type,
                        severity, affected_parts_json, symptom_tags_json, short_symptom,
                        symptoms_json, bio_treatments_json, chem_treatments_json,
                        preventions_json, visual_pattern, image_url, accent_hex, tint_hex,
                        source_ref, search_norm, updated_at
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        d["id"], d["slug"], d.get("eppoCode"), d["nameVi"],
                        d["scientificName"], d["agentType"], d["severity"],
                        json.dumps(d["affectedParts"], ensure_ascii=False),
                        json.dumps(d["symptomTags"], ensure_ascii=False),
                        d["shortSymptom"],
                        json.dumps(d["symptoms"], ensure_ascii=False),
                        json.dumps(d["bioTreatments"], ensure_ascii=False),
                        json.dumps(d["chemTreatments"], ensure_ascii=False),
                        json.dumps(d["preventions"], ensure_ascii=False),
                        d.get("visualPattern", "spots_halo"),
                        d.get("imageUrl", ""),
                        d["accentHex"], d["tintHex"], d["sourceRef"], search_norm, now,
                    ),
                )
                for cid in d["affectedCrops"]:
                    if cid in valid_crop_ids:
                        conn.execute(
                            "INSERT OR IGNORE INTO crop_diseases (crop_id, disease_id, risk_level) VALUES (?, ?, ?)",
                            (cid, d["id"], d["severity"]),
                        )

            for t in tips_data:
                cid = t.get("cropId")
                if cid and cid not in valid_crop_ids:
                    cid = None
                conn.execute(
                    """
                    INSERT INTO cultivation_tips (
                        id, crop_id, topic, title, subtitle, details_json,
                        icon_key, color_hex, tint_hex,
                        image_asset, applicable_crop_ids_json, applicable_families_json,
                        updated_at
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        t["id"], cid, t["topic"], t["title"], t["subtitle"],
                        json.dumps(t["details"], ensure_ascii=False),
                        t["iconKey"], t["colorHex"], t["tintHex"],
                        t.get("imageAsset", "") or "",
                        json.dumps(t.get("applicableCropIds", []), ensure_ascii=False),
                        json.dumps(t.get("applicableFamilies", []), ensure_ascii=False),
                        now,
                    ),
                )

            ferts_file = ASSETS_DIR / "fertilizers_library.json"
            if ferts_file.exists():
                ferts_data = json.loads(ferts_file.read_text(encoding="utf-8"))["items"]
                for f in ferts_data:
                    fnorm = strip_vn_accents(
                        f"{f['name']} {f['brand']} {f['npkLabel']} {f['fertilizerType']}"
                    )
                    conn.execute(
                        """
                        INSERT INTO market_fertilizers (
                            id, name, brand, npk_label, n_pct, p_pct, k_pct,
                            fertilizer_type, suitable_stages_json, usage_guide,
                            price_range_vnd, pack_unit, highlights, search_norm
                        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                        """,
                        (
                            f["id"], f["name"], f["brand"], f["npkLabel"],
                            f["nPct"], f["pPct"], f["kPct"], f["fertilizerType"],
                            json.dumps(f["suitableStages"], ensure_ascii=False),
                            f["usageGuide"], f["priceRangeVnd"], f["packUnit"],
                            f["highlights"], fnorm,
                        ),
                    )

            # Seed default guest user + 2 verified agronomists + sample community
            expert_1 = "00000000-0000-0000-0000-000000000002"
            expert_2 = "00000000-0000-0000-0000-000000000003"
            farmer_1 = "00000000-0000-0000-0000-000000000004"
            farmer_2 = "00000000-0000-0000-0000-000000000005"

            users = [
                (DEFAULT_USER_ID, "guest@agrolib.local", hash_password(secrets.token_hex(16)), secrets.token_hex(24), "Người làm vườn", "Đà Lạt, Lâm Đồng", 11.9404, 108.4583, "farmer", 0),
                (expert_1, "maihoang@agrolib.local", hash_password(secrets.token_hex(16)), secrets.token_hex(24), "KS. Mai Hoàng", "Viện BVTV", 21.0285, 105.8542, "agronomist", 1),
                (expert_2, "letrong@agrolib.local", hash_password(secrets.token_hex(16)), secrets.token_hex(24), "ThS. Lê Trọng", "Khuyến nông Đà Lạt", 11.9404, 108.4583, "agronomist", 1),
                (farmer_1, "nam@agrolib.local", hash_password(secrets.token_hex(16)), secrets.token_hex(24), "Nguyễn Văn Nam", "Đà Lạt", 11.9404, 108.4583, "farmer", 0),
                (farmer_2, "thuha@agrolib.local", hash_password(secrets.token_hex(16)), secrets.token_hex(24), "Trần Thu Hà", "Mộc Châu", 20.8442, 104.6406, "farmer", 0),
            ]
            for u in users:
                conn.execute(
                    """
                    INSERT INTO users_profiles (
                        id, email, password_hash, token, display_name,
                        location_name, latitude, longitude, role, is_verified_expert, created_at
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (*u, now),
                )

            today_str = date.today().isoformat()
            for cid, cnt in [("tomato", 30), ("lettuce", 50), ("strawberry", 25), ("mustard", 40)]:
                conn.execute(
                    """
                    INSERT INTO user_crops (
                        id, user_id, crop_id, plant_count, planted_date,
                        current_stage, reminder_enabled, notes, created_at, updated_at
                    ) VALUES (?, ?, ?, ?, ?, 'vegetative', 0, '', ?, ?)
                    """,
                    (str(uuid.uuid4()), DEFAULT_USER_ID, cid, cnt, today_str, now, now),
                )

            p1, p2, p3 = str(uuid.uuid4()), str(uuid.uuid4()), str(uuid.uuid4())
            conn.execute(
                """
                INSERT INTO community_posts (
                    id, user_id, crop_id, location_name, content,
                    likes_count, comments_count, has_expert_reply, created_at
                ) VALUES (?, ?, ?, ?, ?, 24, 1, 1, ?)
                """,
                (
                    p1, farmer_1, "tomato", "Đà Lạt",
                    "Lá cà chua nhà mình xuất hiện đốm nâu viền vàng ở tầng dưới, có phải đốm lá vi khuẩn không mọi người?",
                    now,
                ),
            )
            conn.execute(
                """
                INSERT INTO community_comments (
                    id, post_id, user_id, content, is_expert_answer, is_accepted, created_at
                ) VALUES (?, ?, ?, ?, 1, 1, ?)
                """,
                (
                    str(uuid.uuid4()), p1, expert_1,
                    "Đúng dấu hiệu đốm lá vi khuẩn (Xanthomonas) rồi bạn nhé. Cắt bỏ lá bệnh, tránh tưới lên lá buổi chiều và phun chế phẩm gốc Đồng sinh học sau 5–7 ngày sẽ ổn.",
                    now,
                ),
            )

            conn.execute(
                """
                INSERT INTO community_posts (
                    id, user_id, crop_id, location_name, content,
                    likes_count, comments_count, has_expert_reply, created_at
                ) VALUES (?, ?, ?, ?, ?, 31, 1, 1, ?)
                """,
                (
                    p2, farmer_2, "lettuce", "Mộc Châu",
                    "Trồng chung 50 cây xà lách và 50 cây cải ngọt thì nên pha mức pH với EC khoảng bao nhiêu để không bị cháy lá xà lách?",
                    now,
                ),
            )
            conn.execute(
                """
                INSERT INTO community_comments (
                    id, post_id, user_id, content, is_expert_answer, is_accepted, created_at
                ) VALUES (?, ?, ?, ?, 1, 1, ?)
                """,
                (
                    str(uuid.uuid4()), p2, expert_2,
                    "Bạn dùng công cụ Tính pH & EC chung trong app nhé: với 50 xà lách + 50 cải ngọt buổi sáng mát, mức pH 6.1 và EC 1.2 mS/cm sẽ an toàn tuyệt đối cho rễ xà lách.",
                    now,
                ),
            )

            conn.execute(
                """
                INSERT INTO community_posts (
                    id, user_id, crop_id, location_name, content,
                    likes_count, comments_count, has_expert_reply, created_at
                ) VALUES (?, ?, ?, ?, ?, 18, 1, 1, ?)
                """,
                (
                    p3, DEFAULT_USER_ID, "strawberry", "Lâm Đồng",
                    "Dâu tây lá non ngọn bị vàng nhưng gân lá vẫn xanh đậm là bị bệnh gì hay thiếu chất ạ?",
                    now,
                ),
            )
            conn.execute(
                """
                INSERT INTO community_comments (
                    id, post_id, user_id, content, is_expert_answer, is_accepted, created_at
                ) VALUES (?, ?, ?, ?, 1, 1, ?)
                """,
                (
                    str(uuid.uuid4()), p3, expert_2,
                    "Đây là dấu hiệu thiếu Sắt do pH quá cao (bó rễ). Bạn kiểm tra và hạ pH dung dịch về 5.8 rồi bổ sung thêm Sắt chelate nhé.",
                    now,
                ),
            )
