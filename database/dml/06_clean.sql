-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase IV
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : database/dml/06_clean.sql
-- Purpose    : Task 8 - clean the staging data and record how many rows each
--              step changed in STG_CLEANING_LOG:
--                1-2  remove stray carriage returns, trim spaces
--                3    strip the generator prefix "fraud_" from merchant names
--                4    restore the leading zero of short ZIP codes
--                5    unify letter case (state upper, category lower)
--                6    merge spelling variants of the same city
--                7    remove duplicate transactions
--                8    move rows that cannot be converted to a reject table
--                9    convert types into STG_CLEAN (text -> DATE / NUMBER),
--                     hash the card number and drop personal columns
-- ============================================================================

SET ECHO ON
SET LINESIZE 200
SET PAGESIZE 100
SET SERVEROUTPUT ON
SHOW CON_NAME

-- Reset column formats left over from earlier scripts in this session
CLEAR COLUMNS

-- Decimal point is "." in the file, whatever the Windows locale is.
ALTER SESSION SET NLS_NUMERIC_CHARACTERS = '.,';

-- Clean start if run again
BEGIN
  FOR t IN (SELECT table_name FROM user_tables
            WHERE table_name IN ('STG_CLEANING_LOG','STG_REJECTED','STG_CLEAN')) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' PURGE';
  END LOOP;
END;
/

CREATE TABLE stg_cleaning_log (
  step_no       NUMBER(2),
  step_name     VARCHAR2(120),
  rows_changed  NUMBER(10),
  logged_at     DATE DEFAULT SYSDATE
) TABLESPACE fraud_data;

-- Rows that fail type conversion are kept here (not lost) with the reason.
CREATE TABLE stg_rejected TABLESPACE fraud_data AS
SELECT s.*, CAST(NULL AS VARCHAR2(100)) AS reject_reason
FROM   stg_transactions s WHERE 1 = 0;

DECLARE
  n NUMBER;
  PROCEDURE log_step(p_no NUMBER, p_name VARCHAR2, p_rows NUMBER) IS
  BEGIN
    INSERT INTO stg_cleaning_log (step_no, step_name, rows_changed)
    VALUES (p_no, p_name, p_rows);
    DBMS_OUTPUT.PUT_LINE(RPAD('Step ' || p_no || ': ' || p_name, 70) || LPAD(TO_CHAR(p_rows, '999,999'), 10));
  END;
BEGIN
  -- Step 1: Windows line endings can leave CHR(13) at the end of the last field.
  UPDATE stg_transactions SET is_fraud = REPLACE(is_fraud, CHR(13))
  WHERE  INSTR(is_fraud, CHR(13)) > 0;
  log_step(1, 'Remove carriage returns from is_fraud', SQL%ROWCOUNT);

  -- Step 2: trim leading/trailing spaces in every column that is loaded.
  UPDATE stg_transactions SET
         row_index = TRIM(row_index), trans_date_trans_time = TRIM(trans_date_trans_time),
         cc_num = TRIM(cc_num), merchant = TRIM(merchant), category = TRIM(category),
         amt = TRIM(amt), gender = TRIM(gender), city = TRIM(city), state = TRIM(state),
         zip = TRIM(zip), lat = TRIM(lat), lon = TRIM(lon), city_pop = TRIM(city_pop),
         dob = TRIM(dob), trans_num = TRIM(trans_num), merch_lat = TRIM(merch_lat),
         merch_long = TRIM(merch_long), is_fraud = TRIM(is_fraud)
  WHERE  row_index <> TRIM(row_index) OR trans_date_trans_time <> TRIM(trans_date_trans_time)
     OR  cc_num <> TRIM(cc_num) OR merchant <> TRIM(merchant) OR category <> TRIM(category)
     OR  amt <> TRIM(amt) OR gender <> TRIM(gender) OR city <> TRIM(city) OR state <> TRIM(state)
     OR  zip <> TRIM(zip) OR lat <> TRIM(lat) OR lon <> TRIM(lon) OR city_pop <> TRIM(city_pop)
     OR  dob <> TRIM(dob) OR trans_num <> TRIM(trans_num) OR merch_lat <> TRIM(merch_lat)
     OR  merch_long <> TRIM(merch_long) OR is_fraud <> TRIM(is_fraud);
  log_step(2, 'Trim spaces', SQL%ROWCOUNT);

  -- Step 3: the generator puts "fraud_" in front of every merchant name.
  UPDATE stg_transactions SET merchant = SUBSTR(merchant, 7)
  WHERE  merchant LIKE 'fraud\_%' ESCAPE '\';
  log_step(3, 'Strip "fraud_" prefix from merchant names', SQL%ROWCOUNT);

  -- Step 4: ZIP codes were stored as numbers, so leading zeros were lost.
  UPDATE stg_transactions SET zip = LPAD(zip, 5, '0')
  WHERE  LENGTH(zip) < 5;
  log_step(4, 'Left-pad short ZIP codes to 5 digits', SQL%ROWCOUNT);

  -- Step 5: one letter case per code.
  UPDATE stg_transactions SET state = UPPER(state), category = LOWER(category)
  WHERE  state <> UPPER(state) OR category <> LOWER(category);
  log_step(5, 'Unify case of state (upper) and category (lower)', SQL%ROWCOUNT);

  -- Step 6: spelling variants of the same city in the same state (differing
  -- only in letter case) are merged into the most frequent spelling.
  -- (UPDATE with subqueries: MERGE cannot change a column it matches on.)
  UPDATE stg_transactions s
  SET    s.city = (SELECT v.best_city
                   FROM  (SELECT city, state,
                                 FIRST_VALUE(city) OVER (PARTITION BY LOWER(city), state
                                                         ORDER BY cnt DESC, city) AS best_city
                          FROM  (SELECT city, state, COUNT(*) cnt
                                 FROM stg_transactions GROUP BY city, state)) v
                   WHERE  v.city = s.city AND v.state = s.state)
  WHERE  (s.city, s.state) IN
         (SELECT city, state
          FROM  (SELECT city, state,
                        FIRST_VALUE(city) OVER (PARTITION BY LOWER(city), state
                                                ORDER BY cnt DESC, city) AS best_city
                 FROM  (SELECT city, state, COUNT(*) cnt
                        FROM stg_transactions GROUP BY city, state))
          WHERE  city <> best_city);
  log_step(6, 'Merge spelling variants of city names', SQL%ROWCOUNT);

  -- Step 7: duplicates. A transaction reference appearing twice is the same
  -- payment loaded twice; keep the first copy.
  DELETE FROM stg_transactions
  WHERE  ROWID NOT IN (SELECT MIN(ROWID) FROM stg_transactions GROUP BY trans_num);
  log_step(7, 'Remove duplicate transactions (same trans_num)', SQL%ROWCOUNT);

  -- Step 8: rows whose values cannot be converted go to STG_REJECTED.
  INSERT INTO stg_rejected
  SELECT s.*, 'value cannot be converted to DATE or NUMBER'
  FROM   stg_transactions s
  WHERE  VALIDATE_CONVERSION(trans_date_trans_time AS DATE, 'YYYY-MM-DD HH24:MI:SS') = 0
     OR  VALIDATE_CONVERSION(dob AS DATE, 'YYYY-MM-DD') = 0
     OR  VALIDATE_CONVERSION(amt AS NUMBER) = 0
     OR  VALIDATE_CONVERSION(lat AS NUMBER) = 0
     OR  VALIDATE_CONVERSION(lon AS NUMBER) = 0
     OR  VALIDATE_CONVERSION(merch_lat AS NUMBER) = 0
     OR  VALIDATE_CONVERSION(merch_long AS NUMBER) = 0
     OR  VALIDATE_CONVERSION(city_pop AS NUMBER) = 0
     OR  VALIDATE_CONVERSION(row_index AS NUMBER) = 0
     OR  is_fraud NOT IN ('0', '1')
     -- card numbers in this dataset have 11 to 19 digits (7 cards have 11;
     -- a first run with 12-19 wrongly rejected their 2,708 payments)
     OR  NOT REGEXP_LIKE(cc_num, '^[0-9]{11,19}$');
  n := SQL%ROWCOUNT;
  DELETE FROM stg_transactions s
  WHERE  EXISTS (SELECT 1 FROM stg_rejected r WHERE r.trans_num = s.trans_num);
  log_step(8, 'Move unconvertible rows to STG_REJECTED', n);

  COMMIT;
END;
/

-- ---------------------------------------------------------------------------
-- Step 9: convert types into STG_CLEAN, the typed copy that 07 loads from.
--   * text -> DATE / NUMBER
--   * cc_num -> card_hash (first 16 hex characters of SHA-256) + last 4 digits
--   * dob -> birth_year only (anonymisation)
--   * first_name, last_name, street, job, unix_time are NOT carried over
-- ---------------------------------------------------------------------------
CREATE TABLE stg_clean TABLESPACE fraud_data AS
SELECT TO_NUMBER(row_index)                                         AS row_index,
       TO_DATE(trans_date_trans_time, 'YYYY-MM-DD HH24:MI:SS')      AS trans_datetime,
       LOWER(SUBSTR(RAWTOHEX(STANDARD_HASH(cc_num, 'SHA256')), 1, 16)) AS card_hash,
       SUBSTR(cc_num, -4)                                           AS card_last4,
       merchant                                                     AS merchant_name,
       category                                                     AS category_code,
       TO_NUMBER(amt)                                               AS amount,
       gender,
       city,
       state                                                        AS state_code,
       zip                                                          AS zip_code,
       TO_NUMBER(lat)                                               AS latitude,
       TO_NUMBER(lon)                                               AS longitude,
       TO_NUMBER(city_pop)                                          AS population,
       EXTRACT(YEAR FROM TO_DATE(dob, 'YYYY-MM-DD'))                AS birth_year,
       LOWER(trans_num)                                             AS trans_num,
       TO_NUMBER(merch_lat)                                         AS merch_lat,
       TO_NUMBER(merch_long)                                        AS merch_long,
       TO_NUMBER(is_fraud)                                          AS is_fraud
FROM   stg_transactions;

INSERT INTO stg_cleaning_log (step_no, step_name, rows_changed)
SELECT 9, 'Convert types into STG_CLEAN (rows converted)', COUNT(*) FROM stg_clean;
COMMIT;

-- ---------------------------------------------------------------------------
-- Cleaning report
-- ---------------------------------------------------------------------------
COLUMN step_name FORMAT A55
SELECT step_no, step_name, rows_changed FROM stg_cleaning_log ORDER BY step_no;

SELECT (SELECT COUNT(*) FROM stg_transactions) AS staging_rows_after_cleaning,
       (SELECT COUNT(*) FROM stg_rejected)     AS rejected_rows,
       (SELECT COUNT(*) FROM stg_clean)        AS clean_rows
FROM dual;

-- Quick look at the typed data
COLUMN merchant_name FORMAT A30
SELECT row_index, trans_datetime, card_hash, card_last4, merchant_name, amount, zip_code, is_fraud
FROM   stg_clean WHERE ROWNUM <= 5;

SET ECHO OFF
