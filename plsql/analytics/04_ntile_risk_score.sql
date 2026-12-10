-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/analytics/04_ntile_risk_score.sql
-- Window fn  : NTILE(4) OVER (ORDER BY risk_score DESC)
--              (also calls the PL/SQL function fn_account_risk_score from SQL)
-- QUESTION   : Does our risk score really separate risky cards from safe
--              ones? Cards are split into 4 equal groups by score; quartile
--              1 = highest scores.
-- HOW TO READ: if FRAUD_PCT falls from quartile 1 to quartile 4, the score
--              works and analysts should review quartile-1 cards first. If
--              the quartiles have similar fraud rates, the rule weights in
--              FRAUD_RULES need to be changed.
-- ============================================================================
COLUMN quartile    FORMAT 9
COLUMN cards       FORMAT 9,990
COLUMN min_score   FORMAT 990.00
COLUMN max_score   FORMAT 990.00
COLUMN payments    FORMAT 999,990
COLUMN fraud       FORMAT 9,990
COLUMN fraud_pct   FORMAT 990.00
WITH scored AS (
  SELECT a.account_id,
         fn_account_risk_score(a.account_id) AS risk_score
  FROM   accounts a
), quartiles AS (
  SELECT account_id,
         risk_score,
         NTILE(4) OVER (ORDER BY risk_score DESC, account_id) AS quartile
  FROM   scored
)
SELECT q.quartile,
       COUNT(DISTINCT q.account_id)                 AS cards,
       MIN(q.risk_score)                            AS min_score,
       MAX(q.risk_score)                            AS max_score,
       COUNT(t.transaction_id)                      AS payments,
       SUM(t.is_fraud)                              AS fraud,
       ROUND(100 * SUM(t.is_fraud) / COUNT(t.transaction_id), 2) AS fraud_pct
FROM   quartiles q
JOIN   transactions t ON t.account_id = q.account_id
GROUP  BY q.quartile
ORDER  BY q.quartile;
