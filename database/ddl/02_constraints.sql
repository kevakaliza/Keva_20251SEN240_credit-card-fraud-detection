-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase IV
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : database/ddl/02_constraints.sql
-- Purpose    : Tasks 3 and 4 - add every PRIMARY KEY, UNIQUE, FOREIGN KEY
--              (with its delete rule) and CHECK constraint, all named, all
--              ENABLED and VALIDATED. The indexes behind PK and UNIQUE
--              constraints go to the index tablespace FRAUD_IDX.
-- ============================================================================

SET ECHO ON
SET LINESIZE 200
SET PAGESIZE 200
SHOW CON_NAME

-- ===========================================================================
-- PRIMARY KEYS  (pk_<table>)
-- ===========================================================================
ALTER TABLE cities              ADD CONSTRAINT pk_cities              PRIMARY KEY (city_id)        USING INDEX TABLESPACE fraud_idx;
ALTER TABLE zip_codes           ADD CONSTRAINT pk_zip_codes           PRIMARY KEY (zip_code)       USING INDEX TABLESPACE fraud_idx;
ALTER TABLE accounts            ADD CONSTRAINT pk_accounts            PRIMARY KEY (account_id)     USING INDEX TABLESPACE fraud_idx;
ALTER TABLE merchant_categories ADD CONSTRAINT pk_merchant_categories PRIMARY KEY (category_id)    USING INDEX TABLESPACE fraud_idx;
ALTER TABLE merchants           ADD CONSTRAINT pk_merchants           PRIMARY KEY (merchant_id)    USING INDEX TABLESPACE fraud_idx;
ALTER TABLE transactions        ADD CONSTRAINT pk_transactions        PRIMARY KEY (transaction_id) USING INDEX TABLESPACE fraud_idx;
ALTER TABLE fraud_rules         ADD CONSTRAINT pk_fraud_rules         PRIMARY KEY (rule_id)        USING INDEX TABLESPACE fraud_idx;
ALTER TABLE fraud_flags         ADD CONSTRAINT pk_fraud_flags         PRIMARY KEY (flag_id)        USING INDEX TABLESPACE fraud_idx;
ALTER TABLE audit_log           ADD CONSTRAINT pk_audit_log           PRIMARY KEY (audit_id)       USING INDEX TABLESPACE fraud_idx;

-- ===========================================================================
-- UNIQUE  (uq_<table>_<column>)
-- ===========================================================================
-- Two states can have a city with the same name, so the pair must be unique.
ALTER TABLE cities              ADD CONSTRAINT uq_cities_city_state
  UNIQUE (city_name, state_code) USING INDEX TABLESPACE fraud_idx;
-- One account per card: the hash identifies the card without storing it.
ALTER TABLE accounts            ADD CONSTRAINT uq_accounts_card_hash
  UNIQUE (card_hash) USING INDEX TABLESPACE fraud_idx;
ALTER TABLE merchant_categories ADD CONSTRAINT uq_merchant_categories_code
  UNIQUE (category_code) USING INDEX TABLESPACE fraud_idx;
-- Phase II finding: 7 merchant names are reused in two categories, so a
-- merchant is identified by its name together with its category.
ALTER TABLE merchants           ADD CONSTRAINT uq_merchants_name_category
  UNIQUE (merchant_name, category_id) USING INDEX TABLESPACE fraud_idx;
-- The source system's transaction reference must never repeat.
ALTER TABLE transactions        ADD CONSTRAINT uq_transactions_trans_num
  UNIQUE (trans_num) USING INDEX TABLESPACE fraud_idx;
ALTER TABLE fraud_rules         ADD CONSTRAINT uq_fraud_rules_rule_code
  UNIQUE (rule_code) USING INDEX TABLESPACE fraud_idx;
-- A rule flags a given transaction at most once.
ALTER TABLE fraud_flags         ADD CONSTRAINT uq_fraud_flags_txn_rule
  UNIQUE (transaction_id, rule_id) USING INDEX TABLESPACE fraud_idx;

-- ===========================================================================
-- FOREIGN KEYS  (fk_<child>_<parent>)  with the delete rule from Task 4
-- ===========================================================================
-- NO ACTION: a city cannot disappear while ZIP codes point to it.
ALTER TABLE zip_codes    ADD CONSTRAINT fk_zip_codes_cities
  FOREIGN KEY (city_id) REFERENCES cities (city_id);

-- NO ACTION: a ZIP code cannot be deleted while accounts live there.
ALTER TABLE accounts     ADD CONSTRAINT fk_accounts_zip_codes
  FOREIGN KEY (zip_code) REFERENCES zip_codes (zip_code);

-- NO ACTION: a category cannot be deleted while merchants use it.
ALTER TABLE merchants    ADD CONSTRAINT fk_merchants_merchant_categories
  FOREIGN KEY (category_id) REFERENCES merchant_categories (category_id);

-- NO ACTION: payment history must never be lost by deleting an account.
ALTER TABLE transactions ADD CONSTRAINT fk_transactions_accounts
  FOREIGN KEY (account_id) REFERENCES accounts (account_id);

-- NO ACTION: payment history must never be lost by deleting a merchant.
ALTER TABLE transactions ADD CONSTRAINT fk_transactions_merchants
  FOREIGN KEY (merchant_id) REFERENCES merchants (merchant_id);

-- ON DELETE CASCADE: a flag has no meaning without its transaction.
ALTER TABLE fraud_flags  ADD CONSTRAINT fk_fraud_flags_transactions
  FOREIGN KEY (transaction_id) REFERENCES transactions (transaction_id)
  ON DELETE CASCADE;

-- ON DELETE SET NULL: if a rule is retired, its flags stay on record for
-- the analysts and the audit trail, with rule_id left empty.
ALTER TABLE fraud_flags  ADD CONSTRAINT fk_fraud_flags_fraud_rules
  FOREIGN KEY (rule_id) REFERENCES fraud_rules (rule_id)
  ON DELETE SET NULL;

-- ===========================================================================
-- CHECK  (ck_<table>_<column>)
-- ===========================================================================
-- CITIES
ALTER TABLE cities ADD CONSTRAINT ck_cities_state_code
  CHECK (REGEXP_LIKE(state_code, '^[A-Z]{2}$'));
ALTER TABLE cities ADD CONSTRAINT ck_cities_population
  CHECK (population IS NULL OR population >= 0);

-- ZIP_CODES
ALTER TABLE zip_codes ADD CONSTRAINT ck_zip_codes_zip_code
  CHECK (REGEXP_LIKE(zip_code, '^[0-9]{5}$'));
ALTER TABLE zip_codes ADD CONSTRAINT ck_zip_codes_latitude
  CHECK (latitude BETWEEN -90 AND 90);
ALTER TABLE zip_codes ADD CONSTRAINT ck_zip_codes_longitude
  CHECK (longitude BETWEEN -180 AND 180);

-- ACCOUNTS
ALTER TABLE accounts ADD CONSTRAINT ck_accounts_card_hash
  CHECK (REGEXP_LIKE(card_hash, '^[0-9a-f]{16}$'));
ALTER TABLE accounts ADD CONSTRAINT ck_accounts_card_last4
  CHECK (REGEXP_LIKE(card_last4, '^[0-9]{4}$'));
ALTER TABLE accounts ADD CONSTRAINT ck_accounts_gender
  CHECK (gender IN ('F', 'M'));
ALTER TABLE accounts ADD CONSTRAINT ck_accounts_birth_year
  CHECK (birth_year IS NULL OR birth_year BETWEEN 1900 AND 2015);

-- MERCHANT_CATEGORIES: codes such as grocery_pos (lower case, underscores)
ALTER TABLE merchant_categories ADD CONSTRAINT ck_merchant_categories_code
  CHECK (REGEXP_LIKE(category_code, '^[a-z_]+$'));

-- MERCHANTS: the generator prefix "fraud_" must have been removed
ALTER TABLE merchants ADD CONSTRAINT ck_merchants_merchant_name
  CHECK (merchant_name NOT LIKE 'fraud\_%' ESCAPE '\');

-- TRANSACTIONS
ALTER TABLE transactions ADD CONSTRAINT ck_transactions_amount
  CHECK (amount > 0);
ALTER TABLE transactions ADD CONSTRAINT ck_transactions_is_fraud
  CHECK (is_fraud IN (0, 1));
ALTER TABLE transactions ADD CONSTRAINT ck_transactions_trans_num
  CHECK (REGEXP_LIKE(trans_num, '^[0-9a-f]{32}$'));
ALTER TABLE transactions ADD CONSTRAINT ck_transactions_trans_datetime
  CHECK (trans_datetime >= DATE '2000-01-01');
ALTER TABLE transactions ADD CONSTRAINT ck_transactions_merch_lat
  CHECK (merch_lat IS NULL OR merch_lat BETWEEN -90 AND 90);
ALTER TABLE transactions ADD CONSTRAINT ck_transactions_merch_long
  CHECK (merch_long IS NULL OR merch_long BETWEEN -180 AND 180);

-- FRAUD_RULES
ALTER TABLE fraud_rules ADD CONSTRAINT ck_fraud_rules_rule_code
  CHECK (rule_code = UPPER(rule_code));
ALTER TABLE fraud_rules ADD CONSTRAINT ck_fraud_rules_threshold_value
  CHECK (threshold_value IS NULL OR threshold_value > 0);
ALTER TABLE fraud_rules ADD CONSTRAINT ck_fraud_rules_risk_weight
  CHECK (risk_weight BETWEEN 1 AND 100);
ALTER TABLE fraud_rules ADD CONSTRAINT ck_fraud_rules_is_active
  CHECK (is_active IN ('Y', 'N'));

-- FRAUD_FLAGS
ALTER TABLE fraud_flags ADD CONSTRAINT ck_fraud_flags_flag_status
  CHECK (flag_status IN ('OPEN', 'CONFIRMED', 'DISMISSED'));
-- A flag cannot be reviewed before it was raised.
ALTER TABLE fraud_flags ADD CONSTRAINT ck_fraud_flags_reviewed_at
  CHECK (reviewed_at IS NULL OR reviewed_at >= flagged_at);
-- A reviewed flag must say who reviewed it, and only reviewed flags may.
ALTER TABLE fraud_flags ADD CONSTRAINT ck_fraud_flags_reviewed_by
  CHECK ((reviewed_at IS NULL AND reviewed_by IS NULL)
      OR (reviewed_at IS NOT NULL AND reviewed_by IS NOT NULL));

-- AUDIT_LOG
ALTER TABLE audit_log ADD CONSTRAINT ck_audit_log_action
  CHECK (action IN ('INSERT', 'UPDATE', 'DELETE'));
ALTER TABLE audit_log ADD CONSTRAINT ck_audit_log_old_status
  CHECK (old_status IS NULL OR old_status IN ('OPEN', 'CONFIRMED', 'DISMISSED'));
ALTER TABLE audit_log ADD CONSTRAINT ck_audit_log_new_status
  CHECK (new_status IS NULL OR new_status IN ('OPEN', 'CONFIRMED', 'DISMISSED'));

-- ===========================================================================
-- Status of every constraint (Task 3): name, type, table, status, validated
-- P = primary key, U = unique, R = foreign key, C = check / NOT NULL
-- ===========================================================================
COLUMN constraint_name FORMAT A34
COLUMN type            FORMAT A11
COLUMN table_name      FORMAT A20
COLUMN delete_rule     FORMAT A11
SELECT constraint_name,
       DECODE(constraint_type, 'P','PRIMARY KEY', 'U','UNIQUE', 'R','FOREIGN KEY',
              'C', CASE WHEN constraint_name LIKE 'NN\_%' ESCAPE '\' THEN 'NOT NULL' ELSE 'CHECK' END) AS type,
       table_name, status, validated, delete_rule
FROM   user_constraints
WHERE  table_name IN ('CITIES','ZIP_CODES','ACCOUNTS','MERCHANT_CATEGORIES','MERCHANTS',
                      'TRANSACTIONS','FRAUD_RULES','FRAUD_FLAGS','AUDIT_LOG')
ORDER  BY table_name, constraint_type, constraint_name;

-- Proof that no constraint has a system-generated name (expect: no rows)
SELECT constraint_name, table_name FROM user_constraints
WHERE  constraint_name LIKE 'SYS\_C%' ESCAPE '\'
AND    table_name NOT LIKE 'BIN$%';

SET ECHO OFF
