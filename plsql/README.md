<!--
INSY 8311 - Database Development with PL/SQL | Capstone Phase V
Student    : Nyirishema Kaliza Keva
Student ID : 20251SEN240
Group      : Tuesday (tue)
Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
-->

# Phase V: PL/SQL Development

**Student:** Nyirishema Kaliza Keva | **ID:** 20251SEN240 | **Group:** Tuesday (tue)
**Project:** Credit Card Fraud Detection Rules with Oracle PL/SQL
**PDB:** `tue_20251sen240_keva_fraud_db` | **Schema:** `keva_admin`

Phase V adds the business logic on top of the 9 tables loaded in Phase IV (555,719 payments, 22,940 flags). The logic covers four jobs:
- check payments against the fraud rules
- raise flags
- let analysts review them
- report on the results

## Objects and run order

Start SQL*Plus from the repository root and run `@plsql/run_all.sql`. It creates the objects in this order:

| # | Script | Object | Kind |
|---|--------|--------|------|
| 01 | `packages/01_fraud_const_pkg.sql` | `fraud_const_pkg` | package (spec only): constants, error numbers, named exceptions |
| 02 | `functions/02_fn_get_rule_id.sql` | `fn_get_rule_id` | function: **lookup** |
| 03 | `functions/03_fn_account_avg_amount.sql` | `fn_account_avg_amount` | function: **calculation** |
| 04 | `functions/04_fn_rule_matches.sql` | `fn_rule_matches` | function: **validation** |
| 05 | `functions/05_fn_is_amount_unusual.sql` | `fn_is_amount_unusual` | function: **validation** |
| 06 | `functions/06_fn_account_risk_score.sql` | `fn_account_risk_score` | function: **calculation** |
| 07 | `procedures/07_pr_record_flag.sql` | `pr_record_flag` | procedure: IN, OUT |
| 08 | `procedures/08_pr_review_flag.sql` | `pr_review_flag` | procedure: IN, OUT |
| 09 | `procedures/09_pr_apply_rules.sql` | `pr_apply_rules` | procedure: IN, **IN OUT** |
| 10 | `packages/10_fraud_pkg_spec.sql` | `fraud_pkg` spec | 4 public subprograms |
| 11 | `packages/11_fraud_pkg_body.sql` | `fraud_pkg` body | the explicit cursor, BULK COLLECT/FORALL, and 4 private subprograms |

The scripts in `analytics/` hold the 5 window-function analyses; run them with `@plsql/analytics/run_analytics.sql`. The tests are in `../tests/`, described under "Testing" below.

## How the pieces fit

```
card system ──► fraud_pkg.register_transaction ──► validate_payment (private)
                                                 ├─► INSERT transactions
                                                 └─► pr_apply_rules ──► fn_account_avg_amount
                                                                     ├─► fn_rule_matches  (one place for rule logic)
                                                                     └─► pr_record_flag ──► fn_get_rule_id
                                                                                         └─► INSERT fraud_flags + audit_log
nightly job ───► fraud_pkg.run_daily_scan ──► cur_day_payments (explicit cursor, BULK COLLECT LIMIT 1000)
                                            ├─► fn_rule_matches
                                            └─► FORALL INSERT fraud_flags ──► log_audit_bulk (private, FORALL)
analyst ───────► fraud_pkg.review_flags ──► pr_review_flag ──► UPDATE fraud_flags + INSERT audit_log
                 fraud_pkg.account_risk_band ──► fn_account_risk_score
payment screen ► fn_is_amount_unusual ──► fn_account_avg_amount + fn_rule_matches
```

---

## Design questions

### 1. Which business problem does each procedure and function solve, and why should that logic live in the database?

| Object | Business problem it solves |
|--------|----------------------------|
| `fn_get_rule_id` | Code refers to a rule by its code (`'HIGH_AMOUNT'`), never by its number. Rule ids come from `seq_fraud_rules` and are different in every database. Phase IV testing already pushed the sequence to 8. |
| `fn_account_avg_amount` | Gives each card's "normal spending", the base for HIGH_AMOUNT. A new card has no history and returns 0 instead of NULL. |
| `fn_rule_matches` | Decides whether a payment breaks a rule. It is the **only** place the rule logic is written, so the single-payment check and the daily bulk scan can never disagree. |
| `fn_is_amount_unusual` | Lets a payment screen ask "is this amount unusual for this card?" *before* the payment is saved, for example to request extra confirmation. |
| `fn_account_risk_score` | Ranks cards for the analysts. The score is the risk points of open or confirmed flags per payment, so a busy card (account 1 has 640 payments) is not punished just for being busy. |
| `pr_record_flag` | Raises one flag (automatic or by hand) and always writes its audit row with it. |
| `pr_review_flag` | Closes a flag as CONFIRMED or DISMISSED. It records who reviewed it and when, and stops two analysts from reviewing the same flag (row lock). |
| `pr_apply_rules` | Runs every *active* rule in FRAUD_RULES on one payment. It can be run twice without creating duplicates. |
| `fraud_pkg.register_transaction` | The single entry point for a new payment. A payment is never stored without being checked. |
| `fraud_pkg.review_flags` | Lets an analyst close a batch of flags with one decision, all or nothing. |
| `fraud_pkg.run_daily_scan` | Re-checks a whole day of payments (about 3,000) in bulk, e.g. after a new rule is switched on. |
| `fraud_pkg.account_risk_band` | Turns the score into LOW / MEDIUM / HIGH for the dashboard (Phase VII). |

**Why in the database:**
- Every payment, whichever application sends it, goes through the same checks. A second app (mobile, batch import) cannot "forget" a rule.
- The rules read FRAUD_RULES in the same transaction as the payment, so a threshold change takes effect at once for everyone.
- The daily scan works on 555,719 rows. Doing that next to the data with BULK COLLECT/FORALL avoids sending all rows over the network.
- The flag and its audit row are written in one database transaction. An application cannot leave a flag without history.

### 2. How will the code keep working if a column's data type or size changes?

- **Anchored types:**
  - Every parameter, variable and constant that holds column data uses `%TYPE` (`fraud_flags.flag_reason%TYPE`, `transactions.amount%TYPE` ...).
  - Whole rows use `%ROWTYPE` (`fraud_rules%ROWTYPE` in `pr_record_flag` and `get_active_rules`, `cur_day_payments%ROWTYPE` for the bulk collection).
  - If `flag_reason` grows from 200 to 400 characters, recompiling is enough.
- **No sizes in messages or tests:**
  - Error messages say "longer than the FLAG_REASON column allows", not "longer than 200".
  - The edge tests read the column length from `USER_TAB_COLUMNS` (P02, P08, P12, P18). They keep testing the real boundary after a change.
- **Too-long text is caught where it can be handled:** values are assigned in the body, not in the DECLARE section. A too-long value then raises VALUE_ERROR inside the block, where it is turned into `-20013`.

### 3. Which values might change, and how are they kept out of the code?

| Value that may change | Where it lives |
|----------------------|----------------|
| Rule thresholds (3 × average, 1,000 USD, 1.5 degrees) and risk weights | **FRAUD_RULES table**, read at run time. Test P23 lowers LARGE_AMOUNT to 0.50 in the table and the same code flags a 1.00 USD payment. |
| Which rules are on | `fraud_rules.is_active`. `pr_apply_rules` and `run_daily_scan` only run active rules. |
| Flag statuses, rule codes, audit actions | `fraud_const_pkg` constants (`c_status_open`, `c_rule_high_amount` ...). |
| Night window (00:00–04:59), "online" suffix `_net` | `fraud_const_pkg.c_night_start_hour`, `c_night_end_hour`, `c_online_suffix`. |
| Bulk fetch size (1,000) | `fraud_const_pkg.c_bulk_limit`. |
| Risk-band limits (1 and 3 points) | `fraud_const_pkg.c_band_medium_from`, `c_band_high_from`. |
| Error numbers | `fraud_const_pkg.c_err_...`, one list, -20001 to -20099. |
| Rule ids | Never written. Looked up with `fn_get_rule_id` or joined on `rule_code`. |

### 4. Which Oracle errors can each subprogram raise, and how are they turned into messages a user understands?

Every subprogram has an EXCEPTION section and follows the same pattern:
- **User-defined exceptions** (`e_missing_input`, `e_rule_inactive`, `e_already_reviewed` ...) are raised for business-rule breaks and turned into `RAISE_APPLICATION_ERROR` with a plain sentence.
- **Predefined exceptions** are caught by name:
  - `NO_DATA_FOUND` (id does not exist)
  - `DUP_VAL_ON_INDEX` (flag already raised, payment number reused)
  - `VALUE_ERROR` (text too long)
  - `ZERO_DIVIDE` (risk score of a card with no payments, which returns 0)
- **Oracle errors without a name** are given one in `fraud_const_pkg` with `PRAGMA EXCEPTION_INIT`: `e_check_violated` (ORA-02290), `e_value_too_large` (ORA-12899), `e_parent_missing` (ORA-02291). `e_already_flagged` (-20011) lets `pr_apply_rules` catch "already flagged" by name and skip it.
- **`WHEN OTHERS`:**
  - An error that is already clear (-20000 to -20999, raised by a called subprogram) is passed on unchanged with `RAISE`.
  - Anything else becomes `-20099 '<subprogram> failed: ' || SQLERRM`, so the user sees which part failed.

| Code | Meaning (message shown) | Raised by |
|------|------------------------|-----------|
| -20001 | Payment (transaction) N does not exist. | pr_record_flag, pr_apply_rules |
| -20002 | Fraud rule X does not exist. / No check is programmed for rule X. | fn_get_rule_id, fn_rule_matches, fn_is_amount_unusual |
| -20003 | Rule X is switched off (is_active = N), so it cannot raise flags. | pr_record_flag |
| -20004 | Status X is not allowed. A review must set CONFIRMED or DISMISSED. | pr_review_flag, review_flags |
| -20005 | Flag N was already reviewed (status ...). | pr_review_flag, review_flags |
| -20006 | Flag N does not exist. | pr_review_flag, review_flags |
| -20007 | The payment amount must be greater than 0. | fn_rule_matches, fn_is_amount_unusual, register_transaction |
| -20008 | Account N does not exist. | fn_account_avg_amount, fn_account_risk_score, register_transaction, account_risk_band |
| -20009 | Merchant N does not exist. | register_transaction |
| -20010 | Payment number X is already registered. (DUP_VAL_ON_INDEX) | register_transaction |
| -20011 | Payment N is already flagged by rule X. (DUP_VAL_ON_INDEX) | pr_record_flag |
| -20012 | ... is required. (missing input) | all |
| -20013 | ... is longer than the column allows. (VALUE_ERROR / ORA-12899) | fn_get_rule_id, pr_record_flag, pr_review_flag, register_transaction |
| -20014 | The payment date / scan day is in the future. | register_transaction, run_daily_scan |
| -20015 | The payment breaks a data rule of the TRANSACTIONS table: ... (ORA-02290) | register_transaction |
| -20099 | <subprogram> failed: <Oracle message> | all (unexpected errors) |

### 5. Where should each COMMIT happen?

- **Building blocks do not commit.** These are the functions, `pr_record_flag`, `pr_review_flag` and `pr_apply_rules`. They are steps inside a bigger task. If `pr_record_flag` committed, a payment could be stored with half of its flags when the third rule failed.
  - Each one sets a **SAVEPOINT** at the start.
  - On error it runs **ROLLBACK TO** that savepoint. It undoes only its own work, never work the caller did earlier (test R04 proves this).
- **Package entry points commit.** These are `register_transaction`, `review_flags` and `run_daily_scan`. Each is one complete business task:
  - "payment + its flags + their audit rows"
  - "the whole batch of reviews"
  - "the whole day"
  - Each **COMMIT**s once at the end. On any error it runs **ROLLBACK TO** its savepoint and re-raises, so the caller gets a clear error and no half-done work.
- **Why the caller of a building block decides:** only the caller knows when the business task is finished. The entry points are that caller for the card system and the analysts.
- **Proof:**
  - K02: after `register_transaction`, a ROLLBACK does not remove the payment, so it was committed.
  - R01–R08: failures part-way leave nothing behind.
  - R09–R11: SAVEPOINT, ROLLBACK TO and ROLLBACK, step by step.

### 6. What does each window-function result tell the business, and what decision could follow?

The analyses are in `analytics/`; the results are in `../tests/results/analytics.log` and the screenshots.

| # | Window function | Business question | Decision it supports |
|---|-----------------|-------------------|----------------------|
| 1 | `RANK() OVER (PARTITION BY category)`, `DENSE_RANK()` | Which merchant has the most real fraud in each category? | Put the top merchants on a watch list, or add a merchant-level rule. |
| 2 | `LAG(trans_datetime) OVER (PARTITION BY account)` | Are payments made soon after the card's previous payment more often fraud? | If the short-gap fraud rate is far above the overall rate, add a RAPID_REPEAT rule to FRAUD_RULES. |
| 3 | `SUM() OVER (ORDER BY month ROWS UNBOUNDED PRECEDING)`, `LAG()` | How does fraud loss build up month by month, and when did it jump? | Plan analyst staffing for the months where the loss rises. |
| 4 | `NTILE(4) OVER (ORDER BY risk_score DESC)` | Does `fn_account_risk_score` separate risky cards from safe ones? | If quartile 1 has a much higher fraud rate, analysts review quartile-1 cards first. If not, change the rule weights. |
| 5 | `RATIO_TO_REPORT(COUNT(*)) OVER ()`, `RANK()` | Which rule raises the most false alarms? | Raise the threshold or lower the weight of the rule with a large share but low precision. |

*The findings from the actual run are written under "Analysis results" at the end of this file.*

### 7. How do we prove every object compiled without errors?

- **While compiling:** every object script ends with `SHOW ERRORS`, so an error is visible as soon as the object is created.
- **After compiling:** `tests/01_compile_check.sql` shows:
  - all 11 rows with `STATUS = VALID` in `USER_OBJECTS` (10 objects; `fraud_pkg` has a spec and a body)
  - `COUNT(*) FROM USER_ERRORS = 0`
  - `invalid_objects = 0` for the whole schema
- **Evidence:** the screenshot `p5_01_compile_1.png` and the log `tests/results/01_compile_check.log`.
- **Parameters:** screen 2 lists every procedure parameter from `USER_ARGUMENTS`, which shows the IN, OUT and IN OUT modes. It also shows that the private subprograms (`validate_payment`, `get_active_rules`, `log_audit_bulk`, `build_reason`) do not appear for FRAUD_PKG: only the spec's public subprograms are visible.

### 8. Naming convention, and why it matters

| Item | Convention | Example |
|------|-----------|---------|
| Standalone procedure | `pr_<verb>_<noun>` | `pr_record_flag` |
| Standalone function | `fn_<what it returns>` | `fn_account_risk_score` |
| Package | `<area>_pkg` | `fraud_pkg`, `fraud_const_pkg` |
| Packaged subprogram | verb phrase, no prefix (the package name is the prefix) | `fraud_pkg.run_daily_scan` |
| Cursor | `cur_<rows it returns>`; cursor parameter `cp_` | `cur_day_payments(cp_day)` |
| Exception | `e_<what went wrong>` | `e_rule_inactive` |
| Parameter | `p_<name>` (same name as the column when it holds that column) | `p_transaction_id` |
| Local variable | `v_<name>` | `v_avg_amount` |
| Constant | `c_<name>`; error numbers `c_err_<name>` | `c_status_open`, `c_err_flag_not_found` |
| Type | `t_<name>_tab` | `t_payment_tab` |
| Savepoint | `sp_<subprogram>` | `sp_review_flag` |
| Error numbers | -20001 to -20015 business errors, -20099 unexpected | |

It continues the Phase IV naming (`pk_`, `fk_`, `ck_`, `idx_`, `vw_`, `seq_`). Why it matters:
- A reader can tell at once what a name is. `p_amount` is an input and `v_amount` a working copy, so a parameter is never confused with a column of the same name inside SQL (`WHERE account_id = p_account_id`).
- Objects of one kind sort together in `USER_OBJECTS`.

---

## Testing

| Script | What it tests | Tests |
|--------|---------------|-------|
| `tests/00_test_util.sql` | helper package `test_util`: prints ID, TYPE, TEST CASE, EXPECTED, ACTUAL, PASS/FAIL on one line | — |
| `tests/01_compile_check.sql` | all objects VALID, 0 errors, parameter modes | — |
| `tests/02_test_functions.sql` | the 5 functions | F01–F33 |
| `tests/03_test_procedures.sql` | the 3 procedures (ROLLBACK at the end) | P01–P25 |
| `tests/04_test_package.sql` | fraud_pkg public subprograms | K01–K27 |
| `tests/05_test_rollback.sql` | failures part-way leave data unchanged; SAVEPOINT demo | R01–R11 |

- **Normal, edge and invalid cases:** every subprogram has all three. Edge cases sit exactly on a rule boundary:
  - 1,000.00 vs 1,000.01 USD
  - 04:59 vs 05:00
  - exactly 3 × the average
  - text exactly as long as the column
  - a card with no payments
  - a second run of the same check
- **Recording:**
  - Every test prints one line with the expected and actual result and PASS/FAIL, followed by the message the user would see for an invalid input.
  - Expected values are calculated by separate SQL in the test (not typed in), so the tests stay correct if the data changes.
  - The output is spooled to `tests/results/*.log`. `tests/test_results.md` summarises it.
- **Rollback proof (`05_test_rollback.sql`):**
  - The data has a "fingerprint" taken before and after: counts of payments, flags, open flags, audit rows, accounts, and the sum of thresholds. The two fingerprints must be identical.

## Change from the Phase IV plan

Phase IV said AUDIT_LOG would be filled by a trigger in Phase V. In Phase V the audit rows are written by the PL/SQL API itself, in the same unit of work as the change:
- `pr_record_flag` and `pr_review_flag` write one row each.
- `run_daily_scan` uses `log_audit_bulk` with FORALL.

This keeps the flag and its history in one transaction. The trigger is planned for the triggers and auditing phase; it will catch changes made *outside* the API (e.g. a direct UPDATE by a DBA).

## Analysis results

These results come from the run of 2026-12-10, in `../tests/results/analytics.log` and `screenshots/p5_06_analytics_1-5.png`. In the whole dataset, 2,145 of 555,719 payments are fraud, a base rate of **0.39%**.

**1. Top merchant per category (RANK).**
- **Finding:** the three worst merchants are all online shops (`shopping_net`). Lemke-Gutmann; Mosciski, Ziemann and Farrell; and Romaguera, Cruickshank and Greenholt each have 18 fraud cases, about 2.1% of their payments, five times the base rate. The worst in-store shop is Schultz, Simonis and Little (`grocery_pos`, 17 cases, 1.72%). In `travel` and `grocery_net`, the leaders have only 3 cases.
- **Decision:** put the three `shopping_net` merchants and the `grocery_pos` leader on a watch list, and add a merchant-level rule to FRAUD_RULES for online shops.

**2. Time since the card's previous payment (LAG).**
- **Finding:** fraud falls steadily as the gap grows. Under 10 minutes: 1.28%. 10–59 minutes: 0.78%. 1–24 hours: 0.27%. Over 1 day: 0.18%.
- A payment made within 10 minutes of the previous one is **7 times** as likely to be fraud as one made after a day. The first payment of a card is the riskiest of all (2.16%).
- **Decision:** add a RAPID_REPEAT rule (payment less than 10 minutes after the previous one) to FRAUD_RULES. It needs no code change to the checks' structure: one new branch in `fn_rule_matches` and one new row.

**3. Fraud loss month by month (running SUM + LAG).**
- **Finding:** total loss over the period is **1,133,324.68 USD**. The worst month was August 2020 (208,785.43 USD, 415 cases). Loss fell from September onwards, by up to 42,390.78 USD a month (November).
- December had the most payments (139,536, about twice a normal month) but the fewest fraud cases (258).
- **Decision:** staff the fraud team for the summer peak; the December payment surge does not need extra fraud analysts.

**4. Risk-score quartiles (NTILE).**
- **Finding:** the score works. Cards in quartile 1 (score 1.82–10.71) have a fraud rate of **1.09%**, about 9 times quartile 4 (0.12%). The rate falls at every step down.
- **Decision:** analysts review quartile-1 cards first. With 231 cards per quartile, quartile 1 covers 57% of fraud cases (1,214 of 2,145) while holding only 20% of payments.

**5. False alarms per rule (RATIO_TO_REPORT + RANK).**
- **Finding:** HIGH_AMOUNT raises **93.1%** of all flags but only 6.65% of them are real fraud (19,936 false alarms). LARGE_AMOUNT is right 2.6 times as often (17.44%).
- Both rules are far better than the 0.39% base rate. Still, HIGH_AMOUNT keeps analysts busy with false alarms, as Phase IV already suggested: the largest flagged payments were genuine travel.
- **Decision:** raise HIGH_AMOUNT's `threshold_value` above 3 × the average, or lower its `risk_weight`, in FRAUD_RULES. No code change is needed.

**Note on the scan test (K20):** `run_daily_scan` was tested on 2020-06-21, the first day of the data. That day's payments start at 12:14, so no payment falls in the night window, and no NIGHT_ONLINE flags were raised. This is why no NIGHT_ONLINE row appears in analysis 5. The test still proves the scan agrees with the independent SQL count.
