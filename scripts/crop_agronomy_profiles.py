"""
Bộ dữ liệu nông học chi tiết cho 25 loại cây trồng (FAO EcoCrop & Khuyến nông VN):
- Điều kiện canh tác (nhiệt độ, hướng phơi sáng, lượng mưa mm, độ ẩm %, tưới nước Thấp/Trung bình/Cao)
- Cách trồng (hàng cách hàng m, cây sang cây cm, độ sâu gieo, xử lý hạt)
- Cây trồng đồng hành (tốt / xấu)
- Luân canh cây trồng (tốt / xấu)
- Mẹo canh tác 9 chủ đề chuẩn Plantix
- Lộ trình theo tuần từ Trước khi gieo (Tuần 0) đến Thu hoạch (kèm bón phân & bệnh thường gặp)
"""

from __future__ import annotations
from typing import Any

# Thông số riêng biệt cho từng cây trong 25 loại cây
CROP_SPECS: dict[str, dict[str, Any]] = {
    "tomato": {
        "temp": "18 – 28°C", "sun": "Nắng toàn phần (6–8 giờ/ngày, hướng Đông-Nam)",
        "rain": "600 – 1.000 mm/vụ", "hum": "60 – 75%", "water": "Trung bình",
        "rowM": "0.8 – 1.2 m", "plantCm": "45 – 60 cm", "depthCm": "0.5 – 1.0 cm",
        "soak": "Ngâm hạt nước ấm 50°C (2 sôi 3 lạnh) trong 4–6 giờ, rửa sạch nhớt rồi ủ khăn ẩm 24–36 giờ đến khi nứt nanh.",
        "goodComp": ["Húng quế", "Hành lá", "Cà rốt", "Cúc vạn thọ"],
        "badComp": ["Khoai tây", "Ngô ngọt", "Bắp cải", "Cà tím"],
        "goodRot": ["Đậu cô ve", "Xà lách", "Hành lá", "Cải ngọt"],
        "badRot": ["Khoai tây", "Ớt cay", "Ớt chuông", "Cà tím"],
        "needsTraining": True,
        "trainingTip": "Cắm cọc chữ A hoặc treo dây nilon cao 1.6–1.8 m khi cây cao 30 cm. Tỉa bỏ chồi nách sát gốc dưới chùm hoa đầu tiên, chỉ để 1–2 thân chính thông thoáng giúp quả to đều và hạn chế nấm sương mai.",
    },
    "lettuce": {
        "temp": "15 – 24°C", "sun": "Nắng nhẹ đến bán râm (4–6 giờ/ngày, hướng Đông)",
        "rain": "400 – 700 mm/vụ", "hum": "65 – 80%", "water": "Cao",
        "rowM": "0.25 – 0.35 m", "plantCm": "20 – 25 cm", "depthCm": "0.3 – 0.5 cm",
        "soak": "Không cần ngâm lâu; có thể làm mát hạt trong ngăn mát tủ lạnh 24 giờ trước gieo mùa hè để phá ngủ nghỉ.",
        "goodComp": ["Cà rốt", "Củ cải trắng", "Hành lá", "Dâu tây"],
        "badComp": ["Cần tây", "Mùi tàu rậm tán"],
        "goodRot": ["Cà chua", "Đậu cô ve", "Dưa leo", "Ớt chuông"],
        "badRot": ["Xà lách vụ trước", "Cải bó xôi liên tiếp"],
        "needsTraining": False,
        "trainingTip": "Xà lách là rau ăn lá thân thảo thấp nên không cần uốn hay làm giàn. Chỉ cần tỉa bỏ các lá chân già úa sát mặt đất để gốc thoáng gió, tránh bệnh thối nhũn và cháy rìa lá (Tipburn).",
    },
    "mustard": {
        "temp": "18 – 28°C", "sun": "Nắng toàn phần đến bán râm nhẹ (5–6 giờ/ngày)",
        "rain": "500 – 900 mm/vụ", "hum": "65 – 80%", "water": "Cao",
        "rowM": "0.2 – 0.3 m", "plantCm": "15 – 20 cm", "depthCm": "0.5 cm",
        "soak": "Ngâm nước ấm 40–45°C trong 2–3 giờ rồi vớt ráo trộn cát mịn gieo đều cho hạt không vón cục.",
        "goodComp": ["Hành lá", "Xà lách", "Cà rốt", "Đậu cô ve"],
        "badComp": ["Dâu tây", "Cà chua (cạnh tranh dinh dưỡng)"],
        "goodRot": ["Hành lá", "Đậu cô ve", "Cà chua", "Dưa leo"],
        "badRot": ["Bắp cải", "Cải thìa", "Củ cải trắng"],
        "needsTraining": False,
        "trainingTip": "Cải ngọt không cần uốn cây. Khi cây được 2–3 lá thật cần tỉa dặm đúng khoảng cách 15–20 cm để bẹ cải mập, tán lá mở đều không bị vống cao.",
    },
    "cucumber": {
        "temp": "22 – 32°C", "sun": "Nắng toàn phần (6–8 giờ/ngày, hướng Nam/Đông-Nam)",
        "rain": "700 – 1.200 mm/vụ", "hum": "70 – 85%", "water": "Cao",
        "rowM": "1.0 – 1.4 m", "plantCm": "35 – 50 cm", "depthCm": "1.5 – 2.0 cm",
        "soak": "Ngâm hạt nước ấm 50°C trong 3–4 giờ, ủ khăn ẩm 18–24 giờ thấy rễ mầm trắng nhú ra 2 mm thì đem gieo.",
        "goodComp": ["Đậu cô ve", "Ngô ngọt", "Hành lá", "Xà lách"],
        "badComp": ["Khoai tây", "Húng quế (trồng quá sát)"],
        "goodRot": ["Cải ngọt", "Hành lá", "Cà rốt", "Đậu cô ve"],
        "badRot": ["Dưa lưới", "Khổ qua", "Bí đao / bầu bí"],
        "needsTraining": True,
        "trainingTip": "Làm giàn chữ A hoặc lưới cước cao 1.8–2.0 m khi cây ra tua cuốn (ngày 15–18). Cuốn dây nhẹ theo chiều kim đồng hồ vào buổi chiều khi thân dẻo để tránh gãy; bấm bỏ chồi nách từ đốt lá 1–5.",
    },
    "strawberry": {
        "temp": "15 – 24°C", "sun": "Nắng sáng toàn phần (6 giờ/ngày, mát buổi chiều)",
        "rain": "600 – 1.000 mm/vụ", "hum": "60 – 75%", "water": "Trung bình",
        "rowM": "0.5 – 0.7 m", "plantCm": "25 – 35 cm", "depthCm": "Trồng cây cấy mô (lấp ngang cổ rễ)",
        "soak": "Nên trồng từ cây giống cấy mô sạch bệnh. Nếu gieo hạt cần xử lý lạnh 7 ngày trong ngăn mát rồi gieo trên bề mặt giá thể ẩm, không lấp đất dày.",
        "goodComp": ["Xà lách", "Cải bó xôi", "Hành lá", "Đậu cô ve"],
        "badComp": ["Bắp cải", "Cải ngọt", "Cà chua", "Khoai tây"],
        "goodRot": ["Hành lá", "Đậu cô ve", "Xà lách", "Ngô ngọt"],
        "badRot": ["Cà chua", "Khoai tây", "Cà tím", "Ớt chuông"],
        "needsTraining": False,
        "trainingTip": "Dâu tây không cần uốn giàn nhưng cần cắt bỏ ngó (thân bò) thường xuyên để cây dồn dinh dưỡng nuôi quả, đồng thời tỉa lá già sát gốc và lót màng phủ tránh quả chạm đất gây mốc xám.",
    },
    "bell_pepper": {
        "temp": "20 – 30°C", "sun": "Nắng toàn phần (6–8 giờ/ngày)",
        "rain": "600 – 1.100 mm/vụ", "hum": "60 – 75%", "water": "Trung bình",
        "rowM": "0.8 – 1.0 m", "plantCm": "40 – 50 cm", "depthCm": "0.5 – 1.0 cm",
        "soak": "Ngâm hạt nước ấm 50°C trong 6–8 giờ, ủ ẩm 3–4 ngày ở 26–28°C (hạt họ ớt nảy mầm chậm hơn cà chua).",
        "goodComp": ["Húng quế", "Hành lá", "Cà rốt", "Cải bó xôi"],
        "badComp": ["Đậu cô ve leo", "Bắp cải", "Khoai tây"],
        "goodRot": ["Đậu cô ve", "Cải ngọt", "Xà lách", "Hành lá"],
        "badRot": ["Cà chua", "Ớt cay", "Cà tím", "Khoai tây"],
        "needsTraining": True,
        "trainingTip": "Cắm cọc đỡ hoặc căng dây ngang 2 tầng vì cành ớt chuông giòn dễ gãy khi mang quả nặng. Nên vặt bỏ bông hoa đầu tiên ngay chạc ba để cây phát triển khung tán khỏe trước khi đậu quả rộ.",
    },
    "chili": {
        "temp": "22 – 32°C", "sun": "Nắng toàn phần (7–8 giờ/ngày)",
        "rain": "600 – 1.200 mm/vụ", "hum": "60 – 75%", "water": "Trung bình",
        "rowM": "0.8 – 1.0 m", "plantCm": "40 – 50 cm", "depthCm": "0.5 – 1.0 cm",
        "soak": "Ngâm hạt nước ấm 50°C trong 6–8 giờ, có thể xử lý thêm nấm đối kháng Trichoderma trước khi ủ khăn ẩm 3 ngày.",
        "goodComp": ["Húng quế", "Hành lá", "Cà rốt", "Rau dền"],
        "badComp": ["Bắp cải", "Khoai tây", "Cà tím"],
        "goodRot": ["Ngô ngọt", "Hành lá", "Đậu cô ve", "Rau muống"],
        "badRot": ["Ớt chuông", "Cà chua", "Cà tím", "Khoai tây"],
        "needsTraining": True,
        "trainingTip": "Tỉa sạch toàn bộ cành nhánh mọc dưới chạc chữ Y đầu tiên giúp gốc thoáng, chống thán thư. Cắm cọc buộc dây cố định tán cây chống đổ ngã khi gặp gió mưa.",
    },
    "melon": {
        "temp": "24 – 34°C", "sun": "Nắng mạnh toàn phần (8 giờ/ngày)",
        "rain": "400 – 700 mm/vụ (ưa khô ráo)", "hum": "55 – 70%", "water": "Trung bình",
        "rowM": "1.2 – 1.5 m", "plantCm": "40 – 50 cm", "depthCm": "1.5 – 2.0 cm",
        "soak": "Ngâm hạt nước ấm 50°C trong 3–4 giờ, ủ khăn ẩm 24 giờ ở 28–30°C cho nứt nanh rồi gieo vào khay bầu sạch.",
        "goodComp": ["Ngô ngọt", "Hành lá", "Cúc vạn thọ"],
        "badComp": ["Khoai tây", "Dưa leo (dễ lây chéo bệnh phấn trắng)"],
        "goodRot": ["Đậu cô ve", "Xà lách", "Cải ngọt", "Hành lá"],
        "badRot": ["Dưa leo", "Khổ qua", "Bí đỏ / dưa hấu"],
        "needsTraining": True,
        "trainingTip": "Buộc dây leo đứng cao 2 m, chỉ nuôi 1 thân chính. Tỉa bỏ hết nhánh phụ từ đốt 1–8; để đậu quả ở nhánh phụ đốt 9–13, chọn duy nhất 1 quả tròn đẹp nhất/cây, treo dây đỡ quả và bấm ngọn khi cây đạt 22–25 lá.",
    },
    "eggplant": {
        "temp": "22 – 32°C", "sun": "Nắng toàn phần (6–8 giờ/ngày)",
        "rain": "700 – 1.200 mm/vụ", "hum": "65 – 80%", "water": "Trung bình",
        "rowM": "0.9 – 1.2 m", "plantCm": "50 – 60 cm", "depthCm": "0.5 – 1.0 cm",
        "soak": "Ngâm hạt nước ấm 50°C trong 8–10 giờ, ủ khăn ẩm 3–4 ngày ở nơi ấm 28°C.",
        "goodComp": ["Đậu cô ve", "Húng quế", "Cải bó xôi", "Hành lá"],
        "badComp": ["Khoai tây", "Cà chua", "Ớt cay"],
        "goodRot": ["Ngô ngọt", "Đậu cô ve", "Cải ngọt", "Hành lá"],
        "badRot": ["Cà chua", "Khoai tây", "Ớt cay", "Ớt chuông"],
        "needsTraining": True,
        "trainingTip": "Cắm cọc đỡ khi cây cao 40 cm. Tỉa bỏ các nhánh vô hiệu dưới chạc phân cành đầu tiên và tỉa bớt lá già rậm bên trong tán để tránh sâu đục quả và nhện đỏ.",
    },
    "bitter_melon": {
        "temp": "24 – 34°C", "sun": "Nắng toàn phần (7–8 giờ/ngày)",
        "rain": "800 – 1.400 mm/vụ", "hum": "65 – 80%", "water": "Cao",
        "rowM": "1.2 – 1.5 m", "plantCm": "50 – 60 cm", "depthCm": "2.0 cm",
        "soak": "Vỏ hạt khổ qua rất cứng: bấm nhẹ đầu nhọn hạt, ngâm nước ấm 50°C trong 6–8 giờ rồi ủ khăn ẩm 36–48 giờ.",
        "goodComp": ["Đậu cô ve", "Ngô ngọt", "Hành lá"],
        "badComp": ["Khoai tây", "Dưa lưới"],
        "goodRot": ["Cải ngọt", "Hành lá", "Đậu cô ve", "Rau muống"],
        "badRot": ["Dưa leo", "Dưa lưới", "Bầu bí"],
        "needsTraining": True,
        "trainingTip": "Làm giàn chữ A hoặc giàn mái bằng cao 2 m. Khi dây leo đến đỉnh giàn cần rải đều nhánh sang 2 bên để nắng chiếu xuyên tán, cắt bỏ nhánh gốc dưới 50 cm.",
    },
    "okra": {
        "temp": "25 – 35°C", "sun": "Nắng mạnh toàn phần (7–8 giờ/ngày)",
        "rain": "600 – 1.000 mm/vụ", "hum": "60 – 75%", "water": "Trung bình",
        "rowM": "0.8 – 1.0 m", "plantCm": "35 – 45 cm", "depthCm": "2.0 cm",
        "soak": "Ngâm hạt nước ấm 45°C trong 8–12 giờ để làm mềm vỏ hạt, giúp tỷ lệ nảy mầm đạt trên 90%.",
        "goodComp": ["Húng quế", "Dưa leo", "Cà tím", "Ớt cay"],
        "badComp": ["Không kỵ mạnh, tránh trồng dưới bóng cây cao"],
        "goodRot": ["Đậu cô ve", "Cải ngọt", "Hành lá", "Cà rốt"],
        "badRot": ["Đậu bắp vụ trước", "Cây họ Bông / Cẩm quỳ"],
        "needsTraining": False,
        "trainingTip": "Đậu bắp thân gỗ đứng thẳng không cần giàn. Sau khi thu quả ở đốt nào thì cắt tỉa dần lá già phía dưới đốt đó giúp thân thông thoáng và kích thích ra nụ hoa liên tục lên ngọn.",
    },
    "water_spinach": {
        "temp": "24 – 35°C", "sun": "Nắng toàn phần (6–8 giờ/ngày)",
        "rain": "1.000 – 2.000 mm/vụ", "hum": "75 – 90%", "water": "Cao",
        "rowM": "0.15 – 0.2 m", "plantCm": "8 – 10 cm", "depthCm": "1.0 – 1.5 cm",
        "soak": "Ngâm hạt nước ấm 45°C trong 6–8 giờ, ủ ẩm 12–24 giờ cho nứt nanh trước khi gieo rạch hàng.",
        "goodComp": ["Hành lá", "Rau dền", "Cải ngọt"],
        "badComp": ["Cây ưa khô hạn (Gừng, Ớt)"],
        "goodRot": ["Cải ngọt", "Hành lá", "Đậu cô ve", "Cà chua"],
        "badRot": ["Rau muống liên tiếp nhiều vụ (dễ rỉ trắng)"],
        "needsTraining": False,
        "trainingTip": "Rau muống không cần uốn cây. Sau mỗi lứa cắt cách gốc 3–4 cm, cần xới nhẹ mặt luống và bón thúc đạm để cây đẻ nhánh mập cho lứa thu kế tiếp.",
    },
    "bok_choy": {
        "temp": "16 – 26°C", "sun": "Nắng sáng đến bán râm nhẹ (5–6 giờ/ngày)",
        "rain": "500 – 900 mm/vụ", "hum": "65 – 80%", "water": "Cao",
        "rowM": "0.25 – 0.3 m", "plantCm": "18 – 22 cm", "depthCm": "0.5 cm",
        "soak": "Ngâm nước ấm 40°C trong 2 giờ rồi vớt ráo gieo trực tiếp hoặc gieo khay ươm 14 ngày rồi cấy.",
        "goodComp": ["Hành lá", "Xà lách", "Cà rốt", "Đậu cô ve"],
        "badComp": ["Dâu tây", "Cà chua"],
        "goodRot": ["Hành lá", "Cà chua", "Dưa leo", "Đậu cô ve"],
        "badRot": ["Cải ngọt", "Bắp cải", "Củ cải trắng"],
        "needsTraining": False,
        "trainingTip": "Cải thìa không cần uốn cây. Chú ý giữ mật độ thoáng 18–22 cm để bẹ lá phình to trắng mập, tránh xếp quá dày gây thối nhũn gốc.",
    },
    "cabbage": {
        "temp": "15 – 24°C", "sun": "Nắng toàn phần (6 giờ/ngày)",
        "rain": "600 – 1.000 mm/vụ", "hum": "65 – 80%", "water": "Cao",
        "rowM": "0.6 – 0.7 m", "plantCm": "40 – 50 cm", "depthCm": "0.5 – 1.0 cm",
        "soak": "Ngâm hạt nước nóng 50°C đúng 20 phút để diệt vi khuẩn thối đen gân lá (Xanthomonas), sau đó ngâm nước mát 2 giờ rồi gieo khay ươm.",
        "goodComp": ["Hành lá", "Cà rốt", "Cải bó xôi", "Húng quế"],
        "badComp": ["Dâu tây", "Cà chua", "Ớt cay"],
        "goodRot": ["Đậu cô ve", "Cà chua", "Hành lá", "Ngô ngọt"],
        "badRot": ["Cải ngọt", "Cải thìa", "Củ cải trắng", "Súp lơ"],
        "needsTraining": False,
        "trainingTip": "Bắp cải không cần uốn cây. Giai đoạn trải lá bàng đến cuốn bắp cần vun gốc cao chống đổ và tuyệt đối không làm gãy lá ngoài vì đây là bộ máy quang hợp nuôi lõi bắp.",
    },
    "spinach": {
        "temp": "14 – 22°C", "sun": "Nắng nhẹ / mát mẻ (4–6 giờ/ngày)",
        "rain": "400 – 700 mm/vụ", "hum": "65 – 75%", "water": "Trung bình",
        "rowM": "0.25 – 0.3 m", "plantCm": "15 – 20 cm", "depthCm": "1.0 cm",
        "soak": "Ngâm hạt nước mát 8–12 giờ (nếu mùa ấm có thể ủ mát 15–18°C trong 2 ngày) để kích thích nảy mầm đều.",
        "goodComp": ["Dâu tây", "Củ cải trắng", "Đậu cô ve", "Bắp cải"],
        "badComp": ["Khoai tây"],
        "goodRot": ["Cà chua", "Đậu cô ve", "Dưa leo", "Hành lá"],
        "badRot": ["Cải bó xôi vụ trước", "Củ dền"],
        "needsTraining": False,
        "trainingTip": "Cải bó xôi không cần uốn cây. Có thể thu tỉa dần lá ngoài lớn trước để cây tiếp tục ra lá non ở tâm trong 2–3 đợt.",
    },
    "amaranth": {
        "temp": "24 – 35°C", "sun": "Nắng toàn phần (6–8 giờ/ngày)",
        "rain": "500 – 900 mm/vụ", "hum": "60 – 75%", "water": "Trung bình",
        "rowM": "0.2 – 0.25 m", "plantCm": "10 – 15 cm", "depthCm": "0.3 – 0.5 cm",
        "soak": "Hạt rau dền rất nhỏ, không cần ngâm lâu; trộn hạt với cát mịn tỷ lệ 1:5 rồi rắc đều mặt luống ẩm.",
        "goodComp": ["Ngô ngọt", "Hành lá", "Ớt cay", "Cà tím"],
        "badComp": ["Không kỵ đáng kể"],
        "goodRot": ["Cải ngọt", "Đậu cô ve", "Cà chua", "Dưa leo"],
        "badRot": ["Rau dền vụ trước", "Cải bó xôi"],
        "needsTraining": False,
        "trainingTip": "Rau dền không cần uốn cây. Nếu muốn thu nhiều lứa, khi cây cao 20–25 cm cắt ngang thân cách gốc 7–10 cm để cây bật nhiều chồi nhánh mới.",
    },
    "basil": {
        "temp": "22 – 32°C", "sun": "Nắng toàn phần (6 giờ/ngày)",
        "rain": "600 – 1.000 mm/vụ", "hum": "60 – 75%", "water": "Trung bình",
        "rowM": "0.3 – 0.4 m", "plantCm": "25 – 30 cm", "depthCm": "0.3 – 0.5 cm",
        "soak": "Hạt húng quế có lớp nhầy khi gặp nước: chỉ cần gieo thẳng trên mặt giá thể ẩm và phun sương giữ ẩm, không cần ngâm trước.",
        "goodComp": ["Cà chua", "Ớt chuông", "Ớt cay", "Bắp cải"],
        "badComp": ["Dưa leo (nếu trồng quá sát)"],
        "goodRot": ["Cải ngọt", "Xà lách", "Cà rốt", "Đậu cô ve"],
        "badRot": ["Húng quế / bạc hà liên tiếp"],
        "needsTraining": True,
        "trainingTip": "Kỹ thuật bấm ngọn là quan trọng nhất: khi cây có 4–5 cặp lá thật, bấm ngọn trên cặp lá thứ 3 để cây phân nhánh xum xuê. Ngắt bỏ ngay mọi chùm hoa mới nhú để cây không bị già hóa.",
    },
    "green_onion": {
        "temp": "18 – 28°C", "sun": "Nắng toàn phần (6 giờ/ngày)",
        "rain": "500 – 900 mm/vụ", "hum": "60 – 75%", "water": "Trung bình",
        "rowM": "0.2 – 0.25 m", "plantCm": "10 – 15 cm", "depthCm": "1.0 cm (gieo hạt) / 3 cm (trồng củ)",
        "soak": "Nếu gieo hạt ngâm nước ấm 45°C trong 4 giờ; nếu trồng bằng tép/củ giống thì cắt bớt 1/3 lá ngọn và nhúng gốc vào dung dịch Trichoderma trước khi cắm.",
        "goodComp": ["Cà rốt", "Cà chua", "Xà lách", "Bắp cải", "Dâu tây"],
        "badComp": ["Đậu cô ve (ức chế nhẹ vi khuẩn nốt sần)"],
        "goodRot": ["Cải ngọt", "Cà chua", "Dưa leo", "Xà lách"],
        "badRot": ["Hành tím", "Tỏi", "Hẹ"],
        "needsTraining": False,
        "trainingTip": "Hành lá không cần uốn cây. Vun nhẹ đất hoặc rơm rạ quanh gốc khi cây đẻ nhánh giúp phần gốc hành trắng dài, giòn ngọt và hạn chế sâu xanh da láng.",
    },
    "potato": {
        "temp": "15 – 22°C", "sun": "Nắng toàn phần (6–7 giờ/ngày, khí hậu mát)",
        "rain": "500 – 800 mm/vụ", "hum": "65 – 75%", "water": "Trung bình",
        "rowM": "0.7 – 0.9 m", "plantCm": "25 – 35 cm", "depthCm": "8 – 10 cm (đặt củ mầm)",
        "soak": "Dùng củ giống đã nảy mầm khỏe (dài 1–2 cm), không ngâm nước dễ gây thối củ. Nếu cắt củ lớn cần chấm mặt cắt vào tro bếp sạch để khô 24 giờ trước khi trồng.",
        "goodComp": ["Đậu cô ve", "Ngô ngọt", "Bắp cải", "Cúc vạn thọ"],
        "badComp": ["Cà chua", "Dưa leo", "Dưa lưới", "Ớt cay"],
        "goodRot": ["Ngô ngọt", "Đậu cô ve", "Cải ngọt", "Hành lá"],
        "badRot": ["Cà chua", "Cà tím", "Ớt chuông", "Khoai tây vụ trước"],
        "needsTraining": False,
        "trainingTip": "Khoai tây không cần uốn giàn nhưng bắt buộc phải vun luống cao 2 đợt (lúc cây cao 15 cm và trước khi ra hoa) để che kín toàn bộ củ non, tránh ánh nắng làm củ xanh có độc tố Solanine.",
    },
    "carrot": {
        "temp": "16 – 24°C", "sun": "Nắng toàn phần (6 giờ/ngày)",
        "rain": "500 – 800 mm/vụ", "hum": "60 – 75%", "water": "Trung bình",
        "rowM": "0.25 – 0.3 m", "plantCm": "6 – 10 cm", "depthCm": "0.5 – 1.0 cm",
        "soak": "Chà nhẹ hạt cho hết lông gai, ngâm nước ấm 45°C trong 6–8 giờ, ủ ẩm 24–36 giờ trước gieo để nảy mầm nhanh và đều.",
        "goodComp": ["Hành lá", "Xà lách", "Cà chua", "Củ cải trắng"],
        "badComp": ["Thì là (dễ thụ phấn chéo/cạnh tranh)"],
        "goodRot": ["Đậu cô ve", "Cải ngọt", "Hành lá", "Cà chua"],
        "badRot": ["Cà rốt vụ trước", "Cần tây", "Ngò rí"],
        "needsTraining": False,
        "trainingTip": "Cà rốt không cần uốn cây. Khi cây cao 5–7 cm cần tỉa dặm giữ khoảng cách chuẩn 6–10 cm và vun nhẹ đất che vai củ không để đầu củ lộ nắng bị xanh sượng.",
    },
    "radish": {
        "temp": "16 – 26°C", "sun": "Nắng toàn phần (6 giờ/ngày)",
        "rain": "400 – 700 mm/vụ", "hum": "60 – 75%", "water": "Trung bình",
        "rowM": "0.25 – 0.35 m", "plantCm": "10 – 15 cm", "depthCm": "1.0 – 1.5 cm",
        "soak": "Ngâm hạt nước ấm 40–45°C trong 3–4 giờ rồi gieo thẳng xuống luống (không cấy chuyển bầu vì dễ làm củ phân nhánh).",
        "goodComp": ["Xà lách", "Cà rốt", "Dưa leo", "Cải bó xôi"],
        "badComp": ["Kinh giới cay"],
        "goodRot": ["Đậu cô ve", "Cà chua", "Hành lá", "Dưa leo"],
        "badRot": ["Cải ngọt", "Bắp cải", "Cải thìa"],
        "needsTraining": False,
        "trainingTip": "Củ cải trắng không cần uốn cây. Tỉa bỏ cây yếu lúc 2 lá thật, giữ đúng 1 cây/hốc cách nhau 10–15 cm để củ phát triển thẳng, đặc ruột.",
    },
    "ginger": {
        "temp": "22 – 32°C", "sun": "Bán râm (Che lưới giảm nắng 30%, tránh nắng gắt chiều)",
        "rain": "1.200 – 2.000 mm/vụ", "hum": "75 – 85%", "water": "Trung bình",
        "rowM": "0.5 – 0.7 m", "plantCm": "25 – 35 cm", "depthCm": "5 – 7 cm (đặt hom củ)",
        "soak": "Chọn củ già 9–10 tháng tuổi, bẻ hom 40–50 g có 2–3 mắt mầm, chấm tro hoặc ngâm dung dịch Trichoderma/gốc Đồng sinh học 15 phút rồi phơi ráo trong bóng râm 2 ngày trước khi trồng.",
        "goodComp": ["Ớt cay", "Rau dền", "Ngô ngọt (tạo bóng mát nhẹ)"],
        "badComp": ["Cà chua", "Khoai tây (chung bệnh héo xanh vi khuẩn)"],
        "goodRot": ["Đậu cô ve", "Ngô ngọt", "Hành lá", "Cải ngọt"],
        "badRot": ["Gừng vụ trước", "Nghệ", "Cà chua", "Khoai tây"],
        "needsTraining": False,
        "trainingTip": "Gừng không cần uốn giàn nhưng cần vun gốc bồi đất 2–3 lần (tháng 2, tháng 4, tháng 6) kết hợp phủ rơm dày để các nhánh củ mới đẻ ra có không gian phình to và không bị lộ nắng.",
    },
    "green_bean": {
        "temp": "20 – 28°C", "sun": "Nắng toàn phần (6–7 giờ/ngày)",
        "rain": "600 – 1.000 mm/vụ", "hum": "60 – 75%", "water": "Trung bình",
        "rowM": "0.7 – 0.9 m", "plantCm": "25 – 35 cm", "depthCm": "2.0 – 3.0 cm",
        "soak": "Không nên ngâm hạt đậu quá lâu dễ bị nứt vỏ thối hạt; chỉ cần gieo thẳng vào đất đủ ẩm (hoặc ngâm nước ấm tối đa 1–2 giờ).",
        "goodComp": ["Ngô ngọt", "Dưa leo", "Khoai tây", "Cà tím", "Cải ngọt"],
        "badComp": ["Hành lá", "Tỏi", "Ớt chuông"],
        "goodRot": ["Cà chua", "Bắp cải", "Ngô ngọt", "Dưa lưới"],
        "badRot": ["Đậu cô ve vụ trước", "Đậu đũa / đậu bắp"],
        "needsTraining": True,
        "trainingTip": "Với giống đậu leo, cắm cọc chữ A cao 1.8–2.0 m khi cây cao 15–20 cm và bắt đầu có tua cuốn. Dẫn dây leo đều lên cọc theo chiều ngược kim đồng hồ, không để dây bò dưới đất.",
    },
    "sweet_corn": {
        "temp": "22 – 32°C", "sun": "Nắng mạnh toàn phần (7–8 giờ/ngày)",
        "rain": "600 – 1.200 mm/vụ", "hum": "60 – 75%", "water": "Cao",
        "rowM": "0.65 – 0.75 m", "plantCm": "25 – 30 cm", "depthCm": "3.0 – 4.0 cm",
        "soak": "Ngâm hạt nước ấm 40°C trong 4–6 giờ rồi ủ khăn ẩm 12 giờ cho nứt nanh trước khi gieo thành ô vuông nhiều hàng (tối thiểu 4 hàng) để thụ phấn nhờ gió tốt.",
        "goodComp": ["Đậu cô ve", "Dưa leo", "Khoai tây", "Dưa lưới"],
        "badComp": ["Cà chua (chung sâu đục quả Helicoverpa)"],
        "goodRot": ["Đậu cô ve", "Bắp cải", "Khoai tây", "Hành lá"],
        "badRot": ["Ngô ngọt vụ trước", "Lúa / cây họ Hòa thảo"],
        "needsTraining": False,
        "trainingTip": "Ngô ngọt không cần làm giàn, nhưng cần vun gốc cao 15–20 cm lúc cây 7–9 lá để rễ chân kiềng bám chắc chống đổ ngã. Mỗi cây chỉ nên giữ 1–2 bắp trên cùng để hạt mẩy kín đầu.",
    },
    "passion_fruit": {
        "temp": "18 – 28°C", "sun": "Nắng toàn phần (6–8 giờ/ngày, mát về đêm)",
        "rain": "1.200 – 2.000 mm/vụ", "hum": "65 – 80%", "water": "Trung bình",
        "rowM": "2.5 – 3.0 m", "plantCm": "200 – 250 cm", "depthCm": "Trồng cây ghép sạch bệnh (hố 40×40×40 cm)",
        "soak": "Nên mua cây giống ghép sạch virus từ vườn ươm chuẩn. Trước khi đặt bầu xuống hố cần tưới đẫm nước và xử lý hố trồng bằng vôi + phân chuồng hoai mục ủ Trichoderma trước 15 ngày.",
        "goodComp": ["Cúc vạn thọ", "Đậu phộng / cỏ lạc dại che phủ gốc"],
        "badComp": ["Dưa leo", "Bầu bí (dễ lây virus khảm CMV)"],
        "goodRot": ["Ngô ngọt", "Đậu cô ve", "Cải ngọt (sau khi thanh lý vườn)"],
        "badRot": ["Chanh dây trồng lại ngay trên đất cũ chưa xử lý tuyến trùng"],
        "needsTraining": True,
        "trainingTip": "Làm giàn dây kẽm chữ T hoặc giàn mái bằng cao 1.8–2.0 m. Nuôi duy nhất 1 thân chính leo thẳng lên giàn, tỉa bỏ toàn bộ chồi nách dưới giàn. Khi thân chạm giàn thì bấm ngọn chọn 2–4 cành cấp 1 tỏa đều các hướng, và cắt tỉa cành cấp 2 rũ xuống sau mỗi đợt thu trái.",
    },
}


def attach_rich_agronomy_profiles(crops: list[dict[str, Any]], diseases: list[dict[str, Any]]) -> None:
    """Gắn đầy đủ điều kiện canh tác, khoảng cách trồng, đồng hành, luân canh, mẹo 9 mục & lộ trình theo tuần."""
    # Map crop_id -> danh sách disease_id ảnh hưởng thực tế
    diseases_by_crop: dict[str, list[dict[str, Any]]] = {c["id"]: [] for c in crops}
    for d in diseases:
        for cid in d.get("affectedCrops", []):
            if cid in diseases_by_crop:
                diseases_by_crop[cid].append(d)

    for c in crops:
        cid = c["id"]
        name = c["nameVi"]
        spec = CROP_SPECS.get(cid, CROP_SPECS["tomato"])
        stages = c["stages"]
        crop_diseases = diseases_by_crop.get(cid, [])

        # 1. Điều kiện canh tác
        c["cultivationConditions"] = {
            "tempRangeC": spec["temp"],
            "sunExposure": spec["sun"],
            "rainfallMm": spec["rain"],
            "humidityPct": spec["hum"],
            "wateringLevel": spec["water"],
        }

        # 2. Cách trồng (khoảng cách + sơ đồ minh họa)
        c["plantingGuide"] = {
            "rowSpacingM": spec["rowM"],
            "plantSpacingCm": spec["plantCm"],
            "sowingDepthCm": spec["depthCm"],
            "seedTreatment": spec["soak"],
        }

        # 3. Cây trồng đồng hành
        c["companionCrops"] = {
            "good": spec["goodComp"],
            "bad": spec["badComp"],
        }

        # 4. Luân canh cây trồng
        c["cropRotation"] = {
            "good": spec["goodRot"],
            "bad": spec["badRot"],
        }

        # 5. Mẹo canh tác 9 chủ đề chuẩn Plantix cho chính cây này
        c["topicTips"] = {
            "seedSelection": (
                f"Ưu tiên chọn hạt giống / cây giống {name} F1 có nguồn gốc rõ ràng, tỷ lệ nảy mầm ≥ 85%, "
                f"sạch mầm bệnh và phù hợp khí hậu địa phương ({spec['temp']}). "
                f"Tránh lấy hạt tự để từ cây đã từng bị virus hoặc héo xanh ở vụ trước."
            ),
            "sowingGuide": (
                f"• Xử lý trước khi gieo: {spec['soak']}\n"
                f"• Độ sâu gieo: {spec['depthCm']}.\n"
                f"• Khoảng cách theo mùa: Mùa khô/Đông-Xuân trời mát ít bệnh có thể trồng gọn hơn "
                f"(hàng {spec['rowM']}, cây {spec['plantCm']}); Mùa mưa/Hè ẩm cao cần nới rộng khoảng cách thêm 15–20% "
                f"và lên luống cao 25–30 cm để rễ thoát nước nhanh.\n"
                f"• Tuần đầu tiên sau gieo: Giữ ẩm giá thể ổn định 70–80%, che lưới nắng gắt buổi trưa và tránh tưới xối mạnh làm trôi hạt."
            ),
            "monitoring": (
                f"Kiểm tra vườn {name} ít nhất 2–3 lần/tuần vào sáng sớm khi sâu non và vết bệnh lộ rõ nhất. "
                f"Quan sát kỹ cả mặt trên và mặt dưới lá non để phát hiện sớm rệp, bọ trĩ, nhện đỏ hoặc đốm nấm; "
                f"kiểm tra độ ẩm giá thể ở độ sâu 5 cm và giữ pH ổn định trong khoảng {c['phMin']}–{c['phMax']}, "
                f"EC {c['ecMin']}–{c['ecMax']} mS/cm. Khi thấy cây có dấu hiệu héo rũ bất thường cần cách ly ngay tránh lây lan."
            ),
            "siteSelection": (
                f"Chọn vị trí trồng {name} đáp ứng {spec['sun']}. "
                f"Đất trồng cần tơi xốp, giàu mùn hữu cơ, thoát nước tốt và có pH chuẩn {c['phMin']}–{c['phMax']}. "
                f"Tránh trồng nơi trũng thấp đọng nước vào mùa mưa và không trồng lặp lại trên mảnh đất vừa trồng các cây kỵ luân canh "
                f"({', '.join(spec['badRot'][:3])})."
            ),
            "trainingAndPruning": spec["trainingTip"],
            "weeding": (
                f"Làm cỏ sạch định kỳ 10–14 ngày/lần, đặc biệt quan trọng trong 30 ngày đầu khi {name} chưa khép tán. "
                f"Nhổ cỏ bằng tay hoặc xới nông 2–3 cm khi đất hơi se mặt để không làm đứt rễ tơ. "
                f"Khuyến khích phủ rơm rạ khô, trấu hun hoặc màng phủ nông nghiệp quanh gốc để chặn cỏ dại, giữ ẩm và hạn chế đất bắn lên lá."
            ),
            "irrigation": (
                f"Nhu cầu tưới nước của {name} ở mức {spec['water']} ({c['watering']}). "
                f"Tưới tốt nhất vào sáng sớm (06:00–08:00) hoặc chiều mát (15:30–16:30), ưu tiên tưới gốc hoặc tưới nhỏ giọt, "
                f"hạn chế tưới phun ướt đẫm lá vào buổi tối vì dễ kích phát nấm mốc và vi khuẩn."
            ),
            "harvesting": (
                f"Chu kỳ thu hoạch của {name} khoảng {c['cycleDaysMin']}–{c['cycleDaysMax']} ngày sau gieo trồng. "
                f"Nên thu vào sáng sớm lúc trời mát để nông sản giữ độ giòn ngọt và hàm lượng nước cao nhất. "
                f"Dùng kéo sạch cắt nhẹ nhàng, tránh làm dập nát mô cây hoặc xây xước vỏ quả."
            ),
            "postHarvest": (
                f"Sau thu hoạch, phân loại bỏ ngay phần dập hỏng, để ráo nước bề mặt nơi thoáng mát trước khi đóng gói bảo quản mát. "
                f"Thu gom toàn bộ tàn dư lá già, thân bệnh ra khỏi vườn để tiêu hủy hoặc ủ compost đúng kỹ thuật; "
                f"rắc vôi bột phơi ải đất 7–10 ngày và luân canh sang nhóm cây tốt ({', '.join(spec['goodRot'][:3])})."
            ),
        }

        # 6. Lộ trình theo giai đoạn / theo tuần (Từ Tuần 0 Trước khi gieo -> Thu hoạch)
        def _pick_diseases(keywords: tuple[str, ...], fallback_idx: int) -> list[str]:
            matched = [
                d["id"] for d in crop_diseases
                if any(k in d["id"] or k in d["slug"] for k in keywords)
            ]
            if not matched and crop_diseases:
                matched = [crop_diseases[fallback_idx % len(crop_diseases)]["id"]]
            return matched[:2]

        s0, s1, s2, s3 = stages[0], stages[1], stages[2], stages[3]
        max_w = max(4, round(c["cycleDaysMax"] / 7))
        w1_end = max(2, round(s0["dayEnd"] / 7))
        w2_end = max(w1_end + 1, round(s1["dayEnd"] / 7))
        w3_end = max(w2_end + 1, round(s2["dayEnd"] / 7))

        c["weeklyTimeline"] = [
            {
                "weekLabel": "Tuần 0 (Trước khi gieo)",
                "stageTitle": "Chuẩn bị đất, giá thể & xử lý giống",
                "advice": (
                    f"Cày xới đất tơi sâu 20–25 cm, rắc vôi bột khử chua (giữ pH {c['phMin']}–{c['phMax']}), phơi ải 5–7 ngày. "
                    f"{spec['soak']}"
                ),
                "fertilizing": (
                    f"Bón lót phân hữu cơ hoai mục ủ nấm đối kháng Trichoderma (~{s0['organicGramPerPlant']} g/cây) "
                    f"kết hợp lân nhẹ giúp bộ rễ khỏe ngay từ đầu."
                ),
                "diseaseIds": _pick_diseases(("damping", "root_rot", "nematode"), 0),
            },
            {
                "weekLabel": f"Tuần 1 – Tuần {w1_end}",
                "stageTitle": f"Gieo trồng & Chăm sóc {s0['title']}",
                "advice": (
                    f"Gieo ở độ sâu {spec['depthCm']}, giữ khoảng cách hàng {spec['rowM']}, cây {spec['plantCm']}. "
                    + " ".join(s0["tips"])
                ),
                "fertilizing": (
                    f"Tỷ lệ NPK {s0['npkRatio']} · Định mức {s0['nGramPerPlant']}g N – "
                    f"{s0['pGramPerPlant']}g P₂O₅ – {s0['kGramPerPlant']}g K₂O/cây (EC {s0['idealEc']} mS/cm, pH {s0['idealPh']})."
                ),
                "diseaseIds": _pick_diseases(("damping", "flea", "leaf_miner", "soft_rot"), 0),
            },
            {
                "weekLabel": f"Tuần {w1_end + 1} – Tuần {w2_end}",
                "stageTitle": f"Phát triển tán – {s1['title']}",
                "advice": (
                    "Làm cỏ, vun gốc và phủ rơm giữ ẩm. "
                    + " ".join(s1["tips"])
                ),
                "fertilizing": (
                    f"Tỷ lệ NPK {s1['npkRatio']} · Định mức {s1['nGramPerPlant']}g N – "
                    f"{s1['pGramPerPlant']}g P₂O₅ – {s1['kGramPerPlant']}g K₂O/cây + {s1['organicGramPerPlant']}g hữu cơ/cây "
                    f"(EC {s1['idealEc']} mS/cm, pH {s1['idealPh']})."
                ),
                "diseaseIds": _pick_diseases(("aphid", "whitefly", "thrips", "diamondback", "downy", "powdery"), 1),
            },
            {
                "weekLabel": f"Tuần {w2_end + 1} – Tuần {w3_end}",
                "stageTitle": f"Giai đoạn trọng tâm – {s2['title']}",
                "advice": (
                    f"{spec['trainingTip']} "
                    + " ".join(s2["tips"])
                ),
                "fertilizing": (
                    f"Tỷ lệ NPK {s2['npkRatio']} · Định mức {s2['nGramPerPlant']}g N – "
                    f"{s2['pGramPerPlant']}g P₂O₅ – {s2['kGramPerPlant']}g K₂O/cây (EC {s2['idealEc']} mS/cm, pH {s2['idealPh']})."
                ),
                "diseaseIds": _pick_diseases(("blight", "anthracnose", "blossom", "fruit", "powdery", "rust"), 2),
            },
            {
                "weekLabel": f"Tuần {w3_end + 1} – Tuần {max_w} (Thu hoạch)",
                "stageTitle": f"Chín rộ & {s3['title']}",
                "advice": (
                    "Thu hoạch vào sáng sớm khi trời mát, đảm bảo đủ thời gian cách ly phân thuốc. "
                    + " ".join(s3["tips"])
                ),
                "fertilizing": (
                    f"Tỷ lệ NPK {s3['npkRatio']} · Giảm đạm, giữ Kali ổn định ({s3['kGramPerPlant']}g K₂O/cây, "
                    f"EC {s3['idealEc']} mS/cm) và ngừng bón hóa học 7–10 ngày trước thu."
                ),
                "diseaseIds": _pick_diseases(("gray_mold", "fruit_fly", "soft_rot", "potassium", "blossom"), 3),
            },
        ]
