-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase IV
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : database/tests/09_cascade_tests.sql
-- Purpose    : Task 4 - demonstrate the three delete rules by deleting a
--              parent row and showing what happens to its child rows:
--                ON DELETE CASCADE   fk_fraud_flags_transactions -> flags deleted
--                ON DELETE SET NULL  fk_fraud_flags_fraud_rules  -> rule_id set to NULL
--                NO ACTION           fk_transactions_accounts    -> delete rejected
--              and show how a key update is handled without ON UPDATE CASCADE.
--              Every test ends with ROLLBACK, so the real data is not changed.
-- ============================================================================

SET ECHO ON
SET LINESIZE 200
SET FEEDBACK ON
SHOW CON_NAME
SELECT TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS tested_at FROM dual;

-- Pick a transaction that has flags (the one with the most flags)
COLUMN txn NEW_VALUE txn_id
SELECT transaction_id AS txn FROM (
  SELECT transaction_id, COUNT(*) FROM fraud_flags
  GROUP BY transaction_id ORDER BY COUNT(*) DESC, transaction_id)
WHERE ROWNUM = 1;

-- ===========================================================================
-- 1. ON DELETE CASCADE: delete a transaction -> its flags are deleted too
-- ===========================================================================
PROMPT === Before: flags of transaction &txn_id
SELECT flag_id, transaction_id, rule_id, flag_status FROM fraud_flags WHERE transaction_id = &txn_id;

DELETE FROM transactions WHERE transaction_id = &txn_id;

PROMPT === After: the transaction is gone and so are its flags (expect 0 and 0)
SELECT (SELECT COUNT(*) FROM transactions WHERE transaction_id = &txn_id) AS transactions_left,
       (SELECT COUNT(*) FROM fraud_flags  WHERE transaction_id = &txn_id) AS flags_left
FROM dual;
ROLLBACK;

-- ===========================================================================
-- 2. ON DELETE SET NULL: delete a rule -> its flags stay, rule_id becomes NULL
-- ===========================================================================
COLUMN rid NEW_VALUE rule_id
SELECT rule_id AS rid FROM fraud_rules WHERE rule_code = 'LARGE_AMOUNT';

PROMPT === Before: flags raised by rule &rule_id (LARGE_AMOUNT), and flags with no rule
SELECT (SELECT COUNT(*) FROM fraud_flags WHERE rule_id = &rule_id) AS flags_of_rule,
       (SELECT COUNT(*) FROM fraud_flags WHERE rule_id IS NULL)   AS flags_without_rule
FROM dual;

DELETE FROM fraud_rules WHERE rule_id = &rule_id;

PROMPT === After: the rule is gone, its flags are kept with rule_id = NULL
SELECT (SELECT COUNT(*) FROM fraud_rules WHERE rule_id = &rule_id) AS rule_left,
       (SELECT COUNT(*) FROM fraud_flags WHERE rule_id = &rule_id) AS flags_of_rule,
       (SELECT COUNT(*) FROM fraud_flags WHERE rule_id IS NULL)   AS flags_without_rule
FROM dual;
ROLLBACK;

-- ===========================================================================
-- 3. NO ACTION: delete an account that has payments -> rejected (ORA-02292)
-- ===========================================================================
PROMPT === Before: account 1 and its payments
SELECT (SELECT COUNT(*) FROM transactions WHERE account_id = 1) AS payments_of_account_1 FROM dual;

DELETE FROM accounts WHERE account_id = 1;

PROMPT === After: the delete was rejected, account 1 and its payments are still there
SELECT (SELECT COUNT(*) FROM accounts     WHERE account_id = 1) AS account_left,
       (SELECT COUNT(*) FROM transactions WHERE account_id = 1) AS payments_left
FROM dual;
ROLLBACK;

-- ===========================================================================
-- 4. Key updates without ON UPDATE CASCADE
-- Oracle has no ON UPDATE CASCADE, so changing a parent key that has
-- children is rejected (ORA-02292). This design avoids the problem: every
-- parent key is a surrogate number from a sequence that never needs to
-- change. If a key ever had to change, it is done in one transaction:
-- insert the parent with the new key, point the children to it, then
-- delete the old parent.
-- ===========================================================================
PROMPT === Direct key update is rejected -> ORA-02292
UPDATE merchant_categories SET category_id = 999 WHERE category_id = 1;

PROMPT === The safe way: new parent, move the children, delete the old parent
INSERT INTO merchant_categories (category_id, category_code)
SELECT 999, category_code || '_new' FROM merchant_categories WHERE category_id = 1;
UPDATE merchants SET category_id = 999 WHERE category_id = 1;
DELETE FROM merchant_categories WHERE category_id = 1;
SELECT category_id, category_code,
       (SELECT COUNT(*) FROM merchants m WHERE m.category_id = mc.category_id) AS merchants
FROM   merchant_categories mc WHERE category_id IN (1, 999);
ROLLBACK;

PROMPT === After ROLLBACK everything is back as it was
SELECT category_id, category_code FROM merchant_categories WHERE category_id IN (1, 999);

SET ECHO OFF
