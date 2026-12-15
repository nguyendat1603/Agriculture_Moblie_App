#!/usr/bin/env python3
"""
ETL & Seed Generator cho Thư viện Nông học Mở (100% Dữ liệu mở hợp pháp).
Nguồn tham chiếu:
  - FAO EcoCrop Database (ngưỡng pH, chu kỳ sinh trưởng, điều kiện sinh thái)
  - EPPO Global Database (mã EPPO chuẩn quốc tế, danh pháp khoa học & cây ký chủ)
  - CABI PlantwisePlus Knowledge Bank & Tài liệu Khuyến nông Việt Nam

Đầu ra:
  1. assets/presets/crops_library.json      (25 loại cây trồng + 100 giai đoạn)
  2. assets/presets/diseases_library.json   (40 sâu bệnh & rối loạn dinh dưỡng)
  3. assets/presets/tips_library.json       (12 mẹo canh tác)
  4. supabase/migrations/002_seed_open_agri_data.sql
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parent.parent
ASSETS_DIR = ROOT / "assets" / "presets"
MIGRATIONS_DIR = ROOT / "supabase" / "migrations"


def _make_stages(
    cycle_max: int,
    s1: tuple[float, float, list[str]],
    s2: tuple[float, float, list[str]],
    s3: tuple[float, float, list[str]],
    s4: tuple[float, float, list[str]],
) -> list[dict[str, Any]]:
    d1 = max(7, round(cycle_max * 0.20))
    d2 = max(d1 + 7, round(cycle_max * 0.55))
    d3 = max(d2 + 7, round(cycle_max * 0.78))
    return [
        {
            "stageCode": "seedling",
            "title": "Cây con",
            "dayStart": 1,
            "dayEnd": d1,
            "duration": f"Ngày 1 – {d1}",
            "idealPh": s1[0],
            "idealEc": s1[1],
            "tips": s1[2],
        },
        {
            "stageCode": "vegetative",
            "title": "Sinh trưởng",
            "dayStart": d1 + 1,
            "dayEnd": d2,
            "duration": f"Ngày {d1 + 1} – {d2}",
            "idealPh": s2[0],
            "idealEc": s2[1],
            "tips": s2[2],
        },
        {
            "stageCode": "flowering",
            "title": "Ra hoa / Tạo tán",
            "dayStart": d2 + 1,
            "dayEnd": d3,
            "duration": f"Ngày {d2 + 1} – {d3}",
            "idealPh": s3[0],
            "idealEc": s3[1],
            "tips": s3[2],
        },
        {
            "stageCode": "fruiting",
            "title": "Nuôi quả / Thu hoạch",
            "dayStart": d3 + 1,
            "dayEnd": cycle_max,
            "duration": f"Ngày {d3 + 1} – {cycle_max}",
            "idealPh": s4[0],
            "idealEc": s4[1],
            "tips": s4[2],
        },
    ]


CROPS: list[dict[str, Any]] = [
    # --- RAU ĂN LÁ (8) ---
    {
        "id": "lettuce",
        "slug": "rau-xa-lach",
        "nameVi": "Rau xà lách",
        "nameEn": "Lettuce",
        "scientificName": "Lactuca sativa",
        "category": "Rau ăn lá",
        "emoji": "🥬",
        "cycleDaysMin": 35,
        "cycleDaysMax": 45,
        "phMin": 5.8,
        "phMax": 6.0,
        "ecMin": 0.8,
        "ecMax": 1.3,
        "sensitivityFactor": 2.0,
        "expertPhHighPenalty": 0.2,
        "sunlight": "Nắng nhẹ / Mát",
        "watering": "2 lần / ngày",
        "shortSummary": "Rau thân mềm, rễ rất nhạy cảm với EC cao; cần hạ nồng độ phân vào ngày nắng.",
        "accentHex": "#1B8A4C",
        "tintHex": "#EAF7EF",
        "sourceRef": "FAO EcoCrop (Lactuca sativa) & Khuyến nông VN",
        "stages": _make_stages(
            45,
            (5.8, 0.8, ["Dùng dung dịch loãng EC ~0.8 để tránh cháy rễ non.", "Giữ nhiệt độ mát dưới 25°C giúp nảy mầm đều."]),
            (5.8, 1.2, ["Duy trì pH 5.8 giúp hấp thụ Canxi tốt, ngừa cháy rìa lá.", "Tránh tưới đẫm ban đêm để phòng thối nhũn."]),
            (6.0, 1.3, ["Bổ sung ánh sáng dịu và thông gió tốt để búp cuộn chặt.", "Hạn chế đạm thừa vào ngày nóng tránh mềm thân."]),
            (6.0, 1.1, ["Giảm nhẹ EC 5 ngày trước thu hoạch giúp rau giòn ngọt.", "Thu hoạch vào sáng sớm để giữ lá tươi lâu."]),
        ),
    },
    {
        "id": "mustard",
        "slug": "rau-cai-ngot",
        "nameVi": "Rau cải ngọt",
        "nameEn": "Choy sum",
        "scientificName": "Brassica rapa var. parachinensis",
        "category": "Rau ăn lá",
        "emoji": "🌿",
        "cycleDaysMin": 30,
        "cycleDaysMax": 35,
        "phMin": 6.2,
        "phMax": 6.4,
        "ecMin": 1.2,
        "ecMax": 1.8,
        "sensitivityFactor": 1.0,
        "expertPhHighPenalty": 0.0,
        "sunlight": "Nắng trung bình",
        "watering": "2 lần / ngày",
        "shortSummary": "Lớn nhanh, chịu thiếu hụt ngắn hạn tốt, ưa dinh dưỡng khá đậm giai đoạn vươn bẹ.",
        "accentHex": "#0D9488",
        "tintHex": "#E8FAF8",
        "sourceRef": "FAO EcoCrop (Brassica rapa) & Khuyến nông VN",
        "stages": _make_stages(
            35,
            (6.2, 1.2, ["Tỉa thưa cây yếu khi có 2–3 lá thật.", "Che lưới ngăn bọ nhảy đục lỗ lá non."]),
            (6.4, 1.8, ["Cung cấp đủ Đạm và nước để bẹ mọng, không bị xơ.", "Kiểm tra mặt dưới lá thường xuyên phòng sâu tơ."]),
            (6.4, 2.0, ["Giữ ẩm đều giúp thân vươn cao, lá xanh đậm.", "Tránh để khô hạn khiến cây trổ hoa sớm."]),
            (6.3, 1.6, ["Ngưng bón phân đạm ít nhất 7 ngày trước thu hoạch.", "Thu hoạch trước khi ngồng hoa nở rộ."]),
        ),
    },
    {
        "id": "water_spinach",
        "slug": "rau-muong",
        "nameVi": "Rau muống",
        "nameEn": "Water spinach",
        "scientificName": "Ipomoea aquatica",
        "category": "Rau ăn lá",
        "emoji": "🌱",
        "cycleDaysMin": 25,
        "cycleDaysMax": 32,
        "phMin": 6.0,
        "phMax": 6.5,
        "ecMin": 1.2,
        "ecMax": 2.1,
        "sensitivityFactor": 0.9,
        "expertPhHighPenalty": 0.0,
        "sunlight": "Nắng nhiều",
        "watering": "Ưa ẩm cao",
        "shortSummary": "Sức sống khỏe, chịu nhiệt tốt, tái sinh nhanh sau mỗi lứa cắt.",
        "accentHex": "#15803D",
        "tintHex": "#ECFDF3",
        "sourceRef": "FAO EcoCrop (Ipomoea aquatica)",
        "stages": _make_stages(
            32,
            (6.0, 1.2, ["Ngâm hạt nước ấm 6 giờ trước gieo để nảy mầm nhanh.", "Giữ mặt luống luôn ẩm trong tuần đầu."]),
            (6.3, 1.9, ["Tăng Đạm và giữ ẩm cao giúp ngọn non vươn dài.", "Làm sạch cỏ dại để hạn chế rầy mềm."]),
            (6.4, 2.1, ["Bổ sung Kali nhẹ giúp thân cứng, lá xanh bóng.", "Phòng bệnh rỉ trắng khi trời mưa nhiều."]),
            (6.3, 1.8, ["Cắt cách gốc 3–4 cm để cây nảy chồi cho lứa tiếp theo.", "Bón phục hồi sau cắt 3 ngày."]),
        ),
    },
    {
        "id": "bok_choy",
        "slug": "cai-thia",
        "nameVi": "Cải thìa (Cải chíp)",
        "nameEn": "Bok choy",
        "scientificName": "Brassica rapa subsp. chinensis",
        "category": "Rau ăn lá",
        "emoji": "🥬",
        "cycleDaysMin": 35,
        "cycleDaysMax": 45,
        "phMin": 6.0,
        "phMax": 6.6,
        "ecMin": 1.2,
        "ecMax": 1.8,
        "sensitivityFactor": 1.1,
        "expertPhHighPenalty": 0.1,
        "sunlight": "Nắng trung bình",
        "watering": "Đều ẩm mỗi ngày",
        "shortSummary": "Bẹ trắng mọng, dễ trồng quanh năm, cần phòng bọ nhảy và thối nhũn gốc.",
        "accentHex": "#059669",
        "tintHex": "#E8FBF3",
        "sourceRef": "FAO EcoCrop (Brassica rapa)",
        "stages": _make_stages(
            45,
            (6.0, 1.1, ["Giữ khoảng cách 15 cm để bẹ nở tròn đều.", "Tưới phun sương nhẹ tránh dập lá mầm."]),
            (6.3, 1.6, ["Bổ sung Canxi và Bo giúp cuống giòn, không nứt.", "Vệ sinh lá gốc giảm độ ẩm sát đất."]),
            (6.4, 1.8, ["Giữ EC ổn định để cây tăng trọng nhanh.", "Kiểm tra sâu xanh bướm trắng định kỳ."]),
            (6.3, 1.5, ["Thu hoạch cả gốc khi bẹ chắc và lá mở đều.", "Tránh tưới đẫm sát ngày thu hoạch."]),
        ),
    },
    {
        "id": "spinach",
        "slug": "cai-bo-xoi",
        "nameVi": "Cải bó xôi",
        "nameEn": "Spinach",
        "scientificName": "Spinacia oleracea",
        "category": "Rau ăn lá",
        "emoji": "🍃",
        "cycleDaysMin": 40,
        "cycleDaysMax": 50,
        "phMin": 6.0,
        "phMax": 6.8,
        "ecMin": 1.0,
        "ecMax": 1.8,
        "sensitivityFactor": 1.5,
        "expertPhHighPenalty": 0.2,
        "sunlight": "Mát, nắng dịu",
        "watering": "Ẩm nhẹ, thoát nước tốt",
        "shortSummary": "Giàu sắt, ưa khí hậu mát mẻ (16–22°C), nhạy cảm với đất quá chua (pH < 5.8).",
        "accentHex": "#166534",
        "tintHex": "#EAF7EE",
        "sourceRef": "FAO EcoCrop (Spinacia oleracea)",
        "stages": _make_stages(
            50,
            (6.2, 1.0, ["Không để pH dưới 6.0 vì cây rất dễ còi cọc.", "Ủ lạnh hạt 24 giờ giúp nảy mầm tốt ở vùng ấm."]),
            (6.4, 1.6, ["Cung cấp đủ vi lượng Sắt và Magie cho lá xanh dày.", "Che lưới cắt nắng 30% vào buổi trưa."]),
            (6.5, 1.8, ["Duy trì tưới gốc, tránh đọng nước trên phiến lá.", "Phòng nấm sương mai trong thời tiết ẩm."]),
            (6.4, 1.4, ["Tỉa lá ngoài trước hoặc thu cả bụi khi lá dài 15–20 cm.", "Bảo quản mát ngay sau khi cắt."]),
        ),
    },
    {
        "id": "cabbage",
        "slug": "bap-cai",
        "nameVi": "Bắp cải",
        "nameEn": "Cabbage",
        "scientificName": "Brassica oleracea var. capitata",
        "category": "Rau ăn lá",
        "emoji": "🥬",
        "cycleDaysMin": 75,
        "cycleDaysMax": 95,
        "phMin": 6.0,
        "phMax": 6.8,
        "ecMin": 1.4,
        "ecMax": 2.4,
        "sensitivityFactor": 1.1,
        "expertPhHighPenalty": 0.1,
        "sunlight": "Nắng trung bình",
        "watering": "Đều ẩm, tránh nứt bắp",
        "shortSummary": "Cần giai đoạn trải lá mạnh trước khi cuốn bắp; dễ bị sâu tơ và thối đen gân lá.",
        "accentHex": "#15803D",
        "tintHex": "#E9F8EF",
        "sourceRef": "FAO EcoCrop & CABI PlantwisePlus",
        "stages": _make_stages(
            95,
            (6.2, 1.3, ["Trồng cây con có 4–5 lá thật, lấp đất ngang cổ rễ.", "Giữ ẩm đều 10 ngày đầu cho cây bén rễ."]),
            (6.4, 1.9, ["Tăng Đạm và Lân giúp bộ lá ngoài xòe rộng.", "Bẫy bướm và kiểm tra sâu tơ mỗi tuần."]),
            (6.5, 2.3, ["Giai đoạn vào cuốn cần bổ sung Kali và Canxi.", "Phòng bệnh thối nhũn vi khuẩn khi mưa kéo dài."]),
            (6.5, 2.0, ["Không tưới quá nhiều đột ngột tránh nứt đầu bắp.", "Thu hoạch khi ấn tay thấy bắp chắc đều."]),
        ),
    },
    {
        "id": "amaranth",
        "slug": "rau-den",
        "nameVi": "Rau dền",
        "nameEn": "Amaranth",
        "scientificName": "Amaranthus tricolor",
        "category": "Rau ăn lá",
        "emoji": "🌺",
        "cycleDaysMin": 25,
        "cycleDaysMax": 35,
        "phMin": 6.0,
        "phMax": 6.6,
        "ecMin": 1.1,
        "ecMax": 1.7,
        "sensitivityFactor": 0.9,
        "expertPhHighPenalty": 0.0,
        "sunlight": "Nắng nhiều",
        "watering": "1–2 lần / ngày",
        "shortSummary": "Chịu nóng tốt, ít sâu bệnh, thu hoạch nhanh chỉ sau 25–30 ngày.",
        "accentHex": "#BE185D",
        "tintHex": "#FDF2F8",
        "sourceRef": "FAO EcoCrop (Amaranthus)",
        "stages": _make_stages(
            35,
            (6.0, 1.0, ["Trộn hạt với cát mịn để gieo đều tay.", "Tưới phun mưa mịn tránh trôi hạt."]),
            (6.2, 1.5, ["Tỉa thưa cây đạt 5–7 cm để thân mập.", "Bón phân hữu cơ hòa tan giúp lá đỏ đẹp."]),
            (6.4, 1.7, ["Giữ nắng đầy đủ để màu lá đậm và thơm.", "Phòng sâu cuốn lá nhỏ vào mùa hè."]),
            (6.2, 1.4, ["Cắt ngang cách gốc 10 cm để cây ra nhánh lứa 2.", "Thu hoạch lúc thân còn mềm giòn."]),
        ),
    },
    {
        "id": "basil",
        "slug": "hung-que",
        "nameVi": "Húng quế",
        "nameEn": "Sweet basil",
        "scientificName": "Ocimum basilicum",
        "category": "Rau ăn lá",
        "emoji": "🌿",
        "cycleDaysMin": 40,
        "cycleDaysMax": 60,
        "phMin": 5.8,
        "phMax": 6.4,
        "ecMin": 1.0,
        "ecMax": 1.6,
        "sensitivityFactor": 1.3,
        "expertPhHighPenalty": 0.1,
        "sunlight": "Nắng nhiều (6h+)",
        "watering": "Tưới gốc buổi sáng",
        "shortSummary": "Cây gia vị giàu tinh dầu, cần bấm ngọn hoa thường xuyên để đẻ nhánh liên tục.",
        "accentHex": "#16A34A",
        "tintHex": "#ECFDF5",
        "sourceRef": "FAO EcoCrop (Ocimum basilicum)",
        "stages": _make_stages(
            60,
            (5.8, 0.9, ["Hạt có lớp nhầy, chỉ phủ đất mỏng 2 mm.", "Đặt nơi ấm và sáng để cây con không vống."]),
            (6.0, 1.4, ["Bấm ngọn khi cây cao 15 cm để kích thích phân nhánh.", "Tránh tưới ướt lá buổi tối ngừa sương mai."]),
            (6.2, 1.6, ["Ngắt bỏ sớm các chồi hoa để giữ hương thơm của lá.", "Duy trì EC vừa phải để tinh dầu đậm."]),
            (6.0, 1.4, ["Thu hoạch ngọn non phía trên mắt lá mỗi 7–10 ngày.", "Bổ sung dinh dưỡng nhẹ sau mỗi đợt cắt."]),
        ),
    },
    # --- CÂY ĂN QUẢ (9) ---
    {
        "id": "tomato",
        "slug": "ca-chua",
        "nameVi": "Cà chua",
        "nameEn": "Tomato",
        "scientificName": "Solanum lycopersicum",
        "category": "Cây ăn quả",
        "emoji": "🍅",
        "cycleDaysMin": 75,
        "cycleDaysMax": 95,
        "phMin": 6.0,
        "phMax": 6.3,
        "ecMin": 1.2,
        "ecMax": 2.6,
        "sensitivityFactor": 1.4,
        "expertPhHighPenalty": 0.5,
        "sunlight": "Nắng nhiều",
        "watering": "Tưới gốc đều đặn",
        "shortSummary": "Ưa sáng, cần tăng Kali và EC khi nuôi quả; chú ý Canxi ngừa thối đáy quả.",
        "accentHex": "#D93829",
        "tintHex": "#FDECEB",
        "sourceRef": "FAO EcoCrop & CABI PlantwisePlus",
        "stages": _make_stages(
            95,
            (6.0, 1.2, ["Giữ ẩm nhẹ, tránh úng gốc gây chết cây con.", "Che nắng gắt buổi trưa trong 7 ngày đầu sau trồng."]),
            (6.0, 2.0, ["Làm giàn leo và tỉa chồi nách dưới tán.", "Bổ sung Đạm cân đối giúp thân mập, lá xanh dày."]),
            (6.2, 2.4, ["Bổ sung Canxi và Bo tăng tỷ lệ đậu quả, chống thối đít trái.", "Không tưới phun lên hoa vào chiều tối."]),
            (6.3, 2.6, ["Tăng Kali giúp quả chắc, đỏ đều và ngọt đậm.", "Tỉa lá già sát gốc để thông thoáng, ngừa nấm sương mai."]),
        ),
    },
    {
        "id": "strawberry",
        "slug": "dau-tay",
        "nameVi": "Dâu tây",
        "nameEn": "Strawberry",
        "scientificName": "Fragaria × ananassa",
        "category": "Cây ăn quả",
        "emoji": "🍓",
        "cycleDaysMin": 90,
        "cycleDaysMax": 120,
        "phMin": 5.6,
        "phMax": 5.9,
        "ecMin": 0.8,
        "ecMax": 1.6,
        "sensitivityFactor": 2.2,
        "expertPhHighPenalty": 0.8,
        "sunlight": "Mát, nắng sáng",
        "watering": "Tưới gốc thoát nước tốt",
        "shortSummary": "Bộ rễ cực kỳ nhạy cảm với EC cao và pH kiềm (dễ bó rễ thiếu sắt); ưa pH ~5.8.",
        "accentHex": "#E11D48",
        "tintHex": "#FFEEF2",
        "sourceRef": "FAO EcoCrop (Fragaria) & Khuyến nông Đà Lạt",
        "stages": _make_stages(
            120,
            (5.6, 0.8, ["Không lấp đất quá cổ rễ khi trồng mới.", "Dùng giá thể tơi xốp, thoát nước nhanh."]),
            (5.8, 1.1, ["Ngắt bỏ ngó (dây bò) để tập trung nuôi thân mẹ.", "Bổ sung Sắt chelate nếu thấy lá non vàng gân."]),
            (5.8, 1.3, ["Tránh phun nước lên nhụy hoa gây thối hoa.", "Tỉa bớt hoa nhỏ để quả chính to đều."]),
            (5.9, 1.6, ["Lót rơm hoặc màng phủ tránh quả chạm đất ẩm.", "Tăng Kali nhẹ giúp quả đỏ bóng và thơm."]),
        ),
    },
    {
        "id": "cucumber",
        "slug": "dua-chuot",
        "nameVi": "Dưa chuột",
        "nameEn": "Cucumber",
        "scientificName": "Cucumis sativus",
        "category": "Cây ăn quả",
        "emoji": "🥒",
        "cycleDaysMin": 50,
        "cycleDaysMax": 65,
        "phMin": 5.6,
        "phMax": 6.0,
        "ecMin": 1.1,
        "ecMax": 2.2,
        "sensitivityFactor": 1.6,
        "expertPhHighPenalty": 0.3,
        "sunlight": "Nắng nhiều",
        "watering": "Đều ẩm, chống sốc khô",
        "shortSummary": "Thoát hơi nước lớn buổi trưa; cần hạ EC trưa và giữ đủ ẩm để quả không bị đắng.",
        "accentHex": "#15803D",
        "tintHex": "#ECFDF3",
        "sourceRef": "FAO EcoCrop (Cucumis sativus)",
        "stages": _make_stages(
            65,
            (5.6, 1.1, ["Giữ ẩm ổn định, tránh gió mạnh làm gãy thân non.", "Che nhẹ nếu nhiệt độ vượt 34°C."]),
            (5.8, 1.6, ["Làm giàn sớm và bấm chồi nách 4–5 đốt gốc đầu tiên.", "Phòng bệnh phấn trắng và bọ trĩ mặt dưới lá."]),
            (5.9, 1.9, ["Giữ đủ nước buổi sáng để tránh rụng hoa non.", "Bổ sung Bo và Canxi cho cuống quả chắc."]),
            (6.0, 2.2, ["Thu hoạch đều đặn mỗi 2 ngày giúp cây tiếp tục ra quả.", "Hạ nhẹ EC vào khung trưa nắng gắt."]),
        ),
    },
    {
        "id": "melon",
        "slug": "dua-luoi",
        "nameVi": "Dưa lưới",
        "nameEn": "Muskmelon",
        "scientificName": "Cucumis melo",
        "category": "Cây ăn quả",
        "emoji": "🍈",
        "cycleDaysMin": 75,
        "cycleDaysMax": 90,
        "phMin": 6.0,
        "phMax": 6.5,
        "ecMin": 1.2,
        "ecMax": 2.6,
        "sensitivityFactor": 1.3,
        "expertPhHighPenalty": 0.4,
        "sunlight": "Nắng mạnh",
        "watering": "Giảm nước trước thu hoạch",
        "shortSummary": "Tăng mạnh nhu cầu EC và Kali ở giai đoạn tạo vân lưới và tích đường (Brix).",
        "accentHex": "#65A30D",
        "tintHex": "#F3FAE8",
        "sourceRef": "FAO EcoCrop (Cucumis melo)",
        "stages": _make_stages(
            90,
            (6.0, 1.2, ["Dùng giá thể xơ dừa đã xử lý sạch chát (EC < 0.5).", "Giữ gốc khô thoáng tránh thối thân."]),
            (6.1, 1.8, ["Tỉa nhánh nách từ lá 1 đến lá 8, giữ thân chính khỏe.", "Phòng bọ trĩ và nhện đỏ từ sớm."]),
            (6.3, 2.2, ["Thụ phấn buổi sáng (7h–9h), chọn giữ 1 quả đẹp mỗi cây.", "Treo dây nâng quả khi quả bằng nắm tay."]),
            (6.5, 2.6, ["Tăng Kali cao giai đoạn tạo lưới để tăng độ ngọt Brix.", "Giảm nước tưới 7 ngày cuối tránh nứt quả."]),
        ),
    },
    {
        "id": "bell_pepper",
        "slug": "ot-chuong",
        "nameVi": "Ớt chuông",
        "nameEn": "Bell pepper",
        "scientificName": "Capsicum annuum",
        "category": "Cây ăn quả",
        "emoji": "🫑",
        "cycleDaysMin": 80,
        "cycleDaysMax": 100,
        "phMin": 5.8,
        "phMax": 6.2,
        "ecMin": 1.3,
        "ecMax": 2.4,
        "sensitivityFactor": 1.5,
        "expertPhHighPenalty": 0.6,
        "sunlight": "Nắng nhiều",
        "watering": "Đều ẩm, không úng",
        "shortSummary": "Cần giữ pH ổn định 5.8–6.2 để hấp thụ Canxi tốt, chống thối đáy quả và bó rễ.",
        "accentHex": "#D97706",
        "tintHex": "#FFF7E6",
        "sourceRef": "FAO EcoCrop (Capsicum annuum)",
        "stages": _make_stages(
            100,
            (5.8, 1.3, ["Đặt nơi nhiều ánh sáng để cây con cứng cáp.", "Tránh tưới đẫm gây nấm lở cổ rễ."]),
            (6.0, 1.8, ["Tỉa bông hoa đầu tiên ở chạc ba để cây phân tán khỏe.", "Cắm cọc đỡ tránh đổ gãy khi mang trái."]),
            (6.1, 2.2, ["Bổ sung Canxi và Magie định kỳ ngừa thối đít trái.", "Kiểm tra bọ trĩ làm xoăn lá ngọn."]),
            (6.2, 2.4, ["Tăng Kali giúp quả dày thịt, lên màu vàng/đỏ đẹp.", "Thu hoạch bằng kéo sắc tránh tước cành."]),
        ),
    },
    {
        "id": "chili",
        "slug": "ot-chi-thien",
        "nameVi": "Ớt chỉ thiên",
        "nameEn": "Bird's eye chili",
        "scientificName": "Capsicum frutescens",
        "category": "Cây ăn quả",
        "emoji": "🌶️",
        "cycleDaysMin": 75,
        "cycleDaysMax": 110,
        "phMin": 5.8,
        "phMax": 6.5,
        "ecMin": 1.2,
        "ecMax": 2.2,
        "sensitivityFactor": 1.2,
        "expertPhHighPenalty": 0.3,
        "sunlight": "Nắng nhiều",
        "watering": "Đủ ẩm, thoát nước tốt",
        "shortSummary": "Cho trái nhiều lứa, cần phòng bệnh thán thư quả và xoăn lá virus do bọ trĩ.",
        "accentHex": "#DC2626",
        "tintHex": "#FEF2F2",
        "sourceRef": "CABI PlantwisePlus & Khuyến nông VN",
        "stages": _make_stages(
            110,
            (5.8, 1.2, ["Che lưới khi cây mới trồng 5 ngày đầu.", "Xử lý đất bằng nấm Trichoderma trước trồng."]),
            (6.0, 1.7, ["Tỉa nhánh gốc dưới chạc ba giúp vườn thoáng gió.", "Treo bẫy xanh/vàng theo dõi bọ trĩ, rầy mềm."]),
            (6.2, 2.0, ["Phun phòng thán thư vào đầu mùa mưa.", "Bổ sung Bo giúp hạn chế rụng hoa sinh lý."]),
            (6.3, 2.2, ["Thu hoạch thường xuyên kích thích ra đợt hoa mới.", "Không để quả thối bệnh rụng lại dưới gốc."]),
        ),
    },
    {
        "id": "eggplant",
        "slug": "ca-tim",
        "nameVi": "Cà tím",
        "nameEn": "Eggplant",
        "scientificName": "Solanum melongena",
        "category": "Cây ăn quả",
        "emoji": "🍆",
        "cycleDaysMin": 75,
        "cycleDaysMax": 100,
        "phMin": 5.8,
        "phMax": 6.5,
        "ecMin": 1.4,
        "ecMax": 2.5,
        "sensitivityFactor": 1.2,
        "expertPhHighPenalty": 0.3,
        "sunlight": "Nắng nhiều",
        "watering": "Đều ẩm mỗi ngày",
        "shortSummary": "Ưa ấm, năng suất cao, chú ý phòng sâu đục thân/quả và héo xanh vi khuẩn.",
        "accentHex": "#7C3AED",
        "tintHex": "#F5F3FF",
        "sourceRef": "FAO EcoCrop (Solanum melongena)",
        "stages": _make_stages(
            100,
            (5.8, 1.3, ["Trồng luống cao thoát nước tốt ngừa héo xanh.", "Che rơm giữ ẩm vùng gốc."]),
            (6.0, 1.9, ["Tỉa nhánh yếu dưới tán, chỉ giữ 3–4 cành chính.", "Bổ sung Đạm-Lân giúp thân khỏe."]),
            (6.2, 2.2, ["Kiểm tra ngọn non phòng sâu đục ngọn.", "Đảm bảo đủ nước giúp hoa đậu trái đều."]),
            (6.3, 2.5, ["Thu hoạch khi vỏ quả còn bóng tím, hạt chưa già cứng.", "Bón bổ sung Kali sau mỗi 2 tuần thu quả."]),
        ),
    },
    {
        "id": "okra",
        "slug": "dau-bap",
        "nameVi": "Đậu bắp",
        "nameEn": "Okra",
        "scientificName": "Abelmoschus esculentus",
        "category": "Cây ăn quả",
        "emoji": "🫛",
        "cycleDaysMin": 55,
        "cycleDaysMax": 85,
        "phMin": 6.0,
        "phMax": 6.8,
        "ecMin": 1.2,
        "ecMax": 2.0,
        "sensitivityFactor": 1.0,
        "expertPhHighPenalty": 0.1,
        "sunlight": "Nắng mạnh",
        "watering": "Tưới gốc đều",
        "shortSummary": "Chịu nóng cực tốt, thu trái liên tục 2 ngày/lần sau khi ra hoa.",
        "accentHex": "#15803D",
        "tintHex": "#ECFDF3",
        "sourceRef": "FAO EcoCrop (Abelmoschus esculentus)",
        "stages": _make_stages(
            85,
            (6.0, 1.1, ["Ngâm hạt qua đêm để phá miên trạng vỏ cứng.", "Gieo thẳng vì rễ cọc nhạy cảm khi đánh bầu."]),
            (6.2, 1.6, ["Làm cỏ vun gốc giúp cây đứng vững.", "Phòng rầy xanh và nhện đỏ mặt dưới lá."]),
            (6.4, 1.9, ["Tăng Lân và Kali khi cây bắt đầu đóng nụ.", "Tỉa lá già phía dưới chùm trái."]),
            (6.5, 2.0, ["Thu trái dài 8–10 cm lúc còn non giòn (cách 2 ngày/lần).", "Không để trái già trên cây sẽ làm giảm ra hoa mới."]),
        ),
    },
    {
        "id": "bitter_melon",
        "slug": "kho-qua",
        "nameVi": "Khổ qua (Mướp đắng)",
        "nameEn": "Bitter melon",
        "scientificName": "Momordica charantia",
        "category": "Cây ăn quả",
        "emoji": "🥒",
        "cycleDaysMin": 60,
        "cycleDaysMax": 85,
        "phMin": 6.0,
        "phMax": 6.7,
        "ecMin": 1.2,
        "ecMax": 2.1,
        "sensitivityFactor": 1.2,
        "expertPhHighPenalty": 0.2,
        "sunlight": "Nắng nhiều",
        "watering": "Đều ẩm mỗi ngày",
        "shortSummary": "Cây leo giàn ưa nắng, cần bao trái sớm để tránh ruồi vàng đục quả.",
        "accentHex": "#0F766E",
        "tintHex": "#F0FDFA",
        "sourceRef": "CABI PlantwisePlus & Khuyến nông VN",
        "stages": _make_stages(
            85,
            (6.0, 1.1, ["Cắt nhẹ đầu vỏ hạt trước khi ngâm ủ cho dễ nảy mầm.", "Cắm cọc dẫn dây leo lên giàn."]),
            (6.2, 1.6, ["Tỉa nhánh gốc dưới 50 cm giúp gốc thông thoáng.", "Phòng bọ trĩ và bệnh giả sương mai."]),
            (6.4, 1.9, ["Dùng túi giấy/lưới bao trái ngay khi quả dài 4–5 cm chống ruồi vàng.", "Bổ sung Bo tăng đậu trái."]),
            (6.5, 2.1, ["Thu hoạch khi gai trái nở căng, vỏ xanh bóng.", "Bón nuôi dưỡng định kỳ 10 ngày/lần."]),
        ),
    },
    # --- CỦ & GIA VỊ (5) ---
    {
        "id": "green_onion",
        "slug": "hanh-la",
        "nameVi": "Hành lá",
        "nameEn": "Green onion",
        "scientificName": "Allium fistulosum",
        "category": "Củ & Gia vị",
        "emoji": "🧅",
        "cycleDaysMin": 40,
        "cycleDaysMax": 55,
        "phMin": 6.0,
        "phMax": 6.8,
        "ecMin": 1.1,
        "ecMax": 1.8,
        "sensitivityFactor": 1.2,
        "expertPhHighPenalty": 0.1,
        "sunlight": "Nắng trung bình",
        "watering": "Ẩm nhẹ, không úng",
        "shortSummary": "Trồng được từ củ hoặc hạt, rễ chùm nông cần đất tơi và phòng sâu xanh da láng.",
        "accentHex": "#16A34A",
        "tintHex": "#ECFDF5",
        "sourceRef": "FAO EcoCrop (Allium fistulosum)",
        "stages": _make_stages(
            55,
            (6.0, 1.0, ["Trồng luống nổi cao 20 cm tránh ngập úng rễ.", "Cắt bớt 1/3 lá khi trồng từ nhánh tách."]),
            (6.3, 1.6, ["Kiểm tra ống lá phòng sâu xanh da láng đục trong ống.", "Bón phân cân đối giúp dọc hành mập trắng."]),
            (6.5, 1.8, ["Phun phòng bệnh thán thư và cháy đầu lá mùa mưa.", "Tránh tưới mạnh làm gãy đổ dọc hành."]),
            (6.4, 1.5, ["Nhổ tỉa hoặc thu toàn bộ sau 45 ngày.", "Giữ đất hơi ráo 2 ngày trước thu hoạch."]),
        ),
    },
    {
        "id": "potato",
        "slug": "khoai-tay",
        "nameVi": "Khoai tây",
        "nameEn": "Potato",
        "scientificName": "Solanum tuberosum",
        "category": "Củ & Gia vị",
        "emoji": "🥔",
        "cycleDaysMin": 80,
        "cycleDaysMax": 100,
        "phMin": 5.4,
        "phMax": 6.0,
        "ecMin": 1.2,
        "ecMax": 2.2,
        "sensitivityFactor": 1.4,
        "expertPhHighPenalty": 0.7,
        "sunlight": "Nắng nhẹ / Mát",
        "watering": "Đều ẩm, tuyệt đối không úng",
        "shortSummary": "Ưa đất hơi chua (pH 5.5–5.8) để giảm bệnh ghẻ củ; cần vun luống kỹ chống xanh củ.",
        "accentHex": "#B45309",
        "tintHex": "#FEF3C7",
        "sourceRef": "FAO EcoCrop & EPPO (Solanum tuberosum)",
        "stages": _make_stages(
            100,
            (5.5, 1.2, ["Dùng củ giống đã nảy mầm khỏe, không nhiễm bệnh.", "Giữ pH hơi chua (< 6.0) giảm nấm ghẻ củ."]),
            (5.6, 1.8, ["Vun luống lần 1 và lần 2 cao kỹ để củ không lộ nắng bị xanh.", "Phòng bệnh mốc sương hại lá rất nguy hiểm."]),
            (5.8, 2.2, ["Giai đoạn tạo củ cần đủ Kali và độ ẩm ổn định.", "Phòng héo xanh vi khuẩn và rệp muội."]),
            (5.8, 1.8, ["Ngưng tưới 10 ngày trước thu hoạch để vỏ củ dày chắc.", "Thu hoạch lúc trời khô ráo."]),
        ),
    },
    {
        "id": "carrot",
        "slug": "ca-rot",
        "nameVi": "Cà rốt",
        "nameEn": "Carrot",
        "scientificName": "Daucus carota",
        "category": "Củ & Gia vị",
        "emoji": "🥕",
        "cycleDaysMin": 75,
        "cycleDaysMax": 95,
        "phMin": 6.0,
        "phMax": 6.6,
        "ecMin": 1.0,
        "ecMax": 1.8,
        "sensitivityFactor": 1.3,
        "expertPhHighPenalty": 0.2,
        "sunlight": "Nắng trung bình",
        "watering": "Đều ẩm, tránh khô-ướt thất thường",
        "shortSummary": "Cần đất tơi sâu tối thiểu 25 cm không đá sỏi để củ thẳng; tránh đạm quá cao gây rẽ củ.",
        "accentHex": "#EA580C",
        "tintHex": "#FFF7ED",
        "sourceRef": "FAO EcoCrop (Daucus carota)",
        "stages": _make_stages(
            95,
            (6.0, 1.0, ["Làm đất thật tơi sâu, không bón phân chuồng tươi gây phân nhánh củ.", "Che ẩm mặt luống 10 ngày chờ hạt nảy mầm."]),
            (6.2, 1.5, ["Tỉa định cây cách nhau 5–7 cm khi cây cao 5 cm.", "Vun nhẹ cổ củ tránh lộ nắng xanh đầu củ."]),
            (6.4, 1.8, ["Tăng Kali và Bo giúp củ phình to, màu cam đậm và ngọt.", "Giữ ẩm đều để củ không bị nứt dọc."]),
            (6.4, 1.5, ["Thu hoạch khi vai củ đạt 2.5–3.5 cm.", "Tưới nhẹ đất trước nhổ nếu đất cứng."]),
        ),
    },
    {
        "id": "radish",
        "slug": "cu-cai-trang",
        "nameVi": "Củ cải trắng",
        "nameEn": "Daikon radish",
        "scientificName": "Raphanus sativus",
        "category": "Củ & Gia vị",
        "emoji": "🥗",
        "cycleDaysMin": 45,
        "cycleDaysMax": 60,
        "phMin": 6.0,
        "phMax": 6.8,
        "ecMin": 1.1,
        "ecMax": 1.8,
        "sensitivityFactor": 1.1,
        "expertPhHighPenalty": 0.1,
        "sunlight": "Nắng trung bình",
        "watering": "Đều ẩm mỗi ngày",
        "shortSummary": "Nhanh thu hoạch, củ giòn ngọt nếu đủ nước và Bo; dễ bị bọ nhảy giai đoạn đầu.",
        "accentHex": "#475569",
        "tintHex": "#F1F5F9",
        "sourceRef": "FAO EcoCrop (Raphanus sativus)",
        "stages": _make_stages(
            60,
            (6.0, 1.1, ["Gieo thẳng trên luống tơi xốp, không cấy lại.", "Phủ lưới chắn bọ nhảy ăn lá mầm."]),
            (6.2, 1.6, ["Tỉa bớt cây yếu, giữ khoảng cách 10–12 cm.", "Giữ ẩm đều tránh củ bị cay và xốp ruột."]),
            (6.4, 1.8, ["Bổ sung Bo và Kali giúp củ nặng, ruột đặc.", "Phòng sâu tơ và thối mềm củ."]),
            (6.4, 1.5, ["Thu đúng tuổi 45–55 ngày, tránh để quá già bị xơ bọng.", "Rửa nhẹ lớp đất bám sau nhổ."]),
        ),
    },
    {
        "id": "ginger",
        "slug": "gung",
        "nameVi": "Gừng",
        "nameEn": "Ginger",
        "scientificName": "Zingiber officinale",
        "category": "Củ & Gia vị",
        "emoji": "🫚",
        "cycleDaysMin": 180,
        "cycleDaysMax": 240,
        "phMin": 5.8,
        "phMax": 6.5,
        "ecMin": 1.2,
        "ecMax": 2.0,
        "sensitivityFactor": 1.3,
        "expertPhHighPenalty": 0.2,
        "sunlight": "Bán râm (Che nắng 30%)",
        "watering": "Ẩm nhẹ, thoát nước tuyệt đối",
        "shortSummary": "Ưa bán râm và giá thể cực thoáng; bệnh thối củ vi khuẩn là rủi ro lớn nhất.",
        "accentHex": "#CA8A04",
        "tintHex": "#FEFCE8",
        "sourceRef": "FAO EcoCrop & CABI PlantwisePlus",
        "stages": _make_stages(
            240,
            (5.8, 1.1, ["Xử lý hom giống sạch bệnh bằng chế phẩm Trichoderma.", "Đặt nơi râm mát, thoát nước tốt."]),
            (6.0, 1.6, ["Vun gốc cao dần khi cây đẻ nhánh mạnh.", "Kiểm tra lá vàng đột ngột để cách ly sớm cây thối củ."]),
            (6.2, 2.0, ["Tăng Kali và Lân giai đoạn phình nhánh củ.", "Che phủ rơm giữ ẩm mát vùng rễ."]),
            (6.2, 1.6, ["Giảm tưới khi lá bắt đầu ngả vàng báo hiệu củ già.", "Thu hoạch củ già đạt tinh dầu cay thơm cao."]),
        ),
    },
    # --- LƯƠNG THỰC & KHÁC (3) ---
    {
        "id": "green_bean",
        "slug": "dau-co-ve",
        "nameVi": "Đậu cô ve",
        "nameEn": "French bean",
        "scientificName": "Phaseolus vulgaris",
        "category": "Lương thực & Khác",
        "emoji": "🫘",
        "cycleDaysMin": 55,
        "cycleDaysMax": 70,
        "phMin": 6.0,
        "phMax": 6.8,
        "ecMin": 1.2,
        "ecMax": 2.0,
        "sensitivityFactor": 1.2,
        "expertPhHighPenalty": 0.2,
        "sunlight": "Nắng nhiều",
        "watering": "Đều ẩm, không úng",
        "shortSummary": "Họ đậu tự cố định đạm một phần, cần Lân & Kali cho sai quả và phòng rỉ sắt lá.",
        "accentHex": "#15803D",
        "tintHex": "#ECFDF3",
        "sourceRef": "FAO EcoCrop (Phaseolus vulgaris)",
        "stages": _make_stages(
            70,
            (6.0, 1.1, ["Gieo hạt thẳng, không tưới quá đẫm trước khi hạt nảy mầm.", "Phòng ruồi đục thân cây con."]),
            (6.3, 1.6, ["Cắm chà/làm giàn chữ A khi cây có tua cuốn.", "Tránh bón dư đạm làm rậm lá, dễ sâu bệnh."]),
            (6.4, 1.9, ["Tăng Lân, Kali và Bo giúp hoa đậu quả dày.", "Kiểm tra bệnh gỉ sắt mặt dưới lá."]),
            (6.4, 1.8, ["Thu quả non đều mỗi 2–3 ngày trước khi hạt nổi cộm.", "Vệ sinh tàn dư dây đậu sau cuối vụ."]),
        ),
    },
    {
        "id": "sweet_corn",
        "slug": "ngo-ngot",
        "nameVi": "Ngô ngọt",
        "nameEn": "Sweet corn",
        "scientificName": "Zea mays convar. saccharata",
        "category": "Lương thực & Khác",
        "emoji": "🌽",
        "cycleDaysMin": 68,
        "cycleDaysMax": 80,
        "phMin": 5.8,
        "phMax": 6.8,
        "ecMin": 1.4,
        "ecMax": 2.4,
        "sensitivityFactor": 1.0,
        "expertPhHighPenalty": 0.1,
        "sunlight": "Nắng mạnh",
        "watering": "Cần nhiều nước lúc trổ cờ",
        "shortSummary": "Trồng theo khối nhiều hàng để thụ phấn tốt; chú ý sâu keo mùa thu giai đoạn non.",
        "accentHex": "#CA8A04",
        "tintHex": "#FEF9C3",
        "sourceRef": "FAO EcoCrop & CABI (Zea mays)",
        "stages": _make_stages(
            80,
            (5.8, 1.3, ["Trồng thành ô vuông nhiều hàng thay vì 1 hàng đơn để dễ thụ phấn.", "Kiểm tra loa kèn lá phòng sâu keo mùa thu."]),
            (6.2, 1.9, ["Vun gốc cao chống đổ ngã khi gió lớn.", "Bón thúc Đạm lúc cây 7–9 lá."]),
            (6.4, 2.3, ["Giai đoạn trổ cờ phun râu tuyệt đối không để thiếu nước.", "Bổ sung Kali giúp hạt mẩy kín đầu bắp."]),
            (6.4, 2.0, ["Thu hoạch sau phun râu 18–22 ngày khi râu chuyển nâu khô.", "Bấm thử hạt thấy dịch trắng sữa là ngọt nhất."]),
        ),
    },
    {
        "id": "passion_fruit",
        "slug": "chanh-day",
        "nameVi": "Chanh dây",
        "nameEn": "Passion fruit",
        "scientificName": "Passiflora edulis",
        "category": "Lương thực & Khác",
        "emoji": "🟣",
        "cycleDaysMin": 150,
        "cycleDaysMax": 210,
        "phMin": 5.8,
        "phMax": 6.5,
        "ecMin": 1.3,
        "ecMax": 2.3,
        "sensitivityFactor": 1.4,
        "expertPhHighPenalty": 0.3,
        "sunlight": "Nắng nhiều",
        "watering": "Đều ẩm, thoát nước tốt",
        "shortSummary": "Dây leo lâu năm giá trị cao, cần phòng đốm nâu, phấn trắng và bệnh virus khảm lá.",
        "accentHex": "#7E22CE",
        "tintHex": "#FAF5FF",
        "sourceRef": "FAO EcoCrop & Khuyến nông Tây Nguyên",
        "stages": _make_stages(
            210,
            (5.8, 1.2, ["Chọn cây giống sạch virus có chứng nhận.", "Cắm cọc dẫn thân chính leo lên mặt giàn."]),
            (6.0, 1.8, ["Bấm ngọn chính khi chạm giàn để chia 2–4 cành cấp 1.", "Phòng bọ trĩ và rệp sáp truyền virus."]),
            (6.2, 2.1, ["Bổ sung Canxi, Bo và Magie tăng tỷ lệ đậu quả.", "Tỉa cành rủ rậm rạp để nắng lọt vào tán."]),
            (6.3, 2.3, ["Tăng Kali giúp quả nặng nước, vỏ tím bóng đẹp.", "Thu quả khi vỏ chuyển màu tím đều 70–80%."]),
        ),
    },
]


# 40 bệnh hại, sâu hại & rối loạn dinh dưỡng (EPPO + CABI + Khuyến nông VN)
DISEASES: list[dict[str, Any]] = [
    {
        "id": "bacterial_spot",
        "slug": "dom-la-vi-khuan",
        "eppoCode": "XANTVE",
        "nameVi": "Đốm lá vi khuẩn",
        "scientificName": "Xanthomonas vesicatoria",
        "agentType": "Vi khuẩn",
        "severity": "Cao",
        "affectedCrops": ["tomato", "bell_pepper", "chili"],
        "affectedParts": ["Lá", "Quả", "Thân"],
        "symptomTags": ["Đốm nâu đen", "Viền vàng", "Vàng lá", "Rụng lá"],
        "shortSymptom": "Đốm nhỏ màu nâu đen sũng nước có quầng vàng trên mặt lá và vỏ quả.",
        "symptoms": [
            "Xuất hiện chấm nhỏ sũng nước, sau chuyển nâu sẫm có viền vàng.",
            "Lá bệnh nặng vàng úa và rụng sớm từ tán dưới lên.",
            "Trên quả có các nốt sần ghẻ nhỏ hơi nhô lên."
        ],
        "bioTreatments": [
            "Cắt bỏ lá bệnh đem tiêu hủy xa vườn, rửa sạch kéo bằng cồn.",
            "Phun chế phẩm gốc Đồng sinh học (Copper Hydroxide) hoặc Bacillus subtilis."
        ],
        "chemTreatments": [
            "Phun luân phiên hoạt chất Kasugamycin hoặc Oxolinic acid theo liều nhãn (cách ly 7 ngày)."
        ],
        "preventions": [
            "Tránh tưới phun lên lá vào buổi chiều tối.",
            "Dùng hạt giống sạch bệnh và luân canh với cây khác họ Cà."
        ],
        "accentHex": "#D32F2F",
        "tintHex": "#FDECEC",
        "sourceRef": "EPPO (XANTVE) & CABI PlantwisePlus",
    },
    {
        "id": "late_blight",
        "slug": "suong-mai-moc-suong",
        "eppoCode": "PHYTIN",
        "nameVi": "Sương mai (Mốc sương)",
        "scientificName": "Phytophthora infestans",
        "agentType": "Nấm hại",
        "severity": "Rất cao",
        "affectedCrops": ["tomato", "potato"],
        "affectedParts": ["Lá", "Thân", "Quả"],
        "symptomTags": ["Mảng xanh tái", "Mốc trắng mặt dưới", "Thối đen", "Khô cháy lá"],
        "shortSymptom": "Mảng xanh tái như nước sôi ở mép lá, sáng sớm có lớp mốc trắng mặt dưới.",
        "symptoms": [
            "Vết bệnh loang nhanh ở mép lá, chuyển nâu đen khi trời ẩm lạnh.",
            "Mặt dưới lá xuất hiện lớp phấn mốc màu trắng xám vào sáng sớm.",
            "Thân và quả xuất hiện vết thâm cứng lan rộng rất nhanh."
        ],
        "bioTreatments": [
            "Tỉa lá già sát gốc tăng thông thoáng, cắt hủy ngay lá nhiễm.",
            "Phun phòng bằng nấm đối kháng Trichoderma hoặc nano Bạc-Đồng."
        ],
        "chemTreatments": [
            "Sử dụng hoạt chất Mancozeb, Dimethomorph hoặc Cymoxanil khi trời âm u kéo dài (cách ly 7–14 ngày)."
        ],
        "preventions": [
            "Không tưới đẫm vào buổi tối hoặc khi độ ẩm không khí > 85%.",
            "Trồng mật độ thoáng và luân canh sau mỗi vụ."
        ],
        "accentHex": "#7C3AED",
        "tintHex": "#F3EEFF",
        "sourceRef": "EPPO (PHYTIN) & CABI PlantwisePlus",
    },
    {
        "id": "early_blight",
        "slug": "dom-vong-la",
        "eppoCode": "ALTESO",
        "nameVi": "Đốm vòng (Cháy lá sớm)",
        "scientificName": "Alternaria solani",
        "agentType": "Nấm hại",
        "severity": "Cao",
        "affectedCrops": ["tomato", "potato", "eggplant"],
        "affectedParts": ["Lá", "Thân", "Quả"],
        "symptomTags": ["Đốm nâu đen", "Vòng đồng tâm", "Vàng lá", "Khô cháy lá"],
        "shortSymptom": "Đốm nâu tròn có các vòng đồng tâm giống bia bắn trên lá già.",
        "symptoms": [
            "Xuất hiện trước ở lá già sát gốc rồi lan dần lên trên.",
            "Bên trong vết nâu có các đường vòng tròn đồng tâm rõ rệt."
        ],
        "bioTreatments": [
            "Tỉa sạch lá già gần gốc và phủ rơm hạn chế đất bắn lên lá.",
            "Phun chế phẩm Bacillus amyloliquefaciens hoặc gốc Đồng hữu cơ."
        ],
        "chemTreatments": [
            "Phun hoạt chất Azoxystrobin hoặc Difenoconazole khi vết bệnh bắt đầu lan."
        ],
        "preventions": [
            "Bón cân đối Kali và không để cây thiếu dinh dưỡng giai đoạn nuôi quả."
        ],
        "accentHex": "#9333EA",
        "tintHex": "#FAF5FF",
        "sourceRef": "EPPO (ALTESO) & CABI",
    },
    {
        "id": "bacterial_wilt",
        "slug": "heo-xanh-vi-khuan",
        "eppoCode": "RALSSO",
        "nameVi": "Héo xanh vi khuẩn",
        "scientificName": "Ralstonia solanacearum",
        "agentType": "Vi khuẩn",
        "severity": "Rất cao",
        "affectedCrops": ["tomato", "potato", "eggplant", "chili", "bell_pepper", "ginger"],
        "affectedParts": ["Thân", "Rễ", "Lá"],
        "symptomTags": ["Héo rũ xanh", "Thối rễ", "Mạch dẫn nâu"],
        "shortSymptom": "Cây héo rũ đột ngột ban ngày nhưng lá vẫn còn xanh, cắt gốc có dịch sữa đục.",
        "symptoms": [
            "Cây héo rũ nhanh vào buổi trưa, tối hơi tỉnh lại rồi chết hẳn sau 3–5 ngày dù lá vẫn xanh.",
            "Cắt ngang thân gốc ngâm vào ly nước trong thấy sợi dịch vi khuẩn trắng đục chảy ra."
        ],
        "bioTreatments": [
            "Nhổ bỏ toàn bộ cây bệnh cho vào bao kín tiêu hủy, rắc vôi bột khử trùng hố.",
            "Tưới phòng các cây lân cận bằng vi sinh vật đối kháng Pseudomonas fluorescens."
        ],
        "chemTreatments": [
            "Chưa có thuốc hóa học đặc trị khi cây đã héo nặng; chỉ xử lý phòng vùng rễ bằng gốc Đồng hoặc Streptomycin cho cây khỏe lân cận."
        ],
        "preventions": [
            "Trồng luống cao thoát nước tốt, tuyệt đối không để úng nước.",
            "Luân canh với cây họ lúa hoặc họ hành tỏi ít nhất 2 vụ."
        ],
        "accentHex": "#B91C1C",
        "tintHex": "#FEF2F2",
        "sourceRef": "EPPO (RALSSO) & CABI PlantwisePlus",
    },
    {
        "id": "tipburn",
        "slug": "chay-ria-la-tipburn",
        "eppoCode": None,
        "nameVi": "Cháy rìa lá (Tipburn)",
        "scientificName": "Calcium Deficiency / High EC Stress",
        "agentType": "Dinh dưỡng",
        "severity": "Trung bình",
        "affectedCrops": ["lettuce", "strawberry", "cabbage", "bok_choy", "spinach"],
        "affectedParts": ["Lá"],
        "symptomTags": ["Cháy mép lá", "Khô đầu lá non", "Xoăn lá non"],
        "shortSymptom": "Mép lá non chuyển nâu khô giòn do thiếu Canxi cục bộ hoặc pha phân EC quá cao.",
        "symptoms": [
            "Đầu lá non hoặc rìa lá trong búp bị héo mềm rồi cháy nâu khô.",
            "Thường bùng phát vào ngày nắng nóng hoặc khi nồng độ EC vượt 1.4 mS/cm."
        ],
        "bioTreatments": [
            "Hạ nồng độ dinh dưỡng (EC) xuống ngưỡng an toàn ~1.0–1.2 mS/cm.",
            "Giữ pH dung dịch quanh 5.8–6.0 để rễ hấp thụ Canxi tối ưu."
        ],
        "chemTreatments": [
            "Phun bổ sung Canxi-Bo dạng chelate qua lá vào sáng sớm."
        ],
        "preventions": [
            "Che lưới cắt nắng buổi trưa và tăng lưu thông gió trong tán rau."
        ],
        "accentHex": "#D97706",
        "tintHex": "#FFF6E5",
        "sourceRef": "FAO Hydroponics & Khuyến nông VN",
    },
    {
        "id": "blossom_end_rot",
        "slug": "thoi-day-qua",
        "eppoCode": None,
        "nameVi": "Thối đáy quả (Thiếu Canxi)",
        "scientificName": "Physiological Calcium Deficiency",
        "agentType": "Dinh dưỡng",
        "severity": "Cao",
        "affectedCrops": ["tomato", "bell_pepper", "chili", "eggplant", "melon"],
        "affectedParts": ["Quả"],
        "symptomTags": ["Thối đen đáy quả", "Vết lõm đen trên quả"],
        "shortSymptom": "Phần đít quả xuất hiện mảng thâm đen lõm khô, không phải do nấm vi khuẩn.",
        "symptoms": [
            "Vết sũng nước nhỏ xuất hiện ở đầu núm quả xanh rồi lan thành mảng đen dai, lõm xuống.",
            "Xảy ra mạnh khi tưới nước thất thường (lúc quá khô lúc quá ướt) hoặc pH bị lệch."
        ],
        "bioTreatments": [
            "Duy trì độ ẩm giá thể đều đặn mỗi ngày và giữ pH 6.0–6.2.",
            "Cắt bỏ quả đã thối đáy để cây tập trung nuôi quả mới."
        ],
        "chemTreatments": [
            "Bổ sung Canxi Nitrat qua gốc hoặc phun Canxi-Bo chelate lên chùm quả non."
        ],
        "preventions": [
            "Không bón thừa Đạm Amoni (NH4+) hoặc Kali quá cao gây ức chế hút Canxi."
        ],
        "accentHex": "#B45309",
        "tintHex": "#FEF3C7",
        "sourceRef": "FAO Agronomy Guide",
    },
    {
        "id": "powdery_mildew",
        "slug": "phan-trang",
        "eppoCode": "PODSXA",
        "nameVi": "Bệnh phấn trắng",
        "scientificName": "Podosphaera xanthii / Erysiphe spp.",
        "agentType": "Nấm hại",
        "severity": "Cao",
        "affectedCrops": ["cucumber", "melon", "bitter_melon", "strawberry", "okra", "green_bean", "passion_fruit"],
        "affectedParts": ["Lá", "Thân"],
        "symptomTags": ["Phấn trắng mặt lá", "Vàng lá", "Khô cháy lá"],
        "shortSymptom": "Các đốm bột trắng như phấn rắc phủ kín mặt trên lá, làm lá vàng khô nhanh.",
        "symptoms": [
            "Ban đầu là chấm trắng nhỏ như bột phấn trên mặt trên lá, sau lan phủ toàn bộ lá và cuống.",
            "Phát triển mạnh khi trời khô ấm ban ngày và có sương ẩm ban đêm."
        ],
        "bioTreatments": [
            "Phun dung dịch Baking Soda loãng (3 g/lít + dầu Neem) hoặc sữa tươi pha loãng 1:9.",
            "Tỉa bớt lá rậm cho nắng chiếu vào tán."
        ],
        "chemTreatments": [
            "Phun hoạt chất Lưu huỳnh (Sulfur), Azoxystrobin hoặc Hexaconazole vào chiều mát."
        ],
        "preventions": [
            "Giữ khoảng cách trồng thoáng và tránh bón thừa Đạm."
        ],
        "accentHex": "#6D28D9",
        "tintHex": "#F3EEFF",
        "sourceRef": "EPPO (PODSXA) & CABI",
    },
    {
        "id": "downy_mildew",
        "slug": "gia-suong-mai",
        "eppoCode": "PSPECU",
        "nameVi": "Bệnh giả sương mai",
        "scientificName": "Pseudoperonospora cubensis / Peronospora spp.",
        "agentType": "Nấm hại",
        "severity": "Cao",
        "affectedCrops": ["cucumber", "melon", "bitter_melon", "lettuce", "spinach", "basil", "cabbage"],
        "affectedParts": ["Lá"],
        "symptomTags": ["Đốm vàng góc cạnh", "Mốc tím xám mặt dưới", "Khô cháy lá"],
        "shortSymptom": "Đốm vàng góc cạnh bị giới hạn bởi gân lá, mặt dưới có lớp mốc tím xám.",
        "symptoms": [
            "Mặt trên lá xuất hiện đốm vàng hình đa giác giới hạn bởi các gân lá.",
            "Mặt dưới vết bệnh có lớp bào tử mịn màu xám tím khi trời ẩm."
        ],
        "bioTreatments": [
            "Hạ độ ẩm tán lá, không tưới buổi tối, tỉa lá bệnh.",
            "Phun chế phẩm gốc Đồng sinh học hoặc nano Chitosan."
        ],
        "chemTreatments": [
            "Luân phiên hoạt chất Metalaxyl-M, Fosetyl-Aluminium hoặc Dimethomorph."
        ],
        "preventions": [
            "Thông gió tốt và sử dụng giống kháng giả sương mai."
        ],
        "accentHex": "#7C3AED",
        "tintHex": "#F5F3FF",
        "sourceRef": "EPPO (PSPECU) & CABI",
    },
    {
        "id": "whitefly",
        "slug": "bo-phan-trang",
        "eppoCode": "BEMITA",
        "nameVi": "Bọ phấn trắng",
        "scientificName": "Bemisia tabaci",
        "agentType": "Côn trùng",
        "severity": "Cao",
        "affectedCrops": ["tomato", "cucumber", "melon", "bell_pepper", "chili", "eggplant", "mustard", "cabbage", "okra"],
        "affectedParts": ["Lá"],
        "symptomTags": ["Côn trùng trắng bay", "Xoăn lá non", "Mật đen bồ hóng", "Vàng lá"],
        "shortSymptom": "Con trắng nhỏ bay rộ khi rung tán, chích hút nhựa và truyền virus xoăn lá.",
        "symptoms": [
            "Tập trung dày đặc ở mặt dưới lá non, bay trắng xóa khi động vào cây.",
            "Tiết dịch mật gây nấm bồ hóng đen và là môi giới chính truyền virus xoăn vàng lá."
        ],
        "bioTreatments": [
            "Treo bẫy dính màu vàng mật độ 1 bẫy / 10 m².",
            "Phun dầu Neem, xà phòng Kali hoặc nấm xanh Metarhizium vào chiều mát."
        ],
        "chemTreatments": [
            "Luân phiên hoạt chất Dinotefuran, Pymetrozine hoặc Spirotetramat (tuân thủ thời gian cách ly)."
        ],
        "preventions": [
            "Dọn sạch cỏ dại quanh vườn và che lưới chắn côn trùng."
        ],
        "accentHex": "#0284C7",
        "tintHex": "#EAF6FF",
        "sourceRef": "EPPO (BEMITA) & CABI",
    },
    {
        "id": "thrips",
        "slug": "bo-tri-xoan-ngon",
        "eppoCode": "FRANOC",
        "nameVi": "Bọ trĩ (Rầy lửa)",
        "scientificName": "Frankliniella occidentalis / Thrips palmi",
        "agentType": "Côn trùng",
        "severity": "Cao",
        "affectedCrops": ["chili", "bell_pepper", "cucumber", "melon", "strawberry", "tomato", "passion_fruit", "green_onion"],
        "affectedParts": ["Lá", "Hoa", "Quả"],
        "symptomTags": ["Xoăn lá non", "Chồi non còi cọc", "Vết sẹo bạc trên quả"],
        "shortSymptom": "Đọt non xoăn tít cứng lại, mặt dưới lá có ánh bạc đồng, quả non bị sẹo xám.",
        "symptoms": [
            "Bọ trĩ rất nhỏ (1 mm) ẩn trong đọt non và hoa, chích hút làm lá non cong vểnh lên.",
            "Vỏ quả non xuất hiện vết cào xám bạc làm quả dị dạng."
        ],
        "bioTreatments": [
            "Treo bẫy dính màu xanh dương quanh vườn.",
            "Phun dầu khoáng sinh học hoặc chế phẩm Spinosad vào sáng sớm / chiều mát."
        ],
        "chemTreatments": [
            "Luân phiên hoạt chất Emamectin benzoate hoặc Spinetoram (tránh phun lặp 1 hoạt chất gây kháng)."
        ],
        "preventions": [
            "Giữ ẩm đều vì bọ trĩ bùng phát rất mạnh trong thời tiết khô nóng."
        ],
        "accentHex": "#0369A1",
        "tintHex": "#E0F2FE",
        "sourceRef": "EPPO (FRANOC) & CABI",
    },
    {
        "id": "aphids",
        "slug": "rep-muoi-ray-mem",
        "eppoCode": "MYZUPE",
        "nameVi": "Rệp muội (Rầy mềm)",
        "scientificName": "Myzus persicae / Aphis gossypii",
        "agentType": "Côn trùng",
        "severity": "Trung bình",
        "affectedCrops": ["mustard", "bok_choy", "cabbage", "lettuce", "chili", "cucumber", "green_bean", "potato", "okra"],
        "affectedParts": ["Lá", "Thân", "Hoa"],
        "symptomTags": ["Cụm rệp mặt dưới lá", "Xoăn lá non", "Mật đen bồ hóng"],
        "shortSymptom": "Rệp nhỏ màu xanh hoặc đen bám thành đám dày ở đọt non và mặt dưới lá.",
        "symptoms": [
            "Đọt non và lá non bị cuốn xoăn, chậm lớn, có kiến bò lên hút dịch mật.",
            "Gây nấm bồ hóng đen phủ mặt lá và truyền bệnh virus khảm."
        ],
        "bioTreatments": [
            "Xịt tia nước sạch mạnh rửa trôi đám rệp ở quy mô nhỏ.",
            "Phun dung dịch tỏi-ớt-gừng, dầu Neem hoặc xà phòng sinh học."
        ],
        "chemTreatments": [
            "Sử dụng hoạt chất Flonicamid hoặc Acetamiprid nếu mật độ quá dày."
        ],
        "preventions": [
            "Bảo vệ thiên địch tự nhiên như bọ rùa và không bón quá thừa Đạm."
        ],
        "accentHex": "#0284C7",
        "tintHex": "#EAF6FF",
        "sourceRef": "EPPO (MYZUPE) & CABI",
    },
    {
        "id": "spider_mites",
        "slug": "nhen-do",
        "eppoCode": "TETRUR",
        "nameVi": "Nhện đỏ hai chấm",
        "scientificName": "Tetranychus urticae",
        "agentType": "Côn trùng",
        "severity": "Cao",
        "affectedCrops": ["strawberry", "melon", "cucumber", "tomato", "eggplant", "okra", "green_bean", "passion_fruit"],
        "affectedParts": ["Lá"],
        "symptomTags": ["Chấm vàng lấm tấm", "Tơ mỏng mặt dưới lá", "Vàng lá"],
        "shortSymptom": "Mặt trên lá lấm tấm vàng bạc như rắc cám, mặt dưới có mạng tơ siêu mảnh.",
        "symptoms": [
            "Lá mất màu xanh, nổi chấm vàng li ti, sau chuyển màu đồng khô và rụng.",
            "Dùng kính lúp thấy nhện li ti màu đỏ cam bò dưới mạng tơ mặt dưới lá."
        ],
        "bioTreatments": [
            "Tăng độ ẩm không khí và phun rửa mặt dưới lá bằng nước sạch.",
            "Phun dầu khoáng sinh học hoặc dầu Neem định kỳ 5 ngày/lần."
        ],
        "chemTreatments": [
            "Dùng thuốc đặc trị nhện gốc Abamectin, Spiromesifen hoặc Pyridaben (luân phiên tránh kháng)."
        ],
        "preventions": [
            "Không để vườn quá khô nóng kéo dài; kiểm tra mặt dưới lá hàng tuần."
        ],
        "accentHex": "#EA580C",
        "tintHex": "#FFF7ED",
        "sourceRef": "EPPO (TETRUR) & CABI",
    },
    {
        "id": "root_rot_pythium",
        "slug": "thoi-re-pythium",
        "eppoCode": "PYTHAP",
        "nameVi": "Thối rễ nấm Pythium",
        "scientificName": "Pythium aphanidermatum",
        "agentType": "Nấm hại",
        "severity": "Cao",
        "affectedCrops": ["strawberry", "lettuce", "spinach", "cucumber", "melon", "tomato", "bell_pepper"],
        "affectedParts": ["Rễ", "Thân"],
        "symptomTags": ["Thối rễ", "Héo rũ xanh", "Vàng lá"],
        "shortSymptom": "Cây héo rũ ban ngày dù đủ nước, nhổ lên thấy rễ chuyển nâu mềm dễ tuột vỏ.",
        "symptoms": [
            "Bộ rễ trắng chuyển nâu sẫm, nhũn, phần vỏ rễ dễ tuột khỏi lõi rễ.",
            "Cây chậm phát triển, lá dưới vàng rồi héo dần."
        ],
        "bioTreatments": [
            "Ngừng tưới đẫm, tăng thoát nước và oxy cho vùng rễ.",
            "Tưới gốc nấm đối kháng Trichoderma harzianum hoặc Bacillus subtilis."
        ],
        "chemTreatments": [
            "Tưới xử lý vùng rễ bằng hoạt chất Fosetyl-Aluminium hoặc Propamocarb."
        ],
        "preventions": [
            "Không pha EC quá đặc và giữ nhiệt độ nước/giá thể mát mẻ (< 26°C)."
        ],
        "accentHex": "#B45309",
        "tintHex": "#FEF3E2",
        "sourceRef": "EPPO (PYTHAP) & CABI",
    },
    {
        "id": "soft_rot",
        "slug": "thoi-nhun-vi-khuan",
        "eppoCode": "PECCCA",
        "nameVi": "Thối nhũn vi khuẩn",
        "scientificName": "Pectobacterium carotovorum",
        "agentType": "Vi khuẩn",
        "severity": "Cao",
        "affectedCrops": ["cabbage", "bok_choy", "mustard", "lettuce", "carrot", "radish", "potato", "ginger"],
        "affectedParts": ["Thân", "Lá", "Rễ"],
        "symptomTags": ["Thối nhũn có mùi hôi", "Gãy gục gốc", "Thối rễ"],
        "shortSymptom": "Phần bẹ gốc hoặc củ mềm nhũn thành dịch nhớt, bốc mùi hôi thối đặc trưng.",
        "symptoms": [
            "Ban đầu xuất hiện vết úng nước ở cổ gốc rồi lan nhanh làm cả bắp/bẹ đổ gục.",
            "Mô cây phân hủy mềm nhũn và có mùi hôi rất rõ."
        ],
        "bioTreatments": [
            "Nhổ bỏ cây bệnh ngay, rắc vôi bột vào vị trí nhổ.",
            "Phun phòng các cây xung quanh bằng chế phẩm gốc Đồng hoặc Bacillus."
        ],
        "chemTreatments": [
            "Xử lý vùng gốc các cây chưa bệnh bằng Kasugamycin hoặc Oxolinic acid."
        ],
        "preventions": [
            "Tránh làm trầy xước bẹ/củ khi chăm sóc và không tưới đẫm ban đêm."
        ],
        "accentHex": "#DC2626",
        "tintHex": "#FEE2E2",
        "sourceRef": "EPPO (PECCCA) & CABI",
    },
    {
        "id": "anthracnose",
        "slug": "than-thu",
        "eppoCode": "COLLGL",
        "nameVi": "Bệnh thán thư",
        "scientificName": "Colletotrichum gloeosporioides / C. capsici",
        "agentType": "Nấm hại",
        "severity": "Cao",
        "affectedCrops": ["chili", "bell_pepper", "strawberry", "tomato", "green_onion", "green_bean", "passion_fruit"],
        "affectedParts": ["Quả", "Lá", "Thân"],
        "symptomTags": ["Vết lõm tròn trên quả", "Đốm nâu đen", "Vòng đồng tâm"],
        "shortSymptom": "Vết lõm tròn màu nâu đen trên quả, giữa có các vòng đồng tâm chấm cam/đen.",
        "symptoms": [
            "Trên quả xuất hiện vết tròn hơi lõm, lan rộng làm thối nhăn cả trái.",
            "Khi trời ẩm, tâm vết bệnh nổi khối bào tử màu hồng cam."
        ],
        "bioTreatments": [
            "Thu gom tiêu hủy sạch quả bệnh, không để rơi xuống đất.",
            "Phun phòng nấm đối kháng Trichoderma hoặc nano Đồng."
        ],
        "chemTreatments": [
            "Phun hoạt chất Azoxystrobin, Propineb hoặc Prochloraz trước và sau mưa."
        ],
        "preventions": [
            "Phủ màng nilon/rơm tránh nước mưa bắn bào tử từ đất lên quả."
        ],
        "accentHex": "#9333EA",
        "tintHex": "#F3E8FF",
        "sourceRef": "EPPO (COLLGL) & CABI",
    },
    {
        "id": "fusarium_wilt",
        "slug": "heo-vang-fusarium",
        "eppoCode": "FUSAOX",
        "nameVi": "Héo vàng do nấm Fusarium",
        "scientificName": "Fusarium oxysporum",
        "agentType": "Nấm hại",
        "severity": "Rất cao",
        "affectedCrops": ["tomato", "melon", "cucumber", "strawberry", "basil", "green_bean", "passion_fruit"],
        "affectedParts": ["Thân", "Rễ", "Lá"],
        "symptomTags": ["Vàng một bên tán", "Mạch dẫn nâu", "Héo rũ xanh"],
        "shortSymptom": "Lá vàng một phía cành rồi lan dần lên ngọn, chẻ thân thấy mạch gỗ nâu đen.",
        "symptoms": [
            "Thường vàng rũ một bên thân trước, sau đó toàn bộ cây héo chết.",
            "Chẻ dọc gốc thân thấy bó mạch chuyển màu nâu sẫm (nhưng không có dịch đục như héo xanh)."
        ],
        "bioTreatments": [
            "Loại bỏ cây bệnh và xử lý giá thể bằng Trichoderma liều cao.",
            "Giữ pH đất không quá chua (duy trì 6.2–6.5 để ức chế Fusarium)."
        ],
        "chemTreatments": [
            "Tưới phòng gốc các cây khỏe bằng hoạt chất Carbendazim hoặc Thiophanate-methyl ở giai đoạn sớm."
        ],
        "preventions": [
            "Ưu tiên giống kháng nấm Fusarium (ký hiệu F1/F2) và xử lý sạch giá thể."
        ],
        "accentHex": "#A21CAF",
        "tintHex": "#FDF4FF",
        "sourceRef": "EPPO (FUSAOX) & CABI",
    },
    {
        "id": "diamondback_moth",
        "slug": "sau-to-hai-rau-cai",
        "eppoCode": "PLUTMA",
        "nameVi": "Sâu tơ hại rau họ cải",
        "scientificName": "Plutella xylostella",
        "agentType": "Côn trùng",
        "severity": "Cao",
        "affectedCrops": ["cabbage", "mustard", "bok_choy", "radish"],
        "affectedParts": ["Lá"],
        "symptomTags": ["Lá thủng lỗ chỗ", "Sâu xanh nhỏ mặt dưới", "Khuyết biểu bì trắng"],
        "shortSymptom": "Sâu xanh nhỏ ăn biểu bì mặt dưới tạo lớp màng trắng mỏng rồi thủng lỗ khắp lá.",
        "symptoms": [
            "Lá rau cải bị gặm lấm tấm cửa sổ trắng trong, sau thủng xơ xác.",
            "Sâu non dài ~1 cm màu xanh nhạt, động vào hay nhả tơ rơi xuống."
        ],
        "bioTreatments": [
            "Phun chế phẩm vi khuẩn Bt (Bacillus thuringiensis) vào chiều mát — rất hiệu quả và an toàn.",
            "Đặt bẫy pheromone thu hút bướm trưởng thành."
        ],
        "chemTreatments": [
            "Luân phiên hoạt chất Chlorantraniliprole hoặc Indoxacarb nếu sâu kháng nặng."
        ],
        "preventions": [
            "Che nhà lưới chống côn trùng và luân canh với cây khác họ cải."
        ],
        "accentHex": "#0369A1",
        "tintHex": "#E0F2FE",
        "sourceRef": "EPPO (PLUTMA) & CABI",
    },
    {
        "id": "flea_beetle",
        "slug": "bo-nhay-sọc-vang",
        "eppoCode": "PHYLST",
        "nameVi": "Bọ nhảy sọc vàng",
        "scientificName": "Phyllotreta striolata",
        "agentType": "Côn trùng",
        "severity": "Cao",
        "affectedCrops": ["mustard", "bok_choy", "cabbage", "radish"],
        "affectedParts": ["Lá", "Rễ"],
        "symptomTags": ["Lá thủng lỗ tròn nhỏ", "Bọ đen nhảy nhanh"],
        "shortSymptom": "Bọ nhỏ màu đen có 2 sọc vàng nhảy tanh tách, đục hàng trăm lỗ tròn nhỏ trên lá.",
        "symptoms": [
            "Lá rau cải thủng dày đặc lỗ tròn đường kính 1–2 mm như sàng gạo.",
            "Ấu trùng sống dưới đất gặm vỏ rễ làm cây con còi cọc, dễ thối gốc."
        ],
        "bioTreatments": [
            "Che lưới mịn ngay từ khi mới gieo hạt.",
            "Phun nấm xanh Metarhizium anisopliae xuống mặt đất diệt ấu trùng."
        ],
        "chemTreatments": [
            "Phun phòng chiều tối bằng hoạt chất Dinotefuran hoặc Thiamethoxam khi mật độ bùng phát (cách ly 10 ngày)."
        ],
        "preventions": [
            "Cày phơi ải đất 7–10 ngày giữa hai vụ rau cải."
        ],
        "accentHex": "#0284C7",
        "tintHex": "#EAF6FF",
        "sourceRef": "EPPO (PHYLST) & Khuyến nông VN",
    },
    {
        "id": "fruit_fly",
        "slug": "ruoi-vang-duc-qua",
        "eppoCode": "BACTCU",
        "nameVi": "Ruồi vàng đục quả",
        "scientificName": "Zeugodacus cucurbitae / Bactrocera dorsalis",
        "agentType": "Côn trùng",
        "severity": "Cao",
        "affectedCrops": ["bitter_melon", "cucumber", "melon", "tomato", "chili", "passion_fruit"],
        "affectedParts": ["Quả"],
        "symptomTags": ["Chấm chích nhựa trên quả", "Dòi trong quả", "Rụng quả non"],
        "shortSymptom": "Vỏ quả có vết châm rỉ nhựa vàng, bên trong có dòi trắng làm thối rụng trái.",
        "symptoms": [
            "Ruồi cái chích đẻ trứng dưới vỏ quả non để lại chấm nhỏ chảy nhựa.",
            "Quả phát triển dị dạng, vàng thối bên trong đầy dòi trắng và rụng sớm."
        ],
        "bioTreatments": [
            "Bao quả sớm bằng túi giấy/vải không dệt ngay sau đậu trái — biện pháp hiệu quả nhất.",
            "Treo bẫy bả protein sinh học hoặc Cue-lure bên ngoài rìa vườn."
        ],
        "chemTreatments": [
            "Phun bả mồi điểm (Protein + Spinosad) lên tán cây rìa vườn, không phun tràn lan lên quả."
        ],
        "preventions": [
            "Thu gom toàn bộ quả rụng cho vào túi buộc kín tiêu hủy để cắt lứa dòi."
        ],
        "accentHex": "#0369A1",
        "tintHex": "#E0F2FE",
        "sourceRef": "EPPO (BACTCU) & CABI",
    },
    {
        "id": "leaf_miner",
        "slug": "sau-ve-bua",
        "eppoCode": "LIRISA",
        "nameVi": "Sâu vẽ bùa hại lá",
        "scientificName": "Liriomyza sativae",
        "agentType": "Côn trùng",
        "severity": "Trung bình",
        "affectedCrops": ["tomato", "cucumber", "melon", "green_bean", "green_onion", "celery", "lettuce"],
        "affectedParts": ["Lá"],
        "symptomTags": ["Đường ngoằn ngoèo trắng trên lá", "Khô cháy lá"],
        "shortSymptom": "Các đường hầm màu trắng bạc ngoằn ngoèo như nét vẽ ngoặc chạy khắp mặt lá.",
        "symptoms": [
            "Ấu trùng ruồi nhỏ đục ăn phần thịt lá nằm giữa hai lớp biểu bì tạo đường trắng uốn lượn.",
            "Lá bị dày đặc đường hầm sẽ khô cháy, giảm mạnh quang hợp."
        ],
        "bioTreatments": [
            "Ngắt bỏ lá bị nặng và treo bẫy dính màu vàng bắt ruồi trưởng thành.",
            "Phun dầu Neem sinh học định kỳ 5–7 ngày/lần."
        ],
        "chemTreatments": [
            "Phun hoạt chất Cyromazine hoặc Abamectin khi thấy đường hầm mới xuất hiện."
        ],
        "preventions": [
            "Giữ sạch cỏ dại xung quanh luống trồng."
        ],
        "accentHex": "#0284C7",
        "tintHex": "#EAF6FF",
        "sourceRef": "EPPO (LIRISA) & CABI",
    },
    {
        "id": "fall_armyworm",
        "slug": "sau-keo-mua-thu",
        "eppoCode": "LAPHFR",
        "nameVi": "Sâu keo mùa thu",
        "scientificName": "Spodoptera frugiperda",
        "agentType": "Côn trùng",
        "severity": "Rất cao",
        "affectedCrops": ["sweet_corn"],
        "affectedParts": ["Lá", "Quả"],
        "symptomTags": ["Lá thủng lỗ chỗ", "Phân sâu trong nõn lá", "Sâu đầu chữ Y ngược"],
        "shortSymptom": "Sâu gặm rách bươm lá nõn ngô, để lại nhiều phân mùn cưa trong loa kèn.",
        "symptoms": [
            "Lá non mở ra có hàng lỗ thủng đối xứng, nõn ngô đầy phân ẩm màu nâu.",
            "Đầu sâu có hình chữ Y ngược màu sáng và 4 chấm đen vuông ở đốt cuối bụng."
        ],
        "bioTreatments": [
            "Phun chế phẩm Bt hoặc virus NPV vào thẳng loa kèn lá lúc chiều tối.",
            "Bắt thủ công ổ trứng màu xám có lông tơ ở mặt dưới lá."
        ],
        "chemTreatments": [
            "Phun đúng thời điểm sâu tuổi 1–2 bằng Emamectin benzoate hoặc Indoxacarb."
        ],
        "preventions": [
            "Gieo trồng đồng loạt, vệ sinh tàn dư thân ngô sau thu hoạch."
        ],
        "accentHex": "#0369A1",
        "tintHex": "#E0F2FE",
        "sourceRef": "EPPO (LAPHFR) & FAO Fall Armyworm Guide",
    },
    {
        "id": "tomato_yellow_leaf_curl",
        "slug": "xoan-vang-la-virus",
        "eppoCode": "TYLCV0",
        "nameVi": "Bệnh xoăn vàng lá (Virus TYLCV)",
        "scientificName": "Tomato yellow leaf curl virus",
        "agentType": "Virus",
        "severity": "Rất cao",
        "affectedCrops": ["tomato", "chili", "bell_pepper"],
        "affectedParts": ["Lá", "Hoa"],
        "symptomTags": ["Xoăn lá non", "Vàng mép lá", "Cây lùn chùn ngọn"],
        "shortSymptom": "Lá ngọn nhỏ xoăn cụp như hình thìa, mép lá vàng, cây chùn lại không đậu trái.",
        "symptoms": [
            "Lá non nhỏ bất thường, cuốn cong lên trên, viền lá vàng sáng.",
            "Cây thấp lùn, rụng hoa hàng loạt; lây truyền hoàn toàn qua bọ phấn trắng."
        ],
        "bioTreatments": [
            "Nhổ bỏ ngay cây nhiễm nặng để cắt nguồn virus (không có thuốc chữa khỏi virus).",
            "Tập trung diệt triệt để bọ phấn trắng bằng bẫy vàng và dầu Neem."
        ],
        "chemTreatments": [
            "Chỉ dùng thuốc trừ bọ phấn trắng (Dinotefuran/Pymetrozine) bảo vệ cây khỏe chưa nhiễm."
        ],
        "preventions": [
            "Dùng giống kháng TYLCV và che lưới chắn côn trùng từ vườn ươm."
        ],
        "accentHex": "#E11D48",
        "tintHex": "#FFF1F2",
        "sourceRef": "EPPO (TYLCV0) & CABI",
    },
    {
        "id": "mosaic_virus",
        "slug": "kham-la-virus",
        "eppoCode": "CMV000",
        "nameVi": "Bệnh khảm lá virus (CMV)",
        "scientificName": "Cucumber mosaic virus",
        "agentType": "Virus",
        "severity": "Cao",
        "affectedCrops": ["cucumber", "melon", "bitter_melon", "chili", "tomato", "passion_fruit", "spinach"],
        "affectedParts": ["Lá", "Quả"],
        "symptomTags": ["Lá loang lổ xanh vàng", "Xoăn lá non", "Quả sần sùi dị dạng"],
        "shortSymptom": "Phiến lá loang lổ mảng xanh đậm – vàng nhạt, lá biến dạng hẹp, quả nổi u cục.",
        "symptoms": [
            "Lá non nổi màu khảm xanh vàng không đều, nhăn nheo biến dạng.",
            "Quả nhỏ, bề mặt sần sùi có đốm loang màu; lây mạnh qua rệp muội và dụng cụ cắt tỉa."
        ],
        "bioTreatments": [
            "Loại bỏ cây bị nặng, rửa tay và kéo bằng nước xà phòng/sữa tách béo trước khi chạm cây khỏe.",
            "Kiểm soát chặt rệp muội và bọ trĩ."
        ],
        "chemTreatments": [
            "Không có thuốc hóa học đặc trị virus; phun bổ sung vi lượng giúp cây khỏe tăng sức đề kháng."
        ],
        "preventions": [
            "Chọn giống sạch bệnh và diệt cỏ dại ký chủ trung gian."
        ],
        "accentHex": "#BE123C",
        "tintHex": "#FFF1F2",
        "sourceRef": "EPPO (CMV000) & CABI",
    },
    {
        "id": "gray_mold",
        "slug": "moc-xam-botrytis",
        "eppoCode": "BOTRCI",
        "nameVi": "Mốc xám (Thối trái Botrytis)",
        "scientificName": "Botrytis cinerea",
        "agentType": "Nấm hại",
        "severity": "Cao",
        "affectedCrops": ["strawberry", "tomato", "lettuce", "bell_pepper", "green_bean"],
        "affectedParts": ["Quả", "Hoa", "Lá"],
        "symptomTags": ["Mốc lông xám trên quả", "Thối mềm quả", "Thối hoa"],
        "shortSymptom": "Quả chín hoặc hoa phủ lớp mốc lông màu xám tro, thối mềm rất nhanh khi ẩm.",
        "symptoms": [
            "Vết thối nâu nhạt trên quả chín nhanh chóng phủ lớp bào tử mốc xám dày như nhung.",
            "Gặp phổ biến trên dâu tây và cà chua trong thời tiết lạnh ẩm, mưa phùn."
        ],
        "bioTreatments": [
            "Lót màng phủ/rơm không cho quả chạm đất; hái bỏ ngay quả mốc cho vào túi kín.",
            "Phun chế phẩm Bacillus subtilis hoặc Trichoderma phòng ngừa."
        ],
        "chemTreatments": [
            "Phun hoạt chất Iprodione, Pyrimethanil hoặc Boscalid giai đoạn trước thu hoạch (đảm bảo cách ly)."
        ],
        "preventions": [
            "Tăng thông thoáng tán lá và tưới nhỏ giọt vào gốc buổi sáng."
        ],
        "accentHex": "#6B21A8",
        "tintHex": "#F3E8FF",
        "sourceRef": "EPPO (BOTRCI) & CABI",
    },
    {
        "id": "damping_off",
        "slug": "chet-eo-cay-con",
        "eppoCode": "RHIZSO",
        "nameVi": "Chết ẻo cây con (Lở cổ rễ)",
        "scientificName": "Rhizoctonia solani / Pythium spp.",
        "agentType": "Nấm hại",
        "severity": "Cao",
        "affectedCrops": ["tomato", "lettuce", "mustard", "bok_choy", "cabbage", "bell_pepper", "cucumber", "basil"],
        "affectedParts": ["Thân", "Rễ"],
        "symptomTags": ["Thắt cổ rễ", "Gãy gục gốc", "Thối rễ"],
        "shortSymptom": "Cây con bị thắt đen ở sát mặt đất rồi đổ rạp hàng loạt dù lá còn tươi.",
        "symptoms": [
            "Phần thân sát mặt đất tóp nhỏ, chuyển nâu đen rồi cây đổ gục ngang.",
            "Lây lan thành từng chòm tròn trên khay ươm khi tưới quá đẫm."
        ],
        "bioTreatments": [
            "Ngừng tưới, đưa khay ươm ra chỗ thoáng nắng nhẹ.",
            "Tưới nấm đối kháng Trichoderma ngay khi trộn giá thể gieo hạt."
        ],
        "chemTreatments": [
            "Tưới phòng bằng Validamycin hoặc Propamocarb cho khay ươm bị đe dọa."
        ],
        "preventions": [
            "Dùng giá thể ươm sạch đã xử lý, không gieo hạt quá dày."
        ],
        "accentHex": "#7E22CE",
        "tintHex": "#FAF5FF",
        "sourceRef": "EPPO (RHIZSO) & CABI",
    },
    {
        "id": "rust_disease",
        "slug": "benh-gi-sat",
        "eppoCode": "UROMAP",
        "nameVi": "Bệnh gỉ sắt",
        "scientificName": "Uromyces appendiculatus / Puccinia spp.",
        "agentType": "Nấm hại",
        "severity": "Trung bình",
        "affectedCrops": ["green_bean", "sweet_corn", "green_onion"],
        "affectedParts": ["Lá", "Thân"],
        "symptomTags": ["Ổ bào tử màu nâu đỏ gỉ sắt", "Vàng lá", "Rụng lá"],
        "shortSymptom": "Mặt dưới lá nổi nhiều ổ mụn nhỏ màu nâu đỏ như bột gỉ sắt, quệt tay dính bột.",
        "symptoms": [
            "Xuất hiện các chấm vàng nhỏ rồi vỡ ra thành ổ bột màu nâu đỏ cam ở mặt dưới lá.",
            "Lá bệnh nặng vàng rụng sớm làm giảm năng suất đậu và bắp."
        ],
        "bioTreatments": [
            "Tỉa bỏ lá già bị nặng và giữ mật độ trồng thông thoáng.",
            "Phun chế phẩm lưu huỳnh sinh học hoặc gốc Đồng."
        ],
        "chemTreatments": [
            "Phun hoạt chất Hexaconazole, Tebuconazole hoặc Azoxystrobin."
        ],
        "preventions": [
            "Không tưới phun mưa lên tán lá vào chiều tối."
        ],
        "accentHex": "#B45309",
        "tintHex": "#FEF3C7",
        "sourceRef": "EPPO (UROMAP) & CABI",
    },
    {
        "id": "white_rust",
        "slug": "ri-trang-rau-muong",
        "eppoCode": "ALBUIP",
        "nameVi": "Bệnh rỉ trắng rau muống",
        "scientificName": "Albugo ipomoeae-panduratae",
        "agentType": "Nấm hại",
        "severity": "Trung bình",
        "affectedCrops": ["water_spinach", "mustard", "amaranth"],
        "affectedParts": ["Lá", "Thân"],
        "symptomTags": ["Mụn trắng nổi gồ mặt dưới", "Vàng lá"],
        "shortSymptom": "Mặt dưới lá nổi từng cụm mụn trắng sáng như sứ, mặt trên tương ứng bị vàng.",
        "symptoms": [
            "Các mụn nổi phồng màu trắng tinh ở mặt dưới lá và dọc thân non.",
            "Bùng phát mạnh khi trời mưa nhiều, ẩm độ cao và rau trồng quá dày."
        ],
        "bioTreatments": [
            "Cắt sát gốc toàn bộ lứa bị nặng đem hủy, phơi nắng mặt luống 2–3 ngày.",
            "Tỉa thưa mật độ rau để tăng ánh nắng."
        ],
        "chemTreatments": [
            "Phun phòng trên lứa mầm mới bằng Metalaxyl hoặc Mancozeb (chú ý cách ly 14 ngày với rau ăn lá)."
        ],
        "preventions": [
            "Không để rau quá lứa và luân canh với cây khác họ."
        ],
        "accentHex": "#7C3AED",
        "tintHex": "#F5F3FF",
        "sourceRef": "EPPO (ALBUIP) & Khuyến nông VN",
    },
    {
        "id": "black_rot",
        "slug": "thoi-den-gan-la-ho-cai",
        "eppoCode": "XANTCA",
        "nameVi": "Thối đen gân lá họ cải",
        "scientificName": "Xanthomonas campestris pv. campestris",
        "agentType": "Vi khuẩn",
        "severity": "Cao",
        "affectedCrops": ["cabbage", "bok_choy", "mustard", "radish"],
        "affectedParts": ["Lá", "Thân"],
        "symptomTags": ["Vết vàng hình chữ V mép lá", "Gân lá hóa đen"],
        "shortSymptom": "Mép lá xuất hiện mảng vàng hình chữ V hướng vào trong, các gân lá chuyển đen.",
        "symptoms": [
            "Đặc trưng rất dễ nhận: vết vàng hình chữ V ở rìa lá với mạng lưới gân màu đen rõ nét.",
            "Cắt cuống lá thấy bó mạch dẫn bị thâm đen."
        ],
        "bioTreatments": [
            "Cắt bỏ lá bệnh, không đi lại chăm sóc vườn khi lá đang ướt sương/mưa.",
            "Phun phòng chế phẩm gốc Đồng sinh học."
        ],
        "chemTreatments": [
            "Sử dụng Kasugamycin hoặc Bismerthiazol khi mới chớm xuất hiện."
        ],
        "preventions": [
            "Ngâm hạt giống nước ấm 50°C trong 20 phút trước gieo và luân canh 2 vụ."
        ],
        "accentHex": "#DC2626",
        "tintHex": "#FEF2F2",
        "sourceRef": "EPPO (XANTCA) & CABI",
    },
    {
        "id": "root_knot_nematode",
        "slug": "tuyen-trung-not-sung-re",
        "eppoCode": "MELOIN",
        "nameVi": "Tuyến trùng nốt sưng rễ",
        "scientificName": "Meloidogyne incognita",
        "agentType": "Côn trùng",
        "severity": "Cao",
        "affectedCrops": ["tomato", "cucumber", "melon", "carrot", "okra", "eggplant", "ginger", "passion_fruit"],
        "affectedParts": ["Rễ", "Lá"],
        "symptomTags": ["Rễ nổi u sưng cục", "Cây còi cọc vàng lá", "Héo rũ xanh"],
        "shortSymptom": "Cây còi cọc vàng lá chậm lớn, nhổ lên thấy bộ rễ nổi đầy u sưng như chuỗi hạt.",
        "symptoms": [
            "Rễ chính và rễ phụ phồng to thành nhiều u bướu biến dạng, mất khả năng hút nước.",
            "Trên cà rốt làm củ bị phân nhánh, sần sùi mất giá trị."
        ],
        "bioTreatments": [
            "Bón bổ sung nấm ký sinh tuyến trùng Paecilomyces lilacinus hoặc Chitosan.",
            "Trồng xen hoa cúc vạn thọ (Tagetes) giúp xua đuổi tuyến trùng tự nhiên."
        ],
        "chemTreatments": [
            "Xử lý đất trước trồng bằng hoạt chất sinh học Abamectin hoặc Fluopyram khi mật độ cao."
        ],
        "preventions": [
            "Cày phơi ải đất kỹ, bón nhiều phân hữu cơ hoai mục ủ Trichoderma."
        ],
        "accentHex": "#0369A1",
        "tintHex": "#E0F2FE",
        "sourceRef": "EPPO (MELOIN) & CABI",
    },
    {
        "id": "iron_chlorosis",
        "slug": "vang-la-gan-xanh-thieu-sat",
        "eppoCode": None,
        "nameVi": "Vàng lá gân xanh (Thiếu Sắt / Bó rễ pH cao)",
        "scientificName": "Iron Chlorosis (High pH Lockout)",
        "agentType": "Dinh dưỡng",
        "severity": "Trung bình",
        "affectedCrops": ["strawberry", "tomato", "bell_pepper", "spinach", "lettuce", "passion_fruit"],
        "affectedParts": ["Lá"],
        "symptomTags": ["Vàng lá non gân vẫn xanh", "Cây còi cọc vàng lá"],
        "shortSymptom": "Lá non trên ngọn chuyển vàng trắng nhưng toàn bộ gân lá vẫn còn xanh đậm.",
        "symptoms": [
            "Xuất hiện trước tiên trên lá non ở ngọn (khác thiếu Đạm xuất hiện ở lá già).",
            "Nguyên nhân phổ biến nhất là pH vượt > 6.6 khiến rễ bị khóa hấp thụ Sắt."
        ],
        "bioTreatments": [
            "Kiểm tra và hạ pH nước/giá thể về ngưỡng tối ưu 5.8–6.1.",
            "Không tưới quá đẫm gây thiếu oxy vùng rễ."
        ],
        "chemTreatments": [
            "Bổ sung Sắt chelate (Fe-EDDHA hoặc Fe-EDTA) tưới gốc hoặc phun nhẹ qua lá."
        ],
        "preventions": [
            "Giữ pH ổn định quanh 5.8–6.2 bằng công cụ Tính pH & EC chung."
        ],
        "accentHex": "#D97706",
        "tintHex": "#FFFBEB",
        "sourceRef": "FAO Plant Nutrition Manual",
    },
    {
        "id": "nitrogen_deficiency",
        "slug": "thieu-dam-vang-la-gia",
        "eppoCode": None,
        "nameVi": "Thiếu Đạm (Vàng lá già)",
        "scientificName": "Nitrogen Deficiency",
        "agentType": "Dinh dưỡng",
        "severity": "Nhẹ",
        "affectedCrops": ["lettuce", "mustard", "water_spinach", "bok_choy", "cabbage", "sweet_corn", "tomato", "cucumber"],
        "affectedParts": ["Lá"],
        "symptomTags": ["Vàng đều lá già phía dưới", "Cây còi cọc vàng lá"],
        "shortSymptom": "Lá già phía gốc vàng đều từ chóp lá vào trong, thân gầy mảnh và lớn chậm.",
        "symptoms": [
            "Lá già ở tầng dưới chuyển xanh nhạt rồi vàng đều, sau rụng sớm.",
            "Cây thấp bé, tán hẹp, màu lá tổng thể nhạt thiếu sức sống."
        ],
        "bioTreatments": [
            "Bổ sung phân hữu cơ giàu đạm (đạm cá, phân trùn quế, dịch chuối-đậu tương ủ).",
            "Kiểm tra xem EC dung dịch có đang pha quá loãng hay không."
        ],
        "chemTreatments": [
            "Tăng nhẹ phân NPK cân đối giàu Đạm (ví dụ 20-10-10) đúng theo EC giai đoạn sinh trưởng."
        ],
        "preventions": [
            "Bón phân đúng định kỳ theo từng giai đoạn sinh trưởng trong thư viện."
        ],
        "accentHex": "#CA8A04",
        "tintHex": "#FEFCE8",
        "sourceRef": "FAO Plant Nutrition Manual",
    },
    {
        "id": "potassium_deficiency",
        "slug": "thieu-kali-chay-mep-la-gia",
        "eppoCode": None,
        "nameVi": "Thiếu Kali (Cháy mép lá già)",
        "scientificName": "Potassium Deficiency",
        "agentType": "Dinh dưỡng",
        "severity": "Trung bình",
        "affectedCrops": ["tomato", "melon", "strawberry", "bell_pepper", "potato", "passion_fruit", "cucumber"],
        "affectedParts": ["Lá", "Quả"],
        "symptomTags": ["Cháy mép lá già", "Vàng mép lá", "Quả nhạt chín không đều"],
        "shortSymptom": "Rìa lá già chuyển vàng rồi cháy nâu khô, quả chín loang màu và kém ngọt.",
        "symptoms": [
            "Mép các lá già cháy vàng-nâu trong khi phần giữa lá còn xanh.",
            "Quả cà chua/dưa lưới nhỏ, ruột xốp, chín không đều màu."
        ],
        "bioTreatments": [
            "Bón tro bếp sạch rây mịn hoặc dịch chuối ủ hữu cơ giàu Kali.",
            "Giữ ẩm đều để rễ hấp thụ Kali thuận lợi."
        ],
        "chemTreatments": [
            "Bổ sung Kali Sunfat (K2SO4) hoặc phân NPK giàu Kali giai đoạn nuôi quả."
        ],
        "preventions": [
            "Tăng tỷ lệ Kali ngay khi cây chuyển sang giai đoạn ra hoa – nuôi quả."
        ],
        "accentHex": "#D97706",
        "tintHex": "#FFF7ED",
        "sourceRef": "FAO Plant Nutrition Manual",
    },
    {
        "id": "magnesium_deficiency",
        "slug": "thieu-magie-la-gia",
        "eppoCode": None,
        "nameVi": "Thiếu Magie (Vàng giữa gân lá già)",
        "scientificName": "Magnesium Deficiency",
        "agentType": "Dinh dưỡng",
        "severity": "Nhẹ",
        "affectedCrops": ["tomato", "bell_pepper", "cucumber", "melon", "potato", "cabbage"],
        "affectedParts": ["Lá"],
        "symptomTags": ["Vàng giữa gân lá già", "Vàng lá"],
        "shortSymptom": "Phần thịt giữa các gân trên lá già bị vàng loang trong khi gân lá vẫn xanh.",
        "symptoms": [
            "Ngược với thiếu Sắt: biểu hiện xuất hiện ở lá già tầng dưới trước.",
            "Hay gặp khi bón quá nhiều Kali hoặc pH đất quá thấp (< 5.5)."
        ],
        "bioTreatments": [
            "Bón bổ sung vôi Dolomite (giàu Ca và Mg) nếu đất bị chua.",
            "Cân đối lại lượng Kali không để vượt quá mức khuyến nghị."
        ],
        "chemTreatments": [
            "Pha muối Epsom (MgSO4 · 7H2O) nồng độ 1–2 g/lít tưới gốc hoặc phun qua lá."
        ],
        "preventions": [
            "Duy trì pH 6.0–6.3 và cân bằng tỷ lệ K : Ca : Mg."
        ],
        "accentHex": "#CA8A04",
        "tintHex": "#FEFCE8",
        "sourceRef": "FAO Plant Nutrition Manual",
    },
    {
        "id": "salt_burn_high_ec",
        "slug": "chay-re-soc-phan-ec-cao",
        "eppoCode": None,
        "nameVi": "Cháy rễ & Sốc phân (EC quá cao)",
        "scientificName": "Osmotic Salt Stress",
        "agentType": "Dinh dưỡng",
        "severity": "Cao",
        "affectedCrops": ["lettuce", "strawberry", "spinach", "cucumber", "basil", "bok_choy"],
        "affectedParts": ["Rễ", "Lá"],
        "symptomTags": ["Cháy mép lá", "Héo rũ xanh", "Đầu rễ nâu đen"],
        "shortSymptom": "Cây héo dù đủ nước, mép lá cháy sém khô nhanh sau khi bón phân đậm đặc.",
        "symptoms": [
            "Đầu rễ non chuyển nâu cháy, cây mất nước ngược do áp suất thẩm thấu cao.",
            "Xảy ra nhanh nhất vào buổi trưa nắng gắt khi pha chung EC cao cho rau ăn lá."
        ],
        "bioTreatments": [
            "Xả rửa ngay giá thể bằng nước sạch (EC < 0.3) để hạ nồng độ muối tức thì.",
            "Dùng công cụ Tính pH & EC chung để chọn mức EC an toàn cho cây nhạy cảm."
        ],
        "chemTreatments": [
            "Không bón thêm bất kỳ loại phân nào trong 3–5 ngày cho tới khi ra rễ trắng mới."
        ],
        "preventions": [
            "Giảm EC 15–20% vào khung trưa nắng và không trộn chung cây cần EC quá lệch."
        ],
        "accentHex": "#DC2626",
        "tintHex": "#FEF2F2",
        "sourceRef": "Optimal Transport Agronomy Model & FAO",
    },
    {
        "id": "beet_armyworm",
        "slug": "sau-xanh-da-lang",
        "eppoCode": "LAPHEX",
        "nameVi": "Sâu xanh da láng",
        "scientificName": "Spodoptera exigua",
        "agentType": "Côn trùng",
        "severity": "Cao",
        "affectedCrops": ["green_onion", "amaranth", "spinach", "cabbage", "chili", "tomato", "okra"],
        "affectedParts": ["Lá", "Quả"],
        "symptomTags": ["Lá thủng lỗ chỗ", "Sâu chui trong ống hành", "Ăn khuyết lá"],
        "shortSymptom": "Sâu màu xanh bóng có sọc vàng bên hông, chui vào trong ống hành hoặc gặm nát lá.",
        "symptoms": [
            "Trên hành lá sâu đục chui vào rỗng bên trong ống lá làm lá trắng bạc và gãy gập.",
            "Hoạt động ăn phá mạnh vào ban đêm và sáng sớm."
        ],
        "bioTreatments": [
            "Ngắt ổ trứng có lớp lông trắng ở đầu lá hành, bắt sâu lúc sáng sớm.",
            "Phun virus NPV hoặc vi khuẩn Bt vào chiều tối."
        ],
        "chemTreatments": [
            "Luân phiên hoạt chất Lufenuron, Chlorfenapyr hoặc Emamectin benzoate."
        ],
        "preventions": [
            "Bẫy pheromone và vệ sinh sạch tàn dư vụ trước."
        ],
        "accentHex": "#0284C7",
        "tintHex": "#EAF6FF",
        "sourceRef": "EPPO (LAPHEX) & CABI",
    },
    {
        "id": "fruit_borer",
        "slug": "sau-duc-qua",
        "eppoCode": "HELIAR",
        "nameVi": "Sâu đục quả (Sâu xanh đục trái)",
        "scientificName": "Helicoverpa armigera / Leucinodes orbonalis",
        "agentType": "Côn trùng",
        "severity": "Cao",
        "affectedCrops": ["tomato", "eggplant", "bell_pepper", "chili", "okra", "sweet_corn", "green_bean"],
        "affectedParts": ["Quả", "Hoa"],
        "symptomTags": ["Lỗ đục tròn trên quả", "Phân sâu ngoài vỏ quả", "Rụng quả non"],
        "shortSymptom": "Trên quả có lỗ đục tròn kèm phân sâu đẩy ra ngoài, làm thối rụng trái.",
        "symptoms": [
            "Sâu non gặm nụ hoa rồi chui vào bên trong quả non ăn thịt quả và hạt.",
            "Nước mưa lọt qua lỗ đục gây thối nhũn nhanh cả quả."
        ],
        "bioTreatments": [
            "Hái bỏ quả bị đục tiêu hủy ngay để sâu không hóa nhộng.",
            "Phun chế phẩm Bt hoặc NPV lúc sâu mới nở chưa chui vào quả."
        ],
        "chemTreatments": [
            "Sử dụng hoạt chất Chlorantraniliprole hoặc Indoxacarb vào chiều mát."
        ],
        "preventions": [
            "Treo bẫy pheromone và dọn cỏ dại quanh bờ vườn."
        ],
        "accentHex": "#0369A1",
        "tintHex": "#E0F2FE",
        "sourceRef": "EPPO (HELIAR) & CABI",
    },
    {
        "id": "cercospora_leaf_spot",
        "slug": "dom-la-cercospora",
        "eppoCode": "CERCCA",
        "nameVi": "Đốm mắt cua (Cercospora)",
        "scientificName": "Cercospora capsici / C. beticola",
        "agentType": "Nấm hại",
        "severity": "Trung bình",
        "affectedCrops": ["chili", "bell_pepper", "spinach", "amaranth", "carrot", "okra"],
        "affectedParts": ["Lá"],
        "symptomTags": ["Đốm tròn tâm trắng viền nâu", "Vàng lá", "Rụng lá"],
        "shortSymptom": "Đốm tròn nhỏ giữa trắng xám có viền nâu sẫm giống mắt cua, lá rụng sớm.",
        "symptoms": [
            "Nhiều đốm tròn đường kính 3–5 mm có tâm sáng màu xám trắng và viền nâu đậm.",
            "Khi bệnh nặng các đốm liên kết làm lá vàng và rụng trơ cành."
        ],
        "bioTreatments": [
            "Cắt bỏ lá bệnh dưới gốc, tránh tưới văng đất lên lá.",
            "Phun chế phẩm gốc Đồng sinh học hoặc nano Bạc."
        ],
        "chemTreatments": [
            "Phun hoạt chất Difenoconazole hoặc Mancozeb luân phiên."
        ],
        "preventions": [
            "Bón cân đối phân bón và giữ vườn thông thoáng."
        ],
        "accentHex": "#7C3AED",
        "tintHex": "#F5F3FF",
        "sourceRef": "EPPO (CERCCA) & CABI",
    },
    {
        "id": "gummy_stem_blight",
        "slug": "nut-than-chay-nhua",
        "eppoCode": "DIDYBR",
        "nameVi": "Nứt thân chảy nhựa (Họ bầu bí)",
        "scientificName": "Stagonosporopsis cucurbitacearum",
        "agentType": "Nấm hại",
        "severity": "Rất cao",
        "affectedCrops": ["melon", "cucumber", "bitter_melon"],
        "affectedParts": ["Thân", "Lá"],
        "symptomTags": ["Nứt gốc chảy nhựa nâu đỏ", "Héo rũ xanh", "Khô cháy lá"],
        "shortSymptom": "Gốc thân nứt dọc và rỉ giọt nhựa màu hổ phách nâu đỏ, dây héo nhanh.",
        "symptoms": [
            "Vết bệnh úng nước ở đốt thân và gốc, sau nứt vỏ tiết nhựa màu nâu cánh gián.",
            "Trên lá tạo vết cháy nâu hình chữ V từ mép lá ăn vào."
        ],
        "bioTreatments": [
            "Quét trực tiếp hỗn hợp vôi + gốc Đồng sinh học lên vết nứt thân.",
            "Giữ cổ rễ luôn khô thoáng, tránh nước nhỏ giọt trúng thẳng vào gốc."
        ],
        "chemTreatments": [
            "Phun quét hoạt chất Azoxystrobin + Difenoconazole hoặc Chlorothalonil."
        ],
        "preventions": [
            "Không làm xước thân khi cuốn dây lên giàn và khử trùng kéo tỉa."
        ],
        "accentHex": "#9333EA",
        "tintHex": "#FAF5FF",
        "sourceRef": "EPPO (DIDYBR) & CABI",
    },
    {
        "id": "common_scab",
        "slug": "ghe-cu-khoai-tay",
        "eppoCode": "STRESC",
        "nameVi": "Bệnh ghẻ củ (Khoai tây & Củ cải)",
        "scientificName": "Streptomyces scabies",
        "agentType": "Vi khuẩn",
        "severity": "Trung bình",
        "affectedCrops": ["potato", "carrot", "radish"],
        "affectedParts": ["Rễ"],
        "symptomTags": ["Vỏ củ sần sùi đóng vảy nâu", "Lõm ghẻ trên củ"],
        "shortSymptom": "Bề mặt vỏ củ đóng nhiều mảng sần xù xì màu nâu như vảy ghẻ.",
        "symptoms": [
            "Vỏ củ xuất hiện các mảng sần nâu hơi lồi hoặc lõm làm giảm thẩm mỹ và bảo quản kém.",
            "Bùng phát mạnh khi đất quá kiềm (pH > 6.5) và khô hạn lúc đang hình thành củ."
        ],
        "bioTreatments": [
            "Giữ pH đất ở mức hơi chua (5.4–5.8 đối với khoai tây).",
            "Duy trì độ ẩm đều đặn trong suốt 4–6 tuần hình thành củ."
        ],
        "chemTreatments": [
            "Chủ yếu xử lý củ giống sạch bệnh và điều chỉnh pH đất, hạn chế hóa chất."
        ],
        "preventions": [
            "Không bón vôi sống trực tiếp ngay trước vụ trồng khoai tây."
        ],
        "accentHex": "#B45309",
        "tintHex": "#FEF3C7",
        "sourceRef": "EPPO (STRESC) & CABI",
    },
    {
        "id": "brown_spot_passion",
        "slug": "dom-nau-chanh-day",
        "eppoCode": "ALTEPA",
        "nameVi": "Bệnh đốm nâu (Chanh dây & Rau màu)",
        "scientificName": "Alternaria passiflorae",
        "agentType": "Nấm hại",
        "severity": "Cao",
        "affectedCrops": ["passion_fruit", "carrot", "cabbage"],
        "affectedParts": ["Lá", "Quả", "Thân"],
        "symptomTags": ["Đốm nâu đen", "Rụng lá", "Vết lõm nâu trên quả"],
        "shortSymptom": "Đốm nâu tròn lớn trên lá và vết lõm màu nâu sẫm trên vỏ quả làm rụng trái.",
        "symptoms": [
            "Trên lá có chấm nâu đỏ lan thành mảng nâu tròn khiến lá rụng hàng loạt.",
            "Trên quả chanh dây xuất hiện vết nâu nhăn hơi lõm làm giảm phẩm chất."
        ],
        "bioTreatments": [
            "Tỉa cành thông thoáng giàn sau mỗi đợt thu trái.",
            "Phun phòng gốc Đồng sinh học định kỳ vào mùa mưa."
        ],
        "chemTreatments": [
            "Luân phiên hoạt chất Mancozeb, Propineb hoặc Azoxystrobin."
        ],
        "preventions": [
            "Thu dọn lá và quả rụng dưới gốc để giảm nguồn bào tử nấm."
        ],
        "accentHex": "#9333EA",
        "tintHex": "#FAF5FF",
        "sourceRef": "EPPO (ALTEPA) & Khuyến nông Tây Nguyên",
    },
]


TIPS: list[dict[str, Any]] = [
    {
        "id": "tip_water_morning",
        "cropId": None,
        "topic": "Tưới nước",
        "title": "Tưới nước vào sáng sớm 6h–8h",
        "subtitle": "Giúp lá khô nhanh, giảm 70% nấm bệnh",
        "iconKey": "water_drop",
        "colorHex": "#0284C7",
        "tintHex": "#EAF6FF",
        "details": [
            "Tưới buổi sáng giúp cây đủ nước cho cả ngày quang hợp và tán lá kịp khô ráo trước tối.",
            "Tránh tưới phun lên lá sau 17h vì độ ẩm đọng qua đêm kích thích sương mai và thối nhũn."
        ],
    },
    {
        "id": "tip_ph_window",
        "cropId": None,
        "topic": "Dinh dưỡng",
        "title": "Giữ pH tối ưu từ 5.8 đến 6.3",
        "subtitle": "Ngưỡng rễ hấp thụ phân & vi lượng tốt nhất",
        "iconKey": "science",
        "colorHex": "#008744",
        "tintHex": "#EAF7EF",
        "details": [
            "pH trên 6.6 dễ khóa Sắt, Mangan, Kẽm khiến lá non bị vàng gân xanh (bó rễ).",
            "pH dưới 5.3 làm giảm hấp thụ Canxi, Magie và gây ngộ độc nhôm vùng rễ."
        ],
    },
    {
        "id": "tip_ec_sunny",
        "cropId": None,
        "topic": "Dinh dưỡng",
        "title": "Pha loãng phân vào ngày nắng nóng",
        "subtitle": "Giảm EC 15–20% để bảo vệ bộ rễ",
        "iconKey": "wb_sunny",
        "colorHex": "#D97706",
        "tintHex": "#FFF6E5",
        "details": [
            "Trời nắng gắt (> 32°C) cây thoát hơi nước mạnh nên hút nước nhanh hơn hút khoáng.",
            "Hạ EC xuống mức an toàn giúp ngăn sốc thẩm thấu và cháy rìa lá (tipburn)."
        ],
    },
    {
        "id": "tip_spray_window",
        "cropId": None,
        "topic": "Phòng bệnh",
        "title": "Chọn cửa sổ phun thuốc sinh học đúng lúc",
        "subtitle": "Gió < 12 km/h, không mưa trong 4 giờ tới",
        "iconKey": "air",
        "colorHex": "#0D9488",
        "tintHex": "#E8FAF8",
        "details": [
            "Phun vào sáng sớm hoặc chiều mát để hạn chế bay hơi và không gây cháy lá.",
            "Không phun khi trời sắp mưa hoặc gió mạnh làm thuốc rửa trôi và bay tạt."
        ],
    },
    {
        "id": "tip_prune_lower",
        "cropId": "tomato",
        "topic": "Chăm sóc",
        "title": "Tỉa lá già sát gốc cho cây ăn quả",
        "subtitle": "Thông thoáng gốc, ngăn đất bắn bào tử nấm",
        "iconKey": "content_cut",
        "colorHex": "#7C3AED",
        "tintHex": "#F3EEFF",
        "details": [
            "Tỉa bỏ lá già dưới chùm quả đầu tiên trên cà chua, dưa chuột giúp nắng lọt xuống gốc.",
            "Sát khuẩn kéo cắt bằng cồn 70° trước khi chuyển sang cây khác để tránh lây virus."
        ],
    },
    {
        "id": "tip_trichoderma",
        "cropId": None,
        "topic": "Đất & Giá thể",
        "title": "Bổ sung nấm đối kháng Trichoderma",
        "subtitle": "Lá chắn sinh học bảo vệ bộ rễ khỏe mạnh",
        "iconKey": "shield",
        "colorHex": "#15803D",
        "tintHex": "#ECFDF3",
        "details": [
            "Trộn Trichoderma vào giá thể hoặc tưới gốc định kỳ 15–20 ngày/lần.",
            "Không trộn chung Trichoderma cùng lúc với thuốc diệt nấm hóa học."
        ],
    },
    {
        "id": "tip_sticky_trap",
        "cropId": None,
        "topic": "Phòng bệnh",
        "title": "Dùng bẫy dính màu vàng & xanh dương",
        "subtitle": "Phát hiện sớm bọ phấn trắng, bọ trĩ, rệp",
        "iconKey": "bug_report",
        "colorHex": "#CA8A04",
        "tintHex": "#FEF9C3",
        "details": [
            "Bẫy vàng thu hút mạnh bọ phấn trắng, rệp muội và ruồi vẽ bùa.",
            "Bẫy xanh dương thu hút đặc hiệu bọ trĩ hại ớt, dưa lưới và dâu tây."
        ],
    },
    {
        "id": "tip_crop_rotation",
        "cropId": None,
        "topic": "Canh tác",
        "title": "Luân canh khác họ sau mỗi vụ",
        "subtitle": "Cắt đứt vòng đời nấm héo xanh & tuyến trùng",
        "iconKey": "autorenew",
        "colorHex": "#1976D2",
        "tintHex": "#EBF4FF",
        "details": [
            "Không trồng liên tiếp cà chua → ớt → khoai tây (cùng họ Cà) trên cùng đất cũ.",
            "Xen kẽ với cây họ Hành tỏi hoặc họ Đậu giúp đất phục hồi tự nhiên."
        ],
    },
    {
        "id": "tip_mulching",
        "cropId": "strawberry",
        "topic": "Chăm sóc",
        "title": "Phủ rơm hoặc màng phủ giữ ẩm gốc",
        "subtitle": "Chống cỏ dại, giữ rễ mát và quả luôn sạch",
        "iconKey": "layers",
        "colorHex": "#B45309",
        "tintHex": "#FEF3C7",
        "details": [
            "Lớp rơm rạ khô dày 3–5 cm giúp giảm bốc hơi nước và giữ nhiệt độ vùng rễ ổn định.",
            "Ngăn quả dâu tây, dưa chuột chạm trực tiếp đất ẩm gây nấm mốc xám."
        ],
    },
    {
        "id": "tip_calcium_consistency",
        "cropId": "bell_pepper",
        "topic": "Dinh dưỡng",
        "title": "Tưới đều để phòng thối đáy quả",
        "subtitle": "Canxi chỉ di chuyển theo dòng nước lên quả",
        "iconKey": "opacity",
        "colorHex": "#EA580C",
        "tintHex": "#FFF7ED",
        "details": [
            "Nhiều vườn đủ Canxi trong đất nhưng quả vẫn thối đáy do tưới lúc quá khô lúc quá ướt.",
            "Chia nhỏ lần tưới trong ngày giúp dòng nhựa vận chuyển Canxi liên tục lên trái non."
        ],
    },
    {
        "id": "tip_bagging_fruit",
        "cropId": "bitter_melon",
        "topic": "Phòng bệnh",
        "title": "Bao trái sớm phòng ruồi vàng 100%",
        "subtitle": "Giảm tối đa thuốc trừ sâu trên quả ăn tươi",
        "iconKey": "inventory_2",
        "colorHex": "#0F766E",
        "tintHex": "#F0FDFA",
        "details": [
            "Bao quả khổ qua, dưa lưới, ổi khi quả vừa rụng râu hoa (dài 4–5 cm).",
            "Dùng túi giấy chuyên dụng hoặc túi lưới mịn có lỗ thoát hơi ẩm ở đáy."
        ],
    },
    {
        "id": "tip_harvest_morning",
        "cropId": "lettuce",
        "topic": "Thu hoạch",
        "title": "Thu hoạch rau ăn lá vào sáng sớm",
        "subtitle": "Rau giòn nhất, ít nitrat và bảo quản lâu",
        "iconKey": "eco",
        "colorHex": "#008744",
        "tintHex": "#EAF7EF",
        "details": [
            "Sáng sớm (6h–8h) mô lá căng nước tối đa, giúp rau xà lách và cải giữ độ giòn gấp đôi.",
            "Ngưng bón phân đạm tối thiểu 7 ngày trước thu hoạch để đảm bảo rau an toàn."
        ],
    },
]


def sql_str(val: str | None) -> str:
    if val is None:
        return "NULL"
    escaped = val.replace("'", "''")
    return f"'{escaped}'"


def sql_text_array(items: list[str]) -> str:
    if not items:
        return "'{}'::text[]"
    inner = ", ".join(sql_str(x) for x in items)
    return f"ARRAY[{inner}]::text[]"


def sql_jsonb(obj: Any) -> str:
    raw = json.dumps(obj, ensure_ascii=False).replace("'", "''")
    return f"'{raw}'::jsonb"


FERTILIZERS: list[dict[str, Any]] = [
    {
        "id": "dau_trau_30_10_10",
        "name": "Đầu Trâu NPK 30-10-10 + TE",
        "brand": "Phân bón Bình Điền",
        "npkLabel": "30-10-10 + TE",
        "nPct": 30.0,
        "pPct": 10.0,
        "kPct": 10.0,
        "fertilizerType": "NPK Bón gốc",
        "suitableStages": ["seedling", "vegetative"],
        "usageGuide": "Hòa tưới gốc hoặc rải nhẹ cách gốc 5–10 cm giúp bung đọt, xanh dày lá rau ăn lá.",
        "priceRangeVnd": "20.000 – 25.000 đ/kg",
        "packUnit": "kg",
        "highlights": "Giàu Đạm + vi lượng TE, lý tưởng cho xà lách, cải ngọt, rau muống giai đoạn phát triển thân lá.",
    },
    {
        "id": "dau_trau_16_16_8",
        "name": "Đầu Trâu NPK 16-16-8 + 13S",
        "brand": "Phân bón Bình Điền",
        "npkLabel": "16-16-8 + 13S",
        "nPct": 16.0,
        "pPct": 16.0,
        "kPct": 8.0,
        "fertilizerType": "NPK Bón gốc",
        "suitableStages": ["seedling", "vegetative"],
        "usageGuide": "Bón lót hoặc bón thúc giai đoạn cây con – kiến thiết cơ bản, kích rễ phát triển đều.",
        "priceRangeVnd": "16.000 – 20.000 đ/kg",
        "packUnit": "kg",
        "highlights": "Cân bằng Đạm – Lân + Lưu huỳnh (13S), bán rộng rãi tại hầu hết đại lý vật tư nông nghiệp VN.",
    },
    {
        "id": "dau_trau_20_20_15",
        "name": "Đầu Trâu NPK 20-20-15 + TE",
        "brand": "Phân bón Bình Điền",
        "npkLabel": "20-20-15 + TE",
        "nPct": 20.0,
        "pPct": 20.0,
        "kPct": 15.0,
        "fertilizerType": "NPK Bón gốc",
        "suitableStages": ["vegetative", "flowering"],
        "usageGuide": "Bón thúc giữa vụ cho cà chua, dưa chuột, ớt, bắp cải; chia làm 2–3 lần cách nhau 12–15 ngày.",
        "priceRangeVnd": "18.000 – 23.000 đ/kg",
        "packUnit": "kg",
        "highlights": "Công thức đa dụng quốc dân, giúp thân mập, lá khỏe và chuẩn bị phân hóa mầm hoa.",
    },
    {
        "id": "phu_my_16_16_8",
        "name": "NPK Phú Mỹ 16-16-8 + TE",
        "brand": "Đạm Phú Mỹ (PVFCCo)",
        "npkLabel": "16-16-8 + TE",
        "nPct": 16.0,
        "pPct": 16.0,
        "kPct": 8.0,
        "fertilizerType": "NPK Bón gốc",
        "suitableStages": ["seedling", "vegetative"],
        "usageGuide": "Công nghệ hóa học 1 hạt đồng đều, dễ hòa tan; bón thúc cho rau màu và cây con mới bén rễ.",
        "priceRangeVnd": "15.000 – 19.000 đ/kg",
        "packUnit": "kg",
        "highlights": "Dinh dưỡng phân bố đều trong từng hạt, giảm hiện tượng cây lớn không đồng đều.",
    },
    {
        "id": "phu_my_20_20_15",
        "name": "NPK Phú Mỹ 20-20-15 + TE",
        "brand": "Đạm Phú Mỹ (PVFCCo)",
        "npkLabel": "20-20-15 + TE",
        "nPct": 20.0,
        "pPct": 20.0,
        "kPct": 15.0,
        "fertilizerType": "NPK Bón gốc",
        "suitableStages": ["vegetative", "flowering"],
        "usageGuide": "Bón gốc cách rễ 8–10 cm rồi tưới đẫm nước, phù hợp giai đoạn vươn thân và bắt đầu ra nụ.",
        "priceRangeVnd": "18.000 – 22.000 đ/kg",
        "packUnit": "kg",
        "highlights": "Hạt một màu tan nhanh, bổ sung vi lượng giúp bộ tán khỏe và hoa mập.",
    },
    {
        "id": "yaramila_complex",
        "name": "YaraMila Complex 12-11-18 + TE",
        "brand": "Yara Việt Nam",
        "npkLabel": "12-11-18 + SOP",
        "nPct": 12.0,
        "pPct": 11.0,
        "kPct": 18.0,
        "fertilizerType": "NPK Bón gốc",
        "suitableStages": ["flowering", "fruiting"],
        "usageGuide": "Bón thúc giai đoạn ra hoa – nuôi quả/củ; dùng Kali trắng (SOP) không Clo, an toàn cho dâu tây & khoai tây.",
        "priceRangeVnd": "28.000 – 35.000 đ/kg",
        "packUnit": "kg",
        "highlights": "Phức hợp cao cấp chứa đạm kép Nitrat + Amon, tan hoàn toàn không để cặn muối hại rễ.",
    },
    {
        "id": "yaramila_winner",
        "name": "YaraMila Winner 15-9-20 + TE",
        "brand": "Yara Việt Nam",
        "npkLabel": "15-9-20 + TE",
        "nPct": 15.0,
        "pPct": 9.0,
        "kPct": 20.0,
        "fertilizerType": "NPK Bón gốc",
        "suitableStages": ["fruiting"],
        "usageGuide": "Chuyên bón giai đoạn nuôi trái to, tạo lưới (dưa lưới) và lên màu ngọt trái (cà chua, ớt chuông).",
        "priceRangeVnd": "28.000 – 35.000 đ/kg",
        "packUnit": "kg",
        "highlights": "Tỷ lệ Kali cao (20%) giúp tăng độ ngọt Brix, quả chắc thịt và bảo quản lâu.",
    },
    {
        "id": "dau_trau_mk501",
        "name": "Đầu Trâu MK 501 (30-15-10)",
        "brand": "Phân bón Bình Điền",
        "npkLabel": "30-15-10 + TE",
        "nPct": 30.0,
        "pPct": 15.0,
        "kPct": 10.0,
        "fertilizerType": "Phân bón lá",
        "suitableStages": ["seedling", "vegetative"],
        "usageGuide": "Pha 1–2 g/lít nước phun ướt đều lá vào sáng sớm hoặc chiều mát, định kỳ 7–10 ngày/lần.",
        "priceRangeVnd": "30.000 – 38.000 đ/hũ 100g",
        "packUnit": "g",
        "highlights": "Kích rễ mạnh, nảy chồi nhanh và phục hồi cây con sau khi trồng mới.",
    },
    {
        "id": "dau_trau_mk701",
        "name": "Đầu Trâu MK 701 (10-30-20)",
        "brand": "Phân bón Bình Điền",
        "npkLabel": "10-30-20 + TE",
        "nPct": 10.0,
        "pPct": 30.0,
        "kPct": 20.0,
        "fertilizerType": "Phân bón lá",
        "suitableStages": ["flowering"],
        "usageGuide": "Pha 1–2 g/lít nước phun 2–3 lần trước khi hoa nở rộ giúp ra hoa đồng loạt, tăng đậu trái.",
        "priceRangeVnd": "30.000 – 38.000 đ/hũ 100g",
        "packUnit": "g",
        "highlights": "Hàm lượng Lân (30%) rất cao chuyên kích thích phân hóa mầm hoa cho cà chua, dâu tây, ớt.",
    },
    {
        "id": "dau_trau_mk901",
        "name": "Đầu Trâu MK 901 (15-20-25)",
        "brand": "Phân bón Bình Điền",
        "npkLabel": "15-20-25 + TE",
        "nPct": 15.0,
        "pPct": 20.0,
        "kPct": 25.0,
        "fertilizerType": "Phân bón lá",
        "suitableStages": ["fruiting"],
        "usageGuide": "Pha 1–2 g/lít nước phun định kỳ 7–10 ngày/lần khi trái đang lớn; ngưng trước thu hoạch 7 ngày.",
        "priceRangeVnd": "30.000 – 38.000 đ/hũ 100g",
        "packUnit": "g",
        "highlights": "Giàu Kali (25%) giúp trái lớn đều, bóng đẹp, tăng hương vị và chống nứt trái.",
    },
    {
        "id": "canxi_bo_calcinit",
        "name": "YaraLiva Calcinit / Canxi Bo",
        "brand": "Yara / Hợp Trí",
        "npkLabel": "15.5% N + 26% CaO + Bo",
        "nPct": 15.5,
        "pPct": 0.0,
        "kPct": 0.0,
        "fertilizerType": "Trung vi lượng",
        "suitableStages": ["flowering", "fruiting", "vegetative"],
        "usageGuide": "Pha 1–1.5 g/lít tưới gốc hoặc phun nhẹ sáng sớm (không pha chung phân giàu Lân/Sulfat).",
        "priceRangeVnd": "22.000 – 32.000 đ/kg",
        "packUnit": "kg",
        "highlights": "Đặc trị phòng thối đáy quả cà chua, ớt chuông và chống cháy rìa lá (tipburn) ở rau xà lách.",
    },
    {
        "id": "huu_co_song_gianh",
        "name": "Phân Hữu Cơ Vi Sinh Sông Gianh / Quế Lâm",
        "brand": "Sông Gianh / Tập đoàn Quế Lâm",
        "npkLabel": "Hữu cơ ≥ 20% + Vi sinh",
        "nPct": 2.5,
        "pPct": 2.0,
        "kPct": 2.0,
        "fertilizerType": "Hữu cơ",
        "suitableStages": ["seedling", "vegetative", "flowering", "fruiting"],
        "usageGuide": "Trộn bón lót vào đất trước trồng 7 ngày hoặc rải quanh gốc bổ sung mỗi 15–20 ngày.",
        "priceRangeVnd": "8.000 – 14.000 đ/kg",
        "packUnit": "kg",
        "highlights": "Làm tơi xốp đất, giữ ẩm và nuôi hệ vi sinh vật có lợi bảo vệ rễ non.",
    },
]

# Bộ ảnh mở Wikimedia Commons (CC-BY / Public Domain) + kiểu minh họa triệu chứng chi tiết (offline fallback)
DISEASE_VISUALS: dict[str, tuple[str, str]] = {
    "bacterial_spot": ("spots_halo", "https://commons.wikimedia.org/wiki/Special:FilePath/Bacterial_spot_of_tomato.jpg?width=480"),
    "late_blight": ("late_blight", "https://commons.wikimedia.org/wiki/Special:FilePath/Phytophthora_infestans_(late_blight)_on_tomato.jpg?width=480"),
    "early_blight": ("concentric_rings", "https://commons.wikimedia.org/wiki/Special:FilePath/Alternaria_solani_-_tomato_leaf.jpg?width=480"),
    "bacterial_wilt": ("wilt", "https://commons.wikimedia.org/wiki/Special:FilePath/Bacterial_wilt_tomato.jpg?width=480"),
    "tipburn": ("tipburn", "https://commons.wikimedia.org/wiki/Special:FilePath/Tipburn_on_lettuce.jpg?width=480"),
    "blossom_end_rot": ("blossom_end_rot", "https://commons.wikimedia.org/wiki/Special:FilePath/Blossom_end_rot.jpg?width=480"),
    "powdery_mildew": ("powdery_mildew", "https://commons.wikimedia.org/wiki/Special:FilePath/Powdery_mildew_on_cucumber.jpg?width=480"),
    "downy_mildew": ("downy_mildew", "https://commons.wikimedia.org/wiki/Special:FilePath/Pseudoperonospora_cubensis.jpg?width=480"),
    "whitefly": ("whitefly", "https://commons.wikimedia.org/wiki/Special:FilePath/Bemisia_tabaci.jpg?width=480"),
    "thrips": ("thrips_curl", "https://commons.wikimedia.org/wiki/Special:FilePath/Frankliniella_occidentalis_5365132.jpg?width=480"),
    "aphids": ("aphids", "https://commons.wikimedia.org/wiki/Special:FilePath/Myzus_persicae.jpg?width=480"),
    "spider_mites": ("spider_mites", "https://commons.wikimedia.org/wiki/Special:FilePath/Tetranychus_urticae_with_silk_threads.jpg?width=480"),
    "root_rot_pythium": ("root_rot", "https://commons.wikimedia.org/wiki/Special:FilePath/Pythium_root_rot.jpg?width=480"),
    "soft_rot": ("soft_rot", "https://commons.wikimedia.org/wiki/Special:FilePath/Bacterial_soft_rot.jpg?width=480"),
    "anthracnose": ("anthracnose", "https://commons.wikimedia.org/wiki/Special:FilePath/Anthracnose_pepper.jpg?width=480"),
    "fusarium_wilt": ("wilt", "https://commons.wikimedia.org/wiki/Special:FilePath/Fusarium_wilt_tomato.jpg?width=480"),
    "diamondback_moth": ("leaf_holes", "https://commons.wikimedia.org/wiki/Special:FilePath/Plutella_xylostella_larva.jpg?width=480"),
    "flea_beetle": ("leaf_holes", "https://commons.wikimedia.org/wiki/Special:FilePath/Phyllotreta_striolata.jpg?width=480"),
    "fruit_fly": ("fruit_borer", "https://commons.wikimedia.org/wiki/Special:FilePath/Bactrocera_cucurbitae.jpg?width=480"),
    "leaf_miner": ("leaf_miner", "https://commons.wikimedia.org/wiki/Special:FilePath/Liriomyza_leaf_mine.jpg?width=480"),
    "fall_armyworm": ("leaf_holes", "https://commons.wikimedia.org/wiki/Special:FilePath/Spodoptera_frugiperda_larva.jpg?width=480"),
    "tomato_yellow_leaf_curl": ("thrips_curl", "https://commons.wikimedia.org/wiki/Special:FilePath/Tomato_yellow_leaf_curl_virus.jpg?width=480"),
    "mosaic_virus": ("virus_mosaic", "https://commons.wikimedia.org/wiki/Special:FilePath/Cucumber_mosaic_virus.jpg?width=480"),
    "gray_mold": ("gray_mold", "https://commons.wikimedia.org/wiki/Special:FilePath/Botrytis_cinerea_strawberry.jpg?width=480"),
    "damping_off": ("root_rot", "https://commons.wikimedia.org/wiki/Special:FilePath/Damping_off.jpg?width=480"),
    "rust_disease": ("rust", "https://commons.wikimedia.org/wiki/Special:FilePath/Bean_rust.jpg?width=480"),
    "white_rust": ("powdery_mildew", "https://commons.wikimedia.org/wiki/Special:FilePath/Albugo_candida.jpg?width=480"),
    "black_rot": ("v_lesion", "https://commons.wikimedia.org/wiki/Special:FilePath/Black_rot_cabbage.jpg?width=480"),
    "root_knot_nematode": ("root_knot", "https://commons.wikimedia.org/wiki/Special:FilePath/Meloidogyne_incognita_galls.jpg?width=480"),
    "iron_chlorosis": ("iron_chlorosis", "https://commons.wikimedia.org/wiki/Special:FilePath/Iron_chlorosis_leaf.jpg?width=480"),
    "nitrogen_deficiency": ("yellow_leaf", "https://commons.wikimedia.org/wiki/Special:FilePath/Nitrogen_deficiency_leaf.jpg?width=480"),
    "potassium_deficiency": ("potassium_edge", "https://commons.wikimedia.org/wiki/Special:FilePath/Potassium_deficiency_tomato.jpg?width=480"),
    "magnesium_deficiency": ("iron_chlorosis", "https://commons.wikimedia.org/wiki/Special:FilePath/Magnesium_deficiency_tomato.jpg?width=480"),
    "salt_burn_high_ec": ("tipburn", "https://commons.wikimedia.org/wiki/Special:FilePath/Leaf_burn_salt_stress.jpg?width=480"),
    "beet_armyworm": ("leaf_holes", "https://commons.wikimedia.org/wiki/Special:FilePath/Spodoptera_exigua.jpg?width=480"),
    "fruit_borer": ("fruit_borer", "https://commons.wikimedia.org/wiki/Special:FilePath/Helicoverpa_armigera_tomato.jpg?width=480"),
    "cercospora_leaf_spot": ("spots_halo", "https://commons.wikimedia.org/wiki/Special:FilePath/Cercospora_leaf_spot.jpg?width=480"),
    "gummy_stem_blight": ("gummy_stem", "https://commons.wikimedia.org/wiki/Special:FilePath/Gummy_stem_blight.jpg?width=480"),
    "common_scab": ("scab", "https://commons.wikimedia.org/wiki/Special:FilePath/Potato_common_scab.jpg?width=480"),
    "brown_spot_passion": ("spots_halo", "https://commons.wikimedia.org/wiki/Special:FilePath/Alternaria_leaf_spot.jpg?width=480"),
}


def enrich_crops_and_diseases() -> None:
    """Bổ sung định lượng NPK chuẩn (g/cây) + phân bón gợi ý cho 100 giai đoạn và ảnh/minh họa cho 40 bệnh."""
    # Định mức nguyên chất N - P2O5 - K2O (gram / cây / giai đoạn) theo nhóm cây trồng
    npk_profiles = {
        "Rau ăn lá": {
            "seedling": ("16-16-8", 0.4, 0.4, 0.2, 15.0, ["dau_trau_16_16_8", "huu_co_song_gianh"]),
            "vegetative": ("30-10-10", 1.5, 0.5, 0.6, 20.0, ["dau_trau_30_10_10", "dau_trau_mk501"]),
            "flowering": ("20-20-15", 1.2, 0.8, 0.9, 15.0, ["dau_trau_20_20_15", "canxi_bo_calcinit"]),
            "fruiting": ("16-16-8", 0.6, 0.4, 0.6, 10.0, ["phu_my_16_16_8", "huu_co_song_gianh"]),
        },
        "Cây ăn quả": {
            "seedling": ("16-16-8", 1.2, 1.2, 0.6, 60.0, ["dau_trau_16_16_8", "huu_co_song_gianh"]),
            "vegetative": ("20-20-15", 3.0, 2.4, 2.2, 80.0, ["dau_trau_20_20_15", "phu_my_20_20_15"]),
            "flowering": ("10-30-20", 2.4, 4.2, 3.4, 60.0, ["dau_trau_mk701", "canxi_bo_calcinit", "yaramila_complex"]),
            "fruiting": ("15-9-20", 3.5, 2.2, 5.4, 80.0, ["yaramila_winner", "dau_trau_mk901", "canxi_bo_calcinit"]),
        },
        "Củ & Gia vị": {
            "seedling": ("16-16-8", 0.8, 1.0, 0.5, 40.0, ["phu_my_16_16_8", "huu_co_song_gianh"]),
            "vegetative": ("20-20-15", 2.0, 1.8, 1.6, 50.0, ["dau_trau_20_20_15", "huu_co_song_gianh"]),
            "flowering": ("12-11-18", 1.8, 2.0, 3.2, 40.0, ["yaramila_complex", "dau_trau_20_20_15"]),
            "fruiting": ("15-9-20", 1.6, 1.4, 3.6, 30.0, ["yaramila_complex", "yaramila_winner"]),
        },
        "Lương thực & Khác": {
            "seedling": ("16-16-8", 1.0, 1.2, 0.6, 50.0, ["dau_trau_16_16_8", "huu_co_song_gianh"]),
            "vegetative": ("20-20-15", 2.8, 2.0, 2.0, 70.0, ["phu_my_20_20_15", "dau_trau_20_20_15"]),
            "flowering": ("12-11-18", 2.4, 2.8, 3.2, 60.0, ["yaramila_complex", "dau_trau_mk701"]),
            "fruiting": ("15-9-20", 3.0, 2.0, 4.8, 60.0, ["yaramila_winner", "dau_trau_mk901"]),
        },
    }

    # Hệ số điều chỉnh kích thước tán cây thực tế
    scale_by_crop = {
        "cabbage": 1.8,
        "strawberry": 0.55,
        "green_onion": 0.35,
        "passion_fruit": 1.6,
        "ginger": 1.3,
        "basil": 0.6,
        "water_spinach": 0.5,
        "amaranth": 0.45,
    }

    for c in CROPS:
        cat_prof = npk_profiles.get(c["category"], npk_profiles["Rau ăn lá"])
        scale = scale_by_crop.get(c["id"], 1.0)
        for st in c["stages"]:
            ratio, n_g, p_g, k_g, org_g, fert_ids = cat_prof[st["stageCode"]]
            st["npkRatio"] = ratio
            st["nGramPerPlant"] = round(n_g * scale, 2)
            st["pGramPerPlant"] = round(p_g * scale, 2)
            st["kGramPerPlant"] = round(k_g * scale, 2)
            st["organicGramPerPlant"] = round(org_g * scale, 1)
            st["recommendedFertilizerIds"] = fert_ids

    manifest_path = Path(__file__).resolve().parent / "disease_images_manifest.json"
    manifest = (
        json.loads(manifest_path.read_text(encoding="utf-8"))
        if manifest_path.exists()
        else {}
    )
    for d in DISEASES:
        vis, url = DISEASE_VISUALS.get(d["id"], ("spots_halo", ""))
        d["visualPattern"] = vis
        m = manifest.get(d["id"], {})
        d["imageUrl"] = m.get("imageUrl") or url
        if m.get("localAsset"):
            d["localAsset"] = m["localAsset"]
        if m.get("imageAttribution"):
            d["imageAttribution"] = m["imageAttribution"]


def build_seed_sql() -> str:
    lines: list[str] = [
        "-- ============================================================================",
        "-- 002_seed_open_agri_data.sql",
        "-- Dữ liệu mở chuẩn nông học: 25 Cây trồng (100 Giai đoạn) + 40 Sâu bệnh + 12 Mẹo",
        "-- Nguồn: FAO EcoCrop, EPPO Global Database, CABI PlantwisePlus, Khuyến nông VN",
        "-- ============================================================================",
        "",
        "BEGIN;",
        "",
        "-- 1. SEED 25 CROPS",
    ]
    for c in CROPS:
        lines.append(
            "INSERT INTO public.crops "
            "(id, slug, name_vi, name_en, scientific_name, category, emoji, "
            "cycle_days_min, cycle_days_max, ph_min, ph_max, ec_min, ec_max, "
            "sensitivity_factor, expert_ph_high_pen, sunlight, watering, short_summary, "
            "accent_hex, tint_hex, source_ref) VALUES ("
            f"{sql_str(c['id'])}, {sql_str(c['slug'])}, {sql_str(c['nameVi'])}, "
            f"{sql_str(c['nameEn'])}, {sql_str(c['scientificName'])}, {sql_str(c['category'])}, "
            f"{sql_str(c['emoji'])}, {c['cycleDaysMin']}, {c['cycleDaysMax']}, "
            f"{c['phMin']}, {c['phMax']}, {c['ecMin']}, {c['ecMax']}, "
            f"{c['sensitivityFactor']}, {c['expertPhHighPenalty']}, "
            f"{sql_str(c['sunlight'])}, {sql_str(c['watering'])}, {sql_str(c['shortSummary'])}, "
            f"{sql_str(c['accentHex'])}, {sql_str(c['tintHex'])}, {sql_str(c['sourceRef'])}"
            ") ON CONFLICT (id) DO NOTHING;"
        )

    lines.append("\n-- 2. SEED 100 CROP STAGES (4 GIAI ĐOẠN / CÂY + CÔNG THỨC NPK)")
    for c in CROPS:
        for st in c["stages"]:
            lines.append(
                "INSERT INTO public.crop_stages "
                "(crop_id, stage_code, title_vi, day_start, day_end, ideal_ph, ideal_ec, "
                "npk_ratio, n_gram_plant, p_gram_plant, k_gram_plant, organic_gram_plant, tips) VALUES ("
                f"{sql_str(c['id'])}, {sql_str(st['stageCode'])}, {sql_str(st['title'])}, "
                f"{st['dayStart']}, {st['dayEnd']}, {st['idealPh']}, {st['idealEc']}, "
                f"{sql_str(st['npkRatio'])}, {st['nGramPerPlant']}, {st['pGramPerPlant']}, "
                f"{st['kGramPerPlant']}, {st['organicGramPerPlant']}, {sql_jsonb(st['tips'])}"
                ") ON CONFLICT (crop_id, stage_code) DO NOTHING;"
            )

    lines.append("\n-- 3. SEED 40 DISEASES & PESTS")
    valid_crop_ids = {c["id"] for c in CROPS}
    for d in DISEASES:
        lines.append(
            "INSERT INTO public.diseases "
            "(id, slug, eppo_code, name_vi, scientific_name, agent_type, severity, "
            "affected_parts, symptom_tags, short_symptom, symptoms, bio_treatments, "
            "chem_treatments, preventions, accent_hex, tint_hex, source_ref) VALUES ("
            f"{sql_str(d['id'])}, {sql_str(d['slug'])}, {sql_str(d['eppoCode'])}, "
            f"{sql_str(d['nameVi'])}, {sql_str(d['scientificName'])}, {sql_str(d['agentType'])}, "
            f"{sql_str(d['severity'])}, {sql_text_array(d['affectedParts'])}, "
            f"{sql_text_array(d['symptomTags'])}, {sql_str(d['shortSymptom'])}, "
            f"{sql_jsonb(d['symptoms'])}, {sql_jsonb(d['bioTreatments'])}, "
            f"{sql_jsonb(d['chemTreatments'])}, {sql_jsonb(d['preventions'])}, "
            f"{sql_str(d['accentHex'])}, {sql_str(d['tintHex'])}, {sql_str(d['sourceRef'])}"
            ") ON CONFLICT (id) DO NOTHING;"
        )

    lines.append("\n-- 4. SEED CROP-DISEASE RELATIONS")
    for d in DISEASES:
        for cid in d["affectedCrops"]:
            if cid in valid_crop_ids:
                lines.append(
                    "INSERT INTO public.crop_diseases (crop_id, disease_id, risk_level) VALUES ("
                    f"{sql_str(cid)}, {sql_str(d['id'])}, {sql_str(d['severity'])}"
                    ") ON CONFLICT (crop_id, disease_id) DO NOTHING;"
                )

    lines.append("\n-- 5. SEED 12 CULTIVATION TIPS")
    for t in TIPS:
        lines.append(
            "INSERT INTO public.cultivation_tips "
            "(id, crop_id, topic, title, subtitle, details, icon_key, color_hex, tint_hex) VALUES ("
            f"{sql_str(t['id'])}, {sql_str(t['cropId'])}, {sql_str(t['topic'])}, "
            f"{sql_str(t['title'])}, {sql_str(t['subtitle'])}, {sql_jsonb(t['details'])}, "
            f"{sql_str(t['iconKey'])}, {sql_str(t['colorHex'])}, {sql_str(t['tintHex'])}"
            ") ON CONFLICT (id) DO NOTHING;"
        )

    lines.append("\n-- 6. SEED 12 VIETNAM MARKET FERTILIZERS")
    for f in FERTILIZERS:
        lines.append(
            "INSERT INTO public.market_fertilizers "
            "(id, name, brand, npk_label, n_pct, p_pct, k_pct, fertilizer_type, "
            "suitable_stages, usage_guide, price_range_vnd, pack_unit, highlights) VALUES ("
            f"{sql_str(f['id'])}, {sql_str(f['name'])}, {sql_str(f['brand'])}, "
            f"{sql_str(f['npkLabel'])}, {f['nPct']}, {f['pPct']}, {f['kPct']}, "
            f"{sql_str(f['fertilizerType'])}, {sql_text_array(f['suitableStages'])}, "
            f"{sql_str(f['usageGuide'])}, {sql_str(f['priceRangeVnd'])}, "
            f"{sql_str(f['packUnit'])}, {sql_str(f['highlights'])}"
            ") ON CONFLICT (id) DO NOTHING;"
        )

    lines.append("\nCOMMIT;\n")
    return "\n".join(lines)


from crop_agronomy_profiles import attach_rich_agronomy_profiles

def main() -> None:
    ASSETS_DIR.mkdir(parents=True, exist_ok=True)
    MIGRATIONS_DIR.mkdir(parents=True, exist_ok=True)

    enrich_crops_and_diseases()

    valid_crop_ids = {c["id"] for c in CROPS}
    for d in DISEASES:
        d["affectedCrops"] = [cid for cid in d["affectedCrops"] if cid in valid_crop_ids]

    attach_rich_agronomy_profiles(CROPS, DISEASES)

    assert len(CROPS) == 25, f"Expected 25 crops, got {len(CROPS)}"
    assert len(DISEASES) == 40, f"Expected 40 diseases, got {len(DISEASES)}"
    assert len(TIPS) == 12, f"Expected 12 tips, got {len(TIPS)}"
    assert len(FERTILIZERS) == 12, f"Expected 12 fertilizers, got {len(FERTILIZERS)}"

    (ASSETS_DIR / "crops_library.json").write_text(
        json.dumps({"version": "1.1.0", "source": "FAO EcoCrop & Khuyến nông VN", "items": CROPS}, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    (ASSETS_DIR / "diseases_library.json").write_text(
        json.dumps({"version": "1.1.0", "source": "EPPO Global DB, CABI & Wikimedia Commons", "items": DISEASES}, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    (ASSETS_DIR / "tips_library.json").write_text(
        json.dumps({"version": "1.1.0", "source": "Open Agronomy Standards", "items": TIPS}, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    (ASSETS_DIR / "fertilizers_library.json").write_text(
        json.dumps({"version": "1.1.0", "source": "Thị trường Phân bón Việt Nam (Bình Điền, Phú Mỹ, Yara, Sông Gianh)", "items": FERTILIZERS}, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    (MIGRATIONS_DIR / "002_seed_open_agri_data.sql").write_text(
        build_seed_sql(),
        encoding="utf-8",
    )

    total_stages = sum(len(c["stages"]) for c in CROPS)
    total_links = sum(len(d["affectedCrops"]) for d in DISEASES)
    print(
        f"Generated successfully: {len(CROPS)} crops, {total_stages} stages (with NPK), "
        f"{len(DISEASES)} diseases (with visuals/images), {total_links} crop-disease links, "
        f"{len(TIPS)} tips, {len(FERTILIZERS)} VN market fertilizers."
    )


if __name__ == "__main__":
    main()
