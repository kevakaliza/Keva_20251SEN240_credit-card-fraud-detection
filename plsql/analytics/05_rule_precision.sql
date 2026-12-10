-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/analytics/05_rule_precision.sql
-- Window fn  : RATIO_TO_REPORT(COUNT(*)) OVER (), RANK() OVER (ORDER BY ...)
-- QUESTION   : Which fraud rule raises the most false alarms? For each rule:
--              its share of all flags (RATIO_TO_REPORT) and how many of its
--              flags were on payments that really were fraud (precision).
-- HOW TO READ: a rule with a big SHARE_PCT but a low PRECISION_PCT keeps
--              analysts busy with false alarms: raise its threshold or lower
--              its risk_weight in FRAUD_RULES. PRECISION_RANK 1 = the most
--              trustworthy rule.
-- ============================================================================
COLUMN rule_code      FORMAT A15
COLUMN flags          FORMAT 99,990
COLUMN share_pct      FORMAT 990.00
COLUMN true_fraud     FORMAT 99,990
COLUMN false_alarms   FORMAT 99,990
COLUMN precision_pct  FORMAT 990.00
SELECT NVL(r.rule_code, '(rule deleted)')                       AS rule_code,
       COUNT(*)                                                AS flags,
       ROUND(100 * RATIO_TO_REPORT(COUNT(*)) OVER (), 2)       AS share_pct,
       SUM(t.is_fraud)                                         AS true_fraud,
       COUNT(*) - SUM(t.is_fraud)                              AS false_alarms,
       ROUND(100 * SUM(t.is_fraud) / COUNT(*), 2)              AS precision_pct,
       RANK() OVER (ORDER BY SUM(t.is_fraud) / COUNT(*) DESC)  AS precision_rank
FROM   fraud_flags f
JOIN   transactions t     ON t.transaction_id = f.transaction_id
LEFT JOIN fraud_rules r   ON r.rule_id        = f.rule_id
GROUP  BY r.rule_code
ORDER  BY flags DESC;
