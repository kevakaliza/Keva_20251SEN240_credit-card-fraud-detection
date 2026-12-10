-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase VI
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/triggers/05_compound_triggers.sql
-- Purpose    : Task 3 - COMPOUND triggers on the two big, busy tables
--              TRANSACTIONS (555,719 rows) and FRAUD_FLAGS (22,940 rows).
--              One compound trigger has three timing points that share
--              the same variables for the life of ONE statement:
--                BEFORE STATEMENT  decide once: DENIED -> log + raise error,
--                                  so no row is touched
--                AFTER EACH ROW    count the rows actually changed
--                AFTER STATEMENT   log ONE 'ALLOWED' row with that count
-- Why not simple triggers only:
--              * a row-level trigger would check the rule and write an
--                audit row for EVERY row: one UPDATE of 10,000 payments ->
--                10,000 identical log rows and 10,000 checks;
--              * a statement-level trigger cannot see the rows, so it
--                cannot record how many were changed;
--              * joining a statement trigger and a row trigger needs package
--                variables, which keep their value after a failed statement
--                and must be reset by hand. In a compound trigger the
--                variables start fresh for every statement.
--              A DELETE on TRANSACTIONS cascades to FRAUD_FLAGS (ON DELETE
--              CASCADE), so both triggers fire and both deletes are logged.
-- ============================================================================

PROMPT === 05 compound triggers (TRANSACTIONS, FRAUD_FLAGS)

CREATE OR REPLACE TRIGGER trg_transactions_dml_rule
FOR INSERT OR UPDATE OR DELETE ON transactions
COMPOUND TRIGGER

  v_operation  dml_audit_log.operation%TYPE;
  v_rows       PLS_INTEGER := 0;

  BEFORE STATEMENT IS
  BEGIN
    v_operation := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
    v_rows      := 0;
    -- DENIED: logged and raised here, before any row changes
    security_pkg.check_dml('TRANSACTIONS', v_operation, p_log_allowed => FALSE);
  END BEFORE STATEMENT;

  AFTER EACH ROW IS
  BEGIN
    v_rows := v_rows + 1;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    security_pkg.log_attempt('TRANSACTIONS', v_operation, 'ALLOWED',
      'Weekend, not a public holiday: '
      || TO_CHAR(security_pkg.effective_date, 'fmDay DD Month YYYY', 'NLS_DATE_LANGUAGE=AMERICAN'),
      v_rows);
  END AFTER STATEMENT;

END trg_transactions_dml_rule;
/
SHOW ERRORS TRIGGER trg_transactions_dml_rule

CREATE OR REPLACE TRIGGER trg_fraud_flags_dml_rule
FOR INSERT OR UPDATE OR DELETE ON fraud_flags
COMPOUND TRIGGER

  v_operation  dml_audit_log.operation%TYPE;
  v_rows       PLS_INTEGER := 0;

  BEFORE STATEMENT IS
  BEGIN
    v_operation := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
    v_rows      := 0;
    -- DENIED: logged and raised here, before any row changes
    security_pkg.check_dml('FRAUD_FLAGS', v_operation, p_log_allowed => FALSE);
  END BEFORE STATEMENT;

  AFTER EACH ROW IS
  BEGIN
    v_rows := v_rows + 1;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
  BEGIN
    security_pkg.log_attempt('FRAUD_FLAGS', v_operation, 'ALLOWED',
      'Weekend, not a public holiday: '
      || TO_CHAR(security_pkg.effective_date, 'fmDay DD Month YYYY', 'NLS_DATE_LANGUAGE=AMERICAN'),
      v_rows);
  END AFTER STATEMENT;

END trg_fraud_flags_dml_rule;
/
SHOW ERRORS TRIGGER trg_fraud_flags_dml_rule
