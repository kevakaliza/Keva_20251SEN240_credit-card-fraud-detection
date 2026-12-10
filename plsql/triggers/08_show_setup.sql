-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase VI
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/triggers/08_show_setup.sql
-- Purpose    : Show the Phase VI setup (objects VALID, triggers ENABLED,
--              today's status) again, without creating anything. Start
--              SQL*Plus from the repository root, then:
--                  @plsql/triggers/08_show_setup.sql
-- ============================================================================
SET ECHO OFF
SET FEEDBACK ON
SET LINESIZE 200
SET PAGESIZE 100
CLEAR SCREEN
@tests/header.sql
PROMPT === Phase VI objects (expect all VALID)
COLUMN object_name FORMAT A34
COLUMN object_type FORMAT A13
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('HOLIDAYS','DML_AUDIT_LOG','FN_HOLIDAY_NAME','FN_DAY_STATUS',
                       'FN_UPCOMING_HOLIDAY_COUNT','SECURITY_PKG','PR_SEARCH_FLAGS')
   OR  object_name LIKE 'TRG\_%' ESCAPE '\'
ORDER  BY object_type, object_name;

PROMPT === Triggers on the 8 protected tables (expect ENABLED)
COLUMN trigger_name FORMAT A34
COLUMN trigger_type FORMAT A16
COLUMN table_name   FORMAT A20
SELECT trigger_name, trigger_type, table_name, status
FROM   user_triggers ORDER BY trigger_type, table_name;

PROMPT === Today, as the rule sees it
COLUMN today       FORMAT A22
COLUMN day_status  FORMAT A10
SELECT TO_CHAR(SYSDATE, 'YYYY-MM-DD Day', 'NLS_DATE_LANGUAGE=AMERICAN') AS today,
       fn_day_status(SYSDATE)             AS day_status,
       fn_upcoming_holiday_count(SYSDATE) AS holidays_next_month
FROM   dual;
