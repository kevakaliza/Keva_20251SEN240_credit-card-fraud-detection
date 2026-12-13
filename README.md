# Credit Card Fraud Detection Rules with Oracle PL/SQL

| | |
|---|---|
| **Student** | Nyirishema Kaliza Keva |
| **Student ID** | 20251SEN240 |
| **Group** | Tuesday (tue) |
| **Course** | INSY 8311, Database Development with PL/SQL (AUCA) |
| **Instructor** | Eric Maniraguha |
| **PDB** | `tue_20251sen240_keva_fraud_db` |
| **Repository** | https://github.com/kevakaliza/Keva_20251SEN240_credit-card-fraud-detection |

An Oracle database that stores card payments, checks every payment against fraud rules written in PL/SQL, lets analysts confirm or dismiss the flags, blocks changes on weekdays and public holidays, and records every attempt in an audit log. A live Streamlit dashboard shows the results and calls the same PL/SQL.

---

## 1. Problem and objectives

**Problem.** Card fraud costs cardholders, banks and payment providers a lot of money. In the EU/EEA alone it reached about EUR 1.3 billion in 2024 (European Banking Authority & European Central Bank, 2025). Fraud is rare compared with honest payments (0.39% of the payments in this project), so it is easy to miss. Checking every payment by hand is too slow, and fraud patterns change as criminals adapt (Bolton & Hand, 2002). Banks need rules that flag suspicious payments automatically, a clear way for analysts to review the flags, and a record of who changed what.

**Main objective.** Build an Oracle database that flags unusual card payments with rules enforced in PL/SQL, and audits every change.

**Specific objectives.**
1. Store the payments, card accounts, merchants and fraud flags in 3NF tables with named constraints.
2. Flag payments that break a rule (amount far above the account's average, very large amount, online at night) using functions, procedures and a package.
3. Give every card account a risk score and a LOW / MEDIUM / HIGH band.
4. Analyse the results with window functions (ranking, running loss, rule precision).
5. Allow changes only on weekends that are not public holidays, and log every attempt, allowed or denied.
6. Show the results in a live dashboard that cannot get round the PL/SQL rules.

## 2. Data source

| Item | Value |
|---|---|
| Dataset | Credit Card Transactions Fraud Detection Dataset (Sparkov simulation), Kaggle user `kartik2112` |
| Link | https://www.kaggle.com/datasets/kartik2112/fraud-detection |
| Licence | CC0: Public Domain |
| File used | `data/raw/fraudTest.csv` (stored with Git LFS, unchanged) |
| Size | 143.4 MB · 555,719 rows · 23 columns · payments from 21 June to 31 December 2020 |
| Fraud rows | 2,145 (0.39%) |
| Details and quality report | [data/dataset_card.md](data/dataset_card.md) |

The data is simulated, so no real person is included. Names, streets and jobs are not loaded. The card number is replaced by a hash and its last four digits. The first plan, the ULB dataset, was dropped because its columns are anonymised (V1–V28) and have no card or merchant, so they cannot be split into related tables.

## 3. Business process (Phase I)

| Item | Value |
|---|---|
| Modeling tool | draw.io (diagrams.net), BPMN swimlane diagram |
| Diagram | [docs/business_process/keva.drawio.pdf](docs/business_process/keva.drawio.pdf) |
| Published link | [Open the diagram in draw.io](https://viewer.diagrams.net/?highlight=0000ff&nav=1&title=keva.drawio#Uhttps%3A%2F%2Fraw.githubusercontent.com%2Fkevakaliza%2FKeva_20251SEN240_credit-card-fraud-detection%2Fmain%2Fdocs%2Fbusiness_process%2Fkeva.drawio) |
| Source file | [docs/business_process/keva.drawio](docs/business_process/keva.drawio) |
| Explanation | [docs/business_process/business_process_explanation.md](docs/business_process/business_process_explanation.md) |

Lanes: cardholder, merchant, payment processor, bank, fraud detection system and fraud analyst. The system receives the payment, reads the account history, applies the rules and either records the payment as normal or raises a flag. The analyst then confirms or dismisses the flag.

## 4. Database design (Phase II)

![ERD](docs/design/erd.png)

| Document | File |
|---|---|
| Normalization UNF → 1NF → 2NF → 3NF | [docs/design/normalization.md](docs/design/normalization.md) |
| ERD (crow's foot) | [docs/design/erd.png](docs/design/erd.png) |
| Data dictionary | [docs/design/data_dictionary.md](docs/design/data_dictionary.md) |

Nine 3NF tables: `CITIES`, `ZIP_CODES`, `ACCOUNTS`, `MERCHANT_CATEGORIES`, `MERCHANTS`, `TRANSACTIONS`, `FRAUD_RULES`, `FRAUD_FLAGS` and `AUDIT_LOG`. Phase VI adds `HOLIDAYS` and `DML_AUDIT_LOG`.

## 5. How to run

Open **cmd**, go to the repository folder and start SQL*Plus from there. Every script uses paths from the repository root. Passwords are never stored in the scripts: a script that needs one asks for it with a hidden prompt.

```
cd C:\Users\Keva\Documents\Keva_20251SEN240_credit-card-fraud-detection
```

**Phase III: PDB, user, tablespaces** ([database/setup/README.md](database/setup/README.md))

| # | Connect as | Run |
|---|---|---|
| 1 | `sqlplus / as sysdba` | `@database/setup/01_create_pdb.sql` |
| 2 | SYS | `@database/setup/02_create_user.sql` |
| 3 | SYS | `@database/setup/03_tablespaces.sql` |
| 4 | SYS | `@database/setup/04_archive_log.sql` (restarts the database) |
| 5 | `sqlplus keva_admin/<your_password>@localhost:1521/tue_20251sen240_keva_fraud_db` | `@database/setup/05_verify.sql` |

**Phase IV: tables and data** (as keva_admin, [database/README.md](database/README.md))

```
@database/ddl/01_create_tables.sql
@database/ddl/02_constraints.sql
@database/dml/05_staging_load.sql
@database/dml/06_clean.sql
@database/dml/07_load_tables.sql
@database/ddl/03_indexes.sql
@database/ddl/04_views.sql
@database/tests/08_constraint_tests.sql
@database/tests/09_cascade_tests.sql
@database/tests/10_validation.sql
@queries/test_queries.sql
```

**Phase V: PL/SQL** (as keva_admin, [plsql/README.md](plsql/README.md))

```
@plsql/run_all.sql
@tests/01_compile_check.sql
@tests/02_test_functions.sql
@tests/03_test_procedures.sql
@tests/04_test_package.sql
@tests/05_test_rollback.sql
@plsql/analytics/run_analytics.sql
```

Tests 03–05 change data. After Phase VI they only pass on a weekend, because the triggers deny changes on weekdays.

**Phase VI: triggers, security, audit** (as keva_admin)

```
@plsql/triggers/run_all.sql
@tests/06_test_rule.sql
@tests/07_test_security.sql
@queries/audit_log_queries.sql
@trace/trace_transactions.sql
```

**Phase VII: innovation** (see [innovation/README.md](innovation/README.md))

```
SQL> @innovation/sql/run_innovation_setup.sql
SQL> exit
pip install -r innovation\requirements.txt
streamlit run innovation\app.py
```

Test results: [tests/test_results.md](tests/test_results.md) and [tests/results/](tests/results/).

## 6. PL/SQL, triggers and security

**Phase V: business logic** ([plsql/](plsql/))

| Object | Task it solves |
|---|---|
| `fn_get_rule_id`, `fn_account_avg_amount`, `fn_rule_matches`, `fn_is_amount_unusual`, `fn_account_risk_score` | Look up a rule, an account's average amount, test one rule, compute a risk score |
| `pr_record_flag`, `pr_review_flag`, `pr_apply_rules` | Record a flag (and audit it), review one flag, apply every active rule to one payment |
| `fraud_pkg` | `register_transaction` (store and check a payment), `review_flags` (all or nothing), `run_daily_scan` (explicit cursor + BULK COLLECT LIMIT + FORALL), `account_risk_band` |
| `fraud_const_pkg` | Constants, error codes -20001 to -20099, named exceptions |
| 5 analyses | RANK merchants, LAG gaps between payments, running fraud loss, NTILE risk quartiles, rule precision |

Each package entry point COMMITs on success and rolls back to its SAVEPOINT on error. 96 Phase V tests passed.

**Phase VI: rules, auditing, security** ([plsql/triggers/](plsql/triggers/), [docs/phase6_report.pdf](docs/phase6_report.pdf))

- **Rule:** no INSERT, UPDATE or DELETE on a weekday (ORA-20100) or on a public holiday from `HOLIDAYS` (ORA-20101). Six simple triggers and two compound triggers (`TRANSACTIONS`, `FRAUD_FLAGS`) enforce it.
- **Audit log:** `DML_AUDIT_LOG` stores user, OS user, host, time, table, operation, ALLOWED/DENIED and reason. The insert is an autonomous transaction, so a denied attempt stays logged after the rollback. If logging fails, the change is refused.
- **Access control:** `KEVA_CLERK` (read and enter payments) and `KEVA_AUDITOR` (read the log only), through roles.
- **SQL injection:** `pr_search_flags` uses bind variables for values and `DBMS_ASSERT` plus a whitelist for the sort column (ORA-20102).
- **Performance:** SQL Trace and TKPROF for two transactions ([trace/](trace/)).

35 Phase VI tests passed.

## 7. Innovation: live Fraud & Security Dashboard

| Item | Value |
|---|---|
| Option | Analytics dashboard + security monitoring |
| Tool | Python Streamlit 1.50+ with python-oracledb (thin mode) |
| Folder | [innovation/](innovation/) |

Five pages: Overview (KPIs and trends), Flags & review, Account risk, New payment, and Security monitor (denied attempts per user per day). The app logs in as `KEVA_APP`, which can only read the `vw_app_*` views and run `fraud_pkg` and `pr_search_flags`. It has no privilege on any table and none on `security_pkg`, so every change goes through the package and the Phase VI triggers still decide. Phase 0 named "Power BI or Grafana". Streamlit was chosen because it can also call the procedures live, which those tools cannot.

## 8. Data pipeline, challenges and future work

![Data pipeline](docs/pipeline/data_pipeline.png)

[docs/pipeline/data_pipeline.png](docs/pipeline/data_pipeline.png) · editable version: [data_pipeline.drawio](docs/pipeline/data_pipeline.drawio)

**Final results**
- 555,719 payments, 2,145 fraudulent (0.39%), total fraud loss USD 1,133,324.68. August had the highest loss.
- HIGH_AMOUNT raised 93.1% of all flags but only 6.65% of them were real fraud. LARGE_AMOUNT was more precise (17.44%).
- The riskiest quartile of accounts had a fraud rate of 1.09%, against 0.12% for the safest.

**Challenges and how they were solved**

| Challenge | Solution |
|---|---|
| The first dataset (ULB) had only anonymised columns and could not be normalised | Switched to the Sparkov dataset, which has cards, merchants and categories |
| Data quality: 57 ZIP codes lost their leading zero, every merchant name starts with `fraud_`, `unix_time` is about 7 years off, 7 merchant names are used in two categories | Counted in the dataset card, then fixed in Phase IV: pad ZIPs, strip the prefix, drop `unix_time`, make merchants unique on (name, category) |
| SQL*Plus: a comment after `;` on the same line stopped constraints from being created, and `@@` paths did not resolve | Moved comments to their own line, and used paths from the repository root |
| A test clean-up with `LIKE 'feed%'` deleted 4 real payments | Deleted only the exact test keys, and restored the 4 rows with `database/dml/12_restore_feed_payments.sql` (count back to 555,719) |
| The weekday rule blocks testing on weekdays | `security_pkg.set_test_date` simulates a day inside one session. Those rows are logged with `is_simulated = 'Y'` |
| Passwords were written in scripts | Replaced with hidden `ACCEPT ... HIDE` prompts and `<your_password>` in the docs |

**Future work**
- Tune HIGH_AMOUNT with the rule-precision analysis, and turn on FAR_FROM_HOME with a real distance formula. Fewer false flags means less wasted analyst time.
- Schedule `run_daily_scan` with `DBMS_SCHEDULER` and email the analysts a summary every morning, so new flags are seen at once.
- Add a machine-learning score (Oracle Machine Learning) next to the rules to catch patterns the rules miss.
- Add a password profile, Oracle Unified Auditing and Virtual Private Database, so each analyst only sees their own region.
- Let an administrator maintain the holiday calendar from the dashboard.

## 9. Repository structure

```
Keva_20251SEN240_credit-card-fraud-detection/
├── README.md
├── data/                 raw/fraudTest.csv · dataset_card.md
├── docs/
│   ├── research/         research_log.md
│   ├── proposal/         proposal (.docx)
│   ├── business_process/ keva.drawio.pdf · business_process_explanation.md
│   ├── design/           normalization.md · erd.png · data_dictionary.md
│   ├── pipeline/         data_pipeline.png · data_pipeline.drawio
│   ├── presentation/     final presentation (.pptx)
│   └── phase6_report.pdf
├── database/setup/       01_create_pdb.sql … 05_verify.sql
├── database/ddl, dml, tests   Phase IV tables, loading and tests
├── plsql/                procedures/ · functions/ · packages/ · analytics/ · triggers/
├── queries/              test queries · audit log queries
├── tests/                test scripts and results
├── trace/                TKPROF output
├── innovation/           README.md · app.py · sql/ · screenshots/
├── scripts/              phase2_profile.py
└── screenshots/          evidence showing the PDB name
```

## 10. References

Bolton, R. J., & Hand, D. J. (2002). Statistical fraud detection: A review. *Statistical Science, 17*(3), 235–255. https://doi.org/10.1214/ss/1042727940

Dal Pozzolo, A., Caelen, O., Johnson, R. A., & Bontempi, G. (2015). Calibrating probability with undersampling for unbalanced classification. In *2015 IEEE Symposium Series on Computational Intelligence* (pp. 159–166). IEEE. https://doi.org/10.1109/SSCI.2015.33

European Banking Authority & European Central Bank. (2025). *2025 report on payment fraud* (EBA/REP/2025/40). https://www.ecb.europa.eu/press/intro/publications/pdf/ecb.ebaecb202512.en.pdf

Harris, B. (n.d.). *Sparkov data generation* [Computer software]. GitHub. https://github.com/namebrandon/Sparkov_Data_Generation

Islam, S., Haque, M. M., & Karim, A. N. M. R. (2024). A rule-based machine learning model for financial fraud detection. *International Journal of Electrical and Computer Engineering, 14*(1), 759–771. https://doi.org/10.11591/ijece.v14i1.pp759-771

Oracle. (2021). *Database PL/SQL language reference, 21c*. https://docs.oracle.com/en/database/oracle/oracle-database/21/lnpls/

Oracle. (n.d.). *python-oracledb documentation*. https://python-oracledb.readthedocs.io/

Shenoy, K. (n.d.). *Credit card transactions fraud detection dataset* [Data set]. Kaggle. https://www.kaggle.com/datasets/kartik2112/fraud-detection

Snowflake Inc. (n.d.). *Streamlit documentation*. https://docs.streamlit.io/
