# TỔNG QUAN KIẾN TRÚC, DANH MỤC MODULE CHỨC NĂNG & LỘ TRÌNH PHÁT TRIỂN DỰ ÁN MẦM XANH (AGRICULTURE_APP)

> **Tài liệu kỹ thuật chuẩn báo cáo đồ án & kiến trúc hệ thống**  
> **Dự án:** Mầm Xanh (`agro_ot_mobile` / `Agriculture_App`)  
> **Phiên bản kiến trúc:** 2.0 (Tích hợp Lõi Toán học Optimal Transport + Trợ lý AI Hybrid Local-First 0đ + Bộ 3 Công cụ Chăm sóc Dinh dưỡng Nâng cao)  
> **Phạm vi đối chiếu:** 100% đối chiếu trực tiếp mã nguồn thực tế (`lib/`, `backend/`, `supabase/`, `assets/presets/`, `test/`)

---

## MỤC LỤC

1. [Tổng quan Dự án Mầm Xanh (Agriculture_App)](#1-tổng-quan-dự-án-mầm-xanh-agriculture_app)
2. [Toàn bộ Sơ đồ Kiến trúc & Phân rã Dự án (5 Sơ đồ Trực quan)](#2-toàn-bộ-sơ-đồ-kiến-trúc--phân-rã-dự-án-5-sơ-đồ-trực-quan)
   - [Sơ đồ 1: Kiến trúc Hệ thống Tổng thể 3 Tầng (Standalone & Online)](#21-sơ-đồ-1-kiến-trúc-hệ-thống-tổng-thể-3-tầng-standalone--online)
   - [Sơ đồ 2: Kiến trúc Clean Architecture & Luồng Dữ liệu trong Flutter](#22-sơ-đồ-2-kiến-trúc-clean-architecture--luồng-dữ-liệu-trong-flutter)
   - [Sơ đồ 3: Cây Điều hướng & Bản đồ Màn hình Ứng dụng (Navigation Map)](#23-sơ-đồ-3-cây-điều-hướng--bản-đồ-màn-hình-ứng-dụng-navigation-map)
   - [Sơ đồ 4: Kiến trúc Trợ lý AI Hybrid Local-First 3 Tầng & Lõi Toán học Optimal Transport](#24-sơ-đồ-4-kiến-trúc-trợ-lý-ai-hybrid-local-first-3-tầng--lõi-toán-học-optimal-transport)
   - [Sơ đồ 5: Sơ đồ Phân rã Toàn bộ Module Chức năng (WBS) & Lộ trình Phát triển](#25-sơ-đồ-5-sơ-đồ-phân-rã-toàn-bộ-module-chức-năng-wbs--lộ-trình-phát-triển)
3. [Danh mục Chi tiết các Module Chức năng CHÍNH & ĐÃ CÓ](#3-danh-mục-chi-tiết-các-module-chức-năng-chính--đã-có)
   - [3.0. Bảng Tổng hợp 7 Phân hệ Chức năng Hiện có](#30-bảng-tổng-hợp-7-phân-hệ-chức-năng-hiện-có)
   - [3.1. Phân hệ 1: Quản lý Trang trại, Bản đồ Đo diện tích & Canh tác](#31-phân-hệ-1-quản-lý-trang-trại-bản-đồ-đo-diện-tích--canh-tác)
   - [3.2. Phân hệ 2: Lõi Toán học Dinh dưỡng Vận tải Tối ưu (Optimal Transport)](#32-phân-hệ-2-lõi-toán-học-dinh-dưỡng-vận-tải-tối-ưu-optimal-transport)
   - [3.3. Phân hệ 3: Bộ 3 Công cụ Chăm sóc Dinh dưỡng Nâng cao (MỚI HOÀN THIỆN)](#33-phân-hệ-3-bộ-3-công-cụ-chăm-sóc-dinh-dưỡng-nâng-cao-mới-hoàn-thiện)
   - [3.4. Phân hệ 4: Trợ lý AI Nông học & Quản lý Lệch Chu trình Dinh dưỡng](#34-phân-hệ-4-trợ-lý-ai-nông-học--quản-lý-lệch-chu-trình-dinh-dưỡng)
   - [3.5. Phân hệ 5: Bộ Công cụ Tính toán & Hỗ trợ Thực địa](#35-phân-hệ-5-bộ-công-cụ-tính-toán--hỗ-trợ-thực-địa)
   - [3.6. Phân hệ 6: Thư viện Nông học, Mẹo Canh tác, Tin tức & Cộng đồng](#36-phân-hệ-6-thư-viện-nông-học-mẹo-canh-tác-tin-tức--cộng-đồng)
   - [3.7. Phân hệ 7: Hạ tầng Backend API, Cơ sở Dữ liệu, Lưu trữ & Kiểm thử](#37-phân-hệ-7-hạ-tầng-backend-api-cơ-sở-dữ-liệu-lưu-trữ--kiểm-thử)
4. [Danh mục các Tính năng Mong muốn Cập nhật trong Tương lai (Roadmap 3 Giai đoạn)](#4-danh-mục-các-tính-năng-mong-muốn-cập-nhật-trong-tương-lai-roadmap-3-giai-đoạn)
   - [4.1. Giai đoạn 2 — Ngắn hạn (0–3 tháng)](#41-giai-đoạn-2--ngắn-hạn-03-tháng)
   - [4.2. Giai đoạn 3 — Trung hạn (3–6 tháng)](#42-giai-đoạn-3--trung-hạn-36-tháng)
   - [4.3. Giai đoạn 4 — Dài hạn (6–12+ tháng)](#43-giai-đoạn-4--dài-hạn-612-tháng)
   - [4.4. Ma trận So sánh Trạng thái Toàn bộ Hệ thống (Đã có / Đang mở rộng / Tương lai)](#44-ma-trận-so-sánh-trạng-thái-toàn-bộ-hệ-thống-đã-có--đang-mở-rộng--tương-lai)

---

## 1. TỔNG QUAN DỰ ÁN MẦM XANH (AGRICULTURE_APP)

### 1.1. Tầm nhìn & Định vị sản phẩm
**Mầm Xanh (`Agriculture_App`)** là nền tảng ứng dụng di động nông nghiệp thông minh đa nền tảng (Android, iOS, Web, Windows), lấy cảm hứng từ ngôn ngữ thiết kế thực địa trực quan chuẩn Plantix kết hợp thẩm mỹ **Soft 3D Clay & Botanical Depth** (`#1F5E3B` Deep Botanical Green, `#2B8A57` Emerald Glow, `#F7F9F5` Clean Botanical Canvas). Khác với các ứng dụng tra cứu nông học thụ động chỉ liệt kê khuyến cáo tĩnh, Mầm Xanh đóng vai trò **"Trạm điều phối dinh dưỡng & bác sĩ canh tác tại vườn"** chạy mượt ngay cả khi không có Internet (**Offline-First + Standalone 0đ**).

### 1.2. Ba bài toán nông học cốt lõi dự án giải quyết

1. **Bài toán Điều phối Độ đo Dinh dưỡng Tổng thể $(x^*, y^*) = (\text{pH}^*, \text{EC}^*)$ cho trang trại đa canh $N$ loại cây (Optimal Transport & Đa tâm động Wasserstein K-Means):**
   - Trong thực tế sản xuất nông hộ và nhà màng tại Việt Nam, nông dân thường trồng ghép nhiều loại cây có ngưỡng chịu muối (EC) và độ chua (pH) rất khác nhau (ví dụ: Xà lách nhạy cảm EC `1.2 mS/cm` trồng chung với Cà chua/Cải ngọt EC `1.8–2.4 mS/cm`).
   - Nếu pha theo **trung bình cộng Euclidean**, nồng độ EC chung vượt ngưỡng chịu đựng của cây nhạy cảm gây **sốc thẩm thấu và cháy rễ**. Ngược lại, nếu pha riêng lẻ cho từng luống trong 4 khung giờ ($4 \times N$ chu kỳ/ngày), hệ thống tiêu tốn rất nhiều điện năng, nước sạch xả rửa đường ống, phân bón thất thoát và dung dịch Acid/Bazơ.
   - Mầm Xanh triển khai trọn vẹn mô hình **Vận tải Tối ưu (Generalized Wasserstein Barycenter)** với **hàm tổn thất sinh học bất đối xứng $D_{\text{bio}} = L_x + L_y$** ($w_{\text{high},t} \ge k_t \cdot w_{\text{low},t}$, trong đó $k_t \ge 5$, riêng Khối 2 trưa nắng gắt $k_2 = 15$), kết hợp kiểm chứng bằng **Nelder-Mead Simplex 2D**, tự động phân cụm **Wasserstein K-Means Đa tâm động** ($M_t = 2..3$ cụm cuốn chiếu từ loãng đến đặc) và **Bơm bù vi phân $(\Delta x, \Delta y)$** trên Bể phối trộn trung tâm `100` (van `107–113`), giúp tiết kiệm **100% nước xả rửa trung gian** và giảm mạnh 5 loại chi phí điều khiển.

2. **Bài toán Xử lý Thực địa Hàng ngày & Độ lệch Chu trình Dinh dưỡng bằng Trợ lý AI Tiết kiệm Quota 0đ:**
   - Nông dân ngoài đồng thường xuyên gặp các tình huống "ngoài kịch bản cố định": lỡ tay bón quá liều gây sốc phân, mưa lớn bất ngờ rửa trôi phân bón, quên bón nhiều ngày, bón sai khung giờ sinh học (trưa nắng/ban đêm), hoặc đo pH/EC bị lệch.
   - Đồng thời, nông dân cần chuyển đổi nhanh từ công thức NPK khuyến cáo sang **phân đơn/NPK đang có sẵn ở nhà**, kiểm tra **tương kỵ hóa học khi pha chung** (tránh kết tủa Canxi–Lân/Sunfat gây tắc béc tưới), và có **lịch bón phân tự động co giãn** khi trời mưa lớn, nắng nóng cực đoan hoặc đang tạm ngưng bón sau sự cố quá liều.
   - Để phù hợp bài toán triển khai sinh viên và vận hành miễn phí lâu dài, Mầm Xanh thiết kế **Trợ lý AI Hybrid Local-First 3 tầng**: Tầng 1 xử lý cục bộ 0đ tại thiết bị (~70% lệnh điều khiển vườn & mở màn hình), Tầng 2 gọi **Gemini 2-tier** (`gemini-4-hydrogen` → tự động dự phòng `gemini-3.5-flash-lite`) kèm **RAM TTL Cache 300 giây** và tiền xử lý số học từ `NutritionDeviationEngine` (triệt tiêu ảo giác toán học), và Tầng 3 Fallback Offline 0đ tự sinh phác đồ phục hồi định lượng khi mất mạng.

3. **Bài toán Chuẩn hóa Kho Tri thức Nông học Mở cho Việt Nam:**
   - Tổng hợp, chuẩn hóa và tích hợp hoàn toàn dữ liệu mở uy tín quốc tế & trong nước (**FAO EcoCrop**, **EPPO Global Database**, **CABI PlantwisePlus**, **Open-Meteo**, **Khuyến nông Việt Nam**): **25 loại cây trồng** (× 4 giai đoạn = **100 định mức** NPK/pH/EC), **40 sâu bệnh chuẩn EPPO**, **12 phân bón thương hiệu VN** (Phú Mỹ, Đầu Trâu, YaraMila, YaraLiva, Sông Gianh, Quế Lâm...), **10 phân bón phổ thông tại nhà**, **16 chế phẩm / 12 nhóm tương kỵ hóa học**, **12 mẹo canh tác**, **12 tin tức nông vụ**.

### 1.3. Ngăn xếp Công nghệ & Quy mô Mã nguồn Thực tế

| Hạng mục | Công nghệ / Đặc tả triển khai thực tế | Số liệu kiểm chứng từ mã nguồn |
| :--- | :--- | :--- |
| **Ứng dụng Client** | Flutter 3 / Dart (`>=3.0.0 <4.0.0`), Clean Architecture 4 tầng, Material Design 3 + Soft 3D Clay | **64 file Dart** trong `lib/`, biên dịch Android APK Standalone (`58.31 MB`), Web, Windows, iOS |
| **Gói thư viện Flutter** | `shared_preferences`, `flutter_map` + `latlong2`, `speech_to_text`, `flutter_tts`, `image_picker` | Tối giản phụ thuộc ngoài; mọi thuật toán toán học & nông học viết **100% thuần Dart** |
| **Backend REST API** | Python 3 Standard Library (`ThreadingHTTPServer`, `sqlite3`, `urllib`) — **0 thư viện pip ngoài** | **7 file Python** trong `backend/`, **25+ endpoints** chuẩn `/api/v1/*`, OpenAPI 3.0.3 (`docs/api/openapi.yaml`) |
| **Cơ sở dữ liệu** | SQLite cục bộ (`backend/data/agro_library.db`) phản chiếu 1:1 Supabase PostgreSQL (`supabase/migrations/`) | **14 bảng SQL** chuẩn hóa, **17 khóa ngoại**, **14 PostgreSQL Indexes** (B-Tree + GIN), **RLS trên 12 bảng** |
| **Lưu trữ Offline Client** | `SharedPreferences` (JSON bền vững) + 5 file dữ liệu chuẩn hóa `assets/presets/*.json` | **9 khóa cục bộ** (`mam_xanh_farm_plots_v1`, `agro_*_v1`), hoạt động 100% không cần mạng |
| **AI & Tích hợp ngoài** | Google Gemini REST API 2-tier (`gemini-4-hydrogen` → `gemini-3.5-flash-lite`), Open-Meteo, OSM Nominatim, Photon, ArcGIS Satellite | **9 Gemini Function Tools**, **13 `screen_id`** đồng bộ 100% Flutter ↔ Backend, Cache TTL 300s (AI) & 900s (Thời tiết) |
| **Kiểm thử tự động** | `flutter_test` (Unit + Widget tests) & Python `unittest` (API + Mock HTTP + Cache/Fallback) | **9 file test Flutter** (`62/62` passed, `0` lỗi `flutter analyze`) + `backend/tests/test_api.py` (`12/12` passed) |

---

## 2. TOÀN BỘ SƠ ĐỒ KIẾN TRÚC & PHÂN RÃ DỰ ÁN (5 SƠ ĐỒ TRỰC QUAN)

### 2.1. Sơ đồ 1: Kiến trúc Hệ thống Tổng thể 3 Tầng (Standalone & Online)

Sơ đồ mô tả rõ hai chế độ vận hành song song của **Mầm Xanh**: chế độ **Online/Dev** đi qua Backend REST API `/api/v1` (có SQLite 14 bảng và proxy dịch vụ ngoài), và chế độ **Standalone trên Điện thoại (Release APK)** gọi trực tiếp Gemini 2-tier, Open-Meteo và OSM/Photon mà không cần máy chủ cục bộ.

```mermaid
flowchart LR
    subgraph T1["Tầng 1: Client Flutter Đa nền tảng (Mầm Xanh)"]
        UI["Giao diện Soft 3D Clay - 5 Tab chính & 10 Công cụ"]
        CoreMath["Lõi Toán học & AI Nội bộ 0đ (OT, NNLS, Tank-Mix, Lịch 14N, DeviationEngine)"]
        LocalDB["Offline-First Cache (SharedPreferences 9 khóa + 5 JSON Presets)"]
        ApiClient["AgroApiClient & Chế độ Standalone APK (http_transport IO/Web)"]
        UI --> CoreMath
        UI --> LocalDB
        CoreMath --> ApiClient
    end

    subgraph T2["Tầng 2: Backend REST API (Python 3 Stdlib - /api/v1)"]
        Server["backend/server.py (ThreadingHTTPServer - 25+ Endpoints)"]
        SvcAI["gemini_service.py (2-Tier Model + TTL Cache 300s + 9 Tools)"]
        SvcWx["weather_service.py (Open-Meteo + Cache 15' + Spray Window)"]
        SvcMap["maps_service.py (Google Maps -> Nominatim -> Photon -> Offline)"]
        SvcDiag["diagnosis_service.py (Chấm điểm triệu chứng + Scaffold ảnh)"]
        SQLite[("SQLite agro_library.db - 14 bảng chuẩn hóa")]
        Server --> SvcAI
        Server --> SvcWx
        Server --> SvcMap
        Server --> SvcDiag
        Server --> SQLite
    end

    subgraph T3["Tầng 3: Dịch vụ Đám mây & Nguồn Dữ liệu Mở"]
        Gemini["Google Gemini REST API (gemini-4-hydrogen -> gemini-3.5-flash-lite)"]
        Supabase[("Supabase PostgreSQL Cloud-Ready - 14 bảng, 14 Indexes, RLS")]
        OpenMeteo["Open-Meteo Open Weather API (Miễn phí 0đ, theo GPS)"]
        Maps["OSM Nominatim + Photon + ArcGIS World Imagery Satellite"]
    end

    ApiClient -- "Dev/Online: HTTP REST JSON" --> Server
    SvcAI -- "HTTPS JSON" --> Gemini
    SvcWx -- "HTTPS Forecast" --> OpenMeteo
    SvcMap -- "HTTPS Geocode" --> Maps
    SQLite -. "Phản chiếu Schema 1:1" .-> Supabase

    ApiClient -. "Standalone APK (Direct HTTPS - Không cần Server Local)" .-> Gemini
    ApiClient -. "Direct Fallback 0đ" .-> OpenMeteo
    ApiClient -. "Direct Geocode & Tiles" .-> Maps
```

---

### 2.2. Sơ đồ 2: Kiến trúc Clean Architecture & Luồng Dữ liệu trong Flutter

Mã nguồn Flutter (`lib/`, 64 file Dart) tuân thủ **Clean Architecture 4 tầng** cùng cột tiện ích dùng chung **`Core`**, đảm bảo toàn bộ thuật toán toán học Vận tải Tối ưu, NNLS, kiểm tra tương kỵ và lịch bón co giãn độc lập 100% với Flutter UI (`Material`/`Widgets`), dễ dàng kiểm thử đơn vị (Unit Test) với độ chính xác tuyệt đối.

```mermaid
flowchart TB
    subgraph Presentation["Tầng 1: Presentation Layer (lib/presentation/screens & widgets)"]
        Shell["MainShellScreen (Floating Clay Nav Dock - 5 Tab)"]
        Tabs["5 Tab: FarmManagement, AiAgent, Library, Community, Profile"]
        Tools["10 Công cụ: MapPicker, NutritionCalc, FertilizerSub, TankMix, FeedingCalendar, Dosage, Economics, Symptom, Tips, News"]
        Widgets["Widgets 3D & Biểu đồ: IsometricFarmStage3D, Nutrition2DChart, Clay3DCard, Tactile3DButton"]
        Shell --> Tabs
        Tabs --> Tools
        Tabs --> Widgets
    end

    subgraph State["Tầng 2: State Management (ChangeNotifier - lib/presentation/state/)"]
        C1["FarmPlotController (Lô đất, Luống xen canh, Checklist 4 việc, Thời tiết GPS)"]
        C2["FarmNutritionController (Bồn 100, 4 Khối giờ, Đơn/Đa tâm, Kịch bản Sáng chế)"]
        C3["AgriLibraryController (25 cây, 40 bệnh, 12 phân bón, 12 mẹo, 12 tin, Cộng đồng)"]
    end

    subgraph Domain["Tầng 3: Domain Layer (lib/domain/ - Thuần Dart 0đ, Độc lập UI)"]
        UC["CalculateFarmNutritionUseCase + 5 Thuật toán OT (BioLoss, SingleBarycenter, Nelder-Mead 2D, Wasserstein K-Means, HydraulicScheduler)"]
        S1["AgriAiAgentService (Hybrid 3 tầng, 9 Tools) & NutritionDeviationEngine (5 nhánh sự cố)"]
        S2["3 Dịch vụ Dinh dưỡng Mới: FertilizerSubstitutionService (NNLS), TankMixCompatibilityService (A/B), AdaptiveFeedingScheduleService (14N)"]
        Ent["Thực thể Domain: CropBed, TimeBlockConfig, ClimateCondition, OptimizationResult"]
        UC --> Ent
        S1 --> UC
        S2 --> S1
    end

    subgraph Data["Tầng 4: Data Layer (lib/data/ - Hybrid Offline-First & Remote)"]
        Repos["Repositories: FarmPlotRepository, AgriLibraryRepository & Models (agri_models, farm_plot_models)"]
        Local["Local & Presets: SharedPreferences (9 khóa) + 5 JSON Presets + PlantixCropLibrary"]
        Remote["Remote: AgroApiClient (/api/v1 + Direct Fallback) + http_transport (IO/Web)"]
        Repos --> Local
        Repos --> Remote
    end

    subgraph Core["Tầng Core Dùng chung (lib/core/)"]
        CoreItems["PlantixTheme | AgronomyConstants | VoiceAssistantHelper (STT/TTS) | VietnameseText | ImageAttachment"]
    end

    Presentation --> State
    State --> Domain
    State --> Data
    Domain --> Data
    Presentation -.-> Core
    Domain -.-> Core
```

---

### 2.3. Sơ đồ 3: Cây Điều hướng & Bản đồ Màn hình Ứng dụng (Navigation Map)

Sơ đồ ánh xạ đầy đủ cây điều hướng từ `MainShellScreen` tới **5 Tab chính**, **10 màn hình công cụ**, màn hình chi tiết cây trồng/tin tức, và đặc biệt nhấn mạnh **các luồng liên kết chéo (Cross-Links)** khép kín giữa **Tính NPK → Quy đổi phân tại nhà → Kiểm tra tương kỵ Bồn A/B → Lịch bón co giãn 14 ngày ↔ Trợ lý AI (`bed.notes`)**.

```mermaid
flowchart TD
    Root["MainShellScreen (5 Tab Floating Clay Dock + AI Router 13 screen_id)"]

    Root --> T0["Tab 0: Trang trại (FarmManagementTab)"]
    Root --> T1["Tab 1: Trợ lý AI (AiAgentTab)"]
    Root --> T2["Tab 2: Thư viện (LibraryTab)"]
    Root --> T3["Tab 3: Cộng đồng (CommunityTab)"]
    Root --> T4["Tab 4: Cá nhân (ProfileTab)"]

    T0 --> M_Map["Bản đồ đo diện tích (map_picker)"]
    T0 --> M_Nut["Tính NPK & pH/EC OT (nutrition_calc)"]
    T0 --> M_Sub["MỚI: Quy đổi phân sẵn có (fertilizer_sub)"]
    T0 --> M_Mix["MỚI: Kiểm tra tương kỵ A/B (tank_mix)"]
    T0 --> M_Cal["MỚI: Lịch bón co giãn 14N (feeding_calendar)"]
    T0 --> M_Dos["Tính liều lượng bình phun (dosage_calc)"]
    T0 --> M_Eco["Tính kinh tế mùa vụ (economics_calc)"]
    T0 --> M_Sym["Chẩn đoán triệu chứng (symptom_checker)"]

    T2 --> M_Crop["Chi tiết 25 Cây x 4 Giai đoạn (CropDetailScreen)"]
    T2 --> M_Tips["Mẹo canh tác - 9 chủ đề & Tuần (cultivation_tips)"]
    T2 --> M_News["Tin tức nông vụ & Chi tiết (news)"]

    T4 --> M_Nut
    T4 --> M_Dos
    T4 --> M_Eco
    T4 --> M_Sym

    M_Nut -- "Truyền mục tiêu N/P/K" --> M_Sub
    M_Sub -- "onOpenTankMix: Truyền ID phân đã giải" --> M_Mix
    M_Nut -- "Kiểm tra tương kỵ phân gợi ý" --> M_Mix
    M_Cal -- "onOpenSubstitution" --> M_Sub
    M_Cal -- "onOpenAiTab" --> T1
    T1 -. "log_nutrition_deviation ghi thẻ Ngưng bón vào bed.notes" .-> M_Cal
    T1 -. "open_app_screen điều hướng 13 screen_id" .-> Root
```

---

### 2.4. Sơ đồ 4: Kiến trúc Trợ lý AI Hybrid Local-First 3 Tầng & Lõi Toán học Optimal Transport

Sơ đồ thể hiện sự gắn kết chặt chẽ giữa **Pipeline Trợ lý AI 3 tầng tiết kiệm quota 0đ** và **Lõi Toán học Vận tải Tối ưu 4 khối giờ + Bồn pha trung tâm 100**. Mọi con số định lượng (NPK, % vượt/thiếu, $\text{pH}^*$, $\text{EC}^*$) đều được tính xác định bằng Dart trước khi đưa vào `appContext` của Gemini, đảm bảo tốc độ nhanh, tiết kiệm token và loại bỏ hoàn toàn sai số nhẩm toán của LLM.

```mermaid
flowchart TB
    subgraph AI["Nhánh A: Trợ lý AI Hybrid Local-First 3 Tầng (Tiết kiệm Quota 0đ)"]
        In["Đầu vào Văn bản / Giọng nói vi_VN (VoiceAssistantHelper sửa lỗi ASR)"]
        L1["Tầng 1: Local-First Router (Thuần Dart - 0đ API) - Checklist 4 việc, chuyển luống/chế độ, mở 13 màn hình"]
        Pre["Tiền xử lý: NutritionDeviationEngine.analyze() tính sẵn % vượt/thiếu NPK, pH*, EC*"]
        Cache["RAM TTL Cache (300s, tối đa 128 mục, khóa SHA-256) -> Trúng Cache = 0đ"]
        G1["Tầng 2A: Gemini chính (gemini-4-hydrogen, max 6 lượt, temp 0.3)"]
        G2["Tầng 2B: Gemini dự phòng (gemini-3.5-flash-lite khi lỗi 429/503/404)"]
        Tools9["Thực thi 9 Function Tools (gồm log_nutrition_deviation ghi bed.notes + Nút Hoàn tác)"]
        L3["Tầng 3: Offline Deterministic Fallback (NutritionDeviationEngine 0đ - 5 nhánh sự cố + TTS vi-VN)"]

        In --> L1
        L1 -- "Khớp lệnh nội bộ (~70%)" --> OutAI["Phản hồi tức thì + Đọc TTS"]
        L1 -- "Câu hỏi phức tạp / Sự cố lệch dinh dưỡng" --> Pre
        Pre --> Cache
        Cache -- "Cache Hit (0đ)" --> OutAI
        Cache -- "Cache Miss" --> G1
        G1 -- "Thành công" --> Tools9
        G1 -- "Lỗi 429 / 503 / 404" --> G2
        G2 -- "Thành công" --> Tools9
        G2 -- "Mất mạng / Hết Quota" --> L3
        Tools9 --> OutAI
        L3 --> OutAI
    end

    subgraph OT["Nhánh B: Lõi Toán học Optimal Transport & Thủy lực Bồn 100"]
        Beds["Đầu vào: N luống cây (x_i, y_i, s_i) + 4 Khối giờ (t=1..4) + Khí hậu (K_sunny=2.0, K_rainy=1.8)"]
        Bio["Bước 1: Hàm Tổn thất Bất đối xứng D_bio = L_x + L_y (w_high >= k_t * w_low; K2: k_2=15; K4: ngắt đêm)"]
        Single["Bước 2: Đơn tâm Wasserstein Barycenter (Phân vị τ_t + Golden-Section) & đối chiếu Nelder-Mead 2D"]
        Multi["Bước 3: Đa tâm Động Wasserstein K-Means (Tự tách M_t = 2..3 cụm cuốn chiếu y_1* <= ... <= y_Mt*)"]
        Hyd["Bước 4: HydraulicScheduler (Bồn 100 - 500L, Van 107-110 A/B/C/D, Van 113) + Bơm bù vi phân Δx, Δy"]

        Beds --> Bio --> Single --> Multi --> Hyd
    end

    Hyd -- "Cung cấp pH*, EC*, NPK & Chế độ Bồn 100" --> Pre
    Tools9 -. "Ghi thẻ Ngưng bón X ngày -> Lịch bón 14 ngày tự co giãn" .-> Beds
```

---

### 2.5. Sơ đồ 5: Sơ đồ Phân rã Toàn bộ Module Chức năng (WBS) & Lộ trình Phát triển

```mermaid
flowchart TB
    Root["HỆ SINH THÁI MẦM XANH (AGRICULTURE_APP)"]

    Root --> Done["ĐÃ HOÀN THIỆN (7 Phân hệ - 100% trong mã nguồn)"]
    Root --> Future["LỘ TRÌNH TƯƠNG LAI (Roadmap 3 Giai đoạn)"]

    Done --> P1["PH1: Trang trại & Bản đồ (Đa lô, Đơn/Xen/Luân canh, 3D Isometric, OSM/ArcGIS, Checklist 4 việc, GPS Thời tiết)"]
    Done --> P2["PH2: Lõi Toán học OT (D_bio, Đơn tâm τ_t, Nelder-Mead 2D, Wasserstein K-Means, 4 Khối giờ, Bồn 100 & 5 chi phí)"]
    Done --> P3["PH3 [MỚI]: Bộ 3 Dinh dưỡng Nâng cao (Quy đổi phân NNLS, Tương kỵ Bồn A/B, Lịch bón co giãn 14N)"]
    Done --> P4["PH4: Trợ lý AI & Độ lệch Dinh dưỡng (STT/TTS vi_VN, Hybrid 3 tầng 0đ, 9 Tools + Hoàn tác, 5 nhánh sự cố, Standalone APK)"]
    Done --> P5["PH5: Công cụ Thực địa (Tính NPK 12 phân VN, Liều bình phun, Kinh tế 4 bài toán, Chẩn đoán triệu chứng)"]
    Done --> P6["PH6: Thư viện & Cộng đồng (25 cây / 100 giai đoạn, 40 bệnh EPPO, 12 phân VN, 12 mẹo, 12 tin, Diễn đàn chuyên gia)"]
    Done --> P7["PH7: Backend API & Lưu trữ (Python /api/v1 25+ API, SQLite 14 bảng, Supabase PG + RLS, SharedPreferences, Auto Tests)"]

    Future --> G2["GĐ 2 - Ngắn hạn: AI Vision bệnh qua ảnh thật (PlantVillage/Gemini) | Sổ cái NPK cả vụ | Hiệu chỉnh nước nguồn & rửa mặn FAO-29 | Phân biệt đói/thừa Đa-Trung-Vi lượng"]
    Future --> G3["GĐ 3 - Trung hạn: Kho phân bón & trừ tồn kho | Tự động cộng trừ Luân canh họ Đậu & Xen canh | Bác sĩ Dinh dưỡng cuối tuần | Cloud Sync đa thiết bị Supabase Auth | Push Notification"]
    Future --> G4["GĐ 4 - Dài hạn: Cảm biến IoT pH/EC/ẩm đất (MQTT/BLE) & điều khiển Van Bồn 100/A-B thật | Bản đồ vệ tinh NDVI | Dữ liệu vùng miền & kết nối đại lý vật tư VN"]
```

---

## 3. DANH MỤC CHI TIẾT CÁC MODULE CHỨC NĂNG CHÍNH & ĐÃ CÓ

### 3.0. Bảng Tổng hợp 7 Phân hệ Chức năng Hiện có

| STT | Phân hệ Chức năng | Thành phần / File mã nguồn tiêu biểu | Thuật toán / Kỹ thuật cốt lõi | Trạng thái |
| :-: | :--- | :--- | :--- | :-: |
| **1** | **Quản lý Trang trại, Bản đồ đo diện tích & Canh tác** | `farm_management_tab.dart`, `map_area_picker_screen.dart`, `isometric_farm_stage_3d.dart`, `farm_plot_controller.dart`, `farm_plot_models.dart` | Đa lô đất, Đơn/Xen/Luân canh (`IntercropEntry`), vẽ đa giác `flutter_map` (ArcGIS/OSM), diện tích địa trắc, Checklist 4 việc, Open-Meteo theo tọa độ tâm | **Đã hoàn thiện** |
| **2** | **Lõi Toán học Dinh dưỡng Vận tải Tối ưu (OT)** | `calculate_farm_nutrition_usecase.dart`, `bio_loss_calculator.dart`, `single_barycenter_solver.dart`, `nelder_mead_solver.dart`, `wasserstein_kmeans_solver.dart`, `hydraulic_scheduler.dart` | Hàm tổn thất bất đối xứng $D_{\text{bio}}$, Phân vị $\tau_t$, Golden-Section Search, Nelder-Mead Simplex 2D, Wasserstein K-Means ($M_t=2..3$), Bơm bù vi phân $(\Delta x, \Delta y)$, Bồn 100 & Van `107–113` | **Đã hoàn thiện** |
| **3** | **Bộ 3 Công cụ Chăm sóc Dinh dưỡng Nâng cao** | `fertilizer_substitution_service.dart` + `_screen.dart`, `tank_mix_compatibility_service.dart` + `_screen.dart`, `adaptive_feeding_schedule_service.dart` + `_screen.dart` | Bộ giải **NNLS** (Projected Coordinate Descent 800 vòng + FISTA), Ma trận tương kỵ **12 nhóm hóa học / 16 chế phẩm** + tách Bồn A/B, Lịch bón **14 ngày co giãn** theo mưa/nắng & thẻ ngưng bón từ `bed.notes` | **MỚI HOÀN THIỆN** |
| **4** | **Trợ lý AI Nông học & Quản lý Lệch Chu trình Dinh dưỡng** | `agri_ai_agent_service.dart`, `nutrition_deviation_engine.dart`, `ai_agent_tab.dart`, `voice_assistant_helper.dart`, `backend/services/gemini_service.py` | Hybrid Local-First 3 tầng 0đ, Gemini 2-tier (`gemini-4-hydrogen` → `gemini-3.5-flash-lite`) + RAM Cache 300s, **9 Function Tools** (`log_nutrition_deviation` + Hoàn tác), STT/TTS `vi_VN`, chạy Standalone trên điện thoại | **Đã hoàn thiện** |
| **5** | **Bộ Công cụ Tính toán & Hỗ trợ Thực địa** | `nutrition_calculator_screen.dart`, `nutrition_2d_chart.dart`, `dosage_sprayer_calculator_screen.dart`, `farm_economics_calculator_screen.dart`, `symptom_checker_screen.dart` | Quy đổi NPK 12 phân VN, Biểu đồ 2D `CustomPainter`, Quy đổi đơn vị diện tích VN (ha/Mẫu BB-TB-NB/Acre), 4 bài toán Kinh tế ROI (lưu 20 lịch sử), Chấm điểm triệu chứng đa tiêu chí | **Đã hoàn thiện** |
| **6** | **Thư viện Nông học, Mẹo canh tác, Tin tức & Cộng đồng** | `library_tab.dart`, `crop_detail_screen.dart`, `cultivation_tips_screen.dart`, `news_screen.dart`, `community_tab.dart`, `profile_tab.dart`, `assets/presets/*.json` | 25 cây (100 giai đoạn), 40 bệnh chuẩn EPPO, 12 phân bón VN, 12 mẹo (9 chủ đề + tuần), 12 tin tức, tìm kiếm tiếng Việt không dấu, Diễn đàn có huy hiệu chuyên gia BVTV | **Đã hoàn thiện** |
| **7** | **Hạ tầng Backend API, Lưu trữ & Kiểm thử Tự động** | `backend/server.py`, `backend/db.py`, `weather_service.py`, `maps_service.py`, `diagnosis_service.py`, `supabase/migrations/001..002.sql`, `test/*.dart` | Python 3 Stdlib REST `/api/v1` (25+ API), SQLite **14 bảng**, PostgreSQL Supabase (**14 bảng, 14 Indexes, 12 bảng RLS**), SharedPreferences **9 khóa**, **62/62 Flutter tests** & **12/12 Backend tests** | **Đã hoàn thiện** |

---

### 3.1. Phân hệ 1: Quản lý Trang trại, Bản đồ Đo diện tích & Canh tác
- **Đường dẫn mã nguồn chính:**
  - `lib/presentation/screens/tabs/farm_management_tab.dart`
  - `lib/presentation/screens/tools/map_area_picker_screen.dart`
  - `lib/presentation/widgets/tactile_3d/isometric_farm_stage_3d.dart`
  - `lib/presentation/state/farm_plot_controller.dart`
  - `lib/data/models/farm_plot_models.dart`
  - `lib/data/repositories/farm_plot_repository.dart`
- **Tính năng & kỹ thuật nổi bật:**
  - **Quản lý đa lô đất & 3 chế độ canh tác (`CultivationMode`):** Hỗ trợ đầy đủ **Đơn canh (`monoculture`)**, **Xen canh (`intercropping`)** nhiều loài trên cùng một luống qua danh sách `companionCrops` (`IntercropEntry`), và **Luân canh (`rotation`)** cắt nguồn sâu bệnh theo vụ.
  - **Sân khấu Vườn 3D Isometric (`IsometricFarmStage3D`):** Hiển thị trực quan 1–6 luống cây nổi trên nền đất sét 3D, hỗ trợ tương tác chạm/nghiêng 3D mượt bằng `AnimationController` (`Curves.easeOutBack`), phản ánh trạng thái đã tưới nước, đã bón phân và thời tiết mưa tại ruộng.
  - **Bản đồ Đo diện tích Đa giác (`MapAreaPickerScreen`):** Tích hợp `flutter_map` + `latlong2` chuyển đổi tức thì giữa ảnh vệ tinh **ArcGIS World Imagery** và bản đồ đường phố **OpenStreetMap**, chấm điểm vẽ đa giác thửa ruộng, tính diện tích ($m^2$) và tọa độ tâm (`centroidLat`, `centroidLng`) kết hợp tìm kiếm địa danh 3 tầng (Google Maps → OSM Nominatim → Photon → danh mục VN ngoại tuyến).
  - **Checklist 4 việc hàng ngày (`DailyCareLog` & `CareTaskType`):** Theo dõi hoàn thành theo từng ngày (`watering`, `fertilizing`, `pestControl`, `phEcCheck`), đồng bộ trực tiếp với Trợ lý AI và Lịch bón phân co giãn 14 ngày.
  - **Thời tiết Thực địa GPS:** Tự động cập nhật nhiệt độ, độ ẩm, tốc độ gió, xác suất mưa, Cửa sổ phun thuốc (`sprayWindow`) và Nguy cơ nấm bệnh (`fungalRisk`) theo đúng tọa độ tâm của lô đất đang chọn qua Open-Meteo.

---

### 3.2. Phân hệ 2: Lõi Toán học Dinh dưỡng Vận tải Tối ưu (Optimal Transport)
- **Đường dẫn mã nguồn chính:**
  - `lib/domain/usecases/calculate_farm_nutrition_usecase.dart`
  - `lib/domain/algorithms/bio_loss/bio_loss_calculator.dart`
  - `lib/domain/algorithms/barycenter/single_barycenter_solver.dart`
  - `lib/domain/algorithms/nelder_mead/nelder_mead_solver.dart`
  - `lib/domain/algorithms/wasserstein_kmeans/wasserstein_kmeans_solver.dart`
  - `lib/domain/algorithms/hydraulic_scheduler/hydraulic_scheduler.dart`
  - `lib/domain/entities/{crop_bed,time_block_config,climate_condition,optimization_result}.dart`
  - `lib/core/constants/agronomy_constants.dart`
  - `lib/presentation/state/farm_nutrition_controller.dart`
- **Quy trình 4 bước toán học thuần Dart (< 1 ms, 100% deterministic):**
  1. **Tầng 1 — Hiệu chỉnh Trọng số Vi khí hậu & 4 Khối giờ sinh học (`BioLossCalculator` & `TimeBlockConfig`):**
     - Hỗ trợ 2 chế độ chu kỳ: Đơn kỳ hàng ngày (`blockIndex = 0`) và **4 Khối giờ sinh học**: Khối 1 Sáng sớm (`06:00–08:00`, $k_1=6$), Khối 2 Trưa nắng gắt (`10:00–14:00`, $k_2=15$ chống cháy rễ cực đoan), Khối 3 Chiều mát (`15:00–17:00`, $k_3=5$ tăng tích lũy $w_{\text{low}}=2.5$), Khối 4 Ban đêm (`Sau 18:00`, đưa $(w_{\text{low}}, w_{\text{high}})=(0,0)$ ngắt van xả ống chống thối rễ).
     - Hiệu chỉnh khí hậu thực địa: Nắng gắt ($K_{\text{sunny}} = 2.0$), Mưa lớn ($K_{\text{rainy}} = 1.8$), luôn cưỡng chế ràng buộc biên $w_{\text{high},t} \ge \max(5, k_t) \cdot w_{\text{low},t}$.
     - Hàm khoảng cách sinh học bất đối xứng $D_{\text{bio}} = L_x(\text{pH}) + L_y(\text{EC})$ tích hợp hệ số nhạy cảm rễ $s_i$ và hệ số phạt chuyên gia chống bó rễ pH cao.
  2. **Bộ giải Đơn tâm & Kiểm chứng Nelder-Mead 2D (`SingleBarycenterSolver` & `NelderMeadSolver`):**
     - Giải chính xác $\text{pH}^*$ bằng trung bình trọng số hoặc **Golden-Section Search** (50 vòng lặp khi có phạt pH bất đối xứng) và $\text{EC}^*$ bằng **Phân vị mẫu an toàn $\tau_t = \frac{w_{\text{low},t}}{w_{\text{low},t}+w_{\text{high},t}}$**.
     - Song song chạy thuật toán tìm cực tiểu phi đạo hàm **Nelder-Mead Simplex 2D** (tối đa 250 vòng lặp, sai số $10^{-6}$, lưu quỹ đạo tam giác đơn hình để trực quan hóa trên biểu đồ 2D) và đối chiếu trực tiếp số luống bị cháy rễ nếu dùng Trung bình cộng Euclidean.
  3. **Tầng 2 — Đa tâm Động Wasserstein K-Means (`WassersteinKMeansSolver`):**
     - Tự động kiểm tra ngưỡng phân hóa sinh học (`maxSpreadThresholdEc`, `maxBioLossThreshold`) để kích hoạt tách cụm động $M_t = 2..3$ (hoặc người dùng tùy chọn thủ công), tối ưu từng tâm cụm bằng Wasserstein Barycenter và sắp xếp hàng đợi theo chiều nồng độ tăng dần $y_{1,t}^* \le y_{2,t}^* \le \dots \le y_{M_t,t}^*$.
  4. **Hàng đợi Thủy lực, Bơm bù Vi phân & Tiết kiệm 5 Chi phí (`HydraulicScheduler`):**
     - Mô phỏng **Bể phối trộn trung tâm 100** (mặc định `500 L`), **Bể nước lọc 102** (`pH 7.0, EC 0.10`), **4 Bể gốc A/B/C/D (`103–106`)** qua **4 Van định lượng `107–110`** (lưu lượng `25 mL/s`) và cụm van phân phối `113`.
     - Tính chính xác lượng bơm bù vi phân $(\Delta x, \Delta y)$ tận dụng 100% dung dịch nền tồn lưu khi chuyển từ cụm loãng sang cụm đặc (tiết kiệm 100% nước xả trung gian), đồng thời định lượng **5 loại chi phí tiết kiệm** so với $4 \times N$ chu kỳ truyền thống: Điện năng (`Wh`), Nước sạch (`L`), Dinh dưỡng A+B (`mL`), Acid (`mL`) và Bazơ (`mL`).

---

### 3.3. Phân hệ 3: Bộ 3 Công cụ Chăm sóc Dinh dưỡng Nâng cao (MỚI HOÀN THIỆN)

Đây là phân hệ giá trị cao vừa được thiết kế, hiện thực hóa và tích hợp khép kín vào toàn bộ ứng dụng (Tab 0 Trang trại, Công cụ Tính NPK & pH/EC, Trợ lý AI Local-First 0đ + Gemini `open_app_screen`, và liên kết chéo dữ liệu thực địa):

#### A. Công cụ 1 — Quy đổi & Thay thế Phân bón Sẵn có Tại nhà (`fertilizer_sub`)
- **Mã nguồn:** `lib/domain/services/fertilizer_substitution_service.dart`, `lib/presentation/screens/tools/fertilizer_substitution_screen.dart`, `test/fertilizer_substitution_test.dart`.
- **Bài toán giải quyết:** Khi khuyến cáo cần một định mức N–P₂O₅–K₂O cụ thể nhưng trong kho nhà nông chỉ có phân đơn (Ure, Super Lân, Kali đỏ/trắng, DAP) hoặc bao NPK phổ thông (16-16-8, 20-20-15, 30-10-10), người dân không thể tự giải hệ phương trình để cân đúng liều lượng.
- **Thuật toán & Tính năng:**
  - **Bộ giải NNLS (Non-Negative Least Squares) thuần Dart 0đ:** Sử dụng **Projected Coordinate Descent** (tối đa `800` vòng lặp, hội tụ KKT `1e-8`, đảm bảo tuyệt đối khối lượng $\ge 0$) kết hợp chiếu đơn hình Euclidean (**FISTA** tối đa `500` vòng lặp) khi có giới hạn tổng khối lượng an toàn `maxTotalGrams`.
  - **Danh mục phong phú:** 10 loại phân bón phổ thông VN (`standardHomeFertilizers`: Ure 46-0-0, Super Lân 0-16-0, Kali đỏ KCl 0-0-60, Kali trắng SOP 0-0-50, DAP 18-46-0, NPK 16-16-8, NPK 20-20-15, NPK 30-10-10, MKP 0-52-34, KNO₃ 13-0-46), tự động chuyển đổi 12 `MarketFertilizer` trong thư viện, 4 bộ chọn nhanh (`quickPresets`) và cho phép người dùng **tự nhập công thức N-P-K% tùy chỉnh**.
  - **Đầu ra & An toàn nông học:** Khối lượng chính xác (g/kg) từng loại phân, độ khớp từng nguyên tố (`nMatchPct`, `pMatchPct`, `kMatchPct`, `overallAccuracyPct`), ước tính chi phí (VND), cảnh báo thiếu nguyên tố không thể đáp ứng, cảnh báo vượt liều > +20%, **cảnh báo Clo (KCl)** trên cây nhạy cảm (dâu tây, khoai tây...), và nút **Kiểm tra tương kỵ bồn pha (`onOpenTankMix`)** chuyển thẳng danh sách phân vừa tính sang Công cụ 2.

#### B. Công cụ 2 — Kiểm tra Tương kỵ khi Pha chung Phân bón & Tách Bồn A/B (`tank_mix`)
- **Mã nguồn:** `lib/domain/services/tank_mix_compatibility_service.dart`, `lib/presentation/screens/tools/tank_mix_checker_screen.dart`, `test/tank_mix_compatibility_test.dart`.
- **Bài toán giải quyết:** Pha nhầm các gốc hóa học kỵ nhau (như Canxi Nitrat với Sunfat/Photphat/NPK chứa Lân, hoặc Vôi với Đạm Amoni/Axit) tạo kết tủa thạch cao ($\text{CaSO}_4$), canxi photphat ($\text{Ca}_3(\text{PO}_4)_2$) gây **tắc nghẽn toàn bộ hệ thống béc tưới nhỏ giọt** và mất tác dụng phân bón.
- **Thuật toán & Tính năng:**
  - **Hệ tri thức hóa học nông nghiệp 0đ:** Bao phủ **16 loại phân bón / chế phẩm** chia thành **12 nhóm hóa học** (`MixChemicalGroup`: `calciumNitrate`, `sulfate`, `phosphate`, `npkCompound`, `urea`, `potassiumNitrate`, `potassiumChloride`, `acidPhosphoric`, `acidNitric`, `chelateMicro`, `organicHumic`, `limeAlkaline`) và 5 kịch bản mẫu nhanh (`presetScenarios`).
  - **Phân tích từng cặp & Phán quyết 3 cấp:** Đánh giá mọi cặp $(A, B)$ theo 3 mức (`compatible` An toàn / `caution` Thận trọng / `incompatible` Tương kỵ) kèm giải thích phản ứng hóa học tiếng Việt dễ hiểu.
  - **Tự động tách Bồn A / Bồn B & Thứ tự hòa tan:** Tự động phân tách chế phẩm sang **Bồn A (nhóm Canxi & Kali Nitrat)**, **Bồn B (nhóm Lân, Sunfat, Magie, Vi lượng)** hoặc **Bón riêng** (nhóm Vôi/kiềm mạnh) gắn trực tiếp với sơ đồ Bồn 100 / Van `107–113`, đồng thời sắp xếp **thứ tự hòa tan chuẩn** (`dissolutionPriority`: Axit loãng → muối khó tan → muối dễ tan → Ure thu nhiệt → Chelate EDTA → Humic/Amino).
  - **Tương thích chéo liền mạch (`mapMarketFertilizerIds`):** Tự động ánh xạ ID từ cả Thư viện phân bón VN và Công cụ Quy đổi phân bón tại nhà.

#### C. Công cụ 3 — Lịch Bón phân Tự Co giãn 14 ngày theo Thời tiết & Sự cố Quá liều (`feeding_calendar`)
- **Mã nguồn:** `lib/domain/services/adaptive_feeding_schedule_service.dart`, `lib/presentation/screens/tools/adaptive_feeding_calendar_screen.dart`, `test/adaptive_feeding_schedule_test.dart`.
- **Bài toán giải quyết:** Lịch bón cố định trên giấy dễ gây rửa trôi phân khi gặp mưa lớn, cháy rễ khi nắng gắt > 35°C, và đặc biệt nguy hiểm nếu tiếp tục bón theo lịch cũ khi vườn vừa gặp sự cố bón quá liều.
- **Thuật toán & Tính năng:**
  - **Liên kết sống với Trợ lý AI (`parseActivePauseFromPlot`):** Tự động phân tích cú pháp thẻ cảnh báo do `NutritionDeviationEngine.applyDeviationIncident` ghi vào `bed.notes` (ví dụ `⚠️ [26/12 • Bón quá liều / Sốc phân (Cao) • Ngưng bón 5 ngày] ...`), tự tính số ngày tạm ngưng còn lại theo thời gian thực (có xử lý chuyển giao năm), dịch chuyển toàn bộ đợt bón ra sau cửa sổ ngưng bón và **tự động chèn sự kiện Tưới xả phục hồi (`flushRecovery`) & Đo kiểm pH/EC (`phEcCheck`)**.
  - **Tự co giãn theo Thời tiết thực địa & Mô phỏng nhanh:**
    - Mưa lớn (xác suất mưa $\ge 70\%$ hoặc trạng thái mưa/dông): Tự động **dời ngày bón thúc** (`deferredRain`) tránh rửa trôi.
    - Nắng gắt ($\ge 35^\circ\text{C}$ hoặc `extremeSunny`): Tự động **điều chỉnh khung giờ bón** về Khối 1 (`05:30–08:30`) / Khối 3 (`16:00–17:30`) kèm khuyến nghị **pha loãng EC 10–15%**.
    - Cung cấp 4 chip mô phỏng trực quan trên UI (`Thực tế hiện tại`, `Giả lập mưa to >80%`, `Giả lập nắng 37°C`, `+3 ngày tạm ngưng quá liều`) để nông dân kiểm chứng cơ chế co giãn tức thì.
  - **Đồng bộ Checklist một chạm & Liên kết chéo:** Cho phép đánh dấu hoàn thành nhiệm vụ `fertilizing` hoặc `phEcCheck` trong ngày trực tiếp lên `FarmPlotController`, đồng thời có nút nhảy thẳng sang **Quy đổi phân bón** (`onOpenSubstitution`) hoặc **Trợ lý AI** (`onOpenAiTab`).

---

### 3.4. Phân hệ 4: Trợ lý AI Nông học & Quản lý Lệch Chu trình Dinh dưỡng
- **Đường dẫn mã nguồn chính:**
  - `lib/domain/services/agri_ai_agent_service.dart`
  - `lib/domain/services/nutrition_deviation_engine.dart`
  - `lib/presentation/screens/tabs/ai_agent_tab.dart`
  - `lib/core/utils/voice_assistant_helper.dart`
  - `backend/services/gemini_service.py`
- **Kiến trúc Hybrid Local-First 3 tầng tối ưu Quota sinh viên 0đ:**
  - **Tầng 1 — Local-First Router (0đ, 0 API Call):** Tự động nhận diện và thực thi ngay trên máy các lệnh nông nghiệp phổ biến: đánh dấu Checklist 4 việc (*"nay tưới rồi"*, *"mới bón phân xong"*), chuyển chế độ canh tác, chuyển khối giờ 1..4, chọn lô đất, mở toàn bộ **13 màn hình** (bao gồm 3 công cụ mới: `"quy đổi phân ở nhà"`, `"kiểm tra tương kỵ"`, `"lịch bón phân"`), và trả lời các câu hỏi tóm tắt vườn từ `AiFarmReport`.
  - **Tầng 2 — Gemini 2-Tier + Cache + 9 Function Tools:**
    - Chạy mượt ở cả 2 chế độ: **Dev/Backend** (`POST /api/v1/ai/chat`) và **Standalone trên điện thoại** (tự động bỏ qua `127.0.0.1:8080` khi có `--dart-define=GEMINI_API_KEY`, gọi trực tiếp Gemini REST API).
    - Tự động chuyển tầng mô hình: ưu tiên **`gemini-4-hydrogen`**, nếu gặp `429/503/404` hoặc lỗi phản hồi lập tức chuyển sang **`gemini-3.5-flash-lite`** (`usedFallbackModel: true`).
    - Tiết kiệm token tối đa: giới hạn 6 lượt lịch sử gần nhất (cắt gọn 320 ký tự/lượt), cắt bỏ trường rỗng trong `appContext`, nhiệt độ `0.3`, và **RAM TTL Cache 300 giây (tối đa 128 mục)** theo khóa SHA-256 của tin nhắn + ngữ cảnh vườn.
    - **9 Function Calling Tools** đồng bộ 100% giữa Flutter và Backend: `toggle_care_task`, `add_or_update_bed`, `add_intercrop_to_bed`, `switch_cultivation_mode`, `switch_time_block`, `select_farm_plot`, `request_delete_plot_or_bed` (có hộp thoại xác nhận an toàn), `open_app_screen` (**13 `screen_id`**), và **`log_nutrition_deviation`** (ghi sự cố vào `bed.notes`, đặt lại nhắc đo pH/EC, kèm nút **Hoàn tác — Undo**).
  - **Tầng 3 — Bộ máy Quản lý Độ lệch Dinh dưỡng Offline 0đ (`NutritionDeviationEngine`):**
    - Hỗ trợ đầy đủ **5 nhánh lệch kịch bản**: `overdose` (bón quá liều/sốc phân — tính sẵn % vượt định mức kỳ bón & cả giai đoạn, nguyên tố vượt đỉnh, số ngày ngưng bón), `underdose` (thiếu phân / mưa lớn rửa trôi — chia nhỏ 2 đợt bù 50%+50%), `missed_schedule` (quên bón — áp dụng nguyên tắc cứng **cấm bón gộp đôi liều**), `wrong_timing` (bón sai Khối 2 trưa nắng / Khối 4 ban đêm / lúc mưa), và `ph_ec_imbalance` (so sánh pH/EC thực đo với $\text{pH}^*, \text{EC}^*$).
    - **Giọng nói Tiếng Việt thông minh (`VoiceAssistantHelper`):** Nhận diện giọng nói `vi_VN`, bộ sửa lỗi ASR chuyên biệt cho nông nghiệp (*"tươi rồi" → "tưới rồi"*, *"bóng phân" → "bón phân"*, *"xem canh" → "xen canh"*, *"râu tây" → "dâu tây"*), và đọc phản hồi thành tiếng TTS `vi-VN` tốc độ `0.48`.

---

### 3.5. Phân hệ 5: Bộ Công cụ Tính toán & Hỗ trợ Thực địa
- **Đường dẫn mã nguồn chính:**
  - `lib/presentation/screens/tools/nutrition_calculator_screen.dart` & `lib/presentation/widgets/charts/nutrition_2d_chart.dart`
  - `lib/presentation/screens/tools/dosage_sprayer_calculator_screen.dart`
  - `lib/presentation/screens/tools/farm_economics_calculator_screen.dart`
  - `lib/presentation/screens/tools/symptom_checker_screen.dart`
- **Chức năng chi tiết:**
  - **Tính Phân bón NPK & Pha tưới pH/EC (`NutritionCalculatorScreen`):** Hai tab chuyển đổi tức thì giữa tính tổng NPK nguyên chất & quy đổi ra 12 phân thương phẩm VN và tính pha tưới chung pH/EC theo Optimal Transport kèm **Biểu đồ 2D $(\text{pH}, \text{EC})$ (`Nutrition2DChart`)** vẽ điểm luống cây, tâm tối ưu $(x^*, y^*)$, tâm Euclidean và quỹ đạo Nelder-Mead; tích hợp lối tắt truyền thẳng tổng N/P/K sang **Quy đổi phân tại nhà** và **Kiểm tra tương kỵ bồn pha**.
  - **Tính Liều lượng & Chia Bình phun (`DosageSprayerCalculatorScreen`):** Hỗ trợ nhập theo số lượng cây hoặc 5 đơn vị diện tích quen thuộc tại Việt Nam (**Hecta**, **Mẫu Bắc Bộ `3.600 m²`**, **Mẫu Trung Bộ `5.000 m²`**, **Mẫu Nam Bộ `10.000 m²`**, **Acre `4.047 m²`**), 4 đơn vị liều lượng (`ml/ha`, `g/ha`, `ml/ac`, `g/ac`), tự chia số bình phun (8L, 16L, 18L, 20L, 25L, 200L) và liều chính xác trên mỗi bình.
  - **Tính Kinh tế Mùa vụ (`FarmEconomicsCalculatorScreen`):** 4 bài toán tài chính nông hộ (**Sản lượng cần đạt**, **Ngân sách tối đa**, **Lợi nhuận ước tính**, **Giá hòa vốn**) theo 5 đơn vị sản lượng (`kg`, `tá`, `tạ`, `kiện`, `tấn`), tự động lưu 20 kết quả tính toán gần nhất.
  - **Chẩn đoán Triệu chứng (`SymptomCheckerScreen`):** Chọn Cây trồng → Bộ phận bị hại (`Lá`, `Thân`, `Quả`, `Rễ`, `Hoa`) → Thẻ triệu chứng & mô tả tự do → Chấm điểm đa tiêu chí trả Top-3 sâu bệnh khớp nhất kèm độ tin cậy và phác đồ xử lý sinh học/hóa học/phòng ngừa.

---

### 3.6. Phân hệ 6: Thư viện Nông học, Mẹo Canh tác, Tin tức & Cộng đồng
- **Đường dẫn mã nguồn chính:**
  - `lib/presentation/screens/tabs/{library_tab,community_tab,profile_tab}.dart`
  - `lib/presentation/screens/details/crop_detail_screen.dart`
  - `lib/presentation/screens/tools/{cultivation_tips_screen,news_screen}.dart`
  - `assets/presets/{crops,diseases,fertilizers,tips,news}_library.json`
- **Nội dung & dữ liệu chuẩn hóa:**
  - **Thư viện Cây trồng & Sâu bệnh (`LibraryTab` & `CropDetailScreen`):** **25 loại cây trồng** (4 nhóm: Rau ăn lá, Cây ăn quả, Củ & Gia vị, Lương thực & Khác) × **4 giai đoạn sinh trưởng** = **100 bản ghi định mức** + **40 sâu bệnh chuẩn mã EPPO** (5 tác nhân: Vi khuẩn, Nấm hại, Virus, Côn trùng, Dinh dưỡng). Hỗ trợ tìm kiếm tiếng Việt không dấu (`normalizeVietnamese`), đánh dấu lưu ngoại tuyến, sơ đồ mật độ trồng và liên kết cây đồng hành/luân canh.
  - **Mẹo Canh tác (`CultivationTipsScreen`):** 12 mẹo chuẩn hóa kết hợp 9 chủ đề nhóm theo 3 pha canh tác và **lộ trình chăm sóc theo từng tuần** gắn bệnh hại thường gặp.
  - **Tin tức Nông vụ (`NewsScreen` & `NewsDetailScreen`):** 12 bài viết phân loại theo 4 chuyên mục (*Giá nông sản*, *Kỹ thuật mới*, *Cảnh báo dịch hại*, *Thời tiết mùa vụ*), hỗ trợ tìm kiếm và lưu đọc lại.
  - **Cộng đồng & Hồ sơ Cá nhân (`CommunityTab`, `ProfileTab`):** Diễn đàn hỏi đáp nông dân có huy hiệu xác thực chuyên gia BVTV (`isVerifiedExpert`), đăng bài kèm ảnh, bình luận, lượt thích; Trang cá nhân tổng hợp trạng thái kết nối trực tuyến/ngoại tuyến, cây theo dõi, công thức pH/EC đã lưu và lịch sử chẩn đoán/tính toán.

---

### 3.7. Phân hệ 7: Hạ tầng Backend API, Cơ sở Dữ liệu, Lưu trữ & Kiểm thử
- **Đường dẫn mã nguồn chính:**
  - `backend/{server.py,db.py,README.md,.env.example}`
  - `backend/services/{gemini_service.py,weather_service.py,maps_service.py,diagnosis_service.py}`
  - `supabase/migrations/{001_initial_schema.sql,002_seed_open_agri_data.sql}`
  - `docs/api/openapi.yaml`, `docs/MO_TA_TO_CHUC_DATABASE_VA_ERD.docx`
  - `test/*.dart` (9 file), `backend/tests/test_api.py`
- **Kiến trúc dữ liệu & API:**
  - **REST API `/api/v1` (25+ endpoints):** Bao phủ đầy đủ nhóm Health (`/health`), Thư viện (`/library/sync`, `/crops`, `/diseases`, `/fertilizers`, `/tips`, `/news`), Thời tiết (`/weather/advisory`), Bản đồ (`/maps/search`, `/maps/reverse`), AI (`/ai/chat`), Chẩn đoán (`/diagnose/symptoms`, `/diagnose/image`, `/diagnose/history`), Tài khoản & Dữ liệu cá nhân (`/auth/register`, `/auth/login`, `/me/profile`, `/me/crops`, `/me/bookmarks`, `/nutrition/recipes`), và Cộng đồng (`/community/posts`, `.../comments`, `.../like`).
  - **Cơ sở dữ liệu 14 bảng chuẩn hóa (SQLite & PostgreSQL Supabase):**
    - *6 bảng danh mục gốc:* `crops`, `crop_stages`, `diseases`, `crop_diseases`, `cultivation_tips`, `market_fertilizers`.
    - *5 bảng dữ liệu nông hộ:* `users_profiles`, `user_crops`, `diagnosis_records`, `nutrition_recipes`, `user_bookmarks`.
    - *3 bảng cộng đồng:* `community_posts`, `community_comments`, `community_likes`.
    - Kèm **14 chỉ mục tối ưu** (B-Tree & GIN trên mảng PostgreSQL) và **Row Level Security (RLS)** kích hoạt trên 12 bảng trong `001_initial_schema.sql`.
  - **Lưu trữ Offline trên Client:** 9 khóa `SharedPreferences` (`mam_xanh_farm_plots_v1`, `agro_tracked_crops_v1`, `agro_bookmarked_diseases_v1`, `agro_diagnosis_history_v1`, `agro_saved_recipes_v1`, `agro_recent_calculations_v1`, `agro_community_posts_v1`, `agro_selected_city_v1`, `agro_bookmarked_news_v1`).
  - **Bảo mật & Kiểm thử:** `backend/.env` được gitignore tuyệt đối; xác thực mật khẩu băm `SHA-256` kèm salt + Bearer Token; toàn bộ hệ thống được bảo vệ bởi bộ kiểm thử tự động đạt **100% xanh**: `flutter analyze` (**0 vấn đề**), **9 file test Flutter** (`optimal_transport_test`, `farm_agent_test`, `fertilizer_substitution_test`, `tank_mix_compatibility_test`, `adaptive_feeding_schedule_test`, `calculators_and_history_test`, `community_images_test`, `news_feature_test`, `widget_test` — **62/62 bài kiểm thử đạt**) và bộ **Backend `unittest`** (`test_api.py` — **12/12 bài kiểm thử đạt**).

---

## 4. DANH MỤC CÁC TÍNH NĂNG MONG MUỐN CẬP NHẬT TRONG TƯƠNG LAI (ROADMAP 3 GIAI ĐOẠN)

Lộ trình phát triển được phân kỳ bài bản theo mức độ ưu tiên nông học, khả năng tận dụng mã nguồn sẵn có và yêu cầu hạ tầng/quota.

### 4.1. Giai đoạn 2 — Ngắn hạn (0–3 tháng): Hoàn thiện Chẩn đoán Hình ảnh & Độ chính xác Dinh dưỡng Thực địa

| STT | Tính năng dự kiến | Bài toán giải quyết | Giá trị mang lại | Phụ thuộc Quota / Hạ tầng |
| :-: | :--- | :--- | :--- | :--- |
| **2.1** | **Chẩn đoán bệnh qua ảnh thật bằng AI Vision** *(Gemini Vision / TFLite PlantVillage đối chiếu DB 40 bệnh)* | Hiện tại `POST /api/v1/diagnose/image` mới là khung API mock trả Top-3 bệnh theo mức độ nghiêm trọng của cây; chưa phân tích điểm ảnh thực tế. | Nông dân chụp trực tiếp lá/quả bệnh ngoài vườn, nhận định danh bệnh + độ tin cậy thực + phác đồ sinh học/hóa học chuẩn EPPO từ 40 bệnh có sẵn. | **Thấp–Trung bình:** TFLite PlantVillage chạy **0đ offline** trên thiết bị; Gemini Vision dùng làm tầng xác minh khi có mạng (tốn quota ảnh theo lượt). |
| **2.2** | **Sổ cái Dinh dưỡng Tích lũy cả vụ (Cumulative NPK Ledger)** | Hiện app tính định mức theo đợt/ngày nhưng chưa cộng dồn toàn bộ lượng N–P₂O₅–K₂O thực tế đã bón từ ngày xuống giống tới thu hoạch cho từng luống. | Tránh bón thừa tích lũy cuối vụ (đặc biệt thừa Đạm gây nứt quả, giảm độ Brix, dư lượng nitrat); cảnh báo tỷ lệ đạt tiến độ dinh dưỡng cả vụ. | **0đ (Thuần Dart + Local Storage):** Tận dụng trực tiếp `FarmPlotBed`, `DailyCareLog` và `FertilizerSubstitutionService`. |
| **2.3** | **Hiệu chỉnh nước nguồn & Tính lượng nước rửa mặn chuẩn FAO-29** | `AgronomyConstants` hiện mặc định nước lọc `pH 7.0, EC 0.10 mS/cm`; thực tế nước giếng khoan/sông ở ĐBSCL, miền Trung thường bị phèn hoặc nhiễm mặn (`EC 0.6–2.0`). | Trừ tự động EC nền của nước nguồn vào công thức pha bồn 100 và tính chính xác hệ số rửa mặn ($LF$) chuẩn **FAO Irrigation & Drainage Paper 29** để bảo vệ bộ rễ. | **0đ (Thuần Dart):** Mở rộng trực tiếp vào `HydraulicScheduler` và `NutritionCalculatorScreen`. |
| **2.4** | **Phân biệt Đói/Thừa chất (Đa–Trung–Vi lượng) tránh nhầm bệnh nấm** | Nông dân rất dễ nhầm triệu chứng vàng lá gân xanh (thiếu Fe/Mg), cháy mép lá (thiếu K/cháy muối), thối đít quả (thiếu Ca) với bệnh nấm/vi khuẩn rồi phun sai thuốc BVTV. | Bộ cây quyết định chẩn đoán dinh dưỡng (Lá già vs Lá non, đối xứng vs đốm loang) giúp tiết kiệm chi phí thuốc BVTV và xử lý đúng gốc rễ pH/vi lượng. | **0đ (Thuần Dart):** Tích hợp thành nhánh chéo giữa `SymptomCheckerScreen` và `NutritionDeviationEngine`. |

---

### 4.2. Giai đoạn 3 — Trung hạn (3–6 tháng): Tự động hóa Vận hành Trang trại & Đồng bộ Cloud Đa thiết bị

| STT | Tính năng dự kiến | Bài toán giải quyết | Giá trị mang lại | Phụ thuộc Quota / Hạ tầng |
| :-: | :--- | :--- | :--- | :--- |
| **3.1** | **Kho phân bón cá nhân & Tự động trừ tồn kho gắn Tính Kinh tế** | Nông dân phải chọn lại danh sách phân có sẵn ở nhà mỗi lần quy đổi và tự nhập tay chi phí vật tư vào công cụ Tính Kinh tế mùa vụ. | Tự động trừ tồn kho khi đánh dấu hoàn thành `fertilizing` trên Lịch bón 14N, cảnh báo sắp hết phân, và tự động tổng hợp chi phí đầu vào vào `FarmEconomicsCalculatorScreen`. | **0đ (Local + SQLite):** Mở rộng thêm bảng `user_fertilizer_inventory` và đồng bộ với `FertilizerSubstitutionService`. |
| **3.2** | **Cộng/trừ dinh dưỡng tự động cho Luân canh họ Đậu & Xen canh nâng cao** | Chế độ `rotation` và `intercropping` hiện dừng ở mức cảnh báo tương thích cơ bản; chưa định lượng lượng Đạm cố định sinh học từ cây họ Đậu hay cạnh tranh tầng rễ. | Tự động giảm 20–30% định mức Đạm vụ sau khi luân canh cây họ Đậu và tối ưu chia sẻ dinh dưỡng/nước giữa cây tầng cao–tầng thấp trong xen canh. | **0đ (Thuần Dart):** Bổ sung ma trận hệ số cộng sinh vào dữ liệu 25 cây trồng. |
| **3.3** | **Tổng kết "Bác sĩ Dinh dưỡng" cuối tuần (Weekly Digest Cache)** | Người dùng xem từng sự cố rời rạc theo ngày, chưa có bức tranh tổng quan sức khỏe dinh dưỡng cả tuần của từng lô đất. | Tự động tổng hợp báo cáo ngắn cuối tuần: tỷ lệ hoàn thành Checklist, số sự cố lệch dinh dưỡng, biến động thời tiết và khuyến nghị trọng tâm tuần tới. | **Rất thấp (Quota 0đ):** Gọi Gemini tối đa **1 lần/tuần/lô đất** và lưu cache 7 ngày, có mẫu tổng kết offline dự phòng. |
| **3.4** | **Đồng bộ dữ liệu Cloud đa thiết bị (Supabase Auth + RLS + Offline-First Sync Queue)** | Hiện dữ liệu `FarmPlot` và lịch sử cá nhân lưu chủ yếu trên `SharedPreferences` cục bộ; đổi điện thoại hoặc nhiều thành viên cùng quản lý 1 vườn chưa đồng bộ thời gian thực. | Đăng nhập tài khoản nông hộ qua Supabase Auth, đồng bộ hai chiều bảo mật tuyệt đối theo chính sách RLS (12+ bảng đã có sẵn migration SQL) với hàng đợi đồng bộ khi mất mạng. | **Hạ tầng Cloud miễn phí:** Supabase Free Tier (PostgreSQL 500MB + Auth) kết hợp hàng đợi Sync cục bộ. |
| **3.5** | **Thông báo đẩy (Push Notification) nhắc lịch bón & cảnh báo thời tiết cực đoan** | Nông dân cần chủ động mở app mới thấy lịch bón bị dời do mưa hoặc cảnh báo nắng gắt 37°C. | Gửi thông báo tự động trước Khối 1 (`05:30`) / Khối 3 (`15:30`), nhắc đo lại pH/EC sau khi hết cửa sổ tạm ngưng quá liều và cảnh báo dông/mưa lớn. | **Thấp:** Local Notifications (`flutter_local_notifications`) chạy 0đ trên máy + Firebase Cloud Messaging (FCM miễn phí) cho cảnh báo nền. |

---

### 4.3. Giai đoạn 4 — Dài hạn (6–12+ tháng): Nông nghiệp Chính xác IoT, Vệ tinh & Hệ sinh thái Vật tư

| STT | Tính năng dự kiến | Bài toán giải quyết | Giá trị mang lại | Phụ thuộc Quota / Hạ tầng |
| :-: | :--- | :--- | :--- | :--- |
| **4.1** | **Kết nối Cảm biến IoT thực địa (pH, EC, độ ẩm đất, nhiệt độ qua MQTT/BLE)** | Hiện các thông số pH/EC thực tế và vi khí hậu phụ thuộc người dùng nhập tay hoặc dự báo vùng rộng Open-Meteo. | Đọc dữ liệu cảm biến trực tiếp tại từng luống `117_1..117_N` theo thời gian thực, tự động phát hiện `ph_ec_imbalance` và kích hoạt `BioLossCalculator` chính xác tới từng phút. | **Phần cứng & Hạ tầng IoT:** ESP32/PLC + đầu dò pH/EC công nghiệp + MQTT Broker / BLE Gateway. |
| **4.2** | **Điều khiển tự động Van định lượng thật cho Bồn 100 & Bồn A/B (`107–113`)** | Hiện `HydraulicScheduler` mới dừng ở mức tính toán & mô phỏng thời gian mở van (`valve107OpenSeconds..110`) và sơ đồ tách Bồn A/B. | Khép kín hoàn toàn vòng điều khiển tự động (Closed-Loop Fertigation): app gửi lệnh mở van chính xác tới bộ điều khiển trung tâm thực hiện bơm bù vi phân không xả nước. | **Phần cứng điều khiển:** Hệ thống bơm châm phân Venturi/định lượng, van điện từ 24V, cơ chế an toàn (watchdog/ngắt khẩn cấp). |
| **4.3** | **Bản đồ vệ tinh NDVI theo dõi sinh trưởng từng lô đất** | Bản đồ `MapAreaPickerScreen` hiện dùng ảnh nền ArcGIS/OSM tĩnh để đo diện tích, chưa đo được sức khỏe sinh khối tán lá từ xa. | Tích hợp ảnh vệ tinh đa phổ **Sentinel-2** tính chỉ số thực vật **NDVI/NDRE** phủ lên đúng đa giác `FarmPlot.polygon`, phát hiện sớm vùng ruộng suy dinh dưỡng hoặc ngập úng. | **API Vệ tinh & Xử lý ảnh:** Sentinel Hub / Google Earth Engine (Free tier nghiên cứu hoặc quota theo diện tích ha). |
| **4.4** | **Mở rộng dữ liệu vùng miền & Kết nối đại lý vật tư nông nghiệp Việt Nam** | Danh mục hiện có 25 cây trồng và 12 phân bón thương hiệu tiêu biểu; giá phân bón đang là khoảng giá tham khảo tĩnh. | Mở rộng lên 60+ cây ăn trái/công nghiệp chủ lực vùng miền (sầu riêng, cà phê, hồ tiêu, lúa...), cập nhật giá phân bón theo tỉnh và kết nối đặt mua/tư vấn đại lý uy tín. | **Hệ sinh thái & Đối tác:** CMS quản trị danh mục, API giá nông sản/vật tư và cơ chế kiểm duyệt đối tác. |

---

### 4.4. Ma trận So sánh Trạng thái Toàn bộ Hệ thống (Đã có / Đang mở rộng / Tương lai)

Bảng tổng hợp dưới đây được thiết kế gọn chuẩn để trích xuất trực tiếp vào **Báo cáo đồ án** hoặc **Slide bảo vệ trước hội đồng**:

| Nhóm Năng lực | Tính năng / Module cụ thể | Đã có (v2.0) | Đang mở rộng / Nền sẵn | Tương lai (GĐ 2–4) | Ghi chú kỹ thuật & Đối chiếu mã nguồn |
| :--- | :--- | :-: | :-: | :-: | :--- |
| **Quản lý Vườn & Bản đồ** | Đa lô đất, Đơn/Xen/Luân canh, 3D Isometric, Đo đa giác OSM/ArcGIS, Checklist 4 việc | ✅ | | | Hoàn chỉnh trong `farm_management_tab.dart`, `map_area_picker_screen.dart` |
| **Thời tiết Nông nghiệp** | Open-Meteo theo GPS, Spray Window, Nguy cơ nấm, Ánh xạ 3 kịch bản khí hậu OT | ✅ | | | `weather_service.py` + `agro_api_client.dart` (0đ, cache 15 phút) |
| **Lõi Toán học OT** | $D_{\text{bio}}$ bất đối xứng, Đơn tâm ($\tau_t$), Nelder-Mead 2D, Đa tâm Wasserstein K-Means, 4 Khối giờ | ✅ | | | 100% thuần Dart trong `lib/domain/algorithms/` + Unit test chuẩn Sáng chế |
| **Thủy lực Bồn 100** | Mô phỏng Bồn 100, Van `107–113`, Bơm bù vi phân $(\Delta x, \Delta y)$, Tiết kiệm 5 chi phí | ✅ | | | `hydraulic_scheduler.dart` (mô phỏng toán học đầy đủ) |
| **Dinh dưỡng Nâng cao (MỚI)** | Quy đổi phân tại nhà (NNLS) • Kiểm tra tương kỵ Bồn A/B • Lịch bón co giãn 14N | ✅ | | | 3 service + 3 màn hình + 3 bộ test mới, liên kết chéo & định tuyến AI 0đ |
| **Trợ lý AI Hybrid 0đ** | STT/TTS `vi_VN`, Local-First 0đ, Gemini 2-tier + Cache 300s, 9 Tools + Undo, 5 nhánh sự cố, APK Standalone | ✅ | | | `agri_ai_agent_service.dart`, `nutrition_deviation_engine.dart`, `gemini_service.py` |
| **Công cụ Thực địa** | Tính NPK 12 phân VN, Liều bình phun, Kinh tế 4 bài toán ROI, Biểu đồ 2D (pH, EC) | ✅ | | | 100% offline deterministic trong `lib/presentation/screens/tools/` |
| **Thư viện & Cộng đồng** | 25 cây (100 giai đoạn), 40 bệnh EPPO, 12 phân VN, 12 mẹo, 12 tin, Diễn đàn chuyên gia | ✅ | | | `assets/presets/*.json` đồng bộ SQLite 14 bảng & REST `/api/v1` |
| **Chẩn đoán Ảnh (AI Vision)** | Upload ảnh lá cây, phân loại bệnh thật bằng TFLite PlantVillage / Gemini Vision | | 🟡 | 🔵 | Hiện đã có API khung `POST /api/v1/diagnose/image` (mock theo mức độ); nâng cấp model thật ở **GĐ 2** |
| **Cloud Sync & Auth** | Supabase PostgreSQL 14 bảng + 14 Indexes + RLS đồng bộ đa thiết bị Offline-First | | 🟡 | 🔵 | Schema & RLS đã hoàn thiện (`supabase/migrations/`); nối Sync Queue & Supabase Auth ở **GĐ 3** |
| **Dinh dưỡng Chuyên sâu** | Sổ cái NPK cả vụ • Nước nguồn & rửa mặn FAO-29 • Phân biệt đói/thừa chất • Kho phân & Luân canh họ Đậu | | | 🔵 | Triển khai 0đ thuần Dart ở **GĐ 2 & GĐ 3** |
| **Thông báo & Báo cáo tuần** | Push Notification nhắc lịch bón/thời tiết • Tổng kết "Bác sĩ Dinh dưỡng" cuối tuần | | | 🔵 | Local Notification + FCM + Weekly Digest cache ở **GĐ 3** |
| **IoT & Vệ tinh Nông nghiệp** | Cảm biến pH/EC/ẩm đất MQTT/BLE • Điều khiển Van Bồn 100/A-B thật • Bản đồ NDVI Sentinel-2 | | | 🟣 | Kết nối phần cứng & ảnh vệ tinh đa phổ ở **GĐ 4** |

> **Ký hiệu:** ✅ Đã hoàn thiện & kiểm thử trong mã nguồn hiện tại | 🟡 Đã có kiến trúc nền / khung API sẵn sàng mở rộng | 🔵 Kế hoạch Giai đoạn 2–3 (Ngắn & Trung hạn) | 🟣 Tầm nhìn Giai đoạn 4 (Dài hạn IoT & Vệ tinh).
