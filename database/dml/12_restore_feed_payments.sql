-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : database/dml/12_restore_feed_payments.sql
-- Purpose    : Repair. The first version of tests/04_test_package.sql
--              removed its test payments with  trans_num LIKE 'feed%'.
--              4 real payments in the dataset also have a payment number
--              starting with 'feed', so they were deleted too
--              (555,719 -> 555,715). None of them was fraud or had a flag.
--              This script puts them back from STG_CLEAN, with the same
--              transaction_id as the Phase IV load (row_index + 1).
--              The test script now deletes only its 3 exact test numbers.
--              Safe to run twice: rows already present are skipped.
-- ============================================================================
SET FEEDBACK ON
SHOW CON_NAME
PROMPT === Payments before the repair (expect 555715)
SELECT COUNT(*) AS payments FROM transactions;

INSERT INTO transactions (transaction_id, trans_num, account_id, merchant_id,
                          trans_datetime, amount, merch_lat, merch_long, is_fraud)
SELECT s.row_index + 1, s.trans_num, a.account_id, m.merchant_id,
       s.trans_datetime, s.amount, s.merch_lat, s.merch_long, s.is_fraud
FROM   stg_clean s
JOIN   accounts a             ON a.card_hash = s.card_hash
JOIN   merchant_categories mc ON mc.category_code = s.category_code
JOIN   merchants m            ON m.merchant_name = s.merchant_name AND m.category_id = mc.category_id
WHERE  s.trans_num LIKE 'feed%'
AND    NOT EXISTS (SELECT 1 FROM transactions t WHERE t.transaction_id = s.row_index + 1);
COMMIT;

PROMPT === Payments after the repair (expect 555719), and the restored rows
SELECT COUNT(*) AS payments FROM transactions;
COLUMN trans_num FORMAT A32
SELECT transaction_id, trans_num, amount, is_fraud
FROM   transactions WHERE trans_num LIKE 'feed%' ORDER BY transaction_id;
