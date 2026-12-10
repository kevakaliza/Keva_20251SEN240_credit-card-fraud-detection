-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase VI
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/triggers/03_security_pkg.sql
-- Object     : PACKAGE security_pkg - what every trigger calls
--                check_dml      apply the rule: DENIED -> log + raise error
--                log_attempt    write one DML_AUDIT_LOG row in an
--                               AUTONOMOUS TRANSACTION, so the row is kept
--                               even when the change itself is cancelled
--                set_test_date  simulate another day in THIS session only
--                clear_test_date
--                effective_date the day the rule is judged on
-- Security   : No one else gets EXECUTE on this package, so only the owner
--              (keva_admin) can simulate a date. An employee (keva_clerk)
--              is always judged on the real date. Every simulated decision
--              is marked is_simulated = 'Y' in the log.
-- Errors     : -20100 weekday   -20101 public holiday   -20103 date missing
-- ============================================================================

PROMPT === 03 security_pkg

CREATE OR REPLACE PACKAGE security_pkg AS

  c_err_weekday  CONSTANT PLS_INTEGER := -20100;
  c_err_holiday  CONSTANT PLS_INTEGER := -20101;

  FUNCTION  effective_date RETURN DATE;
  FUNCTION  is_simulated   RETURN VARCHAR2;

  PROCEDURE set_test_date   (p_date IN DATE);
  PROCEDURE clear_test_date;

  PROCEDURE log_attempt (
    p_table     IN dml_audit_log.table_name%TYPE,
    p_operation IN dml_audit_log.operation%TYPE,
    p_result    IN dml_audit_log.result%TYPE,
    p_reason    IN dml_audit_log.reason%TYPE,
    p_rows      IN dml_audit_log.rows_affected%TYPE DEFAULT NULL
  );

  -- Raises -20100 / -20101 if today (or the test date) is not allowed.
  -- p_log_allowed = FALSE: the caller (a compound trigger) logs the ALLOWED
  -- row itself after the statement, with the number of rows changed.
  PROCEDURE check_dml (
    p_table       IN dml_audit_log.table_name%TYPE,
    p_operation   IN dml_audit_log.operation%TYPE,
    p_log_allowed IN BOOLEAN DEFAULT TRUE
  );

END security_pkg;
/
SHOW ERRORS PACKAGE security_pkg

CREATE OR REPLACE PACKAGE BODY security_pkg AS

  g_test_date DATE;      -- NULL = use the real date

  FUNCTION effective_date RETURN DATE IS
  BEGIN
    RETURN NVL(g_test_date, SYSDATE);
  END effective_date;

  FUNCTION is_simulated RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE WHEN g_test_date IS NULL THEN 'N' ELSE 'Y' END;
  END is_simulated;

  PROCEDURE set_test_date (p_date IN DATE) IS
  BEGIN
    IF p_date IS NULL THEN
      RAISE_APPLICATION_ERROR(-20103, 'A test date is required (use clear_test_date to go back to today).');
    END IF;
    g_test_date := p_date;
  END set_test_date;

  PROCEDURE clear_test_date IS
  BEGIN
    g_test_date := NULL;
  END clear_test_date;

  -- --------------------------------------------------------------------------
  -- AUTONOMOUS TRANSACTION: this insert is committed on its own, separately
  -- from the statement that fired the trigger. When the trigger then raises
  -- an error, Oracle undoes the user's change - but not this log row.
  -- --------------------------------------------------------------------------
  PROCEDURE log_attempt (
    p_table     IN dml_audit_log.table_name%TYPE,
    p_operation IN dml_audit_log.operation%TYPE,
    p_result    IN dml_audit_log.result%TYPE,
    p_reason    IN dml_audit_log.reason%TYPE,
    p_rows      IN dml_audit_log.rows_affected%TYPE DEFAULT NULL
  ) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    INSERT INTO dml_audit_log (db_user, os_user, client_host, effective_date, is_simulated,
                               table_name, operation, result, reason, rows_affected)
    VALUES (SYS_CONTEXT('USERENV', 'SESSION_USER'),
            SYS_CONTEXT('USERENV', 'OS_USER'),
            SYS_CONTEXT('USERENV', 'HOST'),
            TRUNC(effective_date), is_simulated,
            p_table, p_operation, p_result, SUBSTR(p_reason, 1, 300), p_rows);
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      -- fail closed: if the attempt cannot be logged, the change is refused
      RAISE_APPLICATION_ERROR(-20099, 'The change was refused because it could not be audited: ' || SQLERRM);
  END log_attempt;

  PROCEDURE check_dml (
    p_table       IN dml_audit_log.table_name%TYPE,
    p_operation   IN dml_audit_log.operation%TYPE,
    p_log_allowed IN BOOLEAN DEFAULT TRUE
  ) IS
    v_day     DATE := effective_date;
    v_status  VARCHAR2(10);
    v_day_txt VARCHAR2(40);
    v_message VARCHAR2(300);
  BEGIN
    v_status  := fn_day_status(v_day);
    v_day_txt := TO_CHAR(v_day, 'fmDay DD Month YYYY', 'NLS_DATE_LANGUAGE=AMERICAN');

    IF v_status = 'ALLOWED' THEN
      IF p_log_allowed THEN
        log_attempt(p_table, p_operation, 'ALLOWED', 'Weekend, not a public holiday: ' || v_day_txt);
      END IF;
      RETURN;
    END IF;

    IF v_status = 'HOLIDAY' THEN
      v_message := 'DENIED: ' || p_operation || ' on ' || p_table || ' is not allowed on '
                || v_day_txt || ' because it is a public holiday (' || fn_holiday_name(v_day) || ').';
      log_attempt(p_table, p_operation, 'DENIED', v_message);
      RAISE_APPLICATION_ERROR(c_err_holiday, v_message);
    END IF;

    v_message := 'DENIED: ' || p_operation || ' on ' || p_table || ' is not allowed on '
              || v_day_txt || ' (a weekday). Changes are allowed only on weekends that are not public holidays.';
    log_attempt(p_table, p_operation, 'DENIED', v_message);
    RAISE_APPLICATION_ERROR(c_err_weekday, v_message);
  END check_dml;

END security_pkg;
/
SHOW ERRORS PACKAGE BODY security_pkg
