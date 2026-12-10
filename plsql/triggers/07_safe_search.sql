-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase VI
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/triggers/07_safe_search.sql
-- Object     : PROCEDURE pr_search_flags - Task 6, SQL injection
-- Purpose    : The analysts' flag search screen lets the user type a
--              status, a rule code and the column to sort by. That is the
--              one place in the project where SQL is built at run time
--              (dynamic SQL), so it is where SQL injection could happen.
--              Two kinds of input, two defences:
--                * VALUES (status, rule code) are never pasted into the SQL
--                  text: they are passed as BIND VARIABLES (:status, :rule).
--                  Whatever the user types is only ever a value to compare,
--                  never SQL. "OPEN' OR '1'='1" just finds no flag.
--                * A COLUMN NAME cannot be a bind variable, so it is checked
--                  twice: DBMS_ASSERT.SIMPLE_SQL_NAME (must be a plain name)
--                  and a whitelist of the columns that may be sorted on.
--                  "flag_id; DROP TABLE x" or "(SELECT ...)" is refused.
--              The unsafe version (text concatenation) is NOT in the
--              database; tests/07_test_security.sql shows what it would do.
-- Errors     : -20102 sort column not allowed
-- ============================================================================

PROMPT === 07 pr_search_flags (safe dynamic SQL)

CREATE OR REPLACE PROCEDURE pr_search_flags (
  p_status      IN  VARCHAR2,
  p_rule_code   IN  VARCHAR2 DEFAULT NULL,
  p_sort_column IN  VARCHAR2 DEFAULT 'FLAG_ID',
  p_found       OUT NUMBER,
  p_first_ids   OUT VARCHAR2
)
IS
  v_sort  VARCHAR2(30);
  v_sql   VARCHAR2(1000);
  v_cur   SYS_REFCURSOR;
  v_id    fraud_flags.flag_id%TYPE;
  e_bad_column EXCEPTION;
BEGIN
  -- 1. the sort column: a plain SQL name AND one of the allowed columns
  BEGIN
    v_sort := UPPER(DBMS_ASSERT.SIMPLE_SQL_NAME(TRIM(p_sort_column)));
  EXCEPTION
    WHEN OTHERS THEN            -- ORA-44003 invalid SQL name
      RAISE e_bad_column;
  END;
  IF v_sort NOT IN ('FLAG_ID', 'TRANSACTION_ID', 'FLAGGED_AT', 'FLAG_STATUS') THEN
    RAISE e_bad_column;
  END IF;

  -- 2. the values: bind variables only
  v_sql := 'SELECT f.flag_id FROM fraud_flags f JOIN fraud_rules r ON r.rule_id = f.rule_id'
        || ' WHERE f.flag_status = :status'
        || ' AND (:rule IS NULL OR r.rule_code = :rule)'
        || ' ORDER BY f.' || v_sort;

  p_found := 0;
  OPEN v_cur FOR v_sql USING p_status, p_rule_code, p_rule_code;
  LOOP
    FETCH v_cur INTO v_id;
    EXIT WHEN v_cur%NOTFOUND;
    p_found := p_found + 1;
    IF p_found <= 3 THEN
      p_first_ids := p_first_ids || CASE WHEN p_found > 1 THEN ', ' END || v_id;
    END IF;
  END LOOP;
  CLOSE v_cur;

EXCEPTION
  WHEN e_bad_column THEN
    RAISE_APPLICATION_ERROR(-20102,
      'Sorting by "' || SUBSTR(p_sort_column, 1, 40) || '" is not allowed. '
      || 'Choose FLAG_ID, TRANSACTION_ID, FLAGGED_AT or FLAG_STATUS.');
  WHEN OTHERS THEN
    IF v_cur%ISOPEN THEN CLOSE v_cur; END IF;
    IF SQLCODE BETWEEN -20999 AND -20000 THEN RAISE; END IF;
    RAISE_APPLICATION_ERROR(-20099, 'pr_search_flags failed: ' || SQLERRM);
END pr_search_flags;
/
SHOW ERRORS PROCEDURE pr_search_flags
