-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase VII
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : innovation/sql/01_app_views.sql   (innovation run order 1)
-- Purpose    : Read-only views for the Streamlit dashboard. The dashboard
--              user gets SELECT on these views only, never on the tables,
--              so it sees masked cards and cannot change a row directly.
--              Every change goes through fraud_pkg, and the Phase VI
--              triggers still judge it.
-- ============================================================================
SET ECHO OFF
SET FEEDBACK ON
SHOW CON_NAME
SHOW USER
PROMPT === innovation 01: dashboard views

-- headline numbers, one row
CREATE OR REPLACE VIEW vw_app_kpis AS
SELECT (SELECT COUNT(*)                         FROM transactions)               AS payments,
       (SELECT SUM(is_fraud)                    FROM transactions)               AS fraud_payments,
       (SELECT ROUND(100 * AVG(is_fraud), 2)    FROM transactions)               AS fraud_pct,
       (SELECT SUM(amount) FROM transactions WHERE is_fraud = 1)                 AS fraud_loss,
       (SELECT COUNT(*) FROM fraud_flags WHERE flag_status = 'OPEN')             AS open_flags,
       (SELECT COUNT(*) FROM fraud_flags WHERE flag_status = 'CONFIRMED')        AS confirmed_flags,
       (SELECT COUNT(*) FROM fraud_flags WHERE flag_status = 'DISMISSED')        AS dismissed_flags,
       (SELECT COUNT(*) FROM dml_audit_log WHERE result = 'DENIED')              AS denied_attempts
FROM   dual;

-- one row per flag, with the payment and rule it belongs to
CREATE OR REPLACE VIEW vw_app_flags AS
SELECT f.flag_id,
       f.flag_status,
       f.flagged_at,
       r.rule_code,
       f.flag_reason,
       t.transaction_id,
       t.trans_datetime,
       t.amount,
       t.is_fraud,
       t.account_id,
       '**** ' || a.card_last4 AS card,
       mc.category_code,
       f.reviewed_by,
       f.reviewed_at
FROM   fraud_flags f
LEFT JOIN fraud_rules r        ON r.rule_id       = f.rule_id
JOIN   transactions t          ON t.transaction_id = f.transaction_id
JOIN   accounts a              ON a.account_id     = t.account_id
JOIN   merchants m             ON m.merchant_id    = t.merchant_id
JOIN   merchant_categories mc  ON mc.category_id   = m.category_id;

-- risk score and band of every card account (Phase V function + package)
CREATE OR REPLACE VIEW vw_app_account_risk AS
SELECT a.account_id,
       '**** ' || a.card_last4                    AS card,
       c.city_name || ', ' || c.state_code        AS home_city,
       ROUND(fn_account_risk_score(a.account_id), 3) AS risk_score,
       fraud_pkg.account_risk_band(a.account_id)  AS risk_band
FROM   accounts a
JOIN   zip_codes z ON z.zip_code = a.zip_code
JOIN   cities c    ON c.city_id  = z.city_id;

-- the merchants and accounts the payment form can choose from
CREATE OR REPLACE VIEW vw_app_merchants AS
SELECT m.merchant_id, m.merchant_name, mc.category_code
FROM   merchants m
JOIN   merchant_categories mc ON mc.category_id = m.category_id;

-- the Phase VI audit log of every INSERT / UPDATE / DELETE attempt
CREATE OR REPLACE VIEW vw_app_dml_audit AS
SELECT audit_id, db_user, attempted_at, effective_date, is_simulated,
       table_name, operation, result, reason, rows_affected
FROM   dml_audit_log;

-- is a change allowed today? (Phase VI day rule)
CREATE OR REPLACE VIEW vw_app_today AS
SELECT TRUNC(SYSDATE)                AS today,
       fn_day_status(TRUNC(SYSDATE)) AS day_status,
       fn_holiday_name(TRUNC(SYSDATE)) AS holiday_name
FROM   dual;

CREATE OR REPLACE VIEW vw_app_holidays AS
SELECT holiday_date, holiday_name FROM holidays;

COLUMN view_name FORMAT A24
COLUMN status    FORMAT A8
SELECT object_name AS view_name, status
FROM   user_objects
WHERE  object_type = 'VIEW' AND object_name LIKE 'VW\_APP\_%' ESCAPE '\'
ORDER  BY object_name;
