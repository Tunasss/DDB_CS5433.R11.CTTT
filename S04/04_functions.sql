-- Site 4 (Southside Clinic): run as S04, AFTER 01_create_tables.sql, 02_seed_data.sql
-- and after DB links LINK_S01, LINK_S02, LINK_S03 exist.
SET DEFINE OFF;

-- ============================================================================
-- 1. fn_GetPatientTotalPaid
--    Tong so tien benh nhan da thanh toan (Paid) tren ca 4 site.
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_GetPatientTotalPaid (
    p_patient_id IN VARCHAR2
) RETURN NUMBER
AS
    v_s1 NUMBER := 0;
    v_s2 NUMBER := 0;
    v_s3 NUMBER := 0;
    v_s4 NUMBER := 0;
BEGIN
    -- Site 1
    SELECT NVL(SUM(amount), 0) INTO v_s1
    FROM billing_1@LINK_S01
    WHERE patient_id = p_patient_id
      AND payment_status = 'Paid';

    -- Site 2
    SELECT NVL(SUM(amount), 0) INTO v_s2
    FROM billing_2@LINK_S02
    WHERE patient_id = p_patient_id
      AND payment_status = 'Paid';

    -- Site 3
    SELECT NVL(SUM(amount), 0) INTO v_s3
    FROM billing_3@LINK_S03
    WHERE patient_id = p_patient_id
      AND payment_status = 'Paid';

    -- Site 4 (local)
    SELECT NVL(SUM(amount), 0) INTO v_s4
    FROM billing_4
    WHERE patient_id = p_patient_id
      AND payment_status = 'Paid';

    RETURN v_s1 + v_s2 + v_s3 + v_s4;
END;
/

-- ============================================================================
-- 2. fn_GetPatientTotalDebt
--    Tong cong no chua thanh toan (Pending, Failed) cua benh nhan tren ca 4 site.
--    (Duoc tai su dung trong trigger trg_Appointments_CrossSiteGuard)
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_GetPatientTotalDebt (
    p_patient_id IN VARCHAR2
) RETURN NUMBER
AS
    v_s1 NUMBER := 0;
    v_s2 NUMBER := 0;
    v_s3 NUMBER := 0;
    v_s4 NUMBER := 0;
BEGIN
    -- Site 1
    SELECT NVL(SUM(amount), 0) INTO v_s1
    FROM billing_1@LINK_S01
    WHERE patient_id = p_patient_id
      AND payment_status IN ('Pending', 'Failed');

    -- Site 2
    SELECT NVL(SUM(amount), 0) INTO v_s2
    FROM billing_2@LINK_S02
    WHERE patient_id = p_patient_id
      AND payment_status IN ('Pending', 'Failed');

    -- Site 3
    SELECT NVL(SUM(amount), 0) INTO v_s3
    FROM billing_3@LINK_S03
    WHERE patient_id = p_patient_id
      AND payment_status IN ('Pending', 'Failed');

    -- Site 4 (local)
    SELECT NVL(SUM(amount), 0) INTO v_s4
    FROM billing_4
    WHERE patient_id = p_patient_id
      AND payment_status IN ('Pending', 'Failed');

    RETURN v_s1 + v_s2 + v_s3 + v_s4;
END;
/

-- ============================================================================
-- 3. fn_GetPatientVisitCount
--    Dem tong so lich kham cua benh nhan tren ca 4 chi nhanh.
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_GetPatientVisitCount (
    p_patient_id IN VARCHAR2
) RETURN NUMBER
AS
    v_s1 NUMBER := 0;
    v_s2 NUMBER := 0;
    v_s3 NUMBER := 0;
    v_s4 NUMBER := 0;
BEGIN
    -- Site 1
    SELECT COUNT(*) INTO v_s1
    FROM appointments_1@LINK_S01
    WHERE patient_id = p_patient_id;

    -- Site 2
    SELECT COUNT(*) INTO v_s2
    FROM appointments_2@LINK_S02
    WHERE patient_id = p_patient_id;

    -- Site 3
    SELECT COUNT(*) INTO v_s3
    FROM appointments_3@LINK_S03
    WHERE patient_id = p_patient_id;

    -- Site 4 (local)
    SELECT COUNT(*) INTO v_s4
    FROM appointments_4
    WHERE patient_id = p_patient_id;

    RETURN v_s1 + v_s2 + v_s3 + v_s4;
END;
/

-- ============================================================================
-- 4. fn_GetPatientInsurance
--    Lay ten nha bao hiem cua benh nhan tu manh doc PATIENTS_INSURANCE (S01 HQ).
--    (Duoc tai su dung trong trigger trg_Billing_CrossSiteVerify)
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_GetPatientInsurance (
    p_patient_id IN VARCHAR2
) RETURN VARCHAR2
AS
    v_Provider VARCHAR2(80);
BEGIN
    -- Site 1 (HQ via DB link): PATIENTS_INSURANCE chi dat tai S01
    SELECT insurance_provider INTO v_Provider
    FROM patients_insurance@LINK_S01
    WHERE patient_id = p_patient_id;

    RETURN v_Provider;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        RETURN 'NONE';
END;
/

-- ============================================================================
-- 5. fn_GetDoctorBranch
--    Tim chi nhanh (hospital_branch) noi bac si dang cong tac tren ca 4 site.
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_GetDoctorBranch (
    p_doctor_id IN VARCHAR2
) RETURN VARCHAR2
AS
    v_Count NUMBER;
BEGIN
    -- Site 4 (local - kiem tra cuc bo truoc)
    SELECT COUNT(*) INTO v_Count
    FROM doctors_4
    WHERE doctor_id = p_doctor_id;
    IF v_Count > 0 THEN
        RETURN 'Southside Clinic';
    END IF;

    -- Site 1
    SELECT COUNT(*) INTO v_Count
    FROM doctors_1@LINK_S01
    WHERE doctor_id = p_doctor_id;
    IF v_Count > 0 THEN
        RETURN 'Central Hospital';
    END IF;

    -- Site 2
    SELECT COUNT(*) INTO v_Count
    FROM doctors_2@LINK_S02
    WHERE doctor_id = p_doctor_id;
    IF v_Count > 0 THEN
        RETURN 'Eastside Clinic';
    END IF;

    -- Site 3
    SELECT COUNT(*) INTO v_Count
    FROM doctors_3@LINK_S03
    WHERE doctor_id = p_doctor_id;
    IF v_Count > 0 THEN
        RETURN 'Westside Clinic';
    END IF;

    RETURN 'NOT FOUND';
END;
/

-- ===== Test 5 FUNCTIONS (Site 4) =====
SELECT 'P012' AS patient_id,
       fn_GetPatientTotalPaid('P012')  AS total_paid,
       fn_GetPatientTotalDebt('P012')  AS total_debt,
       fn_GetPatientVisitCount('P012') AS visit_count,
       fn_GetPatientInsurance('P012')  AS insurance_provider
FROM DUAL
UNION ALL
SELECT 'P025',
       fn_GetPatientTotalPaid('P025'),
       fn_GetPatientTotalDebt('P025'),
       fn_GetPatientVisitCount('P025'),
       fn_GetPatientInsurance('P025')
FROM DUAL
UNION ALL
SELECT 'P001',
       fn_GetPatientTotalPaid('P001'),
       fn_GetPatientTotalDebt('P001'),
       fn_GetPatientVisitCount('P001'),
       fn_GetPatientInsurance('P001')
FROM DUAL
UNION ALL
SELECT 'P052',
       fn_GetPatientTotalPaid('P052'),
       fn_GetPatientTotalDebt('P052'),
       fn_GetPatientVisitCount('P052'),
       fn_GetPatientInsurance('P052')
FROM DUAL
UNION ALL
SELECT 'P006',
       fn_GetPatientTotalPaid('P006'),
       fn_GetPatientTotalDebt('P006'),
       fn_GetPatientVisitCount('P006'),
       fn_GetPatientInsurance('P006')
FROM DUAL
UNION ALL
SELECT 'P999',
       fn_GetPatientTotalPaid('P999'),
       fn_GetPatientTotalDebt('P999'),
       fn_GetPatientVisitCount('P999'),
       fn_GetPatientInsurance('P999')
FROM DUAL;

SELECT 'D004' AS doctor_id, fn_GetDoctorBranch('D004') AS hospital_branch FROM DUAL
UNION ALL
SELECT 'D002', fn_GetDoctorBranch('D002') FROM DUAL
UNION ALL
SELECT 'D001', fn_GetDoctorBranch('D001') FROM DUAL
UNION ALL
SELECT 'D011', fn_GetDoctorBranch('D011') FROM DUAL
UNION ALL
SELECT 'D999', fn_GetDoctorBranch('D999') FROM DUAL;
