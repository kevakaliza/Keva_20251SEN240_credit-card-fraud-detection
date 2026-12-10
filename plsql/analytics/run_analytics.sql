-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/analytics/run_analytics.sql
-- Purpose    : Run the 5 window-function analyses, one screen each, and
--              write the output to tests/results/analytics.log.
--              Start SQL*Plus from the repository root, then:
--                  @plsql/analytics/run_analytics.sql
-- ============================================================================
SET ECHO OFF
SET FEEDBACK OFF
SET VERIFY OFF
SET LINESIZE 200
SET PAGESIZE 100
SPOOL tests/results/analytics.log

CLEAR SCREEN
@tests/header.sql
PROMPT === Analysis 1 (RANK): the merchant with the most fraud in each category
@plsql/analytics/01_rank_merchants.sql
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

CLEAR SCREEN
@tests/header.sql
PROMPT === Analysis 2 (LAG): time since the card's previous payment vs fraud
@plsql/analytics/02_lag_payment_gaps.sql
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

CLEAR SCREEN
@tests/header.sql
PROMPT === Analysis 3 (running SUM + LAG): fraud loss month by month
@plsql/analytics/03_running_fraud_loss.sql
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

CLEAR SCREEN
@tests/header.sql
PROMPT === Analysis 4 (NTILE): risk-score quartiles vs real fraud
@plsql/analytics/04_ntile_risk_score.sql
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

CLEAR SCREEN
@tests/header.sql
PROMPT === Analysis 5 (RATIO_TO_REPORT + RANK): false alarms per rule
@plsql/analytics/05_rule_precision.sql
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

SPOOL OFF
