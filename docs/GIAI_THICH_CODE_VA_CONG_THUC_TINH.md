# Giải Thích Kiến Trúc Code & Toàn Bộ Bộ Công Thức Tính Toán Trong AgroLib

Tài liệu này làm rõ cơ chế hoạt động thực tế trong mã nguồn của dự án **AgroLib** (`d:\App_trong_cay\Agriculture_App`): **ứng dụng gọi API ở bước nào, tự tính toán bằng công thức toán - nông học ở bước nào**, và giải thích chi tiết từng dòng công thức tương ứng với từng file code.

---

## 1. Trả lời cốt lõi: App gọi API để tính hay tự tính công thức chuẩn theo từng loại cây?

Ứng dụng được thiết kế theo kiến trúc **2 tầng độc lập (Offline-First + Deterministic Agronomy Engine)**:

1. **KHÔNG gọi API bên ngoài để "xin" kết quả phép tính:**
   - Toàn bộ 4 bộ công cụ tính toán (**Phân bón NPK theo cây**, **Pha tưới chung pH & EC theo Vận tải tối ưu**, **Liều lượng & Bình phun**, **4 bài toán Kinh tế mùa vụ**) đều được **lập trình bằng công thức toán học & nông học tường minh ngay trong mã nguồn Dart trên thiết bị** (`lib/domain/` và `lib/presentation/screens/tools/`).
   - Nhờ vậy, tốc độ tính đạt **< 1 mili-giây**, kết quả chính xác tuyệt đối 100% theo công thức và **hoạt động bình thường ngay cả khi nông dân ra vườn không có Internet**.

2. **Xuất công thức chuẩn xác riêng cho từng loại cây & từng giai đoạn từ Cơ sở dữ liệu nông học:**
   - Mỗi loại cây trong **25 loại cây trồng × 4 giai đoạn sinh trưởng (100 bản ghi giai đoạn)** đều có **bộ thông số sinh học riêng biệt** (chuẩn hóa từ *FAO EcoCrop* và *Khuyến nông Việt Nam*), bao gồm:
     - Định mức dinh dưỡng nguyên chất trên **1 cây** ở từng giai đoạn: `nGramPerPlant` ($\text{g N/cây}$), `pGramPerPlant` ($\text{g P}_2\text{O}_5\text{/cây}$), `kGramPerPlant` ($\text{g K}_2\text{O/cây}$), `organicGramPerPlant` ($\text{g hữu cơ/cây}$).
     - Ngưỡng mục tiêu tưới tiêu theo giai đoạn: `idealPh` ($x_i$), `idealEc` ($y_i$), hệ số nhạy cảm rễ `sensitivityFactor` ($s_i$), và hệ số phạt chống bó rễ pH cao `expertPhHighPenalty` ($\gamma_{\text{high},i}$).
   - Các thông số chuẩn theo cây này nằm sẵn trong `assets/presets/crops_library.json` + `assets/presets/fertilizers_library.json` (để chạy Offline) và đồng bộ đối xứng với Database 12 bảng qua **REST API nội bộ `/api/v1`**.

3. **Vậy REST API (`/api/v1` và Open-Meteo API) đảm nhiệm việc gì?**
   - `GET /api/v1/library/sync`, `GET /api/v1/crops`, `GET /api/v1/fertilizers`: Đồng bộ thông số chuẩn của 25 cây, 100 giai đoạn, 40 sâu bệnh và 12 loại phân bón thị trường Việt Nam từ Database (`backend/server.py` / Supabase PostgreSQL).
   - `GET /api/v1/weather/advisory` (kết nối **Open-Meteo API** thật): Lấy nhiệt độ, độ ẩm, tốc độ gió, xác suất mưa thực tế theo tỉnh/thành để cảnh báo cửa sổ phun thuốc & gợi ý kịch bản thời tiết.
   - `POST /api/v1/diagnose/symptoms`: Chấm điểm chẩn đoán bệnh theo triệu chứng và lưu lịch sử.
   - `POST /api/v1/nutrition/recipes`: Lưu trữ các công thức pha tưới mà người dùng đã tính lên Database.

```
┌─────────────────────────────────────────────────────────────────────────┐
│ TẦNG DỮ LIỆU CHUẨN THEO CÂY (Database SQL / REST API / JSON Offline)    │
│ • 25 Cây × 4 Giai đoạn = 100 định mức riêng (N, P₂O₅, K₂O, pH, EC, s_i) │
│ • 12 Phân bón thị trường VN (%N, %P₂O₅, %K₂O thực tế trên bao bì)       │
└───────────────────────────────────┬─────────────────────────────────────┘
                                    │ Nạp tham số chuẩn của cây đã chọn
                                    ▼
┌─────────────────────────────────────────────────────────────────────────┐
│ TẦNG CÔNG THỨC TÍNH TRỰC TIẾP TRÊN APP (100% Pure Dart - Không phụ thuộc│
│ mạng, không dùng số ngẫu nhiên)                                         │
│ 1. NPK & Phân bón VN  │ 2. Vận tải tối ưu (pH*, EC*)                    │
│ 3. Liều lượng & Bình  │ 4. Kinh tế mùa vụ (4 công cụ + Lưu 20 kết quả)  │
└─────────────────────────────────────────────────────────────────────────┘
```

---

## 2. Giải thích Chi tiết Nhóm 1: Công thức Tính Phân bón NPK theo Cây & Quy đổi Phân bón Thị trường VN

- **File sinh hệ số chuẩn cho 25 cây:** `scripts/generate_open_agri_dataset.py` (hàm `enrich_crops_and_diseases()`, dòng `2460–2521`) và dữ liệu xuất ra tại `assets/presets/crops_library.json`, `supabase/migrations/002_seed_open_agri_data.sql`.
- **File thực thi tính toán trên App:** `lib/presentation/screens/tools/nutrition_calculator_screen.dart` (hàm `_buildNpkAndMarketFertilizerSection` & `_estimateProductDose`, dòng `296–570`).

### 2.1. Cách xác định định mức NPK chuẩn cho từng loại cây và giai đoạn
Mỗi cây trồng $c \in \{1..25\}$ thuộc một nhóm sinh lý (`Rau ăn lá`, `Cây ăn quả`, `Củ & Gia vị`, `Lương thực & Khác`) kết hợp với **hệ số sinh khối riêng của chính cây đó (`scale_by_crop[c]`)** (ví dụ: Hành lá `0.35`, Xà lách `0.45`, Dâu tây `0.55`, Cà chua `1.50`, Dưa lưới `1.70`, Bắp cải `1.80`, Ngô ngọt `1.90`):

$$
n_{c,g} = n_{\text{nhóm},g}^{\text{base}} \times \text{scale}_c, \quad
p_{c,g} = p_{\text{nhóm},g}^{\text{base}} \times \text{scale}_c, \quad
k_{c,g} = k_{\text{nhóm},g}^{\text{base}} \times \text{scale}_c
$$

Trong đó $g \in \{\text{seedling (Cây con)}, \text{vegetative (Sinh trưởng)}, \text{flowering (Ra hoa/Đậu quả)}, \text{harvest (Nuôi quả/Thu hoạch)}\}$:
- **Giai đoạn Cây con:** Ưu tiên Lân ($P_2O_5$) kích rễ (ví dụ tỷ lệ `15-30-15` hoặc `16-16-8`).
- **Giai đoạn Sinh trưởng thân lá:** Ưu tiên Đạm ($N$) vươn chồi, mở tán (`20-20-15`, `30-10-10`, `46-0-0`).
- **Giai đoạn Ra hoa / Nuôi củ quả:** Giảm Đạm, đẩy cao Lân – Kali ($K_2O$) và Canxi-Bo (`13-13-21+TE`, `15-5-20`, `6-30-30`).

### 2.2. Công thức nhân theo Số lượng cây thực tế người dùng nhập
Khi người dùng chọn $K$ loại cây, mỗi loại cây thứ $i$ có số lượng $N_i$ cây (tăng giảm từng `+1 / -1` cây hoặc nhập số nguyên trực tiếp) và đang ở giai đoạn $g_i$:

$$
N_{\text{tổng}} = \sum_{i=1}^{K} N_i \cdot n_{i, g_i}, \qquad
P_{\text{tổng}} = \sum_{i=1}^{K} N_i \cdot p_{i, g_i}, \qquad
K_{\text{tổng}} = \sum_{i=1}^{K} N_i \cdot k_{i, g_i}
$$

$$
M_{\text{hữu cơ}} = \sum_{i=1}^{K} N_i \cdot \text{org}_{i, g_i}, \qquad
M_{\text{NPK nguyên chất}} = N_{\text{tổng}} + P_{\text{tổng}} + K_{\text{tổng}}
$$

### 2.3. Công thức quy đổi từ NPK nguyên chất sang Khối lượng Phân bón thương mại tại Việt Nam
Trong `assets/presets/fertilizers_library.json` có 12 sản phẩm phân bón phổ biến tại Việt Nam (Bình Điền Đầu Trâu, Đạm Phú Mỹ, NPK Phú Mỹ, YaraMila Winner, YaraLiva Calcinit, Đầu Trâu MK 501/701/901, Hữu cơ Sông Gianh, Quế Lâm...) kèm hàm lượng phần trăm thực tế trên bao bì (`nPct`, `pPct`, `kPct`). Hàm `_estimateProductDose()` quy đổi ra lượng phân thương phẩm cần mua/bón:

- **Với Phân NPK / Đơn bón gốc** (tổng hàm lượng dinh dưỡng $S_{\%} = \text{clamp}(\%N + \%P_2O_5 + \%K_2O,\ 15\%,\ 70\%)$):
  $$
  M_{\text{phân thương phẩm (g)}} = \frac{M_{\text{NPK nguyên chất}}}{S_{\%} / 100}
  $$
  *(Ví dụ: Cần $320\text{ g}$ dinh dưỡng NPK nguyên chất, dùng **NPK Phú Mỹ 16-16-8+13S** có tổng hàm lượng $16+16+8 = 40\%$ $\Rightarrow$ Lượng phân hạt thực tế cần bón là $320 / 0.40 = 800\text{ g}$).*
- **Với Phân hữu cơ vi sinh:** $M_{\text{bón}} = M_{\text{hữu cơ}}$.
- **Với Phân bón lá (MK 501 / 701 / 901):** Lượng nước phun $= 0.12\text{ L/cây}$ (giới hạn $1\text{–}200\text{ L}$), nồng độ pha chuẩn $= 1.5\text{ g/L}$.

---

## 3. Giải thích Chi tiết Nhóm 2: Thuật toán Pha tưới chung pH & EC (Lý thuyết Vận tải Tối ưu - Optimal Transport)

Khi trồng ghép nhiều loại cây trong cùng vườn và muốn **pha chung 1 bồn nước tưới (hoặc tách tối thiểu số lần pha)** mà **tuyệt đối không làm cháy rễ cây nhạy cảm**, trung bình cộng thông thường sẽ gây hại (ví dụ trung bình cộng EC của Xà lách `1.2` và Cà chua `2.4` ra `1.8 mS/cm` sẽ làm cháy rễ Xà lách).

Hệ thống giải bài toán này hoàn toàn trong `lib/domain/` qua **4 bước toán học chặt chẽ**:

### Bước 3.1. Hiệu chỉnh Trọng số Thời tiết & Ràng buộc Chống cháy rễ (Tầng 1)
- **File code:** `lib/domain/algorithms/bio_loss/bio_loss_calculator.dart` (`computeEffectiveWeights`, dòng `33–64`) & `lib/domain/entities/time_block_config.dart`.
- Tại mỗi khối giờ $t \in \{0, 1, 2, 3, 4\}$ và điều kiện vi khí hậu $(K_{\text{sunny}}, K_{\text{rainy}})$:

$$
w_{\text{low},t} = w_{\text{low},t}^{\text{base}} \cdot \max(1,\ K_{\text{rainy}})
$$

$$
w_{\text{high},t} = \max\Big(w_{\text{high},t}^{\text{base}} \cdot \max(1,\ K_{\text{sunny}}),\ \max(5,\ k_t) \cdot w_{\text{low},t}\Big)
$$

- **Ý nghĩa sinh học:** Hệ số phạt khi pha quá đặc ($w_{\text{high},t}$) luôn lớn gấp ít nhất $k_t \ge 5$ lần hệ số phạt khi pha hơi loãng ($w_{\text{low},t}$). Vào **Khối 2 (Trưa nắng gắt 10:00–14:00)**, $k_2 = 15$ và $K_{\text{sunny}} = 2.0$, tạo hàng rào bảo vệ tuyệt đối chống sốc thẩm thấu / cháy rễ. Vào **Khối 4 (Ban đêm sau 18:00)**, $(w_{\text{low},4}, w_{\text{high},4}) = (0, 0)$ để ngắt tưới chống thối rễ.

### Bước 3.2. Trọng số theo Số lượng cây & Hàm Tổn thất Sinh học Bất đối xứng $D_{\text{bio}}$
- **File code:** `lib/domain/algorithms/bio_loss/bio_loss_calculator.dart` (dòng `67–142`).
- Trọng số chuẩn hóa $p_i$ của nhóm cây thứ $i$ (có $N_i$ cây và hệ số nhạy cảm $s_i$, với $\sum_{i=1}^N p_i = 1$):

$$
p_i = \frac{N_i \cdot s_i}{\sum_{m=1}^{N} N_m \cdot s_m}
$$

- Tổn thất sinh học khi cấp dung dịch ứng viên $(x, y) = (\text{pH}, \text{EC})$ cho nhóm cây $i$ có ngưỡng tối ưu $(x_i, y_i)$:

$$
D_{\text{bio}}\big((x, y), (x_i, y_i)\big) = L_{x,i}(x) + L_{y,i}(y)
$$

  Trong đó:
  - **Tổn thất độ pH ($L_{x,i}$)** (bậc hai kết hợp phạt lệch bất đối xứng chống khóa Sắt / bó rễ khi pH quá cao):
    $$
    L_{x,i}(x) = \alpha_t (x - x_i)^2 +
    \begin{cases}
    \gamma_{\text{low},i}(x_i - x), & \text{nếu } x \le x_i \\
    \gamma_{\text{high},i}(x - x_i), & \text{nếu } x > x_i
    \end{cases}
    $$
  - **Tổn thất nồng độ EC ($L_{y,i}$)** (tuyến tính từng khúc bất đối xứng — Pinball / Quantile Loss):
    $$
    L_{y,i}(y) =
    \begin{cases}
    w_{\text{low},t}(y_i - y), & \text{nếu } y \le y_i \quad (\text{hơi loãng}) \\
    w_{\text{high},t}(y - y_i), & \text{nếu } y > y_i \quad (\text{nguy cơ cháy rễ})
    \end{cases}
    $$

### Bước 3.3. Giải Nghiệm Tối ưu Toàn cục Đơn tâm $(x^*, y^*)$ (Generalized Wasserstein Barycenter)
- **File code:** `lib/domain/algorithms/barycenter/single_barycenter_solver.dart` (`solve`, dòng `17–171`) & kiểm chứng chéo 2 chiều bằng `lib/domain/algorithms/nelder_mead/nelder_mead_solver.dart`.
- Do $D_{\text{bio}}$ tách biến lồi theo $x$ và $y$, bài toán cực tiểu hóa tổng tổn thất $\min_{(x,y)} \sum_{i=1}^N p_i D_{\text{bio}}((x,y), (x_i, y_i))$ có nghiệm chính xác:
  1. **Nghiệm độ pH tối ưu $x^*$:** Giải bằng thuật toán **Tìm kiếm Lát cắt vàng (Golden-Section Search)** 50 vòng lặp hội tụ chính xác tới $10^{-10}$ trên hàm lồi 1 chiều $\sum p_i L_{x,i}(x)$ (nếu $\gamma = 0$ thì suy biến đúng về trung bình có trọng số $\sum p_i x_i$).
  2. **Nghiệm nồng độ EC tối ưu $y^*$:** Giải chính xác bằng **Định lý Phân vị Mẫu An toàn ($\tau_t$-Quantile)**:
     $$
     \tau_t = \frac{w_{\text{low},t}}{w_{\text{low},t} + w_{\text{high},t}}
     $$
     Sắp xếp các nhóm cây theo $y_{(1)} \le y_{(2)} \le \dots \le y_{(N)}$, nghiệm $y^*$ chính là giá trị $y_{(k)}$ đầu tiên mà tổng trọng số tích lũy vượt ngưỡng phân vị an toàn:
     $$
     \sum_{m=1}^{k} p_{(m)} \ge \tau_t
     $$
     *(Ví dụ Kịch bản chuẩn trong unit test: Xà lách $(6.0, 1.2)$ và Cải ngọt $(6.2, 1.8)$ tại Khối 1 có $w_{\text{low}}=1.5, w_{\text{high}}=9.0 \Rightarrow \tau_1 = 1.5 / 10.5 = 0.1428 \le 0.5 \Rightarrow$ Hệ thống chọn ngay $y^* = 1.20\text{ mS/cm}$ và $x^* = 6.10\text{ pH}$, bảo vệ an toàn tuyệt đối cho Xà lách thay vì trung bình cộng $1.50\text{ mS/cm}$ gây cháy rễ!).*

### Bước 3.4. Tự động tách Đa tâm Động (Wasserstein K-Means) & Bơm bù Vi phân
- **File code:** `lib/domain/algorithms/wasserstein_kmeans/wasserstein_kmeans_solver.dart` & `lib/domain/algorithms/hydraulic_scheduler/hydraulic_scheduler.dart`.
- Nếu độ chênh lệch EC giữa các cây quá lớn ($\max y_i - \min y_i > \Delta y_{\max,t}$) hoặc tổn thất trung bình vượt ngưỡng cho phép, thuật toán **Wasserstein K-Means** tự động gom các cây có nhu cầu gần nhau thành $M_t \in \{2, 3\}$ nhóm pha tưới và sắp xếp theo thứ tự **từ loãng đến đặc** ($y_1^* \le y_2^* \le \dots \le y_{M_t}^*$):
  - **Kỳ 1:** Pha mức loãng $(x_1^*, y_1^*)$ tưới cho nhóm cây nhạy cảm trước.
  - **Kỳ 2:** Tận dụng luôn phần nước pha còn dư trong bồn/ống, chỉ **pha thêm phần chênh lệch ($\Delta y = y_2^* - y_1^* \ge 0$)** để tưới tiếp cho nhóm cây ăn phân cao mà không cần đổ bỏ hay xả rửa nước sạch.

---

## 4. Giải thích Chi tiết Nhóm 3: Công thức Tính Liều lượng Thuốc / Chế phẩm & Bình phun

- **File code:** `lib/presentation/screens/tools/dosage_sprayer_calculator_screen.dart` (hàm `_calculate`, dòng `139–246`).

### 4.1. Quy đổi Quy mô canh tác sang Hecta chuẩn ($A_{\text{ha}}$) và Acre ($A_{\text{ac}}$)
Người dùng có thể chọn 1 trong 2 chế độ quy mô:

1. **Chế độ theo Diện tích** (`LandAreaUnit`, dòng `10–21`):
   - `1 ha` $= 10.000\text{ m}^2 = 1.0\text{ ha}$
   - `1 Mẫu Bắc Bộ` $= 3.600\text{ m}^2 = 0.36\text{ ha}$
   - `1 Mẫu Trung Bộ` $= 5.000\text{ m}^2 = 0.50\text{ ha}$
   - `1 Mẫu Nam Bộ` $= 10.000\text{ m}^2 = 1.00\text{ ha}$
   - `1 Acre (ac)` $= 4.046,856\text{ m}^2 = 0.4046856\text{ ha}$
   $$
   A_{\text{ha}} = S_{\text{nhập}} \times \text{hectaresPerUnit}, \qquad
   V_{\text{nước tổng (L)}} = R_{\text{nước}} \times S_{\text{nhập}}
   $$

2. **Chế độ theo Số lượng cây** ($N_{\text{cây}}$ và diện tích che phủ trung bình mỗi cây $a_{\text{cây}}$ tính bằng $\text{m}^2/\text{cây}$, tự động gợi ý theo nhóm cây đã chọn: Rau ăn lá `0.15 m²`, Củ/Gia vị `0.25 m²`, Cây ăn quả `0.50 m²`, Chanh dây `4.0 m²`):
   $$
   A_{\text{ha}} = \frac{N_{\text{cây}} \times a_{\text{cây}}}{10.000}, \qquad
   V_{\text{nước tổng (L)}} =
   \begin{cases}
   R_{\text{nước (L/cây)}} \times N_{\text{cây}}, & \text{nếu chọn L/cây} \\
   R_{\text{nước (L/ha)}} \times A_{\text{ha}}, & \text{nếu chọn L/ha}
   \end{cases}
   $$

Quy đổi sang Acre cho các nhãn thuốc quốc tế (`ml/ac`, `g/ac`):
$$
A_{\text{ac}} = A_{\text{ha}} \times 2.4710538
$$

### 4.2. Tính 3 Kết quả đầu ra (Tổng sản phẩm, Liều mỗi lần đổ đầy bình, Số lần đổ bình)
Với liều lượng nhãn $D$ (`ml/ha`, `g/ha`, `ml/ac`, `g/ac`) và dung tích bình phun $C_{\text{bình}}$ (Lít):

1. **Tổng lượng sản phẩm cần dùng:**
   $$
   Q_{\text{tổng}} =
   \begin{cases}
   D \times A_{\text{ha}}, & \text{nếu đơn vị là } \text{ml/ha} \text{ hoặc } \text{g/ha} \\
   D \times A_{\text{ac}}, & \text{nếu đơn vị là } \text{ml/ac} \text{ hoặc } \text{g/ac}
   \end{cases}
   $$

2. **Số bình phun nguyên & Lượng nước bình lẻ cuối:**
   $$
   n_{\text{bình chính xác}} = \frac{V_{\text{nước tổng}}}{C_{\text{bình}}}, \qquad
   n_{\text{đầy}} = \left\lfloor \frac{V_{\text{nước tổng}}}{C_{\text{bình}}} \right\rfloor, \qquad
   V_{\text{dư}} = V_{\text{nước tổng}} - n_{\text{đầy}} \cdot C_{\text{bình}}
   $$
   $$
   N_{\text{lần đổ bình}} = \max\big(1,\ n_{\text{đầy}} + \mathbb{I}(V_{\text{dư}} > 0.05\text{ L})\big)
   $$

3. **Liều lượng pha cho mỗi lần đổ đầy bình ($Q_{\text{mỗi bình đầy}}$) và bình lẻ cuối ($Q_{\text{bình lẻ}}$):**
   $$
   Q_{\text{mỗi bình đầy}} =
   \begin{cases}
   Q_{\text{tổng}}, & \text{nếu } V_{\text{nước tổng}} \le C_{\text{bình}} \\
   Q_{\text{tổng}} \times \dfrac{C_{\text{bình}}}{V_{\text{nước tổng}}}, & \text{nếu } V_{\text{nước tổng}} > C_{\text{bình}}
   \end{cases}
   $$
   $$
   Q_{\text{bình lẻ cuối}} = Q_{\text{tổng}} \times \frac{V_{\text{dư}}}{V_{\text{nước tổng}}} \quad (\text{khi } n_{\text{đầy}} > 0 \text{ và } V_{\text{dư}} > 0.05\text{ L})
   $$

---

## 5. Giải thích Chi tiết Nhóm 4: Bộ 4 Công cụ Tính Kinh tế Mùa vụ & Lưu 20 Kết quả Gần nhất

- **File code giao diện & công thức:** `lib/presentation/screens/tools/farm_economics_calculator_screen.dart` (hàm `_calculateAndSave`, dòng `108–226`).
- **File code lưu 20 kết quả gần nhất:** `lib/data/repositories/agri_library_repository.dart` (`loadRecentCalculations`, `saveRecentCalculations`, dòng `157–180`) & `lib/presentation/state/agri_library_controller.dart` (`addRecentCalculation`).

Hỗ trợ 5 đơn vị sản lượng đầu ra $u \in \{\text{kg},\ \text{dz (tá)},\ \text{q (tạ)},\ \text{bl (kiện)},\ \text{t (tấn)}\}$. Gọi:
- $C$: Chi phí đầu vào ($\text{đ}$)
- $P$: Giá bán đầu ra ($\text{đ}/u$)
- $Y$: Sản lượng thu hoạch ($u$)

| STT | Tên công cụ | Đầu vào bắt buộc | Công thức chính xác trong code | Ý nghĩa |
| :-: | :--- | :--- | :--- | :--- |
| 1 | **Sản lượng cần đạt** | Chi phí $C > 0$, Giá bán $P > 0$ | $$Y_{\text{cần đạt}} = \frac{C}{P} \quad (u)$$ | Sản lượng tối thiểu để thu hồi đủ vốn đầu tư. |
| 2 | **Ngân sách đầu vào tối đa** | Sản lượng $Y > 0$, Giá bán $P > 0$ | $$B_{\max} = Y \times P \quad (\text{đ})$$ | Số tiền tối đa được phép chi cho giống, phân, thuốc, công để không bị lỗ. |
| 3 | **Lợi nhuận ước tính** | Sản lượng $Y > 0$, Giá bán $P > 0$, Chi phí $C \ge 0$ | $$\Pi = (Y \times P) - C \quad (\text{đ})$$ $$\text{ROI} = \frac{\Pi}{C} \times 100\%$$ | Tiền lãi ròng (hoặc lỗ nếu $\Pi < 0$, giao diện tự chuyển sang cảnh báo đỏ) kèm tỷ suất sinh lời. |
| 4 | **Giá hòa vốn** | Chi phí $C > 0$, Sản lượng $Y > 0$ | $$P_{\text{hòa vốn}} = \frac{C}{Y} \quad (\text{đ}/u)$$ | Mức giá bán tối thiểu trên mỗi đơn vị sản lượng để không lỗ. |

### Cơ chế lưu "Tính toán gần đây" (Tối đa 20 kết quả):
Mỗi khi bấm tính ở bất kỳ công cụ nào trong 4 công cụ kinh tế (hoặc công cụ tính liều lượng phun), bản ghi `RecentCalculationRecord` mới nhất được chèn lên đầu danh sách và cắt giữ đúng 20 phần tử mới nhất (FIFO):
```dart
_recentCalculations = [record, ..._recentCalculations].take(20).toList();
await _repository.saveRecentCalculations(_recentCalculations);
```
Dữ liệu được serialize thành JSON lưu vào khóa `agro_recent_calculations_v1` trong `SharedPreferences`, đảm bảo tắt app mở lại vẫn giữ nguyên 20 lần tính gần nhất.

---

## 6. Bảng Bản đồ Mã nguồn (Code Map) để Tra cứu Nhanh

| Hạng mục / Công thức | Đường dẫn File Code trong Dự án |
| :--- | :--- |
| Sinh dữ liệu gốc 25 cây, 100 giai đoạn NPK, 40 bệnh, 12 phân bón VN | `scripts/generate_open_agri_dataset.py` |
| Dữ liệu JSON Offline-First đóng gói sẵn trong App | `assets/presets/crops_library.json`<br>`assets/presets/fertilizers_library.json`<br>`assets/presets/diseases_library.json` |
| Schema SQL 12 bảng & Seed SQL cho PostgreSQL / Supabase | `supabase/migrations/001_initial_schema.sql`<br>`supabase/migrations/002_seed_open_agri_data.sql` |
| REST API Backend (`/api/v1`) & Thời tiết Open-Meteo | `backend/server.py`<br>`backend/services/weather_service.py`<br>`backend/services/diagnosis_service.py` |
| Công thức NPK theo số lượng cây & quy đổi phân bón thị trường VN | `lib/presentation/screens/tools/nutrition_calculator_screen.dart` |
| Hàm tổn thất sinh học bất đối xứng $D_{\text{bio}}$ & trọng số thời tiết | `lib/domain/algorithms/bio_loss/bio_loss_calculator.dart` |
| Bộ giải Đơn tâm Vận tải tối ưu $(x^*, y^*)$ | `lib/domain/algorithms/barycenter/single_barycenter_solver.dart` |
| Bộ giải Đa tâm động Wasserstein K-Means | `lib/domain/algorithms/wasserstein_kmeans/wasserstein_kmeans_solver.dart` |
| Hàng đợi thủy lực & Bơm bù vi phân tái sử dụng dịch nền | `lib/domain/algorithms/hydraulic_scheduler/hydraulic_scheduler.dart` |
| Công cụ Tính Liều lượng & Số lần đổ Bình phun | `lib/presentation/screens/tools/dosage_sprayer_calculator_screen.dart` |
| Bộ 4 Công cụ Tính Kinh tế Mùa vụ | `lib/presentation/screens/tools/farm_economics_calculator_screen.dart` |
| Lưu trữ bền vững 20 kết quả "Tính toán gần đây" | `lib/data/repositories/agri_library_repository.dart`<br>`lib/presentation/state/agri_library_controller.dart` |
| Bộ Unit Test kiểm chứng toàn bộ công thức & giới hạn 20 kết quả | `test/domain/algorithms/optimal_transport_test.dart`<br>`test/calculators_and_history_test.dart` |
