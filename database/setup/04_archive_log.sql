-- ============================================================================
-- INSY 8311 - Database Development with PL/SQL | Capstone Phase III
-- Student    : Nyirishema Kaliza Keva
-- Student ID : 20251SEN240
-- Group      : Tuesday (tue)
-- Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-- PDB        : tue_20251sen240_keva_fraud_db
-- Oracle     : 21c Express Edition (local installation, CDB = XE)
-- Script     : 04_archive_log.sql
-- Run as     : SYS AS SYSDBA, connected to the CDB root, in SQL*Plus
-- Purpose    : Task 4 - show the archive log mode, explain its CDB scope and
--              enable ARCHIVELOG mode (LOCAL INSTALLATION ONLY).
-- ============================================================================
--
-- WHY ARCHIVE LOGGING CANNOT BE ENABLED FOR A SINGLE PDB
-- All PDBs in a CDB share one set of online redo logs, one control file and
-- one instance. Archiving copies those shared redo logs, so it is a property of
-- the whole CDB, recorded in the CDB's control file, not of any one PDB.
-- Changing it requires mounting the CDB, which closes every PDB at once, so the
-- mode is always the same for all PDBs: ALTER DATABASE ARCHIVELOG is refused
-- inside a PDB.
--
-- WARNING: run Part 2 ONLY on your own laptop. It restarts the whole database.
-- Never change the archive log mode on the shared lab server.
-- ============================================================================

SET ECHO ON
SET LINESIZE 200

SHOW CON_NAME
SELECT TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS run_time FROM dual;

-- ---------------------------------------------------------------------------
-- Part 1: show the current archive log mode.
-- ---------------------------------------------------------------------------
ARCHIVE LOG LIST
SELECT name, log_mode FROM v$database;

-- ---------------------------------------------------------------------------
-- Part 2 (local installation only): enable ARCHIVELOG mode.
-- The CDB must be shut down and mounted (not open) to change the mode.
-- ---------------------------------------------------------------------------
SHUTDOWN IMMEDIATE
STARTUP MOUNT
ALTER DATABASE ARCHIVELOG;
ALTER DATABASE OPEN;

-- PDBs with a saved state reopen automatically; this makes sure all are open.
ALTER PLUGGABLE DATABASE ALL OPEN;

-- ---------------------------------------------------------------------------
-- Part 3: confirm the new mode.
-- ---------------------------------------------------------------------------
ARCHIVE LOG LIST
SELECT name, log_mode FROM v$database;
COLUMN name FORMAT A35
SELECT name, open_mode FROM v$pdbs ORDER BY con_id;

-- To switch back later (same steps):
--   SHUTDOWN IMMEDIATE; STARTUP MOUNT; ALTER DATABASE NOARCHIVELOG; ALTER DATABASE OPEN;

SET ECHO OFF
