-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : tests/00_test_util.sql
-- Object     : PACKAGE test_util  (testing helper, not part of the system)
-- Purpose    : Records every test the same way, so a reader can compare
--              the expected result with the actual result on one line:
--
--   ID   TYPE    TEST CASE                                 EXPECTED     ACTUAL       RESULT
--   F01  NORMAL  fn_get_rule_id('HIGH_AMOUNT')             1            1            PASS
--   F04  INVALID fn_get_rule_id('NO_SUCH_RULE')            ORA-20002    ORA-20002    PASS
--                -> ORA-20002: Fraud rule NO_SUCH_RULE does not exist.
--
--              check_value  compares two values
--              expect_error runs a PL/SQL block that SHOULD fail and
--                           compares the error number; the message the user
--                           would see is printed under the line.
--              The test scripts SPOOL this output to tests/results/*.log.
-- ============================================================================

SET FEEDBACK ON
PROMPT === test_util (helper for the Phase V tests)

CREATE OR REPLACE PACKAGE test_util AS
  PROCEDURE start_suite  (p_title IN VARCHAR2);
  PROCEDURE check_value  (p_id IN VARCHAR2, p_kind IN VARCHAR2, p_case IN VARCHAR2,
                          p_expected IN VARCHAR2, p_actual IN VARCHAR2);
  PROCEDURE expect_error (p_id IN VARCHAR2, p_kind IN VARCHAR2, p_case IN VARCHAR2,
                          p_expected_code IN NUMBER, p_block IN VARCHAR2);
  PROCEDURE end_suite;
END test_util;
/
SHOW ERRORS PACKAGE test_util

CREATE OR REPLACE PACKAGE BODY test_util AS
  g_pass PLS_INTEGER := 0;
  g_fail PLS_INTEGER := 0;

  PROCEDURE print_line (p_id VARCHAR2, p_kind VARCHAR2, p_case VARCHAR2,
                        p_expected VARCHAR2, p_actual VARCHAR2, p_ok BOOLEAN) IS
  BEGIN
    IF p_ok THEN g_pass := g_pass + 1; ELSE g_fail := g_fail + 1; END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_id, 5) || RPAD(p_kind, 8) || RPAD(SUBSTR(p_case, 1, 44), 46)
      || RPAD(NVL(SUBSTR(p_expected, 1, 15), '(null)'), 16)
      || RPAD(NVL(SUBSTR(p_actual,   1, 15), '(null)'), 16)
      || CASE WHEN p_ok THEN 'PASS' ELSE 'FAIL' END);
  END print_line;

  PROCEDURE start_suite (p_title IN VARCHAR2) IS
  BEGIN
    g_pass := 0;
    g_fail := 0;
    DBMS_OUTPUT.PUT_LINE('=== ' || p_title);
    DBMS_OUTPUT.PUT_LINE(RPAD('ID', 5) || RPAD('TYPE', 8) || RPAD('TEST CASE', 46)
      || RPAD('EXPECTED', 16) || RPAD('ACTUAL', 16) || 'RESULT');
  END start_suite;

  PROCEDURE check_value (p_id IN VARCHAR2, p_kind IN VARCHAR2, p_case IN VARCHAR2,
                         p_expected IN VARCHAR2, p_actual IN VARCHAR2) IS
  BEGIN
    print_line(p_id, p_kind, p_case, p_expected, p_actual,
               (p_expected = p_actual) OR (p_expected IS NULL AND p_actual IS NULL));
  END check_value;

  PROCEDURE expect_error (p_id IN VARCHAR2, p_kind IN VARCHAR2, p_case IN VARCHAR2,
                          p_expected_code IN NUMBER, p_block IN VARCHAR2) IS
    v_code    NUMBER := 0;
    v_message VARCHAR2(4000);
  BEGIN
    BEGIN
      EXECUTE IMMEDIATE p_block;
    EXCEPTION
      WHEN OTHERS THEN
        v_code    := SQLCODE;
        v_message := SQLERRM;
    END;
    print_line(p_id, p_kind, p_case,
               'ORA' || TO_CHAR(p_expected_code),
               CASE WHEN v_code = 0 THEN 'no error' ELSE 'ORA' || TO_CHAR(v_code) END,
               v_code = p_expected_code);
    IF v_message IS NOT NULL THEN
      DBMS_OUTPUT.PUT_LINE(RPAD(' ', 13) || '-> ' || SUBSTR(v_message, 1, 140));
    END IF;
  END expect_error;

  PROCEDURE end_suite IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('--- ' || (g_pass + g_fail) || ' tests: ' || g_pass
      || ' passed, ' || g_fail || ' failed');
  END end_suite;
END test_util;
/
SHOW ERRORS PACKAGE BODY test_util
