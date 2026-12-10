-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/run_all.sql
-- Purpose    : Create every Phase V object in the order it must be run
--              (01 -> 11). Each script ends with SHOW ERRORS.
--              Start SQL*Plus from the repository root, then:
--                  @plsql/run_all.sql
-- ============================================================================

SET ECHO OFF
SET FEEDBACK ON
SET LINESIZE 200
SET PAGESIZE 100
SHOW CON_NAME
SHOW USER

@plsql/packages/01_fraud_const_pkg.sql
@plsql/functions/02_fn_get_rule_id.sql
@plsql/functions/03_fn_account_avg_amount.sql
@plsql/functions/04_fn_rule_matches.sql
@plsql/functions/05_fn_is_amount_unusual.sql
@plsql/functions/06_fn_account_risk_score.sql
@plsql/procedures/07_pr_record_flag.sql
@plsql/procedures/08_pr_review_flag.sql
@plsql/procedures/09_pr_apply_rules.sql
@plsql/packages/10_fraud_pkg_spec.sql
@plsql/packages/11_fraud_pkg_body.sql

PROMPT
PROMPT === Phase V objects and their status (all must be VALID)
COLUMN object_name FORMAT A24
COLUMN object_type FORMAT A13
COLUMN status      FORMAT A8
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('FRAUD_CONST_PKG','FN_GET_RULE_ID','FN_ACCOUNT_AVG_AMOUNT','FN_RULE_MATCHES',
                       'FN_IS_AMOUNT_UNUSUAL','FN_ACCOUNT_RISK_SCORE','PR_RECORD_FLAG',
                       'PR_REVIEW_FLAG','PR_APPLY_RULES','FRAUD_PKG')
ORDER  BY object_type, object_name;
