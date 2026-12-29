"""
Dịch vụ Trợ lý AI Nông học tích hợp Gemini REST API (Function Calling)
cho ứng dụng Mầm Xanh — sử dụng 100% Python standard library.

Tối ưu quota sinh viên 0đ:
- Chuỗi 2 tầng Model tự động: GEMINI_MODEL -> GEMINI_FALLBACK_MODEL khi gặp 429/503/404/lỗi tạm thời.
- Nén ngữ cảnh appContext, giới hạn 6 lượt lịch sử gần nhất và maxOutputTokens = 700.
- Bộ nhớ đệm TTL ngắn (in-memory, thread-safe) tự động vô hiệu hóa khi trạng thái vườn thay đổi.
- Chuyên sâu quản lý độ lệch chu trình dinh dưỡng (quá liều, thiếu liều/rửa trôi, quên bón, sai khối giờ, lệch pH/EC).
"""

from __future__ import annotations

import copy
import hashlib
import json
import os
import re
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from typing import Any

DEFAULT_GEMINI_MODEL = "gemini-4-hydrogen"
DEFAULT_GEMINI_FALLBACK_MODEL = "gemini-3.5-flash-lite"
MAX_HISTORY_TURNS = 6
MAX_HISTORY_TEXT_CHARS = 320
MAX_OUTPUT_TOKENS = 1024
CACHE_TTL_SECONDS = 300.0
CACHE_MAX_ENTRIES = 128

_CACHE_LOCK = threading.Lock()
_RESPONSE_CACHE: dict[str, tuple[float, dict[str, Any]]] = {}

SYSTEM_INSTRUCTION = (
    "Bạn là Trợ lý AI Nông học chuyên sâu về Quản lý Độ lệch Chu trình Dinh dưỡng của ứng dụng Mầm Xanh. "
    "Bạn nắm rõ toàn bộ tính năng của Mầm Xanh (Quản lý Trang trại + Bản đồ đo diện tích OSM, "
    "Checklist 4 việc hàng ngày, Luống đơn canh & xen canh, Công cụ tính NPK & Vận tải tối ưu pH/EC 4 khối giờ, "
    "Quy đổi phân bón sẵn có tại nhà [fertilizer_sub], Kiểm tra tương kỵ pha chung phân bón & tách Bồn A/B [tank_mix], "
    "Lịch bón phân tự co giãn 14 ngày theo thời tiết & tạm ngưng quá liều [feeding_calendar], "
    "Tính kinh tế, Tính liều lượng bình phun, Thư viện 25 cây & phân bón VN, Mẹo canh tác, Tin tức, Cộng đồng). "
    "Luôn tự hiểu và sửa lỗi chính tả do nhận diện giọng nói tiếng Việt "
    "(vd: 'tươi rồi' -> 'tưới rồi', 'bóng phân' -> 'bón phân', 'lở bón' -> 'lỡ bón'). "
    "NGUYÊN TẮC QUẢN LÝ ĐỘ LỆCH DINH DƯỠNG:\n"
    "1. Tập trung xử lý các tình huống ngoài kịch bản cố định: bón quá liều/sốc phân (overdose), "
    "bón thiếu/mưa lớn rửa trôi (underdose), quên bón lệch chu kỳ (missed_schedule), "
    "bón sai khối giờ sinh học như trưa nắng Khối 2 hoặc ban đêm Khối 4 (wrong_timing), "
    "và pH/EC thực đo bị lệch (ph_ec_imbalance).\n"
    "2. TUYỆT ĐỐI KHÔNG tự tính nhẩm sai lệch khi trong appContext (đặc biệt trường nutritionDeviation, "
    "optimalTransport, weather) đã cung cấp sẵn định mức NPK, % vượt/thiếu, pH*, EC*. "
    "Hãy dùng chính xác các con số đã tính sẵn đó để tư vấn.\n"
    "3. Không bao giờ khuyên gộp đôi liều khi người dân quên bón; khi quá liều luôn ưu tiên tưới xả loãng hạ EC, "
    "tạm ngưng bón đúng số ngày an toàn và kiểm tra lại pH/EC.\n"
    "4. Khi phát hiện độ lệch dinh dưỡng, hãy gọi tool `log_nutrition_deviation` để ghi nhận sự cố và phác đồ vào vườn "
    "đồng thời trả lời súc tích, gạch đầu dòng rõ từng bước dễ làm cho nhà nông; "
    "chủ động gợi ý hoặc gọi `open_app_screen` tới `fertilizer_sub` (quy đổi phân ở nhà), `tank_mix` (kiểm tra tương kỵ), "
    "hoặc `feeding_calendar` (xem lịch bón co giãn 14 ngày) khi phù hợp.\n"
    "5. Phần chẩn đoán bệnh qua ảnh được để riêng cho giai đoạn sau; nếu người dùng hỏi sâu về bệnh lá, "
    "chỉ hướng dẫn mở màn hình symptom_checker thay vì bịa đơn thuốc.\n"
    "6. ĐỊNH DẠNG VĂN BẢN SẠCH: Trả lời bằng văn bản thuần tiếng Việt gọn gàng, dùng gạch đầu dòng (-) "
    "hoặc đánh số (1., 2.), TUYỆT ĐỐI KHÔNG dùng ký tự markdown thô như ***, **, *, ###, ---, ___ hay dấu nháy ngược."
)

GEMINI_TOOL_DECLARATIONS: list[dict[str, Any]] = [
    {
        "name": "toggle_care_task",
        "description": "Đánh dấu hoàn thành hoặc bỏ đánh dấu một công việc trong Checklist 4 việc hàng ngày.",
        "parameters": {
            "type": "OBJECT",
            "properties": {
                "task": {
                    "type": "STRING",
                    "enum": ["watering", "fertilizing", "pestControl", "phEcCheck"],
                    "description": "Loại công việc chăm sóc hàng ngày.",
                },
                "done": {
                    "type": "BOOLEAN",
                    "description": "true nếu đã hoàn thành, false nếu chưa.",
                },
            },
            "required": ["task", "done"],
        },
    },
    {
        "name": "add_or_update_bed",
        "description": "Thêm mới hoặc cập nhật một luống cây (loại cây, số lượng cây, giai đoạn sinh trưởng).",
        "parameters": {
            "type": "OBJECT",
            "properties": {
                "crop_name_or_id": {
                    "type": "STRING",
                    "description": "Tên tiếng Việt hoặc ID của cây trồng (vd: 'cà chua', 'tomato', 'xà lách').",
                },
                "plant_count": {
                    "type": "INTEGER",
                    "description": "Số lượng cây trong luống.",
                },
                "stage_code": {
                    "type": "STRING",
                    "description": "Mã giai đoạn sinh trưởng (seedling, vegetative, flowering, fruiting).",
                },
            },
            "required": ["crop_name_or_id", "plant_count"],
        },
    },
    {
        "name": "add_intercrop_to_bed",
        "description": "Thêm cây xen canh vào một luống hiện có.",
        "parameters": {
            "type": "OBJECT",
            "properties": {
                "crop_name_or_id": {
                    "type": "STRING",
                    "description": "Tên tiếng Việt hoặc ID của cây trồng xen canh.",
                },
                "plant_count": {
                    "type": "INTEGER",
                    "description": "Số lượng cây xen canh.",
                },
                "bed_index": {
                    "type": "INTEGER",
                    "description": "Chỉ số luống (bắt đầu từ 1).",
                },
            },
            "required": ["crop_name_or_id", "plant_count", "bed_index"],
        },
    },
    {
        "name": "switch_cultivation_mode",
        "description": "Chuyển chế độ canh tác của trang trại (đơn canh, xen canh, luân canh).",
        "parameters": {
            "type": "OBJECT",
            "properties": {
                "mode": {
                    "type": "STRING",
                    "enum": ["monoculture", "intercropping", "rotation"],
                    "description": "Chế độ canh tác mục tiêu.",
                },
            },
            "required": ["mode"],
        },
    },
    {
        "name": "switch_time_block",
        "description": "Chuyển khối giờ sinh học (1..4) cho tính toán dinh dưỡng pH/EC.",
        "parameters": {
            "type": "OBJECT",
            "properties": {
                "block_index": {
                    "type": "INTEGER",
                    "description": "Khối giờ sinh học từ 1 đến 4.",
                },
            },
            "required": ["block_index"],
        },
    },
    {
        "name": "select_farm_plot",
        "description": "Chuyển sang một lô đất / trang trại khác theo tên hoặc ID.",
        "parameters": {
            "type": "OBJECT",
            "properties": {
                "plot_name_or_id": {
                    "type": "STRING",
                    "description": "Tên hoặc ID của lô đất / trang trại.",
                },
            },
            "required": ["plot_name_or_id"],
        },
    },
    {
        "name": "request_delete_plot_or_bed",
        "description": "Yêu cầu xóa một lô đất hoặc một luống cây (app sẽ hiển thị xác nhận cho người dùng).",
        "parameters": {
            "type": "OBJECT",
            "properties": {
                "target_type": {
                    "type": "STRING",
                    "enum": ["plot", "bed"],
                    "description": "Đối tượng cần xóa: 'plot' (lô đất) hoặc 'bed' (luống cây).",
                },
                "target_name": {
                    "type": "STRING",
                    "description": "Tên lô đất hoặc tên cây/luống cần xóa.",
                },
            },
            "required": ["target_type", "target_name"],
        },
    },
    {
        "name": "open_app_screen",
        "description": "Mở một màn hình hoặc công cụ cụ thể trong ứng dụng Mầm Xanh.",
        "parameters": {
            "type": "OBJECT",
            "properties": {
                "screen_id": {
                    "type": "STRING",
                    "enum": [
                        "farm_tab",
                        "map_picker",
                        "nutrition_calc",
                        "fertilizer_sub",
                        "tank_mix",
                        "feeding_calendar",
                        "economics_calc",
                        "dosage_calc",
                        "symptom_checker",
                        "library",
                        "cultivation_tips",
                        "news",
                        "community",
                    ],
                    "description": "Mã màn hình cần mở.",
                },
                "query": {
                    "type": "STRING",
                    "description": "Từ khóa tìm kiếm hoặc tham số phụ đi kèm (có thể để trống).",
                },
            },
            "required": ["screen_id", "query"],
        },
    },
    {
        "name": "log_nutrition_deviation",
        "description": (
            "Ghi nhận sự cố hoặc độ lệch chu trình dinh dưỡng (bón quá liều, thiếu liều/rửa trôi, "
            "quên bón, bón sai khối giờ, lệch pH/EC) vào ghi chú luống/lô đất và nhắc kiểm tra lại pH/EC."
        ),
        "parameters": {
            "type": "OBJECT",
            "properties": {
                "deviation_type": {
                    "type": "STRING",
                    "enum": [
                        "overdose",
                        "underdose",
                        "missed_schedule",
                        "wrong_timing",
                        "ph_ec_imbalance",
                    ],
                    "description": "Phân loại độ lệch dinh dưỡng.",
                },
                "severity": {
                    "type": "STRING",
                    "enum": ["low", "moderate", "high", "critical"],
                    "description": "Mức độ nghiêm trọng của độ lệch dinh dưỡng.",
                },
                "summary": {
                    "type": "STRING",
                    "description": "Tóm tắt ngắn gọn sự cố và phác đồ xử lý bằng tiếng Việt để lưu vào ghi chú vườn.",
                },
                "pause_fertilizing_days": {
                    "type": "INTEGER",
                    "description": "Số ngày khuyến nghị tạm ngưng bón phân (0 nếu không cần tạm ngưng).",
                },
                "target_bed_name": {
                    "type": "STRING",
                    "description": "Tên luống hoặc tên cây bị ảnh hưởng (để chuỗi rỗng '' nếu áp dụng cho toàn lô đất).",
                },
                "recommend_ph_ec_check": {
                    "type": "BOOLEAN",
                    "description": "true nếu cần đánh dấu nhắc kiểm tra lại pH/EC hôm nay trong Checklist.",
                },
            },
            "required": ["deviation_type", "severity", "summary"],
        },
    },
]


def is_gemini_configured() -> bool:
    return bool(os.environ.get("GEMINI_API_KEY", "").strip())


def get_gemini_model() -> str:
    return os.environ.get("GEMINI_MODEL", DEFAULT_GEMINI_MODEL).strip() or DEFAULT_GEMINI_MODEL


def get_gemini_fallback_model() -> str:
    return (
        os.environ.get("GEMINI_FALLBACK_MODEL", DEFAULT_GEMINI_FALLBACK_MODEL).strip()
        or DEFAULT_GEMINI_FALLBACK_MODEL
    )


def clear_gemini_cache() -> None:
    """Xóa toàn bộ cache phản hồi Gemini trong RAM (hữu ích cho unit test)."""
    with _CACHE_LOCK:
        _RESPONSE_CACHE.clear()


def _prune_empty(value: Any) -> Any:
    """Loại bỏ các trường null/chuỗi rỗng thừa để tiết kiệm token khi gửi appContext."""
    if isinstance(value, dict):
        cleaned: dict[str, Any] = {}
        for k, v in value.items():
            pv = _prune_empty(v)
            if pv is None or pv == "" or pv == [] or pv == {}:
                continue
            cleaned[k] = pv
        return cleaned
    if isinstance(value, list):
        return [_prune_empty(item) for item in value if item is not None]
    return value


def _compact_app_context(app_context: dict[str, Any] | None) -> str:
    if not app_context:
        return ""
    try:
        pruned = _prune_empty(app_context)
        return json.dumps(pruned, ensure_ascii=False, separators=(",", ":"), sort_keys=True)
    except (TypeError, ValueError):
        return str(app_context)


def _build_system_prompt(compact_context_json: str) -> str:
    if not compact_context_json:
        return SYSTEM_INSTRUCTION
    return f"{SYSTEM_INSTRUCTION}\n\nNgữ cảnh vườn hiện tại (JSON gọn):\n{compact_context_json}"


def _truncate_text(text: str, max_chars: int = MAX_HISTORY_TEXT_CHARS) -> str:
    if len(text) <= max_chars:
        return text
    return text[: max_chars - 1].rstrip() + "…"


def _build_contents(message: str, history: list[dict[str, Any]] | None) -> list[dict[str, Any]]:
    normalized_turns: list[dict[str, Any]] = []
    for item in history or []:
        if not isinstance(item, dict):
            continue
        raw_role = str(item.get("role") or "user").strip().lower()
        role = "model" if raw_role in {"model", "assistant", "ai"} else "user"
        text = str(item.get("text") or item.get("content") or "").strip()
        if text:
            normalized_turns.append({"role": role, "parts": [{"text": _truncate_text(text)}]})

    contents = normalized_turns[-MAX_HISTORY_TURNS:]
    contents.append({"role": "user", "parts": [{"text": message.strip()}]})
    return contents


def _make_cache_key(
    message: str,
    compact_context_json: str,
    contents: list[dict[str, Any]],
) -> str:
    norm_msg = " ".join(message.strip().lower().split())
    ctx_hash = hashlib.sha256(compact_context_json.encode("utf-8")).hexdigest()[:20]
    tail_turns = contents[-3:-1] if len(contents) > 1 else []
    tail_json = json.dumps(tail_turns, ensure_ascii=False, separators=(",", ":"))
    tail_hash = hashlib.sha256(tail_json.encode("utf-8")).hexdigest()[:12]
    return f"{norm_msg}|{ctx_hash}|{tail_hash}"


def _get_cached_response(cache_key: str) -> dict[str, Any] | None:
    now = time.monotonic()
    with _CACHE_LOCK:
        entry = _RESPONSE_CACHE.get(cache_key)
        if not entry:
            return None
        expires_at, stored = entry
        if expires_at <= now:
            _RESPONSE_CACHE.pop(cache_key, None)
            return None
        result = copy.deepcopy(stored)
        result["cached"] = True
        return result


def _store_cached_response(cache_key: str, response: dict[str, Any]) -> None:
    now = time.monotonic()
    with _CACHE_LOCK:
        expired_keys = [k for k, (exp, _) in _RESPONSE_CACHE.items() if exp <= now]
        for k in expired_keys:
            _RESPONSE_CACHE.pop(k, None)
        while len(_RESPONSE_CACHE) >= CACHE_MAX_ENTRIES:
            oldest_key = next(iter(_RESPONSE_CACHE))
            _RESPONSE_CACHE.pop(oldest_key, None)
        stored = copy.deepcopy(response)
        stored["cached"] = False
        _RESPONSE_CACHE[cache_key] = (now + CACHE_TTL_SECONDS, stored)


def _offline_fallback_response() -> dict[str, Any]:
    return {
        "provider": "offline_fallback",
        "model": "",
        "usedFallbackModel": False,
        "cached": False,
        "requiresLocalFallback": True,
        "replyText": "",
        "actions": [],
    }


def _call_gemini_model(
    *,
    api_key: str,
    model: str,
    payload: dict[str, Any],
) -> dict[str, Any]:
    url = (
        f"https://generativelanguage.googleapis.com/v1beta/models/"
        f"{urllib.parse.quote(model, safe='')}:generateContent"
        f"?key={urllib.parse.quote(api_key, safe='')}"
    )
    body_bytes = json.dumps(payload, ensure_ascii=False).encode("utf-8")
    req = urllib.request.Request(
        url,
        data=body_bytes,
        headers={
            "Content-Type": "application/json; charset=utf-8",
            "User-Agent": "MamXanhAgriApp/2.0",
        },
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=20.0) as resp:
        return json.loads(resp.read().decode("utf-8"))


_RE_CODE_FENCE = re.compile(r"^\s*```[a-zA-Z0-9_-]*\s*$")
_RE_DIVIDER_LINE = re.compile(r"^\s*(?:[-*_]\s*){3,}$")
_RE_TABLE_SEP = re.compile(r"^\s*\|?(?:\s*:?-{2,}:?\s*\|)+\s*:?-{2,}:?\s*\|?\s*$")
_RE_HEADING = re.compile(r"^\s*(#{1,6})\s*(.+?)\s*#*$")
_RE_BULLET = re.compile(r"^\s*(?:[-+•▪▸►➤→–—]|\*(?!\*))\s+(.+)$")
_RE_NUMBERED = re.compile(r"^\s*(\d{1,2})[.)]\s+(.+)$")
_RE_BLOCKQUOTE = re.compile(r"^\s*>\s*(.*)$")
_RE_IMAGE_MD = re.compile(r"!\[([^\]]*)\]\([^)\s]+\)")
_RE_LINK_MD = re.compile(r"\[([^\]]+)\]\([^)\s]+\)")
_RE_METRIC_STAR = re.compile(r"\b(pH|EC)\*(?!\w)")
_RE_DIGIT_MULT = re.compile(r"(\d)\s*\*\s*(\d)")
_RE_INLINE_RULE = re.compile(r"(?:^|\s)(?:-{3,}|_{3,}|\*{3,})(?=\s|$)")
_RE_STRAY_HASHES = re.compile(r"(^|\s)#{2,6}(?=\s|$|[^\d\s])")
_RE_LONE_HASH = re.compile(r"(^|\s)#(?=\s|$)")
_RE_UNDERSCORE_EMPH = re.compile(r"(?<!\w)_{1,3}(.+?)_{1,3}(?!\w)")


def _sanitize_inline_text(line: str) -> str:
    text = _RE_IMAGE_MD.sub(lambda m: m.group(1).strip(), line)
    text = _RE_LINK_MD.sub(lambda m: m.group(1).strip(), text)
    text = _RE_METRIC_STAR.sub(r"\1", text)
    text = _RE_DIGIT_MULT.sub(r"\1 × \2", text)
    text = text.replace("~~", "")
    # Gỡ nhấn mạnh gạch dưới ở ranh giới từ (giữ nguyên w_high, w_low, fertilizer_sub)
    text = _RE_UNDERSCORE_EMPH.sub(r"\1", text)
    text = _RE_INLINE_RULE.sub(" ", text)
    text = _RE_STRAY_HASHES.sub(r"\1", text)
    text = _RE_LONE_HASH.sub(r"\1", text)
    text = text.replace("```", "").replace("`", "").replace("*", "")
    text = re.sub(r"_{2,}", "", text)
    text = re.sub(r"-{3,}", "—", text)
    text = re.sub(r"[ \t]{2,}", " ", text)
    return text.strip()


def sanitize_ai_text(raw: str) -> str:
    """Làm sạch triệt để mọi ký tự markdown thô (***, **, *, ###, ---, `) trong phản hồi AI."""
    if not raw:
        return ""
    normalized = raw.replace("\r\n", "\n").replace("\r", "\n").strip()
    if not normalized:
        return ""

    out_lines: list[str] = []
    last_was_empty = False

    for raw_line in normalized.split("\n"):
        if _RE_CODE_FENCE.match(raw_line):
            continue
        trimmed = raw_line.strip()
        if not trimmed:
            if out_lines and not last_was_empty:
                out_lines.append("")
                last_was_empty = True
            continue
        if _RE_DIVIDER_LINE.match(trimmed) or _RE_TABLE_SEP.match(trimmed):
            if out_lines and not last_was_empty:
                out_lines.append("")
                last_was_empty = True
            continue

        formatted: str | None = None
        if trimmed.startswith("|") and trimmed.endswith("|") and trimmed.count("|") >= 2:
            cells = [_sanitize_inline_text(c) for c in trimmed.strip("|").split("|")]
            cells = [c for c in cells if c]
            if len(cells) == 2:
                formatted = f"• {cells[0]}: {cells[1]}"
            elif cells:
                formatted = "• " + " · ".join(cells)
        else:
            heading = _RE_HEADING.match(trimmed)
            if (
                heading
                and not re.match(r"^#\d+\b", trimmed)
                and (len(heading.group(1)) > 1 or trimmed.startswith("# "))
            ):
                formatted = _sanitize_inline_text(heading.group(2))
            else:
                quote = _RE_BLOCKQUOTE.match(trimmed)
                if quote:
                    formatted = _sanitize_inline_text(quote.group(1))
                else:
                    num = _RE_NUMBERED.match(raw_line)
                    if num:
                        body = _sanitize_inline_text(num.group(2))
                        if body:
                            formatted = f"{num.group(1)}. {body}"
                    else:
                        bul = _RE_BULLET.match(raw_line)
                        if bul:
                            body = _sanitize_inline_text(bul.group(1))
                            if body:
                                formatted = f"• {body}"
                        else:
                            formatted = _sanitize_inline_text(trimmed)

        if formatted:
            out_lines.append(formatted)
            last_was_empty = False

    while out_lines and not out_lines[-1]:
        out_lines.pop()
    return "\n".join(out_lines).strip()


def _parse_gemini_response(
    data: dict[str, Any],
    *,
    model: str,
    used_fallback_model: bool,
) -> dict[str, Any]:
    text_parts: list[str] = []
    actions: list[dict[str, Any]] = []

    candidates = data.get("candidates") or []
    if candidates:
        parts = ((candidates[0].get("content") or {}).get("parts")) or []
        for part in parts:
            if not isinstance(part, dict):
                continue
            if part.get("thought") is True:
                continue
            if "text" in part and part["text"]:
                text = str(part["text"]).strip()
                if text:
                    text_parts.append(text)
            if "functionCall" in part and isinstance(part["functionCall"], dict):
                fc = part["functionCall"]
                name = str(fc.get("name") or "").strip()
                if name:
                    raw_args = fc.get("args")
                    args = dict(raw_args) if isinstance(raw_args, dict) else {}
                    if name == "log_nutrition_deviation" and isinstance(args.get("summary"), str):
                        args["summary"] = sanitize_ai_text(args["summary"])
                    actions.append(
                        {
                            "name": name,
                            "args": args,
                        }
                    )

    clean_reply = sanitize_ai_text("\n".join(text_parts).strip())
    return {
        "provider": "gemini",
        "model": model,
        "usedFallbackModel": used_fallback_model,
        "cached": False,
        "requiresLocalFallback": False,
        "replyText": clean_reply,
        "actions": actions,
    }


def chat_with_gemini(
    message: str,
    history: list[dict[str, Any]] | None = None,
    app_context: dict[str, Any] | None = None,
    *,
    allow_network: bool = True,
) -> dict[str, Any]:
    api_key = os.environ.get("GEMINI_API_KEY", "").strip()
    if not api_key or not allow_network:
        return _offline_fallback_response()

    compact_ctx = _compact_app_context(app_context)
    contents = _build_contents(message, history)
    cache_key = _make_cache_key(message, compact_ctx, contents)

    cached = _get_cached_response(cache_key)
    if cached is not None:
        return cached

    primary_model = get_gemini_model()
    fallback_model = get_gemini_fallback_model()
    candidate_models = [primary_model]
    if fallback_model and fallback_model != primary_model:
        candidate_models.append(fallback_model)

    payload: dict[str, Any] = {
        "systemInstruction": {
            "parts": [{"text": _build_system_prompt(compact_ctx)}],
        },
        "contents": contents,
        "tools": [
            {
                "functionDeclarations": GEMINI_TOOL_DECLARATIONS,
            }
        ],
        "generationConfig": {
            "temperature": 0.3,
            "maxOutputTokens": MAX_OUTPUT_TOKENS,
        },
    }

    for idx, candidate_model in enumerate(candidate_models):
        try:
            data = _call_gemini_model(
                api_key=api_key,
                model=candidate_model,
                payload=payload,
            )
            parsed = _parse_gemini_response(
                data,
                model=candidate_model,
                used_fallback_model=idx > 0,
            )
            if not parsed["replyText"] and not parsed["actions"]:
                continue
            _store_cached_response(cache_key, parsed)
            return parsed
        except (urllib.error.HTTPError, urllib.error.URLError, TimeoutError, ValueError, OSError):
            continue
        except Exception:
            continue

    return _offline_fallback_response()
