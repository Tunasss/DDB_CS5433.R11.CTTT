-- Site 4 (Southside Clinic): run as S04, AFTER 01_create_tables.sql and 03_procedures.sql,
-- and after the DB links to the other three sites exist.
-- Note: procedures never COMMIT; the caller commits or rolls back.
-- Every procedure also deletes the dependent rows (cascade).
SET DEFINE OFF;

-- ===================== BILLING ======================

CREATE OR REPLACE PROCEDURE DeleteBilling (
    p_bill_id IN VARCHAR2
)
AS
    v_Count NUMBER;
BEGIN
    -- Site 1
    SELECT COUNT(*) INTO v_Count
    FROM billing_1@LINK_S01
    WHERE bill_id = p_bill_id;

    IF v_Count > 0 THEN
        DELETE FROM billing_1@LINK_S01 WHERE bill_id = p_bill_id;
        RETURN;
    END IF;

    -- Site 2
    SELECT COUNT(*) INTO v_Count
    FROM billing_2@LINK_S02
    WHERE bill_id = p_bill_id;

    IF v_Count > 0 THEN
        DELETE FROM billing_2@LINK_S02 WHERE bill_id = p_bill_id;
        RETURN;
    END IF;

    -- Site 3
    SELECT COUNT(*) INTO v_Count
    FROM billing_3@LINK_S03
    WHERE bill_id = p_bill_id;

    IF v_Count > 0 THEN
        DELETE FROM billing_3@LINK_S03 WHERE bill_id = p_bill_id;
        RETURN;
    END IF;

    -- Site 4 (local)
    SELECT COUNT(*) INTO v_Count
    FROM billing_4
    WHERE bill_id = p_bill_id;

    IF v_Count > 0 THEN
        DELETE FROM billing_4 WHERE bill_id = p_bill_id;
        RETURN;
    END IF;

    RAISE_APPLICATION_ERROR(-20205, 'Bill does not exist');
END;
/

-- ===================== TREATMENTS ===================

CREATE OR REPLACE PROCEDURE DeleteTreatment (
    p_treatment_id IN VARCHAR2
)
AS
    v_Count NUMBER;
BEGIN
    -- Site 1
    SELECT COUNT(*) INTO v_Count
    FROM treatments_1@LINK_S01
    WHERE treatment_id = p_treatment_id;

    IF v_Count > 0 THEN
        DELETE FROM billing_1@LINK_S01 WHERE treatment_id = p_treatment_id;
        DELETE FROM treatments_1@LINK_S01 WHERE treatment_id = p_treatment_id;
        RETURN;
    END IF;

    -- Site 2
    SELECT COUNT(*) INTO v_Count
    FROM treatments_2@LINK_S02
    WHERE treatment_id = p_treatment_id;

    IF v_Count > 0 THEN
        DELETE FROM billing_2@LINK_S02 WHERE treatment_id = p_treatment_id;
        DELETE FROM treatments_2@LINK_S02 WHERE treatment_id = p_treatment_id;
        RETURN;
    END IF;

    -- Site 3
    SELECT COUNT(*) INTO v_Count
    FROM treatments_3@LINK_S03
    WHERE treatment_id = p_treatment_id;

    IF v_Count > 0 THEN
        DELETE FROM billing_3@LINK_S03 WHERE treatment_id = p_treatment_id;
        DELETE FROM treatments_3@LINK_S03 WHERE treatment_id = p_treatment_id;
        RETURN;
    END IF;

    -- Site 4 (local)
    SELECT COUNT(*) INTO v_Count
    FROM treatments_4
    WHERE treatment_id = p_treatment_id;

    IF v_Count > 0 THEN
        DELETE FROM billing_4 WHERE treatment_id = p_treatment_id;
        DELETE FROM treatments_4 WHERE treatment_id = p_treatment_id;
        RETURN;
    END IF;

    RAISE_APPLICATION_ERROR(-20204, 'Treatment does not exist');
END;
/

-- ===================== APPOINTMENTS =================

CREATE OR REPLACE PROCEDURE DeleteAppointment (
    p_appointment_id IN VARCHAR2
)
AS
    v_Count NUMBER;
BEGIN
    -- Site 1
    SELECT COUNT(*) INTO v_Count
    FROM appointments_1@LINK_S01
    WHERE appointment_id = p_appointment_id;

    IF v_Count > 0 THEN
        DELETE FROM billing_1@LINK_S01
        WHERE treatment_id IN (
            SELECT treatment_id FROM treatments_1@LINK_S01 WHERE appointment_id = p_appointment_id
        );

        DELETE FROM treatments_1@LINK_S01 WHERE appointment_id = p_appointment_id;
        DELETE FROM appointments_1@LINK_S01 WHERE appointment_id = p_appointment_id;
        RETURN;
    END IF;

    -- Site 2
    SELECT COUNT(*) INTO v_Count
    FROM appointments_2@LINK_S02
    WHERE appointment_id = p_appointment_id;

    IF v_Count > 0 THEN
        DELETE FROM billing_2@LINK_S02
        WHERE treatment_id IN (
            SELECT treatment_id FROM treatments_2@LINK_S02 WHERE appointment_id = p_appointment_id
        );

        DELETE FROM treatments_2@LINK_S02 WHERE appointment_id = p_appointment_id;
        DELETE FROM appointments_2@LINK_S02 WHERE appointment_id = p_appointment_id;
        RETURN;
    END IF;

    -- Site 3
    SELECT COUNT(*) INTO v_Count
    FROM appointments_3@LINK_S03
    WHERE appointment_id = p_appointment_id;

    IF v_Count > 0 THEN
        DELETE FROM billing_3@LINK_S03
        WHERE treatment_id IN (
            SELECT treatment_id FROM treatments_3@LINK_S03 WHERE appointment_id = p_appointment_id
        );

        DELETE FROM treatments_3@LINK_S03 WHERE appointment_id = p_appointment_id;
        DELETE FROM appointments_3@LINK_S03 WHERE appointment_id = p_appointment_id;
        RETURN;
    END IF;

    -- Site 4 (local)
    SELECT COUNT(*) INTO v_Count
    FROM appointments_4
    WHERE appointment_id = p_appointment_id;

    IF v_Count > 0 THEN
        DELETE FROM billing_4
        WHERE treatment_id IN (
            SELECT treatment_id FROM treatments_4 WHERE appointment_id = p_appointment_id
        );

        DELETE FROM treatments_4 WHERE appointment_id = p_appointment_id;
        DELETE FROM appointments_4 WHERE appointment_id = p_appointment_id;
        RETURN;
    END IF;

    RAISE_APPLICATION_ERROR(-20203, 'Appointment does not exist');
END;
/

-- ===================== DOCTORS ======================

-- Cascades: billing -> treatments -> appointments -> doctor.
-- Derived fragmentation keeps all of them on the doctor's site.
CREATE OR REPLACE PROCEDURE DeleteDoctor (
    p_doctor_id IN VARCHAR2
)
AS
    v_Count NUMBER;
BEGIN
    -- Site 1
    SELECT COUNT(*) INTO v_Count
    FROM doctors_1@LINK_S01
    WHERE doctor_id = p_doctor_id;

    IF v_Count > 0 THEN
        DELETE FROM billing_1@LINK_S01
        WHERE treatment_id IN (
            SELECT t.treatment_id
            FROM treatments_1@LINK_S01 t
            JOIN appointments_1@LINK_S01 a ON a.appointment_id = t.appointment_id
            WHERE a.doctor_id = p_doctor_id
        );

        DELETE FROM treatments_1@LINK_S01
        WHERE appointment_id IN (
            SELECT appointment_id FROM appointments_1@LINK_S01 WHERE doctor_id = p_doctor_id
        );

        DELETE FROM appointments_1@LINK_S01 WHERE doctor_id = p_doctor_id;
        DELETE FROM doctors_1@LINK_S01 WHERE doctor_id = p_doctor_id;
        RETURN;
    END IF;

    -- Site 2
    SELECT COUNT(*) INTO v_Count
    FROM doctors_2@LINK_S02
    WHERE doctor_id = p_doctor_id;

    IF v_Count > 0 THEN
        DELETE FROM billing_2@LINK_S02
        WHERE treatment_id IN (
            SELECT t.treatment_id
            FROM treatments_2@LINK_S02 t
            JOIN appointments_2@LINK_S02 a ON a.appointment_id = t.appointment_id
            WHERE a.doctor_id = p_doctor_id
        );

        DELETE FROM treatments_2@LINK_S02
        WHERE appointment_id IN (
            SELECT appointment_id FROM appointments_2@LINK_S02 WHERE doctor_id = p_doctor_id
        );

        DELETE FROM appointments_2@LINK_S02 WHERE doctor_id = p_doctor_id;
        DELETE FROM doctors_2@LINK_S02 WHERE doctor_id = p_doctor_id;
        RETURN;
    END IF;

    -- Site 3
    SELECT COUNT(*) INTO v_Count
    FROM doctors_3@LINK_S03
    WHERE doctor_id = p_doctor_id;

    IF v_Count > 0 THEN
        DELETE FROM billing_3@LINK_S03
        WHERE treatment_id IN (
            SELECT t.treatment_id
            FROM treatments_3@LINK_S03 t
            JOIN appointments_3@LINK_S03 a ON a.appointment_id = t.appointment_id
            WHERE a.doctor_id = p_doctor_id
        );

        DELETE FROM treatments_3@LINK_S03
        WHERE appointment_id IN (
            SELECT appointment_id FROM appointments_3@LINK_S03 WHERE doctor_id = p_doctor_id
        );

        DELETE FROM appointments_3@LINK_S03 WHERE doctor_id = p_doctor_id;
        DELETE FROM doctors_3@LINK_S03 WHERE doctor_id = p_doctor_id;
        RETURN;
    END IF;

    -- Site 4 (local)
    SELECT COUNT(*) INTO v_Count
    FROM doctors_4
    WHERE doctor_id = p_doctor_id;

    IF v_Count > 0 THEN
        DELETE FROM billing_4
        WHERE treatment_id IN (
            SELECT t.treatment_id
            FROM treatments_4 t
            JOIN appointments_4 a ON a.appointment_id = t.appointment_id
            WHERE a.doctor_id = p_doctor_id
        );

        DELETE FROM treatments_4
        WHERE appointment_id IN (
            SELECT appointment_id FROM appointments_4 WHERE doctor_id = p_doctor_id
        );

        DELETE FROM appointments_4 WHERE doctor_id = p_doctor_id;
        DELETE FROM doctors_4 WHERE doctor_id = p_doctor_id;
        RETURN;
    END IF;

    RAISE_APPLICATION_ERROR(-20202, 'Doctor does not exist');
END;
/

-- ===================== PATIENTS =====================

CREATE OR REPLACE PROCEDURE DeletePatient (
    p_patient_id IN VARCHAR2
)
AS
    v_Count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_Count
    FROM patients_hc@LINK_S01
    WHERE patient_id = p_patient_id;

    IF v_Count = 0 THEN
        RAISE_APPLICATION_ERROR(-20201, 'Patient does not exist');
    END IF;

    -- Site 1
    DELETE FROM billing_1@LINK_S01 WHERE patient_id = p_patient_id;

    DELETE FROM treatments_1@LINK_S01
    WHERE appointment_id IN (
        SELECT appointment_id FROM appointments_1@LINK_S01 WHERE patient_id = p_patient_id
    );

    DELETE FROM appointments_1@LINK_S01 WHERE patient_id = p_patient_id;

    -- Site 2
    DELETE FROM billing_2@LINK_S02 WHERE patient_id = p_patient_id;

    DELETE FROM treatments_2@LINK_S02
    WHERE appointment_id IN (
        SELECT appointment_id FROM appointments_2@LINK_S02 WHERE patient_id = p_patient_id
    );

    DELETE FROM appointments_2@LINK_S02 WHERE patient_id = p_patient_id;

    -- Site 3
    DELETE FROM billing_3@LINK_S03 WHERE patient_id = p_patient_id;

    DELETE FROM treatments_3@LINK_S03
    WHERE appointment_id IN (
        SELECT appointment_id FROM appointments_3@LINK_S03 WHERE patient_id = p_patient_id
    );

    DELETE FROM appointments_3@LINK_S03 WHERE patient_id = p_patient_id;

    -- Site 4 (local)
    DELETE FROM billing_4 WHERE patient_id = p_patient_id;

    DELETE FROM treatments_4
    WHERE appointment_id IN (
        SELECT appointment_id FROM appointments_4 WHERE patient_id = p_patient_id
    );

    DELETE FROM appointments_4 WHERE patient_id = p_patient_id;

    -- PATIENTS_INSURANCE only at HQ, deleted after the Insurance bills are gone
    DELETE FROM patients_insurance@LINK_S01 WHERE patient_id = p_patient_id;

    -- PATIENTS_HC is replicated on all four sites
    DELETE FROM patients_hc@LINK_S02 WHERE patient_id = p_patient_id;
    DELETE FROM patients_hc@LINK_S03 WHERE patient_id = p_patient_id;
    DELETE FROM patients_hc WHERE patient_id = p_patient_id;
    DELETE FROM patients_hc@LINK_S01 WHERE patient_id = p_patient_id;
END;
/

-- ===================== SAMPLE CALLS =================
-- Uses the sample rows stored at S04.
-- Commented out so running this file only creates the procedures.
--
-- BEGIN
--     DeleteBilling('B210');
--     DeleteTreatment('T210');
--     DeleteAppointment('A211');
--     DeleteDoctor('D018');
--     DeletePatient('P060');
--     COMMIT;
-- END;
-- /
