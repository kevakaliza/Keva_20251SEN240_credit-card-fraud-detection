-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- Script     : tests/header.sql
-- Purpose    : One line at the top of every test screen: PDB name, user
--              and time, so each screenshot shows where the test ran.
-- ============================================================================
COLUMN pdb     FORMAT A32
COLUMN db_user FORMAT A12
COLUMN run_at  FORMAT A19
SELECT SYS_CONTEXT('USERENV', 'CON_NAME')      AS pdb,
       USER                                     AS db_user,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_at
FROM   dual;
