-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : tests/02_test_functions.sql
-- Purpose    : Normal, edge and invalid tests for the 5 functions, one
--              screen per function (F01 - F33).
--              Expected values are worked out by a separate SQL query in
--              the test (not typed in), so the tests stay correct if the
--              data or a rule threshold changes.
--              Test rows (a temporary account) are removed with ROLLBACK.
--              Output is also written to tests/results/02_test_functions.log
-- ============================================================================

SET ECHO OFF
SET FEEDBACK OFF
SET VERIFY OFF
SET LINESIZE 200
SET PAGESIZE 100
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SPOOL tests/results/02_test_functions.log

-- =========================================================== screen 1 (F01-F05)
CLEAR SCREEN
@tests/header.sql
DECLARE
  v_expected fraud_rules.rule_id%TYPE;
BEGIN
  test_util.start_suite('fn_get_rule_id  (LOOKUP: rule code -> rule id)');

  SELECT rule_id INTO v_expected FROM fraud_rules WHERE rule_code = 'HIGH_AMOUNT';
  test_util.check_value('F01', 'NORMAL', 'fn_get_rule_id(''HIGH_AMOUNT'')',
                        v_expected, fn_get_rule_id('HIGH_AMOUNT'));

  SELECT rule_id INTO v_expected FROM fraud_rules WHERE rule_code = 'LARGE_AMOUNT';
  test_util.check_value('F02', 'EDGE', 'lower case + spaces '' large_amount ''',
                        v_expected, fn_get_rule_id(' large_amount '));

  SELECT rule_id INTO v_expected FROM fraud_rules WHERE rule_code = 'FAR_FROM_HOME';
  test_util.check_value('F03', 'EDGE', 'switched-off rule FAR_FROM_HOME is found',
                        v_expected, fn_get_rule_id('FAR_FROM_HOME'));

  test_util.expect_error('F04', 'INVALID', 'rule code that does not exist', -20002,
    'DECLARE v NUMBER; BEGIN v := fn_get_rule_id(''NO_SUCH_RULE''); END;');
  test_util.expect_error('F05', 'INVALID', 'rule code NULL', -20012,
    'DECLARE v NUMBER; BEGIN v := fn_get_rule_id(NULL); END;');

  test_util.end_suite;
END;
/
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

-- =========================================================== screen 2 (F06-F10)
CLEAR SCREEN
@tests/header.sql
DECLARE
  v_expected   NUMBER;
  v_last_acct  accounts.account_id%TYPE;
  v_new_acct   accounts.account_id%TYPE;
  v_zip        accounts.zip_code%TYPE;
BEGIN
  test_util.start_suite('fn_account_avg_amount  (CALCULATION: average payment of a card)');

  SELECT ROUND(AVG(amount), 2) INTO v_expected FROM transactions WHERE account_id = 1;
  test_util.check_value('F06', 'NORMAL', 'account 1 (busiest card)',
                        TO_CHAR(v_expected), TO_CHAR(fn_account_avg_amount(1)));

  SELECT MAX(account_id) INTO v_last_acct FROM accounts;
  SELECT ROUND(AVG(amount), 2) INTO v_expected FROM transactions WHERE account_id = v_last_acct;
  test_util.check_value('F07', 'NORMAL', 'last account ' || v_last_acct,
                        TO_CHAR(v_expected), TO_CHAR(fn_account_avg_amount(v_last_acct)));

  -- a brand-new card with no payments (removed by the ROLLBACK below)
  SELECT zip_code INTO v_zip FROM accounts WHERE account_id = 1;
  INSERT INTO accounts (card_hash, card_last4, gender, birth_year, zip_code)
  VALUES ('feedfeedfeedfeed', '0000', 'F', 2000, v_zip)
  RETURNING account_id INTO v_new_acct;
  test_util.check_value('F08', 'EDGE', 'new account, no payments yet -> 0',
                        '0', TO_CHAR(fn_account_avg_amount(v_new_acct)));
  ROLLBACK;

  test_util.expect_error('F09', 'INVALID', 'account 999999 does not exist', -20008,
    'DECLARE v NUMBER; BEGIN v := fn_account_avg_amount(999999); END;');
  test_util.expect_error('F10', 'INVALID', 'account id NULL', -20012,
    'DECLARE v NUMBER; BEGIN v := fn_account_avg_amount(NULL); END;');

  test_util.end_suite;
END;
/
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

-- =========================================================== screen 3 (F11-F21)
CLEAR SCREEN
@tests/header.sql
DECLARE
  v_large  fraud_rules.threshold_value%TYPE;   -- LARGE_AMOUNT threshold (USD)
  v_high   fraud_rules.threshold_value%TYPE;   -- HIGH_AMOUNT factor
  v_day    DATE := DATE '2020-12-31';
BEGIN
  SELECT threshold_value INTO v_large FROM fraud_rules WHERE rule_code = 'LARGE_AMOUNT';
  SELECT threshold_value INTO v_high  FROM fraud_rules WHERE rule_code = 'HIGH_AMOUNT';
  test_util.start_suite('fn_rule_matches  (VALIDATION: does a payment break a rule?)');

  test_util.check_value('F11', 'NORMAL', 'LARGE_AMOUNT: threshold + 0.01',
    'Y', fn_rule_matches('LARGE_AMOUNT', v_large, v_large + 0.01, 50, 'travel', v_day));
  test_util.check_value('F12', 'EDGE', 'LARGE_AMOUNT: exactly the threshold',
    'N', fn_rule_matches('LARGE_AMOUNT', v_large, v_large, 50, 'travel', v_day));
  test_util.check_value('F13', 'NORMAL', 'NIGHT_ONLINE: shopping_net at 02:30',
    'Y', fn_rule_matches('NIGHT_ONLINE', NULL, 20, 50, 'shopping_net', v_day + 150/1440));
  test_util.check_value('F14', 'EDGE', 'NIGHT_ONLINE: shopping_net at 04:59',
    'Y', fn_rule_matches('NIGHT_ONLINE', NULL, 20, 50, 'shopping_net', v_day + 299/1440));
  test_util.check_value('F15', 'EDGE', 'NIGHT_ONLINE: shopping_net at 05:00',
    'N', fn_rule_matches('NIGHT_ONLINE', NULL, 20, 50, 'shopping_net', v_day + 300/1440));
  test_util.check_value('F16', 'EDGE', 'NIGHT_ONLINE: grocery_pos (shop) 02:30',
    'N', fn_rule_matches('NIGHT_ONLINE', NULL, 20, 50, 'grocery_pos', v_day + 150/1440));
  test_util.check_value('F17', 'NORMAL', 'HIGH_AMOUNT: avg 100, factor x 100 + 0.01',
    'Y', fn_rule_matches('HIGH_AMOUNT', v_high, v_high * 100 + 0.01, 100, 'travel', v_day));
  test_util.check_value('F18', 'EDGE', 'HIGH_AMOUNT: exactly factor x average',
    'N', fn_rule_matches('HIGH_AMOUNT', v_high, v_high * 100, 100, 'travel', v_day));
  test_util.check_value('F19', 'EDGE', 'HIGH_AMOUNT: no history (average 0)',
    'N', fn_rule_matches('HIGH_AMOUNT', v_high, 5000, 0, 'travel', v_day));

  test_util.expect_error('F20', 'INVALID', 'rule with no check programmed', -20002,
    'DECLARE v VARCHAR2(1); BEGIN v := fn_rule_matches(''UNKNOWN_RULE'', 1, 10, 10, ''travel'', SYSDATE); END;');
  test_util.expect_error('F21', 'INVALID', 'amount -5', -20007,
    'DECLARE v VARCHAR2(1); BEGIN v := fn_rule_matches(''LARGE_AMOUNT'', 1000, -5, 10, ''travel'', SYSDATE); END;');

  test_util.end_suite;
END;
/
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

-- =========================================================== screen 4 (F22-F27)
CLEAR SCREEN
@tests/header.sql
DECLARE
  v_high     fraud_rules.threshold_value%TYPE;
  v_avg      NUMBER;
  v_new_acct accounts.account_id%TYPE;
  v_zip      accounts.zip_code%TYPE;
BEGIN
  SELECT threshold_value INTO v_high FROM fraud_rules WHERE rule_code = 'HIGH_AMOUNT';
  SELECT ROUND(AVG(amount), 2) INTO v_avg FROM transactions WHERE account_id = 1;
  test_util.start_suite('fn_is_amount_unusual  (VALIDATION: unusual for this card? avg of account 1 = '
                        || v_avg || ', factor ' || v_high || ')');

  test_util.check_value('F22', 'NORMAL', 'account 1, factor x avg + 0.01',
                        'Y', fn_is_amount_unusual(1, v_high * v_avg + 0.01));
  test_util.check_value('F23', 'NORMAL', 'account 1, amount 1.00',
                        'N', fn_is_amount_unusual(1, 1));
  test_util.check_value('F24', 'EDGE', 'account 1, exactly factor x avg',
                        'N', fn_is_amount_unusual(1, v_high * v_avg));

  SELECT zip_code INTO v_zip FROM accounts WHERE account_id = 1;
  INSERT INTO accounts (card_hash, card_last4, gender, birth_year, zip_code)
  VALUES ('feedfeedfeedfeed', '0000', 'F', 2000, v_zip)
  RETURNING account_id INTO v_new_acct;
  test_util.check_value('F25', 'EDGE', 'new account (no history), 5000',
                        'N', fn_is_amount_unusual(v_new_acct, 5000));
  ROLLBACK;

  test_util.expect_error('F26', 'INVALID', 'amount 0', -20007,
    'DECLARE v VARCHAR2(1); BEGIN v := fn_is_amount_unusual(1, 0); END;');
  test_util.expect_error('F27', 'INVALID', 'account 999999 does not exist', -20008,
    'DECLARE v VARCHAR2(1); BEGIN v := fn_is_amount_unusual(999999, 50); END;');

  test_util.end_suite;
END;
/
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

-- =========================================================== screen 5 (F28-F33)
CLEAR SCREEN
@tests/header.sql
DECLARE
  v_acct      accounts.account_id%TYPE;
  v_flag      fraud_flags.flag_id%TYPE;
  v_expected  NUMBER;
  v_before    NUMBER;
  v_after     NUMBER;
  v_old       fraud_flags.flag_status%TYPE;
  v_new_acct  accounts.account_id%TYPE;
  v_zip       accounts.zip_code%TYPE;

  -- the same formula written as plain SQL, to compare with the function
  FUNCTION expected_score (p_acct NUMBER) RETURN NUMBER IS
    v NUMBER;
  BEGIN
    SELECT ROUND(NVL((SELECT SUM(r.risk_weight)
                      FROM   fraud_flags f
                      JOIN   transactions t ON t.transaction_id = f.transaction_id
                      JOIN   fraud_rules  r ON r.rule_id = f.rule_id
                      WHERE  t.account_id = p_acct
                      AND    f.flag_status IN ('OPEN','CONFIRMED')), 0)
                 / (SELECT COUNT(*) FROM transactions WHERE account_id = p_acct), 2)
    INTO v FROM dual;
    RETURN v;
  END;
BEGIN
  test_util.start_suite('fn_account_risk_score  (CALCULATION: risk points per payment)');

  test_util.check_value('F28', 'NORMAL', 'account 1',
                        TO_CHAR(expected_score(1)), TO_CHAR(fn_account_risk_score(1)));

  -- the account of the lowest OPEN flag: dismissing that flag must lower its score
  SELECT MIN(flag_id) INTO v_flag FROM fraud_flags WHERE flag_status = 'OPEN';
  SELECT t.account_id INTO v_acct
  FROM   fraud_flags f JOIN transactions t ON t.transaction_id = f.transaction_id
  WHERE  f.flag_id = v_flag;
  v_before := fn_account_risk_score(v_acct);
  pr_review_flag(v_flag, 'DISMISSED', 'test_keva', v_old);
  v_after  := fn_account_risk_score(v_acct);
  test_util.check_value('F29', 'EDGE', 'acct ' || v_acct || ' after a flag is DISMISSED',
                        TO_CHAR(expected_score(v_acct)), TO_CHAR(v_after));
  test_util.check_value('F30', 'EDGE', 'score went down (' || v_before || ' -> ' || v_after || ')',
                        'LOWER', CASE WHEN v_after < v_before THEN 'LOWER' ELSE 'NOT LOWER' END);
  ROLLBACK;

  SELECT zip_code INTO v_zip FROM accounts WHERE account_id = 1;
  INSERT INTO accounts (card_hash, card_last4, gender, birth_year, zip_code)
  VALUES ('feedfeedfeedfeed', '0000', 'F', 2000, v_zip)
  RETURNING account_id INTO v_new_acct;
  test_util.check_value('F31', 'EDGE', 'new account: 0 payments (ZERO_DIVIDE)',
                        '0', TO_CHAR(fn_account_risk_score(v_new_acct)));
  ROLLBACK;

  test_util.expect_error('F32', 'INVALID', 'account 999999 does not exist', -20008,
    'DECLARE v NUMBER; BEGIN v := fn_account_risk_score(999999); END;');
  test_util.expect_error('F33', 'INVALID', 'account id NULL', -20012,
    'DECLARE v NUMBER; BEGIN v := fn_account_risk_score(NULL); END;');

  test_util.end_suite;
END;
/
PAUSE  Screenshot now (Win+PrtScn), then press Enter ...

ROLLBACK;
SPOOL OFF
