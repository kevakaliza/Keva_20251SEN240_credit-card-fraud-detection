-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/functions/04_fn_rule_matches.sql   (run order 04)
-- Object     : FUNCTION fn_rule_matches            (type: VALIDATION)
-- Purpose    : Decide whether one payment breaks one fraud rule.
--              Returns 'Y' (rule broken -> raise a flag) or 'N'.
--              This is the ONLY place where the rule logic is written, so
--              the single-payment check (pr_apply_rules) and the daily bulk
--              scan (fraud_pkg.run_daily_scan) always agree.
--              The threshold is passed in from FRAUD_RULES.threshold_value;
--              nothing in here is a fixed amount.
--                HIGH_AMOUNT   amount > threshold x account average
--                LARGE_AMOUNT  amount > threshold (USD)
--                NIGHT_ONLINE  online category (_net) between 00:00 and 04:59
--                FAR_FROM_HOME distance (degrees) from home ZIP > threshold
--              Missing data (no average, no location) never raises a flag.
-- Called from: pr_apply_rules, fn_is_amount_unusual, fraud_pkg.run_daily_scan
-- Errors     : -20012 rule code missing | -20007 amount missing or <= 0
--              -20002 no check is programmed for this rule code
--              -20099 unexpected
-- ============================================================================

PROMPT === 04 fn_rule_matches

CREATE OR REPLACE FUNCTION fn_rule_matches (
  p_rule_code      IN fraud_rules.rule_code%TYPE,
  p_threshold      IN fraud_rules.threshold_value%TYPE,
  p_amount         IN transactions.amount%TYPE,
  p_avg_amount     IN transactions.amount%TYPE,
  p_category_code  IN merchant_categories.category_code%TYPE,
  p_trans_datetime IN transactions.trans_datetime%TYPE,
  p_distance_deg   IN NUMBER DEFAULT NULL
) RETURN VARCHAR2
IS
  v_rule_code  fraud_rules.rule_code%TYPE;
  v_hit        BOOLEAN := FALSE;
  e_missing_code  EXCEPTION;
  e_bad_amount    EXCEPTION;
  e_unknown_rule  EXCEPTION;
BEGIN
  IF TRIM(p_rule_code) IS NULL THEN
    RAISE e_missing_code;
  END IF;
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE e_bad_amount;
  END IF;

  v_rule_code := UPPER(TRIM(p_rule_code));

  IF v_rule_code = fraud_const_pkg.c_rule_high_amount THEN
    v_hit := p_avg_amount > 0
         AND p_threshold IS NOT NULL
         AND p_amount > p_threshold * p_avg_amount;

  ELSIF v_rule_code = fraud_const_pkg.c_rule_large_amount THEN
    v_hit := p_threshold IS NOT NULL
         AND p_amount > p_threshold;

  ELSIF v_rule_code = fraud_const_pkg.c_rule_night_online THEN
    v_hit := p_category_code IS NOT NULL
         AND p_trans_datetime IS NOT NULL
         AND SUBSTR(p_category_code, -LENGTH(fraud_const_pkg.c_online_suffix))
               = fraud_const_pkg.c_online_suffix
         AND TO_NUMBER(TO_CHAR(p_trans_datetime, 'HH24'))
               BETWEEN fraud_const_pkg.c_night_start_hour
                   AND fraud_const_pkg.c_night_end_hour;

  ELSIF v_rule_code = fraud_const_pkg.c_rule_far_from_home THEN
    v_hit := p_distance_deg IS NOT NULL
         AND p_threshold IS NOT NULL
         AND p_distance_deg > p_threshold;

  ELSE
    RAISE e_unknown_rule;
  END IF;

  -- A NULL result (unknown) counts as "not broken"
  IF v_hit THEN
    RETURN fraud_const_pkg.c_yes;
  END IF;
  RETURN fraud_const_pkg.c_no;

EXCEPTION
  WHEN e_missing_code THEN
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_missing_input,
      'A rule code is required to check a payment.');
  WHEN e_bad_amount THEN
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_invalid_amount,
      'The payment amount must be greater than 0 (got ' || NVL(TO_CHAR(p_amount), 'nothing') || ').');
  WHEN e_unknown_rule THEN
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_rule_not_found,
      'No check is programmed for rule ' || v_rule_code || '.');
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_unexpected,
      'fn_rule_matches failed: ' || SQLERRM);
END fn_rule_matches;
/
SHOW ERRORS FUNCTION fn_rule_matches
