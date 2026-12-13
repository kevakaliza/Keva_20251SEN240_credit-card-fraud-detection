-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase III
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db
-- Oracle     : 21c Express Edition (local installation, CDB = XE)
-- Script     : 01_create_pdb.sql
-- Run as     : SYS AS SYSDBA, connected to the CDB root (CDB$ROOT)
-- Purpose    : Task 1 - create, open and save the state of the PDB
--              Task 5 - set the EM Express HTTPS port for the PDB (5540)
-- ============================================================================

-- passwords are typed when the script runs, never stored in the file
SET VERIFY OFF
ACCEPT pdbadmin_password CHAR PROMPT 'Choose a password for PDBADMIN: ' HIDE
SET ECHO ON
SET LINESIZE 200
SET PAGESIZE 100
COLUMN name      FORMAT A35
COLUMN open_mode FORMAT A12

SHOW CON_NAME
SELECT TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_time FROM dual;

-- ---------------------------------------------------------------------------
-- Task 1: create the PDB from the seed (PDB$SEED).
-- ADMIN USER is required by Oracle when creating a PDB from the seed; it gets
-- only the PDB_DBA role. The project admin user keva_admin is created in 02.
-- FILE_NAME_CONVERT copies the seed's data files into a new folder named after
-- the PDB. Both upper- and lower-case pairs are given because Windows paths in
-- XE are usually stored in upper case; Oracle uses the first pair that matches.
-- Oracle 21c XE allows up to 3 user PDBs (XEPDB1 already uses one).
-- ---------------------------------------------------------------------------
CREATE PLUGGABLE DATABASE tue_20251sen240_keva_fraud_db
  ADMIN USER pdbadmin IDENTIFIED BY "&&pdbadmin_password"
  FILE_NAME_CONVERT = ('PDBSEED', 'TUE_20251SEN240_KEVA_FRAUD_DB',
                       'pdbseed', 'tue_20251sen240_keva_fraud_db');

-- Open the PDB and save its state so it opens automatically after a restart.
ALTER PLUGGABLE DATABASE tue_20251sen240_keva_fraud_db OPEN;
ALTER PLUGGABLE DATABASE tue_20251sen240_keva_fraud_db SAVE STATE;

-- Confirm: the PDB is open READ WRITE and its state is saved.
SELECT con_id, name, open_mode FROM v$pdbs ORDER BY con_id;

COLUMN con_name FORMAT A35
COLUMN state    FORMAT A12
SELECT con_name, state FROM dba_pdb_saved_states;

-- ---------------------------------------------------------------------------
-- Task 5: EM Express HTTPS port for this PDB.
-- Port 55xx where xx = last two digits of the student ID (20251SEN240 -> 40).
-- Then open https://localhost:5540/em and log in as keva_admin / keva
-- (leave the "Container Name" box empty when using the PDB's own port).
-- ---------------------------------------------------------------------------
ALTER SESSION SET CONTAINER = tue_20251sen240_keva_fraud_db;
EXEC DBMS_XDB_CONFIG.SETHTTPSPORT(5540);
SELECT DBMS_XDB_CONFIG.GETHTTPSPORT AS em_https_port FROM dual;

ALTER SESSION SET CONTAINER = CDB$ROOT;
SET ECHO OFF
