-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase IV
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : database/tests/10_validation.sql
-- Purpose    : Task 10 - validate the load:
--                1. row counts: staging vs tables, with the expected numbers
--                2. no child row without its parent (orphan checks)
--                3. every constraint ENABLED and VALIDATED
--                4. join, GROUP BY and subquery tests
--              Output is also spooled to screenshots/10_validation_output.txt
-- ============================================================================

SET ECHO ON
SET LINESIZE 200
SET PAGESIZE 200
SPOOL screenshots/10_validation_output.txt
SHOW CON_NAME
SHOW USER
SELECT TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS validated_at FROM dual;

-- ===========================================================================
-- 1. Row counts: what staging says each table should hold, and what it holds
-- ===========================================================================
COLUMN check_name FORMAT A45
SELECT 'Staging rows loaded from the CSV' AS check_name,
       (SELECT COUNT(*) FROM stg_transactions) + (SELECT COUNT(*) FROM stg_rejected) AS expected,
       (SELECT COUNT(*) FROM stg_transactions) + (SELECT COUNT(*) FROM stg_rejected) AS actual FROM dual
UNION ALL
SELECT 'TRANSACTIONS = clean staging rows',
       (SELECT COUNT(*) FROM stg_clean), (SELECT COUNT(*) FROM transactions) FROM dual
UNION ALL
SELECT 'ACCOUNTS = distinct cards',
       (SELECT COUNT(DISTINCT card_hash) FROM stg_clean), (SELECT COUNT(*) FROM accounts) FROM dual
UNION ALL
SELECT 'MERCHANTS = distinct (merchant, category)',
       (SELECT COUNT(*) FROM (SELECT DISTINCT merchant_name, category_code FROM stg_clean)),
       (SELECT COUNT(*) FROM merchants) FROM dual
UNION ALL
SELECT 'MERCHANT_CATEGORIES = distinct categories',
       (SELECT COUNT(DISTINCT category_code) FROM stg_clean), (SELECT COUNT(*) FROM merchant_categories) FROM dual
UNION ALL
SELECT 'CITIES = distinct (city, state)',
       (SELECT COUNT(*) FROM (SELECT DISTINCT city, state_code FROM stg_clean)),
       (SELECT COUNT(*) FROM cities) FROM dual
UNION ALL
SELECT 'ZIP_CODES = distinct ZIP codes',
       (SELECT COUNT(DISTINCT zip_code) FROM stg_clean), (SELECT COUNT(*) FROM zip_codes) FROM dual
UNION ALL
SELECT 'Fraud rows (is_fraud = 1)',
       (SELECT COUNT(*) FROM stg_clean WHERE is_fraud = 1),
       (SELECT COUNT(*) FROM transactions WHERE is_fraud = 1) FROM dual
UNION ALL
SELECT 'Total amount (USD)',
       (SELECT SUM(amount) FROM stg_clean), (SELECT SUM(amount) FROM transactions) FROM dual;

-- Rows per table (FRAUD_RULES and FRAUD_FLAGS are not from the CSV;
-- AUDIT_LOG is empty until the Phase V audit trigger exists)
SELECT 'CITIES' AS table_name, COUNT(*) AS row_count FROM cities UNION ALL
SELECT 'ZIP_CODES',           COUNT(*) FROM zip_codes           UNION ALL
SELECT 'ACCOUNTS',            COUNT(*) FROM accounts            UNION ALL
SELECT 'MERCHANT_CATEGORIES', COUNT(*) FROM merchant_categories UNION ALL
SELECT 'MERCHANTS',           COUNT(*) FROM merchants           UNION ALL
SELECT 'TRANSACTIONS',        COUNT(*) FROM transactions        UNION ALL
SELECT 'FRAUD_RULES',         COUNT(*) FROM fraud_rules         UNION ALL
SELECT 'FRAUD_FLAGS',         COUNT(*) FROM fraud_flags         UNION ALL
SELECT 'AUDIT_LOG',           COUNT(*) FROM audit_log;

-- ===========================================================================
-- 2. Orphan checks: child rows whose parent is missing (expect 0 everywhere)
-- ===========================================================================
SELECT 'ZIP_CODES without CITY' AS orphan_check, COUNT(*) AS orphans
FROM   zip_codes z WHERE NOT EXISTS (SELECT 1 FROM cities c WHERE c.city_id = z.city_id)
UNION ALL
SELECT 'ACCOUNTS without ZIP_CODE', COUNT(*)
FROM   accounts a WHERE NOT EXISTS (SELECT 1 FROM zip_codes z WHERE z.zip_code = a.zip_code)
UNION ALL
SELECT 'MERCHANTS without CATEGORY', COUNT(*)
FROM   merchants m WHERE NOT EXISTS (SELECT 1 FROM merchant_categories c WHERE c.category_id = m.category_id)
UNION ALL
SELECT 'TRANSACTIONS without ACCOUNT', COUNT(*)
FROM   transactions t WHERE NOT EXISTS (SELECT 1 FROM accounts a WHERE a.account_id = t.account_id)
UNION ALL
SELECT 'TRANSACTIONS without MERCHANT', COUNT(*)
FROM   transactions t WHERE NOT EXISTS (SELECT 1 FROM merchants m WHERE m.merchant_id = t.merchant_id)
UNION ALL
SELECT 'FRAUD_FLAGS without TRANSACTION', COUNT(*)
FROM   fraud_flags f WHERE NOT EXISTS (SELECT 1 FROM transactions t WHERE t.transaction_id = f.transaction_id)
UNION ALL
SELECT 'FRAUD_FLAGS with unknown RULE', COUNT(*)
FROM   fraud_flags f WHERE f.rule_id IS NOT NULL
AND    NOT EXISTS (SELECT 1 FROM fraud_rules r WHERE r.rule_id = f.rule_id);

-- ===========================================================================
-- 3. Constraints: every one ENABLED and VALIDATED (expect 0 in the second query)
-- ===========================================================================
COLUMN constraint_name FORMAT A34
COLUMN table_name      FORMAT A20
SELECT table_name, constraint_type, COUNT(*) AS constraints,
       SUM(CASE WHEN status = 'ENABLED' AND validated = 'VALIDATED' THEN 1 ELSE 0 END) AS enabled_and_validated
FROM   user_constraints
WHERE  table_name IN ('CITIES','ZIP_CODES','ACCOUNTS','MERCHANT_CATEGORIES','MERCHANTS',
                      'TRANSACTIONS','FRAUD_RULES','FRAUD_FLAGS','AUDIT_LOG')
GROUP  BY table_name, constraint_type
ORDER  BY table_name, constraint_type;

SELECT constraint_name, table_name, status, validated
FROM   user_constraints
WHERE  table_name IN ('CITIES','ZIP_CODES','ACCOUNTS','MERCHANT_CATEGORIES','MERCHANTS',
                      'TRANSACTIONS','FRAUD_RULES','FRAUD_FLAGS','AUDIT_LOG')
AND   (status <> 'ENABLED' OR validated <> 'VALIDATED' OR constraint_name LIKE 'SYS\_C%' ESCAPE '\');

-- ===========================================================================
-- 4. Join, GROUP BY and subquery tests (more in queries/test_queries.sql)
-- ===========================================================================
COLUMN merchant_name FORMAT A30
COLUMN category_code FORMAT A15

PROMPT === JOIN + GROUP BY: top 5 merchants by number of fraud payments
SELECT * FROM (
  SELECT m.merchant_name, mc.category_code, COUNT(*) AS fraud_payments
  FROM   transactions t
  JOIN   merchants m            ON m.merchant_id  = t.merchant_id
  JOIN   merchant_categories mc ON mc.category_id = m.category_id
  WHERE  t.is_fraud = 1
  GROUP  BY m.merchant_name, mc.category_code
  ORDER  BY fraud_payments DESC)
WHERE ROWNUM <= 5;

PROMPT === SUBQUERY: accounts whose average payment is above the overall average
SELECT COUNT(*) AS accounts_above_average
FROM  (SELECT account_id, AVG(amount) AS avg_amount FROM transactions GROUP BY account_id)
WHERE avg_amount > (SELECT AVG(amount) FROM transactions);

PROMPT === How well do the two amount rules catch real fraud? (flags vs is_fraud label)
SELECT r.rule_code,
       COUNT(*)                                      AS flags,
       SUM(t.is_fraud)                               AS flags_on_real_fraud,
       ROUND(100 * SUM(t.is_fraud) / COUNT(*), 1)    AS precision_pct
FROM   fraud_flags f
JOIN   fraud_rules  r ON r.rule_id = f.rule_id
JOIN   transactions t ON t.transaction_id = f.transaction_id
GROUP  BY r.rule_code;

SPOOL OFF
SET ECHO OFF
