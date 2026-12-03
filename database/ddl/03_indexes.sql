-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase IV
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : database/ddl/03_indexes.sql
-- Purpose    : Task 5 - index every foreign key column and the columns used
--              most in WHERE / JOIN / ORDER BY, in the index tablespace
--              FRAUD_IDX, and compare an execution plan before and after.
-- Run after  : 07_load_tables.sql, so the execution plans use the real data
--              (555,719 transactions) and fresh statistics.
-- ============================================================================

SET ECHO ON
SET LINESIZE 200
SET PAGESIZE 200
SHOW CON_NAME

-- Clean start if run again
BEGIN
  FOR i IN (SELECT index_name FROM user_indexes WHERE index_name LIKE 'IDX\_%' ESCAPE '\') LOOP
    EXECUTE IMMEDIATE 'DROP INDEX ' || i.index_name;
  END LOOP;
END;
/

-- Fresh optimizer statistics for all tables
EXEC DBMS_STATS.GATHER_SCHEMA_STATS(ownname => USER, cascade => TRUE);

-- ===========================================================================
-- Execution plan BEFORE: one card's payment history, newest first.
-- This is the query the HIGH_AMOUNT rule and the account risk score run.
-- Expected: TABLE ACCESS FULL on TRANSACTIONS (all 555,719 rows read).
-- ===========================================================================
EXPLAIN PLAN SET STATEMENT_ID = 'before' FOR
SELECT trans_datetime, amount
FROM   transactions
WHERE  account_id = 42
ORDER  BY trans_datetime DESC;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'before', 'TYPICAL'));

-- ===========================================================================
-- Indexes (idx_<table>_<column>), all in FRAUD_IDX
-- ===========================================================================

-- Foreign key: ZIP_CODES.city_id -> CITIES (join, and protects deletes on CITIES)
CREATE INDEX idx_zip_codes_city_id ON zip_codes (city_id) TABLESPACE fraud_idx;

-- Foreign key: ACCOUNTS.zip_code -> ZIP_CODES (join accounts to their location)
CREATE INDEX idx_accounts_zip_code ON accounts (zip_code) TABLESPACE fraud_idx;

-- Foreign key: MERCHANTS.category_id -> MERCHANT_CATEGORIES. The unique index
-- (merchant_name, category_id) starts with the name, so it does not cover this.
CREATE INDEX idx_merchants_category_id ON merchants (category_id) TABLESPACE fraud_idx;

-- Composite. Foreign key TRANSACTIONS.account_id (leading column) plus the
-- date, so "one account's payments in date order" is read from the index
-- without sorting. Used by the HIGH_AMOUNT rule and the risk score.
CREATE INDEX idx_transactions_account_datetime
  ON transactions (account_id, trans_datetime) TABLESPACE fraud_idx;

-- Foreign key: TRANSACTIONS.merchant_id -> MERCHANTS (reports per merchant)
CREATE INDEX idx_transactions_merchant_id ON transactions (merchant_id) TABLESPACE fraud_idx;

-- Function-based: the daily summary (cursor in Phase V and vw_daily_fraud_summary)
-- filters and groups on the calendar day of the payment.
CREATE INDEX idx_transactions_trans_day
  ON transactions (TRUNC(trans_datetime)) TABLESPACE fraud_idx;

-- Foreign key: FRAUD_FLAGS.rule_id -> FRAUD_RULES. Needed for ON DELETE SET NULL,
-- otherwise deleting a rule scans and locks the whole FRAUD_FLAGS table.
-- (FRAUD_FLAGS.transaction_id is already the leading column of the unique
--  index uq_fraud_flags_txn_rule, so that foreign key is covered.)
CREATE INDEX idx_fraud_flags_rule_id ON fraud_flags (rule_id) TABLESPACE fraud_idx;

-- Analysts list open flags all day: WHERE flag_status = 'OPEN'
CREATE INDEX idx_fraud_flags_flag_status ON fraud_flags (flag_status) TABLESPACE fraud_idx;

-- Look up the history of one flag in the audit log
CREATE INDEX idx_audit_log_flag_id ON audit_log (flag_id) TABLESPACE fraud_idx;

EXEC DBMS_STATS.GATHER_SCHEMA_STATS(ownname => USER, cascade => TRUE);

-- ===========================================================================
-- Execution plan AFTER: same query.
-- Expected: INDEX RANGE SCAN (DESCENDING) on IDX_TRANSACTIONS_ACCOUNT_DATETIME,
-- no full scan and no SORT step, with a much lower cost.
-- ===========================================================================
EXPLAIN PLAN SET STATEMENT_ID = 'after' FOR
SELECT trans_datetime, amount
FROM   transactions
WHERE  account_id = 42
ORDER  BY trans_datetime DESC;

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(NULL, 'after', 'TYPICAL'));

-- ===========================================================================
-- All indexes, their type, columns and tablespace
-- ===========================================================================
COLUMN index_name      FORMAT A36
COLUMN table_name      FORMAT A20
COLUMN columns         FORMAT A40
COLUMN index_type      FORMAT A22
COLUMN tablespace_name FORMAT A12
SELECT i.index_name, i.table_name, i.index_type, i.uniqueness, i.tablespace_name,
       LISTAGG(c.column_name, ', ') WITHIN GROUP (ORDER BY c.column_position) AS columns
FROM   user_indexes i
JOIN   user_ind_columns c ON c.index_name = i.index_name
WHERE  i.table_name NOT LIKE 'STG%'
GROUP  BY i.index_name, i.table_name, i.index_type, i.uniqueness, i.tablespace_name
ORDER  BY i.table_name, i.index_name;

SET ECHO OFF
