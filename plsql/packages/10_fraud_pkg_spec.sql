-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase V
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/packages/10_fraud_pkg_spec.sql   (run order 10)
-- Object     : PACKAGE fraud_pkg (specification = the PUBLIC part)
-- Purpose    : The fraud-detection "service" the card system and the
--              analysts call. Each public procedure is one complete business
--              task, so each one COMMITs when it succeeds and undoes its own
--              work (ROLLBACK TO SAVEPOINT) when it fails:
--                register_transaction  store a new payment and check it
--                review_flags          review several flags, all or nothing
--                run_daily_scan        bulk-check every payment of one day
--                account_risk_band     LOW / MEDIUM / HIGH for an account
--              Helpers that must not be called on their own (validation,
--              reading the active rules, writing audit rows in bulk,
--              building the flag text) are PRIVATE: they exist only in the
--              package body, see 11_fraud_pkg_body.sql.
-- ============================================================================

PROMPT === 10 fraud_pkg (spec)

CREATE OR REPLACE PACKAGE fraud_pkg AS

  -- Store a new payment and run every active rule on it.
  --   p_transaction_id OUT : id given to the new payment
  --   p_flags_raised   OUT : how many flags the rules raised (0 = clean)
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
  );

  -- Review a list of flags with one decision. If any flag fails, none of
  -- them is changed.  Call with: sys.odcinumberlist(101, 102, 103)
  PROCEDURE review_flags (
    p_flag_ids       IN  sys.odcinumberlist,
    p_new_status     IN  fraud_flags.flag_status%TYPE,
    p_reviewed_by    IN  fraud_flags.reviewed_by%TYPE,
    p_reviewed_count OUT PLS_INTEGER
  );

  -- Check every payment of one day against the active rules, in bulk
  -- (explicit cursor + BULK COLLECT ... LIMIT + FORALL).
  PROCEDURE run_daily_scan (
    p_scan_day     IN  DATE,
    p_flags_raised OUT PLS_INTEGER
  );

  -- LOW / MEDIUM / HIGH from fn_account_risk_score and the band limits in
  -- fraud_const_pkg.
  FUNCTION account_risk_band (
    p_account_id IN accounts.account_id%TYPE
  ) RETURN VARCHAR2;

END fraud_pkg;
/
SHOW ERRORS PACKAGE fraud_pkg
