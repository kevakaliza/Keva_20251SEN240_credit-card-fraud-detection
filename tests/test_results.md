<!--
INSY 8311 - Database Development with PL/SQL | Capstone Phase V
Student    : Nyirishema Kaliza Keva
Student ID : 20251SEN240
Group      : Tuesday (tue)
Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-->

# Phase V test results

**PDB:** `tue_20251sen240_keva_fraud_db` | **User:** `keva_admin`

Every test prints one line: `ID | TYPE | TEST CASE | EXPECTED | ACTUAL | PASS/FAIL`. For an invalid input, the next line shows the error message the user sees. The full output of each run is spooled to `tests/results/`, and the screenshots are in `screenshots/p5_*.png`.

| Script | Subprograms | Tests | Normal | Edge | Invalid | Passed | Log | Screenshots |
|--------|-------------|-------|--------|------|---------|--------|-----|-------------|
| 01_compile_check.sql | all objects | compile | – | – | – | 11 of 11 VALID, 0 errors | results/01_compile_check.log | p5_01_compile_1-2 |
| 02_test_functions.sql | 5 functions | F01–F33 | 9 | 14 | 10 | 33 of 33 | results/02_test_functions.log | p5_02_functions_1-5 |
| 03_test_procedures.sql | 3 procedures | P01–P25 | 3 | 8 | 14 | 25 of 25 | results/03_test_procedures.log | p5_03_procedures_1-3 |
| 04_test_package.sql | fraud_pkg | K01–K27 | 6 | 7 | 14 | 27 of 27 | results/04_test_package.log | p5_04_package_1-3 |
| 05_test_rollback.sql | transactions | R01–R11 | 1 | 8 | 2 | 11 of 11, fingerprint PASS | results/05_test_rollback.log | p5_05_rollback_1-3 |

**Total: 96 tests (19 normal, 37 edge, 40 invalid), 96 passed, 0 failed**, run on 2026-12-10.

Every invalid test also prints the message the user would see. For example, `ORA-20002: Fraud rule NO_SUCH_RULE does not exist.` or `ORA-20006: Batch stopped at item 3 of 3; no flag in the batch was changed.`

The rollback tests (R01–R11) prove that a transaction failing part-way leaves the data unchanged. The fingerprint (counts of payments, flags, open flags, audit rows, accounts, and the sum of rule thresholds) is identical before and after the script.
