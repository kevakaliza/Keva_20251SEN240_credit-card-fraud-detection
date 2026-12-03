-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase IV
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : database/tests/08_constraint_tests.sql
-- Purpose    : Task 3 - prove each constraint type works: every statement
--              below is meant to be REJECTED, and the Oracle error message
--              is the evidence. The DEFAULT test is the only one that
--              succeeds (it shows the default value being filled in).
--              Everything is rolled back at the end, so no data changes.
-- ============================================================================

SET ECHO ON
SET LINESIZE 200
SET FEEDBACK ON
SHOW CON_NAME
SHOW USER
SELECT TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS tested_at FROM dual;

PROMPT
PROMPT === 1. PRIMARY KEY: category_id 1 already exists -> ORA-00001 (PK_MERCHANT_CATEGORIES)
INSERT INTO merchant_categories (category_id, category_code) VALUES (1, 'test_category');

PROMPT
PROMPT === 2. UNIQUE: category code grocery_pos already exists -> ORA-00001 (UQ_MERCHANT_CATEGORIES_CODE)
INSERT INTO merchant_categories (category_code) VALUES ('grocery_pos');

PROMPT
PROMPT === 3. NOT NULL: a city must have a name -> ORA-01400 (CITY_NAME)
INSERT INTO cities (city_name, state_code) VALUES (NULL, 'NY');

PROMPT
PROMPT === 4. FOREIGN KEY: account 999999 does not exist -> ORA-02291 (FK_TRANSACTIONS_ACCOUNTS)
INSERT INTO transactions (trans_num, account_id, merchant_id, trans_datetime, amount)
VALUES ('0123456789abcdef0123456789abcdef', 999999, 1, SYSDATE, 25);

PROMPT
PROMPT === 5a. CHECK: an amount must be greater than 0 -> ORA-02290 (CK_TRANSACTIONS_AMOUNT)
UPDATE transactions SET amount = -5 WHERE transaction_id = 1;

PROMPT
PROMPT === 5b. CHECK: gender must be F or M -> ORA-02290 (CK_ACCOUNTS_GENDER)
UPDATE accounts SET gender = 'X' WHERE account_id = 1;

PROMPT
PROMPT === 5c. CHECK: flag status must be OPEN, CONFIRMED or DISMISSED -> ORA-02290 (CK_FRAUD_FLAGS_FLAG_STATUS)
UPDATE fraud_flags SET flag_status = 'MAYBE' WHERE flag_id = (SELECT MIN(flag_id) FROM fraud_flags);

PROMPT
PROMPT === 5d. CHECK: a flag cannot be reviewed before it was raised -> ORA-02290 (CK_FRAUD_FLAGS_REVIEWED_AT)
UPDATE fraud_flags SET reviewed_at = flagged_at - 1, reviewed_by = 'KEVA_ADMIN'
WHERE  flag_id = (SELECT MIN(flag_id) FROM fraud_flags);

PROMPT
PROMPT === 6. DEFAULT: insert a rule without rule_id and is_active -> accepted, defaults filled in
INSERT INTO fraud_rules (rule_code, rule_name, risk_weight) VALUES ('TEST_RULE', 'Test rule', 5);
COLUMN rule_code FORMAT A12
SELECT rule_id, rule_code, is_active FROM fraud_rules WHERE rule_code = 'TEST_RULE';

PROMPT
PROMPT === 7. READ ONLY view: no update through vw_transaction_details -> ORA-42399
UPDATE vw_transaction_details SET amount = 1 WHERE transaction_id = 1;

PROMPT
PROMPT === 8. CHECK OPTION view: a flag cannot be closed through vw_open_flags -> ORA-01402
UPDATE vw_open_flags SET flag_status = 'CONFIRMED' WHERE flag_id = (SELECT MIN(flag_id) FROM vw_open_flags);

ROLLBACK;

PROMPT
PROMPT === After ROLLBACK: the test rule is gone and the data is unchanged
SELECT COUNT(*) AS test_rules_left FROM fraud_rules WHERE rule_code = 'TEST_RULE';

SET ECHO OFF
