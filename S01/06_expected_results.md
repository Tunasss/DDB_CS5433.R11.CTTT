# Site 1 (S01 - Central Hospital / HQ) — Kết quả dự kiến cho Functions

## 1. Thứ tự chạy tại Site 1 (`S01`)
1. Đảm bảo đã chạy `01_create_tables.sql`, `02_seed_data.sql`, và đã tạo 3 DB link: `LINK_S02`, `LINK_S03`, `LINK_S04`.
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

#### Phân rã dữ liệu đan xen theo từng site (để đối chiếu khi trình bày)
- **`P012` (Laura Davis):**
  - `Paid = 15629.88` = `7843.78` (S01 local) + `7786.10` (`@LINK_S02`) + `0` (`@LINK_S03`) + `0` (`@LINK_S04`)
  - `Debt = 14423.20` = `8656.39` (S01 local) + `0` (`@LINK_S02`) + `5766.81` (`@LINK_S03`) + `0` (`@LINK_S04`)
  - `Visits = 10` = `5` (S01) + `3` (S02) + `2` (S03) + `0` (S04)
  - `Insurance = MedCare Plus` (đọc trực tiếp `patients_insurance` local tại S01)
- **`P025` (Robert Wilson):**
  - `Debt = 19513.17` = `12104.53` (S01) + `4672.30` (S02) + `2736.34` (S03) + `0` (S04) → **vượt ngưỡng 15,000**
  - `Visits = 5` = `3` (S01) + `1` (S02) + `1` (S03) + `0` (S04)
- **`P001` (David Williams):**
  - `Paid = 2960.14` (S01) | `Debt = 4758.93` = `4224.90` (S01) + `534.03` (S03) | `Visits = 4` = `3` (S01) + `1` (S03)
- **`P052` (Marcus Lee):**
  - Toàn bộ dữ liệu nằm ở chi nhánh xa `S04`: `Paid = 2400` (`@LINK_S04`), `Visits = 2` (`@LINK_S04`), `Debt = 0`
- **`P006` (Linda Jones):** Bệnh nhân có hồ sơ và bảo hiểm (`HealthIndia`) nhưng chưa phát sinh lịch khám/hóa đơn (`0`).
- **`P999`:** Bệnh nhân không tồn tại → các hàm số trả về `0`, hàm bảo hiểm trả về `'NONE'`.

---

### 2.2. Test `fn_GetDoctorBranch`

| `DOCTOR_ID` | `HOSPITAL_BRANCH` | Vị trí lưu thực tế |
|---|---|---|
| `D004` | `Central Hospital` | `doctors_1` (**local S01**) |
| `D002` | `Eastside Clinic` | `doctors_2@LINK_S02` |
| `D001` | `Westside Clinic` | `doctors_3@LINK_S03` |
| `D011` | `Southside Clinic` | `doctors_4@LINK_S04` |
| `D999` | `NOT FOUND` | Không tồn tại trên cả 4 site |
