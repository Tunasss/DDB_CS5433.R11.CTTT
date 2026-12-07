-- Site 2 (Eastside Clinic): run as S02, AFTER 01_create_tables.sql, 02_seed_data.sql,
-- 04_functions.sql, and after DB links LINK_S01, LINK_S03, LINK_S04 exist.
-- Note:
--   - Triggers 1 (trg_PatientsHC_SyncFromHQ) va 5 (trg_PatientsIns_CrossSiteDelete)
--     dat tai HQ (S01). Site 2 tu dong nhan dong bo patients_hc tu S01 (khong tao
--     vong lap nguoc) va duoc S01 kiem tra nguoc khi xoa bao hiem.
--   - Site 2 cai dat 3 trigger dan xen tren cac bang ngang cuc bo:
--     appointments_2, billing_2, doctors_2.
SET DEFINE OFF;

-- ============================================================================
-- 2. trg_Appointments_CrossSiteGuard
--    Chieu dan xen: S02 <-> S01, S03, S04 (N <-> N)
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_Appointments_CrossSiteGuard
BEFORE INSERT OR UPDATE ON appointments_2
FOR EACH ROW
DECLARE
    v_Count NUMBER := 0;
    v_Debt  NUMBER := 0;
BEGIN
    -- (1) Kiem tra Global PK tren 3 site con lai
    IF INSERTING OR :NEW.appointment_id <> :OLD.appointment_id THEN
        SELECT (SELECT COUNT(*) FROM appointments_1@LINK_S01 WHERE appointment_id = :NEW.appointment_id)
             + (SELECT COUNT(*) FROM appointments_3@LINK_S03 WHERE appointment_id = :NEW.appointment_id)
             + (SELECT COUNT(*) FROM appointments_4@LINK_S04 WHERE appointment_id = :NEW.appointment_id)
        INTO v_Count
        FROM DUAL;

        IF v_Count > 0 THEN
            RAISE_APPLICATION_ERROR(-20101, 'Appointment ID ' || :NEW.appointment_id || ' already exists at another site');
        END IF;
    END IF;

    -- (2) Chong trung ngay & gio kham o chi nhanh khac
    IF :NEW.status <> 'Cancelled' THEN
        SELECT (SELECT COUNT(*) FROM appointments_1@LINK_S01
                WHERE patient_id = :NEW.patient_id
                  AND TRUNC(appointment_date) = TRUNC(:NEW.appointment_date)
                  AND appointment_time = :NEW.appointment_time
                  AND status <> 'Cancelled')
             + (SELECT COUNT(*) FROM appointments_3@LINK_S03
                WHERE patient_id = :NEW.patient_id
                  AND TRUNC(appointment_date) = TRUNC(:NEW.appointment_date)
                  AND appointment_time = :NEW.appointment_time
                  AND status <> 'Cancelled')
             + (SELECT COUNT(*) FROM appointments_4@LINK_S04
                WHERE patient_id = :NEW.patient_id
                  AND TRUNC(appointment_date) = TRUNC(:NEW.appointment_date)
                  AND appointment_time = :NEW.appointment_time
                  AND status <> 'Cancelled')
        INTO v_Count
        FROM DUAL;

        IF v_Count > 0 THEN
            RAISE_APPLICATION_ERROR(-20102, 'Patient ' || :NEW.patient_id || ' already has an appointment at another branch on ' || TO_CHAR(:NEW.appointment_date, 'YYYY-MM-DD') || ' ' || :NEW.appointment_time);
        END IF;
    END IF;

    -- (3) Kiem tra han muc cong no toan he thong (chi chan khi tao lich moi)
    IF INSERTING THEN
        v_Debt := fn_GetPatientTotalDebt(:NEW.patient_id);
        IF v_Debt > 15000 THEN
            RAISE_APPLICATION_ERROR(-20103, 'Patient ' || :NEW.patient_id || ' exceeds global unpaid debt limit (' || TO_CHAR(v_Debt, 'FM9999990.00') || ' > 15000.00)');
        END IF;
    END IF;
END;
/

-- ============================================================================
-- 3. trg_Billing_CrossSiteVerify
--    Chieu dan xen: S02 <-> S01 (manh doc PATIENTS_INSURANCE) + S01, S03, S04
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_Billing_CrossSiteVerify
BEFORE INSERT OR UPDATE ON billing_2
FOR EACH ROW
DECLARE
    v_Count        NUMBER := 0;
    v_Cost         NUMBER;
    v_TrtDate      DATE;
    v_AppPatientId VARCHAR2(4 CHAR);
    v_Insurance    VARCHAR2(80);
BEGIN
    -- (1) Kiem tra Global PK tren 3 site con lai
    IF INSERTING OR :NEW.bill_id <> :OLD.bill_id THEN
        SELECT (SELECT COUNT(*) FROM billing_1@LINK_S01 WHERE bill_id = :NEW.bill_id)
             + (SELECT COUNT(*) FROM billing_3@LINK_S03 WHERE bill_id = :NEW.bill_id)
             + (SELECT COUNT(*) FROM billing_4@LINK_S04 WHERE bill_id = :NEW.bill_id)
        INTO v_Count
        FROM DUAL;

        IF v_Count > 0 THEN
            RAISE_APPLICATION_ERROR(-20104, 'Bill ID ' || :NEW.bill_id || ' already exists at another site');
        END IF;
    END IF;

    -- (2) Kiem tra nhat quan voi treatments_2 va appointments_2 cuc bo
    BEGIN
        SELECT t.cost, t.treatment_date, a.patient_id
        INTO v_Cost, v_TrtDate, v_AppPatientId
        FROM treatments_2 t
        JOIN appointments_2 a
          ON t.appointment_id = a.appointment_id
        WHERE t.treatment_id = :NEW.treatment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20105, 'Treatment ' || :NEW.treatment_id || ' does not exist at Site 2');
    END;

    IF :NEW.patient_id <> v_AppPatientId THEN
        RAISE_APPLICATION_ERROR(-20105, 'Billing patient_id (' || :NEW.patient_id || ') does not match appointment patient_id (' || v_AppPatientId || ')');
    END IF;

    IF :NEW.amount <> v_Cost THEN
        RAISE_APPLICATION_ERROR(-20106, 'Billing amount (' || :NEW.amount || ') must equal treatment cost (' || v_Cost || ')');
    END IF;

    IF TRUNC(:NEW.bill_date) < TRUNC(v_TrtDate) THEN
        RAISE_APPLICATION_ERROR(-20107, 'Bill date cannot be earlier than treatment date (' || TO_CHAR(v_TrtDate, 'YYYY-MM-DD') || ')');
    END IF;

    -- (3) Xac thuc bao hiem qua fn_GetPatientInsurance (goi sang S01 HQ)
    IF :NEW.payment_method = 'Insurance' THEN
        v_Insurance := fn_GetPatientInsurance(:NEW.patient_id);
        IF v_Insurance = 'NONE' THEN
            RAISE_APPLICATION_ERROR(-20108, 'Patient ' || :NEW.patient_id || ' has no insurance record at HQ (S01)');
        END IF;
    END IF;
END;
/

-- ============================================================================
-- 4. trg_Doctors_GlobalUnique
--    Chieu dan xen: S02 <-> S01, S03, S04 (N <-> N)
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_Doctors_GlobalUnique
BEFORE INSERT OR UPDATE ON doctors_2
FOR EACH ROW
DECLARE
    v_Count NUMBER := 0;
BEGIN
    IF INSERTING OR :NEW.doctor_id <> :OLD.doctor_id THEN
        SELECT (SELECT COUNT(*) FROM doctors_1@LINK_S01 WHERE doctor_id = :NEW.doctor_id)
             + (SELECT COUNT(*) FROM doctors_3@LINK_S03 WHERE doctor_id = :NEW.doctor_id)
             + (SELECT COUNT(*) FROM doctors_4@LINK_S04 WHERE doctor_id = :NEW.doctor_id)
        INTO v_Count
        FROM DUAL;

        IF v_Count > 0 THEN
            RAISE_APPLICATION_ERROR(-20109, 'Doctor ID ' || :NEW.doctor_id || ' already exists at another site');
        END IF;
    END IF;

    IF INSERTING OR LOWER(:NEW.email) <> LOWER(:OLD.email) THEN
        SELECT (SELECT COUNT(*) FROM doctors_1@LINK_S01 WHERE LOWER(email) = LOWER(:NEW.email))
             + (SELECT COUNT(*) FROM doctors_3@LINK_S03 WHERE LOWER(email) = LOWER(:NEW.email))
             + (SELECT COUNT(*) FROM doctors_4@LINK_S04 WHERE LOWER(email) = LOWER(:NEW.email))
        INTO v_Count
        FROM DUAL;

        IF v_Count > 0 THEN
            RAISE_APPLICATION_ERROR(-20110, 'Doctor email ' || :NEW.email || ' already exists at another site');
        END IF;
    END IF;
END;
/

-- ===== Demo Test TRIGGERS tai Site 2 (tu dong ROLLBACK, khong ban data) =====
SET SERVEROUTPUT ON;

-- Test Trigger 2a: Trung appointment_id tu S01 ('A001')
BEGIN
    INSERT INTO appointments_2 VALUES ('A001', 'P006', 'D002', DATE '2025-05-01', '09:00:00', 'Checkup', 'Scheduled');
    ROLLBACK;
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('[T2a BLOCKED] ' || SQLERRM);
    ROLLBACK;
END;
/

-- Test Trigger 2b: P034 da co lich A001 o S01 ngay 2023-08-09 15:15:00
BEGIN
    INSERT INTO appointments_2 VALUES ('A901', 'P034', 'D002', DATE '2023-08-09', '15:15:00', 'Checkup', 'Scheduled');
    ROLLBACK;
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('[T2b BLOCKED] ' || SQLERRM);
    ROLLBACK;
END;
/

-- Test Trigger 2c: P025 dang no 19513.17 (> 15000) tren toan he thong
BEGIN
    INSERT INTO appointments_2 VALUES ('A902', 'P025', 'D002', DATE '2025-05-02', '10:00:00', 'Checkup', 'Scheduled');
    ROLLBACK;
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('[T2c BLOCKED] ' || SQLERRM);
    ROLLBACK;
END;
/

-- Test Trigger 3a: Trung bill_id tu S01 ('B001')
BEGIN
    INSERT INTO billing_2 VALUES ('B001', 'P040', 'T005', DATE '2023-07-06', 582.05, 'Insurance', 'Pending');
    ROLLBACK;
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('[T3a BLOCKED] ' || SQLERRM);
    ROLLBACK;
END;
/

-- Test Trigger 3b: Sai amount so voi treatment cost cua T005 (582.05)
BEGIN
    INSERT INTO billing_2 VALUES ('B901', 'P040', 'T005', DATE '2023-07-06', 100.00, 'Insurance', 'Pending');
    ROLLBACK;
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('[T3b BLOCKED] ' || SQLERRM);
    ROLLBACK;
END;
/

-- Test Trigger 4a & 4b: Trung doctor_id ('D004' o S01) & email ('dr.david.jones@hospital.com')
BEGIN
    INSERT INTO doctors_2 VALUES ('D004', 'Test', 'Doc', 'Pediatrics', '0900000002', 5, 'Eastside Clinic', 'new.s2@hospital.com');
    ROLLBACK;
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('[T4a BLOCKED] ' || SQLERRM);
    ROLLBACK;
END;
/

BEGIN
    INSERT INTO doctors_2 VALUES ('D099', 'Test', 'Doc', 'Pediatrics', '0900000002', 5, 'Eastside Clinic', 'dr.david.jones@hospital.com');
    ROLLBACK;
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('[T4b BLOCKED] ' || SQLERRM);
    ROLLBACK;
END;
/
