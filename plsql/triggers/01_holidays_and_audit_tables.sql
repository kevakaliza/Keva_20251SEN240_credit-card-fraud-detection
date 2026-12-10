-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase VI
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/triggers/01_holidays_and_audit_tables.sql
-- Purpose    : Task 1 - the two tables the rule needs:
--                HOLIDAYS       public holidays (one row per date)
--                DML_AUDIT_LOG  every INSERT/UPDATE/DELETE attempt on a
--                               protected table: user, date and time,
--                               table, operation, result ALLOWED/DENIED
--              (AUDIT_LOG from Phase IV stays: it is the history of fraud
--              flags. DML_AUDIT_LOG is the security log of this phase.)
--              Holidays are stored as full dates (not day-month), so a
--              holiday in January belongs to its own year and the year
--              change needs no special code.
-- ============================================================================

SET ECHO OFF
SET FEEDBACK ON
PROMPT === 01 HOLIDAYS and DML_AUDIT_LOG

BEGIN
  FOR t IN (SELECT table_name FROM user_tables
            WHERE table_name IN ('HOLIDAYS', 'DML_AUDIT_LOG')) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' PURGE';
  END LOOP;
  FOR s IN (SELECT sequence_name FROM user_sequences
            WHERE sequence_name IN ('SEQ_HOLIDAYS', 'SEQ_DML_AUDIT_LOG')) LOOP
    EXECUTE IMMEDIATE 'DROP SEQUENCE ' || s.sequence_name;
  END LOOP;
END;
/

CREATE SEQUENCE seq_holidays      START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE seq_dml_audit_log START WITH 1 INCREMENT BY 1 NOCACHE;

-- ---------------------------------------------------------------------------
-- HOLIDAYS
-- ---------------------------------------------------------------------------
CREATE TABLE holidays (
  holiday_id    NUMBER(6)          DEFAULT seq_holidays.NEXTVAL,
  holiday_date  DATE               CONSTRAINT nn_holidays_holiday_date NOT NULL,
  holiday_name  VARCHAR2(60 CHAR)  CONSTRAINT nn_holidays_holiday_name NOT NULL,
  CONSTRAINT pk_holidays              PRIMARY KEY (holiday_id) USING INDEX TABLESPACE fraud_idx,
  CONSTRAINT uq_holidays_holiday_date UNIQUE (holiday_date)    USING INDEX TABLESPACE fraud_idx,
  -- a holiday is a whole day: no time part
  CONSTRAINT ck_holidays_holiday_date CHECK (holiday_date = TRUNC(holiday_date))
) TABLESPACE fraud_data;

-- ---------------------------------------------------------------------------
-- DML_AUDIT_LOG
--   effective_date = the date the rule was judged on (today, or the test
--   date when a test simulates another day: is_simulated = 'Y')
--   rows_affected  = rows changed by an ALLOWED statement (compound
--   triggers count them); NULL for DENIED attempts and simple triggers
-- ---------------------------------------------------------------------------
CREATE TABLE dml_audit_log (
  audit_id        NUMBER(12)          DEFAULT seq_dml_audit_log.NEXTVAL,
  db_user         VARCHAR2(128)       CONSTRAINT nn_dml_audit_log_db_user      NOT NULL,
  os_user         VARCHAR2(128),
  client_host     VARCHAR2(128),
  attempted_at    TIMESTAMP           DEFAULT SYSTIMESTAMP
                                      CONSTRAINT nn_dml_audit_log_attempted_at NOT NULL,
  effective_date  DATE                CONSTRAINT nn_dml_audit_log_effective_date NOT NULL,
  is_simulated    CHAR(1)             DEFAULT 'N'
                                      CONSTRAINT nn_dml_audit_log_is_simulated NOT NULL,
  table_name      VARCHAR2(30)        CONSTRAINT nn_dml_audit_log_table_name   NOT NULL,
  operation       VARCHAR2(6)         CONSTRAINT nn_dml_audit_log_operation    NOT NULL,
  result          VARCHAR2(7)         CONSTRAINT nn_dml_audit_log_result       NOT NULL,
  reason          VARCHAR2(300 CHAR),
  rows_affected   NUMBER(10),
  CONSTRAINT pk_dml_audit_log              PRIMARY KEY (audit_id) USING INDEX TABLESPACE fraud_idx,
  CONSTRAINT ck_dml_audit_log_operation    CHECK (operation IN ('INSERT', 'UPDATE', 'DELETE')),
  CONSTRAINT ck_dml_audit_log_result       CHECK (result IN ('ALLOWED', 'DENIED')),
  CONSTRAINT ck_dml_audit_log_is_simulated CHECK (is_simulated IN ('Y', 'N'))
) TABLESPACE fraud_data;

CREATE INDEX idx_dml_audit_log_attempted_at ON dml_audit_log (attempted_at) TABLESPACE fraud_idx;
CREATE INDEX idx_dml_audit_log_db_user      ON dml_audit_log (db_user)      TABLESPACE fraud_idx;

-- ---------------------------------------------------------------------------
-- Rwanda public holidays from December 2026 to February 2027.
-- 2027-02-01 lies outside the "upcoming month" of a December date: it is
-- there to test the window (see fn_upcoming_holiday_count).
-- ---------------------------------------------------------------------------
INSERT INTO holidays (holiday_date, holiday_name) VALUES (DATE '2026-12-25', 'Christmas Day');
INSERT INTO holidays (holiday_date, holiday_name) VALUES (DATE '2026-12-26', 'Boxing Day');
INSERT INTO holidays (holiday_date, holiday_name) VALUES (DATE '2027-01-01', 'New Year''s Day');
INSERT INTO holidays (holiday_date, holiday_name) VALUES (DATE '2027-01-02', 'Day after New Year''s Day');
INSERT INTO holidays (holiday_date, holiday_name) VALUES (DATE '2027-02-01', 'National Heroes'' Day');
COMMIT;

COLUMN holiday_name FORMAT A28
SELECT holiday_id, TO_CHAR(holiday_date, 'YYYY-MM-DD Dy', 'NLS_DATE_LANGUAGE=AMERICAN') AS holiday_date,
       holiday_name
FROM   holidays ORDER BY holiday_date;
