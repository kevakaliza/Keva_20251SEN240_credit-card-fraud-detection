-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/procedures/08_pr_review_flag.sql   (run order 08)
-- Object     : PROCEDURE pr_review_flag
-- Task       : An analyst closes an OPEN flag as CONFIRMED (real fraud) or
--              DISMISSED (false alarm). Records who reviewed it and when,
--              and writes the AUDIT_LOG row (old status -> new status).
-- Parameters : p_flag_id     IN   flag to review
--              p_new_status  IN   'CONFIRMED' or 'DISMISSED' (any case)
--              p_reviewed_by IN   analyst name
--              p_old_status  OUT  status before the review (always OPEN)
-- Transaction: SAVEPOINT + ROLLBACK TO on error; the flag row is locked
--              (SELECT ... FOR UPDATE) so two analysts cannot review the
--              same flag at once. NO COMMIT: the caller commits.
-- Errors     : -20012 input missing | -20004 status not allowed
--              -20013 reviewer name too long | -20006 flag not found
--              -20005 flag already reviewed | -20099 unexpected
-- ============================================================================

PROMPT === 08 pr_review_flag

CREATE OR REPLACE PROCEDURE pr_review_flag (
  p_flag_id     IN  fraud_flags.flag_id%TYPE,
  p_new_status  IN  fraud_flags.flag_status%TYPE,
  p_reviewed_by IN  fraud_flags.reviewed_by%TYPE,
  p_old_status  OUT fraud_flags.flag_status%TYPE
)
IS
  v_new_status   fraud_flags.flag_status%TYPE;
  v_reviewed_by  fraud_flags.reviewed_by%TYPE;
  v_old_status   fraud_flags.flag_status%TYPE;
  e_missing_input     EXCEPTION;
  e_invalid_status    EXCEPTION;
  e_flag_not_found    EXCEPTION;
  e_already_reviewed  EXCEPTION;
BEGIN
  SAVEPOINT sp_review_flag;

  IF p_flag_id IS NULL OR TRIM(p_new_status) IS NULL OR TRIM(p_reviewed_by) IS NULL THEN
    RAISE e_missing_input;
  END IF;

  -- Checked before it is stored in v_new_status, so a long wrong word
  -- gets the "status not allowed" message, not "too long".
  IF UPPER(TRIM(p_new_status)) NOT IN (fraud_const_pkg.c_status_confirmed,
                                       fraud_const_pkg.c_status_dismissed) THEN
    RAISE e_invalid_status;
  END IF;
  v_new_status  := UPPER(TRIM(p_new_status));
  v_reviewed_by := TRIM(p_reviewed_by);            -- VALUE_ERROR if too long

  BEGIN
    SELECT flag_status
    INTO   v_old_status
    FROM   fraud_flags
    WHERE  flag_id = p_flag_id
    FOR UPDATE;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE e_flag_not_found;
  END;

  IF v_old_status <> fraud_const_pkg.c_status_open THEN
    RAISE e_already_reviewed;
  END IF;

  UPDATE fraud_flags
  SET    flag_status = v_new_status,
         reviewed_at = SYSDATE,
         reviewed_by = v_reviewed_by
  WHERE  flag_id = p_flag_id;

  INSERT INTO audit_log (flag_id, action, old_status, new_status)
  VALUES (p_flag_id, fraud_const_pkg.c_action_update, v_old_status, v_new_status);

  p_old_status := v_old_status;

EXCEPTION
  WHEN e_missing_input THEN
    ROLLBACK TO sp_review_flag;
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_missing_input,
      'Flag id, new status and reviewer name are all required.');
  WHEN e_invalid_status THEN
    ROLLBACK TO sp_review_flag;
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_invalid_status,
      'Status ' || UPPER(TRIM(p_new_status)) || ' is not allowed. A review must set '
      || fraud_const_pkg.c_status_confirmed || ' or ' || fraud_const_pkg.c_status_dismissed || '.');
  WHEN VALUE_ERROR THEN
    ROLLBACK TO sp_review_flag;
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_value_too_long,
      'The reviewer name is longer than the REVIEWED_BY column allows.');
  WHEN e_flag_not_found THEN
    ROLLBACK TO sp_review_flag;
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_flag_not_found,
      'Flag ' || p_flag_id || ' does not exist.');
  WHEN e_already_reviewed THEN
    ROLLBACK TO sp_review_flag;
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_already_reviewed,
      'Flag ' || p_flag_id || ' was already reviewed (status ' || v_old_status || ').');
  WHEN OTHERS THEN
    ROLLBACK TO sp_review_flag;
    IF SQLCODE BETWEEN -20999 AND -20000 THEN
      RAISE;
    END IF;
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_unexpected,
      'pr_review_flag failed: ' || SQLERRM);
END pr_review_flag;
/
SHOW ERRORS PROCEDURE pr_review_flag
