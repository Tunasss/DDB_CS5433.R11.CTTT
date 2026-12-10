-- Site 1 (Central Hospital - HQ): run as S01, AFTER 01_create_tables.sql and 03_procedures.sql,
-- and after DB links LINK_S02, LINK_S03, LINK_S04 exist.
-- Note: procedures never COMMIT; the caller commits or rolls back.
SET DEFINE OFF;

-- ===================== APPOINTMENTS =================

-- Only status can be updated.
CREATE OR REPLACE PROCEDURE UpdateAppointment (
    p_appointment_id IN VARCHAR2,
    p_status IN VARCHAR2
)
AS
    v_Count NUMBER;
BEGIN
    -- Site 1 (local)
    SELECT COUNT(*) INTO v_Count
    FROM appointments_1
    WHERE appointment_id = p_appointment_id;

    IF v_Count > 0 THEN
        UPDATE appointments_1
        SET status = p_status
        WHERE appointment_id = p_appointment_id;
        RETURN;
    END IF;

    -- Site 2
    SELECT COUNT(*) INTO v_Count
    FROM appointments_2@LINK_S02
    WHERE appointment_id = p_appointment_id;

    IF v_Count > 0 THEN
        UPDATE appointments_2@LINK_S02
        SET status = p_status
        WHERE appointment_id = p_appointment_id;
        RETURN;
    END IF;

    -- Site 3
    SELECT COUNT(*) INTO v_Count
    FROM appointments_3@LINK_S03
    WHERE appointment_id = p_appointment_id;

    IF v_Count > 0 THEN
        UPDATE appointments_3@LINK_S03
        SET status = p_status
        WHERE appointment_id = p_appointment_id;
        RETURN;
    END IF;

    -- Site 4
    SELECT COUNT(*) INTO v_Count
    FROM appointments_4@LINK_S04
    WHERE appointment_id = p_appointment_id;

    IF v_Count > 0 THEN
        UPDATE appointments_4@LINK_S04
        SET status = p_status
        WHERE appointment_id = p_appointment_id;
        RETURN;
    END IF;

    RAISE_APPLICATION_ERROR(-20203, 'Appointment does not exist');
END;
/

-- ===================== BILLING ======================

-- Only payment_status can be updated.
CREATE OR REPLACE PROCEDURE UpdateBilling (
    p_bill_id IN VARCHAR2,
    p_payment_status IN VARCHAR2
)
AS
    v_Count NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_Count
    FROM billing_1
    WHERE bill_id = p_bill_id;

    IF v_Count > 0 THEN
        UPDATE billing_1
        SET payment_status = p_payment_status
        WHERE bill_id = p_bill_id;
        RETURN;
    END IF;

    SELECT COUNT(*) INTO v_Count
    FROM billing_2@LINK_S02
    WHERE bill_id = p_bill_id;

    IF v_Count > 0 THEN
        UPDATE billing_2@LINK_S02
        SET payment_status = p_payment_status
        WHERE bill_id = p_bill_id;
        RETURN;
    END IF;

    SELECT COUNT(*) INTO v_Count
    FROM billing_3@LINK_S03
    WHERE bill_id = p_bill_id;

    IF v_Count > 0 THEN
        UPDATE billing_3@LINK_S03
        SET payment_status = p_payment_status
        WHERE bill_id = p_bill_id;
        RETURN;
    END IF;

    SELECT COUNT(*) INTO v_Count
    FROM billing_4@LINK_S04
    WHERE bill_id = p_bill_id;

    IF v_Count > 0 THEN
        UPDATE billing_4@LINK_S04
        SET payment_status = p_payment_status
        WHERE bill_id = p_bill_id;
        RETURN;
    END IF;

    RAISE_APPLICATION_ERROR(-20205, 'Bill does not exist');
END;
/

CREATE OR REPLACE PROCEDURE DeleteBilling (
    p_bill_id IN VARCHAR2
)
AS
    v_Count NUMBER;
BEGIN
    -- Site 1 (local)
    SELECT COUNT(*) INTO v_Count
    FROM billing_1
    WHERE bill_id = p_bill_id;

    IF v_Count > 0 THEN
        DELETE FROM billing_1 WHERE bill_id = p_bill_id;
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

    -- Site 4
    SELECT COUNT(*) INTO v_Count
    FROM billing_4@LINK_S04
    WHERE bill_id = p_bill_id;

    IF v_Count > 0 THEN
        DELETE FROM billing_4@LINK_S04 WHERE bill_id = p_bill_id;
        RETURN;
    END IF;

    RAISE_APPLICATION_ERROR(-20205, 'Bill does not exist');
END;
/

-- ===================== SAMPLE CALLS =================
-- Uses the sample rows A209 / B208 (stored at S02).
-- Commented out so running this file only creates the procedures.
--
-- BEGIN
--     UpdateAppointment('A209', 'Completed');
--     UpdateBilling('B208', 'Paid');
--     DeleteBilling('B208');
--     COMMIT;
-- END;
-- /
