-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/functions/05_fn_is_amount_unusual.sql   (run order 05)
-- Object     : FUNCTION fn_is_amount_unusual       (type: VALIDATION)
-- Purpose    : Answer "would this amount be unusual for this card?" BEFORE
--              the payment is saved, e.g. so a payment screen can ask for
--              extra confirmation. Returns 'Y' or 'N'.
--              Unusual = more than HIGH_AMOUNT.threshold_value times the
--              account's average (threshold read from FRAUD_RULES).
--              An account with no history returns 'N' (nothing to compare).
-- Called from: payment screens / SQL, tests.
-- Errors     : -20007 amount missing or <= 0 | -20008 account not found
--              -20012 account id missing | -20002 HIGH_AMOUNT rule missing
--              -20099 unexpected
-- ============================================================================

PROMPT === 05 fn_is_amount_unusual

CREATE OR REPLACE FUNCTION fn_is_amount_unusual (
  p_account_id IN accounts.account_id%TYPE,
  p_amount     IN transactions.amount%TYPE
) RETURN VARCHAR2
IS
  v_avg_amount  transactions.amount%TYPE;
  v_threshold   fraud_rules.threshold_value%TYPE;
  e_bad_amount  EXCEPTION;
BEGIN
  IF p_amount IS NULL OR p_amount <= 0 THEN
    RAISE e_bad_amount;
  END IF;

  -- Raises -20012 / -20008 itself if the account id is wrong
  v_avg_amount := fn_account_avg_amount(p_account_id);

  SELECT threshold_value
  INTO   v_threshold
  FROM   fraud_rules
  WHERE  rule_code = fraud_const_pkg.c_rule_high_amount;

  RETURN fn_rule_matches(
           p_rule_code      => fraud_const_pkg.c_rule_high_amount,
           p_threshold      => v_threshold,
           p_amount         => p_amount,
           p_avg_amount     => v_avg_amount,
           p_category_code  => NULL,
           p_trans_datetime => NULL);

EXCEPTION
  WHEN e_bad_amount THEN
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_invalid_amount,
      'The amount to check must be greater than 0 (got ' || NVL(TO_CHAR(p_amount), 'nothing') || ').');
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_rule_not_found,
      'Fraud rule ' || fraud_const_pkg.c_rule_high_amount || ' does not exist.');
  WHEN OTHERS THEN
    -- errors already explained by a called function (-20000..-20999) pass on unchanged
    IF SQLCODE BETWEEN -20999 AND -20000 THEN
      RAISE;
    END IF;
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_unexpected,
      'fn_is_amount_unusual failed: ' || SQLERRM);
END fn_is_amount_unusual;
/
SHOW ERRORS FUNCTION fn_is_amount_unusual
