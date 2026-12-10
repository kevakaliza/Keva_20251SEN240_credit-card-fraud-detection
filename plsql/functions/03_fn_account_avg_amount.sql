-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/functions/03_fn_account_avg_amount.sql   (run order 03)
-- Object     : FUNCTION fn_account_avg_amount     (type: CALCULATION)
-- Purpose    : Average payment amount of one card account, rounded to cents.
--              This is the "normal spending" the HIGH_AMOUNT rule compares
--              a payment with. An account with no payments yet returns 0.
-- Called from: fn_is_amount_unusual, pr_apply_rules, SQL queries.
-- Errors     : -20012 account id missing | -20008 account does not exist
--              -20099 unexpected
-- ============================================================================

PROMPT === 03 fn_account_avg_amount

CREATE OR REPLACE FUNCTION fn_account_avg_amount (
  p_account_id IN accounts.account_id%TYPE
) RETURN transactions.amount%TYPE
IS
  v_account_id  accounts.account_id%TYPE;
  v_avg_amount  transactions.amount%TYPE;
  e_missing_id  EXCEPTION;
BEGIN
  IF p_account_id IS NULL THEN
    RAISE e_missing_id;
  END IF;

  -- The account must exist (NO_DATA_FOUND otherwise)
  SELECT account_id
  INTO   v_account_id
  FROM   accounts
  WHERE  account_id = p_account_id;

  -- AVG of no rows is NULL -> 0 for a new account
  SELECT NVL(ROUND(AVG(amount), 2), 0)
  INTO   v_avg_amount
  FROM   transactions
  WHERE  account_id = p_account_id;

  RETURN v_avg_amount;

EXCEPTION
  WHEN e_missing_id THEN
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_missing_input,
      'An account id is required.');
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_account_not_found,
      'Account ' || p_account_id || ' does not exist.');
  WHEN OTHERS THEN
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_unexpected,
      'fn_account_avg_amount failed: ' || SQLERRM);
END fn_account_avg_amount;
/
SHOW ERRORS FUNCTION fn_account_avg_amount
