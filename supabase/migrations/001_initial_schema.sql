-- ============================================================================
-- 001_initial_schema.sql
-- Thiết kế Cơ sở dữ liệu 12 bảng chuẩn hóa (PostgreSQL / Supabase)
-- Hệ thống Thư viện Cây trồng, Chẩn đoán Sâu bệnh, Cộng đồng & Tính pH/EC chung
-- Nguồn dữ liệu: 100% Dữ liệu mở (FAO EcoCrop, EPPO, CABI PlantwisePlus, Open-Meteo)
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ----------------------------------------------------------------------------
-- 1. THƯ VIỆN GỐC: CÂY TRỒNG (crops)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.crops (
    id                  TEXT PRIMARY KEY,
    slug                TEXT NOT NULL UNIQUE,
    name_vi             TEXT NOT NULL,
    name_en             TEXT NOT NULL,
    scientific_name     TEXT NOT NULL,
    category            TEXT NOT NULL, -- 'Rau ăn lá' | 'Cây ăn quả' | 'Củ & Gia vị' | 'Lương thực & Khác'
    emoji               TEXT NOT NULL DEFAULT '🌱',
    cycle_days_min      INTEGER NOT NULL CHECK (cycle_days_min > 0),
    cycle_days_max      INTEGER NOT NULL CHECK (cycle_days_max >= cycle_days_min),
    ph_min              NUMERIC(3,2) NOT NULL CHECK (ph_min BETWEEN 3.5 AND 9.0),
    ph_max              NUMERIC(3,2) NOT NULL CHECK (ph_max >= ph_min),
    ec_min              NUMERIC(3,2) NOT NULL CHECK (ec_min >= 0.0),
    ec_max              NUMERIC(3,2) NOT NULL CHECK (ec_max >= ec_min),
    sensitivity_factor  NUMERIC(3,2) NOT NULL DEFAULT 1.0 CHECK (sensitivity_factor >= 0.5),
    expert_ph_high_pen  NUMERIC(3,2) NOT NULL DEFAULT 0.0,
    sunlight            TEXT NOT NULL,
    watering            TEXT NOT NULL,
    short_summary       TEXT NOT NULL,
    accent_hex          TEXT NOT NULL DEFAULT '#008744',
    tint_hex            TEXT NOT NULL DEFAULT '#EAF7EF',
    image_url           TEXT,
    source_ref          TEXT NOT NULL DEFAULT 'FAO EcoCrop & Khuyến nông VN',
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_crops_category ON public.crops (category);
CREATE INDEX IF NOT EXISTS idx_crops_name_vi ON public.crops (name_vi);

-- ----------------------------------------------------------------------------
-- 2. THƯ VIỆN GỐC: 4 GIAI ĐOẠN SINH TRƯỞNG CỦA TỪNG CÂY (crop_stages)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.crop_stages (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    crop_id     TEXT NOT NULL REFERENCES public.crops(id) ON DELETE CASCADE,
    stage_code  TEXT NOT NULL CHECK (stage_code IN ('seedling', 'vegetative', 'flowering', 'fruiting')),
    title_vi    TEXT NOT NULL,
    day_start   INTEGER NOT NULL CHECK (day_start >= 1),
    day_end     INTEGER NOT NULL CHECK (day_end >= day_start),
    ideal_ph    NUMERIC(3,2) NOT NULL,
    ideal_ec    NUMERIC(3,2) NOT NULL,
    npk_ratio   TEXT NOT NULL DEFAULT '16-16-8',
    n_gram_plant NUMERIC(6,2) NOT NULL DEFAULT 1.5,
    p_gram_plant NUMERIC(6,2) NOT NULL DEFAULT 1.0,
    k_gram_plant NUMERIC(6,2) NOT NULL DEFAULT 1.5,
    organic_gram_plant NUMERIC(6,1) NOT NULL DEFAULT 30.0,
    tips        JSONB NOT NULL DEFAULT '[]'::jsonb,
    UNIQUE (crop_id, stage_code)
);

CREATE INDEX IF NOT EXISTS idx_crop_stages_crop ON public.crop_stages (crop_id, day_start);

-- ----------------------------------------------------------------------------
-- 3. THƯ VIỆN GỐC: SÂU BỆNH & RỐI LOẠN DINH DƯỠNG (diseases)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.diseases (
    id              TEXT PRIMARY KEY,
    slug            TEXT NOT NULL UNIQUE,
    eppo_code       TEXT,
    name_vi         TEXT NOT NULL,
    scientific_name TEXT NOT NULL,
    agent_type      TEXT NOT NULL CHECK (agent_type IN ('Vi khuẩn', 'Nấm hại', 'Virus', 'Côn trùng', 'Dinh dưỡng')),
    severity        TEXT NOT NULL CHECK (severity IN ('Rất cao', 'Cao', 'Trung bình', 'Nhẹ')),
    affected_parts  TEXT[] NOT NULL DEFAULT '{}', -- {'Lá','Thân','Quả','Rễ','Hoa'}
    symptom_tags    TEXT[] NOT NULL DEFAULT '{}', -- Phục vụ chẩn đoán Symptom Checker
    short_symptom   TEXT NOT NULL,
    symptoms        JSONB NOT NULL DEFAULT '[]'::jsonb,
    bio_treatments  JSONB NOT NULL DEFAULT '[]'::jsonb,
    chem_treatments JSONB NOT NULL DEFAULT '[]'::jsonb,
    preventions     JSONB NOT NULL DEFAULT '[]'::jsonb,
    image_urls      JSONB NOT NULL DEFAULT '[]'::jsonb,
    accent_hex      TEXT NOT NULL DEFAULT '#D32F2F',
    tint_hex        TEXT NOT NULL DEFAULT '#FDECEC',
    source_ref      TEXT NOT NULL DEFAULT 'EPPO Global DB & CABI PlantwisePlus',
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_diseases_agent_type ON public.diseases (agent_type);
CREATE INDEX IF NOT EXISTS idx_diseases_parts ON public.diseases USING GIN (affected_parts);
CREATE INDEX IF NOT EXISTS idx_diseases_symptom_tags ON public.diseases USING GIN (symptom_tags);

-- ----------------------------------------------------------------------------
-- 4. BẢNG NỐI N-N: CÂY TRỒNG - SÂU BỆNH (crop_diseases)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.crop_diseases (
    crop_id         TEXT NOT NULL REFERENCES public.crops(id) ON DELETE CASCADE,
    disease_id      TEXT NOT NULL REFERENCES public.diseases(id) ON DELETE CASCADE,
    common_stages   TEXT[] NOT NULL DEFAULT '{vegetative,flowering,fruiting}',
    risk_level      TEXT NOT NULL DEFAULT 'Cao',
    PRIMARY KEY (crop_id, disease_id)
);

CREATE INDEX IF NOT EXISTS idx_crop_diseases_disease ON public.crop_diseases (disease_id);

-- ----------------------------------------------------------------------------
-- 5. THƯ VIỆN GỐC: MẸO CANH TÁC (cultivation_tips)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.cultivation_tips (
    id          TEXT PRIMARY KEY,
    crop_id     TEXT REFERENCES public.crops(id) ON DELETE SET NULL,
    topic       TEXT NOT NULL,
    title       TEXT NOT NULL,
    subtitle    TEXT NOT NULL,
    details     JSONB NOT NULL DEFAULT '[]'::jsonb,
    icon_key    TEXT NOT NULL DEFAULT 'eco',
    color_hex   TEXT NOT NULL DEFAULT '#008744',
    tint_hex    TEXT NOT NULL DEFAULT '#EAF7EF',
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 5B. THƯ VIỆN GỐC: PHÂN BÓN PHỔ BIẾN TRÊN THỊ TRƯỜNG VIỆT NAM (market_fertilizers)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.market_fertilizers (
    id                  TEXT PRIMARY KEY,
    name                TEXT NOT NULL,
    brand               TEXT NOT NULL,
    npk_label           TEXT NOT NULL,
    n_pct               NUMERIC(5,2) NOT NULL DEFAULT 0.0,
    p_pct               NUMERIC(5,2) NOT NULL DEFAULT 0.0,
    k_pct               NUMERIC(5,2) NOT NULL DEFAULT 0.0,
    fertilizer_type     TEXT NOT NULL, -- 'NPK Bón gốc' | 'Phân bón lá' | 'Hữu cơ' | 'Trung vi lượng'
    suitable_stages     TEXT[] NOT NULL DEFAULT '{}',
    usage_guide         TEXT NOT NULL,
    price_range_vnd     TEXT NOT NULL,
    pack_unit           TEXT NOT NULL DEFAULT 'kg',
    highlights          TEXT NOT NULL,
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 6. NGƯỜI DÙNG: HỒ SƠ TÀI KHOẢN (users_profiles)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.users_profiles (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email               TEXT UNIQUE,
    password_hash       TEXT,
    display_name        TEXT NOT NULL DEFAULT 'Người làm vườn',
    avatar_url          TEXT,
    location_name       TEXT NOT NULL DEFAULT 'Đà Lạt, Lâm Đồng',
    latitude            NUMERIC(9,6) NOT NULL DEFAULT 11.940419,
    longitude           NUMERIC(9,6) NOT NULL DEFAULT 108.458313,
    role                TEXT NOT NULL DEFAULT 'farmer' CHECK (role IN ('farmer', 'agronomist', 'admin')),
    is_verified_expert  BOOLEAN NOT NULL DEFAULT FALSE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ----------------------------------------------------------------------------
-- 7. NGƯỜI DÙNG: CÂY TRỒNG CỦA TÔI (user_crops)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.user_crops (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id             UUID NOT NULL REFERENCES public.users_profiles(id) ON DELETE CASCADE,
    crop_id             TEXT NOT NULL REFERENCES public.crops(id) ON DELETE CASCADE,
    plant_count         INTEGER NOT NULL DEFAULT 20 CHECK (plant_count >= 1),
    planted_date        DATE NOT NULL DEFAULT CURRENT_DATE,
    current_stage       TEXT NOT NULL DEFAULT 'vegetative' CHECK (current_stage IN ('seedling', 'vegetative', 'flowering', 'fruiting')),
    reminder_enabled    BOOLEAN NOT NULL DEFAULT FALSE,
    notes               TEXT DEFAULT '',
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_user_crops_user ON public.user_crops (user_id);

-- ----------------------------------------------------------------------------
-- 8. NGƯỜI DÙNG: LỊCH SỬ CHẨN ĐOÁN SÂU BỆNH (diagnosis_records)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.diagnosis_records (
    id                      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id                 UUID NOT NULL REFERENCES public.users_profiles(id) ON DELETE CASCADE,
    crop_id                 TEXT REFERENCES public.crops(id) ON DELETE SET NULL,
    method                  TEXT NOT NULL CHECK (method IN ('symptom', 'image')),
    image_url               TEXT,
    affected_part           TEXT,
    selected_symptoms       TEXT[] NOT NULL DEFAULT '{}',
    predicted_disease_id    TEXT REFERENCES public.diseases(id) ON DELETE SET NULL,
    confidence              NUMERIC(5,2) NOT NULL DEFAULT 0.0,
    alternatives_json       JSONB NOT NULL DEFAULT '[]'::jsonb,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_diagnosis_user ON public.diagnosis_records (user_id, created_at DESC);

-- ----------------------------------------------------------------------------
-- 9. NGƯỜI DÙNG: CÔNG THỨC DINH DƯỠNG pH & EC ĐÃ LƯU (nutrition_recipes)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.nutrition_recipes (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id         UUID NOT NULL REFERENCES public.users_profiles(id) ON DELETE CASCADE,
    title           TEXT NOT NULL,
    time_block      INTEGER NOT NULL DEFAULT 1 CHECK (time_block BETWEEN 1 AND 4),
    weather_code    TEXT NOT NULL DEFAULT 'mild',
    weighting_mode  TEXT NOT NULL DEFAULT 'plant_count',
    total_plants    INTEGER NOT NULL DEFAULT 0,
    items_json      JSONB NOT NULL DEFAULT '[]'::jsonb,
    result_json     JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_recipes_user ON public.nutrition_recipes (user_id, created_at DESC);

-- ----------------------------------------------------------------------------
-- 10. NGƯỜI DÙNG: ĐÁNH DẤU LƯU NGOẠI TUYẾN (user_bookmarks)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.user_bookmarks (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id     UUID NOT NULL REFERENCES public.users_profiles(id) ON DELETE CASCADE,
    target_type TEXT NOT NULL CHECK (target_type IN ('crop', 'disease', 'tip')),
    target_id   TEXT NOT NULL,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, target_type, target_id)
);

CREATE INDEX IF NOT EXISTS idx_bookmarks_user ON public.user_bookmarks (user_id, target_type);

-- ----------------------------------------------------------------------------
-- 11. CỘNG ĐỒNG: BÀI HỎI ĐÁP (community_posts)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.community_posts (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id             UUID NOT NULL REFERENCES public.users_profiles(id) ON DELETE CASCADE,
    crop_id             TEXT REFERENCES public.crops(id) ON DELETE SET NULL,
    location_name       TEXT NOT NULL DEFAULT 'Việt Nam',
    content             TEXT NOT NULL,
    image_urls          JSONB NOT NULL DEFAULT '[]'::jsonb,
    likes_count         INTEGER NOT NULL DEFAULT 0,
    comments_count      INTEGER NOT NULL DEFAULT 0,
    has_expert_reply    BOOLEAN NOT NULL DEFAULT FALSE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_community_posts_created ON public.community_posts (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_community_posts_crop ON public.community_posts (crop_id);

-- ----------------------------------------------------------------------------
-- 12. CỘNG ĐỒNG: BÌNH LUẬN & LƯỢT THÍCH (community_comments, community_likes)
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.community_comments (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    post_id             UUID NOT NULL REFERENCES public.community_posts(id) ON DELETE CASCADE,
    user_id             UUID NOT NULL REFERENCES public.users_profiles(id) ON DELETE CASCADE,
    content             TEXT NOT NULL,
    is_expert_answer    BOOLEAN NOT NULL DEFAULT FALSE,
    is_accepted         BOOLEAN NOT NULL DEFAULT FALSE,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_community_comments_post ON public.community_comments (post_id, created_at ASC);

CREATE TABLE IF NOT EXISTS public.community_likes (
    post_id     UUID NOT NULL REFERENCES public.community_posts(id) ON DELETE CASCADE,
    user_id     UUID NOT NULL REFERENCES public.users_profiles(id) ON DELETE CASCADE,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (post_id, user_id)
);

-- ----------------------------------------------------------------------------
-- ROW LEVEL SECURITY (RLS) CHO SUPABASE
-- ----------------------------------------------------------------------------
ALTER TABLE public.crops ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.crop_stages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.diseases ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.crop_diseases ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.cultivation_tips ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_crops ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.diagnosis_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.nutrition_recipes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_bookmarks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.community_posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.community_comments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.community_likes ENABLE ROW LEVEL SECURITY;

-- Public Read cho toàn bộ Thư viện gốc & Cộng đồng
CREATE POLICY "Public read crops" ON public.crops FOR SELECT USING (true);
CREATE POLICY "Public read crop_stages" ON public.crop_stages FOR SELECT USING (true);
CREATE POLICY "Public read diseases" ON public.diseases FOR SELECT USING (true);
CREATE POLICY "Public read crop_diseases" ON public.crop_diseases FOR SELECT USING (true);
CREATE POLICY "Public read cultivation_tips" ON public.cultivation_tips FOR SELECT USING (true);
CREATE POLICY "Public read community_posts" ON public.community_posts FOR SELECT USING (true);
CREATE POLICY "Public read community_comments" ON public.community_comments FOR SELECT USING (true);

-- Owner-only cho dữ liệu cá nhân (khi bật Supabase Auth)
CREATE POLICY "Owner manage user_crops" ON public.user_crops
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Owner manage diagnosis_records" ON public.diagnosis_records
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Owner manage nutrition_recipes" ON public.nutrition_recipes
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Owner manage user_bookmarks" ON public.user_bookmarks
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Auth write community_posts" ON public.community_posts
    FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Auth write community_comments" ON public.community_comments
    FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Auth manage community_likes" ON public.community_likes
    FOR ALL USING (auth.uid() = user_id) WITH CHECK (auth.uid() = user_id);
