-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase VI
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : trace/trace_transactions.sql
-- Purpose    : Task 5 - trace two DIFFERENT transactions with SQL Trace and
--              format both trace files with TKPROF:
--                T1  register ONE payment: fraud_pkg.register_transaction
--                    (single-row INSERTs, the rules checked one by one,
--                    a few flags, COMMIT) - the online, row-by-row case
--                T2  scan ONE DAY in bulk: fraud_pkg.run_daily_scan for
--                    2020-06-22 (about 3,000 payments: explicit cursor,
--                    BULK COLLECT LIMIT 1000, FORALL insert, COMMIT)
--              Each transaction gets its own trace file (tracefile_identifier),
--              TKPROF writes:  trace/t1_register_payment.txt
--                              trace/t2_daily_scan.txt
--              Both change data, so the test date is set to a Saturday that
--              is not a holiday (otherwise the triggers would deny them).
--              The T1 test payment is deleted at the end; the flags T2
--              raises are real results and stay.
--              Run ONCE (a second T2 finds nothing new to flag).
-- ============================================================================

SET ECHO OFF
SET FEEDBACK ON
SET VERIFY OFF
SET LINESIZE 200
SET PAGESIZE 100
SET SERVEROUTPUT ON
CLEAR SCREEN
@tests/header.sql

EXEC security_pkg.set_test_date(DATE '2026-12-12' + 10/24)
ALTER SESSION SET timed_statistics = TRUE;
ALTER SESSION SET statistics_level = ALL;

-- ===========================================================================
-- T1: register one payment
-- ===========================================================================
ALTER SESSION SET tracefile_identifier = 'keva_t1_register';
EXEC DBMS_SESSION.SESSION_TRACE_ENABLE(waits => TRUE, binds => FALSE)

DECLARE
  v_merchant merchants.merchant_id%TYPE;
  v_txn_id   transactions.transaction_id%TYPE;
  v_flags    PLS_INTEGER;
BEGIN
  SELECT MIN(m.merchant_id) INTO v_merchant
  FROM   merchants m JOIN merchant_categories c ON c.category_id = m.category_id
  WHERE  c.category_code = 'shopping_net';
  fraud_pkg.register_transaction('cafe' || LPAD('701', 28, '0'), 1, v_merchant,
                                 DATE '2020-12-31' + 150/1440, 1500, v_txn_id, v_flags);
  DBMS_OUTPUT.PUT_LINE('T1: payment ' || v_txn_id || ' registered, ' || v_flags || ' flags raised');
END;
/

EXEC DBMS_SESSION.SESSION_TRACE_DISABLE
COLUMN trace_file NEW_VALUE t1_file
SELECT value AS trace_file FROM v$diag_info WHERE name = 'Default Trace File';

-- ===========================================================================
-- T2: bulk scan of one day
-- ===========================================================================
ALTER SESSION SET tracefile_identifier = 'keva_t2_scan';
EXEC DBMS_SESSION.SESSION_TRACE_ENABLE(waits => TRUE, binds => FALSE)

DECLARE
  v_flags PLS_INTEGER;
BEGIN
  fraud_pkg.run_daily_scan(DATE '2020-06-22', v_flags);
  DBMS_OUTPUT.PUT_LINE('T2: day 2020-06-22 scanned, ' || v_flags || ' new flags raised');
END;
/

EXEC DBMS_SESSION.SESSION_TRACE_DISABLE
COLUMN trace_file NEW_VALUE t2_file
SELECT value AS trace_file FROM v$diag_info WHERE name = 'Default Trace File';

-- ===========================================================================
-- Clean up the T1 test payment (its flags go with it) and the test date
-- ===========================================================================
DELETE FROM transactions WHERE trans_num = 'cafe' || LPAD('701', 28, '0');
COMMIT;
EXEC security_pkg.clear_test_date

-- ===========================================================================
-- TKPROF: format both trace files into the repository's trace/ folder.
--   sys=no     leave out the SQL Oracle runs for itself (dictionary)
--   sort=...   slowest parse, execute and fetch first
-- ===========================================================================
HOST tkprof "&t1_file" trace\t1_register_payment.txt sys=no sort=prsela,exeela,fchela
HOST tkprof "&t2_file" trace\t2_daily_scan.txt sys=no sort=prsela,exeela,fchela

PAUSE  Both TKPROF files written. Press Enter to see the totals ...
CLEAR SCREEN
@tests/header.sql
PROMPT === T1 register one payment: OVERALL TOTALS (call / count / cpu / elapsed / disk / query / current / rows)
HOST powershell -command "Select-String -Path trace\t1_register_payment.txt -Pattern 'OVERALL TOTALS' -Context 0,7 | ForEach-Object { $_.Line; $_.Context.PostContext }"
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...
CLEAR SCREEN
@tests/header.sql
PROMPT === T2 bulk scan of one day: OVERALL TOTALS (call / count / cpu / elapsed / disk / query / current / rows)
HOST powershell -command "Select-String -Path trace\t2_daily_scan.txt -Pattern 'OVERALL TOTALS' -Context 0,7 | ForEach-Object { $_.Line; $_.Context.PostContext }"
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...
