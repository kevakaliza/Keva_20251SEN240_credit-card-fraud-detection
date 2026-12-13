-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase VI
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db   (run as keva_admin)
-- Script     : plsql/triggers/06_security_roles_users.sql
-- Purpose    : Task 6 - access control by LEAST PRIVILEGE with roles.
--
--   Who              Role                 May do
--   keva_admin       owner (DBA)          everything; the only one who can
--                                         run security_pkg (test dates)
--   keva_clerk       fraud_clerk_role     read payments and flags; INSERT /
--   (an employee)                         UPDATE / DELETE payments; UPDATE
--                                         flags - always under the weekday
--                                         and holiday rule of the triggers
--   keva_auditor     fraud_auditor_role   READ the two audit logs and the
--                                         holidays only - no change at all
--
--   * Privileges go to ROLES, users only receive roles: changing what
--     clerks may do is one GRANT/REVOKE on the role.
--   * Nobody but the owner has any privilege on DML_AUDIT_LOG except
--     SELECT for auditors: the log cannot be edited or deleted by users.
--   * No one gets EXECUTE on security_pkg, so no employee can fake a date.
--   * The triggers and packages run with the owner's (definer's) rights,
--     so an employee changes data only through tables granted to the role,
--     and the rule fires for every user, the owner included.
--   Passwords are typed at run time (ACCEPT ... HIDE); a real system would also use
--   strong passwords and a password profile.
-- ============================================================================

-- passwords are typed when the script runs, never stored in the file
SET VERIFY OFF
ACCEPT clerk_password CHAR PROMPT 'Choose a password for KEVA_CLERK: ' HIDE
ACCEPT auditor_password CHAR PROMPT 'Choose a password for KEVA_AUDITOR: ' HIDE
SET ECHO OFF
SET FEEDBACK ON
PROMPT === 06 roles and users

-- Clean start if run again
BEGIN
  FOR u IN (SELECT username FROM all_users WHERE username IN ('KEVA_CLERK', 'KEVA_AUDITOR')) LOOP
    EXECUTE IMMEDIATE 'DROP USER ' || u.username || ' CASCADE';
  END LOOP;
  FOR r IN (SELECT role FROM dba_roles WHERE role IN ('FRAUD_CLERK_ROLE', 'FRAUD_AUDITOR_ROLE')) LOOP
    EXECUTE IMMEDIATE 'DROP ROLE ' || r.role;
  END LOOP;
END;
/

-- ---------------------------------------------------------------------------
-- Roles and their privileges
-- ---------------------------------------------------------------------------
CREATE ROLE fraud_clerk_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON transactions        TO fraud_clerk_role;
GRANT SELECT                         ON seq_transactions    TO fraud_clerk_role;
GRANT SELECT, UPDATE                 ON fraud_flags         TO fraud_clerk_role;
GRANT SELECT                         ON accounts            TO fraud_clerk_role;
GRANT SELECT                         ON merchants           TO fraud_clerk_role;
GRANT SELECT                         ON merchant_categories TO fraud_clerk_role;
GRANT SELECT                         ON fraud_rules         TO fraud_clerk_role;
GRANT SELECT                         ON vw_transaction_details TO fraud_clerk_role;
GRANT SELECT                         ON vw_open_flags       TO fraud_clerk_role;

CREATE ROLE fraud_auditor_role;
GRANT SELECT ON dml_audit_log TO fraud_auditor_role;
GRANT SELECT ON audit_log     TO fraud_auditor_role;
GRANT SELECT ON holidays      TO fraud_auditor_role;

-- ---------------------------------------------------------------------------
-- Users
-- ---------------------------------------------------------------------------
CREATE USER keva_clerk   IDENTIFIED BY "&&clerk_password" DEFAULT TABLESPACE fraud_data QUOTA 0 ON fraud_data;
CREATE USER keva_auditor IDENTIFIED BY "&&auditor_password" DEFAULT TABLESPACE fraud_data QUOTA 0 ON fraud_data;

GRANT CREATE SESSION   TO keva_clerk, keva_auditor;
GRANT fraud_clerk_role   TO keva_clerk;
GRANT fraud_auditor_role TO keva_auditor;

-- ---------------------------------------------------------------------------
-- Who can do what (evidence for the report)
-- ---------------------------------------------------------------------------
COLUMN grantee    FORMAT A20
COLUMN table_name FORMAT A24
COLUMN privileges FORMAT A30
SELECT grantee, table_name,
       LISTAGG(privilege, ', ') WITHIN GROUP (ORDER BY privilege) AS privileges
FROM   user_tab_privs_made
WHERE  grantee IN ('FRAUD_CLERK_ROLE', 'FRAUD_AUDITOR_ROLE')
GROUP  BY grantee, table_name
ORDER  BY grantee, table_name;

COLUMN granted_role FORMAT A20
SELECT grantee, granted_role FROM dba_role_privs
WHERE  grantee IN ('KEVA_CLERK', 'KEVA_AUDITOR') ORDER BY grantee;
