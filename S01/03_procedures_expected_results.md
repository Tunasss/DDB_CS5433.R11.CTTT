# Site 1 (S01 - Central Hospital (HQ)) — Mô phỏng chi tiết đầu ra 10 Procedure (`03_procedures.sql`)

> Tài liệu mô phỏng chính xác kết quả chạy 10 Stored Procedure trong [`S01/03_procedures.sql`](./03_procedures.sql) dựa trên bộ dữ liệu gốc `02_seed_data.sql` (`54` bệnh nhân, `13` bác sĩ, `206` lịch hẹn / điều trị / hóa đơn).

---

## 1. Điều kiện chạy & Góc nhìn phân tán tại S01

- **Schema đang kết nối:** `S01` (`Central Hospital`)
- **DB Links bắt buộc:** `LINK_S02, LINK_S03, LINK_S04`
- **Quy ước giao dịch:** Cả 10 procedure đều **không tự `COMMIT`** — người gọi tự `COMMIT;` để lưu hoặc `ROLLBACK;` sau khi demo.
- **Bật output trước khi chạy `Get*`:** `SET SERVEROUTPUT ON;`

### Trạng thái dữ liệu ban đầu (`02_seed_data.sql`)

| Bảng | S01 (Central) | S02 (Eastside) | S03 (Westside) | S04 (Southside) | Tổng toàn cục |
|---|---:|---:|---:|---:|---:|
| `patients_hc` *(nhân bản)* | 54 | 54 | 54 | 54 | **54** *(4 bản sao)* |
| `patients_insurance` *(mảnh dọc HQ)* | 54 | — | — | — | **54** *(chỉ ở S01)* |
| `doctors_i` *(ngang chính)* | 4 | 3 | 3 | 3 | **13** |
| `appointments_i` *(ngang dẫn xuất)* | 84 | 62 | 54 | 6 | **206** |
| `treatments_i` *(ngang dẫn xuất)* | 84 | 62 | 54 | 6 | **206** |
| `billing_i` *(ngang dẫn xuất)* | 84 | 62 | 54 | 6 | **206** |

### Bảng tóm tắt 10 Procedure khi chạy từ S01

| # | Procedure | Loại | Bảng Local tại S01 | Bảng Remote qua DB Link |
|---|---|---|---|---|
| 1 | `GetPatient` | Truy vấn | `patients_hc`, `patients_insurance` | *(Không cần DB link — 100% local)* |
| 2 | `GetDoctor` | Truy vấn | `doctors_1` | `doctors_j@LINK_S0j` (3 site còn lại) |
| 3 | `GetAppointment` | Truy vấn | `appointments_1` | `appointments_j@LINK_S0j` (3 site còn lại) |
| 4 | `GetTreatment` | Truy vấn | `treatments_1` | `treatments_j@LINK_S0j` (3 site còn lại) |
| 5 | `GetBilling` | Truy vấn | `billing_1` | `billing_j@LINK_S0j` (3 site còn lại) |
| 6 | `InsertPatient` | Ghi phân tán | `patients_hc`, `patients_insurance` | `patients_hc@LINK_S0x` (3 site còn lại) |
| 7 | `InsertDoctor` | Ghi định tuyến | `doctors_1` *(nếu `Central Hospital`)* | `doctors_j@LINK_S0j` *(nếu chi nhánh khác)* |
| 8 | `InsertAppointment` | Ghi định tuyến | `doctors_1`, `appointments_1` | `doctors_j@LINK_S0j`, `appointments_j@LINK_S0j` |
| 9 | `InsertTreatment` | Ghi định tuyến | `appointments_1`, `treatments_1` | `appointments_j@LINK_S0j`, `treatments_j@LINK_S0j` |
| 10 | `InsertBilling` | Ghi định tuyến | `treatments_1`, `billing_1` | `treatments_j@LINK_S0j`, `billing_j@LINK_S0j` |

---

## 2. PHẦN A — Mô phỏng chi tiết đầu ra 5 Procedure `GET`

### Procedure 1: `EXEC GetPatient;`
- **Cơ chế tại S01:** Kết nối mảnh dọc `patients_hc` (**local S01**) `JOIN` `patients_insurance` (**local S01**) theo `patient_id`.
- **Tổng số dòng in ra:** **54 dòng dữ liệu** (+ 1 dòng header = 55 dòng `DBMS_OUTPUT`).

```text
patient_id | first_name | last_name | gender | date_of_birth | contact_number | address | email | registration_date | insurance_provider | insurance_number
P001 | David | Williams | F | 1955-06-04 | 6939585183 | 789 Pine Rd | david.williams@mail.com | 2022-06-23 | WellnessCorp | INS840674
P002 | Emily | Smith | F | 1984-10-12 | 8228188767 | 321 Maple Dr | emily.smith@mail.com | 2022-01-15 | PulseSecure | INS354079
P003 | Laura | Jones | M | 1977-08-21 | 8397029847 | 321 Maple Dr | laura.jones@mail.com | 2022-02-07 | PulseSecure | INS650929
P004 | Michael | Johnson | F | 1981-02-20 | 9019443432 | 123 Elm St | michael.johnson@mail.com | 2021-03-02 | HealthIndia | INS789944
P005 | David | Wilson | M | 1960-06-23 | 7734463155 | 123 Elm St | david.wilson@mail.com | 2021-09-29 | MedCare Plus | INS788105
... (44 dong tiep theo: P006 .. P049) ...
P050 | Laura | Wilson | M | 1993-12-27 | 8301134730 | 321 Maple Dr | laura.wilson@mail.com | 2023-04-28 | WellnessCorp | INS712210
P051 | Annie | Carter | F | 1988-04-17 | 4155550201 | 17 Cedar St | annie.carter@mail.com | 2024-01-08 | WellnessCorp | INS901051
P052 | Marcus | Lee | M | 1974-09-02 | 4155550202 | 82 Birch Ave | marcus.lee@mail.com | 2024-01-12 | PulseSecure | INS901052
P053 | Sophia | Patel | F | 1992-11-23 | 4155550203 | 6 Willow Ln | sophia.patel@mail.com | 2024-02-03 | HealthIndia | INS901053
P054 | Ethan | Brooks | M | 1965-07-14 | 4155550204 | 204 Ash Rd | ethan.brooks@mail.com | 2024-02-19 | MedCare Plus | INS901054
```

---

### Procedure 2: `EXEC GetDoctor;`
- **Cơ chế tại S01:** `UNION ALL` theo thứ tự cố định `S01 → S02 → S03 → S04` (`doctors_1 (local)` ∪ `doctors_2@LINK_S02` ∪ `doctors_3@LINK_S03` ∪ `doctors_4@LINK_S04`).
- **Tổng số dòng in ra:** **13 dòng dữ liệu** (+ 1 dòng header). Dưới đây là **đầy đủ 13/13 dòng** đúng thứ tự Oracle trả về *(các dòng chú thích `-- [...]` chỉ dùng để đánh dấu ranh giới giữa các site, không xuất hiện trong SQL\*Plus)*:

```text
doctor_id | first_name | last_name | specialization | phone_number | years_experience | hospital_branch | email
-- [Site 1 - Central Hospital | nguon: doctors_1 (local) | 4 dong]
D004 | David | Jones | Pediatrics | 6594221991 | 28 | Central Hospital | dr.david.jones@hospital.com
D005 | Sarah | Taylor | Dermatology | 9118538547 | 26 | Central Hospital | dr.sarah.taylor@hospital.com
D006 | Alex | Davis | Pediatrics | 6570137231 | 23 | Central Hospital | dr.alex.davis@hospital.com
D009 | Sarah | Smith | Pediatrics | 7387087517 | 26 | Central Hospital | dr.sarah.smith@hospital.com
-- [Site 2 - Eastside Clinic | nguon: doctors_2@LINK_S02 | 3 dong]
D002 | Jane | Davis | Pediatrics | 9004382050 | 24 | Eastside Clinic | dr.jane.davis@hospital.com
D003 | Jane | Smith | Pediatrics | 8737740598 | 19 | Eastside Clinic | dr.jane.smith@hospital.com
D010 | Linda | Wilson | Oncology | 6176383634 | 21 | Eastside Clinic | dr.linda.wilson@hospital.com
-- [Site 3 - Westside Clinic | nguon: doctors_3@LINK_S03 | 3 dong]
D001 | David | Taylor | Dermatology | 8322010158 | 17 | Westside Clinic | dr.david.taylor@hospital.com
D007 | Robert | Davis | Oncology | 8217493115 | 26 | Westside Clinic | dr.robert.davis@hospital.com
D008 | Linda | Brown | Dermatology | 9069162601 | 5 | Westside Clinic | dr.linda.brown@hospital.com
-- [Site 4 - Southside Clinic | nguon: doctors_4@LINK_S04 | 3 dong]
D011 | Olivia | Chen | Family Medicine | 4155550111 | 15 | Southside Clinic | dr.olivia.chen@hospital.com
D012 | Marcus | Reed | Cardiology | 4155550112 | 12 | Southside Clinic | dr.marcus.reed@hospital.com
D013 | Aisha | Khan | Pediatrics | 4155550113 | 9 | Southside Clinic | dr.aisha.khan@hospital.com
```

---

### Procedure 3: `EXEC GetAppointment;`
- **Cơ chế tại S01:** `UNION ALL` 4 phân mảnh ngang dẫn xuất theo thứ tự `S01 (84)` → `S02 (62)` → `S03 (54)` → `S04 (6)`.
- **Tổng số dòng in ra:** **206 dòng dữ liệu** (+ 1 dòng header).

```text
appointment_id | patient_id | doctor_id | appointment_date | appointment_time | reason_for_visit | status
-- [Site 1 - Central Hospital | nguon: appointments_1 (local) | 84 dong]
A001 | P034 | D009 | 2023-08-09 | 15:15:00 | Therapy | Scheduled
A002 | P032 | D004 | 2023-06-09 | 14:30:00 | Therapy | No-show
A003 | P048 | D004 | 2023-06-28 | 8:00:00 | Consultation | Cancelled
... (79 dong tiep theo cua Site 1: A004 .. A197) ...
A198 | P022 | D006 | 2023-05-15 | 8:30:00 | Therapy | No-show
A200 | P007 | D005 | 2023-12-30 | 10:15:00 | Consultation | Cancelled
-- [Site 2 - Eastside Clinic | nguon: appointments_2@LINK_S02 | 62 dong]
A005 | P040 | D003 | 2023-07-06 | 12:45:00 | Emergency | No-show
A008 | P016 | D010 | 2023-05-24 | 8:45:00 | Consultation | Cancelled
A009 | P039 | D010 | 2023-03-05 | 13:45:00 | Follow-up | Scheduled
... (57 dong tiep theo cua Site 2: A010 .. A191) ...
A194 | P008 | D002 | 2023-04-06 | 12:45:00 | Therapy | Scheduled
A195 | P048 | D010 | 2023-08-19 | 17:15:00 | Checkup | Scheduled
-- [Site 3 - Westside Clinic | nguon: appointments_3@LINK_S03 | 54 dong]
A007 | P001 | D007 | 2023-04-09 | 10:30:00 | Consultation | Scheduled
A011 | P022 | D007 | 2023-11-12 | 16:00:00 | Checkup | No-show
A016 | P016 | D008 | 2023-06-30 | 11:00:00 | Consultation | Scheduled
... (49 dong tiep theo cua Site 3: A018 .. A182) ...
A184 | P042 | D008 | 2023-02-26 | 17:45:00 | Therapy | Completed
A199 | P017 | D001 | 2023-05-01 | 12:45:00 | Follow-up | Completed
-- [Site 4 - Southside Clinic | nguon: appointments_4@LINK_S04 | 6 dong]
A201 | P051 | D011 | 2024-01-15 | 09:00:00 | Checkup | Completed
A202 | P052 | D012 | 2024-01-19 | 10:30:00 | Consultation | Completed
A203 | P053 | D013 | 2024-02-12 | 13:15:00 | Follow-up | Scheduled
A204 | P054 | D012 | 2024-02-26 | 14:00:00 | Emergency | Completed
A205 | P051 | D013 | 2024-03-04 | 11:45:00 | Follow-up | Scheduled
A206 | P052 | D011 | 2024-03-11 | 08:30:00 | Therapy | Completed
```

---

### Procedure 4: `EXEC GetTreatment;`
- **Cơ chế tại S01:** `UNION ALL` 4 phân mảnh `treatments_1..4` theo thứ tự `S01 (84)` → `S02 (62)` → `S03 (54)` → `S04 (6)`.
- **Tổng số dòng in ra:** **206 dòng dữ liệu** (+ 1 dòng header). Lưu ý Oracle `DBMS_OUTPUT` tự lược bỏ `.00` ở cuối số nguyên (vd `625.00` hiển thị thành `625`).

```text
treatment_id | appointment_id | treatment_type | description | cost | treatment_date
-- [Site 1 - Central Hospital | nguon: treatments_1 (local) | 84 dong]
T001 | A001 | Chemotherapy | Basic screening | 3941.97 | 2023-08-09
T002 | A002 | MRI | Advanced protocol | 4158.44 | 2023-06-09
T003 | A003 | MRI | Standard procedure | 3731.55 | 2023-06-28
... (79 dong tiep theo cua Site 1: T004 .. T197) ...
T198 | A198 | ECG | Basic screening | 3383.72 | 2023-05-15
T200 | A200 | X-Ray | Basic screening | 3288.15 | 2023-12-30
-- [Site 2 - Eastside Clinic | nguon: treatments_2@LINK_S02 | 62 dong]
T005 | A005 | ECG | Standard procedure | 582.05 | 2023-07-06
T008 | A008 | Physiotherapy | Basic screening | 3413.64 | 2023-05-24
T009 | A009 | Physiotherapy | Standard procedure | 4541.14 | 2023-03-05
... (57 dong tiep theo cua Site 2: T010 .. T191) ...
T194 | A194 | Physiotherapy | Standard procedure | 1903.17 | 2023-04-06
T195 | A195 | ECG | Standard procedure | 2777.64 | 2023-08-19
-- [Site 3 - Westside Clinic | nguon: treatments_3@LINK_S03 | 54 dong]
T007 | A007 | Chemotherapy | Advanced protocol | 534.03 | 2023-04-09
T011 | A011 | MRI | Basic screening | 4671.66 | 2023-11-12
T016 | A016 | MRI | Basic screening | 2686.42 | 2023-06-30
... (49 dong tiep theo cua Site 3: T018 .. T182) ...
T184 | A184 | Physiotherapy | Advanced protocol | 2293.98 | 2023-02-26
T199 | A199 | Chemotherapy | Basic screening | 1472.17 | 2023-05-01
-- [Site 4 - Southside Clinic | nguon: treatments_4@LINK_S04 | 6 dong]
T201 | A201 | ECG | Standard procedure | 625 | 2024-01-15
T202 | A202 | MRI | Cardiac screening | 1840 | 2024-01-19
T203 | A203 | Physiotherapy | Initial assessment | 420 | 2024-02-12
T204 | A204 | X-Ray | Standard procedure | 310 | 2024-02-26
T205 | A205 | ECG | Follow-up screening | 275 | 2024-03-04
T206 | A206 | Physiotherapy | Rehabilitation session | 560 | 2024-03-11
```

---

### Procedure 5: `EXEC GetBilling;`
- **Cơ chế tại S01:** `UNION ALL` 4 phân mảnh `billing_1..4` theo thứ tự `S01 (84)` → `S02 (62)` → `S03 (54)` → `S04 (6)`.
- **Tổng số dòng in ra:** **206 dòng dữ liệu** (+ 1 dòng header).

```text
bill_id | patient_id | treatment_id | bill_date | amount | payment_method | payment_status
-- [Site 1 - Central Hospital | nguon: billing_1 (local) | 84 dong]
B001 | P034 | T001 | 2023-08-09 | 3941.97 | Insurance | Pending
B002 | P032 | T002 | 2023-06-09 | 4158.44 | Insurance | Paid
B003 | P048 | T003 | 2023-06-28 | 3731.55 | Insurance | Paid
... (79 dong tiep theo cua Site 1: B004 .. B197) ...
B198 | P022 | T198 | 2023-05-15 | 3383.72 | Cash | Failed
B200 | P007 | T200 | 2023-12-30 | 3288.15 | Insurance | Paid
-- [Site 2 - Eastside Clinic | nguon: billing_2@LINK_S02 | 62 dong]
B005 | P040 | T005 | 2023-07-06 | 582.05 | Credit Card | Pending
B008 | P016 | T008 | 2023-05-24 | 3413.64 | Cash | Failed
B009 | P039 | T009 | 2023-03-05 | 4541.14 | Credit Card | Paid
... (57 dong tiep theo cua Site 2: B010 .. B191) ...
B194 | P008 | T194 | 2023-04-06 | 1903.17 | Cash | Pending
B195 | P048 | T195 | 2023-08-19 | 2777.64 | Credit Card | Failed
-- [Site 3 - Westside Clinic | nguon: billing_3@LINK_S03 | 54 dong]
B007 | P001 | T007 | 2023-04-09 | 534.03 | Cash | Failed
B011 | P022 | T011 | 2023-11-12 | 4671.66 | Cash | Failed
B016 | P016 | T016 | 2023-06-30 | 2686.42 | Insurance | Paid
... (49 dong tiep theo cua Site 3: B018 .. B182) ...
B184 | P042 | T184 | 2023-02-26 | 2293.98 | Insurance | Pending
B199 | P017 | T199 | 2023-05-01 | 1472.17 | Credit Card | Paid
-- [Site 4 - Southside Clinic | nguon: billing_4@LINK_S04 | 6 dong]
B201 | P051 | T201 | 2024-01-15 | 625 | Insurance | Paid
B202 | P052 | T202 | 2024-01-19 | 1840 | Credit Card | Paid
B203 | P053 | T203 | 2024-02-12 | 420 | Insurance | Pending
B204 | P054 | T204 | 2024-02-26 | 310 | Cash | Paid
B205 | P051 | T205 | 2024-03-04 | 275 | Insurance | Pending
B206 | P052 | T206 | 2024-03-11 | 560 | Credit Card | Paid
```

---

## 3. PHẦN B — Mô phỏng chi tiết 5 Procedure `INSERT`

> Các ví dụ dưới đây nối tiếp ID lớn nhất hiện có (`P054`, `D013`, `A206`, `T206`, `B206`) để tạo chuỗi thử nghiệm sạch: `P055 → D014 → A207 → T207 → B207`. Nếu chỉ demo, hãy chạy `ROLLBACK;` ở cuối để giữ nguyên dataset gốc.

---

### Procedure 6: `InsertPatient` — Nhân bản 4 site + Mảnh dọc HQ

**Lệnh chạy tại S01:**
```sql
EXEC InsertPatient(
    'P055', 'Minh', 'Nguyen', 'M', DATE '1998-05-20',
    '0901234567', '123 Le Loi St', 'minh.nguyen@mail.com',
    DATE '2025-05-01', 'PulseSecure', 'INS999055'
);
```

**Luồng thực thi phân tán từ S01:**
1. Chèn bản ghi hành chính vào cả 4 bản sao: `patients_hc` (**local S01**), `patients_hc@LINK_S02`, `patients_hc@LINK_S03`, `patients_hc@LINK_S04` (`54 → 55` dòng ở **mỗi site**).
2. Chèn thông tin bảo hiểm vào `patients_insurance (local)` (`54 → 55` dòng **chỉ ở S01**).

**Kết quả đầu ra:**
- Oracle báo: `PL/SQL procedure successfully completed.`
- Khi gọi `EXEC GetPatient;` tại **bất kỳ site nào** (`S01`–`S04`), dòng mới xuất hiện ở cuối:
```text
P055 | Minh | Nguyen | M | 1998-05-20 | 0901234567 | 123 Le Loi St | minh.nguyen@mail.com | 2025-05-01 | PulseSecure | INS999055
```
- **Trường hợp lỗi:** Nếu chèn trùng `P001` → Oracle báo `ORA-00001: unique constraint (S01.PK_PATIENTS_HC) violated` và hủy toàn bộ câu lệnh.

---

### Procedure 7: `InsertDoctor` — Định tuyến phân mảnh ngang chính theo `hospital_branch`

**Trường hợp 7a — Chèn bác sĩ thuộc chi nhánh cục bộ (`Central Hospital`):**
```sql
EXEC InsertDoctor(
    'D014', 'Lan', 'Tran', 'Cardiology', '0908880014',
    10, 'Central Hospital', 'dr.lan.tran@hospital.com'
);
```
- **Luồng từ S01:** `UPPER(TRIM(p_hospital_branch))` khớp `'CENTRAL HOSPITAL'` → chèn trực tiếp vào **`doctors_1 (local)`** (`4 → 5` dòng, **không qua DB link**).
- **Đầu ra:** `PL/SQL procedure successfully completed.` Khi gọi `EXEC GetDoctor;` (tổng `13 → 14` dòng), dòng mới nằm trong khối **Site 1**:
```text
D014 | Lan | Tran | Cardiology | 0908880014 | 10 | Central Hospital | dr.lan.tran@hospital.com
```

**Trường hợp 7b — Chèn bác sĩ thuộc chi nhánh khác (`Eastside Clinic`):**
```sql
EXEC InsertDoctor(
    'D015', 'Huy', 'Pham', 'Oncology', '0908880015',
    8, 'Eastside Clinic', 'dr.huy.pham@hospital.com'
);
```
- **Luồng từ S01:** Tự định tuyến ghi sang **`doctors_2@LINK_S02`** (`3 → 4` dòng tại `S02`; bảng local `doctors_1` không đổi).
- **Đầu ra khi gọi `EXEC GetDoctor;`:** dòng `D015` xuất hiện trong khối **Site 2** (`Eastside Clinic`).

**Trường hợp 7c — Chi nhánh không hợp lệ (lỗi nghiệp vụ):**
```sql
EXEC InsertDoctor('D099', 'Test', 'Err', 'Pediatrics', '0900000099', 3, 'Northside Clinic', 'err@hospital.com');
```
- **Đầu ra lỗi:**
```text
ORA-20001: Invalid hospital_branch
```

---

### Procedure 8: `InsertAppointment` — Định tuyến phân mảnh ngang dẫn xuất theo `doctor_id`

**Trường hợp 8a — Đặt lịch với bác sĩ cục bộ (`D009` thuộc S01):**
```sql
EXEC InsertAppointment(
    'A207', 'P055', 'D009', DATE '2025-05-10',
    '09:30:00', 'Consultation', 'Scheduled'
);
```
- **Luồng từ S01:** Dò tuần tự `doctors_1` → `doctors_2` → `doctors_3` → `doctors_4` cho tới khi thấy `v_Count > 0` tại **`doctors_1 (local)`** → chèn vào **`appointments_1 (local)`** (`84 → 85` dòng) rồi `RETURN`.
- **Đầu ra khi gọi `EXEC GetAppointment;` (tổng `206 → 207` dòng):** dòng mới nằm cuối khối **Site 1**:
```text
A207 | P055 | D009 | 2025-05-10 | 09:30:00 | Consultation | Scheduled
```

**Trường hợp 8b — Đặt lịch với bác sĩ ở site khác (`D002` thuộc S02):**
```sql
EXEC InsertAppointment(
    'A208', 'P055', 'D002', DATE '2025-05-11',
    '14:00:00', 'Therapy', 'Scheduled'
);
```
- **Luồng từ S01:** Tìm thấy `D002` trong `doctors_2@LINK_S02` → tự động chèn sang **`appointments_2@LINK_S02`** (`62 → 63` dòng tại `S02`).

**Trường hợp 8c — Bác sĩ không tồn tại trên cả 4 site:**
```sql
EXEC InsertAppointment('A999', 'P055', 'D999', DATE '2025-05-12', '10:00:00', 'Checkup', 'Scheduled');
```
- **Đầu ra lỗi:**
```text
ORA-20002: Doctor does not exist
```
*(Lưu ý: Nếu đã cài `05_triggers.sql`, chèn lịch mới cho `P025` đang nợ `19513.17 > 15000` sẽ bị trigger chặn thêm lỗi `ORA-20103`.)*

---

### Procedure 9: `InsertTreatment` — Định tuyến dẫn xuất theo `appointment_id`

**Trường hợp 9a — Ghi điều trị cho lịch hẹn `A207` (đang nằm ở S01):**
```sql
EXEC InsertTreatment(
    'T207', 'A207', 'ECG', 'Standard cardiac check',
    1250.50, DATE '2025-05-10'
);
```
- **Luồng từ S01:** Dò `A207` trên `appointments_1..4` → tìm thấy tại **`appointments_1 (local)`** → chèn vào **`treatments_1 (local)`** (`84 → 85` dòng).
- **Đầu ra khi gọi `EXEC GetTreatment;` (tổng `206 → 207` dòng):** dòng mới nằm cuối khối **Site 1**:
```text
T207 | A207 | ECG | Standard cardiac check | 1250.5 | 2025-05-10
```

**Trường hợp 9b — Lịch hẹn không tồn tại trên cả 4 site:**
```sql
EXEC InsertTreatment('T999', 'A999', 'MRI', 'Test', 500, DATE '2025-05-10');
```
- **Đầu ra lỗi:**
```text
ORA-20003: Appointment does not exist
```

---

### Procedure 10: `InsertBilling` — Định tuyến dẫn xuất theo `treatment_id`

**Trường hợp 10a — Lập hóa đơn cho điều trị `T207` (đang nằm ở S01):**
```sql
EXEC InsertBilling(
    'B207', 'P055', 'T207', DATE '2025-05-10',
    1250.50, 'Insurance', 'Pending'
);
```
- **Luồng từ S01:** Dò `T207` trên `treatments_1..4` → tìm thấy tại **`treatments_1 (local)`** → chèn vào **`billing_1 (local)`** (`84 → 85` dòng).
- **Đầu ra khi gọi `EXEC GetBilling;` (tổng `206 → 207` dòng):** dòng mới nằm cuối khối **Site 1**:
```text
B207 | P055 | T207 | 2025-05-10 | 1250.5 | Insurance | Pending
```
*(Nếu đã cài `05_triggers.sql`, `trg_Billing_CrossSiteVerify` sẽ tự đối chiếu `amount = 1250.50`, `patient_id = P055`, và gọi `fn_GetPatientInsurance('P055')` sang HQ xác nhận `PulseSecure`.)*

**Trường hợp 10b — Điều trị không tồn tại trên cả 4 site:**
```sql
EXEC InsertBilling('B999', 'P055', 'T999', DATE '2025-05-10', 500, 'Cash', 'Pending');
```
- **Đầu ra lỗi:**
```text
ORA-20004: Treatment does not exist
```

---

## 4. Tổng kết biến động sau chuỗi 5 lệnh `INSERT` mẫu (`P055 → D014 → A207 → T207 → B207`)

| Bảng | Trước khi chạy | Sau khi chạy tại S01 *(trước `ROLLBACK`)* | Site bị tác động |
|---|---:|---:|---|
| `patients_hc` | 54 / site | **55 / site** | Cả 4 site (`S01`, `S02`, `S03`, `S04`) |
| `patients_insurance` | 54 | **55** | Chỉ **S01 (HQ)** |
| `doctors_1` *(tổng toàn cục)* | 4 *(13)* | **5** *(14)* | **S01** (local) |
| `appointments_1` *(tổng toàn cục)* | 84 *(206)* | **85** *(207)* | **S01** (local) |
| `treatments_1` *(tổng toàn cục)* | 84 *(206)* | **85** *(207)* | **S01** (local) |
| `billing_1` *(tổng toàn cục)* | 84 *(206)* | **85** *(207)* | **S01** (local) |

> Sau khi kiểm tra xong đầu ra của `GetPatient`, `GetDoctor`, `GetAppointment`, `GetTreatment`, `GetBilling`, chạy `ROLLBACK;` để trả toàn bộ 4 site về trạng thái sạch ban đầu (nhờ cơ chế Two-Phase Commit của Oracle).
