-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/packages/11_fraud_pkg_body.sql   (run order 11)
-- Object     : PACKAGE BODY fraud_pkg
-- Contents   : PRIVATE (not in the spec, cannot be called from outside)
--                cur_day_payments  explicit cursor with a parameter
--                build_reason      text of an automatic flag
--                get_active_rules  active rules, read once per scan
--                log_audit_bulk    FORALL insert of audit rows
--                validate_payment  checks a new payment before INSERT
--              PUBLIC (declared in 10_fraud_pkg_spec.sql)
--                register_transaction, review_flags, run_daily_scan,
--                account_risk_band
-- ============================================================================

PROMPT === 11 fraud_pkg (body)

CREATE OR REPLACE PACKAGE BODY fraud_pkg AS

  -- ==========================================================================
  -- Private types
  -- ==========================================================================
  TYPE t_rule_tab   IS TABLE OF fraud_rules%ROWTYPE                INDEX BY PLS_INTEGER;
  TYPE t_flag_id_tab IS TABLE OF fraud_flags.flag_id%TYPE          INDEX BY PLS_INTEGER;
  TYPE t_txn_id_tab IS TABLE OF fraud_flags.transaction_id%TYPE    INDEX BY PLS_INTEGER;
  TYPE t_rule_id_tab IS TABLE OF fraud_flags.rule_id%TYPE          INDEX BY PLS_INTEGER;
  TYPE t_reason_tab IS TABLE OF fraud_flags.flag_reason%TYPE       INDEX BY PLS_INTEGER;

  -- ==========================================================================
  -- Private EXPLICIT CURSOR: every payment of one day with what the rules
  -- need (account average, category, distance from home) and the codes of
  -- the rules that already flagged it, so they are not flagged twice.
  -- TRUNC(trans_datetime) uses the function-based index idx_transactions_trans_day.
  -- ==========================================================================
  CURSOR cur_day_payments (cp_day IN DATE) IS
    SELECT t.transaction_id,
           t.amount,
           t.trans_datetime,
           mc.category_code,
           acc.avg_amount,
           SQRT(POWER(t.merch_lat  - z.latitude,  2) +
                POWER(t.merch_long - z.longitude, 2))        AS distance_deg,
           (SELECT LISTAGG(r.rule_code, ',') WITHIN GROUP (ORDER BY r.rule_code)
            FROM   fraud_flags f
            JOIN   fraud_rules r ON r.rule_id = f.rule_id
            WHERE  f.transaction_id = t.transaction_id)      AS existing_rules
    FROM   transactions        t
    JOIN   merchants           m  ON m.merchant_id  = t.merchant_id
    JOIN   merchant_categories mc ON mc.category_id = m.category_id
    JOIN   accounts            a  ON a.account_id   = t.account_id
    JOIN   zip_codes           z  ON z.zip_code     = a.zip_code
    JOIN  (SELECT account_id, ROUND(AVG(amount), 2) AS avg_amount
           FROM   transactions
           GROUP  BY account_id)  acc ON acc.account_id = t.account_id
    WHERE  TRUNC(t.trans_datetime) = cp_day
    ORDER  BY t.transaction_id;

  TYPE t_payment_tab IS TABLE OF cur_day_payments%ROWTYPE INDEX BY PLS_INTEGER;

  -- ==========================================================================
  -- PRIVATE: text stored in fraud_flags.flag_reason for an automatic flag
  -- (same wording as pr_apply_rules)
  -- ==========================================================================
  FUNCTION build_reason (
    p_rule_name IN fraud_rules.rule_name%TYPE,
    p_amount    IN transactions.amount%TYPE,
    p_trans_dt  IN transactions.trans_datetime%TYPE
  ) RETURN VARCHAR2
  IS
  BEGIN
    RETURN p_rule_name || ': ' || TO_CHAR(p_amount, 'FM999,999,990.00')
           || ' USD at ' || TO_CHAR(p_trans_dt, 'YYYY-MM-DD HH24:MI');
  EXCEPTION
    WHEN OTHERS THEN
      RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_unexpected,
        'build_reason failed: ' || SQLERRM);
  END build_reason;

  -- ==========================================================================
  -- PRIVATE: the active rules, read once (BULK COLLECT) instead of once per
  -- payment
  -- ==========================================================================
  FUNCTION get_active_rules RETURN t_rule_tab
  IS
    v_rules t_rule_tab;
  BEGIN
    SELECT *
    BULK COLLECT INTO v_rules
    FROM   fraud_rules
    WHERE  is_active = fraud_const_pkg.c_active_yes
    ORDER  BY rule_id;
    RETURN v_rules;               -- an empty list is allowed (no active rules)
  EXCEPTION
    WHEN OTHERS THEN
      RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_unexpected,
        'Could not read the active fraud rules: ' || SQLERRM);
  END get_active_rules;

  -- ==========================================================================
  -- PRIVATE: one AUDIT_LOG row per new flag, in a single FORALL round trip
  -- ==========================================================================
  PROCEDURE log_audit_bulk (p_flag_ids IN t_flag_id_tab)
  IS
  BEGIN
    IF p_flag_ids.COUNT = 0 THEN
      RETURN;
    END IF;
    FORALL i IN 1 .. p_flag_ids.COUNT
      INSERT INTO audit_log (flag_id, action, old_status, new_status)
      VALUES (p_flag_ids(i), fraud_const_pkg.c_action_insert, NULL, fraud_const_pkg.c_status_open);
  EXCEPTION
    WHEN OTHERS THEN
      RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_unexpected,
        'Could not write the audit rows: ' || SQLERRM);
  END log_audit_bulk;

  -- ==========================================================================
  -- PRIVATE: checks on a new payment that give a clearer message than the
  -- table constraints would
  -- ==========================================================================
  PROCEDURE validate_payment (
    p_trans_num      IN transactions.trans_num%TYPE,
    p_account_id     IN transactions.account_id%TYPE,
    p_merchant_id    IN transactions.merchant_id%TYPE,
    p_trans_datetime IN transactions.trans_datetime%TYPE,
    p_amount         IN transactions.amount%TYPE
  )
  IS
    v_account_id   accounts.account_id%TYPE;
    v_merchant_id  merchants.merchant_id%TYPE;
    e_missing_input     EXCEPTION;
    e_bad_amount        EXCEPTION;
    e_future_date       EXCEPTION;
    e_account_not_found EXCEPTION;
    e_merchant_not_found EXCEPTION;
  BEGIN
    IF TRIM(p_trans_num) IS NULL OR p_account_id IS NULL OR p_merchant_id IS NULL
       OR p_trans_datetime IS NULL OR p_amount IS NULL THEN
      RAISE e_missing_input;
    END IF;
    IF p_amount <= 0 THEN
      RAISE e_bad_amount;
    END IF;
    IF p_trans_datetime > SYSDATE THEN
      RAISE e_future_date;
    END IF;

    BEGIN
      SELECT account_id INTO v_account_id FROM accounts WHERE account_id = p_account_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN RAISE e_account_not_found;
    END;

    BEGIN
      SELECT merchant_id INTO v_merchant_id FROM merchants WHERE merchant_id = p_merchant_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN RAISE e_merchant_not_found;
    END;

  EXCEPTION
    WHEN e_missing_input THEN
      RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_missing_input,
        'Payment number, account, merchant, date and amount are all required.');
    WHEN e_bad_amount THEN
      RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_invalid_amount,
        'The payment amount must be greater than 0 (got ' || TO_CHAR(p_amount) || ').');
    WHEN e_future_date THEN
      RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_invalid_date,
        'The payment date ' || TO_CHAR(p_trans_datetime, 'YYYY-MM-DD HH24:MI') || ' is in the future.');
    WHEN e_account_not_found THEN
      RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_account_not_found,
        'Account ' || p_account_id || ' does not exist.');
    WHEN e_merchant_not_found THEN
      RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_merchant_not_found,
        'Merchant ' || p_merchant_id || ' does not exist.');
    WHEN OTHERS THEN
      RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_unexpected,
        'validate_payment failed: ' || SQLERRM);
  END validate_payment;

  -- ==========================================================================
  -- PUBLIC: register_transaction
  -- One unit of work: the payment row + its flags + their audit rows.
  -- Success -> COMMIT.  Any error -> ROLLBACK TO sp_register_transaction,
  -- so a payment is never stored without having been checked.
  -- ==========================================================================
  PROCEDURE register_transaction (
    p_trans_num      IN  transactions.trans_num%TYPE,
    p_account_id     IN  transactions.account_id%TYPE,
    p_merchant_id    IN  transactions.merchant_id%TYPE,
    p_trans_datetime IN  transactions.trans_datetime%TYPE,
    p_amount         IN  transactions.amount%TYPE,
    p_transaction_id OUT transactions.transaction_id%TYPE,
    p_flags_raised   OUT PLS_INTEGER,
    p_merch_lat      IN  transactions.merch_lat%TYPE  DEFAULT NULL,
    p_merch_long     IN  transactions.merch_long%TYPE DEFAULT NULL
  )
  IS
    v_transaction_id  transactions.transaction_id%TYPE;
    v_flags           PLS_INTEGER := 0;
  BEGIN
    SAVEPOINT sp_register_transaction;

    validate_payment(p_trans_num, p_account_id, p_merchant_id, p_trans_datetime, p_amount);

    -- transaction_id comes from the DEFAULT (seq_transactions)
    INSERT INTO transactions (trans_num, account_id, merchant_id, trans_datetime,
                              amount, merch_lat, merch_long)
    VALUES (p_trans_num, p_account_id, p_merchant_id, p_trans_datetime,
            p_amount, p_merch_lat, p_merch_long)
    RETURNING transaction_id INTO v_transaction_id;

    pr_apply_rules(v_transaction_id, v_flags);   -- IN OUT counter

    COMMIT;

    p_transaction_id := v_transaction_id;
    p_flags_raised   := v_flags;

  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN               -- uq_transactions_trans_num
      ROLLBACK TO sp_register_transaction;
      RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_duplicate_payment,
        'Payment number ' || TRIM(p_trans_num) || ' is already registered.');
    WHEN fraud_const_pkg.e_check_violated THEN   -- ORA-02290, a CHECK constraint
      ROLLBACK TO sp_register_transaction;
      RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_breaks_rule,
        'The payment breaks a data rule of the TRANSACTIONS table: ' || SQLERRM);
    WHEN fraud_const_pkg.e_value_too_large THEN  -- ORA-12899
      ROLLBACK TO sp_register_transaction;
      RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_value_too_long,
        'A payment value is longer than its column allows: ' || SQLERRM);
    WHEN OTHERS THEN
      ROLLBACK TO sp_register_transaction;
      IF SQLCODE BETWEEN -20999 AND -20000 THEN
        RAISE;
      END IF;
      RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_unexpected,
        'register_transaction failed: ' || SQLERRM);
  END register_transaction;

  -- ==========================================================================
  -- PUBLIC: review_flags  (all or nothing)
  -- Uses pr_review_flag for each flag. If one flag fails, ROLLBACK TO the
  -- savepoint undoes the flags already reviewed in this call; work the
  -- caller did BEFORE the call is kept.
  -- ==========================================================================
  PROCEDURE review_flags (
    p_flag_ids       IN  sys.odcinumberlist,
    p_new_status     IN  fraud_flags.flag_status%TYPE,
    p_reviewed_by    IN  fraud_flags.reviewed_by%TYPE,
    p_reviewed_count OUT PLS_INTEGER
  )
  IS
    v_old_status  fraud_flags.flag_status%TYPE;
    v_position    PLS_INTEGER := 0;
    e_empty_list  EXCEPTION;
  BEGIN
    SAVEPOINT sp_review_flags;

    IF p_flag_ids IS NULL OR p_flag_ids.COUNT = 0 THEN
      RAISE e_empty_list;
    END IF;

    FOR i IN 1 .. p_flag_ids.COUNT LOOP
      v_position := i;
      pr_review_flag(p_flag_ids(i), p_new_status, p_reviewed_by, v_old_status);
    END LOOP;

    COMMIT;
    p_reviewed_count := p_flag_ids.COUNT;

  EXCEPTION
    WHEN e_empty_list THEN
      ROLLBACK TO sp_review_flags;
      RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_missing_input,
        'The list of flags to review is empty.');
    WHEN OTHERS THEN
      ROLLBACK TO sp_review_flags;
      IF SQLCODE BETWEEN -20999 AND -20000 THEN
        -- keep the same error number, add where the batch stopped
        RAISE_APPLICATION_ERROR(SQLCODE,
          'Batch stopped at item ' || v_position || ' of ' || p_flag_ids.COUNT
          || '; no flag in the batch was changed. Cause: ' || SQLERRM);
      END IF;
      RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_unexpected,
        'review_flags failed: ' || SQLERRM);
  END review_flags;

  -- ==========================================================================
  -- PUBLIC: run_daily_scan
  -- About 3,000 payments a day: fetching them 1,000 at a time (BULK COLLECT
  -- ... LIMIT) and inserting the new flags with one FORALL per batch avoids
  -- thousands of single-row switches between PL/SQL and SQL.
  -- The whole day is one unit: COMMIT at the end, ROLLBACK TO on error.
  -- ==========================================================================
  PROCEDURE run_daily_scan (
    p_scan_day     IN  DATE,
    p_flags_raised OUT PLS_INTEGER
  )
  IS
    v_rules     t_rule_tab;
    v_payments  t_payment_tab;
    v_new_txn   t_txn_id_tab;
    v_new_rule  t_rule_id_tab;
    v_new_text  t_reason_tab;
    v_new_ids   t_flag_id_tab;
    v_next      PLS_INTEGER;
    v_total     PLS_INTEGER := 0;
    e_missing_day EXCEPTION;
    e_future_day  EXCEPTION;
  BEGIN
    IF p_scan_day IS NULL THEN
      RAISE e_missing_day;
    END IF;
    IF TRUNC(p_scan_day) > TRUNC(SYSDATE) THEN
      RAISE e_future_day;
    END IF;

    SAVEPOINT sp_daily_scan;

    v_rules := get_active_rules;

    OPEN cur_day_payments(TRUNC(p_scan_day));
    LOOP
      FETCH cur_day_payments BULK COLLECT INTO v_payments LIMIT fraud_const_pkg.c_bulk_limit;
      EXIT WHEN v_payments.COUNT = 0;

      v_new_txn.DELETE;
      v_new_rule.DELETE;
      v_new_text.DELETE;

      -- Decide in memory which (payment, rule) pairs need a new flag
      FOR i IN 1 .. v_payments.COUNT LOOP
        FOR j IN 1 .. v_rules.COUNT LOOP
          IF INSTR(',' || v_payments(i).existing_rules || ',',
                   ',' || v_rules(j).rule_code || ',') = 0
             AND fn_rule_matches(v_rules(j).rule_code,
                                 v_rules(j).threshold_value,
                                 v_payments(i).amount,
                                 v_payments(i).avg_amount,
                                 v_payments(i).category_code,
                                 v_payments(i).trans_datetime,
                                 v_payments(i).distance_deg) = fraud_const_pkg.c_yes
          THEN
            v_next := v_new_txn.COUNT + 1;
            v_new_txn(v_next)  := v_payments(i).transaction_id;
            v_new_rule(v_next) := v_rules(j).rule_id;
            v_new_text(v_next) := build_reason(v_rules(j).rule_name,
                                               v_payments(i).amount,
                                               v_payments(i).trans_datetime);
          END IF;
        END LOOP;
      END LOOP;

      -- One FORALL per batch; RETURNING gives the new flag ids for the audit
      IF v_new_txn.COUNT > 0 THEN
        FORALL k IN 1 .. v_new_txn.COUNT
          INSERT INTO fraud_flags (transaction_id, rule_id, flag_reason)
          VALUES (v_new_txn(k), v_new_rule(k), v_new_text(k))
          RETURNING flag_id BULK COLLECT INTO v_new_ids;

        log_audit_bulk(v_new_ids);
        v_total := v_total + v_new_ids.COUNT;
      END IF;
    END LOOP;
    CLOSE cur_day_payments;

    COMMIT;
    p_flags_raised := v_total;

  EXCEPTION
    WHEN e_missing_day THEN
      RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_missing_input,
        'A day to scan is required.');
    WHEN e_future_day THEN
      RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_invalid_date,
        'Cannot scan ' || TO_CHAR(p_scan_day, 'YYYY-MM-DD') || ': the day is in the future.');
    WHEN OTHERS THEN
      IF cur_day_payments%ISOPEN THEN
        CLOSE cur_day_payments;
      END IF;
      ROLLBACK TO sp_daily_scan;
      IF SQLCODE BETWEEN -20999 AND -20000 THEN
        RAISE;
      END IF;
      RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_unexpected,
        'run_daily_scan failed: ' || SQLERRM);
  END run_daily_scan;

  -- ==========================================================================
  -- PUBLIC: account_risk_band
  -- ==========================================================================
  FUNCTION account_risk_band (
    p_account_id IN accounts.account_id%TYPE
  ) RETURN VARCHAR2
  IS
    v_score NUMBER;
  BEGIN
    v_score := fn_account_risk_score(p_account_id);   -- -20012 / -20008 if bad id

    IF v_score >= fraud_const_pkg.c_band_high_from THEN
      RETURN fraud_const_pkg.c_band_high;
    ELSIF v_score >= fraud_const_pkg.c_band_medium_from THEN
      RETURN fraud_const_pkg.c_band_medium;
    END IF;
    RETURN fraud_const_pkg.c_band_low;

  EXCEPTION
    WHEN OTHERS THEN
      IF SQLCODE BETWEEN -20999 AND -20000 THEN
        RAISE;
      END IF;
      RAISE_APPLICATION_ERROR(fraud_const_pkg.c_err_unexpected,
        'account_risk_band failed: ' || SQLERRM);
  END account_risk_band;

END fraud_pkg;
/
SHOW ERRORS PACKAGE BODY fraud_pkg
