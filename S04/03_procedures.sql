-- Site 4 (Southside Clinic): run as S04, AFTER 01_create_tables.sql, 02_seed_data.sql
-- and after these DB links exist (procedures will not compile without them):
--   CREATE DATABASE LINK LINK_S01 CONNECT TO S01 IDENTIFIED BY "<pass S01>" USING '<IP may S01>:1521/FREEPDB1';
--   CREATE DATABASE LINK LINK_S02 CONNECT TO S02 IDENTIFIED BY "<pass S02>" USING '<IP may S02>:1521/FREEPDB1';
--   CREATE DATABASE LINK LINK_S03 CONNECT TO S03 IDENTIFIED BY "<pass S03>" USING '<IP may S03>:1521/FREEPDB1';
-- Procedures do not COMMIT; the caller commits.
SET DEFINE OFF;

-- ===================== PATIENTS =====================

CREATE OR REPLACE PROCEDURE InsertPatient (
    p_patient_id IN VARCHAR2,
    p_first_name IN VARCHAR2,
    p_last_name IN VARCHAR2,
    p_gender IN VARCHAR2,
    p_date_of_birth IN DATE,
    p_contact_number IN VARCHAR2,
    p_address IN VARCHAR2,
    p_email IN VARCHAR2,
    p_registration_date IN DATE,
    p_insurance_provider IN VARCHAR2,
    p_insurance_number IN VARCHAR2
)
AS
BEGIN
    -- Site 1: PATIENTS_HC is replicated
    INSERT INTO patients_hc@LINK_S01 (patient_id, first_name, last_name, gender, date_of_birth, contact_number, address, email, registration_date)
    VALUES (p_patient_id, p_first_name, p_last_name, p_gender, p_date_of_birth, p_contact_number, p_address, p_email, p_registration_date);

    -- Site 2: PATIENTS_HC is replicated
    INSERT INTO patients_hc@LINK_S02 (patient_id, first_name, last_name, gender, date_of_birth, contact_number, address, email, registration_date)
    VALUES (p_patient_id, p_first_name, p_last_name, p_gender, p_date_of_birth, p_contact_number, p_address, p_email, p_registration_date);

    -- Site 3: PATIENTS_HC is replicated
    INSERT INTO patients_hc@LINK_S03 (patient_id, first_name, last_name, gender, date_of_birth, contact_number, address, email, registration_date)
    VALUES (p_patient_id, p_first_name, p_last_name, p_gender, p_date_of_birth, p_contact_number, p_address, p_email, p_registration_date);

    -- Site 4 (local): PATIENTS_HC is replicated
    INSERT INTO patients_hc (patient_id, first_name, last_name, gender, date_of_birth, contact_number, address, email, registration_date)
    VALUES (p_patient_id, p_first_name, p_last_name, p_gender, p_date_of_birth, p_contact_number, p_address, p_email, p_registration_date);

    -- Site 1: PATIENTS_INSURANCE only at HQ
    INSERT INTO patients_insurance@LINK_S01 (patient_id, insurance_provider, insurance_number)
    VALUES (p_patient_id, p_insurance_provider, p_insurance_number);
END;
/

CREATE OR REPLACE PROCEDURE GetPatient
AS
    CURSOR cur IS
        SELECT H.patient_id, H.first_name, H.last_name, H.gender, H.date_of_birth, H.contact_number, H.address, H.email, H.registration_date,
               I.insurance_provider, I.insurance_number
        FROM patients_hc H
        JOIN patients_insurance@LINK_S01 I
          ON H.patient_id = I.patient_id;

    v_Row cur%ROWTYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('patient_id | first_name | last_name | gender | date_of_birth | contact_number | address | email | registration_date | insurance_provider | insurance_number');

    OPEN cur;
    LOOP
        FETCH cur INTO v_Row;
        EXIT WHEN cur%NOTFOUND;

        DBMS_OUTPUT.PUT_LINE(v_Row.patient_id || ' | ' || v_Row.first_name || ' | ' || v_Row.last_name || ' | ' || v_Row.gender || ' | ' || TO_CHAR(v_Row.date_of_birth, 'YYYY-MM-DD') || ' | ' || v_Row.contact_number || ' | ' || v_Row.address || ' | ' || v_Row.email || ' | ' || TO_CHAR(v_Row.registration_date, 'YYYY-MM-DD') || ' | ' || v_Row.insurance_provider || ' | ' || v_Row.insurance_number);
    END LOOP;
    CLOSE cur;
END;
/

-- ===================== DOCTORS ======================

CREATE OR REPLACE PROCEDURE InsertDoctor (
    p_doctor_id IN VARCHAR2,
    p_first_name IN VARCHAR2,
    p_last_name IN VARCHAR2,
    p_specialization IN VARCHAR2,
    p_phone_number IN VARCHAR2,
    p_years_experience IN NUMBER,
    p_hospital_branch IN VARCHAR2,
    p_email IN VARCHAR2
)
AS
    v_Branch VARCHAR2(80);
BEGIN
    v_Branch := UPPER(TRIM(p_hospital_branch));

    IF v_Branch = 'CENTRAL HOSPITAL' THEN
        -- Site 1
        INSERT INTO doctors_1@LINK_S01 (doctor_id, first_name, last_name, specialization, phone_number, years_experience, hospital_branch, email)
        VALUES (p_doctor_id, p_first_name, p_last_name, p_specialization, p_phone_number, p_years_experience, 'Central Hospital', p_email);

    ELSIF v_Branch = 'EASTSIDE CLINIC' THEN
        -- Site 2
        INSERT INTO doctors_2@LINK_S02 (doctor_id, first_name, last_name, specialization, phone_number, years_experience, hospital_branch, email)
        VALUES (p_doctor_id, p_first_name, p_last_name, p_specialization, p_phone_number, p_years_experience, 'Eastside Clinic', p_email);

    ELSIF v_Branch = 'WESTSIDE CLINIC' THEN
        -- Site 3
        INSERT INTO doctors_3@LINK_S03 (doctor_id, first_name, last_name, specialization, phone_number, years_experience, hospital_branch, email)
        VALUES (p_doctor_id, p_first_name, p_last_name, p_specialization, p_phone_number, p_years_experience, 'Westside Clinic', p_email);

    ELSIF v_Branch = 'SOUTHSIDE CLINIC' THEN
        -- Site 4 (local)
        INSERT INTO doctors_4 (doctor_id, first_name, last_name, specialization, phone_number, years_experience, hospital_branch, email)
        VALUES (p_doctor_id, p_first_name, p_last_name, p_specialization, p_phone_number, p_years_experience, 'Southside Clinic', p_email);

    ELSE
        RAISE_APPLICATION_ERROR(-20001, 'Invalid hospital_branch');
    END IF;
END;
/

CREATE OR REPLACE PROCEDURE GetDoctor
AS
    CURSOR cur IS
        -- Site 1
        SELECT doctor_id, first_name, last_name, specialization, phone_number, years_experience, hospital_branch, email
        FROM doctors_1@LINK_S01

        UNION ALL

        -- Site 2
        SELECT doctor_id, first_name, last_name, specialization, phone_number, years_experience, hospital_branch, email
        FROM doctors_2@LINK_S02

        UNION ALL

        -- Site 3
        SELECT doctor_id, first_name, last_name, specialization, phone_number, years_experience, hospital_branch, email
        FROM doctors_3@LINK_S03

        UNION ALL

        -- Site 4 (local)
        SELECT doctor_id, first_name, last_name, specialization, phone_number, years_experience, hospital_branch, email
        FROM doctors_4;

    v_Row cur%ROWTYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('doctor_id | first_name | last_name | specialization | phone_number | years_experience | hospital_branch | email');

    OPEN cur;
    LOOP
        FETCH cur INTO v_Row;
        EXIT WHEN cur%NOTFOUND;

        DBMS_OUTPUT.PUT_LINE(v_Row.doctor_id || ' | ' || v_Row.first_name || ' | ' || v_Row.last_name || ' | ' || v_Row.specialization || ' | ' || v_Row.phone_number || ' | ' || v_Row.years_experience || ' | ' || v_Row.hospital_branch || ' | ' || v_Row.email);
    END LOOP;
    CLOSE cur;
END;
/

-- ===================== APPOINTMENTS =================

CREATE OR REPLACE PROCEDURE InsertAppointment (
    p_appointment_id IN VARCHAR2,
    p_patient_id IN VARCHAR2,
    p_doctor_id IN VARCHAR2,
    p_appointment_date IN DATE,
    p_appointment_time IN VARCHAR2,
    p_reason_for_visit IN VARCHAR2,
    p_status IN VARCHAR2
)
AS
    v_Count NUMBER;
BEGIN
    -- Site 1
    SELECT COUNT(*) INTO v_Count
    FROM doctors_1@LINK_S01
    WHERE doctor_id = p_doctor_id;

    IF v_Count > 0 THEN
        INSERT INTO appointments_1@LINK_S01 (appointment_id, patient_id, doctor_id, appointment_date, appointment_time, reason_for_visit, status)
        VALUES (p_appointment_id, p_patient_id, p_doctor_id, p_appointment_date, p_appointment_time, p_reason_for_visit, p_status);
        RETURN;
    END IF;

    -- Site 2
    SELECT COUNT(*) INTO v_Count
    FROM doctors_2@LINK_S02
    WHERE doctor_id = p_doctor_id;

    IF v_Count > 0 THEN
        INSERT INTO appointments_2@LINK_S02 (appointment_id, patient_id, doctor_id, appointment_date, appointment_time, reason_for_visit, status)
        VALUES (p_appointment_id, p_patient_id, p_doctor_id, p_appointment_date, p_appointment_time, p_reason_for_visit, p_status);
        RETURN;
    END IF;

    -- Site 3
    SELECT COUNT(*) INTO v_Count
    FROM doctors_3@LINK_S03
    WHERE doctor_id = p_doctor_id;

    IF v_Count > 0 THEN
        INSERT INTO appointments_3@LINK_S03 (appointment_id, patient_id, doctor_id, appointment_date, appointment_time, reason_for_visit, status)
        VALUES (p_appointment_id, p_patient_id, p_doctor_id, p_appointment_date, p_appointment_time, p_reason_for_visit, p_status);
        RETURN;
    END IF;

    -- Site 4 (local)
    SELECT COUNT(*) INTO v_Count
    FROM doctors_4
    WHERE doctor_id = p_doctor_id;

    IF v_Count > 0 THEN
        INSERT INTO appointments_4 (appointment_id, patient_id, doctor_id, appointment_date, appointment_time, reason_for_visit, status)
        VALUES (p_appointment_id, p_patient_id, p_doctor_id, p_appointment_date, p_appointment_time, p_reason_for_visit, p_status);
        RETURN;
    END IF;

    RAISE_APPLICATION_ERROR(-20002, 'Doctor does not exist');
END;
/

CREATE OR REPLACE PROCEDURE GetAppointment
AS
    CURSOR cur IS
        -- Site 1
        SELECT appointment_id, patient_id, doctor_id, appointment_date, appointment_time, reason_for_visit, status
        FROM appointments_1@LINK_S01

        UNION ALL

        -- Site 2
        SELECT appointment_id, patient_id, doctor_id, appointment_date, appointment_time, reason_for_visit, status
        FROM appointments_2@LINK_S02

        UNION ALL

        -- Site 3
        SELECT appointment_id, patient_id, doctor_id, appointment_date, appointment_time, reason_for_visit, status
        FROM appointments_3@LINK_S03

        UNION ALL

        -- Site 4 (local)
        SELECT appointment_id, patient_id, doctor_id, appointment_date, appointment_time, reason_for_visit, status
        FROM appointments_4;

    v_Row cur%ROWTYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('appointment_id | patient_id | doctor_id | appointment_date | appointment_time | reason_for_visit | status');

    OPEN cur;
    LOOP
        FETCH cur INTO v_Row;
        EXIT WHEN cur%NOTFOUND;

        DBMS_OUTPUT.PUT_LINE(v_Row.appointment_id || ' | ' || v_Row.patient_id || ' | ' || v_Row.doctor_id || ' | ' || TO_CHAR(v_Row.appointment_date, 'YYYY-MM-DD') || ' | ' || v_Row.appointment_time || ' | ' || v_Row.reason_for_visit || ' | ' || v_Row.status);
    END LOOP;
    CLOSE cur;
END;
/

-- ===================== TREATMENTS ===================

CREATE OR REPLACE PROCEDURE InsertTreatment (
    p_treatment_id IN VARCHAR2,
    p_appointment_id IN VARCHAR2,
    p_treatment_type IN VARCHAR2,
    p_description IN VARCHAR2,
    p_cost IN NUMBER,
    p_treatment_date IN DATE
)
AS
    v_Count NUMBER;
BEGIN
    -- Site 1
    SELECT COUNT(*) INTO v_Count
    FROM appointments_1@LINK_S01
    WHERE appointment_id = p_appointment_id;

    IF v_Count > 0 THEN
        INSERT INTO treatments_1@LINK_S01 (treatment_id, appointment_id, treatment_type, description, cost, treatment_date)
        VALUES (p_treatment_id, p_appointment_id, p_treatment_type, p_description, p_cost, p_treatment_date);
        RETURN;
    END IF;

    -- Site 2
    SELECT COUNT(*) INTO v_Count
    FROM appointments_2@LINK_S02
    WHERE appointment_id = p_appointment_id;

    IF v_Count > 0 THEN
        INSERT INTO treatments_2@LINK_S02 (treatment_id, appointment_id, treatment_type, description, cost, treatment_date)
        VALUES (p_treatment_id, p_appointment_id, p_treatment_type, p_description, p_cost, p_treatment_date);
        RETURN;
    END IF;

    -- Site 3
    SELECT COUNT(*) INTO v_Count
    FROM appointments_3@LINK_S03
    WHERE appointment_id = p_appointment_id;

    IF v_Count > 0 THEN
        INSERT INTO treatments_3@LINK_S03 (treatment_id, appointment_id, treatment_type, description, cost, treatment_date)
        VALUES (p_treatment_id, p_appointment_id, p_treatment_type, p_description, p_cost, p_treatment_date);
        RETURN;
    END IF;

    -- Site 4 (local)
    SELECT COUNT(*) INTO v_Count
    FROM appointments_4
    WHERE appointment_id = p_appointment_id;

    IF v_Count > 0 THEN
        INSERT INTO treatments_4 (treatment_id, appointment_id, treatment_type, description, cost, treatment_date)
        VALUES (p_treatment_id, p_appointment_id, p_treatment_type, p_description, p_cost, p_treatment_date);
        RETURN;
    END IF;

    RAISE_APPLICATION_ERROR(-20003, 'Appointment does not exist');
END;
/

CREATE OR REPLACE PROCEDURE GetTreatment
AS
    CURSOR cur IS
        -- Site 1
        SELECT treatment_id, appointment_id, treatment_type, description, cost, treatment_date
        FROM treatments_1@LINK_S01

        UNION ALL

        -- Site 2
        SELECT treatment_id, appointment_id, treatment_type, description, cost, treatment_date
        FROM treatments_2@LINK_S02

        UNION ALL

        -- Site 3
        SELECT treatment_id, appointment_id, treatment_type, description, cost, treatment_date
        FROM treatments_3@LINK_S03

        UNION ALL

        -- Site 4 (local)
        SELECT treatment_id, appointment_id, treatment_type, description, cost, treatment_date
        FROM treatments_4;

    v_Row cur%ROWTYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('treatment_id | appointment_id | treatment_type | description | cost | treatment_date');

    OPEN cur;
    LOOP
        FETCH cur INTO v_Row;
        EXIT WHEN cur%NOTFOUND;

        DBMS_OUTPUT.PUT_LINE(v_Row.treatment_id || ' | ' || v_Row.appointment_id || ' | ' || v_Row.treatment_type || ' | ' || v_Row.description || ' | ' || v_Row.cost || ' | ' || TO_CHAR(v_Row.treatment_date, 'YYYY-MM-DD'));
    END LOOP;
    CLOSE cur;
END;
/

-- ===================== BILLING ======================

CREATE OR REPLACE PROCEDURE InsertBilling (
    p_bill_id IN VARCHAR2,
    p_patient_id IN VARCHAR2,
    p_treatment_id IN VARCHAR2,
    p_bill_date IN DATE,
    p_amount IN NUMBER,
    p_payment_method IN VARCHAR2,
    p_payment_status IN VARCHAR2
)
AS
    v_Count NUMBER;
BEGIN
    -- Site 1
    SELECT COUNT(*) INTO v_Count
    FROM treatments_1@LINK_S01
    WHERE treatment_id = p_treatment_id;

    IF v_Count > 0 THEN
        INSERT INTO billing_1@LINK_S01 (bill_id, patient_id, treatment_id, bill_date, amount, payment_method, payment_status)
        VALUES (p_bill_id, p_patient_id, p_treatment_id, p_bill_date, p_amount, p_payment_method, p_payment_status);
        RETURN;
    END IF;

    -- Site 2
    SELECT COUNT(*) INTO v_Count
    FROM treatments_2@LINK_S02
    WHERE treatment_id = p_treatment_id;

    IF v_Count > 0 THEN
        INSERT INTO billing_2@LINK_S02 (bill_id, patient_id, treatment_id, bill_date, amount, payment_method, payment_status)
        VALUES (p_bill_id, p_patient_id, p_treatment_id, p_bill_date, p_amount, p_payment_method, p_payment_status);
        RETURN;
    END IF;

    -- Site 3
    SELECT COUNT(*) INTO v_Count
    FROM treatments_3@LINK_S03
    WHERE treatment_id = p_treatment_id;

    IF v_Count > 0 THEN
        INSERT INTO billing_3@LINK_S03 (bill_id, patient_id, treatment_id, bill_date, amount, payment_method, payment_status)
        VALUES (p_bill_id, p_patient_id, p_treatment_id, p_bill_date, p_amount, p_payment_method, p_payment_status);
        RETURN;
    END IF;

    -- Site 4 (local)
    SELECT COUNT(*) INTO v_Count
    FROM treatments_4
    WHERE treatment_id = p_treatment_id;

    IF v_Count > 0 THEN
        INSERT INTO billing_4 (bill_id, patient_id, treatment_id, bill_date, amount, payment_method, payment_status)
        VALUES (p_bill_id, p_patient_id, p_treatment_id, p_bill_date, p_amount, p_payment_method, p_payment_status);
        RETURN;
    END IF;

    RAISE_APPLICATION_ERROR(-20004, 'Treatment does not exist');
END;
/

CREATE OR REPLACE PROCEDURE GetBilling
AS
    CURSOR cur IS
        -- Site 1
        SELECT bill_id, patient_id, treatment_id, bill_date, amount, payment_method, payment_status
        FROM billing_1@LINK_S01

        UNION ALL

        -- Site 2
        SELECT bill_id, patient_id, treatment_id, bill_date, amount, payment_method, payment_status
        FROM billing_2@LINK_S02

        UNION ALL

        -- Site 3
        SELECT bill_id, patient_id, treatment_id, bill_date, amount, payment_method, payment_status
        FROM billing_3@LINK_S03

        UNION ALL

        -- Site 4 (local)
        SELECT bill_id, patient_id, treatment_id, bill_date, amount, payment_method, payment_status
        FROM billing_4;

    v_Row cur%ROWTYPE;
BEGIN
    DBMS_OUTPUT.PUT_LINE('bill_id | patient_id | treatment_id | bill_date | amount | payment_method | payment_status');

    OPEN cur;
    LOOP
        FETCH cur INTO v_Row;
        EXIT WHEN cur%NOTFOUND;

        DBMS_OUTPUT.PUT_LINE(v_Row.bill_id || ' | ' || v_Row.patient_id || ' | ' || v_Row.treatment_id || ' | ' || TO_CHAR(v_Row.bill_date, 'YYYY-MM-DD') || ' | ' || v_Row.amount || ' | ' || v_Row.payment_method || ' | ' || v_Row.payment_status);
    END LOOP;
    CLOSE cur;
END;
/

-- ===== Test GET procedures =====
SET SERVEROUTPUT ON;

EXEC GetPatient;
EXEC GetDoctor;
EXEC GetAppointment;
EXEC GetTreatment;
EXEC GetBilling;
