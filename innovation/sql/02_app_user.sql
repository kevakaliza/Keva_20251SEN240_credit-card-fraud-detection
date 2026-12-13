-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase VII
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : innovation/sql/02_app_user.sql   (innovation run order 2)
-- Purpose    : The account the dashboard logs in with: KEVA_APP.
--              Least privilege:
--                - SELECT on the vw_app_* views only (no table at all)
--                - EXECUTE on fraud_pkg and pr_search_flags only
--                - NOT security_pkg, so the app cannot set a test date
--                  and get round the weekday / holiday rule
--              The password is typed when the script runs; it is never
--              written in a file or committed to GitHub.
-- ============================================================================
SET ECHO OFF
SET FEEDBACK ON
SET VERIFY OFF
PROMPT === innovation 02: role fraud_app_role and user keva_app

ACCEPT app_password CHAR PROMPT 'Choose a password for KEVA_APP: ' HIDE

BEGIN
  FOR u IN (SELECT username FROM all_users WHERE username = 'KEVA_APP') LOOP
    EXECUTE IMMEDIATE 'DROP USER keva_app CASCADE';
  END LOOP;
  FOR r IN (SELECT role FROM dba_roles WHERE role = 'FRAUD_APP_ROLE') LOOP
    EXECUTE IMMEDIATE 'DROP ROLE fraud_app_role';
  END LOOP;
END;
/

CREATE ROLE fraud_app_role;
GRANT SELECT  ON vw_app_kpis              TO fraud_app_role;
GRANT SELECT  ON vw_app_flags             TO fraud_app_role;
GRANT SELECT  ON vw_app_account_risk      TO fraud_app_role;
GRANT SELECT  ON vw_app_merchants         TO fraud_app_role;
GRANT SELECT  ON vw_app_dml_audit         TO fraud_app_role;
GRANT SELECT  ON vw_app_today             TO fraud_app_role;
GRANT SELECT  ON vw_app_holidays          TO fraud_app_role;
GRANT SELECT  ON vw_daily_fraud_summary   TO fraud_app_role;
GRANT SELECT  ON vw_category_fraud_rates  TO fraud_app_role;
GRANT EXECUTE ON fraud_pkg                TO fraud_app_role;
GRANT EXECUTE ON pr_search_flags          TO fraud_app_role;

CREATE USER keva_app IDENTIFIED BY "&app_password"
  DEFAULT TABLESPACE fraud_data QUOTA 0 ON fraud_data;
GRANT CREATE SESSION  TO keva_app;
GRANT fraud_app_role  TO keva_app;

UNDEFINE app_password

COLUMN table_name FORMAT A26
COLUMN privilege  FORMAT A10
SELECT table_name, privilege
FROM   user_tab_privs_made
WHERE  grantee = 'FRAUD_APP_ROLE'
ORDER  BY privilege, table_name;
