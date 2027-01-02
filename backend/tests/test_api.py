import contextlib
import http.client
import io
import json
import os
import sqlite3
import sys
import tempfile
import threading
import unittest
import urllib.error
from datetime import datetime, timedelta, timezone
from pathlib import Path
from unittest import mock

BACKEND_DIR = Path(__file__).resolve().parent.parent
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from db import DEFAULT_USER_ID, Database, hash_password, verify_password
from server import MAX_BODY_BYTES, create_server
from services import auth_service, gemini_service, news_rss_service
from services.gemini_service import (
    GEMINI_TOOL_DECLARATIONS,
    MAX_HISTORY_TEXT_CHARS,
    MAX_HISTORY_TURNS,
    MAX_OUTPUT_TOKENS,
    chat_with_gemini,
    clear_gemini_cache,
)
from services.news_rss_service import (
    clear_news_cache,
    fetch_daily_news,
    parse_rss_xml,
)


class AgroRestApiTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls._prev_allow_live_rss = os.environ.get("AGRO_ALLOW_LIVE_RSS")
        os.environ["AGRO_ALLOW_LIVE_RSS"] = "0"
        cls._tmpdir = tempfile.TemporaryDirectory()
        cls.db = Database(Path(cls._tmpdir.name) / "test.db")
        cls.server = create_server(
            "127.0.0.1", 0, db=cls.db, allow_ai_network=False
        )
        cls.port = cls.server.server_address[1]
        cls.base_url = f"http://127.0.0.1:{cls.port}"
        cls.thread = threading.Thread(target=cls.server.serve_forever, daemon=True)
        cls.thread.start()

    @classmethod
    def tearDownClass(cls) -> None:
        cls.server.shutdown()
        cls.server.server_close()
        cls._tmpdir.cleanup()
        if cls._prev_allow_live_rss is None:
            os.environ.pop("AGRO_ALLOW_LIVE_RSS", None)
        else:
            os.environ["AGRO_ALLOW_LIVE_RSS"] = cls._prev_allow_live_rss

    def _request(
        self, method: str, path: str, body: dict | None = None, token: str | None = None
    ) -> tuple[int, dict]:
        data = json.dumps(body).encode("utf-8") if body is not None else None
        headers = {"Content-Type": "application/json"}
        if token:
            headers["Authorization"] = f"Bearer {token}"
        conn = http.client.HTTPConnection("127.0.0.1", self.port, timeout=5)
        try:
            conn.request(method, path, body=data, headers=headers)
            resp = conn.getresponse()
            raw = resp.read().decode("utf-8")
            return resp.status, json.loads(raw)
        finally:
            conn.close()

    def test_01_health_and_seeded_open_library(self) -> None:
        status, data = self._request("GET", "/api/v1/health")
        self.assertEqual(status, 200)
        self.assertEqual(data["cropsCount"], 25)
        self.assertEqual(data["diseasesCount"], 40)
        self.assertIsInstance(data["geminiConfigured"], bool)
        self.assertIsInstance(data["geminiModel"], str)
        self.assertTrue(data["geminiModel"])
        self.assertIsInstance(data["geminiFallbackModel"], str)
        self.assertTrue(data["geminiFallbackModel"])
        self.assertNotIn("googleMapsConfigured", data)
        self.assertNotIn("GEMINI_API_KEY", data)
        self.assertNotIn("GOOGLE_MAPS_API_KEY", data)

        # Deleted Maps & Weather proxy routes return 404
        for removed_path in (
            "/api/v1/maps/search?q=da+lat",
            "/api/v1/maps/reverse?lat=21.0&lng=105.8",
            "/api/v1/weather/advisory?city=da_lat",
        ):
            st_404, _ = self._request("GET", removed_path)
            self.assertEqual(st_404, 404)

        status, crops = self._request("GET", "/api/v1/crops?q=ca+chua")
        self.assertEqual(status, 200)
        self.assertTrue(any(c["id"] == "tomato" for c in crops["items"]))

        status, detail = self._request("GET", "/api/v1/crops/tomato")
        self.assertEqual(status, 200)
        self.assertEqual(len(detail["stages"]), 4)
        self.assertIn("npkRatio", detail["stages"][0])
        self.assertGreater(len(detail["relatedDiseases"]), 3)

        status, ferts = self._request("GET", "/api/v1/fertilizers")
        self.assertEqual(status, 200)
        self.assertEqual(ferts["count"], 12)

    def test_02_symptom_and_image_diagnosis_with_history(self) -> None:
        status, res = self._request(
            "POST",
            "/api/v1/diagnose/symptoms",
            {
                "cropId": "tomato",
                "affectedPart": "Lá",
                "symptomTags": ["Đốm nâu đen", "Viền vàng"],
            },
        )
        self.assertEqual(status, 201)
        self.assertGreaterEqual(len(res["predictions"]), 1)
        self.assertEqual(res["predictions"][0]["diseaseId"], "bacterial_spot")

        status, img_res = self._request(
            "POST",
            "/api/v1/diagnose/image",
            {"cropId": "strawberry", "filename": "leaf.jpg"},
        )
        self.assertEqual(status, 201)
        self.assertGreaterEqual(len(img_res["predictions"]), 1)

        status, hist = self._request("GET", "/api/v1/diagnose/history")
        self.assertEqual(status, 200)
        self.assertGreaterEqual(hist["count"], 2)

    def test_03_nutrition_recipes(self) -> None:
        status, created = self._request(
            "POST",
            "/api/v1/nutrition/recipes",
            {
                "title": "Pha sáng 50 xà lách + 50 cải ngọt",
                "timeBlock": 1,
                "weatherCode": "mild",
                "totalPlants": 100,
                "items": [
                    {"cropId": "lettuce", "plantCount": 50},
                    {"cropId": "mustard", "plantCount": 50},
                ],
                "result": {"ph": 6.1, "ec": 1.2},
            },
        )
        self.assertEqual(status, 201)

        status, recipes = self._request("GET", "/api/v1/nutrition/recipes")
        self.assertEqual(status, 200)
        self.assertGreaterEqual(recipes["count"], 1)

    def test_04_user_crops_bookmarks_and_community_flow(self) -> None:
        status, added = self._request(
            "POST",
            "/api/v1/me/crops",
            {"cropId": "cucumber", "plantCount": 35, "plantedDate": "2026-11-20"},
        )
        self.assertEqual(status, 201)
        cid = added["id"]

        status, _ = self._request(
            "PATCH", f"/api/v1/me/crops/{cid}", {"plantCount": 45, "reminderEnabled": True}
        )
        self.assertEqual(status, 200)

        status, _ = self._request(
            "POST",
            "/api/v1/me/bookmarks",
            {"targetType": "disease", "targetId": "late_blight"},
        )
        self.assertEqual(status, 201)

        status, post = self._request(
            "POST",
            "/api/v1/community/posts",
            {"cropId": "tomato", "location": "Đà Lạt", "content": "Cà chua bị vàng lá dưới gốc?"},
        )
        self.assertEqual(status, 201)
        pid = post["id"]

        status, like = self._request("POST", f"/api/v1/community/posts/{pid}/like")
        self.assertEqual(status, 200)
        self.assertTrue(like["liked"])
        self.assertEqual(like["likesCount"], 1)

        status, cmt = self._request(
            "POST",
            f"/api/v1/community/posts/{pid}/comments",
            {"content": "Kiểm tra lại độ ẩm và pH gốc nhé!"},
        )
        self.assertEqual(status, 201)

        status, _ = self._request("DELETE", f"/api/v1/me/crops/{cid}")
        self.assertEqual(status, 200)

    def test_05_news_endpoint_filtering_and_search(self) -> None:
        status, all_news = self._request("GET", "/api/v1/news")
        self.assertEqual(status, 200)
        self.assertEqual(all_news["count"], 12)
        self.assertEqual(len(all_news["items"]), 12)
        self.assertEqual(all_news["sourceMode"], "preset_fallback")
        self.assertRegex(str(all_news["cachedDate"]), r"^\d{4}-\d{2}-\d{2}$")

        status, search_news = self._request("GET", "/api/v1/news?q=moc+suong")
        self.assertEqual(status, 200)
        self.assertGreaterEqual(search_news["count"], 1)
        self.assertTrue(any(n["id"] == "news_02" for n in search_news["items"]))

        cat_q = "C%E1%BA%A3nh+b%C3%A1o+d%E1%BB%8Bch+h%E1%BA%A1i"
        status, cat_news = self._request("GET", f"/api/v1/news?category={cat_q}")
        self.assertEqual(status, 200)
        self.assertEqual(cat_news["count"], 3)
        self.assertTrue(all(n["category"] == "Cảnh báo dịch hại" for n in cat_news["items"]))

    def test_07_ai_chat_offline_fallback_and_tool_schema(self) -> None:
        status, res = self._request(
            "POST",
            "/api/v1/ai/chat",
            {
                "message": "Tôi tươi cây rồi, mở bản đồ giúp tôi",
                "history": [{"role": "user", "text": "Xin chào"}],
                "appContext": {"activePlot": "Vườn Đà Lạt", "timeBlock": 1},
            },
        )
        self.assertEqual(status, 200)
        self.assertEqual(res["provider"], "offline_fallback")
        self.assertTrue(res["requiresLocalFallback"])
        self.assertFalse(res["usedFallbackModel"])
        self.assertFalse(res["cached"])
        self.assertEqual(res["replyText"], "")
        self.assertEqual(res["actions"], [])

        status, bad = self._request("POST", "/api/v1/ai/chat", {"message": "   "})
        self.assertEqual(status, 400)
        self.assertIn("error", bad)

        tool_names = [t["name"] for t in GEMINI_TOOL_DECLARATIONS]
        self.assertEqual(
            tool_names,
            [
                "toggle_care_task",
                "add_or_update_bed",
                "add_intercrop_to_bed",
                "switch_cultivation_mode",
                "switch_time_block",
                "select_farm_plot",
                "request_delete_plot_or_bed",
                "open_app_screen",
                "log_nutrition_deviation",
            ],
        )

        dev_tool = next(t for t in GEMINI_TOOL_DECLARATIONS if t["name"] == "log_nutrition_deviation")
        props = dev_tool["parameters"]["properties"]
        self.assertEqual(
            dev_tool["parameters"]["required"],
            ["deviation_type", "severity", "summary"],
        )
        self.assertEqual(
            props["deviation_type"]["enum"],
            [
                "overdose",
                "underdose",
                "missed_schedule",
                "wrong_timing",
                "ph_ec_imbalance",
            ],
        )
        self.assertEqual(
            props["severity"]["enum"],
            ["low", "moderate", "high", "critical"],
        )
        self.assertIn("pause_fertilizing_days", props)
        self.assertIn("target_bed_name", props)
        self.assertIn("recommend_ph_ec_check", props)

        open_screen_tool = next(
            t for t in GEMINI_TOOL_DECLARATIONS if t["name"] == "open_app_screen"
        )
        screen_enum = open_screen_tool["parameters"]["properties"]["screen_id"]["enum"]
        self.assertEqual(
            screen_enum,
            [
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
        )
        for new_screen in ("fertilizer_sub", "tank_mix", "feeding_calendar"):
            self.assertIn(new_screen, gemini_service.SYSTEM_INSTRUCTION)

    def test_08_gemini_two_tier_fallback_on_429_and_action_parsing(self) -> None:
        clear_gemini_cache()
        called_urls: list[str] = []

        class _FakeResponse:
            def __init__(self, payload: dict) -> None:
                self._raw = json.dumps(payload, ensure_ascii=False).encode("utf-8")

            def read(self) -> bytes:
                return self._raw

            def __enter__(self) -> "_FakeResponse":
                return self

            def __exit__(self, exc_type, exc, tb) -> bool:
                return False

        def _fake_urlopen(req, timeout=20.0):
            called_urls.append(req.full_url)
            if "gemini-2.5-flash:generateContent" in req.full_url:
                raise urllib.error.HTTPError(
                    req.full_url,
                    429,
                    "Too Many Requests",
                    hdrs=None,
                    fp=io.BytesIO(b'{"error":{"code":429}}'),
                )
            return _FakeResponse(
                {
                    "candidates": [
                        {
                            "content": {
                                "parts": [
                                    {
                                        "text": "Đã quá liều NPK (+180%). Tưới xả loãng ngay và tạm ngưng bón 5 ngày."
                                    },
                                    {
                                        "functionCall": {
                                            "name": "log_nutrition_deviation",
                                            "args": {
                                                "deviation_type": "overdose",
                                                "severity": "high",
                                                "summary": "Quá liều NPK +180%: Tưới xả loãng, ngưng bón 5 ngày.",
                                                "pause_fertilizing_days": 5,
                                                "target_bed_name": "Luống 1",
                                                "recommend_ph_ec_check": True,
                                            },
                                        }
                                    },
                                ]
                            }
                        }
                    ]
                }
            )

        with mock.patch.dict(
            os.environ,
            {
                "GEMINI_API_KEY": "test-dummy-key",
                "GEMINI_MODEL": "gemini-2.5-flash",
                "GEMINI_FALLBACK_MODEL": "gemini-2.5-flash-lite",
            },
            clear=False,
        ), mock.patch.object(gemini_service.urllib.request, "urlopen", side_effect=_fake_urlopen):
            res = chat_with_gemini(
                "Nay lỡ bón quá 5 kg NPK 20-20-15 mất rồi, phải làm sao?",
                history=[],
                app_context={"activePlot": {"name": "Vườn 1"}, "nutritionDeviation": {"overdosePct": 180}},
                allow_network=True,
            )

        self.assertEqual(len(called_urls), 2)
        self.assertIn("gemini-2.5-flash:generateContent", called_urls[0])
        self.assertIn("gemini-2.5-flash-lite:generateContent", called_urls[1])
        self.assertEqual(res["provider"], "gemini")
        self.assertEqual(res["model"], "gemini-2.5-flash-lite")
        self.assertTrue(res["usedFallbackModel"])
        self.assertFalse(res["cached"])
        self.assertFalse(res["requiresLocalFallback"])
        self.assertIn("180%", res["replyText"])
        self.assertEqual(len(res["actions"]), 1)
        self.assertEqual(res["actions"][0]["name"], "log_nutrition_deviation")
        self.assertEqual(res["actions"][0]["args"]["pause_fertilizing_days"], 5)

    def test_09_gemini_cache_hit_and_context_invalidation(self) -> None:
        clear_gemini_cache()
        call_count = 0

        class _FakeResponse:
            def read(self) -> bytes:
                return json.dumps(
                    {
                        "candidates": [
                            {
                                "content": {
                                    "parts": [{"text": "Phác đồ xử lý thiếu phân an toàn."}]
                                }
                            }
                        ]
                    },
                    ensure_ascii=False,
                ).encode("utf-8")

            def __enter__(self) -> "_FakeResponse":
                return self

            def __exit__(self, exc_type, exc, tb) -> bool:
                return False

        def _fake_urlopen(req, timeout=20.0):
            nonlocal call_count
            call_count += 1
            return _FakeResponse()

        with mock.patch.dict(
            os.environ,
            {
                "GEMINI_API_KEY": "test-dummy-key",
                "GEMINI_MODEL": "gemini-2.5-flash",
                "GEMINI_FALLBACK_MODEL": "gemini-2.5-flash-lite",
            },
            clear=False,
        ), mock.patch.object(gemini_service.urllib.request, "urlopen", side_effect=_fake_urlopen):
            ctx_v1 = {"activePlot": {"name": "Vườn A", "totalPlants": 40}}
            res1 = chat_with_gemini("Mưa lớn trôi phân cần bù bao nhiêu?", [], ctx_v1, allow_network=True)
            res2 = chat_with_gemini("  mưa lớn trôi phân cần bù bao nhiêu? ", [], ctx_v1, allow_network=True)
            ctx_v2 = {"activePlot": {"name": "Vườn A", "totalPlants": 60}}
            res3 = chat_with_gemini("Mưa lớn trôi phân cần bù bao nhiêu?", [], ctx_v2, allow_network=True)

        self.assertEqual(call_count, 2)
        self.assertFalse(res1["cached"])
        self.assertTrue(res2["cached"])
        self.assertEqual(res2["replyText"], res1["replyText"])
        self.assertFalse(res3["cached"])

    def test_10_gemini_history_and_token_capping(self) -> None:
        clear_gemini_cache()
        captured_payloads: list[dict] = []

        class _FakeResponse:
            def read(self) -> bytes:
                return json.dumps(
                    {"candidates": [{"content": {"parts": [{"text": "OK"}]}}]}
                ).encode("utf-8")

            def __enter__(self) -> "_FakeResponse":
                return self

            def __exit__(self, exc_type, exc, tb) -> bool:
                return False

        def _fake_urlopen(req, timeout=20.0):
            captured_payloads.append(json.loads(req.data.decode("utf-8")))
            return _FakeResponse()

        long_history = [
            {"role": "user" if i % 2 == 0 else "model", "text": f"Turn {i} " + ("x" * 500)}
            for i in range(12)
        ]

        with mock.patch.dict(
            os.environ,
            {
                "GEMINI_API_KEY": "test-dummy-key",
                "GEMINI_MODEL": "gemini-2.5-flash",
                "GEMINI_FALLBACK_MODEL": "gemini-2.5-flash-lite",
            },
            clear=False,
        ), mock.patch.object(gemini_service.urllib.request, "urlopen", side_effect=_fake_urlopen):
            res = chat_with_gemini(
                "Quên bón phân 3 ngày rồi",
                history=long_history,
                app_context={"activePlot": {"name": "Vườn B", "emptyField": ""}},
                allow_network=True,
            )

        self.assertEqual(res["provider"], "gemini")
        self.assertEqual(len(captured_payloads), 1)
        payload = captured_payloads[0]
        self.assertEqual(len(payload["contents"]), MAX_HISTORY_TURNS + 1)
        self.assertIn("Turn 6", payload["contents"][0]["parts"][0]["text"])
        self.assertLessEqual(
            len(payload["contents"][0]["parts"][0]["text"]), MAX_HISTORY_TEXT_CHARS
        )
        self.assertEqual(payload["generationConfig"]["maxOutputTokens"], MAX_OUTPUT_TOKENS)
        self.assertNotIn("emptyField", payload["systemInstruction"]["parts"][0]["text"])

    def test_11_gemini_empty_primary_response_triggers_fallback(self) -> None:
        clear_gemini_cache()
        called_urls: list[str] = []

        class _FakeResponse:
            def __init__(self, payload: dict) -> None:
                self._raw = json.dumps(payload, ensure_ascii=False).encode("utf-8")

            def read(self) -> bytes:
                return self._raw

            def __enter__(self) -> "_FakeResponse":
                return self

            def __exit__(self, exc_type, exc, tb) -> bool:
                return False

        def _fake_urlopen(req, timeout=20.0):
            called_urls.append(req.full_url)
            if "gemini-2.5-flash:generateContent" in req.full_url:
                return _FakeResponse({"candidates": [{"content": {"parts": []}}]})
            return _FakeResponse(
                {"candidates": [{"content": {"parts": [{"text": "Fallback trả lời thành công."}]}}]}
            )

        with mock.patch.dict(
            os.environ,
            {
                "GEMINI_API_KEY": "test-dummy-key",
                "GEMINI_MODEL": "gemini-2.5-flash",
                "GEMINI_FALLBACK_MODEL": "gemini-2.5-flash-lite",
            },
            clear=False,
        ), mock.patch.object(gemini_service.urllib.request, "urlopen", side_effect=_fake_urlopen):
            res = chat_with_gemini(
                "Quên bón phân 2 ngày rồi",
                history=[],
                app_context={"activePlot": {"name": "Vườn C"}},
                allow_network=True,
            )

        self.assertEqual(len(called_urls), 2)
        self.assertEqual(res["provider"], "gemini")
        self.assertEqual(res["model"], "gemini-2.5-flash-lite")
        self.assertTrue(res["usedFallbackModel"])
        self.assertIn("Fallback", res["replyText"])

    def test_12_gemini_open_app_screen_new_nutrition_features(self) -> None:
        clear_gemini_cache()
        captured_payloads: list[dict] = []

        class _FakeResponse:
            def __init__(self, payload: dict) -> None:
                self._raw = json.dumps(payload, ensure_ascii=False).encode("utf-8")

            def read(self) -> bytes:
                return self._raw

            def __enter__(self) -> "_FakeResponse":
                return self

            def __exit__(self, exc_type, exc, tb) -> bool:
                return False

        def _fake_urlopen(req, timeout=20.0):
            captured_payloads.append(json.loads(req.data.decode("utf-8")))
            return _FakeResponse(
                {
                    "candidates": [
                        {
                            "content": {
                                "parts": [
                                    {
                                        "text": "Mở công cụ quy đổi phân bón, kiểm tra tương kỵ và lịch bón co giãn."
                                    },
                                    {
                                        "functionCall": {
                                            "name": "open_app_screen",
                                            "args": {"screen_id": "fertilizer_sub", "query": ""},
                                        }
                                    },
                                    {
                                        "functionCall": {
                                            "name": "open_app_screen",
                                            "args": {"screen_id": "tank_mix", "query": ""},
                                        }
                                    },
                                    {
                                        "functionCall": {
                                            "name": "open_app_screen",
                                            "args": {"screen_id": "feeding_calendar", "query": ""},
                                        }
                                    },
                                ]
                            }
                        }
                    ]
                }
            )

        with mock.patch.dict(
            os.environ,
            {
                "GEMINI_API_KEY": "test-dummy-key",
                "GEMINI_MODEL": "gemini-2.5-flash",
                "GEMINI_FALLBACK_MODEL": "gemini-2.5-flash-lite",
            },
            clear=False,
        ), mock.patch.object(gemini_service.urllib.request, "urlopen", side_effect=_fake_urlopen):
            res = chat_with_gemini(
                "Tư vấn quy đổi phân ở nhà, kiểm tra pha chung và xem lịch bón 14 ngày",
                history=[],
                app_context={"activePlot": {"name": "Vườn Đà Lạt"}},
                allow_network=True,
            )

        self.assertEqual(res["provider"], "gemini")
        self.assertEqual(
            [a["args"]["screen_id"] for a in res["actions"]],
            ["fertilizer_sub", "tank_mix", "feeding_calendar"],
        )
        decls = captured_payloads[0]["tools"][0]["functionDeclarations"]
        open_decl = next(d for d in decls if d["name"] == "open_app_screen")
        screen_ids = open_decl["parameters"]["properties"]["screen_id"]["enum"]
        self.assertIn("fertilizer_sub", screen_ids)
        self.assertIn("tank_mix", screen_ids)
        self.assertIn("feeding_calendar", screen_ids)

    def test_13_gemini_skips_thought_parts_and_add_or_update_bed_schema(self) -> None:
        bed_tool = next(
            t for t in GEMINI_TOOL_DECLARATIONS if t["name"] == "add_or_update_bed"
        )
        self.assertEqual(
            bed_tool["parameters"]["required"],
            ["crop_name_or_id", "plant_count"],
        )
        self.assertIn("stage_code", bed_tool["parameters"]["properties"])

        parsed = gemini_service._parse_gemini_response(
            {
                "candidates": [
                    {
                        "content": {
                            "parts": [
                                {"thought": True, "text": "Internal chain-of-thought reasoning"},
                                {"text": "Đã thêm 25 cây cà chua vào luống."},
                                {
                                    "functionCall": {
                                        "name": "add_or_update_bed",
                                        "args": {
                                            "crop_name_or_id": "tomato",
                                            "plant_count": 25,
                                        },
                                    }
                                },
                            ]
                        }
                    }
                ]
            },
            model="gemini-2.5-flash",
            used_fallback_model=False,
        )
        self.assertEqual(parsed["replyText"], "Đã thêm 25 cây cà chua vào luống.")
        self.assertNotIn("Internal chain-of-thought", parsed["replyText"])
        self.assertEqual(len(parsed["actions"]), 1)
        self.assertEqual(parsed["actions"][0]["name"], "add_or_update_bed")
        self.assertNotIn("stage_code", parsed["actions"][0]["args"])

        # Thought-only primary response should trigger fallback rather than leak thoughts
        clear_gemini_cache()
        called_urls: list[str] = []

        class _FakeResponse:
            def __init__(self, payload: dict) -> None:
                self._raw = json.dumps(payload, ensure_ascii=False).encode("utf-8")

            def read(self) -> bytes:
                return self._raw

            def __enter__(self) -> "_FakeResponse":
                return self

            def __exit__(self, exc_type, exc, tb) -> bool:
                return False

        def _fake_urlopen(req, timeout=20.0):
            called_urls.append(req.full_url)
            if "gemini-2.5-flash:generateContent" in req.full_url:
                return _FakeResponse(
                    {
                        "candidates": [
                            {
                                "content": {
                                    "parts": [
                                        {"thought": True, "text": "Secret reasoning only"}
                                    ]
                                }
                            }
                        ]
                    }
                )
            return _FakeResponse(
                {
                    "candidates": [
                        {
                            "content": {
                                "parts": [
                                    {"thought": True, "text": "Hidden thought"},
                                    {"text": "Trả lời sạch không lẫn thought."},
                                ]
                            }
                        }
                    ]
                }
            )

        with mock.patch.dict(
            os.environ,
            {
                "GEMINI_API_KEY": "test-dummy-key",
                "GEMINI_MODEL": "gemini-2.5-flash",
                "GEMINI_FALLBACK_MODEL": "gemini-2.5-flash-lite",
            },
            clear=False,
        ), mock.patch.object(gemini_service.urllib.request, "urlopen", side_effect=_fake_urlopen):
            res = chat_with_gemini(
                "Tư vấn thêm luống cà chua",
                history=[],
                app_context={"activePlot": {"name": "Vườn D"}},
                allow_network=True,
            )

        self.assertEqual(len(called_urls), 2)
        self.assertTrue(res["usedFallbackModel"])
        self.assertEqual(res["replyText"], "Trả lời sạch không lẫn thought.")
        self.assertNotIn("Hidden thought", res["replyText"])
        self.assertNotIn("Secret reasoning", res["replyText"])

    def test_14_security_payload_limits_auth_and_error_handling(self) -> None:
        # 1. PBKDF2 password hashing + register/login + invalid Bearer token -> 401
        pw_hash = hash_password("secret123")
        self.assertTrue(pw_hash.startswith("pbkdf2_sha256$"))
        self.assertTrue(verify_password("secret123", pw_hash))
        self.assertFalse(verify_password("wrong", pw_hash))

        status, reg = self._request(
            "POST",
            "/api/v1/auth/register",
            {"email": "tester@example.com", "password": "secret123", "displayName": "Tester"},
        )
        self.assertEqual(status, 201)
        token = reg["token"]

        status, dup = self._request(
            "POST",
            "/api/v1/auth/register",
            {"email": "tester@example.com", "password": "secret123"},
        )
        self.assertEqual(status, 409)

        status, login = self._request(
            "POST",
            "/api/v1/auth/login",
            {"email": "tester@example.com", "password": "secret123"},
        )
        self.assertEqual(status, 200)
        self.assertEqual(login["token"], token)

        status, bad_auth = self._request(
            "GET", "/api/v1/me/profile", token="invalid-token-xyz"
        )
        self.assertEqual(status, 401)
        self.assertIn("error", bad_auth)

        # 2. Like/comment on nonexistent post -> 404 (not 500 crash)
        status, not_found_like = self._request(
            "POST", "/api/v1/community/posts/does-not-exist/like"
        )
        self.assertEqual(status, 404)
        status, not_found_cmt = self._request(
            "POST",
            "/api/v1/community/posts/does-not-exist/comments",
            {"content": "test"},
        )
        self.assertEqual(status, 404)

        # 3. Malformed JSON -> 400 and oversized Content-Length -> 413
        conn = http.client.HTTPConnection("127.0.0.1", self.port, timeout=5)
        try:
            conn.request(
                "POST",
                "/api/v1/ai/chat",
                body=b"{not-valid-json",
                headers={"Content-Type": "application/json"},
            )
            resp = conn.getresponse()
            resp.read()
            self.assertEqual(resp.status, 400)
        finally:
            conn.close()

        conn = http.client.HTTPConnection("127.0.0.1", self.port, timeout=5)
        try:
            conn.putrequest("POST", "/api/v1/ai/chat")
            conn.putheader("Content-Type", "application/json")
            conn.putheader("Content-Length", str(MAX_BODY_BYTES + 10))
            conn.endheaders()
            resp = conn.getresponse()
            resp.read()
            self.assertEqual(resp.status, 413)
        finally:
            conn.close()

        # 4. Community post preserves imagesBase64 round-trip
        status, created_img_post = self._request(
            "POST",
            "/api/v1/community/posts",
            {
                "cropId": "tomato",
                "location": "Đà Lạt",
                "content": "Bài có ảnh",
                "imagesBase64": ["QUJD", "REVG"],
            },
        )
        self.assertEqual(status, 201)
        self.assertEqual(created_img_post["imagesBase64"], ["QUJD", "REVG"])
        status, feed = self._request("GET", "/api/v1/community/posts")
        self.assertEqual(status, 200)
        found = next(p for p in feed["items"] if p["id"] == created_img_post["id"])
        self.assertEqual(found["imagesBase64"], ["QUJD", "REVG"])

    def _count_select_queries(self, fn):
        queries: list[str] = []
        orig_connect = self.db.connect

        @contextlib.contextmanager
        def _traced_connect():
            with orig_connect() as conn:
                conn.set_trace_callback(queries.append)
                yield conn

        self.db.connect = _traced_connect  # type: ignore[method-assign]
        try:
            result = fn()
        finally:
            self.db.connect = orig_connect  # type: ignore[method-assign]
        selects = [q for q in queries if q.strip().upper().startswith("SELECT")]
        return result, len(selects)

    def test_15_constant_sql_queries_eliminate_n_plus_one(self) -> None:
        # 1. GET /api/v1/library/sync -> constant O(1) queries (5 SELECTs) with full structure
        (status, sync_data), sync_selects = self._count_select_queries(
            lambda: self._request("GET", "/api/v1/library/sync")
        )
        self.assertEqual(status, 200)
        self.assertEqual(sync_selects, 5)
        self.assertIn("syncedAt", sync_data)
        self.assertEqual(len(sync_data["crops"]), 25)
        self.assertEqual(len(sync_data["diseases"]), 40)
        self.assertEqual(len(sync_data["tips"]), 24)
        self.assertTrue(
            all(
                isinstance(t.get("applicableCropIds"), list)
                and len(t["applicableCropIds"]) >= 5
                and isinstance(t.get("applicableFamilies"), list)
                and len(t["applicableFamilies"]) >= 1
                and bool(t.get("imageAsset"))
                for t in sync_data["tips"]
            )
        )
        tomato = next(c for c in sync_data["crops"] if c["id"] == "tomato")
        self.assertEqual(len(tomato["stages"]), 4)
        self.assertGreater(len(tomato["relatedDiseases"]), 3)
        self.assertIn("affectedCrops", tomato["relatedDiseases"][0])
        self.assertIn("tomato", tomato["relatedDiseases"][0]["affectedCrops"])

        # 2. GET /api/v1/crops -> constant O(1) queries (4 SELECTs)
        (status, crops_data), crops_selects = self._count_select_queries(
            lambda: self._request("GET", "/api/v1/crops")
        )
        self.assertEqual(status, 200)
        self.assertEqual(crops_data["count"], 25)
        self.assertEqual(crops_selects, 4)
        self.assertEqual(len(crops_data["items"][0]["stages"]), 4)

        # 3. GET /api/v1/diseases -> constant O(1) queries (2 SELECTs)
        (status, dis_data), dis_selects = self._count_select_queries(
            lambda: self._request("GET", "/api/v1/diseases")
        )
        self.assertEqual(status, 200)
        self.assertEqual(dis_data["count"], 40)
        self.assertEqual(dis_selects, 2)
        self.assertTrue(all(isinstance(d["affectedCrops"], list) for d in dis_data["items"]))

        # 4. GET /api/v1/me/crops -> constant O(1) queries (2 SELECTs)
        (status, me_crops), me_crops_selects = self._count_select_queries(
            lambda: self._request("GET", "/api/v1/me/crops")
        )
        self.assertEqual(status, 200)
        self.assertGreaterEqual(me_crops["count"], 4)
        self.assertEqual(me_crops_selects, 2)
        self.assertIn("computedStage", me_crops["items"][0])
        self.assertIn("ageDays", me_crops["items"][0])

        # 5. GET /api/v1/community/posts -> constant O(1) queries (3 SELECTs) even as posts grow
        (status, feed_before), posts_selects_before = self._count_select_queries(
            lambda: self._request("GET", "/api/v1/community/posts")
        )
        self.assertEqual(status, 200)
        self.assertEqual(posts_selects_before, 3)

        created_post_ids: list[str] = []
        for idx in range(3):
            st_p, created_p = self._request(
                "POST",
                "/api/v1/community/posts",
                {
                    "cropId": "tomato",
                    "location": f"Vườn {idx + 1}",
                    "content": f"Câu hỏi kiểm tra batch #{idx + 1}",
                },
            )
            self.assertEqual(st_p, 201)
            pid = created_p["id"]
            created_post_ids.append(pid)
            for c_idx in range(2):
                st_c, _ = self._request(
                    "POST",
                    f"/api/v1/community/posts/{pid}/comments",
                    {"content": f"Bình luận {c_idx + 1} cho bài {idx + 1}"},
                )
                self.assertEqual(st_c, 201)

        (status, feed_after), posts_selects_after = self._count_select_queries(
            lambda: self._request("GET", "/api/v1/community/posts")
        )
        self.assertEqual(status, 200)
        self.assertEqual(feed_after["count"], feed_before["count"] + 3)
        self.assertEqual(posts_selects_after, 3)
        for idx, pid in enumerate(created_post_ids):
            post_item = next(p for p in feed_after["items"] if p["id"] == pid)
            self.assertEqual(post_item["commentsCount"], 2)
            self.assertEqual(len(post_item["comments"]), 2)
            self.assertEqual(
                [c["content"] for c in post_item["comments"]],
                [
                    f"Bình luận 1 cho bài {idx + 1}",
                    f"Bình luận 2 cho bài {idx + 1}",
                ],
            )

    def test_16_gemini_response_sanitizes_raw_markdown_and_triple_asterisks(self) -> None:
        raw_md = (
            "### Phác đồ phục hồi\n"
            "***Lưu ý khẩn cấp***: **Không bón gấp đôi** khi quên lịch.\n"
            "***\n"
            "* **Bước 1:** Tưới xả loãng ngay với `EC 1.2 mS/cm` (giữ `w_high = 15.0`).\n"
            "- *Bước 2:* Theo dõi pH* **6.10** lần gọi #1.\n"
            "---\n"
            "**Unclosed bold warning"
        )
        parsed = gemini_service._parse_gemini_response(
            {
                "candidates": [
                    {
                        "content": {
                            "parts": [
                                {"text": raw_md},
                                {
                                    "functionCall": {
                                        "name": "log_nutrition_deviation",
                                        "args": {
                                            "deviation_type": "overdose",
                                            "severity": "high",
                                            "summary": "***Quá liều*** **NPK** cần `xả nước` ngay",
                                        },
                                    }
                                },
                            ]
                        }
                    }
                ]
            },
            model="gemini-2.5-flash",
            used_fallback_model=False,
        )
        reply = parsed["replyText"]
        for forbidden in ("***", "**", "*", "###", "---", "`"):
            self.assertNotIn(forbidden, reply)
        self.assertIn("Phác đồ phục hồi", reply)
        self.assertIn("Lưu ý khẩn cấp", reply)
        self.assertIn("Không bón gấp đôi", reply)
        self.assertIn("w_high = 15.0", reply)
        self.assertIn("#1", reply)
        self.assertIn("Unclosed bold warning", reply)

        summary = parsed["actions"][0]["args"]["summary"]
        for forbidden in ("***", "**", "*", "`"):
            self.assertNotIn(forbidden, summary)
        self.assertIn("Quá liều", summary)
        self.assertIn("xả nước", summary)

    def test_17_community_comment_image_roundtrip_and_tips_webp(self) -> None:
        # 1. Tips seeded in SQLite use lightweight .webp assets
        st, tips = self._request("GET", "/api/v1/tips")
        self.assertEqual(st, 200)
        self.assertEqual(tips["count"], 24)
        for item in tips["items"]:
            self.assertTrue(
                item["imageAsset"].endswith(".webp"),
                f"Expected .webp tip asset, got {item['imageAsset']}",
            )

        # 2. Community post + comment with imageBase64 round-trips cleanly
        sample_b64 = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a6x8AAAAASUVORK5CYII="
        st, created_post = self._request(
            "POST",
            "/api/v1/community/posts",
            {
                "cropId": "tomato",
                "location": "Đà Lạt",
                "content": "Lá cà chua bị xoăn nhẹ, nhờ xem giúp ảnh bình luận",
            },
        )
        self.assertEqual(st, 201)
        post_id = created_post["id"]

        st, created_cmt = self._request(
            "POST",
            f"/api/v1/community/posts/{post_id}/comments",
            {
                "content": "Mặt dưới lá như hình này ạ",
                "imageBase64": sample_b64,
            },
        )
        self.assertEqual(st, 201)
        self.assertEqual(created_cmt["imageBase64"], sample_b64)

        # Image-only comment (empty text) must also be accepted
        st, img_only_cmt = self._request(
            "POST",
            f"/api/v1/community/posts/{post_id}/comments",
            {
                "content": "",
                "imageBase64": sample_b64,
            },
        )
        self.assertEqual(st, 201)
        self.assertEqual(img_only_cmt["imageBase64"], sample_b64)

        st, feed = self._request("GET", "/api/v1/community/posts")
        self.assertEqual(st, 200)
        matched = next(p for p in feed["items"] if p["id"] == post_id)
        self.assertEqual(len(matched["comments"]), 2)
        self.assertEqual(matched["comments"][0]["imageBase64"], sample_b64)
        self.assertEqual(matched["comments"][1]["imageBase64"], sample_b64)

    def test_18_news_rss_parser_daily_cache_and_fallback(self) -> None:
        sample_rss = """<?xml version="1.0" encoding="UTF-8"?>
        <rss version="2.0">
          <channel>
            <title>Báo Nông nghiệp Việt Nam</title>
            <item>
              <title><![CDATA[Giá cà phê &amp; sầu riêng xuất khẩu tăng mạnh cuối tuần]]></title>
              <link>https://nongnghiep.vn/gia-ca-phe-sau-rieng-tang-manh.html</link>
              <description><![CDATA[<p>Giá thu mua tại vườn <b>tăng 10%</b> &quot;vượt kỳ vọng&quot; nhờ đơn hàng xuất khẩu.</p>]]></description>
              <pubDate>Tue, 29 Dec 2026 07:30:00 +0700</pubDate>
              <category>Thị trường</category>
            </item>
            <item>
              <title>Cảnh báo sâu bệnh mốc sương hại cà chua tại Lâm Đồng</title>
              <link>https://nongnghiep.vn/canh-bao-moc-suong-ca-chua.html</link>
              <description><![CDATA[<div>Độ ẩm cao làm nấm bệnh lây lan nhanh trên lá non.<br/>Cần phun phòng sớm.</div>]]></description>
              <pubDate>Tue, 29 Dec 2026 06:15:00 +0700</pubDate>
            </item>
            <item>
              <title>Dự báo không khí lạnh tăng cường ảnh hưởng lịch thời vụ gieo trồng</title>
              <link>https://nongnghiep.vn/du-bao-khong-khi-lanh-mua-vu.html</link>
              <description>Nhiệt độ đêm giảm sâu, nhà vườn cần giữ ấm gốc.</description>
              <pubDate>Mon, 28 Dec 2026 18:00:00 +0700</pubDate>
            </item>
            <item>
              <title>Mô hình tưới nhỏ giọt nhà màng chuẩn VietGAP tiết kiệm phân bón</title>
              <link>https://nongnghiep.vn/tuoi-nho-giot-nha-mang-vietgap.html</link>
              <description>Ứng dụng cảm biến pH và EC giúp canh tác hữu cơ bền vững.</description>
              <pubDate>Mon, 28 Dec 2026 10:00:00 +0700</pubDate>
            </item>
          </channel>
        </rss>
        """
        sample_atom = """<?xml version="1.0" encoding="utf-8"?>
        <feed xmlns="http://www.w3.org/2005/Atom">
          <title>VnExpress Khoa học</title>
          <entry>
            <title>Kỹ thuật ủ phân hữu cơ Trichoderma cải tạo đất trồng rau</title>
            <link rel="alternate" href="https://vnexpress.net/trichoderma-cai-tao-dat.html" />
            <updated>2026-12-29T09:00:00+07:00</updated>
            <summary type="html">&lt;p&gt;Nấm đối kháng giúp giảm thối rễ hiệu quả.&lt;/p&gt;</summary>
          </entry>
        </feed>
        """

        # 1. parse_rss_xml handles RSS 2.0 + Atom, strips HTML/entities, auto-categorizes all 4 groups
        rss_items = parse_rss_xml(sample_rss, source="Báo Nông nghiệp Việt Nam")
        self.assertEqual(len(rss_items), 4)
        self.assertEqual(rss_items[0]["title"], "Giá cà phê & sầu riêng xuất khẩu tăng mạnh cuối tuần")
        self.assertNotIn("<p>", rss_items[0]["summary"])
        self.assertNotIn("<b>", rss_items[0]["summary"])
        self.assertIn('"vượt kỳ vọng"', rss_items[0]["summary"])
        self.assertEqual(rss_items[0]["category"], "Giá nông sản")
        self.assertEqual(rss_items[0]["publishedDate"], "2026-12-29")
        self.assertEqual(rss_items[0]["publishedAt"], "2026-12-29")
        self.assertEqual(rss_items[0]["url"], "https://nongnghiep.vn/gia-ca-phe-sau-rieng-tang-manh.html")
        self.assertTrue(rss_items[0]["tags"])

        categories_found = {item["category"] for item in rss_items}
        self.assertEqual(
            categories_found,
            {
                "Giá nông sản",
                "Cảnh báo dịch hại",
                "Thời tiết mùa vụ",
                "Kỹ thuật mới",
            },
        )

        atom_items = parse_rss_xml(sample_atom, source="VnExpress Khoa học")
        self.assertEqual(len(atom_items), 1)
        self.assertEqual(atom_items[0]["category"], "Kỹ thuật mới")
        self.assertEqual(atom_items[0]["publishedDate"], "2026-12-29")
        self.assertEqual(atom_items[0]["url"], "https://vnexpress.net/trichoderma-cai-tao-dat.html")
        self.assertNotIn("<p>", atom_items[0]["summary"])

        # 2. Daily cache: 1st call fetches, 2nd call hits RAM cache, 3rd hits disk cache, force_refresh refetches
        preset_path = BACKEND_DIR.parent / "assets" / "presets" / "news_library.json"
        with tempfile.TemporaryDirectory() as tmpdir:
            cache_file = Path(tmpdir) / "news_rss_cache.json"
            clear_news_cache()
            fetch_calls: list[str] = []

            def _fake_fetcher(url: str, timeout: float = 5.0) -> str:
                fetch_calls.append(url)
                if "nongnghiep" in url:
                    return sample_rss
                return sample_atom

            custom_feeds = [
                {"source": "Báo Nông nghiệp Việt Nam", "url": "https://nongnghiep.vn/rss/nong-nghiep.rss", "filter_agri": False},
                {"source": "VnExpress Khoa học", "url": "https://vnexpress.net/rss/khoa-hoc.rss", "filter_agri": True},
            ]

            res1 = fetch_daily_news(
                preset_path,
                cache_path=cache_file,
                allow_network=True,
                force_refresh=False,
                fetcher=_fake_fetcher,
                today="2026-12-29",
                feeds=custom_feeds,
            )
            self.assertEqual(res1["sourceMode"], "rss_live")
            self.assertEqual(res1["cachedDate"], "2026-12-29")
            self.assertEqual(res1["liveCount"], 5)
            self.assertEqual(res1["presetCount"], 12)
            self.assertEqual(len(res1["items"]), 17)
            self.assertEqual(len(fetch_calls), 2)
            self.assertTrue(cache_file.is_file())

            # Second call on the same day -> in-memory cache hit (zero new network calls)
            res2 = fetch_daily_news(
                preset_path,
                cache_path=cache_file,
                allow_network=True,
                force_refresh=False,
                fetcher=_fake_fetcher,
                today="2026-12-29",
                feeds=custom_feeds,
            )
            self.assertEqual(len(fetch_calls), 2)
            self.assertEqual(res2["sourceMode"], "rss_live")
            self.assertEqual(res2["liveCount"], 5)

            # Clear RAM cache -> still hits disk cache for the same day
            clear_news_cache()
            res3 = fetch_daily_news(
                preset_path,
                cache_path=cache_file,
                allow_network=True,
                force_refresh=False,
                fetcher=_fake_fetcher,
                today="2026-12-29",
                feeds=custom_feeds,
            )
            self.assertEqual(len(fetch_calls), 2)
            self.assertEqual(res3["sourceMode"], "rss_live")

            # force_refresh=True bypasses daily cache and fetches again
            res4 = fetch_daily_news(
                preset_path,
                cache_path=cache_file,
                allow_network=True,
                force_refresh=True,
                fetcher=_fake_fetcher,
                today="2026-12-29",
                feeds=custom_feeds,
            )
            self.assertEqual(len(fetch_calls), 4)
            self.assertEqual(res4["sourceMode"], "rss_live")

            # 3. Graceful fallback to 12 curated presets on network error
            clear_news_cache()
            err_cache = Path(tmpdir) / "news_rss_err_cache.json"

            def _failing_fetcher(url: str, timeout: float = 5.0) -> str:
                raise urllib.error.URLError("offline")

            res_fallback = fetch_daily_news(
                preset_path,
                cache_path=err_cache,
                allow_network=True,
                force_refresh=False,
                fetcher=_failing_fetcher,
                today="2026-12-29",
                feeds=custom_feeds,
            )
            self.assertEqual(res_fallback["sourceMode"], "preset_fallback")
            self.assertEqual(res_fallback["liveCount"], 0)
            self.assertEqual(res_fallback["presetCount"], 12)
            self.assertEqual(len(res_fallback["items"]), 12)

            # 4. HTTP GET /api/v1/news?refresh=true with live RSS enabled returns sourceMode & cachedDate
            clear_news_cache()
            http_cache = Path(tmpdir) / "http_rss_cache.json"
            with mock.patch.dict(os.environ, {"AGRO_ALLOW_LIVE_RSS": "1"}, clear=False), \
                 mock.patch.object(news_rss_service, "DEFAULT_CACHE_PATH", http_cache), \
                 mock.patch.object(news_rss_service, "_default_fetch_url", side_effect=_fake_fetcher):
                st_live, live_data = self._request("GET", "/api/v1/news?refresh=true")
                self.assertEqual(st_live, 200)
                self.assertEqual(live_data["sourceMode"], "rss_live")
                self.assertRegex(str(live_data["cachedDate"]), r"^\d{4}-\d{2}-\d{2}$")
                self.assertGreater(live_data["count"], 12)
                self.assertTrue(
                    any("sầu riêng" in item["title"].lower() for item in live_data["items"])
                )

    def test_19_email_otp_request_cooldown_smtp_lockout_and_migration(self) -> None:
        # 1. Legacy users_profiles table without new auth columns safely migrates
        with tempfile.TemporaryDirectory() as tmpdir:
            legacy_path = Path(tmpdir) / "legacy.db"
            conn = sqlite3.connect(str(legacy_path))
            conn.executescript(
                """
                CREATE TABLE users_profiles (
                    id TEXT PRIMARY KEY,
                    email TEXT UNIQUE,
                    password_hash TEXT,
                    token TEXT UNIQUE,
                    display_name TEXT NOT NULL,
                    location_name TEXT NOT NULL DEFAULT 'Đà Lạt',
                    latitude REAL NOT NULL DEFAULT 11.94,
                    longitude REAL NOT NULL DEFAULT 108.45,
                    role TEXT NOT NULL DEFAULT 'farmer',
                    is_verified_expert INTEGER NOT NULL DEFAULT 0,
                    created_at TEXT NOT NULL
                );
                INSERT INTO users_profiles (id, email, display_name, created_at)
                VALUES ('u1', 'old@agrilib.vn', 'Nông dân cũ', '2026-01-01T00:00:00Z');
                """
            )
            conn.commit()
            conn.close()

            migrated_db = Database(legacy_path)
            with migrated_db.connect() as mconn:
                cols = {
                    r["name"]
                    for r in mconn.execute("PRAGMA table_info(users_profiles)").fetchall()
                }
                for expected_col in (
                    "google_sub",
                    "auth_provider",
                    "email_verified",
                    "avatar_url",
                    "updated_at",
                ):
                    self.assertIn(expected_col, cols)
                tables = {
                    r["name"]
                    for r in mconn.execute(
                        "SELECT name FROM sqlite_master WHERE type='table'"
                    ).fetchall()
                }
                self.assertIn("auth_otps", tables)

        # 2. Request OTP returns dev_preview when SMTP is unconfigured + enforces 45s cooldown
        email = "otp.lockout@example.com"
        st, otp_res = self._request(
            "POST",
            "/api/v1/auth/otp/request",
            {"email": email, "purpose": "register"},
        )
        self.assertEqual(st, 200)
        self.assertTrue(otp_res["sent"])
        self.assertEqual(otp_res["deliveryMode"], "dev_preview")
        self.assertRegex(str(otp_res["devOtpCode"]), r"^\d{6}$")
        valid_code = otp_res["devOtpCode"]

        st_cool, cool_res = self._request(
            "POST",
            "/api/v1/auth/otp/request",
            {"email": email, "purpose": "register"},
        )
        self.assertEqual(st_cool, 429)
        self.assertGreaterEqual(cool_res["retryAfterSeconds"], 1)

        # 3. 5 wrong OTP attempts lock out even the correct OTP code
        wrong_code = "000000" if valid_code != "000000" else "999999"
        for attempt in range(1, 5):
            st_bad, bad_res = self._request(
                "POST",
                "/api/v1/auth/otp/verify",
                {"email": email, "purpose": "register", "otpCode": wrong_code},
            )
            self.assertEqual(st_bad, 400)
            self.assertEqual(bad_res["attemptsRemaining"], 5 - attempt)

        st_fifth, fifth_res = self._request(
            "POST",
            "/api/v1/auth/otp/verify",
            {"email": email, "purpose": "register", "otpCode": wrong_code},
        )
        self.assertEqual(st_fifth, 429)
        self.assertEqual(fifth_res["attemptsRemaining"], 0)

        st_locked, _ = self._request(
            "POST",
            "/api/v1/auth/otp/verify",
            {"email": email, "purpose": "register", "otpCode": valid_code},
        )
        self.assertEqual(st_locked, 429)

        # 4. Expired OTP fails with 400 and SMTP sender omits devOtpCode
        sent_messages: list = []
        with mock.patch.dict(
            os.environ,
            {"SMTP_HOST": "smtp.example.com", "SMTP_FROM": "noreply@agrilib.vn"},
            clear=False,
        ):
            smtp_res = auth_service.request_email_otp(
                self.db,
                "smtp.farmer@example.com",
                "register",
                cooldown_seconds=0,
                email_sender=sent_messages.append,
            )
        self.assertEqual(smtp_res["deliveryMode"], "smtp")
        self.assertNotIn("devOtpCode", smtp_res)
        self.assertEqual(len(sent_messages), 1)
        self.assertEqual(sent_messages[0]["To"], "smtp.farmer@example.com")

        with self.db.connect() as conn:
            past_iso = (datetime.now(timezone.utc) - timedelta(minutes=15)).isoformat()
            conn.execute(
                "UPDATE auth_otps SET expires_at = ? WHERE email = ?",
                (past_iso, "smtp.farmer@example.com"),
            )
        with self.assertRaises(auth_service.AuthValidationError):
            auth_service.verify_email_otp(
                self.db, "smtp.farmer@example.com", "register", "123456"
            )

    def test_20_otp_register_me_change_password_reset_and_logout(self) -> None:
        email = "farmer.otp@example.com"
        st, otp_res = self._request(
            "POST",
            "/api/v1/auth/otp/request",
            {"email": email, "purpose": "register"},
        )
        self.assertEqual(st, 200)
        reg_otp = otp_res["devOtpCode"]

        # Non-consuming verify check works
        st_v, v_res = self._request(
            "POST",
            "/api/v1/auth/otp/verify",
            {"email": email, "purpose": "register", "otpCode": reg_otp},
        )
        self.assertEqual(st_v, 200)
        self.assertTrue(v_res["verified"])

        # Weak password rejected on OTP registration
        st_weak, _ = self._request(
            "POST",
            "/api/v1/auth/register",
            {
                "email": email,
                "password": "weak",
                "displayName": "Nguyễn Minh",
                "otpCode": reg_otp,
            },
        )
        self.assertEqual(st_weak, 400)

        # Strong password + valid OTP succeeds and consumes OTP
        st_reg, reg = self._request(
            "POST",
            "/api/v1/auth/register",
            {
                "email": email,
                "password": "AgriLib2026",
                "displayName": "Nguyễn Minh",
                "locationName": "Đà Lạt, Lâm Đồng",
                "otpCode": reg_otp,
            },
        )
        self.assertEqual(st_reg, 201)
        self.assertTrue(reg["emailVerified"])
        self.assertEqual(reg["authProvider"], "local")
        self.assertEqual(reg["displayName"], "Nguyễn Minh")
        self.assertEqual(reg["locationName"], "Đà Lạt, Lâm Đồng")
        self.assertEqual(reg["role"], "farmer")
        self.assertTrue(reg["hasPassword"])
        token_1 = reg["token"]

        # Duplicate register OTP request -> 409
        st_dup_otp, _ = self._request(
            "POST",
            "/api/v1/auth/otp/request",
            {"email": email, "purpose": "register"},
        )
        self.assertEqual(st_dup_otp, 409)

        # /auth/me requires real authenticated non-guest Bearer token
        st_no_auth, _ = self._request("GET", "/api/v1/auth/me")
        self.assertEqual(st_no_auth, 401)
        with self.db.connect() as conn:
            guest_token = conn.execute(
                "SELECT token FROM users_profiles WHERE id = ?", (DEFAULT_USER_ID,)
            ).fetchone()["token"]
        st_guest_me, _ = self._request("GET", "/api/v1/auth/me", token=guest_token)
        self.assertEqual(st_guest_me, 401)

        st_me, me = self._request("GET", "/api/v1/auth/me", token=token_1)
        self.assertEqual(st_me, 200)
        self.assertEqual(me["email"], email)
        self.assertTrue(me["emailVerified"])

        # Change password requires auth + OTP + valid currentPassword, and rotates token
        st_unauth_cp, _ = self._request(
            "POST",
            "/api/v1/auth/change-password",
            {"currentPassword": "AgriLib2026", "newPassword": "NewPass2027", "otpCode": "123456"},
        )
        self.assertEqual(st_unauth_cp, 401)

        st_cp_otp, cp_otp_res = self._request(
            "POST",
            "/api/v1/auth/otp/request",
            {"purpose": "change_password"},
            token=token_1,
        )
        self.assertEqual(st_cp_otp, 200)
        cp_otp = cp_otp_res["devOtpCode"]

        st_bad_cp, _ = self._request(
            "POST",
            "/api/v1/auth/change-password",
            {
                "currentPassword": "WrongPassword1",
                "newPassword": "NewPass2027",
                "otpCode": cp_otp,
            },
            token=token_1,
        )
        self.assertEqual(st_bad_cp, 401)

        st_cp, cp_res = self._request(
            "POST",
            "/api/v1/auth/change-password",
            {
                "currentPassword": "AgriLib2026",
                "newPassword": "NewPass2027",
                "otpCode": cp_otp,
            },
            token=token_1,
        )
        self.assertEqual(st_cp, 200)
        self.assertEqual(cp_res["status"], "password_changed")
        token_2 = cp_res["token"]
        self.assertNotEqual(token_2, token_1)

        # Old token immediately invalidated
        st_old_me, _ = self._request("GET", "/api/v1/auth/me", token=token_1)
        self.assertEqual(st_old_me, 401)
        st_new_me, _ = self._request("GET", "/api/v1/auth/me", token=token_2)
        self.assertEqual(st_new_me, 200)

        # Forgot / reset password with OTP rotates token and updates login credentials
        st_unknown_rp, _ = self._request(
            "POST",
            "/api/v1/auth/otp/request",
            {"email": "missing@example.com", "purpose": "reset_password"},
        )
        self.assertEqual(st_unknown_rp, 404)

        st_rp_otp, rp_otp_res = self._request(
            "POST",
            "/api/v1/auth/otp/request",
            {"email": email, "purpose": "reset_password"},
        )
        self.assertEqual(st_rp_otp, 200)
        rp_otp = rp_otp_res["devOtpCode"]

        st_rp, rp_res = self._request(
            "POST",
            "/api/v1/auth/reset-password",
            {
                "email": email,
                "otpCode": rp_otp,
                "newPassword": "ResetPass2028",
            },
        )
        self.assertEqual(st_rp, 200)
        self.assertEqual(rp_res["status"], "password_reset")
        token_3 = rp_res["token"]
        self.assertNotEqual(token_3, token_2)

        st_old_login, _ = self._request(
            "POST",
            "/api/v1/auth/login",
            {"email": email, "password": "NewPass2027"},
        )
        self.assertEqual(st_old_login, 401)

        st_new_login, login_res = self._request(
            "POST",
            "/api/v1/auth/login",
            {"email": email, "password": "ResetPass2028"},
        )
        self.assertEqual(st_new_login, 200)
        self.assertEqual(login_res["token"], token_3)

        # Logout rotates token and revokes current session
        st_logout, logout_res = self._request(
            "POST", "/api/v1/auth/logout", {}, token=token_3
        )
        self.assertEqual(st_logout, 200)
        self.assertEqual(logout_res["status"], "logged_out")
        st_after_logout, _ = self._request("GET", "/api/v1/auth/me", token=token_3)
        self.assertEqual(st_after_logout, 401)

    def test_21_google_oauth_verification_and_client_id_enforcement(self) -> None:
        # 1. Dev Google preview token works when GOOGLE_CLIENT_ID is empty
        with mock.patch.dict(
            os.environ, {"GOOGLE_CLIENT_ID": "", "AGRO_ALLOW_DEV_GOOGLE": "1"}, clear=False
        ):
            st_g1, g1 = self._request(
                "POST",
                "/api/v1/auth/google",
                {"idToken": "dev_google:hoa.nguyen@gmail.com:Nguyễn Thị Hoa"},
            )
        self.assertEqual(st_g1, 200)
        self.assertEqual(g1["authProvider"], "google")
        self.assertTrue(g1["emailVerified"])
        self.assertEqual(g1["email"], "hoa.nguyen@gmail.com")
        self.assertEqual(g1["displayName"], "Nguyễn Thị Hoa")
        self.assertFalse(g1["hasPassword"])
        g_token = g1["token"]

        # Google user without password can set local password via OTP without currentPassword
        st_cp_otp, cp_otp_res = self._request(
            "POST",
            "/api/v1/auth/otp/request",
            {"purpose": "change_password"},
            token=g_token,
        )
        self.assertEqual(st_cp_otp, 200)
        st_set_pw, set_pw_res = self._request(
            "POST",
            "/api/v1/auth/change-password",
            {
                "currentPassword": "",
                "newPassword": "GoogleLinked2027",
                "otpCode": cp_otp_res["devOtpCode"],
            },
            token=g_token,
        )
        self.assertEqual(st_set_pw, 200)
        self.assertTrue(set_pw_res["hasPassword"])

        # 2. Production GOOGLE_CLIENT_ID rejects dev_google and mismatched aud, accepts valid Google tokeninfo
        class _FakeTokenInfoResp:
            def __init__(self, payload: dict) -> None:
                self._raw = json.dumps(payload).encode("utf-8")

            def read(self) -> bytes:
                return self._raw

            def __enter__(self) -> "_FakeTokenInfoResp":
                return self

            def __exit__(self, exc_type, exc, tb) -> bool:
                return False

        def _fake_tokeninfo_urlopen(req, timeout=8.0):
            if "wrong_aud_token" in req.full_url:
                return _FakeTokenInfoResp(
                    {
                        "sub": "google-sub-999",
                        "email": "prod.user@gmail.com",
                        "email_verified": "true",
                        "name": "Prod User",
                        "aud": "other-client-id.apps.googleusercontent.com",
                    }
                )
            if "unverified_token" in req.full_url:
                return _FakeTokenInfoResp(
                    {
                        "sub": "google-sub-888",
                        "email": "unverified@gmail.com",
                        "email_verified": "false",
                        "name": "Unverified",
                        "aud": "agrilib-client.apps.googleusercontent.com",
                    }
                )
            return _FakeTokenInfoResp(
                {
                    "sub": "google-sub-12345",
                    "email": "prod.farmer@gmail.com",
                    "email_verified": "true",
                    "name": "Trần Văn Bình",
                    "picture": "https://example.com/avatar.png",
                    "aud": "agrilib-client.apps.googleusercontent.com",
                }
            )

        with mock.patch.dict(
            os.environ,
            {"GOOGLE_CLIENT_ID": "agrilib-client.apps.googleusercontent.com"},
            clear=False,
        ), mock.patch.object(
            auth_service.urllib.request, "urlopen", side_effect=_fake_tokeninfo_urlopen
        ):
            st_dev_blocked, _ = self._request(
                "POST",
                "/api/v1/auth/google",
                {"idToken": "dev_google:hacker@gmail.com:Hacker"},
            )
            self.assertEqual(st_dev_blocked, 401)

            st_wrong_aud, _ = self._request(
                "POST",
                "/api/v1/auth/google",
                {"idToken": "wrong_aud_token"},
            )
            self.assertEqual(st_wrong_aud, 401)

            st_unverified, _ = self._request(
                "POST",
                "/api/v1/auth/google",
                {"idToken": "unverified_token"},
            )
            self.assertEqual(st_unverified, 401)

            st_ok, ok_google = self._request(
                "POST",
                "/api/v1/auth/google",
                {"idToken": "valid_google_jwt_token"},
            )
            self.assertEqual(st_ok, 200)
            self.assertEqual(ok_google["email"], "prod.farmer@gmail.com")
            self.assertEqual(ok_google["displayName"], "Trần Văn Bình")
            self.assertEqual(ok_google["avatarUrl"], "https://example.com/avatar.png")
            self.assertEqual(ok_google["authProvider"], "google")
            self.assertTrue(ok_google["emailVerified"])

    def test_22_plain_username_and_facebook_no_otp(self) -> None:
        # 1. Plain username validation & short password rejection (no OTP required)
        st_bad_u, _ = self._request(
            "POST",
            "/api/v1/auth/register-username",
            {"username": "ab", "password": "secret123"},
        )
        self.assertEqual(st_bad_u, 400)

        st_bad_pw, _ = self._request(
            "POST",
            "/api/v1/auth/register-username",
            {"username": "nongdan_1", "password": "12345"},
        )
        self.assertEqual(st_bad_pw, 400)

        # 2. Register two plain username accounts (both with NULL email) -> no email UNIQUE collision
        st_u1, u1 = self._request(
            "POST",
            "/api/v1/auth/register-username",
            {
                "username": "NongDan.01",
                "password": "matkhau6",
                "displayName": "Nguyễn Văn A",
            },
        )
        self.assertEqual(st_u1, 201)
        self.assertEqual(u1["authProvider"], "username")
        self.assertEqual(u1["username"], "nongdan.01")
        self.assertEqual(u1["email"], "")
        self.assertEqual(u1["phone"], "")
        self.assertTrue(u1["token"])

        st_u2, u2 = self._request(
            "POST",
            "/api/v1/auth/register-username",
            {"username": "nongdan_02", "password": "matkhau7"},
        )
        self.assertEqual(st_u2, 201)
        self.assertEqual(u2["username"], "nongdan_02")

        # Duplicate username -> 409
        st_dup, _ = self._request(
            "POST",
            "/api/v1/auth/register-username",
            {"username": "nongdan.01", "password": "matkhau9"},
        )
        self.assertEqual(st_dup, 409)

        # Login with username or identifier -> 200; wrong password -> 401
        st_wrong_pw, _ = self._request(
            "POST",
            "/api/v1/auth/login",
            {"identifier": "nongdan.01", "password": "sai"},
        )
        self.assertEqual(st_wrong_pw, 401)

        st_ok_login, login_res = self._request(
            "POST",
            "/api/v1/auth/login",
            {"username": "nongdan.01", "password": "matkhau6"},
        )
        self.assertEqual(st_ok_login, 200)
        self.assertEqual(login_res["token"], u1["token"])

        st_me, me = self._request("GET", "/api/v1/auth/me", token=u1["token"])
        self.assertEqual(st_me, 200)
        self.assertEqual(me["username"], "nongdan.01")

        # 3. Facebook direct login without OTP (multiple accounts without email work cleanly)
        st_fb1, fb1 = self._request(
            "POST",
            "/api/v1/auth/facebook",
            {"facebookId": "fb_1001", "displayName": "Minh Facebook"},
        )
        self.assertEqual(st_fb1, 200)
        self.assertEqual(fb1["authProvider"], "facebook")
        self.assertEqual(fb1["displayName"], "Minh Facebook")
        self.assertEqual(fb1["email"], "")
        self.assertTrue(fb1["token"])

        st_fb2, fb2 = self._request(
            "POST",
            "/api/v1/auth/facebook",
            {"facebookId": "fb_1002", "displayName": "Lan Facebook"},
        )
        self.assertEqual(st_fb2, 200)
        self.assertNotEqual(fb2["userId"], fb1["userId"])

        # Re-login same facebook_id rotates token and updates same user
        st_fb1_again, fb1_again = self._request(
            "POST",
            "/api/v1/auth/facebook",
            {
                "facebookId": "fb_1001",
                "displayName": "Minh Facebook",
                "email": "minh.fb@example.com",
            },
        )
        self.assertEqual(st_fb1_again, 200)
        self.assertEqual(fb1_again["userId"], fb1["userId"])
        self.assertEqual(fb1_again["email"], "minh.fb@example.com")
        self.assertNotEqual(fb1_again["token"], fb1["token"])

    def test_23_google_and_phone_email_otp_enforcement(self) -> None:
        # 1. Google login with requireOtp=True enforces 'login_google' Email OTP
        google_email = "google.otp.new@gmail.com"
        with mock.patch.dict(
            os.environ, {"GOOGLE_CLIENT_ID": "", "AGRO_ALLOW_DEV_GOOGLE": "1"}, clear=False
        ):
            st_no_otp, _ = self._request(
                "POST",
                "/api/v1/auth/google",
                {
                    "idToken": f"dev_google:{google_email}:Lê Google OTP",
                    "requireOtp": True,
                },
            )
            self.assertEqual(st_no_otp, 400)

            # Request 'login_google' OTP works even when email is not registered yet
            st_g_otp, g_otp_res = self._request(
                "POST",
                "/api/v1/auth/otp/request",
                {"email": google_email, "purpose": "login_google"},
            )
            self.assertEqual(st_g_otp, 200)
            g_code = g_otp_res["devOtpCode"]

            st_bad_otp, _ = self._request(
                "POST",
                "/api/v1/auth/google",
                {
                    "idToken": f"dev_google:{google_email}:Lê Google OTP",
                    "requireOtp": True,
                    "otpCode": "000000" if g_code != "000000" else "999999",
                },
            )
            self.assertEqual(st_bad_otp, 400)

            st_ok_g, ok_g = self._request(
                "POST",
                "/api/v1/auth/google",
                {
                    "idToken": f"dev_google:{google_email}:Lê Google OTP",
                    "requireOtp": True,
                    "otpCode": g_code,
                },
            )
            self.assertEqual(st_ok_g, 200)
            self.assertEqual(ok_g["authProvider"], "google")
            self.assertTrue(ok_g["emailVerified"])

            # OTP consumed -> replay fails
            st_replay_g, _ = self._request(
                "POST",
                "/api/v1/auth/google",
                {
                    "idToken": f"dev_google:{google_email}:Lê Google OTP",
                    "requireOtp": True,
                    "otpCode": g_code,
                },
            )
            self.assertEqual(st_replay_g, 400)

        # 2. Phone + Email OTP ('login_phone') validates VN phone and consumes OTP
        phone_email = "phone.farmer@example.com"
        st_p_otp, p_otp_res = self._request(
            "POST",
            "/api/v1/auth/otp/request",
            {"email": phone_email, "purpose": "login_phone"},
        )
        self.assertEqual(st_p_otp, 200)
        p_code = p_otp_res["devOtpCode"]

        # Invalid VN phone rejected without consuming valid OTP
        st_bad_phone, _ = self._request(
            "POST",
            "/api/v1/auth/phone",
            {
                "phone": "12345",
                "email": phone_email,
                "otpCode": p_code,
            },
        )
        self.assertEqual(st_bad_phone, 400)

        # Wrong OTP rejected
        st_wrong_p_otp, _ = self._request(
            "POST",
            "/api/v1/auth/phone",
            {
                "phone": "+84912345678",
                "email": phone_email,
                "otpCode": "000000" if p_code != "000000" else "999999",
            },
        )
        self.assertEqual(st_wrong_p_otp, 400)

        # Valid +84 phone normalized to 0912345678 + valid OTP logs in cleanly
        st_phone_ok, phone_res = self._request(
            "POST",
            "/api/v1/auth/phone",
            {
                "phone": "+84912345678",
                "email": phone_email,
                "otpCode": p_code,
                "displayName": "Trần SĐT",
            },
        )
        self.assertEqual(st_phone_ok, 200)
        self.assertEqual(phone_res["authProvider"], "phone")
        self.assertEqual(phone_res["phone"], "0912345678")
        self.assertEqual(phone_res["email"], phone_email)
        self.assertTrue(phone_res["emailVerified"])
        self.assertTrue(phone_res["token"])

        # Profile endpoints include username and phone
        st_me, me = self._request("GET", "/api/v1/auth/me", token=phone_res["token"])
        self.assertEqual(st_me, 200)
        self.assertEqual(me["phone"], "0912345678")
        self.assertIn("username", me)

        st_prof, prof = self._request(
            "GET", "/api/v1/me/profile", token=phone_res["token"]
        )
        self.assertEqual(st_prof, 200)
        self.assertEqual(prof["phone"], "0912345678")
        self.assertIn("username", prof)


if __name__ == "__main__":
    unittest.main(verbosity=2)
