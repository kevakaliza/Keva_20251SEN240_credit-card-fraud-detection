# Phase IV: Tables, Data Loading and Validation

**PDB:** `tue_20251sen240_keva_fraud_db` · **Run as:** `keva_admin` / `keva`
**Start SQL*Plus from the repository root** (the load uses the relative path `data/raw/fraudTest.csv`):

```
cd %USERPROFILE%\Documents\Keva_20251SEN240_credit-card-fraud-detection
sqlplus keva_admin/<your_password>@localhost:1521/tue_20251sen240_keva_fraud_db
```

## Run order

The indexes (03) and views (04) are run **after** the data is loaded, so the execution plans in 03 compare real reads on 555,719 rows.

| Step | Script | Task | Screenshot |
|---|---|---|---|
| 1 | `@database/ddl/01_create_tables.sql` | 3: tables in FRAUD_DATA | `p4_01_tables.png` |
| 2 | `@database/ddl/02_constraints.sql` | 3, 4: named constraints, delete rules, status list | `p4_02_constraints_1.png` … |
| 3 | `@database/dml/05_staging_load.sql` | 7: SQL*Loader into the text staging table | `p4_05_staging.png` |
| 4 | `@database/dml/06_clean.sql` | 8: cleaning steps and row counts | `p4_06_clean.png` |
| 5 | `@database/dml/07_load_tables.sql` | 9: parents first, then children | `p4_07_load.png` |
| 6 | `@database/ddl/03_indexes.sql` | 5: indexes and the plan before and after | `p4_03_plan_before.png`, `p4_03_plan_after.png` |
| 7 | `@database/ddl/04_views.sql` | 6: four views and their results | `p4_04_views_1.png` … |
| 8 | `@database/tests/08_constraint_tests.sql` | 3: one rejected statement per constraint type | `p4_08_tests_1.png` … |
| 9 | `@database/tests/09_cascade_tests.sql` | 4: CASCADE, SET NULL, NO ACTION, key update | `p4_09_cascade_1.png` … |
| 10 | `@database/tests/10_validation.sql` | 10: counts, orphans, constraint status (also spooled to `screenshots/10_validation_output.txt`) | `p4_10_validation_1.png` … |
| 11 | `@queries/test_queries.sql` | 10: joins, GROUP BY, subqueries, views | `p4_queries_1.png` … |

Each script starts with `SHOW CON_NAME`, so every screenshot shows the PDB name. Take full-screen screenshots (**Windows key + Print Screen**) so the date and time show, and save them in `screenshots/`.

## Files

| Folder | Files |
|---|---|
| `database/ddl/` | `01_create_tables.sql`, `02_constraints.sql`, `03_indexes.sql`, `04_views.sql` |
| `database/dml/` | `05_staging_load.sql`, `05_staging_load.ctl` (SQL*Loader control file), `06_clean.sql`, `07_load_tables.sql`; SQL*Loader writes its log to `database/dml/logs/` |
| `database/tests/` | `08_constraint_tests.sql`, `09_cascade_tests.sql`, `10_validation.sql` |
| `queries/` | `test_queries.sql` |
| `docs/design/` | `erd.png` + `erd.dot` (source), `data_dictionary.md` |
