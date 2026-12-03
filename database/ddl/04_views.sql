-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase IV
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : database/ddl/04_views.sql
-- Purpose    : Task 6 - four views (vw_<purpose>) and their results:
--                vw_transaction_details   reporting view (joins 6 tables),
--                                         protected WITH READ ONLY
--                vw_daily_fraud_summary   summary view (GROUP BY day)
--                vw_category_fraud_rates  summary view (GROUP BY category)
--                vw_open_flags            protected view WITH CHECK OPTION
-- ============================================================================

SET ECHO ON
SET LINESIZE 220
SET PAGESIZE 100
SHOW CON_NAME

-- ---------------------------------------------------------------------------
-- 1. REPORTING VIEW, WITH READ ONLY: one readable row per payment, with the
--    card, where the cardholder lives, the merchant and its category, and how
--    many flags the payment has. It feeds the analysts and the Phase VII
--    dashboard, which must only read. Without the clause, Oracle would let
--    an UPDATE through this join view change TRANSACTIONS (it is the
--    key-preserved table). WITH READ ONLY makes every INSERT, UPDATE or
--    DELETE through the view fail with ORA-42399.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_transaction_details AS
SELECT t.transaction_id,
       t.trans_num,
       t.trans_datetime,
       t.amount,
       t.is_fraud,
       a.account_id,
       '**** ' || a.card_last4          AS card,
       a.gender,
       a.birth_year,
       c.city_name                      AS home_city,
       c.state_code                     AS home_state,
       m.merchant_name,
       mc.category_code,
       (SELECT COUNT(*) FROM fraud_flags f
        WHERE  f.transaction_id = t.transaction_id) AS flag_count
FROM   transactions t
JOIN   accounts a             ON a.account_id   = t.account_id
JOIN   zip_codes z            ON z.zip_code     = a.zip_code
JOIN   cities c               ON c.city_id      = z.city_id
JOIN   merchants m            ON m.merchant_id  = t.merchant_id
JOIN   merchant_categories mc ON mc.category_id = m.category_id
WITH READ ONLY;

-- ---------------------------------------------------------------------------
-- 2. SUMMARY VIEW: totals per day. Shows how many payments, how much money,
--    how many were really fraud (dataset label) and how many our rules
--    flagged. The Phase V daily-summary cursor reads the same figures.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_daily_fraud_summary AS
SELECT TRUNC(t.trans_datetime)                   AS trans_day,
       COUNT(*)                                  AS transactions,
       SUM(t.amount)                             AS total_amount,
       SUM(t.is_fraud)                           AS fraud_transactions,
       ROUND(100 * SUM(t.is_fraud) / COUNT(*), 2) AS fraud_pct,
       SUM(NVL(f.flagged, 0))                    AS flagged_transactions
FROM   transactions t
-- one row per flagged transaction, so a payment with two flags is not
-- counted twice in the totals
LEFT JOIN (SELECT transaction_id, 1 AS flagged
           FROM   fraud_flags GROUP BY transaction_id) f
       ON f.transaction_id = t.transaction_id
GROUP  BY TRUNC(t.trans_datetime);

-- ---------------------------------------------------------------------------
-- 3. SUMMARY VIEW: fraud rate and average amount per merchant category,
--    to see which kinds of shops attract fraud.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_category_fraud_rates AS
SELECT mc.category_code,
       COUNT(*)                                   AS transactions,
       SUM(t.is_fraud)                            AS fraud_transactions,
       ROUND(100 * SUM(t.is_fraud) / COUNT(*), 2) AS fraud_pct,
       ROUND(AVG(t.amount), 2)                    AS avg_amount
FROM   transactions t
JOIN   merchants m            ON m.merchant_id  = t.merchant_id
JOIN   merchant_categories mc ON mc.category_id = m.category_id
GROUP  BY mc.category_code;

-- ---------------------------------------------------------------------------
-- 4. PROTECTED VIEW - WITH CHECK OPTION: the analysts' work queue of open
--    flags. Rows inserted or updated through this view must stay OPEN, so
--    the queue cannot be used to close or confirm a flag (ORA-01402).
--    Reviewing a flag is done by the Phase V procedure, which writes the
--    audit log.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE VIEW vw_open_flags AS
SELECT flag_id, transaction_id, rule_id, flag_reason, flag_status, flagged_at
FROM   fraud_flags
WHERE  flag_status = 'OPEN'
WITH CHECK OPTION;

-- ---------------------------------------------------------------------------
-- Query each view
-- ---------------------------------------------------------------------------
COLUMN card          FORMAT A9
COLUMN home_city     FORMAT A16
COLUMN merchant_name FORMAT A28
COLUMN category_code FORMAT A15
COLUMN trans_num     FORMAT A33
COLUMN flag_reason   FORMAT A40

PROMPT === vw_transaction_details: 10 flagged payments, largest first ===
SELECT * FROM (
  SELECT transaction_id, trans_datetime, amount, is_fraud, card, home_city, home_state,
         merchant_name, category_code, flag_count
  FROM   vw_transaction_details
  WHERE  flag_count > 0
  ORDER  BY amount DESC)
WHERE ROWNUM <= 10;

PROMPT === vw_daily_fraud_summary: first 10 days ===
SELECT * FROM (SELECT * FROM vw_daily_fraud_summary ORDER BY trans_day) WHERE ROWNUM <= 10;

PROMPT === vw_category_fraud_rates: all categories, highest fraud rate first ===
SELECT * FROM vw_category_fraud_rates ORDER BY fraud_pct DESC;

PROMPT === vw_open_flags: 10 open flags ===
SELECT * FROM (SELECT * FROM vw_open_flags ORDER BY flag_id) WHERE ROWNUM <= 10;

COLUMN view_name FORMAT A26
SELECT view_name, read_only FROM user_views ORDER BY view_name;

SET ECHO OFF
