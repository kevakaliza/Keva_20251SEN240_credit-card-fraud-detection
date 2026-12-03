-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase IV
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : queries/test_queries.sql
-- Purpose    : Task 10 - test queries on the loaded data: joins, GROUP BY,
--              subqueries and the views.
-- ============================================================================

SET ECHO ON
SET LINESIZE 200
SET PAGESIZE 100
SHOW CON_NAME
COLUMN merchant_name FORMAT A30
COLUMN category_code FORMAT A15
COLUMN city_name     FORMAT A20
COLUMN card          FORMAT A9

-- ---------------------------------------------------------------------------
-- JOINS
-- ---------------------------------------------------------------------------
PROMPT === Q1 (join, 5 tables): the 10 largest fraudulent payments with card, home city and merchant
SELECT * FROM (
  SELECT t.transaction_id, t.trans_datetime, t.amount, '**** ' || a.card_last4 AS card,
         c.city_name, c.state_code, m.merchant_name, mc.category_code
  FROM   transactions t
  JOIN   accounts a             ON a.account_id   = t.account_id
  JOIN   zip_codes z            ON z.zip_code     = a.zip_code
  JOIN   cities c               ON c.city_id      = z.city_id
  JOIN   merchants m            ON m.merchant_id  = t.merchant_id
  JOIN   merchant_categories mc ON mc.category_id = m.category_id
  WHERE  t.is_fraud = 1
  ORDER  BY t.amount DESC)
WHERE ROWNUM <= 10;

PROMPT === Q2 (outer join): rules and how many flags each has raised (inactive rules show 0)
COLUMN rule_code FORMAT A14
SELECT r.rule_code, r.is_active, r.risk_weight, COUNT(f.flag_id) AS flags
FROM   fraud_rules r
LEFT JOIN fraud_flags f ON f.rule_id = r.rule_id
GROUP  BY r.rule_code, r.is_active, r.risk_weight
ORDER  BY flags DESC;

-- ---------------------------------------------------------------------------
-- GROUP BY
-- ---------------------------------------------------------------------------
PROMPT === Q3 (GROUP BY): fraud rate per hour of the day
SELECT TO_CHAR(trans_datetime, 'HH24') AS hour_of_day,
       COUNT(*)                         AS payments,
       SUM(is_fraud)                    AS fraud,
       ROUND(100 * SUM(is_fraud) / COUNT(*), 2) AS fraud_pct
FROM   transactions
GROUP  BY TO_CHAR(trans_datetime, 'HH24')
ORDER  BY hour_of_day;

PROMPT === Q4 (GROUP BY + HAVING): states with more than 50 fraud payments
SELECT c.state_code, COUNT(*) AS fraud_payments, ROUND(SUM(t.amount), 2) AS fraud_amount
FROM   transactions t
JOIN   accounts a  ON a.account_id = t.account_id
JOIN   zip_codes z ON z.zip_code   = a.zip_code
JOIN   cities c    ON c.city_id    = z.city_id
WHERE  t.is_fraud = 1
GROUP  BY c.state_code
HAVING COUNT(*) > 50
ORDER  BY fraud_payments DESC;

-- ---------------------------------------------------------------------------
-- SUBQUERIES
-- ---------------------------------------------------------------------------
PROMPT === Q5 (correlated subquery): payments more than 5x their own account's average
SELECT COUNT(*) AS payments_over_5x_average
FROM   transactions t
WHERE  t.amount > 5 * (SELECT AVG(t2.amount) FROM transactions t2 WHERE t2.account_id = t.account_id);

PROMPT === Q6 (IN subquery): accounts that had at least one fraud payment, by gender
SELECT gender, COUNT(*) AS accounts_hit_by_fraud
FROM   accounts
WHERE  account_id IN (SELECT account_id FROM transactions WHERE is_fraud = 1)
GROUP  BY gender;

PROMPT === Q7 (subquery in FROM): top 5 accounts by number of open flags
SELECT * FROM (
  SELECT a.account_id, '**** ' || a.card_last4 AS card, x.open_flags
  FROM  (SELECT t.account_id, COUNT(*) AS open_flags
         FROM   fraud_flags f JOIN transactions t ON t.transaction_id = f.transaction_id
         WHERE  f.flag_status = 'OPEN'
         GROUP  BY t.account_id) x
  JOIN   accounts a ON a.account_id = x.account_id
  ORDER  BY x.open_flags DESC)
WHERE ROWNUM <= 5;

-- ---------------------------------------------------------------------------
-- VIEWS
-- ---------------------------------------------------------------------------
PROMPT === Q8 (view): the 5 days with the most fraud
SELECT * FROM (SELECT * FROM vw_daily_fraud_summary ORDER BY fraud_transactions DESC) WHERE ROWNUM <= 5;

PROMPT === Q9 (view): categories where more than 1% of payments are fraud
SELECT * FROM vw_category_fraud_rates WHERE fraud_pct > 1 ORDER BY fraud_pct DESC;

PROMPT === Q10 (view): open flags in the analysts' queue
SELECT COUNT(*) AS open_flags FROM vw_open_flags;

SET ECHO OFF
