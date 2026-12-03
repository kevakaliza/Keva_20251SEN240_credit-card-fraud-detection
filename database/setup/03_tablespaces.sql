-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase III
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db
-- Oracle     : 21c Express Edition (local installation, CDB = XE)
-- Script     : 03_tablespaces.sql
-- Run as     : SYS AS SYSDBA (the script switches into the PDB itself)
-- Purpose    : Task 3 - create the data, index and temporary tablespaces and
--              make them keva_admin's defaults, with unlimited quotas.
-- ============================================================================

SET ECHO ON
SET LINESIZE 200
SET VERIFY OFF

ALTER SESSION SET CONTAINER = tue_20251sen240_keva_fraud_db;
SHOW CON_NAME

-- Put the new files in the same folder as this PDB's own data files.
-- The folder is read from the PDB's SYSTEM data file into the variable pdb_dir.
COLUMN dir NEW_VALUE pdb_dir NOPRINT
SELECT SUBSTR(file_name, 1, INSTR(file_name, '\', -1)) AS dir
FROM   dba_data_files
WHERE  tablespace_name = 'SYSTEM';
PROMPT Data files will be created in: &pdb_dir

-- Data tablespace: 100M, grows 10M at a time up to 1G.
CREATE TABLESPACE fraud_data
  DATAFILE '&pdb_dir.fraud_data01.dbf'
  SIZE 100M AUTOEXTEND ON NEXT 10M MAXSIZE 1G;

-- Index tablespace: 50M, grows 10M at a time up to 500M.
CREATE TABLESPACE fraud_idx
  DATAFILE '&pdb_dir.fraud_idx01.dbf'
  SIZE 50M AUTOEXTEND ON NEXT 10M MAXSIZE 500M;

-- Temporary tablespace: 50M, grows 10M at a time up to 500M.
CREATE TEMPORARY TABLESPACE fraud_temp
  TEMPFILE '&pdb_dir.fraud_temp01.dbf'
  SIZE 50M AUTOEXTEND ON NEXT 10M MAXSIZE 500M;

-- keva_admin: default and temporary tablespaces, unlimited quota on data and index.
ALTER USER keva_admin
  DEFAULT TABLESPACE fraud_data
  TEMPORARY TABLESPACE fraud_temp
  QUOTA UNLIMITED ON fraud_data
  QUOTA UNLIMITED ON fraud_idx;

-- Quick check (full verification is in 05_verify.sql).
COLUMN username             FORMAT A15
COLUMN default_tablespace   FORMAT A20
COLUMN temporary_tablespace FORMAT A20
SELECT username, default_tablespace, temporary_tablespace
FROM   dba_users WHERE username = 'KEVA_ADMIN';

SET ECHO OFF
