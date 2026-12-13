-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase IV
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : database/dml/05_staging_load.sql
-- Purpose    : Task 7 - load the raw CSV into the staging table
--              STG_TRANSACTIONS with SQL*Loader. All 23 columns are text
--              (VARCHAR2), so no row can be rejected for a type problem.
-- Run from   : the repository root (SQL*Plus started there), because the
--              control file uses the relative path data/raw/fraudTest.csv.
-- ============================================================================

-- the password is typed when the script runs, never stored in the file
SET VERIFY OFF
ACCEPT admin_password CHAR PROMPT 'Password of KEVA_ADMIN (for SQL*Loader): ' HIDE
SET ECHO ON
SET LINESIZE 200
SHOW CON_NAME

-- Clean start if run again
BEGIN
  EXECUTE IMMEDIATE 'DROP TABLE stg_transactions PURGE';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

-- Staging table: same columns as the CSV, all text. No constraints on
-- purpose: staging must accept every row exactly as it is in the file.
CREATE TABLE stg_transactions (
  row_index              VARCHAR2(20),
  trans_date_trans_time  VARCHAR2(40),
  cc_num                 VARCHAR2(40),
  merchant               VARCHAR2(200),
  category               VARCHAR2(60),
  amt                    VARCHAR2(40),
  first_name             VARCHAR2(100),
  last_name              VARCHAR2(100),
  gender                 VARCHAR2(10),
  street                 VARCHAR2(200),
  city                   VARCHAR2(100),
  state                  VARCHAR2(10),
  zip                    VARCHAR2(20),
  lat                    VARCHAR2(40),
  lon                    VARCHAR2(40),
  city_pop               VARCHAR2(40),
  job                    VARCHAR2(200),
  dob                    VARCHAR2(40),
  trans_num              VARCHAR2(60),
  unix_time              VARCHAR2(40),
  merch_lat              VARCHAR2(40),
  merch_long             VARCHAR2(40),
  is_fraud               VARCHAR2(10)
) TABLESPACE fraud_data;

-- Run SQL*Loader from inside SQL*Plus (HOST = run a Windows command).
HOST if not exist database\dml\logs mkdir database\dml\logs
HOST sqlldr userid=keva_admin/&&admin_password@localhost:1521/tue_20251sen240_keva_fraud_db control=database\dml\05_staging_load.ctl log=database\dml\logs\05_staging_load.log

-- Result of the load. Expected: 555,719 rows (the number of data lines in
-- the file, see data/dataset_card.md). The log file lists any rejected rows.
SELECT COUNT(*) AS staging_rows FROM stg_transactions;

COLUMN row_index FORMAT A8
COLUMN merchant  FORMAT A35
COLUMN amt       FORMAT A10
COLUMN is_fraud  FORMAT A8
SELECT row_index, trans_date_trans_time, merchant, amt, is_fraud
FROM   stg_transactions
WHERE  ROWNUM <= 5;

SET ECHO OFF
