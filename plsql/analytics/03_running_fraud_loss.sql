-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/analytics/03_running_fraud_loss.sql
-- Window fn  : SUM(...) OVER (ORDER BY month ROWS UNBOUNDED PRECEDING)
--              LAG(...)  OVER (ORDER BY month)
-- QUESTION   : How does the money lost to fraud build up month by month,
--              and in which month did the loss jump compared with the month
--              before?
-- HOW TO READ: FRAUD_LOSS = amount of the payments labelled fraud that
--              month; RUNNING_LOSS = total lost so far (running total);
--              CHANGE_VS_PREV = this month minus last month (LAG). A large
--              positive change tells the team when to add analysts or lower
--              thresholds. (The data starts on 2020-06-21, so June is only
--              10 days.)
-- ============================================================================
COLUMN month          FORMAT A7
COLUMN payments       FORMAT 999,990
COLUMN fraud_cases    FORMAT 9,990
COLUMN fraud_loss     FORMAT 9,999,990.00
COLUMN running_loss   FORMAT 9,999,990.00
COLUMN change_vs_prev FORMAT S9,999,990.00
SELECT TO_CHAR(month_start, 'YYYY-MM')                          AS month,
       payments,
       fraud_cases,
       fraud_loss,
       SUM(fraud_loss) OVER (ORDER BY month_start
                             ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS running_loss,
       fraud_loss - LAG(fraud_loss) OVER (ORDER BY month_start)                AS change_vs_prev
FROM  (SELECT TRUNC(trans_datetime, 'MM')                         AS month_start,
              COUNT(*)                                            AS payments,
              SUM(is_fraud)                                       AS fraud_cases,
              SUM(CASE WHEN is_fraud = 1 THEN amount ELSE 0 END)  AS fraud_loss
       FROM   transactions
       GROUP  BY TRUNC(trans_datetime, 'MM'))
ORDER  BY month_start;
