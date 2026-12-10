-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase VI
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin or keva_auditor)
-- Script     : queries/audit_log_queries.sql
-- Purpose    : Queries on DML_AUDIT_LOG, the log of every INSERT, UPDATE
--              and DELETE attempt on the 8 protected tables.
--              (keva_auditor: prefix the table with keva_admin.)
-- ============================================================================
SET LINESIZE 220
SET PAGESIZE 100
COLUMN db_user       FORMAT A12
COLUMN attempted_at  FORMAT A19
COLUMN rule_day      FORMAT A10
COLUMN sim           FORMAT A3
COLUMN table_name    FORMAT A12
COLUMN operation     FORMAT A6
COLUMN result        FORMAT A7
COLUMN rows_affected FORMAT 99990 HEADING ROWS
COLUMN reason        FORMAT A70 TRUNCATED

PROMPT === Q1. The 15 most recent attempts: who, when, which table, what, result
SELECT db_user, TO_CHAR(attempted_at, 'YYYY-MM-DD HH24:MI:SS') AS attempted_at,
       TO_CHAR(effective_date, 'YYYY-MM-DD') AS rule_day, is_simulated AS sim,
       table_name, operation, result, rows_affected, reason
FROM   dml_audit_log
ORDER  BY audit_id DESC
FETCH FIRST 15 ROWS ONLY;

PROMPT === Q2. Attempts per table and result
SELECT table_name, result, COUNT(*) AS attempts
FROM   dml_audit_log
GROUP  BY table_name, result
ORDER  BY table_name, result;

PROMPT === Q3. Denied attempts per user (who tries to change data when they should not)
SELECT db_user, COUNT(*) AS denied, MAX(TO_CHAR(attempted_at, 'YYYY-MM-DD HH24:MI')) AS last_denied
FROM   dml_audit_log
WHERE  result = 'DENIED'
GROUP  BY db_user
ORDER  BY denied DESC;

PROMPT === Q4. Real decisions vs simulated test dates
SELECT is_simulated AS sim, result, COUNT(*) AS attempts
FROM   dml_audit_log
GROUP  BY is_simulated, result
ORDER  BY 1, 2;
