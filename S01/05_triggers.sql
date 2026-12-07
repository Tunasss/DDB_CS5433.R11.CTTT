-- Site 1 (Central Hospital - HQ): run as S01, AFTER 01_create_tables.sql, 02_seed_data.sql,
-- 04_functions.sql, and after DB links LINK_S02, LINK_S03, LINK_S04 exist.
-- Note: Triggers never COMMIT; the caller commits or rolls back.
SET DEFINE OFF;

-- ============================================================================
-- 1. trg_PatientsHC_SyncFromHQ (Chi dat tai S01 - HQ)
--    Chieu dan xen: S01 -> S02, S03, S04 (1 -> N)
--    Khi cap nhat PATIENTS_HC tai HQ, tu dong dong bo sang 3 chi nhanh con lai
--    qua Two-Phase Commit (2PC). Khong gay vong lap vi S02..S04 khong sync nguoc.
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_PatientsHC_SyncFromHQ
AFTER UPDATE ON patients_hc
FOR EACH ROW
BEGIN
    IF :NEW.patient_id <> :OLD.patient_id THEN
        RAISE_APPLICATION_ERROR(-20111, 'Cannot change patient_id of replicated patient');
    END IF;

    -- Dong bo sang Site 2
    UPDATE patients_hc@LINK_S02
    SET first_name        = :NEW.first_name,
        last_name         = :NEW.last_name,
        gender            = :NEW.gender,
        date_of_birth     = :NEW.date_of_birth,
        contact_number    = :NEW.contact_number,
        address           = :NEW.address,
        email             = :NEW.email,
        registration_date = :NEW.registration_date
    WHERE patient_id = :OLD.patient_id;

    -- Dong bo sang Site 3
    UPDATE patients_hc@LINK_S03
    SET first_name        = :NEW.first_name,
        last_name         = :NEW.last_name,
        gender            = :NEW.gender,
        date_of_birth     = :NEW.date_of_birth,
        contact_number    = :NEW.contact_number,
        address           = :NEW.address,
        email             = :NEW.email,
        registration_date = :NEW.registration_date
    WHERE patient_id = :OLD.patient_id;

    -- Dong bo sang Site 4
    UPDATE patients_hc@LINK_S04
    SET first_name        = :NEW.first_name,
        last_name         = :NEW.last_name,
        gender            = :NEW.gender,
        date_of_birth     = :NEW.date_of_birth,
        contact_number    = :NEW.contact_number,
        address           = :NEW.address,
        email             = :NEW.email,
        registration_date = :NEW.registration_date
    WHERE patient_id = :OLD.patient_id;
END;
/

-- ============================================================================
-- 2. trg_Appointments_CrossSiteGuard
--    Chieu dan xen: S01 <-> S02, S03, S04 (N <-> N)
--    (1) Global PK: chan trung appointment_id o 3 site con lai.
--    (2) Chong trung lich lien chi nhanh: chan benh nhan dat trung ngay & gio
--        voi lich kham (khac Cancelled) o chi nhanh khac.
--    (3) Kiem soat cong no lien site: goi fn_GetPatientTotalDebt, chan dat
--        lich moi neu tong no (Pending + Failed) tren ca 4 site > 15000.
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_Appointments_CrossSiteGuard
BEFORE INSERT OR UPDATE ON appointments_1
FOR EACH ROW
DECLARE
    v_Count NUMBER := 0;
    v_Debt  NUMBER := 0;
BEGIN
    -- (1) Kiem tra Global PK tren 3 site con lai
    IF INSERTING OR :NEW.appointment_id <> :OLD.appointment_id THEN
        SELECT (SELECT COUNT(*) FROM appointments_2@LINK_S02 WHERE appointment_id = :NEW.appointment_id)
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
        SELECT (SELECT COUNT(*) FROM appointments_2@LINK_S02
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
--    Chieu dan xen: S01 <-> S02, S03, S04 + PATIENTS_INSURANCE (HQ)
--    (1) Global PK: chan trung bill_id o 3 site con lai.
--    (2) Nhat quan manh dan xuat cuc bo: khop patient_id, amount = cost,
--        bill_date >= treatment_date.
--    (3) Neu payment_method = 'Insurance': goi fn_GetPatientInsurance xac thuc
--        benh nhan co ho so bao hiem tai HQ (S01).
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_Billing_CrossSiteVerify
BEFORE INSERT OR UPDATE ON billing_1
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
        SELECT (SELECT COUNT(*) FROM billing_2@LINK_S02 WHERE bill_id = :NEW.bill_id)
             + (SELECT COUNT(*) FROM billing_3@LINK_S03 WHERE bill_id = :NEW.bill_id)
             + (SELECT COUNT(*) FROM billing_4@LINK_S04 WHERE bill_id = :NEW.bill_id)
        INTO v_Count
        FROM DUAL;

        IF v_Count > 0 THEN
            RAISE_APPLICATION_ERROR(-20104, 'Bill ID ' || :NEW.bill_id || ' already exists at another site');
        END IF;
    END IF;

    -- (2) Kiem tra nhat quan voi treatments_1 va appointments_1 cuc bo
    BEGIN
        SELECT t.cost, t.treatment_date, a.patient_id
        INTO v_Cost, v_TrtDate, v_AppPatientId
        FROM treatments_1 t
        JOIN appointments_1 a
          ON t.appointment_id = a.appointment_id
        WHERE t.treatment_id = :NEW.treatment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20105, 'Treatment ' || :NEW.treatment_id || ' does not exist at Site 1');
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

    -- (3) Xac thuc bao hiem qua fn_GetPatientInsurance (manh doc tai S01)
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
--    Chieu dan xen: S01 <-> S02, S03, S04 (N <-> N)
--    Dam bao Global PK (doctor_id) va Global Unique (email) tren ca 4 site.
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_Doctors_GlobalUnique
BEFORE INSERT OR UPDATE ON doctors_1
FOR EACH ROW
DECLARE
    v_Count NUMBER := 0;
BEGIN
    IF INSERTING OR :NEW.doctor_id <> :OLD.doctor_id THEN
        SELECT (SELECT COUNT(*) FROM doctors_2@LINK_S02 WHERE doctor_id = :NEW.doctor_id)
             + (SELECT COUNT(*) FROM doctors_3@LINK_S03 WHERE doctor_id = :NEW.doctor_id)
             + (SELECT COUNT(*) FROM doctors_4@LINK_S04 WHERE doctor_id = :NEW.doctor_id)
        INTO v_Count
        FROM DUAL;

        IF v_Count > 0 THEN
            RAISE_APPLICATION_ERROR(-20109, 'Doctor ID ' || :NEW.doctor_id || ' already exists at another site');
        END IF;
    END IF;

    IF INSERTING OR LOWER(:NEW.email) <> LOWER(:OLD.email) THEN
        SELECT (SELECT COUNT(*) FROM doctors_2@LINK_S02 WHERE LOWER(email) = LOWER(:NEW.email))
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

-- ============================================================================
-- 5. trg_PatientsIns_CrossSiteDelete (Chi dat tai S01 - HQ)
--    Chieu dan xen: S01 -> kiem tra nguoc S01, S02, S03, S04 (HQ -> N)
--    Khoa ngoai phan tan: chan xoa bao hiem tai HQ neu benh nhan van con
--    hoa don thanh toan bang 'Insurance' o bat ky chi nhanh nao.
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_PatientsIns_CrossSiteDelete
BEFORE DELETE ON patients_insurance
FOR EACH ROW
DECLARE
    v_Count NUMBER := 0;
BEGIN
    SELECT (SELECT COUNT(*) FROM billing_1          WHERE patient_id = :OLD.patient_id AND payment_method = 'Insurance')
         + (SELECT COUNT(*) FROM billing_2@LINK_S02 WHERE patient_id = :OLD.patient_id AND payment_method = 'Insurance')
         + (SELECT COUNT(*) FROM billing_3@LINK_S03 WHERE patient_id = :OLD.patient_id AND payment_method = 'Insurance')
         + (SELECT COUNT(*) FROM billing_4@LINK_S04 WHERE patient_id = :OLD.patient_id AND payment_method = 'Insurance')
    INTO v_Count
    FROM DUAL;

    IF v_Count > 0 THEN
        RAISE_APPLICATION_ERROR(-20112, 'Cannot delete insurance for patient ' || :OLD.patient_id || ': still referenced by ' || v_Count || ' Insurance bill(s) across sites');
    END IF;
END;
/

-- ===== Demo Test 5 TRIGGERS tai Site 1 (tu dong ROLLBACK, khong ban data) =====
SET SERVEROUTPUT ON;

-- Test Trigger 1: Sync UPDATE patients_hc tu S01 -> S02, S03, S04
DECLARE
    v_s2 VARCHAR2(150);
    v_s3 VARCHAR2(150);
    v_s4 VARCHAR2(150);
BEGIN
    UPDATE patients_hc SET address = '999 HQ Sync Demo' WHERE patient_id = 'P001';
    SELECT address INTO v_s2 FROM patients_hc@LINK_S02 WHERE patient_id = 'P001';
    SELECT address INTO v_s3 FROM patients_hc@LINK_S03 WHERE patient_id = 'P001';
    SELECT address INTO v_s4 FROM patients_hc@LINK_S04 WHERE patient_id = 'P001';
    DBMS_OUTPUT.PUT_LINE('[T1 PASS] Synced address -> S02=' || v_s2 || ' | S03=' || v_s3 || ' | S04=' || v_s4);
    ROLLBACK;
END;
/

-- Test Trigger 2a: Trung appointment_id tu S03 ('A007')
BEGIN
    INSERT INTO appointments_1 VALUES ('A007', 'P006', 'D009', DATE '2025-05-01', '09:00:00', 'Checkup', 'Scheduled');
    ROLLBACK;
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('[T2a BLOCKED] ' || SQLERRM);
    ROLLBACK;
END;
/

-- Test Trigger 2b: P001 da co lich A007 o S03 ngay 2023-04-09 10:30:00
BEGIN
    INSERT INTO appointments_1 VALUES ('A901', 'P001', 'D009', DATE '2023-04-09', '10:30:00', 'Checkup', 'Scheduled');
    ROLLBACK;
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('[T2b BLOCKED] ' || SQLERRM);
    ROLLBACK;
END;
/

-- Test Trigger 2c: P025 dang no 19513.17 (> 15000) tren S01+S02+S03
BEGIN
    INSERT INTO appointments_1 VALUES ('A902', 'P025', 'D009', DATE '2025-05-02', '10:00:00', 'Checkup', 'Scheduled');
    ROLLBACK;
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('[T2c BLOCKED] ' || SQLERRM);
    ROLLBACK;
END;
/

-- Test Trigger 3: Trung bill_id tu S02 ('B005')
BEGIN
    INSERT INTO billing_1 VALUES ('B005', 'P034', 'T001', DATE '2023-08-09', 3941.97, 'Insurance', 'Pending');
    ROLLBACK;
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('[T3a BLOCKED] ' || SQLERRM);
    ROLLBACK;
END;
/

-- Test Trigger 3b: Sai amount so voi treatment cost cua T001 (3941.97)
BEGIN
    INSERT INTO billing_1 VALUES ('B901', 'P034', 'T001', DATE '2023-08-09', 100.00, 'Insurance', 'Pending');
    ROLLBACK;
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('[T3b BLOCKED] ' || SQLERRM);
    ROLLBACK;
END;
/

-- Test Trigger 4: Trung doctor_id ('D002' o S02) & email ('dr.jane.davis@hospital.com')
BEGIN
    INSERT INTO doctors_1 VALUES ('D002', 'Test', 'Doc', 'Cardiology', '0900000001', 5, 'Central Hospital', 'new.doc@hospital.com');
    ROLLBACK;
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('[T4a BLOCKED] ' || SQLERRM);
    ROLLBACK;
END;
/

BEGIN
    INSERT INTO doctors_1 VALUES ('D099', 'Test', 'Doc', 'Cardiology', '0900000001', 5, 'Central Hospital', 'dr.jane.davis@hospital.com');
    ROLLBACK;
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('[T4b BLOCKED] ' || SQLERRM);
    ROLLBACK;
END;
/

-- Test Trigger 5: Xoa bao hiem cua P012 (co 0 hoa don BH o S01, nhung co 3 hoa don BH o S02+S03)
BEGIN
    DELETE FROM patients_insurance WHERE patient_id = 'P012';
    ROLLBACK;
EXCEPTION WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('[T5 BLOCKED] ' || SQLERRM);
    ROLLBACK;
END;
/
