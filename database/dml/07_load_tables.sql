-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase IV
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : database/dml/07_load_tables.sql
-- Purpose    : Task 9 - move the cleaned data from STG_CLEAN into the tables,
--              parent tables first, so every foreign key finds its parent:
--                CITIES -> ZIP_CODES -> ACCOUNTS
--                MERCHANT_CATEGORIES -> MERCHANTS -> TRANSACTIONS
--                FRAUD_RULES -> FRAUD_FLAGS (first batch of flags)
--              IDs are numbered in the order values first appear in the raw
--              file, matching the Phase II trace (scripts/phase2_profile.py).
--              All constraints stay ENABLED and VALIDATED during the load.
-- ============================================================================

SET ECHO ON
SET LINESIZE 200
SET TIMING ON
SHOW CON_NAME

-- Clean start if run again (children first)
DELETE FROM audit_log;
DELETE FROM fraud_flags;
DELETE FROM fraud_rules;
DELETE FROM transactions;
DELETE FROM merchants;
DELETE FROM merchant_categories;
DELETE FROM accounts;
DELETE FROM zip_codes;
DELETE FROM cities;
COMMIT;

-- 1. CITIES: one row per (city, state)
INSERT INTO cities (city_id, city_name, state_code, population)
SELECT ROW_NUMBER() OVER (ORDER BY first_row), city, state_code, population
FROM  (SELECT city, state_code, MAX(population) AS population, MIN(row_index) AS first_row
       FROM   stg_clean GROUP BY city, state_code);

-- 2. ZIP_CODES: one row per ZIP code, pointing to its city
INSERT INTO zip_codes (zip_code, city_id, latitude, longitude)
SELECT z.zip_code, c.city_id, z.latitude, z.longitude
FROM  (SELECT zip_code, city, state_code, MAX(latitude) AS latitude, MAX(longitude) AS longitude
       FROM   stg_clean GROUP BY zip_code, city, state_code) z
JOIN   cities c ON c.city_name = z.city AND c.state_code = z.state_code;

-- 3. ACCOUNTS: one row per card
INSERT INTO accounts (account_id, card_hash, card_last4, gender, birth_year, zip_code)
SELECT ROW_NUMBER() OVER (ORDER BY first_row), card_hash, card_last4, gender, birth_year, zip_code
FROM  (SELECT card_hash, MAX(card_last4) AS card_last4, MAX(gender) AS gender,
              MAX(birth_year) AS birth_year, MAX(zip_code) AS zip_code, MIN(row_index) AS first_row
       FROM   stg_clean GROUP BY card_hash);

-- 4. MERCHANT_CATEGORIES
INSERT INTO merchant_categories (category_id, category_code)
SELECT ROW_NUMBER() OVER (ORDER BY first_row), category_code
FROM  (SELECT category_code, MIN(row_index) AS first_row FROM stg_clean GROUP BY category_code);

-- 5. MERCHANTS: one row per (merchant name, category)
INSERT INTO merchants (merchant_id, merchant_name, category_id)
SELECT ROW_NUMBER() OVER (ORDER BY m.first_row), m.merchant_name, mc.category_id
FROM  (SELECT merchant_name, category_code, MIN(row_index) AS first_row
       FROM   stg_clean GROUP BY merchant_name, category_code) m
JOIN   merchant_categories mc ON mc.category_code = m.category_code;

-- 6. TRANSACTIONS: transaction_id = raw row index + 1
INSERT INTO transactions (transaction_id, trans_num, account_id, merchant_id,
                          trans_datetime, amount, merch_lat, merch_long, is_fraud)
SELECT s.row_index + 1, s.trans_num, a.account_id, m.merchant_id,
       s.trans_datetime, s.amount, s.merch_lat, s.merch_long, s.is_fraud
FROM   stg_clean s
JOIN   accounts a             ON a.card_hash = s.card_hash
JOIN   merchant_categories mc ON mc.category_code = s.category_code
JOIN   merchants m            ON m.merchant_name = s.merchant_name AND m.category_id = mc.category_id;

COMMIT;

-- 7. FRAUD_RULES: the rules the PL/SQL package will apply (Phase V).
--    rule_id and is_active come from their DEFAULTs.
INSERT INTO fraud_rules (rule_code, rule_name, description, threshold_value, risk_weight)
VALUES ('HIGH_AMOUNT', 'Amount far above account average',
        'Amount is more than threshold_value times the average amount of the same account', 3, 40);
INSERT INTO fraud_rules (rule_code, rule_name, description, threshold_value, risk_weight)
VALUES ('LARGE_AMOUNT', 'Very large single payment',
        'Amount is above threshold_value US dollars', 1000, 30);
INSERT INTO fraud_rules (rule_code, rule_name, description, threshold_value, risk_weight)
VALUES ('NIGHT_ONLINE', 'Online payment at night',
        'Online category (_net) between 00:00 and 04:59', NULL, 20);
INSERT INTO fraud_rules (rule_code, rule_name, description, threshold_value, risk_weight, is_active)
VALUES ('FAR_FROM_HOME', 'Purchase far from home',
        'Purchase location more than threshold_value degrees from the home ZIP (not active yet)', 1.5, 10, 'N');

-- 8. FRAUD_FLAGS: first batch of flags, raised set-based by the two amount
--    rules so the flag tables hold real data. In Phase V the trigger and the
--    package raise flags automatically for new transactions.
INSERT INTO fraud_flags (transaction_id, rule_id, flag_reason)
SELECT t.transaction_id, r.rule_id,
       'Amount ' || TO_CHAR(ROUND(t.amount / t.avg_amount, 1), 'FM99990.0') || 'x the account average'
FROM  (SELECT transaction_id, amount,
              AVG(amount) OVER (PARTITION BY account_id) AS avg_amount
       FROM   transactions) t
CROSS JOIN fraud_rules r
WHERE  r.rule_code = 'HIGH_AMOUNT'
AND    t.amount > r.threshold_value * t.avg_amount;

INSERT INTO fraud_flags (transaction_id, rule_id, flag_reason)
SELECT t.transaction_id, r.rule_id,
       'Amount ' || TO_CHAR(t.amount, 'FM999,990.00') || ' USD is above ' || TO_CHAR(r.threshold_value, 'FM999,990') || ' USD'
FROM   transactions t
CROSS JOIN fraud_rules r
WHERE  r.rule_code = 'LARGE_AMOUNT'
AND    t.amount > r.threshold_value;

COMMIT;

-- ---------------------------------------------------------------------------
-- Move every sequence past the highest loaded ID, so new rows (Phase V)
-- get the next free number from the DEFAULT.
-- ---------------------------------------------------------------------------
DECLARE
  PROCEDURE restart_seq(p_seq VARCHAR2, p_table VARCHAR2, p_col VARCHAR2) IS
    v_next NUMBER;
  BEGIN
    EXECUTE IMMEDIATE 'SELECT NVL(MAX(' || p_col || '), 0) + 1 FROM ' || p_table INTO v_next;
    EXECUTE IMMEDIATE 'ALTER SEQUENCE ' || p_seq || ' RESTART START WITH ' || v_next;
  END;
BEGIN
  restart_seq('seq_cities',              'cities',              'city_id');
  restart_seq('seq_accounts',            'accounts',            'account_id');
  restart_seq('seq_merchant_categories', 'merchant_categories', 'category_id');
  restart_seq('seq_merchants',           'merchants',           'merchant_id');
  restart_seq('seq_transactions',        'transactions',        'transaction_id');
END;
/

-- Row counts per table
SELECT 'CITIES' AS table_name, COUNT(*) AS row_count FROM cities UNION ALL
SELECT 'ZIP_CODES',           COUNT(*) FROM zip_codes           UNION ALL
SELECT 'ACCOUNTS',            COUNT(*) FROM accounts            UNION ALL
SELECT 'MERCHANT_CATEGORIES', COUNT(*) FROM merchant_categories UNION ALL
SELECT 'MERCHANTS',           COUNT(*) FROM merchants           UNION ALL
SELECT 'TRANSACTIONS',        COUNT(*) FROM transactions        UNION ALL
SELECT 'FRAUD_RULES',         COUNT(*) FROM fraud_rules         UNION ALL
SELECT 'FRAUD_FLAGS',         COUNT(*) FROM fraud_flags         UNION ALL
SELECT 'AUDIT_LOG',           COUNT(*) FROM audit_log;

SET TIMING OFF
SET ECHO OFF
