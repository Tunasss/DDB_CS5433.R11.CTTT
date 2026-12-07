# Site 2 (S02 - Eastside Clinic) — Kết quả dự kiến cho Functions & Triggers

## 1. Thứ tự chạy tại Site 2 (`S02`)
1. Đảm bảo đã chạy `01_create_tables.sql`, `02_seed_data.sql`, và đã tạo 3 DB link: `LINK_S01`, `LINK_S03`, `LINK_S04`.
2. Chạy `04_functions.sql` (tạo 5 function và chạy 2 câu `SELECT` kiểm thử).
3. Chạy `05_triggers.sql` (tạo 3 trigger liên site trên `appointments_2`, `billing_2`, `doctors_2` kèm khối test tự động `ROLLBACK`).
   - *Lưu ý:* `trg_PatientsHC_SyncFromHQ` và `trg_PatientsIns_CrossSiteDelete` đặt tại `S01 (HQ)` — Site 2 tự động nhận đồng bộ `patients_hc` từ `S01` (không tạo vòng lặp ngược) và được `S01` kiểm tra ngược khi xóa bảo hiểm.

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

#### Phân rã dữ liệu đan xen khi gọi từ Site 2 (`S02`)
- **`P012` (Laura Davis):**
  - `Paid = 15629.88` = `7786.10` (**S02 local**) + `7843.78` (`@LINK_S01`) + `0` (`@LINK_S03`, `@LINK_S04`)
  - `Debt = 14423.20` = `0` (**S02 local**) + `8656.39` (`@LINK_S01`) + `5766.81` (`@LINK_S03`) → dù tại S02 không nợ đồng nào, hàm vẫn gom đủ nợ từ S01 và S03!
  - `Visits = 10` = `3` (**S02 local**) + `5` (`@LINK_S01`) + `2` (`@LINK_S03`)
  - `Insurance = MedCare Plus` (lấy qua mảnh dọc `patients_insurance@LINK_S01`)
- **`P025` (Robert Wilson):**
  - `Debt = 19513.17` = `4672.30` (**S02 local**) + `12104.53` (`@LINK_S01`) + `2736.34` (`@LINK_S03`) → **vượt ngưỡng 15,000**
  - `Visits = 5` = `1` (**S02 local**) + `3` (`@LINK_S01`) + `1` (`@LINK_S03`)
- **`P001` (David Williams):**
  - Có `0` lịch/hóa đơn tại S02, nhưng hàm vẫn gom được từ `@LINK_S01` và `@LINK_S03`: `Paid = 2960.14`, `Debt = 4758.93`, `Visits = 4`, `Insurance = WellnessCorp` (`@LINK_S01`).
- **`P052` (Marcus Lee):** Toàn bộ dữ liệu từ `@LINK_S04` (`Paid = 2400`, `Visits = 2`) và bảo hiểm từ `@LINK_S01` (`PulseSecure`).
- **`P006`:** Có bảo hiểm `HealthIndia` (`@LINK_S01`), chưa có lượt khám/hóa đơn (`0`).
- **`P999`:** Không tồn tại → số trả về `0`, bảo hiểm trả về `'NONE'`.

---

### 2.2. Test `fn_GetDoctorBranch`

| `DOCTOR_ID` | `HOSPITAL_BRANCH` | Vị trí lưu thực tế |
|---|---|---|
| `D004` | `Central Hospital` | `doctors_1@LINK_S01` |
| `D002` | `Eastside Clinic` | `doctors_2` (**local S02 — kiểm tra đầu tiên, không tốn network hop**) |
| `D001` | `Westside Clinic` | `doctors_3@LINK_S03` |
| `D011` | `Southside Clinic` | `doctors_4@LINK_S04` |
| `D999` | `NOT FOUND` | Không tồn tại trên cả 4 site |

---

## 3. Kết quả dự kiến khi chạy demo trong `05_triggers.sql`

> Tất cả các test đều tự động `ROLLBACK`, không làm thay đổi dữ liệu gốc.

```text
[T2a BLOCKED] ORA-20101: Appointment ID A001 already exists at another site
[T2b BLOCKED] ORA-20102: Patient P034 already has an appointment at another branch on 2023-08-09 15:15:00
[T2c BLOCKED] ORA-20103: Patient P025 exceeds global unpaid debt limit (19513.17 > 15000.00)
[T3a BLOCKED] ORA-20104: Bill ID B001 already exists at another site
[T3b BLOCKED] ORA-20106: Billing amount (100) must equal treatment cost (582.05)
[T4a BLOCKED] ORA-20109: Doctor ID D004 already exists at another site
[T4b BLOCKED] ORA-20110: Doctor email dr.david.jones@hospital.com already exists at another site
```

### Ý nghĩa đan xen của từng test tại S02
- **T2a / T2b / T2c (`trg_Appointments_CrossSiteGuard`):** S02 phát hiện `A001` đã có ở `S01`, phát hiện `P034` trùng lịch ngày `2023-08-09 15:15:00` với `S01`, và phát hiện `P025` nợ vượt `15,000` trên toàn chuỗi (tại S02 chỉ nợ `4672.30` nhưng tổng 4 site là `19513.17`).
- **T3a / T3b (`trg_Billing_CrossSiteVerify`):** Chặn trùng `B001` (nằm ở `S01`) và chặn lệch tiền so với `T005` (`582.05`); đồng thời với phương thức `'Insurance'`, trigger tự gọi `fn_GetPatientInsurance` sang `S01`.
- **T4a / T4b (`trg_Doctors_GlobalUnique`):** Chặn trùng `D004` và email của bác sĩ đang thuộc `S01`.
