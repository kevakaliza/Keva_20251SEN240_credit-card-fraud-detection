-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/functions/06_fn_account_risk_score.sql   (run order 06)
-- Object     : FUNCTION fn_account_risk_score      (type: CALCULATION)
-- Purpose    : Risk score of one card account =
--                  SUM(risk_weight of its OPEN or CONFIRMED flags)
--                  / number of payments of the account
--              i.e. "risk points per payment", rounded to 2 decimals.
--              Dividing by the number of payments is fair to busy cards:
--              a card with 600 payments and 10 flags is less risky than a
--              card with 20 payments and 10 flags. DISMISSED flags (false
--              alarms) do not count. Weights come from FRAUD_RULES.
--              An account with no payments returns 0 (ZERO_DIVIDE handled).
-- Called from: fraud_pkg.account_risk_band, analytics/04, SQL queries.
-- Errors     : -20012 account id missing | -20008 account not found
--              -20099 unexpected
-- ============================================================================

PROMPT === 06 fn_account_risk_score

CREATE OR REPLACE FUNCTION fn_account_risk_score (
  p_account_id IN accounts.account_id%TYPE
) RETURN NUMBER
IS
  v_account_id  accounts.account_id%TYPE;
  v_payments    PLS_INTEGER;
  v_points      NUMBER;
  v_score       NUMBER;
  e_missing_id  EXCEPTION;
BEGIN
  IF p_account_id IS NULL THEN
    RAISE e_missing_id;
  END IF;

  SELECT account_id
  INTO   v_account_id
  FROM   accounts
  WHERE  account_id = p_account_id;

  SELECT COUNT(*)
  INTO   v_payments
  FROM   transactions
  WHERE  account_id = p_account_id;

  SELECT NVL(SUM(r.risk_weight), 0)
  INTO   v_points
  FROM   fraud_flags  f
  JOIN   transactions t ON t.transaction_id = f.transaction_id
  JOIN   fraud_rules  r ON r.rule_id        = f.rule_id
  WHERE  t.account_id  = p_account_id
  AND    f.flag_status IN (fraud_const_pkg.c_status_open,
                           fraud_const_pkg.c_status_confirmed);

  BEGIN
    v_score := ROUND(v_points / v_payments, 2);
  EXCEPTION
    WHEN ZERO_DIVIDE THEN        -- predefined: account has no payments yet
      v_score := 0;
  END;

  RETURN v_score;

EXCEPTION
  WHEN e_missing_id THEN
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_missing_input,
      'An account id is required.');
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_account_not_found,
      'Account ' || p_account_id || ' does not exist.');
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_unexpected,
      'fn_account_risk_score failed: ' || SQLERRM);
END fn_account_risk_score;
/
SHOW ERRORS FUNCTION fn_account_risk_score
