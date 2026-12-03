-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase IV
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : database/ddl/01_create_tables.sql
-- Purpose    : Task 3 - create the sequences and the 9 tables in the data
--              tablespace FRAUD_DATA, parent tables before child tables.
--              Columns, NOT NULL and DEFAULT are defined here; primary keys,
--              unique, foreign keys and check constraints are in 02.
-- Notes      : * Every NOT NULL is a named constraint (nn_<table>_<column>)
--                so no system name (SYS_C...) is ever generated.
--              * Surrogate keys use a sequence as DEFAULT (seq_<table>)
--                instead of IDENTITY, because IDENTITY creates an unnamed
--                SYS_C NOT NULL constraint.
-- ============================================================================

SET ECHO ON
SET LINESIZE 200
SHOW CON_NAME
SHOW USER

-- ---------------------------------------------------------------------------
-- Clean start: drop the tables and sequences if this script is run again.
-- (Child tables first. Errors for objects that do not exist are ignored.)
-- ---------------------------------------------------------------------------
BEGIN
  FOR t IN (SELECT table_name FROM user_tables
            WHERE table_name IN ('AUDIT_LOG','FRAUD_FLAGS','FRAUD_RULES','TRANSACTIONS',
                                 'MERCHANTS','MERCHANT_CATEGORIES','ACCOUNTS','ZIP_CODES','CITIES')) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
  END LOOP;
  FOR s IN (SELECT sequence_name FROM user_sequences WHERE sequence_name LIKE 'SEQ\_%' ESCAPE '\') LOOP
    EXECUTE IMMEDIATE 'DROP SEQUENCE ' || s.sequence_name;
  END LOOP;
END;
/

-- ---------------------------------------------------------------------------
-- Sequences for the surrogate keys
-- ---------------------------------------------------------------------------
CREATE SEQUENCE seq_cities              START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_accounts            START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_merchant_categories START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_merchants           START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_transactions        START WITH 1 INCREMENT BY 1 CACHE 100;
CREATE SEQUENCE seq_fraud_rules         START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_fraud_flags         START WITH 1 INCREMENT BY 1 CACHE 100;
CREATE SEQUENCE seq_audit_log           START WITH 1 INCREMENT BY 1 CACHE 100;

-- ---------------------------------------------------------------------------
-- 1. CITIES  (parent of ZIP_CODES)
-- ---------------------------------------------------------------------------
CREATE TABLE cities (
  city_id      NUMBER(10)    DEFAULT seq_cities.NEXTVAL,
  city_name    VARCHAR2(80)  CONSTRAINT nn_cities_city_name  NOT NULL,
  state_code   CHAR(2)       CONSTRAINT nn_cities_state_code NOT NULL,
  population   NUMBER(10)
) TABLESPACE fraud_data;

-- ---------------------------------------------------------------------------
-- 2. ZIP_CODES  (child of CITIES, parent of ACCOUNTS) - natural key
-- ---------------------------------------------------------------------------
CREATE TABLE zip_codes (
  zip_code     VARCHAR2(5),
  city_id      NUMBER(10)    CONSTRAINT nn_zip_codes_city_id   NOT NULL,
  latitude     NUMBER(9,6)   CONSTRAINT nn_zip_codes_latitude  NOT NULL,
  longitude    NUMBER(9,6)   CONSTRAINT nn_zip_codes_longitude NOT NULL
) TABLESPACE fraud_data;

-- ---------------------------------------------------------------------------
-- 3. ACCOUNTS  (child of ZIP_CODES, parent of TRANSACTIONS)
-- ---------------------------------------------------------------------------
CREATE TABLE accounts (
  account_id   NUMBER(10)    DEFAULT seq_accounts.NEXTVAL,
  card_hash    CHAR(16)      CONSTRAINT nn_accounts_card_hash  NOT NULL,
  card_last4   CHAR(4)       CONSTRAINT nn_accounts_card_last4 NOT NULL,
  gender       CHAR(1)       CONSTRAINT nn_accounts_gender     NOT NULL,
  birth_year   NUMBER(4),
  zip_code     VARCHAR2(5)   CONSTRAINT nn_accounts_zip_code   NOT NULL,
  created_at   DATE          DEFAULT SYSDATE CONSTRAINT nn_accounts_created_at NOT NULL
) TABLESPACE fraud_data;

-- ---------------------------------------------------------------------------
-- 4. MERCHANT_CATEGORIES  (lookup, parent of MERCHANTS)
-- ---------------------------------------------------------------------------
CREATE TABLE merchant_categories (
  category_id    NUMBER(10)    DEFAULT seq_merchant_categories.NEXTVAL,
  category_code  VARCHAR2(30)  CONSTRAINT nn_merchant_categories_code NOT NULL
) TABLESPACE fraud_data;

-- ---------------------------------------------------------------------------
-- 5. MERCHANTS  (child of MERCHANT_CATEGORIES, parent of TRANSACTIONS)
-- ---------------------------------------------------------------------------
CREATE TABLE merchants (
  merchant_id    NUMBER(10)    DEFAULT seq_merchants.NEXTVAL,
  merchant_name  VARCHAR2(100) CONSTRAINT nn_merchants_merchant_name NOT NULL,
  category_id    NUMBER(10)    CONSTRAINT nn_merchants_category_id   NOT NULL
) TABLESPACE fraud_data;

-- ---------------------------------------------------------------------------
-- 6. TRANSACTIONS  (child of ACCOUNTS and MERCHANTS)
-- ---------------------------------------------------------------------------
CREATE TABLE transactions (
  transaction_id  NUMBER(10)    DEFAULT seq_transactions.NEXTVAL,
  trans_num       CHAR(32)      CONSTRAINT nn_transactions_trans_num      NOT NULL,
  account_id      NUMBER(10)    CONSTRAINT nn_transactions_account_id     NOT NULL,
  merchant_id     NUMBER(10)    CONSTRAINT nn_transactions_merchant_id    NOT NULL,
  trans_datetime  DATE          CONSTRAINT nn_transactions_trans_datetime NOT NULL,
  amount          NUMBER(10,2)  CONSTRAINT nn_transactions_amount         NOT NULL,
  merch_lat       NUMBER(9,6),
  merch_long      NUMBER(9,6),
  is_fraud        NUMBER(1)     DEFAULT 0 CONSTRAINT nn_transactions_is_fraud NOT NULL
) TABLESPACE fraud_data;

-- ---------------------------------------------------------------------------
-- 7. FRAUD_RULES  (parent of FRAUD_FLAGS)
-- ---------------------------------------------------------------------------
CREATE TABLE fraud_rules (
  rule_id          NUMBER(10)     DEFAULT seq_fraud_rules.NEXTVAL,
  rule_code        VARCHAR2(30)   CONSTRAINT nn_fraud_rules_rule_code   NOT NULL,
  rule_name        VARCHAR2(100)  CONSTRAINT nn_fraud_rules_rule_name   NOT NULL,
  description      VARCHAR2(400),
  threshold_value  NUMBER(10,2),
  risk_weight      NUMBER(3)      CONSTRAINT nn_fraud_rules_risk_weight NOT NULL,
  is_active        CHAR(1)        DEFAULT 'Y' CONSTRAINT nn_fraud_rules_is_active NOT NULL
) TABLESPACE fraud_data;

-- ---------------------------------------------------------------------------
-- 8. FRAUD_FLAGS  (junction: TRANSACTIONS <-> FRAUD_RULES)
--    rule_id is nullable on purpose: ON DELETE SET NULL keeps the flag when
--    its rule is retired.
-- ---------------------------------------------------------------------------
CREATE TABLE fraud_flags (
  flag_id         NUMBER(10)     DEFAULT seq_fraud_flags.NEXTVAL,
  transaction_id  NUMBER(10)     CONSTRAINT nn_fraud_flags_transaction_id NOT NULL,
  rule_id         NUMBER(10),
  flag_reason     VARCHAR2(200)  CONSTRAINT nn_fraud_flags_flag_reason    NOT NULL,
  flag_status     VARCHAR2(10)   DEFAULT 'OPEN'  CONSTRAINT nn_fraud_flags_flag_status NOT NULL,
  flagged_at      DATE           DEFAULT SYSDATE CONSTRAINT nn_fraud_flags_flagged_at  NOT NULL,
  reviewed_at     DATE,
  reviewed_by     VARCHAR2(30)
) TABLESPACE fraud_data;

-- ---------------------------------------------------------------------------
-- 9. AUDIT_LOG  (history of changes to FRAUD_FLAGS, filled by a trigger
--    in Phase V). flag_id has no foreign key so history survives deletes.
-- ---------------------------------------------------------------------------
CREATE TABLE audit_log (
  audit_id     NUMBER(10)     DEFAULT seq_audit_log.NEXTVAL,
  flag_id      NUMBER(10)     CONSTRAINT nn_audit_log_flag_id NOT NULL,
  action       VARCHAR2(6)    CONSTRAINT nn_audit_log_action  NOT NULL,
  old_status   VARCHAR2(10),
  new_status   VARCHAR2(10),
  changed_by   VARCHAR2(128)  DEFAULT USER         CONSTRAINT nn_audit_log_changed_by NOT NULL,
  changed_at   TIMESTAMP      DEFAULT SYSTIMESTAMP CONSTRAINT nn_audit_log_changed_at NOT NULL
) TABLESPACE fraud_data;

-- Confirm: 9 tables, all in FRAUD_DATA
COLUMN table_name      FORMAT A22
COLUMN tablespace_name FORMAT A15
SELECT table_name, tablespace_name FROM user_tables
WHERE  table_name NOT LIKE 'STG%' ORDER BY table_name;

SET ECHO OFF
