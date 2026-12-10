-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase VI
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/triggers/04_simple_triggers.sql
-- Purpose    : Task 3 - SIMPLE triggers on the six smaller protected tables.
--              Each is a statement-level BEFORE INSERT OR UPDATE OR DELETE
--              trigger: it fires once per statement, before any row is
--              changed, and asks security_pkg.check_dml for a decision.
--                DENIED  -> the attempt is logged, the statement fails
--                ALLOWED -> the attempt is logged, the statement runs
--              These tables change rarely and in small numbers, so a
--              statement-level check is enough: no row count is needed.
--              The two big, busy tables (TRANSACTIONS, FRAUD_FLAGS) get a
--              compound trigger instead: see 05_compound_triggers.sql.
-- ============================================================================

PROMPT === 04 simple triggers (6 tables)

CREATE OR REPLACE TRIGGER trg_cities_dml_rule
BEFORE INSERT OR UPDATE OR DELETE ON cities
BEGIN
  security_pkg.check_dml('CITIES',
    CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
END trg_cities_dml_rule;
/
SHOW ERRORS TRIGGER trg_cities_dml_rule

CREATE OR REPLACE TRIGGER trg_zip_codes_dml_rule
BEFORE INSERT OR UPDATE OR DELETE ON zip_codes
BEGIN
  security_pkg.check_dml('ZIP_CODES',
    CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
END trg_zip_codes_dml_rule;
/
SHOW ERRORS TRIGGER trg_zip_codes_dml_rule

CREATE OR REPLACE TRIGGER trg_accounts_dml_rule
BEFORE INSERT OR UPDATE OR DELETE ON accounts
BEGIN
  security_pkg.check_dml('ACCOUNTS',
    CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
END trg_accounts_dml_rule;
/
SHOW ERRORS TRIGGER trg_accounts_dml_rule

CREATE OR REPLACE TRIGGER trg_merchant_categories_dml_rule
BEFORE INSERT OR UPDATE OR DELETE ON merchant_categories
BEGIN
  security_pkg.check_dml('MERCHANT_CATEGORIES',
    CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
END trg_merchant_categories_dml_rule;
/
SHOW ERRORS TRIGGER trg_merchant_categories_dml_rule

CREATE OR REPLACE TRIGGER trg_merchants_dml_rule
BEFORE INSERT OR UPDATE OR DELETE ON merchants
BEGIN
  security_pkg.check_dml('MERCHANTS',
    CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
END trg_merchants_dml_rule;
/
SHOW ERRORS TRIGGER trg_merchants_dml_rule

CREATE OR REPLACE TRIGGER trg_fraud_rules_dml_rule
BEFORE INSERT OR UPDATE OR DELETE ON fraud_rules
BEGIN
  security_pkg.check_dml('FRAUD_RULES',
    CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END);
END trg_fraud_rules_dml_rule;
/
SHOW ERRORS TRIGGER trg_fraud_rules_dml_rule
