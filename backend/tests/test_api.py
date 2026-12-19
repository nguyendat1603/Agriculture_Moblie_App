import http.client
import json
import sys
import tempfile
import threading
import unittest
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parent.parent
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from db import Database
from server import create_server


class AgroRestApiTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls._tmpdir = tempfile.TemporaryDirectory()
        cls.db = Database(Path(cls._tmpdir.name) / "test.db")
        cls.server = create_server(
            "127.0.0.1", 0, db=cls.db, allow_weather_network=False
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

    def test_03_weather_advisory_and_nutrition_recipes(self) -> None:
        status, w = self._request("GET", "/api/v1/weather/advisory?city=da_lat")
        self.assertEqual(status, 200)
        self.assertIn("sprayWindow", w)
        self.assertIn("fungalRisk", w)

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

        status, search_news = self._request("GET", "/api/v1/news?q=moc+suong")
        self.assertEqual(status, 200)
        self.assertGreaterEqual(search_news["count"], 1)
        self.assertTrue(any(n["id"] == "news_02" for n in search_news["items"]))

        cat_q = "C%E1%BA%A3nh+b%C3%A1o+d%E1%BB%8Bch+h%E1%BA%A1i"
        status, cat_news = self._request("GET", f"/api/v1/news?category={cat_q}")
        self.assertEqual(status, 200)
        self.assertEqual(cat_news["count"], 3)
        self.assertTrue(all(n["category"] == "Cảnh báo dịch hại" for n in cat_news["items"]))


if __name__ == "__main__":
    unittest.main(verbosity=2)
