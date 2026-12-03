# AgroLibrary Backend REST API & Database

Backend REST API (`/api/v1`) và bộ SQL Migration chuẩn hóa 12 bảng cho ứng dụng Thư viện Nông học chuẩn Plantix + Công cụ Tính pH & EC chung theo số lượng cây.

> **100% Dữ liệu mở hợp pháp:** FAO EcoCrop, EPPO Global Database, CABI PlantwisePlus, Open-Meteo API & tài liệu Khuyến nông Việt Nam. Không sử dụng dữ liệu Plantix.

## 1. Chạy REST API Server cục bộ (Không cần cài thêm thư viện)
```powershell
python backend/server.py --port 8080
```
- Health check: `http://127.0.0.1:8080/api/v1/health`
- Bộ thư viện đầy đủ: `http://127.0.0.1:8080/api/v1/library/sync`
- Thời tiết nông nghiệp (Open-Meteo): `http://127.0.0.1:8080/api/v1/weather/advisory?city=da_lat`
- Đặc tả OpenAPI 3.0: [docs/api/openapi.yaml](../docs/api/openapi.yaml)

## 2. Chạy kiểm thử tự động REST API
```powershell
python backend/tests/test_api.py
```

## 3. Tạo lại bộ dữ liệu mở JSON + SQL Seed (25 cây, 100 giai đoạn, 40 bệnh, 12 mẹo)
```powershell
python scripts/generate_open_agri_dataset.py
```

## 4. Triển khai lên Supabase / PostgreSQL
Chạy tuần tự 2 file trong Supabase SQL Editor:
1. `supabase/migrations/001_initial_schema.sql` (12 bảng, indexes, RLS policies)
2. `supabase/migrations/002_seed_open_agri_data.sql` (toàn bộ dữ liệu mở đã chuẩn hóa)
