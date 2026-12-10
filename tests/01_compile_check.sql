-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : tests/01_compile_check.sql
-- Purpose    : Design question 7 - prove that every object compiled:
--                screen 1  USER_OBJECTS status = VALID for every object,
--                          and USER_ERRORS has 0 rows
--                screen 2  USER_ARGUMENTS: the IN / OUT / IN OUT parameters
--                          of the procedures, and the private subprograms
--                          are not visible (only public ones in the spec)
--              Output is also written to tests/results/01_compile_check.log
-- ============================================================================

SET ECHO OFF
SET FEEDBACK OFF
SET VERIFY OFF
SET LINESIZE 200
SET PAGESIZE 100
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SPOOL tests/results/01_compile_check.log

-- ---------------------------------------------------------------- screen 1
CLEAR SCREEN
@tests/header.sql
PROMPT === Every Phase V object and its status (expect VALID)
COLUMN object_name FORMAT A24
COLUMN object_type FORMAT A13
COLUMN status      FORMAT A8
COLUMN last_ddl    FORMAT A19
SELECT object_name, object_type, status,
       TO_CHAR(last_ddl_time, 'YYYY-MM-DD HH24:MI:SS') AS last_ddl
FROM   user_objects
WHERE  object_name IN ('FRAUD_CONST_PKG','FN_GET_RULE_ID','FN_ACCOUNT_AVG_AMOUNT','FN_RULE_MATCHES',
                       'FN_IS_AMOUNT_UNUSUAL','FN_ACCOUNT_RISK_SCORE','PR_RECORD_FLAG',
                       'PR_REVIEW_FLAG','PR_APPLY_RULES','FRAUD_PKG')
ORDER  BY object_type, object_name;

PROMPT === Compile errors in the schema (expect 0) and objects that are not VALID (expect 0)
SELECT (SELECT COUNT(*) FROM user_errors)                      AS compile_errors,
       (SELECT COUNT(*) FROM user_objects WHERE status <> 'VALID') AS invalid_objects
FROM   dual;
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

-- ---------------------------------------------------------------- screen 2
CLEAR SCREEN
@tests/header.sql
PROMPT === Parameters of the procedures and of the public package subprograms
COLUMN subprogram    FORMAT A34
COLUMN argument_name FORMAT A18
COLUMN in_out        FORMAT A7
COLUMN data_type     FORMAT A14
SELECT NVL2(package_name, package_name || '.', '') || object_name AS subprogram,
       argument_name, in_out, data_type
FROM   user_arguments
WHERE  (package_name IS NULL AND object_name LIKE 'PR\_%' ESCAPE '\')
   OR  package_name = 'FRAUD_PKG'
ORDER  BY package_name NULLS FIRST, object_name, position;
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

SPOOL OFF
