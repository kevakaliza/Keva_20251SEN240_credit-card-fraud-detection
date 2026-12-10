-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/functions/02_fn_get_rule_id.sql   (run order 02)
-- Object     : FUNCTION fn_get_rule_id            (type: LOOKUP)
-- Purpose    : Turn a rule code such as 'HIGH_AMOUNT' into its rule_id.
--              Code never writes rule ids (1, 2, 3 ...) directly, because
--              they come from a sequence and can differ between databases.
--              Accepts lower case and spaces (' high_amount ').
-- Called from: pr_record_flag, tests, and any SQL query.
-- Errors     : -20012 code missing | -20002 rule does not exist
--              -20013 code longer than the column | -20099 unexpected
-- ============================================================================

PROMPT === 02 fn_get_rule_id

CREATE OR REPLACE FUNCTION fn_get_rule_id (
  p_rule_code IN fraud_rules.rule_code%TYPE
) RETURN fraud_rules.rule_id%TYPE
IS
  v_rule_code  fraud_rules.rule_code%TYPE;
  v_rule_id    fraud_rules.rule_id%TYPE;
  e_missing_code EXCEPTION;                  -- user-defined
BEGIN
  IF TRIM(p_rule_code) IS NULL THEN
    RAISE e_missing_code;
  END IF;

  v_rule_code := UPPER(TRIM(p_rule_code));   -- VALUE_ERROR if too long

  SELECT rule_id
  INTO   v_rule_id
  FROM   fraud_rules
  WHERE  rule_code = v_rule_code;

  RETURN v_rule_id;

EXCEPTION
  WHEN e_missing_code THEN
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_missing_input,
      'A rule code is required (for example ' || fraud_const_pkg.c_rule_high_amount || ').');
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_rule_not_found,
      'Fraud rule ' || UPPER(TRIM(p_rule_code)) || ' does not exist.');
  WHEN VALUE_ERROR THEN
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_value_too_long,
      'The rule code is longer than the RULE_CODE column allows.');
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_unexpected,
      'fn_get_rule_id failed: ' || SQLERRM);
END fn_get_rule_id;
/
SHOW ERRORS FUNCTION fn_get_rule_id
