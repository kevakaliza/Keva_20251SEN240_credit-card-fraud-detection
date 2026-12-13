-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase III
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db
-- Oracle     : 21c Express Edition (local installation, CDB = XE)
-- Script     : 05_verify.sql
-- Run as     : keva_admin, connected to the PDB:
--                sqlplus keva_admin/<your_password>@localhost:1521/tue_20251sen240_keva_fraud_db
--              Start SQL*Plus from the repository root so the spool file lands
--              in screenshots/.
-- Purpose    : Task 6 - verify the PDB, the user, the tablespaces and the
--              archive log mode, and spool the output as evidence.
-- ============================================================================

SET LINESIZE 200
SET PAGESIZE 100
SET FEEDBACK ON
SPOOL screenshots/05_verify_output.txt

PROMPT ===== Session: who, where, when =====
SHOW CON_NAME
SHOW USER
SELECT TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS verified_at FROM dual;

PROMPT
PROMPT ===== 1. The PDB exists and is open =====
COLUMN name      FORMAT A35
COLUMN open_mode FORMAT A12
SELECT con_id, name, open_mode,
       TO_CHAR(open_time, 'YYYY-MM-DD HH24:MI:SS') AS opened_at
FROM   v$pdbs;

PROMPT
PROMPT ===== 2. Admin user: default and temporary tablespaces, and quotas =====
COLUMN username             FORMAT A15
COLUMN default_tablespace   FORMAT A20
COLUMN temporary_tablespace FORMAT A20
SELECT username, default_tablespace, temporary_tablespace, account_status
FROM   dba_users
WHERE  username = 'KEVA_ADMIN';

COLUMN tablespace_name FORMAT A15
COLUMN quota           FORMAT A12
SELECT tablespace_name,
       CASE WHEN max_bytes = -1 THEN 'UNLIMITED'
            ELSE TO_CHAR(max_bytes / 1024 / 1024) || ' MB' END AS quota
FROM   dba_ts_quotas
WHERE  username = 'KEVA_ADMIN'
ORDER  BY tablespace_name;

COLUMN granted_role FORMAT A15
SELECT granted_role FROM dba_role_privs WHERE grantee = 'KEVA_ADMIN';

PROMPT
PROMPT ===== 3. Tablespaces: size, autoextend, increment and maximum size =====
COLUMN file_name       FORMAT A60
SELECT f.tablespace_name,
       ROUND(f.bytes / 1024 / 1024)                     AS size_mb,
       f.autoextensible,
       ROUND(f.increment_by * t.block_size / 1024 / 1024) AS next_mb,
       ROUND(f.maxbytes / 1024 / 1024)                  AS max_mb,
       t.contents
FROM   dba_data_files f
JOIN   dba_tablespaces t ON t.tablespace_name = f.tablespace_name
WHERE  f.tablespace_name IN ('FRAUD_DATA', 'FRAUD_IDX')
UNION ALL
SELECT f.tablespace_name,
       ROUND(f.bytes / 1024 / 1024),
       f.autoextensible,
       ROUND(f.increment_by * t.block_size / 1024 / 1024),
       ROUND(f.maxbytes / 1024 / 1024),
       t.contents
FROM   dba_temp_files f
JOIN   dba_tablespaces t ON t.tablespace_name = f.tablespace_name
WHERE  f.tablespace_name = 'FRAUD_TEMP'
ORDER  BY 1;

PROMPT
PROMPT ===== 4. Archive log mode of the database (CDB-wide setting) =====
SELECT name AS cdb_name, log_mode FROM v$database;

SPOOL OFF
