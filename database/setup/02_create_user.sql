-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase III
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db
-- Oracle     : 21c Express Edition (local installation, CDB = XE)
-- Script     : 02_create_user.sql
-- Run as     : SYS AS SYSDBA (the script switches into the PDB itself)
-- Purpose    : Task 2 - create the PDB admin user keva_admin with the DBA role
--              and confirm the connection.
-- Note       : Password = first name. Lab-only convention; never use weak
--              passwords on a real system.
-- ============================================================================

-- passwords are typed when the script runs, never stored in the file
SET VERIFY OFF
ACCEPT admin_password CHAR PROMPT 'Choose a password for KEVA_ADMIN: ' HIDE
SET ECHO ON
SET LINESIZE 200

ALTER SESSION SET CONTAINER = tue_20251sen240_keva_fraud_db;
SHOW CON_NAME

-- Local user: it exists only inside this PDB (no C## prefix).
CREATE USER keva_admin IDENTIFIED BY "&&admin_password";

GRANT CREATE SESSION TO keva_admin;
GRANT DBA TO keva_admin;

-- Default and temporary tablespaces and quotas are set in 03_tablespaces.sql,
-- because those tablespaces must exist first.

-- ---------------------------------------------------------------------------
-- Connection test: connect as the new user to the PDB's own service.
-- Take the Task 2 screenshot of this output.
-- ---------------------------------------------------------------------------
CONNECT keva_admin/"&&admin_password"@localhost:1521/tue_20251sen240_keva_fraud_db

SHOW CON_NAME
SHOW USER
COLUMN role FORMAT A20
SELECT granted_role AS role FROM user_role_privs;
SELECT TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS connected_at FROM dual;

SET ECHO OFF
