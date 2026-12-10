-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/analytics/02_lag_payment_gaps.sql
-- Window fn  : LAG(trans_datetime) OVER (PARTITION BY account_id ORDER BY ...)
-- QUESTION   : How long after its previous payment does a card pay again,
--              and are payments that follow very quickly more often fraud?
-- HOW TO READ: each payment is compared with the PREVIOUS payment of the
--              same card (LAG). Payments are grouped by the gap. If the
--              fraud % of the short-gap bands is much higher than the
--              overall rate, a new rule "rapid repeat payment" is worth
--              adding to FRAUD_RULES.
-- ============================================================================
COLUMN gap_band  FORMAT A18
COLUMN payments  FORMAT 999,990
COLUMN fraud     FORMAT 9,990
COLUMN fraud_pct FORMAT 990.00
COLUMN avg_amount FORMAT 9,990.00
WITH gaps AS (
  SELECT t.is_fraud,
         t.amount,
         (t.trans_datetime
          - LAG(t.trans_datetime) OVER (PARTITION BY t.account_id
                                        ORDER BY t.trans_datetime, t.transaction_id)) * 1440
           AS gap_minutes
  FROM   transactions t
)
SELECT CASE WHEN gap_minutes IS NULL THEN '0 first payment'
            WHEN gap_minutes <   10  THEN '1 under 10 min'
            WHEN gap_minutes <   60  THEN '2 10-59 min'
            WHEN gap_minutes < 1440  THEN '3 1-24 hours'
            ELSE                          '4 over 1 day' END   AS gap_band,
       COUNT(*)                                             AS payments,
       SUM(is_fraud)                                        AS fraud,
       ROUND(100 * SUM(is_fraud) / COUNT(*), 2)             AS fraud_pct,
       ROUND(AVG(amount), 2)                                AS avg_amount
FROM   gaps
GROUP  BY CASE WHEN gap_minutes IS NULL THEN '0 first payment'
               WHEN gap_minutes <   10  THEN '1 under 10 min'
               WHEN gap_minutes <   60  THEN '2 10-59 min'
               WHEN gap_minutes < 1440  THEN '3 1-24 hours'
               ELSE                          '4 over 1 day' END
ORDER  BY gap_band;
