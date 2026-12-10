-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : tests/03_test_procedures.sql
-- Purpose    : Normal, edge and invalid tests for the 3 procedures, one
--              screen per procedure (P01 - P25).
--              The procedures do not COMMIT, so every screen ends with
--              ROLLBACK and the real data is left exactly as it was.
--              Output is also written to tests/results/03_test_procedures.log
-- ============================================================================

SET ECHO OFF
SET FEEDBACK OFF
SET VERIFY OFF
SET LINESIZE 200
SET PAGESIZE 100
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SPOOL tests/results/03_test_procedures.log

-- =========================================================== screen 1 (P01-P09)
CLEAR SCREEN
@tests/header.sql
DECLARE
  v_txn      transactions.transaction_id%TYPE;
  v_flag_id  fraud_flags.flag_id%TYPE;
  v_len      PLS_INTEGER;
  v_check    VARCHAR2(40);
BEGIN
  -- a payment that has no flag at all
  SELECT MIN(t.transaction_id) INTO v_txn
  FROM   transactions t
  WHERE  NOT EXISTS (SELECT 1 FROM fraud_flags f WHERE f.transaction_id = t.transaction_id);
  -- length of fraud_flags.flag_reason, read from the dictionary (not typed in)
  SELECT data_length INTO v_len FROM user_tab_columns
  WHERE  table_name = 'FRAUD_FLAGS' AND column_name = 'FLAG_REASON';

  test_util.start_suite('pr_record_flag  (IN x3, OUT flag_id)  on payment ' || v_txn
                        || ', reason column length ' || v_len);

  pr_record_flag(v_txn, 'NIGHT_ONLINE', 'Analyst test flag', v_flag_id);
  SELECT f.flag_status || ' audit=' || (SELECT COUNT(*) FROM audit_log a
                                        WHERE a.flag_id = f.flag_id AND a.action = 'INSERT')
  INTO   v_check FROM fraud_flags f WHERE f.flag_id = v_flag_id;
  test_util.check_value('P01', 'NORMAL', 'new flag ' || v_flag_id || ': status + audit row',
                        'OPEN audit=1', v_check);

  pr_record_flag(v_txn, 'LARGE_AMOUNT', RPAD('x', v_len, 'x'), v_flag_id);
  test_util.check_value('P02', 'EDGE', 'reason exactly ' || v_len || ' characters',
                        'created', CASE WHEN v_flag_id IS NOT NULL THEN 'created' END);

  pr_record_flag(v_txn, ' high_amount ', 'lower-case rule code', v_flag_id);
  test_util.check_value('P03', 'EDGE', 'rule code '' high_amount ''',
                        'created', CASE WHEN v_flag_id IS NOT NULL THEN 'created' END);

  test_util.expect_error('P04', 'INVALID', 'same payment + same rule again', -20011,
    'DECLARE v NUMBER; BEGIN pr_record_flag(' || v_txn || ', ''NIGHT_ONLINE'', ''again'', v); END;');
  test_util.expect_error('P05', 'INVALID', 'switched-off rule FAR_FROM_HOME', -20003,
    'DECLARE v NUMBER; BEGIN pr_record_flag(' || v_txn || ', ''FAR_FROM_HOME'', ''test'', v); END;');
  test_util.expect_error('P06', 'INVALID', 'payment 0 does not exist', -20001,
    'DECLARE v NUMBER; BEGIN pr_record_flag(0, ''NIGHT_ONLINE'', ''test'', v); END;');
  test_util.expect_error('P07', 'INVALID', 'rule NO_SUCH_RULE', -20002,
    'DECLARE v NUMBER; BEGIN pr_record_flag(' || v_txn || ', ''NO_SUCH_RULE'', ''test'', v); END;');
  test_util.expect_error('P08', 'INVALID', 'reason ' || (v_len + 1) || ' characters', -20013,
    'DECLARE v NUMBER; BEGIN pr_record_flag(' || v_txn || ', ''NIGHT_ONLINE'', RPAD(''x'', '
    || (v_len + 1) || ', ''x''), v); END;');
  test_util.expect_error('P09', 'INVALID', 'reason NULL', -20012,
    'DECLARE v NUMBER; BEGIN pr_record_flag(' || v_txn || ', ''NIGHT_ONLINE'', NULL, v); END;');

  test_util.end_suite;
  ROLLBACK;
END;
/
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

-- =========================================================== screen 2 (P10-P18)
CLEAR SCREEN
@tests/header.sql
DECLARE
  v_flag1  fraud_flags.flag_id%TYPE;
  v_flag2  fraud_flags.flag_id%TYPE;
  v_flag3  fraud_flags.flag_id%TYPE;
  v_old    fraud_flags.flag_status%TYPE;
  v_len    PLS_INTEGER;
  v_check  VARCHAR2(60);
BEGIN
  -- three OPEN flags to review
  SELECT MIN(flag_id) INTO v_flag1 FROM fraud_flags WHERE flag_status = 'OPEN';
  SELECT MIN(flag_id) INTO v_flag2 FROM fraud_flags WHERE flag_status = 'OPEN' AND flag_id > v_flag1;
  SELECT MIN(flag_id) INTO v_flag3 FROM fraud_flags WHERE flag_status = 'OPEN' AND flag_id > v_flag2;
  SELECT data_length INTO v_len FROM user_tab_columns
  WHERE  table_name = 'FRAUD_FLAGS' AND column_name = 'REVIEWED_BY';

  test_util.start_suite('pr_review_flag  (IN x3, OUT old status)  flags ' || v_flag1 || ', '
                        || v_flag2 || ', ' || v_flag3);

  pr_review_flag(v_flag1, 'CONFIRMED', 'analyst_keva', v_old);
  SELECT v_old || '->' || f.flag_status || ' audit=' ||
         (SELECT COUNT(*) FROM audit_log a WHERE a.flag_id = f.flag_id AND a.action = 'UPDATE'
          AND a.old_status = 'OPEN' AND a.new_status = 'CONFIRMED')
  INTO   v_check FROM fraud_flags f WHERE f.flag_id = v_flag1;
  test_util.check_value('P10', 'NORMAL', 'confirm flag ' || v_flag1 || ' (OUT + audit)',
                        'OPEN->CONFIRMED audit=1', v_check);

  pr_review_flag(v_flag2, ' dismissed ', 'analyst_keva', v_old);
  SELECT flag_status INTO v_check FROM fraud_flags WHERE flag_id = v_flag2;
  test_util.check_value('P11', 'EDGE', 'status in lower case '' dismissed ''',
                        'DISMISSED', v_check);

  pr_review_flag(v_flag3, 'CONFIRMED', RPAD('k', v_len, 'k'), v_old);
  SELECT flag_status INTO v_check FROM fraud_flags WHERE flag_id = v_flag3;
  test_util.check_value('P12', 'EDGE', 'reviewer name exactly ' || v_len || ' characters',
                        'CONFIRMED', v_check);

  test_util.expect_error('P13', 'INVALID', 'review flag ' || v_flag1 || ' a second time', -20005,
    'DECLARE v VARCHAR2(10); BEGIN pr_review_flag(' || v_flag1 || ', ''DISMISSED'', ''analyst_keva'', v); END;');
  test_util.expect_error('P14', 'INVALID', 'new status OPEN', -20004,
    'DECLARE v VARCHAR2(10); BEGIN pr_review_flag(' || v_flag1 || ', ''OPEN'', ''analyst_keva'', v); END;');
  test_util.expect_error('P15', 'INVALID', 'new status MAYBE', -20004,
    'DECLARE v VARCHAR2(10); BEGIN pr_review_flag(' || v_flag1 || ', ''MAYBE'', ''analyst_keva'', v); END;');
  test_util.expect_error('P16', 'INVALID', 'flag 0 does not exist', -20006,
    'DECLARE v VARCHAR2(10); BEGIN pr_review_flag(0, ''CONFIRMED'', ''analyst_keva'', v); END;');
  test_util.expect_error('P17', 'INVALID', 'reviewer NULL', -20012,
    'DECLARE v VARCHAR2(10); BEGIN pr_review_flag(' || v_flag1 || ', ''CONFIRMED'', NULL, v); END;');
  test_util.expect_error('P18', 'INVALID', 'reviewer name ' || (v_len + 1) || ' characters', -20013,
    'DECLARE v VARCHAR2(10); BEGIN pr_review_flag(' || v_flag1 || ', ''CONFIRMED'', RPAD(''k'', '
    || (v_len + 1) || ', ''k''), v); END;');

  test_util.end_suite;
  ROLLBACK;
END;
/
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

-- =========================================================== screen 3 (P19-P25)
CLEAR SCREEN
@tests/header.sql
DECLARE
  v_online_merchant  merchants.merchant_id%TYPE;
  v_shop_merchant    merchants.merchant_id%TYPE;
  v_large            fraud_rules.threshold_value%TYPE;
  v_high             fraud_rules.threshold_value%TYPE;
  v_night_txn        transactions.transaction_id%TYPE;
  v_day_txn          transactions.transaction_id%TYPE;
  v_amount           transactions.amount%TYPE;
  v_avg              NUMBER;
  v_expected         PLS_INTEGER;
  v_counter          PLS_INTEGER;
BEGIN
  SELECT MIN(m.merchant_id) INTO v_online_merchant
  FROM   merchants m JOIN merchant_categories c ON c.category_id = m.category_id
  WHERE  c.category_code = 'shopping_net';
  SELECT MIN(m.merchant_id) INTO v_shop_merchant
  FROM   merchants m JOIN merchant_categories c ON c.category_id = m.category_id
  WHERE  c.category_code = 'grocery_pos';
  SELECT threshold_value INTO v_large FROM fraud_rules WHERE rule_code = 'LARGE_AMOUNT';
  SELECT threshold_value INTO v_high  FROM fraud_rules WHERE rule_code = 'HIGH_AMOUNT';
  v_amount := v_large + 500;

  -- two test payments of account 1 (removed by the ROLLBACK at the end):
  --   night: online shop at 02:30, amount above LARGE_AMOUNT
  --   day  : grocery shop at 14:00, 1.00 USD
  INSERT INTO transactions (trans_num, account_id, merchant_id, trans_datetime, amount)
  VALUES ('feed' || LPAD('101', 28, '0'), 1, v_online_merchant,
          DATE '2020-12-31' + 150/1440, v_amount)
  RETURNING transaction_id INTO v_night_txn;
  INSERT INTO transactions (trans_num, account_id, merchant_id, trans_datetime, amount)
  VALUES ('feed' || LPAD('102', 28, '0'), 1, v_shop_merchant,
          DATE '2020-12-31' + 14/24, 1)
  RETURNING transaction_id INTO v_day_txn;

  -- expected flags for the night payment: LARGE_AMOUNT + NIGHT_ONLINE, and
  -- HIGH_AMOUNT only if the amount is above factor x the new average
  SELECT ROUND(AVG(amount), 2) INTO v_avg FROM transactions WHERE account_id = 1;
  v_expected := 2 + CASE WHEN v_amount > v_high * v_avg THEN 1 ELSE 0 END;

  test_util.start_suite('pr_apply_rules  (IN payment, IN OUT running count)  night payment '
                        || v_night_txn || ' = ' || v_amount || ' USD at 02:30, shopping_net');

  v_counter := 10;
  pr_apply_rules(v_night_txn, v_counter);
  test_util.check_value('P19', 'NORMAL', 'counter 10 in -> 10 + new flags',
                        TO_CHAR(10 + v_expected), TO_CHAR(v_counter));

  pr_apply_rules(v_night_txn, v_counter);
  test_util.check_value('P20', 'EDGE', 'same payment again: no duplicate flags',
                        TO_CHAR(10 + v_expected), TO_CHAR(v_counter));

  pr_apply_rules(v_day_txn, v_counter);
  test_util.check_value('P21', 'EDGE', 'day grocery payment 1.00: +0 flags',
                        TO_CHAR(10 + v_expected), TO_CHAR(v_counter));

  v_counter := NULL;
  pr_apply_rules(v_day_txn, v_counter);
  test_util.check_value('P22', 'EDGE', 'counter NULL in -> counted as 0',
                        '0', TO_CHAR(v_counter));

  -- the thresholds come from the table: lower LARGE_AMOUNT to 0.50 USD and
  -- the same 1.00 USD payment now breaks it, with no code change
  UPDATE fraud_rules SET threshold_value = 0.5 WHERE rule_code = 'LARGE_AMOUNT';
  v_counter := 0;
  pr_apply_rules(v_day_txn, v_counter);
  test_util.check_value('P23', 'EDGE', 'LARGE_AMOUNT threshold set to 0.50 in table',
                        '1', TO_CHAR(v_counter));

  test_util.expect_error('P24', 'INVALID', 'payment 0 does not exist', -20001,
    'DECLARE v PLS_INTEGER := 0; BEGIN pr_apply_rules(0, v); END;');
  test_util.expect_error('P25', 'INVALID', 'payment id NULL', -20012,
    'DECLARE v PLS_INTEGER := 0; BEGIN pr_apply_rules(NULL, v); END;');

  test_util.end_suite;
  ROLLBACK;
END;
/
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

ROLLBACK;
SPOOL OFF
