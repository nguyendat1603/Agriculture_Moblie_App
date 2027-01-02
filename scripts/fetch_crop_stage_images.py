#!/usr/bin/env python3
"""Fetch and optimize 100 real botanical stage photos (25 crops x 4 stages) from Wikimedia Commons.

Outputs:
  - assets/images/crops/<crop_id>_<stage>.jpg (max 640x480 progressive JPEG, quality 78)
  - scripts/crop_images_manifest.json
  - Patches assets/presets/crops_library.json additively with photoAsset & photoAttribution
"""

from __future__ import annotations

import argparse
import html
import io
import json
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any

from PIL import Image, ImageOps

ROOT_DIR = Path(__file__).resolve().parent.parent
CROPS_JSON_PATH = ROOT_DIR / "assets" / "presets" / "crops_library.json"
CROPS_IMG_DIR = ROOT_DIR / "assets" / "images" / "crops"
MANIFEST_PATH = ROOT_DIR / "scripts" / "crop_images_manifest.json"

COMMONS_API_URL = "https://commons.wikimedia.org/w/api.php"
USER_AGENT = "AgriLibBotanicalFetcher/1.0 (https://agrilib.local; botanical-stage-dataset)"

ALLOWED_MIMES = {"image/jpeg", "image/png", "image/webp"}

# Required exclusion tokens matched with word boundaries against normalized title/description/object name.
EXCLUDED_WORDS = (
    "map",
    "maps",
    "distribution",
    "diagram",
    "diagrams",
    "illustration",
    "illustrations",
    "drawing",
    "drawings",
    "icon",
    "icons",
    "logo",
    "logos",
    "stamp",
    "stamps",
    "flag",
    "flags",
    "herbarium",
    "erbario",
    "herbier",
    "coat_of_arms",
    "coat of arms",
    "locator",
    "range",
    "vector",
    "vectors",
    "mhnt",
    "botanical",
    "watercolor",
    "watercolour",
    "engraving",
    "woodcut",
    "etching",
    "sketch",
    "painting",
    "kohler",
    "köhler",
    "florilegium",
    "exsiccata",
    "qrcode",
    "barcode",
    "chart",
    "infographic",
    "poster",
    "cartoon",
    "emoji",
    "silhouette",
    "microscope",
    "micrograph",
    "chromosome",
    "chromosomes",
    "karyotype",
    "dapi",
    "stained",
    "bugwood",
    "cladosporium",
    "rhizoctonia",
    "phytophthora",
    "alternaria",
    "fusarium",
    "scab",
    "beize",
    "chopping",
    "cutting board",
)

EXCLUDED_CATEGORY_WORDS = (
    "maps",
    "distribution maps",
    "diagrams",
    "illustrations",
    "drawings",
    "herbarium",
    "stamps",
    "flags",
    "logos",
    "coats of arms",
    "vector",
    "mhnt",
    "botanical illustrations",
)

EXCLUDED_TITLE_FOOD_WORDS = (
    "soup",
    "pork",
    "chicken",
    "beef",
    "shrimp",
    "noodle",
    "noodles",
    "rice",
    "fried",
    "cooked",
    "recipe",
    "dish",
    "salad",
    "pizza",
    "pasta",
    "curry",
    "sandwich",
    "stew",
    "meal",
    "omelet",
    "dumpling",
    "sauce",
    "pickle",
    "pickled",
    "juice",
    "smoothie",
    "tea",
    "supermarket",
    "grocery",
    "menu",
    "restaurant",
    "bento",
    "stir-fry",
    "stir fry",
)

EXCLUDED_CURATION_WORDS = (
    "starr",
    "mokulele",
    "highway",
    "no more",
    "dead",
    "wilt",
    "iss-64",
    "iss64",
    "astronaut",
    "hopkins",
    "space",
    "grasshopper",
    "worker",
    "tractor",
    "herbicide",
    "cross section",
    "dwarsdoorsnede",
    "flower show",
    "ornamental",
    "pocket",
    "jalapeno",
    "jalapeño",
    "unripe",
    "yellow cucumber",
    "seedpods",
    "people",
    "toscana",
    "bird peppers",
    "glabriusculum",
    "joseph",
    "campestris pods",
    "acid soil",
    "netting",
    "raised bed",
    "pulilan",
    "dried",
    "drying",
    "herbaria",
    "sign",
    "school",
    "kim and thai",
    "sand island",
    "midway atoll",
)

EXCLUDED_WORD_RE = re.compile(
    r"\b(?:" + "|".join(re.escape(w) for w in EXCLUDED_WORDS) + r")\b",
    re.IGNORECASE,
)
EXCLUDED_CURATION_RE = re.compile(
    r"(?:" + "|".join(re.escape(w) for w in EXCLUDED_CURATION_WORDS) + r")",
    re.IGNORECASE,
)
EXCLUDED_CAT_RE = re.compile(
    r"\b(?:" + "|".join(re.escape(w) for w in EXCLUDED_CATEGORY_WORDS) + r")\b",
    re.IGNORECASE,
)
EXCLUDED_FOOD_RE = re.compile(
    r"\b(?:" + "|".join(re.escape(w) for w in EXCLUDED_TITLE_FOOD_WORDS) + r")\b",
    re.IGNORECASE,
)

NEGATIVE_RANK_KEYWORDS = {
    "blight",
    "mildew",
    "wilt",
    "mosaic",
    "virus",
    "aphid",
    "thrips",
    "mite",
    "larva",
    "caterpillar",
    "necrosis",
    "lesion",
    "diseased",
    "infected",
    "soft rot",
    "rust",
    "packaging",
    "sticker",
    "bottle",
    "jar",
    "canned",
    "dried",
    "powder",
    "kitchen",
    "plate",
    "bowl",
    "market",
    "museum",
    "specimen",
}

POSITIVE_STAGE_KEYWORDS = {
    "seedling": {"seedling", "seedlings", "sprout", "sprouts", "germinat", "cotyledon", "young", "shoot", "nursery", "plug"},
    "vegetative": {"leaf", "leaves", "foliage", "plant", "field", "garden", "growing", "crop", "stem", "vine", "bush"},
    "flowering": {"flower", "flowers", "blossom", "bloom", "blooming", "petal", "inflorescence", "bud", "tassel"},
    "fruiting": {"fruit", "fruits", "harvest", "ripe", "pod", "pods", "berry", "tuber", "tubers", "root", "head", "ear", "rhizome", "bulb", "mature"},
}

STAGE_ORDER = ("seedling", "vegetative", "flowering", "fruiting")

# Curated multi-query fallbacks per crop & stage (Wikimedia Commons search uses strict AND on terms).
CROP_QUERY_OVERRIDES: dict[str, dict[str, list[str]]] = {
    "lettuce": {
        "seedling": ["Lactuca sativa seedling", "lettuce seedling", "lettuce sprout"],
        "vegetative": ["butterhead lettuce garden", "romaine lettuce plant", "Lactuca sativa lettuce head", "lettuce growing garden"],
        "flowering": ["Lactuca sativa flower", "lettuce flower", "Lactuca sativa inflorescence"],
        "fruiting": ["butterhead lettuce harvest", "romaine lettuce head", "Lactuca sativa green lettuce", "crisphead lettuce"],
    },
    "mustard": {
        "seedling": ["Brassica juncea seedling", "mustard greens seedling", "Brassica juncea young", "gai choy sprout"],
        "vegetative": ["Brassica juncea leaves", "Brassica juncea plant", "mustard greens garden", "Brassica juncea"],
        "flowering": ["Brassica rapa flower", "Brassica rapa flowers", "Choy sum flower"],
        "fruiting": ["Brassica juncea harvest", "mustard greens leaves", "choy sum green leaves", "Brassica rapa parachinensis"],
    },
    "water_spinach": {
        "seedling": ["Ipomoea aquatica shoots", "Ipomoea aquatica young leaves", "water spinach sprout", "kangkong plant"],
        "vegetative": ["Ipomoea aquatica leaves", "Ipomoea aquatica plant", "water spinach", "Ipomoea aquatica"],
        "flowering": ["Ipomoea aquatica flower", "Ipomoea aquatica blossom", "Ipomoea aquatica"],
        "fruiting": ["Ipomoea aquatica harvest", "water spinach", "Ipomoea aquatica"],
    },
    "bok_choy": {
        "seedling": ["Bok choy seedling", "pak choi seedling", "Brassica rapa chinensis seedling"],
        "vegetative": ["Brassica rapa chinensis", "pak choi", "bok choy", "Brassica rapa"],
        "flowering": ["Brassica rapa chinensis flower", "Brassica rapa flower", "pak choi flower"],
        "fruiting": ["bok choy harvest", "pak choi vegetable", "Brassica rapa chinensis pak choi", "pak choi heads"],
    },
    "spinach": {
        "seedling": ["Spinacia oleracea seedling", "baby spinach seedling", "spinach young plant"],
        "vegetative": ["Spinacia oleracea leaves", "Spinacia oleracea plant", "spinach growing"],
        "flowering": ["Spinacia oleracea flower", "spinach flower", "Spinacia oleracea"],
        "fruiting": ["Spinacia oleracea leaves harvest", "fresh spinach leaves", "Spinacia oleracea bunch"],
    },
    "cabbage": {
        "seedling": ["Brassica oleracea capitata seedling", "white cabbage seedling soil", "cabbage sprout tray"],
        "vegetative": ["Brassica oleracea capitata leaves", "cabbage plant", "Brassica oleracea capitata"],
        "flowering": ["Brassica oleracea flower", "cabbage flower", "Brassica oleracea blossom"],
        "fruiting": ["Brassica oleracea capitata harvest", "cabbage harvest", "Brassica oleracea capitata"],
    },
    "amaranth": {
        "seedling": ["Amaranthus viridis seedling", "Amaranthus dubius young", "vegetable amaranth sprout", "Amaranthus seedling"],
        "vegetative": ["Amaranthus viridis leaves", "Amaranthus dubius", "edible amaranth leaves", "callaloo plant"],
        "flowering": ["Amaranthus tricolor flower", "Amaranthus inflorescence", "Amaranthus flower"],
        "fruiting": ["Amaranthus tricolor", "Amaranthus harvest", "Amaranthus"],
    },
    "basil": {
        "seedling": ["Ocimum basilicum seedling", "basil seedling", "basil sprout"],
        "vegetative": ["Ocimum basilicum leaves", "Ocimum basilicum plant", "sweet basil plant"],
        "flowering": ["Ocimum basilicum flower", "basil flower", "Ocimum basilicum inflorescence"],
        "fruiting": ["Ocimum basilicum sweet basil leaves", "fresh green basil bush", "sweet basil harvest"],
    },
    "tomato": {
        "seedling": ["Solanum lycopersicum seedling", "tomato seedling", "tomato sprout"],
        "vegetative": ["Solanum lycopersicum plant greenhouse", "tomato plant green leaves stem", "tomato vines garden"],
        "flowering": ["Solanum lycopersicum flower", "tomato flower", "tomato blossom"],
        "fruiting": ["Solanum lycopersicum fruit", "tomato harvest", "ripe tomatoes vine"],
    },
    "strawberry": {
        "seedling": ["Fragaria ananassa runner", "strawberry stolon plant", "young strawberry plant leaves"],
        "vegetative": ["Fragaria ananassa leaves", "strawberry plant", "Fragaria ananassa plant"],
        "flowering": ["Fragaria ananassa flower", "strawberry flower", "strawberry blossom"],
        "fruiting": ["ripe strawberries plant", "Fragaria ananassa ripe red fruit", "strawberries growing vine"],
    },
    "cucumber": {
        "seedling": ["Cucumis sativus seedling", "cucumber seedling", "cucumber sprout"],
        "vegetative": ["Cucumis sativus leaves", "cucumber plant", "Cucumis sativus vine"],
        "flowering": ["Cucumis sativus flower", "cucumber flower", "cucumber blossom"],
        "fruiting": ["Cucumis sativus green fruit vine", "green cucumber fruit plant", "fresh green cucumbers harvest"],
    },
    "melon": {
        "seedling": ["Cucumis melo seedling", "melon seedling", "muskmelon sprout"],
        "vegetative": ["Cucumis melo leaves", "Cucumis melo plant", "melon vine"],
        "flowering": ["Cucumis melo flower", "melon flower", "Cucumis melo blossom"],
        "fruiting": ["cantaloupe melon Cucumis melo", "netted muskmelon fruit", "rockmelon Cucumis melo harvest"],
    },
    "bell_pepper": {
        "seedling": ["bell pepper seedling", "sweet pepper seedling pot", "Capsicum annuum young sprout"],
        "vegetative": ["bell pepper plant green leaves", "sweet pepper plant garden", "Capsicum annuum bush foliage"],
        "flowering": ["Capsicum annuum flower", "bell pepper flower", "Capsicum blossom"],
        "fruiting": ["bell pepper Capsicum annuum fruit", "sweet bell pepper plant red", "sweet peppers harvest"],
    },
    "chili": {
        "seedling": ["chili pepper seedling soil", "Capsicum seedling leaves", "chili sprout young"],
        "vegetative": ["Capsicum frutescens plant", "Capsicum frutescens leaves", "chili plant"],
        "flowering": ["Capsicum frutescens flower", "chili flower", "Capsicum frutescens"],
        "fruiting": ["Capsicum frutescens red fruit", "Thai chili red peppers plant", "bird's eye chili ripe"],
    },
    "eggplant": {
        "seedling": ["Solanum melongena seedling", "eggplant seedling", "aubergine seedling"],
        "vegetative": ["Solanum melongena leaves garden", "aubergine plant green bush", "eggplant leaves growing"],
        "flowering": ["Solanum melongena flower", "eggplant flower", "aubergine blossom"],
        "fruiting": ["Solanum melongena fruit", "eggplant harvest", "Solanum melongena"],
    },
    "okra": {
        "seedling": ["Abelmoschus esculentus seedling", "okra sprout soil", "young okra seedling leaves"],
        "vegetative": ["Abelmoschus esculentus plant", "okra plant leaves stem", "Abelmoschus esculentus field"],
        "flowering": ["Abelmoschus esculentus flower", "okra flower", "okra blossom"],
        "fruiting": ["Abelmoschus esculentus fruit", "okra pod", "Abelmoschus esculentus"],
    },
    "bitter_melon": {
        "seedling": ["Momordica charantia sprout", "Momordica charantia young leaves", "bitter gourd seedling"],
        "vegetative": ["Momordica charantia leaves", "Momordica charantia plant", "bitter gourd vine"],
        "flowering": ["Momordica charantia flower", "bitter melon flower", "Momordica blossom"],
        "fruiting": ["Momordica charantia green fruit", "bitter melon green vine", "bitter gourd green harvest"],
    },
    "green_onion": {
        "seedling": ["Allium fistulosum seedling", "scallion sprouts soil", "green onion young shoots"],
        "vegetative": ["Allium fistulosum plant garden", "scallion clump soil", "Welsh onion green"],
        "flowering": ["Allium fistulosum flower", "Allium fistulosum", "Welsh onion flower"],
        "fruiting": ["Allium fistulosum harvest", "Allium fistulosum", "green onion"],
    },
    "potato": {
        "seedling": ["Solanum tuberosum sprout", "potato shoots emerging soil", "young potato plant green"],
        "vegetative": ["Solanum tuberosum leaves", "Solanum tuberosum plant", "potato field"],
        "flowering": ["Solanum tuberosum flower", "potato flower", "potato blossom"],
        "fruiting": ["Solanum tuberosum tubers", "potato harvest", "Solanum tuberosum"],
    },
    "carrot": {
        "seedling": ["Daucus carota seedling soil", "young carrot sprouts garden", "carrot seedlings row"],
        "vegetative": ["Daucus carota green tops garden", "carrot foliage leaves row", "carrot plants growing"],
        "flowering": ["Daucus carota flower", "carrot flower", "Daucus carota umbel"],
        "fruiting": ["Daucus carota harvest", "carrot harvest", "Daucus carota root"],
    },
    "radish": {
        "seedling": ["Raphanus sativus seedling", "radish sprout cotyledon", "young radish seedling soil"],
        "vegetative": ["Raphanus sativus plant leaves", "radish leaves rosette soil", "daikon plant garden"],
        "flowering": ["Raphanus sativus flower", "radish flower", "radish blossom"],
        "fruiting": ["daikon radish harvest", "white radish root harvest", "fresh red radish harvest"],
    },
    "ginger": {
        "seedling": ["Zingiber officinale shoot", "ginger sprout", "Zingiber officinale young"],
        "vegetative": ["Zingiber officinale leaves", "Zingiber officinale plant", "ginger plant"],
        "flowering": ["Zingiber officinale flower", "ginger flower", "Zingiber officinale inflorescence"],
        "fruiting": ["Zingiber officinale rhizome", "ginger harvest", "Zingiber officinale"],
    },
    "green_bean": {
        "seedling": ["Phaseolus vulgaris seedling soil", "green bean sprout cotyledon", "Phaseolus vulgaris young"],
        "vegetative": ["Phaseolus vulgaris leaves plant", "green bean bush garden", "bean vine growing"],
        "flowering": ["Phaseolus vulgaris flower", "bean flower", "Phaseolus blossom"],
        "fruiting": ["Phaseolus vulgaris green pods", "French green beans plant", "snap beans harvest green"],
    },
    "sweet_corn": {
        "seedling": ["Zea mays seedling soil", "sweet corn sprout row", "young maize plants field"],
        "vegetative": ["Zea mays leaves", "Zea mays plant", "sweet corn plant"],
        "flowering": ["Zea mays tassel", "Zea mays flower", "maize tassel"],
        "fruiting": ["sweet corn ear kernels", "Zea mays cob harvest", "sweet corn cob"],
    },
    "passion_fruit": {
        "seedling": ["Passiflora edulis seedling", "passion fruit seedling", "Passiflora sprout"],
        "vegetative": ["Passiflora edulis leaves", "Passiflora edulis vine", "Passiflora edulis plant"],
        "flowering": ["Passiflora edulis flower", "passion flower", "Passiflora edulis blossom"],
        "fruiting": ["Passiflora edulis fruit", "passion fruit", "Passiflora edulis"],
    },
}


def simplify_scientific_name(sci_name: str) -> str:
    clean = (
        sci_name.replace("×", " ")
        .replace("var.", " ")
        .replace("subsp.", " ")
        .replace("convar.", " ")
    )
    tokens = [t for t in clean.split() if t]
    if len(tokens) >= 2:
        return f"{tokens[0]} {tokens[1]}"
    return sci_name.strip()


def clean_html_text(raw: str) -> str:
    if not raw:
        return ""
    text = re.sub(r"<[^>]+>", " ", raw)
    text = html.unescape(text)
    text = re.sub(r"\s+", " ", text).strip()
    return text


def format_attribution(extmetadata: dict[str, Any]) -> str:
    license_name = clean_html_text(
        str((extmetadata.get("LicenseShortName") or {}).get("value") or "")
    )
    artist = clean_html_text(
        str((extmetadata.get("Artist") or {}).get("value") or "")
    )
    if artist.lower() in {"unknown", "anonymous", "various", ""}:
        artist = ""
    if len(artist) > 72:
        artist = artist[:69].rstrip() + "..."
    if license_name and artist:
        return f"Wikimedia Commons ({license_name}) - {artist}"
    if license_name:
        return f"Wikimedia Commons ({license_name})"
    if artist:
        return f"Wikimedia Commons - {artist}"
    return "Wikimedia Commons"


def http_get_bytes(url: str, *, retries: int = 4, delay: float = 0.4) -> bytes:
    last_err: Exception | None = None
    for attempt in range(retries):
        if attempt > 0:
            backoff = min(12.0, delay * (2 ** attempt))
            time.sleep(backoff)
        else:
            time.sleep(delay)
        req = urllib.request.Request(
            url,
            headers={
                "User-Agent": USER_AGENT,
                "Accept": "application/json, image/*;q=0.9",
            },
        )
        try:
            with urllib.request.urlopen(req, timeout=25) as resp:
                status = getattr(resp, "status", 200)
                if status == 429 or status >= 500:
                    last_err = RuntimeError(f"HTTP {status} for {url}")
                    continue
                return resp.read()
        except urllib.error.HTTPError as err:
            last_err = err
            if err.code in (429, 500, 502, 503, 504):
                retry_after = err.headers.get("Retry-After") if err.headers else None
                if retry_after and retry_after.isdigit():
                    time.sleep(min(15.0, float(retry_after)))
                continue
            raise
        except (urllib.error.URLError, TimeoutError, OSError) as err:
            last_err = err
            continue
    assert last_err is not None
    raise last_err


_SEARCH_CACHE: dict[str, list[dict[str, Any]]] = {}
_CAT_CACHE: dict[str, list[dict[str, Any]]] = {}
_LAST_SEARCH_BUSY = False
_CIRRUS_COOLDOWN_UNTIL = 0.0


def search_commons(query: str, limit: int = 20) -> list[dict[str, Any]]:
    global _LAST_SEARCH_BUSY, _CIRRUS_COOLDOWN_UNTIL
    cache_key = f"{query.lower()}::{limit}"
    if cache_key in _SEARCH_CACHE:
        _LAST_SEARCH_BUSY = False
        return _SEARCH_CACHE[cache_key]

    if time.time() < _CIRRUS_COOLDOWN_UNTIL:
        _LAST_SEARCH_BUSY = True
        return []

    params = {
        "action": "query",
        "format": "json",
        "generator": "search",
        "gsrsearch": query,
        "gsrnamespace": "6",
        "gsrlimit": str(limit),
        "prop": "imageinfo",
        "iiprop": "url|mime|size|extmetadata",
        "iiurlwidth": "800",
    }
    url = f"{COMMONS_API_URL}?{urllib.parse.urlencode(params)}"
    for attempt in range(2):
        delay = 0.8 if attempt == 0 else 1.5
        payload = json.loads(http_get_bytes(url, retries=3, delay=delay).decode("utf-8"))
        if "error" in payload:
            err_code = str((payload.get("error") or {}).get("code") or "api_error")
            print(
                f"  [RETRY search {attempt + 1}/2] {err_code} for '{query}', backing off...",
                flush=True,
            )
            if attempt == 0:
                time.sleep(1.5)
            continue
        _LAST_SEARCH_BUSY = False
        pages = (payload.get("query") or {}).get("pages") or {}
        sorted_pages = sorted(pages.values(), key=lambda p: p.get("index", 999))
        _SEARCH_CACHE[cache_key] = sorted_pages
        return sorted_pages
    _LAST_SEARCH_BUSY = True
    _CIRRUS_COOLDOWN_UNTIL = time.time() + 18.0
    return []


def fetch_category_members(category_name: str, limit: int = 40) -> list[dict[str, Any]]:
    cache_key = f"cat::{category_name.lower()}::{limit}"
    if cache_key in _CAT_CACHE:
        return _CAT_CACHE[cache_key]

    params = {
        "action": "query",
        "format": "json",
        "generator": "categorymembers",
        "gcmtitle": f"Category:{category_name}",
        "gcmtype": "file",
        "gcmlimit": str(limit),
        "prop": "imageinfo",
        "iiprop": "url|mime|size|extmetadata",
        "iiurlwidth": "800",
    }
    url = f"{COMMONS_API_URL}?{urllib.parse.urlencode(params)}"
    payload = json.loads(http_get_bytes(url, retries=3, delay=0.35).decode("utf-8"))
    pages = (payload.get("query") or {}).get("pages") or {}
    sorted_pages = list(pages.values())
    _CAT_CACHE[cache_key] = sorted_pages
    return sorted_pages


def is_valid_candidate(
    page: dict[str, Any],
    seen_urls: set[str],
    seen_titles: set[str],
    *,
    stage_code: str = "",
    strict_curation: bool = False,
) -> tuple[bool, dict[str, Any] | None]:
    title = str(page.get("title") or "")
    if not title or title in seen_titles:
        return False, None

    infos = page.get("imageinfo") or []
    if not infos:
        return False, None
    info = infos[0]

    mime = str(info.get("mime") or "").lower()
    if mime not in ALLOWED_MIMES:
        return False, None

    orig_url = str(info.get("url") or "")
    thumb_url = str(info.get("thumburl") or orig_url)
    if not orig_url or orig_url in seen_urls:
        return False, None

    width = int(info.get("width") or 0)
    height = int(info.get("height") or 0)
    aspect = width / max(1, height)
    if strict_curation:
        if width < 400 or height < 280:
            return False, None
        if aspect > 1.85 or aspect < 0.65:
            return False, None
    else:
        if width < 320 or height < 240:
            return False, None
        if aspect > 2.8 or aspect < 0.36:
            return False, None

    ext = info.get("extmetadata") or {}
    desc = clean_html_text(str((ext.get("ImageDescription") or {}).get("value") or ""))
    cats = clean_html_text(str((ext.get("Categories") or {}).get("value") or ""))
    obj_name = clean_html_text(str((ext.get("ObjectName") or {}).get("value") or ""))

    normalized_title = title.replace("_", " ").replace("-", " ")
    text_to_check = f"{normalized_title} {obj_name} {desc}"

    if EXCLUDED_WORD_RE.search(text_to_check):
        return False, None
    if strict_curation and EXCLUDED_CURATION_RE.search(f"{title} {normalized_title} {obj_name} {desc}"):
        return False, None
    if strict_curation and stage_code == "seedling" and re.search(r"\bseeds?\b", normalized_title, re.IGNORECASE):
        return False, None
    if strict_curation and stage_code == "seedling" and re.search(r"\b(flower|blossom|flowers)\b", normalized_title, re.IGNORECASE):
        return False, None
    if EXCLUDED_CAT_RE.search(cats):
        return False, None
    if EXCLUDED_FOOD_RE.search(normalized_title):
        return False, None

    lower_title = title.lower()
    if any(
        lower_title.endswith(ext_bad)
        for ext_bad in (".svg", ".pdf", ".tif", ".tiff", ".gif", ".ogv", ".webm")
    ):
        return False, None

    haystack = f"{normalized_title} {obj_name} {desc} {cats}".lower()
    return True, {
        "title": title,
        "url": orig_url,
        "download_url": thumb_url,
        "width": width,
        "height": height,
        "mime": mime,
        "attribution": format_attribution(ext),
        "haystack": haystack,
        "title_norm": normalized_title.lower(),
        "index": int(page.get("index") or 999),
    }


def score_candidate(
    cand: dict[str, Any],
    stage_code: str,
    crop_sci_tokens: list[str],
    crop_en_tokens: list[str],
) -> float:
    hay = cand["haystack"]
    title_l = cand["title_norm"]
    score = max(0.0, 25.0 - cand["index"] * 0.7)

    if all(tok in title_l for tok in crop_sci_tokens):
        score += 20.0
    elif any(tok in title_l for tok in crop_sci_tokens):
        score += 9.0

    if any(tok in title_l for tok in crop_en_tokens if len(tok) >= 4):
        score += 10.0

    for kw in POSITIVE_STAGE_KEYWORDS.get(stage_code, set()):
        if kw in title_l:
            score += 18.0
        elif kw in hay:
            score += 6.0

    if stage_code == "seedling":
        if "flower" in title_l or "blossom" in title_l:
            score -= 10.0
    elif stage_code == "flowering":
        if "seedling" in title_l:
            score -= 12.0

    for neg in NEGATIVE_RANK_KEYWORDS:
        if neg in title_l:
            score -= 28.0
        elif neg in hay:
            score -= 10.0

    aspect = cand["width"] / max(1, cand["height"])
    if 1.0 <= aspect <= 1.85:
        score += 5.0

    return score


def build_queries_for_stage(crop: dict[str, Any], stage_code: str) -> list[str]:
    crop_id = crop["id"]
    sci_bin = simplify_scientific_name(str(crop["scientificName"]))
    name_en = str(crop["nameEn"])

    queries: list[str] = []
    if crop_id in CROP_QUERY_OVERRIDES and stage_code in CROP_QUERY_OVERRIDES[crop_id]:
        queries.extend(CROP_QUERY_OVERRIDES[crop_id][stage_code])

    if stage_code == "seedling":
        queries.extend([
            f"{sci_bin} seedling",
            f"{name_en} seedling",
            f"{name_en} sprout",
            f"{sci_bin} young",
            sci_bin,
        ])
    elif stage_code == "vegetative":
        queries.extend([
            f"{sci_bin} leaves",
            f"{sci_bin} plant",
            f"{name_en} plant",
            f"{name_en} leaves",
            sci_bin,
        ])
    elif stage_code == "flowering":
        queries.extend([
            f"{sci_bin} flower",
            f"{name_en} flower",
            f"{name_en} blossom",
            f"{sci_bin} bloom",
            sci_bin,
        ])
    elif stage_code == "fruiting":
        queries.extend([
            f"{sci_bin} fruit",
            f"{name_en} harvest",
            f"{name_en} fruit",
            sci_bin,
            name_en,
        ])

    seen: set[str] = set()
    unique: list[str] = []
    for q in queries:
        qn = q.strip()
        if qn and qn.lower() not in seen:
            seen.add(qn.lower())
            unique.append(qn)
    return unique


def download_and_optimize_jpeg(
    url: str,
    dest_path: Path,
    *,
    quality: int = 80,
) -> tuple[int, tuple[int, int]]:
    raw_bytes = http_get_bytes(url, retries=4, delay=0.35)
    with Image.open(io.BytesIO(raw_bytes)) as img:
        img.verify()
    with Image.open(io.BytesIO(raw_bytes)) as img:
        img = ImageOps.exif_transpose(img)
        rgb = img.convert("RGB")
        rgb.thumbnail((640, 480), Image.Resampling.LANCZOS)
        dest_path.parent.mkdir(parents=True, exist_ok=True)
        rgb.save(dest_path, format="JPEG", quality=quality, optimize=True, progressive=True)
        size_px = rgb.size
    file_size = dest_path.stat().st_size
    if file_size <= 2000:
        raise ValueError(f"Saved JPEG too small ({file_size} bytes): {dest_path}")
    return file_size, size_px


def fetch_stage_photo(
    crop: dict[str, Any],
    stage_code: str,
    seen_urls: set[str],
    seen_titles: set[str],
    *,
    strict_curation: bool = False,
) -> dict[str, Any]:
    sci_bin = simplify_scientific_name(str(crop["scientificName"])).lower()
    sci_tokens = [t for t in sci_bin.split() if len(t) >= 3]
    en_tokens = [t.lower() for t in re.split(r"[\s'()-]+", str(crop["nameEn"])) if len(t) >= 3]

    queries = build_queries_for_stage(crop, stage_code)
    candidates_by_url: dict[str, dict[str, Any]] = {}

    for q_idx, query in enumerate(queries):
        pages = search_commons(query, limit=24)
        for p in pages:
            ok, cand = is_valid_candidate(
                p,
                seen_urls,
                seen_titles,
                stage_code=stage_code,
                strict_curation=strict_curation,
            )
            if ok and cand is not None:
                u = cand["url"]
                if u not in candidates_by_url:
                    candidates_by_url[u] = cand
        if _LAST_SEARCH_BUSY:
            break
        target_min = 6 if strict_curation else 3
        if q_idx >= 1 and len(candidates_by_url) >= target_min:
            break

    # Fast Commons categorymembers fallback if CirrusSearch was busy or sparse
    if len(candidates_by_url) < (6 if strict_curation else 4):
        sci_full = str(crop["scientificName"]).strip()
        sci_cap = simplify_scientific_name(sci_full)
        name_en = str(crop["nameEn"])
        cat_candidates = [
            f"{sci_cap} (flowers)" if stage_code == "flowering" else "",
            f"{sci_cap} flowers" if stage_code == "flowering" else "",
            f"{sci_cap} (fruit)" if stage_code == "fruiting" else "",
            "Lettuces" if crop["id"] == "lettuce" else "",
            "Brassica juncea" if crop["id"] == "mustard" else "",
            "Bok choy" if crop["id"] == "bok_choy" else "",
            "Spinacia oleracea" if crop["id"] == "spinach" else "",
            "Bell peppers" if crop["id"] == "bell_pepper" and stage_code == "fruiting" else "",
            "Capsicum annuum" if crop["id"] == "bell_pepper" else "",
            "Capsicum frutescens" if crop["id"] == "chili" else "",
            "Cantaloupes" if crop["id"] == "melon" and stage_code == "fruiting" else "",
            "Potatoes" if crop["id"] == "potato" and stage_code == "fruiting" else "",
            "Green beans" if crop["id"] == "green_bean" and stage_code == "fruiting" else "",
            "Phaseolus vulgaris" if crop["id"] == "green_bean" else "",
            "Sweet corn" if crop["id"] == "sweet_corn" and stage_code == "fruiting" else "",
            "Maize ears" if crop["id"] == "sweet_corn" and stage_code == "fruiting" else "",
            "Welsh onions" if crop["id"] == "green_onion" else "",
            "Allium fistulosum" if crop["id"] == "green_onion" else "",
            "Daikon" if crop["id"] == "radish" and stage_code == "fruiting" else "",
            "Raphanus sativus" if crop["id"] == "radish" else "",
            f"{name_en} seedlings" if stage_code == "seedling" else name_en,
            sci_full,
            sci_cap,
            name_en,
            f"{name_en}s",
        ]
        # Deduplicate category names preserving order
        seen_cats: set[str] = set()
        for cat in cat_candidates:
            if not cat or cat.lower() in seen_cats:
                continue
            seen_cats.add(cat.lower())
            pages = fetch_category_members(cat, limit=50)
            for p in pages:
                ok, cand = is_valid_candidate(
                    p,
                    seen_urls,
                    seen_titles,
                    stage_code=stage_code,
                    strict_curation=strict_curation,
                )
                if ok and cand is not None:
                    u = cand["url"]
                    if u not in candidates_by_url:
                        candidates_by_url[u] = cand
            if len(candidates_by_url) >= 12:
                break

    if not candidates_by_url:
        raise RuntimeError(f"No valid Wikimedia candidates found for {crop['id']}_{stage_code}")

    ranked = sorted(
        candidates_by_url.values(),
        key=lambda c: score_candidate(c, stage_code, sci_tokens, en_tokens),
        reverse=True,
    )

    dest_rel = f"assets/images/crops/{crop['id']}_{stage_code}.jpg"
    dest_path = ROOT_DIR / dest_rel

    last_err: Exception | None = None
    for cand in ranked[:12]:
        for try_url in (cand["download_url"], cand["url"]):
            try:
                file_size, (w, h) = download_and_optimize_jpeg(
                    try_url,
                    dest_path,
                    quality=80 if strict_curation else 78,
                )
                seen_urls.add(cand["url"])
                seen_titles.add(cand["title"])
                return {
                    "cropId": crop["id"],
                    "stageCode": stage_code,
                    "localAsset": dest_rel,
                    "imageUrl": cand["url"],
                    "attribution": cand["attribution"],
                    "width": w,
                    "height": h,
                    "bytes": file_size,
                    "title": cand["title"],
                }
            except Exception as err:  # noqa: BLE001
                last_err = err
                continue

    raise RuntimeError(
        f"Failed downloading any candidate for {crop['id']}_{stage_code}: {last_err}"
    )


def patch_crops_library_json(
    data: dict[str, Any],
    manifest: dict[str, dict[str, Any]],
) -> None:
    for crop in data.get("items", []):
        crop_id = crop["id"]
        fruiting_key = f"{crop_id}_fruiting"
        if fruiting_key in manifest:
            crop["photoAsset"] = manifest[fruiting_key]["localAsset"]
            crop["photoAttribution"] = manifest[fruiting_key]["attribution"]

        for stage in crop.get("stages", []):
            stage_code = stage["stageCode"]
            key = f"{crop_id}_{stage_code}"
            if key in manifest:
                stage["photoAsset"] = manifest[key]["localAsset"]
                stage["photoAttribution"] = manifest[key]["attribution"]

    CROPS_JSON_PATH.write_text(
        json.dumps(data, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )


def main() -> int:
    parser = argparse.ArgumentParser(description="Fetch 100 real botanical crop stage photos.")
    parser.add_argument("--force", action="store_true", help="Re-download all images even if present locally.")
    parser.add_argument("--crop", type=str, default="", help="Only process a single crop id (for debugging).")
    parser.add_argument(
        "--refresh-keys",
        type=str,
        default="",
        help="Comma-separated `<crop_id>_<stage>` keys (or `@path`) to re-fetch with strict curation & global deduplication.",
    )
    args = parser.parse_args()

    refresh_keys: set[str] = set()
    if args.refresh_keys:
        raw_ref = args.refresh_keys.strip()
        if raw_ref.startswith("@"):
            raw_ref = Path(raw_ref[1:]).read_text(encoding="utf-8")
        refresh_keys = {
            tok.strip()
            for tok in re.split(r"[\s,]+", raw_ref)
            if tok.strip()
        }

    CROPS_IMG_DIR.mkdir(parents=True, exist_ok=True)
    data = json.loads(CROPS_JSON_PATH.read_text(encoding="utf-8"))
    crops: list[dict[str, Any]] = data.get("items", [])

    manifest: dict[str, dict[str, Any]] = {}
    if MANIFEST_PATH.exists() and not args.force:
        try:
            manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
        except json.JSONDecodeError:
            manifest = {}

    seen_global_urls: set[str] = set()
    seen_global_titles: set[str] = set()
    if not args.force:
        for k, entry in manifest.items():
            if k in refresh_keys:
                continue
            img_file = ROOT_DIR / f"assets/images/crops/{k}.jpg"
            if entry and img_file.exists() and img_file.stat().st_size > 2000:
                if entry.get("imageUrl"):
                    seen_global_urls.add(entry["imageUrl"])
                if entry.get("title"):
                    seen_global_titles.add(entry["title"])

    total_bytes = 0
    processed = 0
    fetched = 0

    for crop in crops:
        crop_id = crop["id"]
        if args.crop and crop_id != args.crop:
            continue

        stages = crop.get("stages", [])
        stage_codes = [s["stageCode"] for s in stages] or list(STAGE_ORDER)
        for stage_code in stage_codes:
            key = f"{crop_id}_{stage_code}"
            img_path = CROPS_IMG_DIR / f"{key}.jpg"
            existing = manifest.get(key)
            force_this = args.force or (key in refresh_keys)
            if (
                not force_this
                and existing
                and img_path.exists()
                and img_path.stat().st_size > 2000
                and existing.get("localAsset") == f"assets/images/crops/{key}.jpg"
                and existing.get("imageUrl")
            ):
                total_bytes += img_path.stat().st_size
                processed += 1
                if refresh_keys:
                    # Silent skip for untouched photos when curating a targeted subset
                    pass
                else:
                    print(f"[SKIP] {key} ({img_path.stat().st_size} B)")
                continue

            # Exclude old URL/title of the key being replaced so we never pick the same weak image again!
            if existing:
                if existing.get("imageUrl"):
                    seen_global_urls.add(existing["imageUrl"])
                if existing.get("title"):
                    seen_global_titles.add(existing["title"])

            entry = fetch_stage_photo(
                crop,
                stage_code,
                seen_global_urls,
                seen_global_titles,
                strict_curation=bool(refresh_keys),
            )
            manifest[key] = entry
            total_bytes += entry["bytes"]
            processed += 1
            fetched += 1
            print(
                f"[OK {fetched}{'/' + str(len(refresh_keys)) if refresh_keys else '/100'}] {key} -> {entry['width']}x{entry['height']} "
                f"({entry['bytes']} B) | {entry['title']} | {entry['attribution']}",
                flush=True,
            )
            MANIFEST_PATH.write_text(
                json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
                encoding="utf-8",
            )

    MANIFEST_PATH.write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )

    if not args.crop:
        missing = []
        duplicate_crops = []
        all_urls = []
        for crop in crops:
            cid = crop["id"]
            urls = []
            for st in STAGE_ORDER:
                k = f"{cid}_{st}"
                p = CROPS_IMG_DIR / f"{k}.jpg"
                if k not in manifest or not p.exists() or p.stat().st_size <= 2000:
                    missing.append(k)
                else:
                    u = manifest[k]["imageUrl"]
                    urls.append(u)
                    all_urls.append(u)
            if len(set(urls)) != 4:
                duplicate_crops.append(cid)

        if missing or duplicate_crops:
            print(f"ERROR: missing={missing}, duplicate_crops={duplicate_crops}", file=sys.stderr)
            return 1
        print(f"Unique URLs across 100 entries: {len(set(all_urls))}/100")

        patch_crops_library_json(data, manifest)
        print(
            f"\nCOMPLETED: {processed}/100 photos verified, {fetched} newly fetched, "
            f"total size = {total_bytes / (1024 * 1024):.2f} MB",
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
