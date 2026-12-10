-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/analytics/01_rank_merchants.sql
-- Window fn  : RANK() OVER (PARTITION BY category ...), DENSE_RANK() OVER (...)
-- QUESTION   : In each kind of shop (merchant category), which merchant has
--              had the most real fraud, so the fraud team watches it first?
-- HOW TO READ: one row per category (rank 1 in that category); OVERALL_RANK
--              orders those leaders against each other. A merchant with a
--              high FRAUD_PCT is a better target for a merchant-level rule
--              than one that only has many payments.
-- ============================================================================
COLUMN category_code FORMAT A15
COLUMN merchant_name FORMAT A34
COLUMN payments      FORMAT 99,990
COLUMN fraud_cases   FORMAT 9,990
COLUMN fraud_pct     FORMAT 990.00
SELECT category_code, merchant_name, payments, fraud_cases, fraud_pct,
       rank_in_category, overall_rank
FROM  (SELECT mc.category_code,
              m.merchant_name,
              COUNT(*)                                     AS payments,
              SUM(t.is_fraud)                              AS fraud_cases,
              ROUND(100 * SUM(t.is_fraud) / COUNT(*), 2)   AS fraud_pct,
              RANK() OVER (PARTITION BY mc.category_code
                           ORDER BY SUM(t.is_fraud) DESC)  AS rank_in_category,
              DENSE_RANK() OVER (ORDER BY SUM(t.is_fraud) DESC) AS overall_rank
       FROM   transactions t
       JOIN   merchants m            ON m.merchant_id  = t.merchant_id
       JOIN   merchant_categories mc ON mc.category_id = m.category_id
       GROUP  BY mc.category_code, m.merchant_name)
WHERE  rank_in_category = 1
ORDER  BY fraud_cases DESC, category_code;
