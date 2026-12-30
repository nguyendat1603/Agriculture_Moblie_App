<div align="center">

# 🌱 Mầm Xanh (`Agriculture_Moblie_App`) — v2.2

**Trạm điều phối dinh dưỡng Vận tải Tối ưu (Optimal Transport), Nông trại 3D tương tác 9 luống, Trợ lý AI Nông học Hybrid Local-First 0đ & Bộ công cụ Canh tác Thực địa cho Nhà nông Việt Nam**

[![Flutter](https://img.shields.io/badge/Flutter-3.x%20%7C%20Dart%203-02569B?logo=flutter&logoColor=white)](pubspec.yaml)
[![Python](https://img.shields.io/badge/Backend-Python%203%20Stdlib%20(0%20pip)-3776AB?logo=python&logoColor=white)](backend/server.py)
[![Database](https://img.shields.io/badge/Database-SQLite%2014%20B%E1%BA%A3ng%20%7C%20Supabase%20PG-3ECF8E?logo=supabase&logoColor=white)](supabase/migrations/001_initial_schema.sql)
[![AI](https://img.shields.io/badge/AI-Hybrid%20Local--First%200%C4%91%20%7C%20Gemini%202.5-4285F4?logo=google&logoColor=white)](docs/TONG_QUAN_KIEN_TRUC_VA_MODULE_DU_AN.md)
[![Tests](https://img.shields.io/badge/Tests-160%20Flutter%20(26%20Files)%20%2B%2017%20Backend%20API-2B8A57)](#kiểm-thử-tự-động--kiểm-tra-chất-lượng)

</div>

---

## 1. Giới thiệu tổng quan

**Mầm Xanh** (tên mã gói `agro_ot_mobile`, kho mã nguồn `Agriculture_Moblie_App`) là ứng dụng di động nông nghiệp thông minh đa nền tảng (**Android, iOS, Web, Windows**), kết hợp ngôn ngữ thiết kế thực địa trực quan lấy cảm hứng từ Plantix với phong cách thẩm mỹ **Soft 3D Clay & Selective Liquid Glass** (`#1F5E3B` Deep Botanical Green, `#2B8A57` Emerald Glow, `#F7F9F5` Clean Botanical Canvas, thanh tiến độ sóng biển xanh da trời `LiquidGlassProgressBar`).

Vận hành theo triết lý **Offline-First & Standalone 0đ**, Mầm Xanh giải quyết trọn vẹn 4 bài toán cốt lõi của sản xuất nông nghiệp Việt Nam:

1. **Điều phối độ đo dinh dưỡng tổng thể `(pH*, EC*)` cho trang trại đa canh `N` loại cây:** Áp dụng mô hình **Vận tải Tối ưu (Generalized Wasserstein Barycenter)** với hàm tổn thất sinh học bất đối xứng $D_{\text{bio}} = L_x + L_y$, kiểm chứng bằng **Nelder-Mead Simplex 2D**, tự động phân cụm **Đa tâm động Wasserstein K-Means** theo 4 khối giờ sinh học và **Bơm bù vi phân** trên Bồn pha trung tâm `100` — chống sốc thẩm thấu, chống cháy rễ và tiết kiệm 100% nước xả rửa trung gian.
2. **Nông trại 3D Isometric 9 luống & Bộ công cụ chăm sóc dinh dưỡng 0đ:** Mô phỏng đồng thời tới **9 loại cây khác nhau** trên sân khấu 3D (`IsometricFarmStage3D`) với **8 hiệu ứng thời tiết động**, **4 pha sáng ngày/đêm**, phun sương tưới nước trực tiếp; kết hợp bộ 3 công cụ dinh dưỡng 0đ (**Quy đổi phân tại nhà NNLS**, **Kiểm tra tương kỵ Bồn A/B**, **Lịch bón tự co giãn 14 ngày**) cùng **Nhật ký Thu hoạch & Lãi/Lỗ mùa vụ (`SeasonJournalScreen`)** và **Sao lưu/Khôi phục JSON ngoại tuyến (`AppBackupService`)**.
3. **Trợ lý AI Nông học Hybrid Local-First 3 tầng (0đ):** Xử lý tức thì ~70% tác vụ trên máy → gọi **Gemini 2-tier (`gemini-2.5-flash` → `gemini-2.5-flash-lite`)** kèm Cache TTL 5 phút và bộ khử ký tự markdown sạch (`FormattedAiText`) → dự phòng ngoại tuyến **`NutritionDeviationEngine`** (5 nhánh lệch dinh dưỡng).
4. **Chuẩn hóa Kho tri thức nông học mở hợp pháp & Tin tức RSS hàng ngày:** **FAO EcoCrop Single Source of Truth** (`assets/presets/crops_library.json`, **25 cây trồng × 4 giai đoạn**), **40 sâu bệnh chuẩn EPPO**, **12 phân bón thương hiệu VN**, **24 mẹo canh tác đa loài minh họa WebP** (giảm **~20.24 MB** dung lượng APK), và **Tin tức nông vụ RSS trực tuyến** có cache theo ngày tự dự phòng 12 bài tuyển chọn ngoại tuyến.

### Quy mô & chỉ số kiểm chứng thực tế

| Hạng mục | Thông số thực tế từ mã nguồn |
| :--- | :--- |
| **Client Flutter (Clean Architecture 4 tầng)** | **73 file Dart** trong `lib/` (5 Tab vuốt ngang mượt + 11 màn hình công cụ), tối ưu tài nguyên WebP (**giảm ~20.24 MB APK**), chạy độc lập Android/iOS/Web/Windows |
| **Backend REST API (`/api/v1`)** | **6 file Python** (`backend/`), thuần Python 3 Standard Library (**0 thư viện pip ngoài**), **25+ endpoints**, gồm `news_rss_service.py` (RSS + daily cache), OpenAPI 3.0.3 |
| **Cơ sở dữ liệu & Lưu trữ ngoại tuyến** | **SQLite 14 bảng** phản chiếu 1:1 **Supabase PostgreSQL** (17 khóa ngoại, **14 Indexes**, **RLS trên 12 bảng**) + **SharedPreferences** + **Local File Image Store** + **JSON Backup/Restore (`AppBackupService`)** & **5 JSON Presets** |
| **Kho tri thức nông học mở (FAO Single Source)** | **25 cây trồng FAO EcoCrop** (**100 định mức** giai đoạn, emoji chuẩn Unicode `<= 12.0`), **40 sâu bệnh chuẩn EPPO**, **12 phân bón VN**, **10 phân phổ thông tại nhà**, **16 chế phẩm / 12 nhóm tương kỵ**, **24 mẹo canh tác đa loài (24 ảnh WebP)**, **Tin tức RSS live + 12 bài fallback** |
| **Trợ lý AI & Dịch vụ 0đ** | Gemini 2-tier (**`gemini-2.5-flash`** → **`gemini-2.5-flash-lite`**), **9 Function Calls**, **13 `screen_id`**, `FormattedAiText` sạch markdown, Cache TTL 300s (AI) & 900s (Thời tiết), Open-Meteo (0đ), OSM Nominatim/Photon (0đ) |
| **Kiểm thử tự động** | `flutter analyze --no-pub`: **0 lỗi** • **160 ca kiểm thử Flutter** trên **26 file Unit/Widget Test** (Optimal Transport, 3D 9 luống, 24 mẹo WebP, MapAreaPicker, SymptomChecker, News, SeasonJournal & Backup, Live RSS Sync, Wave 1 Reliability...) • **17 ca kiểm thử** Backend `unittest` (`backend/tests/test_api.py`, bao gồm RSS parser & daily cache) |

---

## 2. Kiến trúc tổng thể

Hệ thống vận hành linh hoạt ở cả **2 chế độ**: chế độ **Dev / Online** kết nối Backend Python REST API (`/api/v1`) + SQLite/Supabase + Live RSS News, và chế độ **Standalone APK** trên điện thoại gọi trực tiếp Gemini 2.5 2-tier, Open-Meteo và OSM/Photon mà không cần bật máy chủ cục bộ.

```mermaid
flowchart LR
    subgraph T1["Tầng 1: Client Flutter (Standalone APK / Online)"]
        UI["Soft 3D Clay & Liquid Glass - 5 Tab, Sân khấu 3D 9 luống & 11 Công cụ"]
        Core["Lõi Toán học & AI Local-First 0đ (OT, NNLS, Tank-Mix A/B, Lịch 14N, DeviationEngine, P&L)"]
        Cache["Offline-First (SharedPreferences, Local Image Files, JSON Backup/Restore, 5 Presets)"]
        Client["AgroApiClient & Direct Standalone HTTP"]
        UI --> Core
        UI --> Cache
        Core --> Client
    end

    subgraph T2["Tầng 2: Backend Python REST API (0 pip) & CSDL"]
        API["backend/server.py (/api/v1 - 25+ Endpoints)"]
        Svcs["Services: Gemini 2.5 2-Tier | Diagnosis | Live News RSS (Daily Cache)"]
        DB[("SQLite 14 bảng <-> Supabase PostgreSQL 14 Indexes & RLS")]
        API --> Svcs
        API --> DB
    end

    subgraph T3["Tầng 3: AI & Dịch vụ Dữ liệu Mở (0đ)"]
        Gemini["Google Gemini 2-Tier (gemini-2.5-flash -> gemini-2.5-flash-lite)"]
        Meteo["Open-Meteo Weather API (0đ theo GPS)"]
        OSM["OSM Nominatim + Photon + ArcGIS Satellite (0đ)"]
        RSS["Vietnamese Agri RSS Feeds (Daily Cache + 12-Article Fallback)"]
    end

    Client -- "Dev / Online: REST JSON" --> API
    Svcs -- "HTTPS" --> Gemini
    Svcs -- "HTTPS" --> Meteo
    Svcs -- "HTTPS" --> OSM
    Svcs -- "HTTPS XML" --> RSS

    Client -. "Standalone APK (Direct HTTPS)" .-> Gemini
    Client -. "Direct Fallback 0đ" .-> Meteo
    Client -. "Direct Geocode & Map Tiles" .-> OSM
```

---

## 3. Các Module chức năng chính đã hoàn thiện (8 Phân hệ)

### 3.1. Phân hệ 1 — Nông trại 3D Isometric 9 Luống, Bản đồ Đo diện tích & Canh tác
- **5 Tab Vuốt ngang mượt (`MainShellScreen`):** Trang trại (`FarmManagementTab`), Trợ lý AI (`AiAgentTab`), Thư viện (`LibraryTab`), Cộng đồng (`CommunityTab`) và Cá nhân (`ProfileTab`) giữ trọn trạng thái khi chuyển tab, tích hợp thanh tiến độ sóng biển xanh da trời (`LiquidGlassProgressBar`).
- **Sân khấu Vườn 3D Isometric (`IsometricFarmStage3D`):**
  - Hiển thị đồng thời tới **9 loại cây khác nhau** trên các luống nổi 3D (hỗ trợ đầy đủ 25 mô hình cây 3D độc lập × 4 giai đoạn sinh trưởng).
  - Tích hợp **8 hiệu ứng thời tiết động** (*Nắng nhẹ, Nắng gắt, Có mây, Sương mù, Mưa phùn, Mưa rào, Mưa lớn, Bão giông*) đồng bộ trực tiếp thanh thời tiết GPS/xem trước, **4 pha ánh sáng Ngày/Đêm** (*Sáng, Trưa, Chiều hoàng hôn, Đêm đèn lồng & đom đóm*), và hiệu ứng phun sương tưới nước trực tiếp khi hoàn thành việc tưới.
  - Chạm trực tiếp từng luống trên mô hình 3D để mở thẻ kiểm tra nhanh (`FarmBedInspectorCard`) và đi thẳng sang `CropDetailScreen` với bệ xoay 360° (`Crop3DTurntable`).
- **Đa lô đất & 3 chế độ canh tác (`CultivationMode`):** Hỗ trợ đầy đủ **Đơn canh** (`monoculture`), **Xen canh** (`intercropping` qua `IntercropEntry`) và **Luân canh** (`rotation`).
- **Bản đồ đo diện tích đa giác (`MapAreaPickerScreen`):** Tích hợp `flutter_map` + `latlong2`, chuyển đổi ảnh vệ tinh **ArcGIS World Imagery** ↔ **OpenStreetMap**, chọn nhanh 4 vùng canh tác (Đà Lạt, Đồng Nai, Cần Thơ, Hà Nội), vẽ/hoàn tác/xóa đa giác tính diện tích ($m^2$, hecta, Mẫu Bắc Bộ/Nam Bộ), tọa độ tâm GPS và tìm kiếm địa danh tiếng Việt không dấu (trực tuyến + danh bạ VN ngoại tuyến).
- **Checklist 4 việc hàng ngày (`DailyCareLog`) & Thời tiết GPS:** Theo dõi Tưới nước, Bón phân, Phòng trừ sâu bệnh, Đo pH/EC đồng bộ trực tiếp với AI & Lịch bón 14 ngày; tự cập nhật Cửa sổ phun thuốc (`sprayWindow`) và Nguy cơ nấm bệnh (`fungalRisk`) qua Open-Meteo.

---

### 3.2. Phân hệ 2 — Lõi Toán học Dinh dưỡng Vận tải Tối ưu (Optimal Transport)
Toàn bộ lõi toán học viết **100% thuần Dart** trong `lib/domain/algorithms/` (< 1 ms, hoàn toàn xác định) và dùng **FAO EcoCrop Single Source of Truth** (`assets/presets/crops_library.json`) cho 25 cây trồng:
- **Hàm tổn thất sinh học bất đối xứng (`BioLossCalculator`):** $D_{\text{bio}} = L_x(\text{pH}) + L_y(\text{EC})$ cưỡng chế hàng rào chống cháy rễ $w_{\text{high},t} \ge \max(5, k_t) \cdot w_{\text{low},t}$ (riêng Khối 2 trưa nắng gắt $k_2 = 15$), kết hợp hệ số nhạy cảm rễ $s_i$, trọng số chuyên gia `expertPhHighPenalty` từ FAO và hiệu chỉnh khí hậu ($K_{\text{sunny}} = 2.0$, $K_{\text{rainy}} = 1.8$).
- **Đơn tâm & Kiểm chứng Nelder-Mead 2D (`SingleBarycenterSolver` & `NelderMeadSolver`):** Tìm chính xác $\text{pH}^*$ (trung bình trọng số / Golden-Section Search 50 vòng) và $\text{EC}^*$ qua phân vị an toàn $\tau_t = \frac{w_{\text{low},t}}{w_{\text{low},t} + w_{\text{high},t}}$, đối chiếu trực tiếp bằng **Nelder-Mead Simplex 2D** (tối đa 250 vòng, sai số $10^{-6}$) và so sánh số luống cháy rễ so với trung bình cộng Euclidean.
- **Đa tâm động Wasserstein K-Means (`WassersteinKMeansSolver`):** Tự động phân cụm động $M_t = 2..3$ khi độ phân hóa EC hoặc tổn thất sinh học vượt ngưỡng, sắp xếp cuốn chiếu từ loãng đến đặc ($y_{1,t}^* \le \dots \le y_{M_t,t}^*$).
- **4 Khối giờ sinh học & Thủy lực Bồn pha `100` (`HydraulicScheduler`):** Điều phối Khối 1 Sáng sớm (`06:00–08:00`), Khối 2 Trưa nắng (`10:00–14:00`), Khối 3 Chiều mát (`15:00–17:00`) và Khối 4 Ban đêm (ngắt van xả ống chống thối rễ); tính **Bơm bù vi phân $(\Delta x, \Delta y)$** trên Bồn pha `100` (500L) & cụm Van `107–113`, tiết kiệm 100% nước xả rửa trung gian và định lượng **5 loại chi phí tiết kiệm** (Điện năng, Nước sạch, Dinh dưỡng A+B, Acid, Bazơ).

---

### 3.3. Phân hệ 3 — Bộ 3 Công cụ Chăm sóc Dinh dưỡng Nâng cao 0đ

> Cả 3 công cụ đều chạy **100% thuần Dart offline (0đ)**, liên kết chéo dữ liệu khép kín với Công cụ Tính NPK, Bồn pha `100`, Checklist trang trại và Trợ lý AI (`open_app_screen` + `bed.notes`).

| Công cụ (`screen_id`) | Bài toán thực địa giải quyết | Thuật toán & Tính năng cốt lõi |
| :--- | :--- | :--- |
| **1. Quy đổi & Thay thế phân bón sẵn có tại nhà** (`fertilizer_sub`) | Nhà nông không có đúng loại NPK khuyến cáo, cần phối trộn từ phân đơn/NPK đang có sẵn trong kho. | Bộ giải **NNLS** thuần Dart (**Projected Coordinate Descent** 800 vòng, KKT `1e-8` + **FISTA** 500 vòng khi giới hạn tổng khối lượng). Hỗ trợ **10 phân phổ thông VN**, 12 phân thương hiệu và tự nhập N-P-K%; hiển thị độ khớp từng nguyên tố, ước tính chi phí VND, cảnh báo vượt liều >20% & **cảnh báo Clo (KCl)** trên cây nhạy cảm; truyền thẳng kết quả sang Kiểm tra tương kỵ. |
| **2. Kiểm tra tương kỵ pha chung & tách Bồn A/B** (`tank_mix`) | Pha nhầm gốc Canxi với Lân/Sunfat hoặc Vôi với Đạm/Axit gây kết tủa tắc nghẽn béc tưới nhỏ giọt. | Ma trận tương kỵ **16 chế phẩm / 12 nhóm hóa học**, phán quyết 3 cấp (*An toàn / Thận trọng / Tương kỵ*) kèm giải thích phản ứng tiếng Việt. Tự động tách **Bồn A / Bồn B / Bón riêng** gắn sơ đồ Bồn `100` (Van `107–113`) và sắp xếp **thứ tự hòa tan chuẩn**. |
| **3. Lịch bón phân tự co giãn 14 ngày** (`feeding_calendar`) | Lịch bón cố định dễ bị rửa trôi khi mưa to, gây cháy rễ khi nắng 35°C+, hoặc bón chồng khi vừa gặp sự cố quá liều. | Tự đọc thẻ ngưng bón do Trợ lý AI ghi vào `bed.notes` (`parseActivePauseFromPlot`), dời lịch bón khi mưa lớn ($\ge 70\%$), đẩy sang Khối 1/Khối 3 & pha loãng EC 10–15% khi nắng gắt ($\ge 35^\circ\text{C}$), tự chèn **Tưới xả phục hồi** & **Đo kiểm pH/EC**. Có 4 chip mô phỏng thời tiết/sự cố tức thì và đồng bộ Checklist 1 chạm. |

---

### 3.4. Phân hệ 4 — Nhật ký Thu hoạch, Lãi/Lỗ Mùa vụ & Sao lưu JSON Ngoại tuyến ✨ *(MỚI ở Đợt 3)*
- **Nhật ký Thu hoạch & P&L gắn trực tiếp từng mảnh vườn (`SeasonJournalScreen` & `FarmPlot`):**
  - Ghi nhận **Chi phí đầu vào** (`SeasonExpenseEntry`: phân bón, thuốc BVTV, giống, nhân công, khác) và **Nhật ký Thu hoạch** (`HarvestLogEntry`: loại cây, sản lượng kg, đơn giá VND/kg, phân loại `Loại 1 / Loại 2 / Tiêu chuẩn`, tự tính doanh thu).
  - Thẻ tổng hợp **Liquid Glass P&L Hero** hiển thị theo thời gian thực: **Tổng Thu**, **Tổng Chi**, **Lãi/Lỗ thực tế (`netProfitVnd`)**, **Tổng sản lượng (kg)** và **ROI (%)** — truy cập nhanh từ cả `FarmManagementTab` và `ProfileTab`.
- **Sao lưu & Khôi phục JSON Ngoại tuyến (`AppBackupService`):**
  - Dịch vụ thuần Dart offline (`schemaVersion: 1`, `app: 'mam_xanh'`) cho phép xuất toàn bộ dữ liệu trang trại (`plots`, luống, chi phí, thu hoạch), hồ sơ nông hộ, cây theo dõi, đánh dấu bệnh/tin tức, lịch sử chẩn đoán, công thức pH/EC và lịch sử tính toán ra chuỗi JSON chuẩn hóa.
  - Kiểm định schema an toàn khi khôi phục (báo lỗi rõ ràng nếu JSON hỏng hoặc sai định dạng), nạp lại trực tiếp vào `SharedPreferences` & `FarmPlotController` và trả về tóm tắt `BackupRestoreSummary`.

---

### 3.5. Phân hệ 5 — Trợ lý AI Nông học Hybrid Local-First 3 tầng (0đ)
- **Giao tiếp Giọng nói Tiếng Việt:** Nhận diện giọng nói `vi_VN` (`VoiceAssistantHelper`) kèm bộ tự sửa lỗi ASR nông nghiệp (*"tươi rồi" → "tưới rồi"*, *"bóng phân" → "bón phân"*, *"xem canh" → "xen canh"*) và đọc phản hồi TTS `vi-VN`.
- **Tầng 1 — Local-First Router (0đ, 0 API Call):** Xử lý tức thì ~70% tác vụ trực tiếp trên máy (đánh dấu Checklist 4 việc, chuyển luống/khối giờ/chế độ canh tác, mở **13 màn hình** gồm cả 3 công cụ dinh dưỡng nâng cao).
- **Tầng 2 — Gemini 2.5 2-Tier + Cache + 9 Function Calls:** Tự động dùng **`gemini-2.5-flash`** và dự phòng **`gemini-2.5-flash-lite`** khi gặp `429/503/404`; tích hợp **RAM TTL Cache 5 phút** (`300s`, tối đa 128 mục, khóa SHA-256), cắt gọn 6 lượt lịch sử gần nhất và tiền xử lý số học từ `NutritionDeviationEngine`. Hỗ trợ **9 Function Calls** đồng bộ Flutter ↔ Backend (nổi bật: `log_nutrition_deviation` kèm nút **Hoàn tác**).
- **Tầng 3 — Offline Fallback (`NutritionDeviationEngine` — 5 nhánh lệch dinh dưỡng):** Sinh phác đồ phục hồi định lượng 0đ khi mất mạng hoặc hết quota cho 5 tình huống: `overdose`, `underdose`, `missed_schedule` (cấm bón gộp đôi liều), `wrong_timing`, và `ph_ec_imbalance`.
- **Hiển thị văn bản AI sạch (`FormattedAiText` & `AiTextFormatter`):** Lọc sạch 100% ký tự markdown thô (`***`, `**`, `*`, `###`, `---`, `` ` ``) trên cả Backend và Flutter, dựng tiêu đề, danh sách đánh số, chip thông số chuẩn Soft 3D Clay.
- **Chạy độc lập (Standalone APK):** Tự gọi trực tiếp Gemini REST API từ điện thoại khi build kèm `--dart-define=GEMINI_API_KEY` mà không cần Backend cục bộ.

---

### 3.6. Phân hệ 6 — Bộ Công cụ Thực địa
- **Tính NPK & Pha tưới pH/EC (`NutritionCalculatorScreen`):** Quy đổi tổng NPK ra 12 phân thương phẩm VN, vẽ **Biểu đồ 2D $(\text{pH}, \text{EC})$** (`Nutrition2DChart`) hiển thị các luống, tâm tối ưu $(x^*, y^*)$, tâm Euclidean và quỹ đạo Nelder-Mead; nối thẳng sang **Quy đổi phân tại nhà** và **Kiểm tra tương kỵ Bồn A/B**.
- **Tính Liều lượng & Chia Bình phun (`DosageSprayerCalculatorScreen`):** Hỗ trợ số cây hoặc 5 đơn vị diện tích VN (**Hecta**, **Mẫu Bắc Bộ `3.600 m²`**, **Mẫu Trung Bộ `5.000 m²`**, **Mẫu Nam Bộ `10.000 m²`**, **Acre `4.047 m²`**) và tự chia liều theo bình 8L–200L.
- **Tính Kinh tế Mùa vụ (`FarmEconomicsCalculatorScreen`):** 4 bài toán tài chính nông hộ (Sản lượng cần đạt, Ngân sách tối đa, Lợi nhuận ước tính, Giá hòa vốn), tự lưu 20 lịch sử gần nhất.
- **Chẩn đoán Triệu chứng (`SymptomCheckerScreen`):** Chấm điểm đa tiêu chí theo Cây → Bộ phận (`Lá/Thân/Quả/Rễ/Hoa`) → Thẻ triệu chứng + ghi chú tự do, trả Top-3 sâu bệnh khớp nhất kèm thanh độ tin cậy, văn bản sạch `FormattedAiText`, lưu lịch sử tự động và mở chi tiết phác đồ sinh học/hóa học/phòng ngừa.

---

### 3.7. Phân hệ 7 — Thư viện Nông học, Tin tức RSS Live & Cộng đồng
- **FAO EcoCrop Single Source of Truth (`assets/presets/crops_library.json`):** **25 loại cây trồng** (4 nhóm, emoji chuẩn Unicode `<= 12.0` không vỡ ô vuông trên Android) × 4 giai đoạn = **100 định mức**, làm nguồn dữ liệu duy nhất cho cả Thư viện lẫn Bộ giải Optimal Transport.
- **24 Mẹo Canh tác Đa loài Minh họa WebP (`CultivationTipsScreen`):** 24 thao tác thực địa có hình minh họa **WebP** (`assets/images/tips/*.webp`, giảm **~20.24 MB** dung lượng APK so với PNG gốc), mỗi cây trong 25 cây khớp tối thiểu 8 mẹo, hỗ trợ lọc *"Phù hợp cây này"*, xem phóng to ảnh (`InteractiveViewer`) và lộ trình theo tuần.
- **Tin tức Nông vụ RSS Live + Cache hàng ngày (`NewsScreen` & `news_rss_service.py`):** ✨ *(MỚI ở Đợt 3)*
  - Backend thuần Python stdlib (`urllib.request` + `xml.etree.ElementTree`) tự kéo nguồn tin nông nghiệp Việt Nam, khử HTML, phân loại vào 4 chuyên mục (*Giá nông sản, Kỹ thuật mới, Cảnh báo dịch hại, Thời tiết mùa vụ*) và lưu **daily cache** theo ngày `YYYY-MM-DD` (hỗ trợ `?refresh=true`).
  - Tự động **dự phòng 12 bài viết tuyển chọn ngoại tuyến** (`assets/presets/news_library.json`) và lưu cache client (`SharedPreferences`), hỗ trợ kéo để làm mới (`RefreshIndicator`), tìm kiếm tiếng Việt không dấu và lưu bài viết (`Đã lưu`).
- **Cộng đồng 5 cảm xúc & Hồ sơ Nông hộ chỉnh sửa được (`CommunityTab` & `ProfileTab`):**
  - Diễn đàn hỏi đáp nông dân với **5 biểu cảm cảm xúc**, huy hiệu xác thực chuyên gia BVTV (`isVerifiedExpert`), đính kèm tối đa 3 ảnh bài viết & **đồng bộ ảnh bình luận** lên Backend.
  - **Tách ảnh khỏi `SharedPreferences`** lưu ra tệp cục bộ gọn nhẹ (`local_image_store.dart`), chống tràn bộ nhớ cài đặt; hỗ trợ **chỉnh sửa Tên hiển thị & Địa phương** ngay tại Hồ sơ nông hộ (`ProfileTab`).

---

### 3.8. Phân hệ 8 — Hạ tầng Backend & Cơ sở Dữ liệu
- **Backend Python 3 Stdlib (`backend/server.py`):** `ThreadingHTTPServer` không cần cài gói pip ngoài, cung cấp **25+ endpoints** `/api/v1/*` (Health, Library Sync, Crops/Diseases/Fertilizers/Tips/News RSS, Weather Advisory, Maps Search/Reverse, AI Chat, Diagnosis, Auth/Profile/Bookmarks/Recipes, Community), tài liệu chuẩn OpenAPI 3.0.3.
- **CSDL 14 bảng chuẩn hóa (SQLite ↔ Supabase PostgreSQL):** 6 bảng danh mục gốc (`crops`, `crop_stages`, `diseases`, `crop_diseases`, `cultivation_tips`, `market_fertilizers`), 5 bảng nông hộ (`users_profiles`, `user_crops`, `diagnosis_records`, `nutrition_recipes`, `user_bookmarks`) và 3 bảng cộng đồng (`community_posts`, `community_comments`, `community_likes`) — kèm **14 PostgreSQL Indexes** (B-Tree + GIN) và **Row Level Security (RLS)** trên 12 bảng.

---

## 4. Tài liệu kỹ thuật chi tiết trong kho mã nguồn

| Tài liệu | Định dạng | Nội dung chính |
| :--- | :-: | :--- |
| [Tổng quan Kiến trúc, Module & Roadmap](docs/TONG_QUAN_KIEN_TRUC_VA_MODULE_DU_AN.md) | Markdown | 5 sơ đồ Mermaid chi tiết (3 tầng, Clean Architecture, Navigation Map, AI + OT, WBS), mô tả các phân hệ & lộ trình phát triển |
| [Báo cáo Tổng quan Kiến trúc & Module (Word)](docs/TONG_QUAN_KIEN_TRUC_VA_MODULE_DU_AN.docx) | DOCX | Bản tài liệu Word đầy đủ phục vụ báo cáo đồ án & bảo vệ trước hội đồng |
| [Đặc tả Tổ chức Cơ sở Dữ liệu & Sơ đồ ERD](docs/MO_TA_TO_CHUC_DATABASE_VA_ERD.docx) | DOCX | Đặc tả chi tiết 14 bảng SQLite/Supabase PostgreSQL, 17 khóa ngoại, 14 Indexes, RLS 12 bảng & sơ đồ ERD |
| [Giải thích Code & Công thức Toán học](docs/GIAI_THICH_CODE_VA_CONG_THUC_TINH.md) | Markdown | Diễn giải chi tiết mô hình Vận tải Tối ưu $D_{\text{bio}}$, phân vị $\tau_t$, Nelder-Mead, Wasserstein K-Means & Thủy lực Bồn 100 |
| [Đặc tả REST API OpenAPI 3.0.3](docs/api/openapi.yaml) | YAML | Schema đầy đủ cho 25+ endpoints `/api/v1/*` của Backend |

---

## 5. Cấu trúc thư mục rút gọn

```text
Agriculture_App/
├── lib/                                  # 73 file Dart (Flutter Clean Architecture 4 tầng)
│   ├── core/                             # Theme Soft 3D Clay, AiTextFormatter, AppBackupService, LocalImageStore, STT/TTS vi_VN
│   ├── data/                             # Models (FarmPlot + P&L, AgriModels), Repositories, AgroApiClient (/api/v1 + Direct)
│   ├── domain/
│   │   ├── algorithms/                   # BioLoss, SingleBarycenter, Nelder-Mead 2D, Wasserstein K-Means, HydraulicScheduler
│   │   ├── entities/ & usecases/         # CropBed, TimeBlockConfig, ClimateCondition, CalculateFarmNutritionUseCase
│   │   └── services/                     # AgriAiAgentService (Gemini 2.5), NutritionDeviationEngine, NNLS Sub, TankMix A/B, Calendar 14N
│   └── presentation/
│       ├── navigation/ & state/          # MainShellScreen (5 Tab vuốt ngang), FarmPlot / FarmNutrition / AgriLibrary Controllers
│       ├── screens/                      # 5 Tab + 11 công cụ (MapPicker, SymptomChecker, News, SeasonJournal, NPK, Sub, TankMix, Calendar 14N...)
│       └── widgets/                      # IsometricFarmStage3D (9 luống, 8 thời tiết), Crop3DTurntable, LiquidGlassProgressBar, FormattedAiText
├── backend/                              # 6 file Python (0 thư viện pip ngoài)
│   ├── server.py & db.py                 # ThreadingHTTPServer (/api/v1) & SQLite 14 bảng (backend/data/agro_library.db)
│   ├── services/                         # gemini_service (2.5), diagnosis_service, news_rss_service (RSS + daily cache)
│   ├── tests/test_api.py                 # 17 ca kiểm thử REST API, Gemini 2.5 fallback, Cache TTL, Comment image & Live RSS
│   └── .env.example                      # Mẫu cấu hình biến môi trường (KHÔNG chứa key thật)
├── supabase/migrations/                  # 001_initial_schema.sql (14 bảng, 14 Indexes, RLS) & 002_seed_open_agri_data.sql
├── assets/
│   ├── presets/                          # 5 bộ dữ liệu mở JSON (25 cây FAO, 40 bệnh EPPO, 12 phân VN, 24 mẹo, 12 tin fallback)
│   └── images/tips/                      # 24 ảnh minh họa thao tác canh tác tối ưu WebP (~20.24 MB nhẹ hơn PNG)
├── test/                                 # 26 file Unit & Widget test Flutter (160 ca kiểm thử: UI, 3D, OT, AI, P&L, RSS, Map, Symptom, News)
└── docs/                                 # Tài liệu kiến trúc (MD/DOCX), Database ERD (DOCX), Công thức, OpenAPI YAML
```

---

## 6. Hướng dẫn cài đặt, chạy dev, kiểm thử & build APK

### Yêu cầu môi trường
- **Flutter SDK** (Dart SDK `>=3.0.0 <4.0.0`, khớp `pubspec.yaml`)
- **Python 3.10+** (không cần cài bất kỳ gói `pip` ngoài nào cho Backend)

### Bước 1 — Cấu hình biến môi trường Backend (An toàn bảo mật)

Tạo file `backend/.env` từ file mẫu `backend/.env.example`:

```powershell
Copy-Item backend\.env.example backend\.env
```

Mở `backend/.env` và điền khóa API của bạn (lấy miễn phí tại [Google AI Studio](https://aistudio.google.com/apikey)):

```env
GEMINI_API_KEY=<YOUR_GEMINI_API_KEY>
GEMINI_MODEL=gemini-2.5-flash
GEMINI_FALLBACK_MODEL=gemini-2.5-flash-lite
# Để trống để dùng bản đồ OpenStreetMap Nominatim + Photon hoàn toàn 0đ
GOOGLE_MAPS_API_KEY=
```

> **Lưu ý bảo mật:** File `backend/.env` đã được khai báo trong `.gitignore`. **Tuyệt đối không commit `backend/.env` hoặc dán API key thật vào mã nguồn, README hay lịch sử Git.**

### Bước 2 — Chạy Backend REST API (chế độ Dev / Online)

```powershell
python backend/server.py --port 8080
```

Kiểm tra nhanh tại:
- `http://127.0.0.1:8080/api/v1/health`
- `http://127.0.0.1:8080/api/v1/news` *(thêm `?refresh=true` để ép cập nhật RSS mới trong ngày)*

*(Tùy chọn triển khai Cloud)*: Chạy tuần tự `supabase/migrations/001_initial_schema.sql` và `supabase/migrations/002_seed_open_agri_data.sql` trong Supabase SQL Editor.

### Bước 3 — Cài gói và chạy ứng dụng Flutter

```powershell
flutter pub get
flutter run
```

> Khi chạy **không bật Backend local**, ứng dụng vẫn hoạt động mượt ở chế độ Offline-First & tự fallback sang Open-Meteo / OSM Nominatim / Photon, 12 bản tin ngoại tuyến và bộ máy AI Nội bộ 0đ.

### Kiểm thử tự động & kiểm tra chất lượng

Bộ kiểm thử tự động bao phủ toàn diện các phân hệ trọng yếu (**160 ca kiểm thử Flutter** trên **26 file** + **17 ca kiểm thử Backend API**):
- **Lõi Toán học & Dinh dưỡng:** `test/domain/algorithms/optimal_transport_test.dart`, `test/fertilizer_substitution_test.dart`, `test/tank_mix_compatibility_test.dart`, `test/adaptive_feeding_schedule_test.dart`.
- **Sân khấu 3D, Giao diện & Mẹo WebP:** `test/stage_3d_farm_test.dart`, `test/crops_3d_library_test.dart`, `test/cultivation_tips_visuals_test.dart`, `test/liquid_glass_widgets_test.dart`, `test/liquid_tabs_polish_test.dart`, `test/tab_swipe_fx_test.dart`.
- **Công cụ Thực địa & Màn hình Đợt 3:** `test/map_area_picker_test.dart`, `test/symptom_checker_test.dart`, `test/news_screen_test.dart`, `test/news_rss_sync_test.dart`, `test/season_journal_backup_test.dart`, `test/calculators_and_history_test.dart`.
- **Trợ lý AI, Cộng đồng & Độ tin cậy Wave 1:** `test/farm_agent_test.dart`, `test/ai_text_formatter_test.dart`, `test/community_images_test.dart`, `test/visual_fixes_community_test.dart`, `test/wave1_reliability_test.dart`, `test/client_network_test.dart`, `test/state_and_voice_test.dart`, `test/must_fix_regression_test.dart`, `test/news_feature_test.dart`, `test/widget_test.dart`.
- **Backend REST API & Live RSS (17 ca kiểm thử):** `backend/tests/test_api.py`.

```powershell
# 1. Phân tích tĩnh mã nguồn Flutter (kỳ vọng: No issues found!)
flutter analyze --no-pub

# 2. Chạy toàn bộ bộ kiểm thử Flutter (Windows PowerShell — xóa biến proxy nếu có)
$env:HTTP_PROXY=''; $env:HTTPS_PROXY=''; $env:http_proxy=''; $env:https_proxy=''; $env:NO_PROXY='127.0.0.1,localhost'
flutter test --no-pub

# 3. Chạy bộ kiểm thử Backend REST API, Gemini 2.5, Cache TTL & Live RSS
python backend\tests\test_api.py
```

### Build Android APK độc lập (Standalone — không cần bật Backend local)

- **Bản Standalone 100% Offline 0đ** (Local-First AI, OT, NNLS, Tank-Mix A/B, Lịch bón 14N, Nhật ký P&L, Backup JSON, Open-Meteo, OSM):
  ```powershell
  flutter build apk --release
  ```
- **Bản Standalone kèm Trợ lý Gemini 2.5 2-Tier chạy trực tiếp trên điện thoại:**
  ```powershell
  flutter build apk --release --dart-define=GEMINI_API_KEY=<YOUR_GEMINI_API_KEY>
  ```
  *(Tùy chọn ghi đè model mặc định qua `--dart-define=GEMINI_MODEL=gemini-2.5-flash` và `--dart-define=GEMINI_FALLBACK_MODEL=gemini-2.5-flash-lite`.)*

File cài đặt sau khi biên dịch nằm tại: `build/app/outputs/flutter-apk/app-release.apk`.

---

## 7. Lộ trình phát triển tương lai (Roadmap)

Chi tiết phân tích bài toán và phụ thuộc hạ tầng xem tại Mục 4 của [TONG_QUAN_KIEN_TRUC_VA_MODULE_DU_AN.md](docs/TONG_QUAN_KIEN_TRUC_VA_MODULE_DU_AN.md).

- **Ngắn hạn (0–3 tháng) — Chẩn đoán Ảnh thật & Độ chính xác Thực địa:**
  - Chẩn đoán bệnh qua ảnh thật bằng **AI Vision** (TFLite PlantVillage 0đ offline + Gemini Vision đối chiếu DB 40 bệnh chuẩn EPPO).
  - **Sổ cái NPK tích lũy cả vụ (Cumulative NPK Ledger)** theo từng luống chống bón thừa cuối vụ.
  - **Hiệu chỉnh nước nguồn & tính nước rửa mặn chuẩn FAO-29** (hỗ trợ vùng nước phèn/mặn ĐBSCL & miền Trung).
  - Cây quyết định **phân biệt đói/thừa Đa–Trung–Vi lượng** tránh phun nhầm thuốc BVTV.
- **Trung hạn (3–6 tháng) — Tự động hóa Vận hành & Cloud Sync:**
  - **Kho phân bón cá nhân** tự động trừ tồn kho theo Lịch bón 14N và liên kết Nhật ký Lãi/Lỗ mùa vụ.
  - Tự động **cộng/trừ Đạm cho Luân canh họ Đậu & Xen canh nâng cao**.
  - Tổng kết **"Bác sĩ Dinh dưỡng" cuối tuần** (Weekly Digest Cache).
  - **Cloud Sync đa thiết bị** (Supabase Auth + RLS 12+ bảng sẵn có + Offline-First Sync Queue) & **Push Notification** nhắc lịch bón / thời tiết cực đoan.
- **Dài hạn (6–12+ tháng) — Nông nghiệp Chính xác IoT & Vệ tinh:**
  - Kết nối **cảm biến IoT pH/EC/ẩm đất** (MQTT/BLE) thời gian thực tại từng luống.
  - **Điều khiển tự động van điện từ thật** cho Bồn pha trung tâm `100` & Bồn A/B (`107–113`).
  - **Bản đồ vệ tinh NDVI (Sentinel-2)** phủ lên đa giác thửa ruộng & mở rộng 60+ cây chủ lực vùng miền kết nối đại lý vật tư VN.

---

<div align="center">
  <sub>Dữ liệu nông học mở hợp pháp từ FAO EcoCrop, EPPO Global Database, CABI PlantwisePlus, Open-Meteo, RSS Báo chí Nông nghiệp & Khuyến nông Việt Nam.</sub>
</div>
