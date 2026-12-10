-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/packages/01_fraud_const_pkg.sql   (run order 01)
-- Object     : PACKAGE fraud_const_pkg (specification only, no body)
-- Purpose    : One place for every value that may change later, so no
--              procedure or function writes them directly in its code:
--                * flag statuses, rule codes, audit actions
--                * the night window and the "online" category suffix
--                * the bulk size used by the daily scan
--                * the risk-band limits
--                * the error numbers (-20001 ... -20099) and named
--                  exceptions so callers can catch an error by name.
--              Thresholds and weights of the rules are NOT here: they live
--              in the FRAUD_RULES table and are read at run time.
-- ============================================================================

SET ECHO OFF
SET FEEDBACK ON
PROMPT === 01 fraud_const_pkg (spec)

CREATE OR REPLACE PACKAGE fraud_const_pkg AS

  -- --------------------------------------------------------------------------
  -- Values stored in the tables (types follow the columns: %TYPE)
  -- --------------------------------------------------------------------------
  c_status_open       CONSTANT fraud_flags.flag_status%TYPE := 'OPEN';
  c_status_confirmed  CONSTANT fraud_flags.flag_status%TYPE := 'CONFIRMED';
  c_status_dismissed  CONSTANT fraud_flags.flag_status%TYPE := 'DISMISSED';

  c_active_yes        CONSTANT fraud_rules.is_active%TYPE   := 'Y';

  c_rule_high_amount  CONSTANT fraud_rules.rule_code%TYPE   := 'HIGH_AMOUNT';
  c_rule_large_amount CONSTANT fraud_rules.rule_code%TYPE   := 'LARGE_AMOUNT';
  c_rule_night_online CONSTANT fraud_rules.rule_code%TYPE   := 'NIGHT_ONLINE';
  c_rule_far_from_home CONSTANT fraud_rules.rule_code%TYPE  := 'FAR_FROM_HOME';

  c_action_insert     CONSTANT audit_log.action%TYPE        := 'INSERT';
  c_action_update     CONSTANT audit_log.action%TYPE        := 'UPDATE';

  -- Answers returned by the validation functions
  c_yes               CONSTANT VARCHAR2(1) := 'Y';
  c_no                CONSTANT VARCHAR2(1) := 'N';

  -- --------------------------------------------------------------------------
  -- Business settings that may change
  -- --------------------------------------------------------------------------
  c_night_start_hour  CONSTANT PLS_INTEGER  := 0;      -- NIGHT_ONLINE: from 00:00
  c_night_end_hour    CONSTANT PLS_INTEGER  := 4;      -- ... up to 04:59
  c_online_suffix     CONSTANT VARCHAR2(10) := '_net'; -- grocery_net, misc_net, shopping_net
  c_bulk_limit        CONSTANT PLS_INTEGER  := 1000;   -- rows per BULK COLLECT fetch

  -- Risk score = risk points of open/confirmed flags per payment (see
  -- fn_account_risk_score). Bands used by fraud_pkg.account_risk_band.
  c_band_medium_from  CONSTANT NUMBER       := 1;
  c_band_high_from    CONSTANT NUMBER       := 3;
  c_band_low          CONSTANT VARCHAR2(6)  := 'LOW';
  c_band_medium       CONSTANT VARCHAR2(6)  := 'MEDIUM';
  c_band_high         CONSTANT VARCHAR2(6)  := 'HIGH';

  -- --------------------------------------------------------------------------
  -- Error numbers raised with RAISE_APPLICATION_ERROR
  -- --------------------------------------------------------------------------
  c_err_txn_not_found     CONSTANT PLS_INTEGER := -20001;
  c_err_rule_not_found    CONSTANT PLS_INTEGER := -20002;
  c_err_rule_inactive     CONSTANT PLS_INTEGER := -20003;
  c_err_invalid_status    CONSTANT PLS_INTEGER := -20004;
  c_err_already_reviewed  CONSTANT PLS_INTEGER := -20005;
  c_err_flag_not_found    CONSTANT PLS_INTEGER := -20006;
  c_err_invalid_amount    CONSTANT PLS_INTEGER := -20007;
  c_err_account_not_found CONSTANT PLS_INTEGER := -20008;
  c_err_merchant_not_found CONSTANT PLS_INTEGER := -20009;
  c_err_duplicate_payment CONSTANT PLS_INTEGER := -20010;
  c_err_already_flagged   CONSTANT PLS_INTEGER := -20011;
  c_err_missing_input     CONSTANT PLS_INTEGER := -20012;
  c_err_value_too_long    CONSTANT PLS_INTEGER := -20013;
  c_err_invalid_date      CONSTANT PLS_INTEGER := -20014;
  c_err_breaks_rule       CONSTANT PLS_INTEGER := -20015;
  c_err_unexpected        CONSTANT PLS_INTEGER := -20099;

  -- --------------------------------------------------------------------------
  -- Named exceptions, so a caller can write WHEN fraud_const_pkg.e_... THEN
  -- (PRAGMA EXCEPTION_INIT needs a literal number, not the constant)
  -- --------------------------------------------------------------------------
  e_already_flagged  EXCEPTION;  PRAGMA EXCEPTION_INIT(e_already_flagged, -20011);
  -- Oracle errors that have no predefined name
  e_check_violated   EXCEPTION;  PRAGMA EXCEPTION_INIT(e_check_violated,  -2290);  -- CHECK constraint
  e_parent_missing   EXCEPTION;  PRAGMA EXCEPTION_INIT(e_parent_missing,  -2291);  -- foreign key parent
  e_value_too_large  EXCEPTION;  PRAGMA EXCEPTION_INIT(e_value_too_large, -12899); -- value too large for column

END fraud_const_pkg;
/
SHOW ERRORS PACKAGE fraud_const_pkg
