# Site 1 (S01 - Central Hospital / HQ) — Kết quả dự kiến cho Functions & Triggers

## 1. Thứ tự chạy tại Site 1 (`S01`)
1. Đảm bảo đã chạy `01_create_tables.sql`, `02_seed_data.sql`, và đã tạo 3 DB link: `LINK_S02`, `LINK_S03`, `LINK_S04`.
2. Chạy `04_functions.sql` (tạo 5 function và chạy 2 câu `SELECT` kiểm thử).
3. Chạy `05_triggers.sql` (tạo 5 trigger — gồm 2 trigger đặc quyền của HQ và 3 trigger liên site — kèm các khối test tự động `ROLLBACK`).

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

---

## 3. Kết quả dự kiến khi chạy demo trong `05_triggers.sql`

> Tất cả các test trong `05_triggers.sql` đều kết thúc bằng `ROLLBACK`, nên không làm thay đổi dữ liệu gốc.

```text
[T1 PASS] Synced address -> S02=999 HQ Sync Demo | S03=999 HQ Sync Demo | S04=999 HQ Sync Demo
[T2a BLOCKED] ORA-20101: Appointment ID A007 already exists at another site
[T2b BLOCKED] ORA-20102: Patient P001 already has an appointment at another branch on 2023-04-09 10:30:00
[T2c BLOCKED] ORA-20103: Patient P025 exceeds global unpaid debt limit (19513.17 > 15000.00)
[T3a BLOCKED] ORA-20104: Bill ID B005 already exists at another site
[T3b BLOCKED] ORA-20106: Billing amount (100) must equal treatment cost (3941.97)
[T4a BLOCKED] ORA-20109: Doctor ID D002 already exists at another site
[T4b BLOCKED] ORA-20110: Doctor email dr.jane.davis@hospital.com already exists at another site
[T5 BLOCKED] ORA-20112: Cannot delete insurance for patient P012: still referenced by 3 Insurance bill(s) across sites
```

### Ý nghĩa đan xen của từng test tại S01
- **T1 (`trg_PatientsHC_SyncFromHQ`):** Sửa địa chỉ `P001` tại `S01` → tự động cập nhật sang `S02`, `S03`, `S04` trong cùng giao dịch 2PC.
- **T2a / T2b / T2c (`trg_Appointments_CrossSiteGuard`):** S01 tự phát hiện `A007` trùng khóa chính ở `S03`, `P001` trùng lịch khám với `S03`, và `P025` vượt nợ 15,000 cộng dồn từ `S01+S02+S03`.
- **T3a / T3b (`trg_Billing_CrossSiteVerify`):** Phát hiện `B005` đã tồn tại ở `S02` và chặn lệch số tiền hóa đơn so với chi phí điều trị `T001` (`3941.97`).
- **T4a / T4b (`trg_Doctors_GlobalUnique`):** Chặn thêm bác sĩ trùng `D002` hoặc email của bác sĩ đang công tác ở `S02`.
- **T5 (`trg_PatientsIns_CrossSiteDelete`):** `P012` có **0** hóa đơn bảo hiểm tại `S01`, nhưng có **1** ở `S02` và **2** ở `S03` → tổng **3** hóa đơn liên site, nên bị chặn xóa ngay tại HQ.
