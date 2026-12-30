"""
Dịch vụ tổng hợp Tin tức Nông nghiệp trực tuyến từ nguồn RSS chính thống Việt Nam
với bộ nhớ đệm theo ngày (daily cache, thread-safe) và dự phòng ngoại tuyến.

100% Python 3 standard library (không cài thêm gói ngoài):
- Tải RSS/Atom XML bằng `urllib.request` với timeout ngắn (~5s).
- Phân tích `<item>` (RSS 2.0) và `<entry>` (Atom) bằng `xml.etree.ElementTree`.
- Tự động làm sạch HTML/entity, chuẩn hóa ngày đăng và phân loại vào 4 danh mục:
  `Giá nông sản`, `Kỹ thuật mới`, `Cảnh báo dịch hại`, `Thời tiết mùa vụ`.
- Cache theo ngày dương lịch (YYYY-MM-DD) trong RAM + tệp JSON trên đĩa để tối đa
  chỉ tải RSS trực tuyến 1 lần/ngày trừ khi `force_refresh=True`.
- Tự động ghép hoặc quay về 12 bài tuyển chọn trong `assets/presets/news_library.json`
  khi tắt mạng (`allow_network=False`), mất kết nối hoặc RSS trả rỗng.
"""

from __future__ import annotations

import copy
import email.utils
import hashlib
import html
import inspect
import json
import os
import re
import threading
import unicodedata
import urllib.error
import urllib.request
import xml.etree.ElementTree as ET
from datetime import date, datetime
from pathlib import Path
from typing import Any, Callable

BACKEND_DIR = Path(__file__).resolve().parent.parent
DEFAULT_PRESET_PATH = BACKEND_DIR.parent / "assets" / "presets" / "news_library.json"
DEFAULT_CACHE_PATH = BACKEND_DIR / "data" / "news_rss_cache.json"
DEFAULT_TIMEOUT_SECONDS = 5.0
MAX_LIVE_ITEMS = 16

CATEGORY_PRICE = "Giá nông sản"
CATEGORY_TECH = "Kỹ thuật mới"
CATEGORY_PEST = "Cảnh báo dịch hại"
CATEGORY_WEATHER = "Thời tiết mùa vụ"

VALID_CATEGORIES = (
    CATEGORY_PRICE,
    CATEGORY_TECH,
    CATEGORY_PEST,
    CATEGORY_WEATHER,
)

CATEGORY_DEFAULT_ASSETS: dict[str, str] = {
    CATEGORY_PRICE: "assets/images/diseases/blossom_end_rot.jpg",
    CATEGORY_TECH: "assets/images/diseases/iron_chlorosis.jpg",
    CATEGORY_PEST: "assets/images/diseases/late_blight.jpg",
    CATEGORY_WEATHER: "assets/images/diseases/downy_mildew.jpg",
}

DEFAULT_RSS_FEEDS: list[dict[str, Any]] = [
    {
        "source": "Báo Nông nghiệp Việt Nam",
        "url": "https://nongnghiep.vn/rss/nong-nghiep.rss",
        "filter_agri": False,
    },
    {
        "source": "VnExpress Khoa học",
        "url": "https://vnexpress.net/rss/khoa-hoc.rss",
        "filter_agri": True,
    },
    {
        "source": "VnExpress Kinh doanh",
        "url": "https://vnexpress.net/rss/kinh-doanh.rss",
        "filter_agri": True,
    },
    {
        "source": "Tuổi Trẻ Kinh doanh",
        "url": "https://tuoitre.vn/rss/kinh-doanh.rss",
        "filter_agri": True,
    },
]

_AGRI_RELEVANCE_KEYWORDS = (
    "nong nghiep",
    "nong san",
    "nong dan",
    "trong trot",
    "cay trong",
    "rau mau",
    "lua gao",
    "ca phe",
    "ho tieu",
    "sau rieng",
    "thanh long",
    "ca chua",
    "dau tay",
    "dua luoi",
    "ot",
    "phan bon",
    "sau benh",
    "dich hai",
    "bao ve thuc vat",
    "thoi tiet",
    "mua vu",
    "nha mang",
    "tuoi nho giot",
    "thuy canh",
    "vietgap",
    "huu co",
    "xuat khau nong san",
    "khuyen nong",
    "chan nuoi",
    "thuy san",
    "vu dong xuan",
    "vu he thu",
)

_CATEGORY_KEYWORDS: list[tuple[str, tuple[str, ...]]] = [
    (
        CATEGORY_PEST,
        (
            "dich hai",
            "sau benh",
            "benh hai",
            "nam benh",
            "moc suong",
            "suong mai",
            "phan trang",
            "moc xam",
            "than thu",
            "dao on",
            "ray nau",
            "bo tri",
            "nhen do",
            "vi khuan",
            "thoi re",
            "thoi than",
            "dom la",
            "heo xanh",
            "tuyen trung",
            "bung phat",
            "canh bao dich",
            "bao ve thuc vat",
            "thuoc bvtv",
            "sau keo",
            "sau duc than",
            "virus",
        ),
    ),
    (
        CATEGORY_PRICE,
        (
            "gia nong san",
            "gia thu mua",
            "gia ca phe",
            "gia lua",
            "gia gao",
            "gia tieu",
            "gia sau rieng",
            "gia rau",
            "gia ca chua",
            "gia ot",
            "thi truong",
            "xuat khau",
            "nhap khau",
            "thuong lai",
            "tang gia",
            "giam gia",
            "tieu thu",
            "dong/kg",
            "d/kg",
            "kim ngach",
            "bao tieu",
            "don hang",
            "gia ban",
        ),
    ),
    (
        CATEGORY_WEATHER,
        (
            "thoi tiet",
            "mua vu",
            "khong khi lanh",
            "mua lon",
            "mua trai mua",
            "bao so",
            "ap thap",
            "han han",
            "xam nhap man",
            "nang nong",
            "nang hanh",
            "suong muoi",
            "ret dam",
            "ret hai",
            "ngap ung",
            "lu lut",
            "lich thoi vu",
            "gieo trong",
            "vu tet",
            "vu dong xuan",
            "vu he thu",
            "khi tuong",
            "thuy van",
            "du bao",
            "el nino",
            "la nina",
        ),
    ),
    (
        CATEGORY_TECH,
        (
            "ky thuat",
            "cong nghe",
            "tuoi nho giot",
            "nha mang",
            "nha luoi",
            "thuy canh",
            "huu co",
            "vi sinh",
            "trichoderma",
            "phan bon",
            "vi luong",
            "luan canh",
            "xen canh",
            "giong moi",
            "vietgap",
            "globalgap",
            "canh tac",
            "cam bien",
            "iot",
            "cai tao dat",
            "u phan",
            "mo hinh",
            "ph",
            "ec",
        ),
    ),
]

_TAG_KEYWORDS: list[tuple[str, str]] = [
    ("ca chua", "Cà chua"),
    ("dau tay", "Dâu tây"),
    ("dua luoi", "Dưa lưới"),
    ("ca phe", "Cà phê"),
    ("sau rieng", "Sầu riêng"),
    ("lua", "Lúa gạo"),
    ("rau", "Rau màu"),
    ("ot", "Ớt"),
    ("phan bon", "Phân bón"),
    ("tuoi nho giot", "Tưới nhỏ giọt"),
    ("nha mang", "Nhà màng"),
    ("vietgap", "VietGAP"),
    ("huu co", "Hữu cơ"),
    ("xuat khau", "Xuất khẩu"),
    ("moc suong", "Mốc sương"),
    ("dich hai", "Dịch hại"),
    ("thoi tiet", "Thời tiết"),
    ("khong khi lanh", "Không khí lạnh"),
]

_SCRIPT_STYLE_RE = re.compile(
    r"<(script|style)\b[^>]*>.*?</\1>", re.IGNORECASE | re.DOTALL
)
_BLOCK_BREAK_RE = re.compile(r"</?(?:p|br|div|li|tr|h[1-6])\b[^>]*>", re.IGNORECASE)
_HTML_TAG_RE = re.compile(r"<[^>]+>")
_MULTI_SPACE_RE = re.compile(r"[ \t\r\f\v]+")
_MULTI_NEWLINE_RE = re.compile(r"\n{3,}")

_CACHE_LOCK = threading.Lock()
_MEMORY_CACHE: dict[str, dict[str, Any]] = {}


def _strip_accents_lower(text: str) -> str:
    if not text:
        return ""
    decomposed = unicodedata.normalize("NFD", text.lower())
    cleaned = "".join(ch for ch in decomposed if unicodedata.category(ch) != "Mn")
    return cleaned.replace("đ", "d").replace("Đ", "d")


def strip_html(raw: str) -> str:
    """Loại bỏ thẻ HTML, script/style và giải mã HTML entities thành văn bản sạch."""
    if not raw:
        return ""
    text = html.unescape(raw)
    text = _SCRIPT_STYLE_RE.sub(" ", text)
    text = _BLOCK_BREAK_RE.sub("\n", text)
    text = _HTML_TAG_RE.sub(" ", text)
    text = html.unescape(text)
    lines = [_MULTI_SPACE_RE.sub(" ", line).strip() for line in text.splitlines()]
    joined = "\n".join(line for line in lines if line)
    return _MULTI_NEWLINE_RE.sub("\n\n", joined).strip()


def categorize_news_text(
    title: str,
    summary: str = "",
    raw_categories: list[str] | None = None,
    default_category: str = CATEGORY_TECH,
) -> str:
    """Phân loại bài viết vào 1 trong 4 danh mục nông nghiệp tiếng Việt."""
    parts = [title, summary]
    if raw_categories:
        parts.extend(raw_categories)
    norm_title = _strip_accents_lower(title)
    norm_all = _strip_accents_lower(" ".join(parts))

    best_category = default_category if default_category in VALID_CATEGORIES else CATEGORY_TECH
    best_score = 0
    for category, keywords in _CATEGORY_KEYWORDS:
        score = 0
        for kw in keywords:
            if kw in norm_title:
                score += 3
            elif kw in norm_all:
                score += 1
        if score > best_score:
            best_score = score
            best_category = category
    return best_category


def _is_agri_relevant(title: str, summary: str, raw_categories: list[str]) -> bool:
    norm = _strip_accents_lower(" ".join([title, summary, *raw_categories]))
    return any(kw in norm for kw in _AGRI_RELEVANCE_KEYWORDS)


def _parse_date_to_iso(raw_date: str | None, fallback_date: str) -> str:
    if not raw_date:
        return fallback_date
    cleaned = raw_date.strip()
    if not cleaned:
        return fallback_date

    # 1. ISO-8601 (Atom <published>/<updated> hoặc YYYY-MM-DD...)
    iso_match = re.match(r"^(\d{4}-\d{2}-\d{2})", cleaned)
    if iso_match:
        return iso_match.group(1)

    # 2. RFC 2822 (RSS <pubDate>)
    try:
        dt = email.utils.parsedate_to_datetime(cleaned)
        if dt is not None:
            return dt.date().isoformat()
    except (TypeError, ValueError, IndexError):
        pass

    # 3. Các định dạng phổ biến dd/mm/yyyy
    for fmt in ("%d/%m/%Y", "%d-%m-%Y", "%Y/%m/%d"):
        try:
            return datetime.strptime(cleaned[:10], fmt).date().isoformat()
        except ValueError:
            continue

    return fallback_date


def _local_tag(tag: str) -> str:
    if "}" in tag:
        return tag.rsplit("}", 1)[-1].lower()
    return tag.lower()


def _child_text(elem: ET.Element, *names: str) -> str:
    wanted = {n.lower() for n in names}
    for child in elem:
        if _local_tag(child.tag) in wanted:
            text = "".join(child.itertext()).strip()
            if text:
                return text
    return ""


def _extract_entry_link(elem: ET.Element) -> str:
    # RSS <link>text</link> hoặc Atom <link rel="alternate" href="..."/>
    fallback_href = ""
    for child in elem:
        if _local_tag(child.tag) != "link":
            continue
        href = (child.attrib.get("href") or "").strip()
        rel = (child.attrib.get("rel") or "").strip().lower()
        if href:
            if rel in ("", "alternate"):
                return href
            if not fallback_href:
                fallback_href = href
        text = (child.text or "").strip()
        if text:
            return text
    if fallback_href:
        return fallback_href
    guid = _child_text(elem, "guid", "id")
    if guid.startswith(("http://", "https://")):
        return guid
    return ""


def _extract_categories(elem: ET.Element) -> list[str]:
    cats: list[str] = []
    for child in elem:
        if _local_tag(child.tag) != "category":
            continue
        label = (child.attrib.get("term") or child.attrib.get("label") or child.text or "").strip()
        clean = strip_html(label)
        if clean and clean not in cats:
            cats.append(clean)
    return cats


def _build_tags(
    category: str,
    raw_categories: list[str],
    title: str,
    summary: str,
) -> list[str]:
    tags: list[str] = [category]
    seen = {_strip_accents_lower(category)}

    for raw in raw_categories:
        short = raw.strip()
        if not short or len(short) > 28:
            continue
        key = _strip_accents_lower(short)
        if key not in seen:
            seen.add(key)
            tags.append(short)

    norm = _strip_accents_lower(f"{title} {summary}")
    for kw, label in _TAG_KEYWORDS:
        if len(tags) >= 4:
            break
        key = _strip_accents_lower(label)
        if kw in norm and key not in seen:
            seen.add(key)
            tags.append(label)

    return tags[:4]


def _make_summary(text: str, title: str) -> str:
    flat = _MULTI_SPACE_RE.sub(" ", text.replace("\n", " ")).strip()
    if not flat:
        return title
    if len(flat) <= 220:
        return flat
    cut = flat[:217].rsplit(" ", 1)[0].strip()
    return f"{cut or flat[:217]}..."


def _make_content(raw_content: str, summary: str, title: str, source: str, url: str) -> str:
    body = raw_content.strip() or summary.strip() or title.strip()
    if len(body) < 160 and summary and summary not in body:
        body = f"{summary}\n\n{body}"
    if url:
        body = f"{body}\n\nNguồn tin chính thống: {source} ({url})"
    return body


def _estimate_read_minutes(text: str) -> int:
    words = len(text.split())
    return max(2, min(6, (words // 140) + 2))


def parse_rss_xml(
    xml_text: str,
    *,
    source: str = "Bản tin Nông nghiệp",
    default_category: str = CATEGORY_TECH,
    filter_agri: bool = False,
    fallback_date: str | None = None,
    max_items: int = 20,
) -> list[dict[str, Any]]:
    """
    Phân tích chuỗi XML chuẩn RSS 2.0 (`<item>`) hoặc Atom (`<entry>`) thành danh sách bài báo sạch.
    Không ném ngoại lệ ra ngoài nếu XML lỗi — trả danh sách rỗng.
    """
    if not xml_text or not xml_text.strip():
        return []

    today_str = fallback_date or date.today().isoformat()
    try:
        root = ET.fromstring(xml_text.strip())
    except ET.ParseError:
        return []

    # Xác định tên nguồn từ feed nếu caller để mặc định
    feed_source = source.strip() or "Bản tin Nông nghiệp"
    if feed_source == "Bản tin Nông nghiệp":
        channel = None
        if _local_tag(root.tag) == "rss":
            for child in root:
                if _local_tag(child.tag) == "channel":
                    channel = child
                    break
        feed_title = strip_html(_child_text(channel if channel is not None else root, "title"))
        if feed_title:
            feed_source = feed_title

    nodes: list[ET.Element] = []
    for elem in root.iter():
        tag = _local_tag(elem.tag)
        if tag in ("item", "entry"):
            nodes.append(elem)

    items: list[dict[str, Any]] = []
    seen_keys: set[str] = set()

    for node in nodes:
        if len(items) >= max_items:
            break

        raw_title = _child_text(node, "title")
        title = strip_html(raw_title).replace("\n", " ").strip()
        if not title:
            continue

        url = _extract_entry_link(node)
        raw_desc = _child_text(node, "description", "summary")
        raw_encoded = _child_text(node, "encoded", "content")
        clean_desc = strip_html(raw_desc)
        clean_encoded = strip_html(raw_encoded)
        raw_categories = _extract_categories(node)

        if filter_agri and not _is_agri_relevant(title, clean_desc or clean_encoded, raw_categories):
            continue

        dedupe_key = (url or _strip_accents_lower(title)).strip().lower()
        if dedupe_key in seen_keys:
            continue
        seen_keys.add(dedupe_key)

        summary = _make_summary(clean_desc or clean_encoded, title)
        content = _make_content(clean_encoded or clean_desc, summary, title, feed_source, url)
        pub_raw = _child_text(node, "pubDate", "published", "updated", "date")
        published_date = _parse_date_to_iso(pub_raw, today_str)
        category = categorize_news_text(
            title,
            summary,
            raw_categories=raw_categories,
            default_category=default_category,
        )
        tags = _build_tags(category, raw_categories, title, summary)
        stable_hash = hashlib.sha1(f"{feed_source}|{url or title}".encode("utf-8")).hexdigest()[:12]

        items.append(
            {
                "id": f"rss_{stable_hash}",
                "title": title,
                "summary": summary,
                "content": content,
                "category": category,
                "source": feed_source,
                "publishedAt": published_date,
                "publishedDate": published_date,
                "url": url,
                "readMinutes": _estimate_read_minutes(content),
                "localImageAsset": CATEGORY_DEFAULT_ASSETS.get(
                    category, CATEGORY_DEFAULT_ASSETS[CATEGORY_TECH]
                ),
                "tags": tags,
                "isFeatured": False,
                "isLiveRss": True,
            }
        )

    return items


def _load_preset_news(preset_path: Path) -> list[dict[str, Any]]:
    if not preset_path.is_file():
        return []
    try:
        data = json.loads(preset_path.read_text(encoding="utf-8"))
        raw = data.get("items", []) if isinstance(data, dict) else []
    except (OSError, json.JSONDecodeError):
        return []

    normalized: list[dict[str, Any]] = []
    for entry in raw:
        if not isinstance(entry, dict):
            continue
        item = copy.deepcopy(entry)
        pub = str(item.get("publishedAt") or item.get("publishedDate") or "").strip()
        if pub:
            item.setdefault("publishedAt", pub)
            item.setdefault("publishedDate", pub)
        item.setdefault("url", "")
        normalized.append(item)
    return normalized


def _default_fetch_url(url: str, timeout: float = DEFAULT_TIMEOUT_SECONDS) -> str:
    req = urllib.request.Request(
        url,
        headers={
            "User-Agent": "AgroLibraryBot/1.0 (+https://mamxanh.local; RSS Reader)",
            "Accept": "application/rss+xml, application/atom+xml, application/xml, text/xml;q=0.9, */*;q=0.8",
        },
        method="GET",
    )
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        raw_bytes = resp.read()
    for encoding in ("utf-8", "utf-8-sig", "latin-1"):
        try:
            return raw_bytes.decode(encoding)
        except UnicodeDecodeError:
            continue
    return raw_bytes.decode("utf-8", errors="replace")


def _invoke_fetcher(fetcher: Callable[..., str], url: str, timeout: float) -> str:
    try:
        sig = inspect.signature(fetcher)
        params = [
            p
            for p in sig.parameters.values()
            if p.kind in (p.POSITIONAL_ONLY, p.POSITIONAL_OR_KEYWORD)
        ]
        has_varargs = any(p.kind == p.VAR_POSITIONAL for p in sig.parameters.values())
        if has_varargs or len(params) >= 2:
            return fetcher(url, timeout)
        return fetcher(url)
    except (TypeError, ValueError):
        return fetcher(url, timeout)


def _read_disk_cache(cache_path: Path, expected_date: str) -> dict[str, Any] | None:
    if not cache_path.is_file():
        return None
    try:
        payload = json.loads(cache_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return None
    if not isinstance(payload, dict):
        return None
    if payload.get("cachedDate") != expected_date:
        return None
    if payload.get("sourceMode") != "rss_live":
        return None
    items = payload.get("items")
    if not isinstance(items, list) or not items:
        return None
    return payload


def _write_disk_cache(cache_path: Path, payload: dict[str, Any]) -> None:
    try:
        cache_path.parent.mkdir(parents=True, exist_ok=True)
        tmp_path = cache_path.with_suffix(cache_path.suffix + ".tmp")
        tmp_path.write_text(
            json.dumps(payload, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )
        os.replace(tmp_path, cache_path)
    except OSError:
        # Không làm lỗi endpoint nếu thư mục cache chỉ đọc
        pass


def clear_news_cache() -> None:
    """Xóa bộ nhớ đệm RSS trong RAM (hữu ích cho unit test)."""
    with _CACHE_LOCK:
        _MEMORY_CACHE.clear()


def _merge_live_and_presets(
    live_items: list[dict[str, Any]],
    preset_items: list[dict[str, Any]],
) -> tuple[list[dict[str, Any]], int, int]:
    merged: list[dict[str, Any]] = []
    seen_ids: set[str] = set()
    seen_titles: set[str] = set()
    live_count = 0
    preset_count = 0

    for item in live_items:
        norm_title = _strip_accents_lower(str(item.get("title", "")))
        item_id = str(item.get("id", ""))
        if not item_id or item_id in seen_ids or (norm_title and norm_title in seen_titles):
            continue
        seen_ids.add(item_id)
        if norm_title:
            seen_titles.add(norm_title)
        copy_item = copy.deepcopy(item)
        if live_count == 0:
            copy_item["isFeatured"] = True
        merged.append(copy_item)
        live_count += 1

    for item in preset_items:
        norm_title = _strip_accents_lower(str(item.get("title", "")))
        item_id = str(item.get("id", ""))
        if not item_id or item_id in seen_ids or (norm_title and norm_title in seen_titles):
            continue
        seen_ids.add(item_id)
        if norm_title:
            seen_titles.add(norm_title)
        merged.append(copy.deepcopy(item))
        preset_count += 1

    return merged, live_count, preset_count


def fetch_daily_news(
    preset_path: str | Path | None = None,
    cache_path: str | Path | None = None,
    allow_network: bool = True,
    force_refresh: bool = False,
    fetcher: Callable[..., str] | None = None,
    *,
    today: date | str | None = None,
    feeds: list[dict[str, Any]] | None = None,
    timeout: float = DEFAULT_TIMEOUT_SECONDS,
) -> dict[str, Any]:
    """
    Lấy danh sách tin tức nông nghiệp theo cơ chế daily cache + fallback ngoại tuyến.

    Trả về:
        {
            "items": [...],
            "sourceMode": "rss_live" | "preset_fallback",
            "cachedDate": "YYYY-MM-DD",
            "liveCount": N,
            "presetCount": M,
        }
    """
    resolved_preset = Path(preset_path) if preset_path is not None else DEFAULT_PRESET_PATH
    resolved_cache = Path(cache_path) if cache_path is not None else DEFAULT_CACHE_PATH
    today_str = (
        today.isoformat()
        if isinstance(today, date)
        else (str(today).strip() if today else date.today().isoformat())
    )
    presets = _load_preset_news(resolved_preset)

    if not allow_network:
        return {
            "items": copy.deepcopy(presets),
            "sourceMode": "preset_fallback",
            "cachedDate": today_str,
            "liveCount": 0,
            "presetCount": len(presets),
        }

    cache_key = f"{resolved_cache.resolve()}|{resolved_preset.resolve()}"

    with _CACHE_LOCK:
        if not force_refresh:
            mem_entry = _MEMORY_CACHE.get(cache_key)
            if (
                mem_entry is not None
                and mem_entry.get("cachedDate") == today_str
                and mem_entry.get("sourceMode") == "rss_live"
            ):
                return copy.deepcopy(mem_entry)

            disk_entry = _read_disk_cache(resolved_cache, today_str)
            if disk_entry is not None:
                _MEMORY_CACHE[cache_key] = copy.deepcopy(disk_entry)
                return copy.deepcopy(disk_entry)

        active_fetcher = fetcher or _default_fetch_url
        active_feeds = feeds if feeds is not None else DEFAULT_RSS_FEEDS
        live_items: list[dict[str, Any]] = []

        for feed in active_feeds:
            url = str(feed.get("url") or "").strip()
            if not url:
                continue
            source_name = str(feed.get("source") or "Bản tin Nông nghiệp").strip()
            filter_agri = bool(feed.get("filter_agri", False))
            try:
                xml_payload = _invoke_fetcher(active_fetcher, url, timeout)
            except (urllib.error.URLError, TimeoutError, OSError, ValueError):
                continue
            except Exception:
                continue

            parsed = parse_rss_xml(
                xml_payload,
                source=source_name,
                filter_agri=filter_agri,
                fallback_date=today_str,
                max_items=8,
            )
            live_items.extend(parsed)

        if live_items:
            live_items.sort(
                key=lambda item: str(item.get("publishedAt") or ""),
                reverse=True,
            )
            live_items = live_items[:MAX_LIVE_ITEMS]
            merged, live_count, preset_count = _merge_live_and_presets(live_items, presets)
            result = {
                "items": merged,
                "sourceMode": "rss_live",
                "cachedDate": today_str,
                "liveCount": live_count,
                "presetCount": preset_count,
            }
            _MEMORY_CACHE[cache_key] = copy.deepcopy(result)
            _write_disk_cache(resolved_cache, result)
            return copy.deepcopy(result)

    return {
        "items": copy.deepcopy(presets),
        "sourceMode": "preset_fallback",
        "cachedDate": today_str,
        "liveCount": 0,
        "presetCount": len(presets),
    }
