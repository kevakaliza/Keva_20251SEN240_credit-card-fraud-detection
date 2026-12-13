-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase VI
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (start as keva_admin)
-- Script     : tests/07_test_security.sql
-- Purpose    : Access control and SQL injection tests.
--                screen 1  keva_clerk (employee) on the REAL date: reads
--                          work; a change follows the weekday/holiday rule;
--                          a table without the privilege is refused
--                screen 2  keva_auditor: can read the logs (sees the
--                          clerk's attempt with the clerk's name) but cannot
--                          change anything
--                screen 3  keva_admin: SQL injection attempts fail
--              Run it on a WEEKDAY (Monday-Friday): then the clerk's insert
--              on screen 1 must be DENIED. The script logs in as each user
--              with CONNECT and ends logged in as keva_admin again.
--              Output is also written to tests/results/07_test_security.log
-- ============================================================================

-- passwords are typed when the script runs, never stored in the file
SET VERIFY OFF
ACCEPT clerk_password CHAR PROMPT 'Password of KEVA_CLERK: ' HIDE
ACCEPT auditor_password CHAR PROMPT 'Password of KEVA_AUDITOR: ' HIDE
ACCEPT admin_password CHAR PROMPT 'Password of KEVA_ADMIN: ' HIDE
SET FEEDBACK ON
SET VERIFY OFF
SET LINESIZE 200
SET PAGESIZE 100
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SPOOL tests/results/07_test_security.log

-- =========================================================== screen 1: clerk
CONNECT keva_clerk/"&&clerk_password"@localhost:1521/tue_20251sen240_keva_fraud_db
CLEAR SCREEN
@tests/header.sql
SET ECHO ON
-- 1. The clerk may read payments (granted through fraud_clerk_role)
SELECT COUNT(*) AS payments_i_can_read FROM keva_admin.transactions;
-- 2. The clerk may insert payments, but only on a weekend that is not a holiday.
--    On a weekday this must fail with ORA-20100 and the clear message.
INSERT INTO keva_admin.transactions (trans_num, account_id, merchant_id, trans_datetime, amount)
VALUES ('cafe' || LPAD('604', 28, '0'), 1, 1, SYSDATE - 1, 10);
ROLLBACK;
-- 3. The clerk has no DELETE privilege on fraud_rules: refused by Oracle (ORA-01031)
DELETE FROM keva_admin.fraud_rules WHERE rule_code = 'HIGH_AMOUNT';
SET ECHO OFF
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

-- =========================================================== screen 2: auditor
CONNECT keva_auditor/"&&auditor_password"@localhost:1521/tue_20251sen240_keva_fraud_db
CLEAR SCREEN
@tests/header.sql
COLUMN db_user      FORMAT A12
COLUMN attempted_at FORMAT A19
COLUMN table_name   FORMAT A12
COLUMN operation    FORMAT A6
COLUMN result       FORMAT A7
COLUMN reason       FORMAT A60 TRUNCATED
SET ECHO ON
-- 1. The auditor reads the log: the clerk's attempt is there, with the clerk's name
SELECT db_user, TO_CHAR(attempted_at, 'YYYY-MM-DD HH24:MI:SS') AS attempted_at,
       table_name, operation, result, reason
FROM   keva_admin.dml_audit_log
WHERE  db_user = 'KEVA_CLERK'
ORDER  BY audit_id DESC FETCH FIRST 3 ROWS ONLY;
-- 2. The auditor cannot write or erase the log (ORA-01031 insufficient privileges)
INSERT INTO keva_admin.dml_audit_log (db_user, effective_date, table_name, operation, result)
VALUES ('FAKE', SYSDATE, 'TRANSACTIONS', 'INSERT', 'ALLOWED');
DELETE FROM keva_admin.dml_audit_log;
-- 3. The auditor has no privilege at all on payments (ORA-00942: Oracle does
--    not even reveal that the table exists)
INSERT INTO keva_admin.transactions (trans_num, account_id, merchant_id, trans_datetime, amount)
VALUES ('cafe' || LPAD('605', 28, '0'), 1, 1, SYSDATE - 1, 10);
SET ECHO OFF
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

-- =========================================================== screen 3: SQL injection
CONNECT keva_admin/"&&admin_password"@localhost:1521/tue_20251sen240_keva_fraud_db
SET FEEDBACK OFF
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
CLEAR SCREEN
@tests/header.sql
DECLARE
  c_attack   CONSTANT VARCHAR2(40) := 'OPEN'' OR ''1''=''1';    -- OPEN' OR '1'='1
  v_expected NUMBER;
  v_total    NUMBER;
  v_found    NUMBER;
  v_ids      VARCHAR2(100);
BEGIN
  SELECT COUNT(*) INTO v_expected FROM fraud_flags WHERE flag_status = 'OPEN';
  SELECT COUNT(*) INTO v_total    FROM fraud_flags;
  test_util.start_suite('SQL injection: pr_search_flags (bind variables + DBMS_ASSERT whitelist)');

  pr_search_flags('OPEN', NULL, 'FLAG_ID', v_found, v_ids);
  test_util.check_value('I01', 'NORMAL', 'search status OPEN', TO_CHAR(v_expected), TO_CHAR(v_found));

  -- What an UNSAFE version would do: the input pasted into the SQL text.
  -- (This line exists only in the test; the database has no unsafe code.)
  EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM fraud_flags WHERE flag_status = ''' || c_attack || ''''
    INTO v_found;
  test_util.check_value('I02', 'ATTACK', 'UNSAFE concat: OPEN'' OR ''1''=''1 leaks all',
                        TO_CHAR(v_total), TO_CHAR(v_found));

  pr_search_flags(c_attack, NULL, 'FLAG_ID', v_found, v_ids);
  test_util.check_value('I03', 'ATTACK', 'SAFE: same input finds nothing', '0', TO_CHAR(v_found));

  pr_search_flags('OPEN', 'HIGH_AMOUNT'' OR ''x''=''x', 'FLAG_ID', v_found, v_ids);
  test_util.check_value('I04', 'ATTACK', 'SAFE: injection in the rule code', '0', TO_CHAR(v_found));

  test_util.expect_error('I05', 'ATTACK', 'sort by "flag_id; DROP TABLE holidays"', -20102,
    'DECLARE n NUMBER; s VARCHAR2(100); BEGIN pr_search_flags(''OPEN'', NULL, '
    || '''flag_id; DROP TABLE holidays'', n, s); END;');
  test_util.expect_error('I06', 'ATTACK', 'sort by a subquery', -20102,
    'DECLARE n NUMBER; s VARCHAR2(100); BEGIN pr_search_flags(''OPEN'', NULL, '
    || '''(SELECT password FROM dba_users)'', n, s); END;');
  test_util.expect_error('I07', 'ATTACK', 'sort by a real but not allowed column', -20102,
    'DECLARE n NUMBER; s VARCHAR2(100); BEGIN pr_search_flags(''OPEN'', NULL, ''FLAG_REASON'', n, s); END;');

  pr_search_flags('OPEN', NULL, 'flagged_at', v_found, v_ids);
  test_util.check_value('I08', 'EDGE', 'allowed column in lower case', TO_CHAR(v_expected), TO_CHAR(v_found));

  SELECT COUNT(*) INTO v_found FROM holidays;
  test_util.check_value('I09', 'EDGE', 'HOLIDAYS table still there', '5', TO_CHAR(v_found));
  test_util.end_suite;
END;
/
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

SPOOL OFF
