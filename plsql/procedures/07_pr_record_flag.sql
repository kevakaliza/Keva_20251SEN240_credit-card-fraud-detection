-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/procedures/07_pr_record_flag.sql   (run order 07)
-- Object     : PROCEDURE pr_record_flag
-- Task       : Raise one fraud flag on one payment (automatic check or an
--              analyst flagging by hand) and write its AUDIT_LOG row.
-- Parameters : p_transaction_id IN   payment to flag
--              p_rule_code      IN   rule that was broken ('HIGH_AMOUNT' ...)
--              p_flag_reason    IN   text shown to the analyst
--              p_flag_id        OUT  id of the new flag (from seq_fraud_flags)
-- Transaction: The flag and its audit row are one unit. SAVEPOINT at the
--              start; on any error ROLLBACK TO that savepoint, so a flag is
--              never left without its audit row. NO COMMIT here: the caller
--              decides when the whole business task is finished.
-- Errors     : -20012 input missing | -20013 reason too long
--              -20001 payment not found | -20002 rule not found
--              -20003 rule switched off | -20011 already flagged by this rule
--              -20099 unexpected
-- ============================================================================

PROMPT === 07 pr_record_flag

CREATE OR REPLACE PROCEDURE pr_record_flag (
  p_transaction_id IN  fraud_flags.transaction_id%TYPE,
  p_rule_code      IN  fraud_rules.rule_code%TYPE,
  p_flag_reason    IN  fraud_flags.flag_reason%TYPE,
  p_flag_id        OUT fraud_flags.flag_id%TYPE
)
IS
  v_transaction_id  transactions.transaction_id%TYPE;
  v_rule            fraud_rules%ROWTYPE;
  v_flag_reason     fraud_flags.flag_reason%TYPE;
  e_missing_input   EXCEPTION;
  e_txn_not_found   EXCEPTION;
  e_rule_inactive   EXCEPTION;
BEGIN
  SAVEPOINT sp_record_flag;

  IF p_transaction_id IS NULL OR TRIM(p_rule_code) IS NULL OR TRIM(p_flag_reason) IS NULL THEN
    RAISE e_missing_input;
  END IF;

  -- Assigned in the body (not the DECLARE part) so a too-long reason raises
  -- VALUE_ERROR here, where this block's handler can catch it.
  v_flag_reason := TRIM(p_flag_reason);

  BEGIN
    SELECT transaction_id
    INTO   v_transaction_id
    FROM   transactions
    WHERE  transaction_id = p_transaction_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE e_txn_not_found;
  END;

  -- fn_get_rule_id raises -20002 if the rule does not exist
  v_rule.rule_id := fn_get_rule_id(p_rule_code);

  SELECT *
  INTO   v_rule
  FROM   fraud_rules
  WHERE  rule_id = v_rule.rule_id;

  IF v_rule.is_active <> fraud_const_pkg.c_active_yes THEN
    RAISE e_rule_inactive;
  END IF;

  -- flag_id, flag_status ('OPEN') and flagged_at come from the DEFAULTs
  INSERT INTO fraud_flags (transaction_id, rule_id, flag_reason)
  VALUES (p_transaction_id, v_rule.rule_id, v_flag_reason)
  RETURNING flag_id INTO p_flag_id;

  INSERT INTO audit_log (flag_id, action, old_status, new_status)
  VALUES (p_flag_id, fraud_const_pkg.c_action_insert, NULL, fraud_const_pkg.c_status_open);

EXCEPTION
  WHEN e_missing_input THEN
    ROLLBACK TO sp_record_flag;
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_missing_input,
      'Transaction id, rule code and reason are all required to record a flag.');
  WHEN VALUE_ERROR THEN
    ROLLBACK TO sp_record_flag;
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_value_too_long,
      'The flag reason is longer than the FLAG_REASON column allows.');
  WHEN e_txn_not_found THEN
    ROLLBACK TO sp_record_flag;
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_txn_not_found,
      'Payment (transaction) ' || p_transaction_id || ' does not exist.');
  WHEN e_rule_inactive THEN
    ROLLBACK TO sp_record_flag;
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_rule_inactive,
      'Rule ' || v_rule.rule_code || ' is switched off (is_active = N), so it cannot raise flags.');
  WHEN DUP_VAL_ON_INDEX THEN      -- uq_fraud_flags_txn_rule
    ROLLBACK TO sp_record_flag;
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_already_flagged,
      'Payment ' || p_transaction_id || ' is already flagged by rule ' || v_rule.rule_code || '.');
  WHEN OTHERS THEN
    ROLLBACK TO sp_record_flag;
    IF SQLCODE BETWEEN -20999 AND -20000 THEN
      RAISE;                      -- already a clear message (e.g. -20002)
    END IF;
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_unexpected,
      'pr_record_flag failed: ' || SQLERRM);
END pr_record_flag;
/
SHOW ERRORS PROCEDURE pr_record_flag
