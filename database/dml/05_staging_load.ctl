-- ============================================================================
-- INSY 8311 | Capstone Phase IV | Nyirishema Kaliza Keva | 20251SEN240 | tue
-- Project : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- File    : database/dml/05_staging_load.ctl  (SQL*Loader control file)
-- Purpose : Task 7 - load data/raw/fraudTest.csv, unchanged, into the
--           all-text staging table STG_TRANSACTIONS. Every column is text, so
--           no row is rejected because of its type.
-- Run by  : 05_staging_load.sql (HOST sqlldr ...), from the repository root.
-- ============================================================================
OPTIONS (SKIP=1, ERRORS=1000, DIRECT=TRUE)
LOAD DATA
CHARACTERSET AL32UTF8
INFILE 'data/raw/fraudTest.csv'
BADFILE 'database/dml/logs/05_staging_load.bad'
APPEND
INTO TABLE stg_transactions
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(
  row_index              CHAR(20),
  trans_date_trans_time  CHAR(40),
  cc_num                 CHAR(40),
  merchant               CHAR(200),
  category               CHAR(60),
  amt                    CHAR(40),
  first_name             CHAR(100),
  last_name              CHAR(100),
  gender                 CHAR(10),
  street                 CHAR(200),
  city                   CHAR(100),
  state                  CHAR(10),
  zip                    CHAR(20),
  lat                    CHAR(40),
  lon                    CHAR(40),
  city_pop               CHAR(40),
  job                    CHAR(200),
  dob                    CHAR(40),
  trans_num              CHAR(60),
  unix_time              CHAR(40),
  merch_lat              CHAR(40),
  merch_long             CHAR(40),
  is_fraud               CHAR(10)
)
