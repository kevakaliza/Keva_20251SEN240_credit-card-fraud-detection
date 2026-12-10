-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : tests/05_test_rollback.sql
-- Purpose    : Testing question 5 - prove that a transaction which fails
--              part-way leaves the data unchanged (R01 - R11).
--                screen 1  review_flags fails on the 3rd flag of 3:
--                          the 2 flags already reviewed are undone, no
--                          audit row is left, and the caller's own earlier
--                          (uncommitted) work is NOT lost - only the work
--                          after the procedure's SAVEPOINT is undone.
--                screen 2  register_transaction fails AFTER the payment and
--                          its flags were inserted (a rule with no check
--                          programmed is switched on): payment, flags and
--                          audit rows are all undone.
--                screen 3  SAVEPOINT / ROLLBACK TO / ROLLBACK step by step,
--                          and a fingerprint of the tables before and after
--                          this whole script (must be identical).
--              Output is also written to tests/results/05_test_rollback.log
-- ============================================================================

SET ECHO OFF
SET FEEDBACK OFF
SET VERIFY OFF
SET LINESIZE 200
SET PAGESIZE 100
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SPOOL tests/results/05_test_rollback.log

-- Fingerprint of the data before the tests (kept in substitution variables)
COLUMN fp_before NEW_VALUE fingerprint_before NOPRINT
SELECT (SELECT COUNT(*) FROM transactions) || '/' ||
       (SELECT COUNT(*) FROM fraud_flags)  || '/' ||
       (SELECT COUNT(*) FROM fraud_flags WHERE flag_status = 'OPEN') || '/' ||
       (SELECT COUNT(*) FROM audit_log)    || '/' ||
       (SELECT COUNT(*) FROM accounts)     || '/' ||
       (SELECT SUM(threshold_value) FROM fraud_rules) AS fp_before
FROM dual;

-- =========================================================== screen 1 (R01-R04)
CLEAR SCREEN
@tests/header.sql
DECLARE
  v_flag_a      fraud_flags.flag_id%TYPE;
  v_flag_b      fraud_flags.flag_id%TYPE;
  v_audit_before PLS_INTEGER;
  v_audit_after  PLS_INTEGER;
  v_status      VARCHAR2(30);
  v_count       PLS_INTEGER;
  v_new_acct    accounts.account_id%TYPE;
  v_zip         accounts.zip_code%TYPE;
  v_code        NUMBER := 0;
  v_message     VARCHAR2(4000);
BEGIN
  SELECT MIN(flag_id) INTO v_flag_a FROM fraud_flags WHERE flag_status = 'OPEN';
  SELECT MIN(flag_id) INTO v_flag_b FROM fraud_flags WHERE flag_status = 'OPEN' AND flag_id > v_flag_a;
  SELECT COUNT(*) INTO v_audit_before FROM audit_log;

  test_util.start_suite('Rollback 1: review_flags(' || v_flag_a || ', ' || v_flag_b
                        || ', 0) fails on item 3 of 3');

  -- the caller's own work, done BEFORE the call and not committed yet
  SELECT zip_code INTO v_zip FROM accounts WHERE account_id = 1;
  INSERT INTO accounts (card_hash, card_last4, gender, birth_year, zip_code)
  VALUES ('feedfeedfeedfeed', '0000', 'F', 2000, v_zip)
  RETURNING account_id INTO v_new_acct;

  BEGIN
    fraud_pkg.review_flags(sys.odcinumberlist(v_flag_a, v_flag_b, 0),
                           'CONFIRMED', 'analyst_keva', v_count);
  EXCEPTION
    WHEN OTHERS THEN
      v_code := SQLCODE;
      v_message := SQLERRM;
  END;
  test_util.check_value('R01', 'INVALID', 'batch fails on flag 0 (does not exist)',
                        'ORA-20006', 'ORA' || v_code);
  DBMS_OUTPUT.PUT_LINE(RPAD(' ', 13) || '-> ' || SUBSTR(v_message, 1, 140));

  SELECT (SELECT flag_status FROM fraud_flags WHERE flag_id = v_flag_a) || '/' ||
         (SELECT flag_status FROM fraud_flags WHERE flag_id = v_flag_b)
  INTO   v_status FROM dual;
  test_util.check_value('R02', 'EDGE', 'flags 1 and 2 were reviewed, then undone',
                        'OPEN/OPEN', v_status);

  SELECT COUNT(*) INTO v_audit_after FROM audit_log;
  test_util.check_value('R03', 'EDGE', 'no audit row left behind',
                        '0 new', (v_audit_after - v_audit_before) || ' new');

  SELECT COUNT(*) INTO v_count FROM accounts WHERE account_id = v_new_acct;
  test_util.check_value('R04', 'EDGE', 'caller''s earlier work kept (SAVEPOINT)',
                        '1', TO_CHAR(v_count));

  ROLLBACK;   -- the test removes its own account
  test_util.end_suite;
END;
/
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

-- =========================================================== screen 2 (R05-R08)
CLEAR SCREEN
@tests/header.sql
DECLARE
  v_online_merchant  merchants.merchant_id%TYPE;
  v_large            fraud_rules.threshold_value%TYPE;
  v_txn_before   PLS_INTEGER;
  v_flag_before  PLS_INTEGER;
  v_audit_before PLS_INTEGER;
  v_count        PLS_INTEGER;
  v_txn_id       transactions.transaction_id%TYPE;
  v_flags        PLS_INTEGER;
  v_code         NUMBER := 0;
  v_message      VARCHAR2(4000);
BEGIN
  SELECT MIN(m.merchant_id) INTO v_online_merchant
  FROM   merchants m JOIN merchant_categories c ON c.category_id = m.category_id
  WHERE  c.category_code = 'shopping_net';
  SELECT threshold_value INTO v_large FROM fraud_rules WHERE rule_code = 'LARGE_AMOUNT';

  -- An active rule that has no check written in fn_rule_matches. It gets the
  -- highest rule_id, so pr_apply_rules reaches it AFTER the payment row and
  -- the HIGH_AMOUNT, LARGE_AMOUNT and NIGHT_ONLINE flags are inserted.
  INSERT INTO fraud_rules (rule_code, rule_name, description, threshold_value, risk_weight)
  VALUES ('TEST_NO_CHECK', 'Test rule with no check', 'Rollback test only', NULL, 1);

  SELECT COUNT(*) INTO v_txn_before   FROM transactions;
  SELECT COUNT(*) INTO v_flag_before  FROM fraud_flags;
  SELECT COUNT(*) INTO v_audit_before FROM audit_log;

  test_util.start_suite('Rollback 2: register_transaction fails part-way (rule TEST_NO_CHECK)');

  BEGIN
    fraud_pkg.register_transaction('feed' || LPAD('301', 28, '0'), 1, v_online_merchant,
                                   DATE '2020-12-31' + 150/1440, v_large + 500,
                                   v_txn_id, v_flags);
  EXCEPTION
    WHEN OTHERS THEN
      v_code := SQLCODE;
      v_message := SQLERRM;
  END;
  test_util.check_value('R05', 'INVALID', 'payment fails at the 4th rule',
                        'ORA-20002', 'ORA' || v_code);
  DBMS_OUTPUT.PUT_LINE(RPAD(' ', 13) || '-> ' || SUBSTR(v_message, 1, 140));

  SELECT COUNT(*) INTO v_count FROM transactions;
  test_util.check_value('R06', 'EDGE', 'payment row undone',
                        '0 new', (v_count - v_txn_before) || ' new');
  SELECT COUNT(*) INTO v_count FROM fraud_flags;
  test_util.check_value('R07', 'EDGE', 'its flags (2 or 3) undone',
                        '0 new', (v_count - v_flag_before) || ' new');
  SELECT COUNT(*) INTO v_count FROM audit_log;
  test_util.check_value('R08', 'EDGE', 'their audit rows undone',
                        '0 new', (v_count - v_audit_before) || ' new');

  ROLLBACK;   -- removes the test rule
  test_util.end_suite;
END;
/
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

-- =========================================================== screen 3 (R09-R11)
CLEAR SCREEN
@tests/header.sql
DECLARE
  v_flag_a  fraud_flags.flag_id%TYPE;
  v_flag_b  fraud_flags.flag_id%TYPE;
  v_old     fraud_flags.flag_status%TYPE;
  v_status  VARCHAR2(30);

  FUNCTION statuses RETURN VARCHAR2 IS
    v VARCHAR2(30);
  BEGIN
    SELECT (SELECT flag_status FROM fraud_flags WHERE flag_id = v_flag_a) || '/' ||
           (SELECT flag_status FROM fraud_flags WHERE flag_id = v_flag_b)
    INTO v FROM dual;
    RETURN v;
  END;
BEGIN
  SELECT MIN(flag_id) INTO v_flag_a FROM fraud_flags WHERE flag_status = 'OPEN';
  SELECT MIN(flag_id) INTO v_flag_b FROM fraud_flags WHERE flag_status = 'OPEN' AND flag_id > v_flag_a;
  test_util.start_suite('Rollback 3: SAVEPOINT a -> review flag ' || v_flag_a
                        || ' -> SAVEPOINT b -> review flag ' || v_flag_b);

  SAVEPOINT sp_test_a;
  pr_review_flag(v_flag_a, 'CONFIRMED', 'analyst_keva', v_old);
  SAVEPOINT sp_test_b;
  pr_review_flag(v_flag_b, 'DISMISSED', 'analyst_keva', v_old);
  test_util.check_value('R09', 'NORMAL', 'after both reviews', 'CONFIRMED/DISMISSED', statuses);

  ROLLBACK TO sp_test_b;
  test_util.check_value('R10', 'EDGE', 'ROLLBACK TO sp_test_b: only 2nd undone',
                        'CONFIRMED/OPEN', statuses);

  ROLLBACK;
  test_util.check_value('R11', 'EDGE', 'ROLLBACK: both undone', 'OPEN/OPEN', statuses);
  test_util.end_suite;
END;
/

PROMPT
PROMPT === Fingerprint: payments/flags/open flags/audit rows/accounts/sum of thresholds
COLUMN fp_after NEW_VALUE fingerprint_after NOPRINT
SELECT (SELECT COUNT(*) FROM transactions) || '/' ||
       (SELECT COUNT(*) FROM fraud_flags)  || '/' ||
       (SELECT COUNT(*) FROM fraud_flags WHERE flag_status = 'OPEN') || '/' ||
       (SELECT COUNT(*) FROM audit_log)    || '/' ||
       (SELECT COUNT(*) FROM accounts)     || '/' ||
       (SELECT SUM(threshold_value) FROM fraud_rules) AS fp_after
FROM dual;
COLUMN before FORMAT A40
COLUMN after  FORMAT A40
COLUMN result FORMAT A6
SELECT '&fingerprint_before' AS before,
       '&fingerprint_after'  AS after,
       CASE WHEN '&fingerprint_before' = '&fingerprint_after' THEN 'PASS' ELSE 'FAIL' END AS result
FROM dual;
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

SPOOL OFF
