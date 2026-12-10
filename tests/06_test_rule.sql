-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase VI
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : tests/06_test_rule.sql
-- Purpose    : Tests of the weekday / holiday rule (D, W, E, H tests).
--              The rule depends on today's date, so the tests choose the
--              day with security_pkg.set_test_date - a session-only setting
--              that only the owner can use (Testing question 7):
--                screen 1  the day functions on fixed dates
--                screen 2  a weekday: INSERT, UPDATE, DELETE denied
--                screen 3  a weekend: allowed; a holiday: denied
--                screen 4  the audit log of all these attempts
--              Every change is rolled back; the audit rows stay (they are
--              written in an autonomous transaction).
--              Output is also written to tests/results/06_test_rule.log
-- ============================================================================

SET ECHO OFF
SET FEEDBACK OFF
SET VERIFY OFF
SET LINESIZE 200
SET PAGESIZE 100
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SPOOL tests/results/06_test_rule.log

-- =========================================================== screen 1 (D01-D12)
CLEAR SCREEN
@tests/header.sql
BEGIN
  test_util.start_suite('fn_day_status / fn_holiday_name / fn_upcoming_holiday_count on fixed dates');
  test_util.check_value('D01', 'NORMAL', 'Thu 2026-12-10',                    'WEEKDAY', fn_day_status(DATE '2026-12-10'));
  test_util.check_value('D02', 'NORMAL', 'Sat 2026-12-12',                    'ALLOWED', fn_day_status(DATE '2026-12-12'));
  test_util.check_value('D03', 'NORMAL', 'Sun 2026-12-13',                    'ALLOWED', fn_day_status(DATE '2026-12-13'));
  test_util.check_value('D04', 'NORMAL', 'Fri 2026-12-25 Christmas',          'HOLIDAY', fn_day_status(DATE '2026-12-25'));
  test_util.check_value('D05', 'EDGE',   'Sat 2026-12-26 Boxing Day (weekend)', 'HOLIDAY', fn_day_status(DATE '2026-12-26'));
  test_util.check_value('D06', 'EDGE',   'Sat 2027-01-02 (new year)',         'HOLIDAY', fn_day_status(DATE '2027-01-02'));
  test_util.check_value('D07', 'EDGE',   'Sat 2026-12-12 at 23:59:59',        'ALLOWED',
                        fn_day_status(TO_DATE('2026-12-12 23:59:59', 'YYYY-MM-DD HH24:MI:SS')));
  test_util.check_value('D08', 'NORMAL', 'holiday name of 2026-12-25',        'Christmas Day', fn_holiday_name(DATE '2026-12-25'));
  test_util.check_value('D09', 'EDGE',   'holidays 2026-11-30 .. 2026-12-29',  '2', TO_CHAR(fn_upcoming_holiday_count(DATE '2026-11-30')));
  test_util.check_value('D10', 'EDGE',   'holidays 2026-12-20 .. 2027-01-19',  '4', TO_CHAR(fn_upcoming_holiday_count(DATE '2026-12-20')));
  test_util.check_value('D11', 'EDGE',   'holidays 2027-01-31 .. 2027-02-27',  '1', TO_CHAR(fn_upcoming_holiday_count(DATE '2027-01-31')));
  test_util.expect_error('D12', 'INVALID', 'date NULL', -20103,
    'DECLARE v VARCHAR2(10); BEGIN v := fn_day_status(NULL); END;');
  test_util.end_suite;
END;
/
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

-- =========================================================== screen 2 (W01-W06)
CLEAR SCREEN
@tests/header.sql
DECLARE
  v_mark         NUMBER;
  v_txn_before   NUMBER;
  v_count        NUMBER;
BEGIN
  SELECT NVL(MAX(audit_id), 0) INTO v_mark FROM dml_audit_log;
  SELECT COUNT(*) INTO v_txn_before   FROM transactions;
  security_pkg.set_test_date(DATE '2026-12-10' + 10/24);       -- Thursday 10:00
  test_util.start_suite('WEEKDAY  Thursday 10 December 2026: every change must be DENIED (-20100)');

  test_util.expect_error('W01', 'INVALID', 'INSERT INTO transactions', -20100,
    'BEGIN INSERT INTO transactions (trans_num, account_id, merchant_id, trans_datetime, amount) '
    || 'VALUES (''cafe'' || LPAD(''601'', 28, ''0''), 1, 1, SYSDATE - 1, 10); END;');
  test_util.expect_error('W02', 'INVALID', 'UPDATE fraud_rules', -20100,
    'BEGIN UPDATE fraud_rules SET description = description WHERE rule_code = ''HIGH_AMOUNT''; END;');
  test_util.expect_error('W03', 'INVALID', 'DELETE FROM fraud_flags', -20100,
    'BEGIN DELETE FROM fraud_flags WHERE flag_id = (SELECT MIN(flag_id) FROM fraud_flags); END;');
  test_util.expect_error('W04', 'INVALID', 'UPDATE accounts', -20100,
    'BEGIN UPDATE accounts SET gender = gender WHERE account_id = 1; END;');

  SELECT COUNT(*) INTO v_count FROM dml_audit_log
  WHERE  audit_id > v_mark AND result = 'DENIED' AND db_user = USER;
  test_util.check_value('W05', 'NORMAL', '4 DENIED rows logged with my user name',
                        '4', TO_CHAR(v_count));
  SELECT COUNT(*) INTO v_count FROM transactions;
  test_util.check_value('W06', 'EDGE', 'payments unchanged (insert cancelled)',
                        TO_CHAR(v_txn_before), TO_CHAR(v_count));
  test_util.end_suite;
END;
/
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

-- =========================================================== screen 3 (E01-E04, H01-H03, C01)
CLEAR SCREEN
@tests/header.sql
DECLARE
  v_mark    NUMBER;
  v_check   VARCHAR2(60);
BEGIN
  SELECT NVL(MAX(audit_id), 0) INTO v_mark FROM dml_audit_log;
  security_pkg.set_test_date(DATE '2026-12-12' + 10/24);       -- Saturday 10:00
  test_util.start_suite('WEEKEND Saturday 12 Dec 2026: ALLOWED  |  HOLIDAYS: DENIED (-20101)');

  INSERT INTO transactions (trans_num, account_id, merchant_id, trans_datetime, amount)
  VALUES ('cafe' || LPAD('602', 28, '0'), 1, 1, DATE '2026-12-12' + 9/24, 10);
  test_util.check_value('E01', 'NORMAL', 'Sat: INSERT INTO transactions', '1 row', SQL%ROWCOUNT || ' row');

  UPDATE fraud_rules SET description = description WHERE rule_code = 'HIGH_AMOUNT';
  test_util.check_value('E02', 'NORMAL', 'Sat: UPDATE fraud_rules', '1 row', SQL%ROWCOUNT || ' row');

  DELETE FROM transactions WHERE trans_num = 'cafe' || LPAD('602', 28, '0');
  test_util.check_value('E03', 'NORMAL', 'Sat: DELETE FROM transactions', '1 row', SQL%ROWCOUNT || ' row');

  SELECT LISTAGG(result || ':' || NVL(TO_CHAR(rows_affected), '-'), ' ') WITHIN GROUP (ORDER BY audit_id)
  INTO   v_check
  FROM   dml_audit_log
  WHERE  audit_id > v_mark AND table_name IN ('TRANSACTIONS', 'FRAUD_RULES');
  test_util.check_value('E04', 'NORMAL', '3 ALLOWED rows logged (rows changed)',
                        'ALLOWED:1 ALLOWED:- ALLOWED:1', v_check);
  ROLLBACK;

  security_pkg.set_test_date(DATE '2026-12-26' + 10/24);       -- Saturday, Boxing Day
  test_util.expect_error('H01', 'INVALID', 'Sat 26 Dec (Boxing Day): INSERT', -20101,
    'BEGIN INSERT INTO transactions (trans_num, account_id, merchant_id, trans_datetime, amount) '
    || 'VALUES (''cafe'' || LPAD(''603'', 28, ''0''), 1, 1, SYSDATE - 1, 10); END;');

  security_pkg.set_test_date(DATE '2026-12-25' + 10/24);       -- Friday, Christmas
  test_util.expect_error('H02', 'INVALID', 'Fri 25 Dec (Christmas): UPDATE', -20101,
    'BEGIN UPDATE fraud_rules SET description = description WHERE rule_code = ''HIGH_AMOUNT''; END;');

  security_pkg.set_test_date(DATE '2027-01-02' + 10/24);       -- Saturday, day after New Year
  test_util.expect_error('H03', 'INVALID', 'Sat 2 Jan 2027: DELETE', -20101,
    'BEGIN DELETE FROM fraud_flags WHERE flag_id = (SELECT MIN(flag_id) FROM fraud_flags); END;');

  security_pkg.clear_test_date;
  test_util.check_value('C01', 'EDGE', 'test date cleared: back to the real date',
                        'N', security_pkg.is_simulated);
  test_util.end_suite;
END;
/
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

-- =========================================================== screen 4 (audit log)
CLEAR SCREEN
@tests/header.sql
@queries/audit_log_queries.sql
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

ROLLBACK;
SPOOL OFF
