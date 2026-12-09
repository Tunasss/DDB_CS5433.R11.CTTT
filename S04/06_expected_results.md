# Site 4 (S04 - Southside Clinic) — Kết quả dự kiến cho Functions

## 1. Thứ tự chạy tại Site 4 (`S04`)
1. Đảm bảo đã chạy `01_create_tables.sql`, `02_seed_data.sql`, và đã tạo 3 DB link: `LINK_S01`, `LINK_S02`, `LINK_S03`.
2. Chạy `04_functions.sql` (tạo 5 function và chạy 2 câu `SELECT` kiểm thử).

---

## 2. Kết quả dự kiến khi chạy `04_functions.sql`

### 2.1. Test 4 function cho bệnh nhân
(`fn_GetPatientTotalPaid`, `fn_GetPatientTotalDebt`, `fn_GetPatientVisitCount`, `fn_GetPatientInsurance`)

| `PATIENT_ID` | `TOTAL_PAID` | `TOTAL_DEBT` | `VISIT_COUNT` | `INSURANCE_PROVIDER` |
|---|---:|---:|---:|---|
| `P012` | `15629.88` | `14423.2` | `10` | `MedCare Plus` |
| `P025` | `0` | `19513.17` | `5` | `HealthIndia` |
| `P001` | `2960.14` | `4758.93` | `4` | `WellnessCorp` |
| `P052` | `2400` | `0` | `2` | `PulseSecure` |
| `P006` | `0` | `0` | `0` | `HealthIndia` |
| `P999` | `0` | `0` | `0` | `NONE` |

#### Phân rã dữ liệu đan xen khi gọi từ Site 4 (`S04`)
- **`P052` (Marcus Lee):**
  - `Paid = 2400` (**S04 local**), `Debt = 0`, `Visits = 2` (**S04 local**), `Insurance = PulseSecure` (lấy qua mảnh dọc `patients_insurance@LINK_S01`).
- **`P012` (Laura Davis):**
  - Tại S04 có **0** dòng dữ liệu, nhưng function vẫn tổng hợp chính xác toàn hệ thống qua 3 DB link: `Paid = 15629.88` (`S01 + S02`), `Debt = 14423.20` (`S01 + S03`), `Visits = 10` (`S01 + S02 + S03`), `Insurance = MedCare Plus` (`@LINK_S01`).
- **`P025` (Robert Wilson):**
  - Tại S04 có **0** hóa đơn, nhưng tổng nợ từ `S01 + S02 + S03` là `19513.17` → **vượt ngưỡng 15,000**.
- **`P001` (David Williams):**
  - Gom từ `@LINK_S01` và `@LINK_S03`: `Paid = 2960.14`, `Debt = 4758.93`, `Visits = 4`, `Insurance = WellnessCorp` (`@LINK_S01`).
- **`P006`:** Có bảo hiểm `HealthIndia` (`@LINK_S01`), chưa có lượt khám/hóa đơn (`0`).
- **`P999`:** Không tồn tại → số trả về `0`, bảo hiểm trả về `'NONE'`.

---

### 2.2. Test `fn_GetDoctorBranch`

| `DOCTOR_ID` | `HOSPITAL_BRANCH` | Vị trí lưu thực tế |
|---|---|---|
| `D004` | `Central Hospital` | `doctors_1@LINK_S01` |
| `D002` | `Eastside Clinic` | `doctors_2@LINK_S02` |
| `D001` | `Westside Clinic` | `doctors_3@LINK_S03` |
| `D011` | `Southside Clinic` | `doctors_4` (**local S04 — kiểm tra đầu tiên, không tốn network hop**) |
| `D999` | `NOT FOUND` | Không tồn tại trên cả 4 site |
