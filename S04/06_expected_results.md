# Site 4 (S04 - Southside Clinic) — Kết quả dự kiến cho Functions & Triggers

## 1. Thứ tự chạy tại Site 4 (`S04`)
1. Đảm bảo đã chạy `01_create_tables.sql`, `02_seed_data.sql`, và đã tạo 3 DB link: `LINK_S01`, `LINK_S02`, `LINK_S03`.
2. Chạy `04_functions.sql` (tạo 5 function và chạy 2 câu `SELECT` kiểm thử).
3. Chạy `05_triggers.sql` (tạo 3 trigger liên site trên `appointments_4`, `billing_4`, `doctors_4` kèm khối test tự động `ROLLBACK`).
   - *Lưu ý:* `trg_PatientsHC_SyncFromHQ` và `trg_PatientsIns_CrossSiteDelete` đặt tại `S01 (HQ)` — Site 4 tự động nhận đồng bộ `patients_hc` từ `S01` (không tạo vòng lặp ngược) và được `S01` kiểm tra ngược khi xóa bảo hiểm.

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
  - Tại S04 có **0** hóa đơn, nhưng tổng nợ từ `S01 + S02 + S03` là `19513.17` → **vượt ngưỡng 15,000** (minh họa rõ nhất cho trigger chặn nợ liên site ngay khi bệnh nhân sang chi nhánh mới!).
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

---

## 3. Kết quả dự kiến khi chạy demo trong `05_triggers.sql`

> Tất cả các test đều tự động `ROLLBACK`, không làm thay đổi dữ liệu gốc.

```text
[T2a BLOCKED] ORA-20101: Appointment ID A007 already exists at another site
[T2b BLOCKED] ORA-20102: Patient P034 already has an appointment at another branch on 2023-08-09 15:15:00
[T2c BLOCKED] ORA-20103: Patient P025 exceeds global unpaid debt limit (19513.17 > 15000.00)
[T3a BLOCKED] ORA-20104: Bill ID B001 already exists at another site
[T3b BLOCKED] ORA-20106: Billing amount (100) must equal treatment cost (625)
[T4a BLOCKED] ORA-20109: Doctor ID D001 already exists at another site
[T4b BLOCKED] ORA-20110: Doctor email dr.david.taylor@hospital.com already exists at another site
```

### Ý nghĩa đan xen của từng test tại S04
- **T2a / T2b / T2c (`trg_Appointments_CrossSiteGuard`):** S04 phát hiện `A007` đã tồn tại ở `S03`, `P034` trùng lịch ngày `2023-08-09 15:15:00` với `S01`, và **đặc biệt `P025` chưa từng khám hay nợ ở S04 nhưng vẫn bị S04 chặn ngay lập tức** vì tổng nợ tại `S01+S02+S03` là `19513.17 > 15000`.
- **T3a / T3b (`trg_Billing_CrossSiteVerify`):** Chặn trùng `B001` (nằm ở `S01`) và chặn lệch tiền so với `T201` (`625.00`); đồng thời với phương thức `'Insurance'`, trigger tự gọi `fn_GetPatientInsurance` sang `S01`.
- **T4a / T4b (`trg_Doctors_GlobalUnique`):** Chặn trùng `D001` và email của bác sĩ đang công tác ở `S03`.
