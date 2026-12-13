# Phase III: Database (PDB) Creation

**PDB:** `tue_20251sen240_keva_fraud_db` · **Admin user:** `keva_admin` · **EM Express:** https://localhost:5540/em
**Oracle:** 21c Express Edition, local installation (CDB = `XE`)

## Run order

Open a Command Prompt **in the repository root**, then run:

| Step | Connect as | Command | Covers |
|---|---|---|---|
| 1 | SYS | `sqlplus / as sysdba` then `@database/setup/01_create_pdb.sql` | Task 1 (PDB, open, save state) and Task 5 (EM port) |
| 2 | SYS | `@database/setup/02_create_user.sql` | Task 2 (keva_admin + DBA, connection test) |
| 3 | SYS | `exit`, then `sqlplus / as sysdba` and `@database/setup/03_tablespaces.sql` | Task 3 (tablespaces, defaults, quotas) |
| 4 | SYS | `@database/setup/04_archive_log.sql` | Task 4 (archive log mode). **Local laptop only: restarts the database.** |
| 5 | keva_admin | `exit`, then `sqlplus keva_admin/<your_password>@localhost:1521/tue_20251sen240_keva_fraud_db` and `@database/setup/05_verify.sql` | Task 6 (verification, spooled to `screenshots/05_verify_output.txt`) |

Script 02 ends connected as keva_admin, which is why step 3 reconnects as SYS.

## Screenshots to take (save in `screenshots/`)

| File | Shows |
|---|---|
| `01_pdb_created.png` | Output of 01: PDB `READ WRITE` and saved state `OPEN` |
| `02_admin_connection.png` | Output of 02: `CON_NAME` = the PDB, `USER` = KEVA_ADMIN, date and time |
| `03_tablespaces.png` | Output of 03: tablespaces created, keva_admin defaults |
| `04_archive_log.png` | Output of 04: archive log mode before and after |
| `05_verify.png` | Output of 05 (plus the spooled text file) |
| `em_login.png`, `em_home.png`, `em_tablespaces.png` | EM Express: PDB name, username, tablespaces page |

Keep the Windows clock visible in each screenshot (bottom-right corner) so the date and time show.
