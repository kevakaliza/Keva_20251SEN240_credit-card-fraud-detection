-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/procedures/09_pr_apply_rules.sql   (run order 09)
-- Object     : PROCEDURE pr_apply_rules
-- Task       : Check ONE payment against every ACTIVE rule in FRAUD_RULES
--              and raise a flag (pr_record_flag) for each rule it breaks.
--              A rule that already flagged the payment is skipped, so the
--              procedure can be run again safely.
--              Adding or switching off a rule, or changing a threshold, is
--              done in the FRAUD_RULES table - not in this code.
-- Parameters : p_transaction_id IN      payment to check
--              p_flags_raised   IN OUT  running count: the caller passes the
--                                       count so far, the procedure adds the
--                                       flags it raised (NULL counts as 0)
-- Transaction: All flags of this payment are one unit (SAVEPOINT, ROLLBACK
--              TO on error). NO COMMIT: fraud_pkg.register_transaction
--              commits the payment and its flags together.
-- Errors     : -20012 id missing | -20001 payment not found
--              errors of the functions it calls pass on unchanged
--              -20099 unexpected
-- ============================================================================

PROMPT === 09 pr_apply_rules

CREATE OR REPLACE PROCEDURE pr_apply_rules (
  p_transaction_id IN     transactions.transaction_id%TYPE,
  p_flags_raised   IN OUT PLS_INTEGER
)
IS
  v_account_id    transactions.account_id%TYPE;
  v_amount        transactions.amount%TYPE;
  v_trans_dt      transactions.trans_datetime%TYPE;
  v_category      merchant_categories.category_code%TYPE;
  v_distance_deg  NUMBER;
  v_avg_amount    transactions.amount%TYPE;
  v_flag_id       fraud_flags.flag_id%TYPE;
  v_raised        PLS_INTEGER := 0;
  e_missing_id    EXCEPTION;
  e_txn_not_found EXCEPTION;
BEGIN
  SAVEPOINT sp_apply_rules;

  IF p_transaction_id IS NULL THEN
    RAISE e_missing_id;
  END IF;

  -- Everything the rules need about this payment, in one query
  BEGIN
    SELECT t.account_id, t.amount, t.trans_datetime, mc.category_code,
           SQRT(POWER(t.merch_lat  - z.latitude,  2) +
                POWER(t.merch_long - z.longitude, 2))
    INTO   v_account_id, v_amount, v_trans_dt, v_category, v_distance_deg
    FROM   transactions        t
    JOIN   merchants           m  ON m.merchant_id  = t.merchant_id
    JOIN   merchant_categories mc ON mc.category_id = m.category_id
    JOIN   accounts            a  ON a.account_id   = t.account_id
    JOIN   zip_codes           z  ON z.zip_code     = a.zip_code
    WHERE  t.transaction_id = p_transaction_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE e_txn_not_found;
  END;

  v_avg_amount := fn_account_avg_amount(v_account_id);

  FOR r IN (SELECT rule_code, rule_name, threshold_value
            FROM   fraud_rules
            WHERE  is_active = fraud_const_pkg.c_active_yes
            ORDER  BY rule_id)
  LOOP
    IF fn_rule_matches(r.rule_code, r.threshold_value, v_amount, v_avg_amount,
                       v_category, v_trans_dt, v_distance_deg) = fraud_const_pkg.c_yes THEN
      BEGIN
        pr_record_flag(
          p_transaction_id => p_transaction_id,
          p_rule_code      => r.rule_code,
          p_flag_reason    => r.rule_name || ': ' || TO_CHAR(v_amount, 'FM999,999,990.00')
                              || ' USD at ' || TO_CHAR(v_trans_dt, 'YYYY-MM-DD HH24:MI'),
          p_flag_id        => v_flag_id);
        v_raised := v_raised + 1;
      EXCEPTION
        WHEN fraud_const_pkg.e_already_flagged THEN
          NULL;   -- this rule flagged the payment before: nothing new to add
      END;
    END IF;
  END LOOP;

  p_flags_raised := NVL(p_flags_raised, 0) + v_raised;

EXCEPTION
  WHEN e_missing_id THEN
    ROLLBACK TO sp_apply_rules;
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_missing_input,
      'A transaction id is required to check a payment.');
  WHEN e_txn_not_found THEN
    ROLLBACK TO sp_apply_rules;
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_txn_not_found,
      'Payment (transaction) ' || p_transaction_id || ' does not exist.');
  WHEN OTHERS THEN
    ROLLBACK TO sp_apply_rules;
    IF SQLCODE BETWEEN -20999 AND -20000 THEN
      RAISE;
    END IF;
    RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_unexpected,
      'pr_apply_rules failed: ' || SQLERRM);
END pr_apply_rules;
/
SHOW ERRORS PROCEDURE pr_apply_rules
