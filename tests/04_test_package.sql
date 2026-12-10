-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : tests/04_test_package.sql
-- Purpose    : Normal, edge and invalid tests for the public subprograms of
--              fraud_pkg (K01 - K27):
--                screen 1  register_transaction
--                screen 2  review_flags + account_risk_band
--                screen 3  run_daily_scan (explicit cursor, BULK COLLECT, FORALL)
--              These procedures COMMIT (each is a complete business task).
--              The test payments have 3 fixed payment numbers
--              ('feed' + 28 digits ending 201, 202, 203). Only those exact
--              numbers are deleted at the end (never a LIKE 'feed%' pattern:
--              4 real payment numbers also start with 'feed'). Their flags
--              go with them (ON DELETE CASCADE). The daily scan's flags are
--              real results and stay.
--              Output is also written to tests/results/04_test_package.log
-- ============================================================================

SET ECHO OFF
SET FEEDBACK OFF
SET VERIFY OFF
SET LINESIZE 200
SET PAGESIZE 100
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SPOOL tests/results/04_test_package.log

-- remove test payments left by an earlier run, so the script can be re-run
DELETE FROM transactions WHERE trans_num IN ('feed' || LPAD('201', 28, '0'), 'feed' || LPAD('202', 28, '0'), 'feed' || LPAD('203', 28, '0'));
COMMIT;

-- =========================================================== screen 1 (K01-K12)
CLEAR SCREEN
@tests/header.sql
DECLARE
  v_online_merchant  merchants.merchant_id%TYPE;
  v_shop_merchant    merchants.merchant_id%TYPE;
  v_large            fraud_rules.threshold_value%TYPE;
  v_high             fraud_rules.threshold_value%TYPE;
  v_amount           transactions.amount%TYPE;
  v_sum              NUMBER;
  v_cnt              NUMBER;
  v_expected         PLS_INTEGER;
  v_txn_id           transactions.transaction_id%TYPE;
  v_flags            PLS_INTEGER;
  v_count            PLS_INTEGER;
  v_merchants        VARCHAR2(200);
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

  -- expected: LARGE_AMOUNT + NIGHT_ONLINE (+ HIGH_AMOUNT if above factor x the
  -- account average that includes the new payment)
  SELECT SUM(amount), COUNT(*) INTO v_sum, v_cnt FROM transactions WHERE account_id = 1;
  v_expected := 2 + CASE WHEN v_amount > v_high * ROUND((v_sum + v_amount) / (v_cnt + 1), 2)
                         THEN 1 ELSE 0 END;
  v_merchants := 'online merchant ' || v_online_merchant || ', shop merchant ' || v_shop_merchant;

  test_util.start_suite('fraud_pkg.register_transaction  (' || v_merchants || ')');

  fraud_pkg.register_transaction(
    p_trans_num      => 'feed' || LPAD('201', 28, '0'),
    p_account_id     => 1,
    p_merchant_id    => v_online_merchant,
    p_trans_datetime => DATE '2020-12-31' + 150/1440,
    p_amount         => v_amount,
    p_transaction_id => v_txn_id,
    p_flags_raised   => v_flags);
  test_util.check_value('K01', 'NORMAL', 'night online ' || v_amount || ' USD -> payment '
                        || v_txn_id, TO_CHAR(v_expected) || ' flags', TO_CHAR(v_flags) || ' flags');

  ROLLBACK;   -- does nothing to the payment: register_transaction already committed
  SELECT COUNT(*) INTO v_count FROM transactions WHERE trans_num = 'feed' || LPAD('201', 28, '0');
  test_util.check_value('K02', 'NORMAL', 'still there after ROLLBACK (COMMIT worked)',
                        '1', TO_CHAR(v_count));

  fraud_pkg.register_transaction('feed' || LPAD('202', 28, '0'), 1, v_shop_merchant,
                                 DATE '2020-12-31' + 14/24, 0.01, v_txn_id, v_flags);
  test_util.check_value('K03', 'EDGE', 'smallest amount 0.01, day, grocery_pos',
                        '0 flags', TO_CHAR(v_flags) || ' flags');

  test_util.expect_error('K04', 'INVALID', 'amount 0', -20007,
    'DECLARE i NUMBER; f PLS_INTEGER; BEGIN fraud_pkg.register_transaction(''feed'' || LPAD(''203'', 28, ''0''), 1, '
    || v_shop_merchant || ', DATE ''2020-12-31'', 0, i, f); END;');
  test_util.expect_error('K05', 'INVALID', 'account 999999 does not exist', -20008,
    'DECLARE i NUMBER; f PLS_INTEGER; BEGIN fraud_pkg.register_transaction(''feed'' || LPAD(''203'', 28, ''0''), 999999, '
    || v_shop_merchant || ', DATE ''2020-12-31'', 10, i, f); END;');
  test_util.expect_error('K06', 'INVALID', 'merchant 999999 does not exist', -20009,
    'DECLARE i NUMBER; f PLS_INTEGER; BEGIN fraud_pkg.register_transaction(''feed'' || LPAD(''203'', 28, ''0''), 1, '
    || '999999, DATE ''2020-12-31'', 10, i, f); END;');
  test_util.expect_error('K07', 'INVALID', 'payment number already registered', -20010,
    'DECLARE i NUMBER; f PLS_INTEGER; BEGIN fraud_pkg.register_transaction(''feed'' || LPAD(''201'', 28, ''0''), 1, '
    || v_shop_merchant || ', DATE ''2020-12-31'', 10, i, f); END;');
  test_util.expect_error('K08', 'INVALID', 'payment number ''NOT-HEX'' (CHECK)', -20015,
    'DECLARE i NUMBER; f PLS_INTEGER; BEGIN fraud_pkg.register_transaction(''NOT-HEX'', 1, '
    || v_shop_merchant || ', DATE ''2020-12-31'', 10, i, f); END;');
  test_util.expect_error('K09', 'INVALID', 'date tomorrow (future)', -20014,
    'DECLARE i NUMBER; f PLS_INTEGER; BEGIN fraud_pkg.register_transaction(''feed'' || LPAD(''203'', 28, ''0''), 1, '
    || v_shop_merchant || ', SYSDATE + 1, 10, i, f); END;');
  test_util.expect_error('K10', 'INVALID', 'date 1999-12-31 (CHECK >= 2000)', -20015,
    'DECLARE i NUMBER; f PLS_INTEGER; BEGIN fraud_pkg.register_transaction(''feed'' || LPAD(''203'', 28, ''0''), 1, '
    || v_shop_merchant || ', DATE ''1999-12-31'', 10, i, f); END;');
  test_util.expect_error('K11', 'INVALID', 'account NULL', -20012,
    'DECLARE i NUMBER; f PLS_INTEGER; BEGIN fraud_pkg.register_transaction(''feed'' || LPAD(''203'', 28, ''0''), NULL, '
    || v_shop_merchant || ', DATE ''2020-12-31'', 10, i, f); END;');

  SELECT COUNT(*) INTO v_count FROM transactions WHERE trans_num IN ('feed' || LPAD('201', 28, '0'), 'feed' || LPAD('202', 28, '0'), 'feed' || LPAD('203', 28, '0'));
  test_util.check_value('K12', 'EDGE', 'failed calls stored nothing (test rows)',
                        '2', TO_CHAR(v_count));
  test_util.end_suite;
END;
/
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

-- =========================================================== screen 2 (K13-K19)
CLEAR SCREEN
@tests/header.sql
DECLARE
  v_ids       sys.odcinumberlist;
  v_total     PLS_INTEGER;
  v_count     PLS_INTEGER;
  v_check     VARCHAR2(60);
  v_score     NUMBER;
  v_band      VARCHAR2(6);
  v_new_acct  accounts.account_id%TYPE;
  v_zip       accounts.zip_code%TYPE;
BEGIN
  -- the flags raised on the K01 test payment
  SELECT f.flag_id BULK COLLECT INTO v_ids
  FROM   fraud_flags f JOIN transactions t ON t.transaction_id = f.transaction_id
  WHERE  t.trans_num = 'feed' || LPAD('201', 28, '0')
  ORDER  BY f.flag_id;

  test_util.start_suite('fraud_pkg.review_flags + account_risk_band');

  fraud_pkg.review_flags(v_ids, 'CONFIRMED', 'analyst_keva', v_count);
  v_total := v_ids.COUNT;          -- collection methods cannot be used inside SQL
  SELECT COUNT(*) || ' of ' || v_total || ' CONFIRMED' INTO v_check
  FROM   fraud_flags WHERE flag_id IN (SELECT COLUMN_VALUE FROM TABLE(v_ids))
  AND    flag_status = 'CONFIRMED';
  test_util.check_value('K13', 'NORMAL', 'review the ' || v_ids.COUNT || ' flags of the test payment',
                        v_ids.COUNT || ' of ' || v_ids.COUNT || ' CONFIRMED', v_check);

  test_util.expect_error('K14', 'INVALID', 'empty list', -20012,
    'DECLARE n PLS_INTEGER; BEGIN fraud_pkg.review_flags(sys.odcinumberlist(), ''CONFIRMED'', ''analyst_keva'', n); END;');
  test_util.expect_error('K15', 'INVALID', 'list with an already reviewed flag', -20005,
    'DECLARE n PLS_INTEGER; BEGIN fraud_pkg.review_flags(sys.odcinumberlist(' || v_ids(1)
    || '), ''DISMISSED'', ''analyst_keva'', n); END;');
  test_util.expect_error('K16', 'INVALID', 'status OPEN', -20004,
    'DECLARE n PLS_INTEGER; BEGIN fraud_pkg.review_flags(sys.odcinumberlist(' || v_ids(1)
    || '), ''OPEN'', ''analyst_keva'', n); END;');

  -- account_risk_band: band worked out here from the same score and limits
  v_score := fn_account_risk_score(1);
  v_band  := CASE WHEN v_score >= fraud_const_pkg.c_band_high_from   THEN 'HIGH'
                  WHEN v_score >= fraud_const_pkg.c_band_medium_from THEN 'MEDIUM'
                  ELSE 'LOW' END;
  test_util.check_value('K17', 'NORMAL', 'account 1 (score ' || v_score || ')',
                        v_band, fraud_pkg.account_risk_band(1));

  SELECT zip_code INTO v_zip FROM accounts WHERE account_id = 1;
  INSERT INTO accounts (card_hash, card_last4, gender, birth_year, zip_code)
  VALUES ('feedfeedfeedfeed', '0000', 'F', 2000, v_zip)
  RETURNING account_id INTO v_new_acct;
  test_util.check_value('K18', 'EDGE', 'new account with no payments',
                        'LOW', fraud_pkg.account_risk_band(v_new_acct));
  ROLLBACK;

  test_util.expect_error('K19', 'INVALID', 'risk band of account 999999', -20008,
    'DECLARE b VARCHAR2(6); BEGIN b := fraud_pkg.account_risk_band(999999); END;');
  test_util.end_suite;
END;
/
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

-- =========================================================== screen 3 (K20-K27)
CLEAR SCREEN
@tests/header.sql
DECLARE
  c_scan_day   CONSTANT DATE := DATE '2020-06-21';    -- first day in the data
  v_payments   PLS_INTEGER;
  v_expected   PLS_INTEGER;
  v_flags      PLS_INTEGER;
  v_max_flag   fraud_flags.flag_id%TYPE;
  v_new_flags  PLS_INTEGER;
  v_new_audit  PLS_INTEGER;
  v_seconds    NUMBER;
  v_start      PLS_INTEGER;
BEGIN
  SELECT COUNT(*) INTO v_payments FROM transactions WHERE TRUNC(trans_datetime) = c_scan_day;

  -- expected new flags, written as one SQL statement (independent of the package)
  SELECT COUNT(*) INTO v_expected
  FROM  (SELECT t.transaction_id, t.amount, t.trans_datetime, mc.category_code,
                (SELECT ROUND(AVG(t2.amount), 2) FROM transactions t2
                 WHERE  t2.account_id = t.account_id) AS avg_amount
         FROM   transactions t
         JOIN   merchants m            ON m.merchant_id  = t.merchant_id
         JOIN   merchant_categories mc ON mc.category_id = m.category_id
         WHERE  TRUNC(t.trans_datetime) = c_scan_day) p
  CROSS JOIN fraud_rules r
  WHERE  r.is_active = 'Y'
  AND    NOT EXISTS (SELECT 1 FROM fraud_flags f
                     WHERE f.transaction_id = p.transaction_id AND f.rule_id = r.rule_id)
  AND  ( (r.rule_code = 'HIGH_AMOUNT'  AND p.amount > r.threshold_value * p.avg_amount)
      OR (r.rule_code = 'LARGE_AMOUNT' AND p.amount > r.threshold_value)
      OR (r.rule_code = 'NIGHT_ONLINE' AND SUBSTR(p.category_code, -4) = '_net'
                                       AND TO_NUMBER(TO_CHAR(p.trans_datetime, 'HH24')) BETWEEN 0 AND 4) );

  SELECT NVL(MAX(flag_id), 0) INTO v_max_flag FROM fraud_flags;

  test_util.start_suite('fraud_pkg.run_daily_scan  (cursor + BULK COLLECT LIMIT '
                        || fraud_const_pkg.c_bulk_limit || ' + FORALL)  day '
                        || TO_CHAR(c_scan_day, 'YYYY-MM-DD') || ', ' || v_payments || ' payments');

  v_start := DBMS_UTILITY.GET_TIME;
  fraud_pkg.run_daily_scan(c_scan_day, v_flags);
  v_seconds := (DBMS_UTILITY.GET_TIME - v_start) / 100;
  test_util.check_value('K20', 'NORMAL', 'scan the day (took ' || v_seconds || ' s)',
                        TO_CHAR(v_expected), TO_CHAR(v_flags));

  SELECT COUNT(*) INTO v_new_flags FROM fraud_flags WHERE flag_id > v_max_flag;
  SELECT COUNT(*) INTO v_new_audit FROM audit_log
  WHERE  flag_id > v_max_flag AND action = 'INSERT';
  test_util.check_value('K21', 'NORMAL', 'one audit row per new flag (FORALL)',
                        TO_CHAR(v_new_flags), TO_CHAR(v_new_audit));

  fraud_pkg.run_daily_scan(c_scan_day, v_flags);
  test_util.check_value('K22', 'EDGE', 'scan the same day again: nothing new',
                        '0', TO_CHAR(v_flags));

  fraud_pkg.run_daily_scan(DATE '2019-01-01', v_flags);
  test_util.check_value('K23', 'EDGE', 'day with no payments (2019-01-01)',
                        '0', TO_CHAR(v_flags));

  fraud_pkg.run_daily_scan(TRUNC(SYSDATE), v_flags);
  test_util.check_value('K24', 'EDGE', 'today (allowed, no payments yet)',
                        '0', TO_CHAR(v_flags));

  test_util.expect_error('K25', 'INVALID', 'day NULL', -20012,
    'DECLARE n PLS_INTEGER; BEGIN fraud_pkg.run_daily_scan(NULL, n); END;');
  test_util.expect_error('K26', 'INVALID', 'tomorrow (future day)', -20014,
    'DECLARE n PLS_INTEGER; BEGIN fraud_pkg.run_daily_scan(TRUNC(SYSDATE) + 1, n); END;');

  -- clean up the register_transaction test payments (their flags cascade)
  DELETE FROM transactions WHERE trans_num IN ('feed' || LPAD('201', 28, '0'), 'feed' || LPAD('202', 28, '0'), 'feed' || LPAD('203', 28, '0'));
  COMMIT;
  SELECT COUNT(*) INTO v_flags FROM transactions WHERE trans_num IN ('feed' || LPAD('201', 28, '0'), 'feed' || LPAD('202', 28, '0'), 'feed' || LPAD('203', 28, '0'));
  test_util.check_value('K27', 'EDGE', 'test payments removed (test rows)', '0', TO_CHAR(v_flags));
  test_util.end_suite;
END;
/
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

SPOOL OFF
