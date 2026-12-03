# Data Dictionary (Phase IV: physical design)

**Project:** Credit Card Fraud Detection Rules with Oracle PL/SQL
**Student:** Nyirishema Kaliza Keva · 20251SEN240 · Group Tuesday
**PDB:** `tue_20251sen240_keva_fraud_db` · **Schema:** `keva_admin`
**Tablespaces:** tables in `FRAUD_DATA`, all indexes in `FRAUD_IDX`

This extends the Phase II logical dictionary with Oracle data types, sizes, named constraints, delete rules, indexes and views. It matches `database/ddl/01_create_tables.sql` and `02_constraints.sql` and the ERD in `erd.png` exactly.

---

## 1. Tables at a glance

| # | Table | Stores | Rows after load | Source |
|---|---|---|---|---|
| 1 | CITIES | A city where cardholders live | ~880 | raw CSV |
| 2 | ZIP_CODES | A ZIP code area and its coordinates | ~912 | raw CSV |
| 3 | ACCOUNTS | One card account (anonymised cardholder) | ~924 | raw CSV |
| 4 | MERCHANT_CATEGORIES | A type of shop (grocery_pos, shopping_net …) | 14 | raw CSV |
| 5 | MERCHANTS | A shop that receives payments | ~700 | raw CSV |
| 6 | TRANSACTIONS | One card payment (the main event) | 555,719 | raw CSV |
| 7 | FRAUD_RULES | A detection rule the PL/SQL applies | 4 | seeded |
| 8 | FRAUD_FLAGS | A rule raised on a payment (junction table) | thousands | rules |
| 9 | AUDIT_LOG | A change made to a flag | 0 until Phase V | trigger |

**Naming conventions:** `pk_<table>`, `fk_<child>_<parent>`, `uq_<table>_<column>`, `ck_<table>_<column>`, `idx_<table>_<column>`, `vw_<purpose>`, plus `nn_<table>_<column>` for NOT NULL and `seq_<table>` for sequences. No constraint has a system name (`SYS_C…`): every NOT NULL is named, and surrogate keys use a sequence DEFAULT instead of IDENTITY, because IDENTITY creates an unnamed NOT NULL constraint.

**Why surrogate keys:** most source values are text (merchant names, category codes, card numbers) that can change, are long, or must not be stored at all (the card number). A short number from a sequence never changes, which matters because Oracle has no ON UPDATE CASCADE (section 4). The natural values stay protected by UNIQUE constraints. The one natural key is `ZIP_CODES.zip_code`: a ZIP code is short, stable and already a code.

---

## 2. Table definitions

### 2.1 CITIES

**Purpose:** a city where cardholders live, with its population.
**Normalization:** in Phase II, `city_pop` depended on the city, not on the card or the ZIP code (transitive dependency `card → zip → city → population`), so it was moved here. Every column depends only on `city_id`, so the table is in 3NF.
**Keys:** surrogate `city_id`. A city is identified by name **and** state (Springfield exists in several states), so `(city_name, state_code)` is UNIQUE.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| city_id | NUMBER(10) | No | PK `pk_cities`; DEFAULT `seq_cities.NEXTVAL` | Short stable key that ZIP_CODES points to. |
| city_name | VARCHAR2(80) | No | `nn_cities_city_name`; UQ `uq_cities_city_state` (with state_code) | City name as in the data. 80 characters leaves room for the longest US names. |
| state_code | CHAR(2) | No | `nn_cities_state_code`; CK `ck_cities_state_code` (`^[A-Z]{2}$`) | Two-letter US state code. CHAR because it is always exactly 2. The check stops typos like "ny" or "N". |
| population | NUMBER(10) | Yes | CK `ck_cities_population` (≥ 0) | City population from the data. Optional because a new city may be added before its population is known. It cannot be negative. |

### 2.2 ZIP_CODES

**Purpose:** a ZIP code area and its coordinates.
**Normalization:** in Phase II, city, state, latitude and longitude depended on the ZIP code, not on the card (transitive dependency), so they were moved here. The dependency check found 0 ZIP codes with two cities or two locations. In 3NF.
**Keys:** natural key `zip_code` (short, fixed, meaningful).

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| zip_code | VARCHAR2(5) | No | PK `pk_zip_codes`; CK `ck_zip_codes_zip_code` (`^[0-9]{5}$`) | Text, not a number, so the leading zero of codes like 01001 is kept (57 codes lost it in the raw file). Exactly 5 digits. |
| city_id | NUMBER(10) | No | `nn_zip_codes_city_id`; FK `fk_zip_codes_cities` | The city the ZIP code belongs to. |
| latitude | NUMBER(9,6) | No | `nn_zip_codes_latitude`; CK `ck_zip_codes_latitude` (−90 to 90) | Home latitude with 6 decimals (about 0.1 m). The range check rejects impossible coordinates. |
| longitude | NUMBER(9,6) | No | `nn_zip_codes_longitude`; CK `ck_zip_codes_longitude` (−180 to 180) | Home longitude. Used later by the FAR_FROM_HOME rule. |

### 2.3 ACCOUNTS

**Purpose:** one card account. This is the anonymised cardholder.
**Normalization:** in Phase II, the cardholder columns depended only on the card number, which was part of the 1NF key (partial dependency), so they were moved out of the payment rows. In 3NF.
**Keys:** surrogate `account_id`. The full card number is never stored. `card_hash` (one-way SHA-256) identifies the card and is UNIQUE, so one card is one account.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| account_id | NUMBER(10) | No | PK `pk_accounts`; DEFAULT `seq_accounts.NEXTVAL` | Key used by TRANSACTIONS. Numbered in order of first appearance in the raw file. |
| card_hash | CHAR(16) | No | `nn_accounts_card_hash`; UQ `uq_accounts_card_hash`; CK `ck_accounts_card_hash` (16 lower-case hex) | First 16 hex characters of SHA-256 of the card number. Lets the load match payments to cards without keeping the number. |
| card_last4 | CHAR(4) | No | `nn_accounts_card_last4`; CK `ck_accounts_card_last4` (4 digits) | Last four digits, for display ("**** 2095"), as banks do. |
| gender | CHAR(1) | No | `nn_accounts_gender`; CK `ck_accounts_gender` (F, M) | Only the two values in the data. |
| birth_year | NUMBER(4) | Yes | CK `ck_accounts_birth_year` (1900–2015) | Only the year is kept from the date of birth (anonymisation). The range rejects typing errors. |
| zip_code | VARCHAR2(5) | No | `nn_accounts_zip_code`; FK `fk_accounts_zip_codes` | Home ZIP code. Leads to the city and the coordinates. |
| created_at | DATE | No | `nn_accounts_created_at`; DEFAULT `SYSDATE` | When the account row was created in this database. The DEFAULT fills it automatically. |

### 2.4 MERCHANT_CATEGORIES

**Purpose:** the type of shop, such as `grocery_pos`. The `_pos` suffix means in person and `_net` means online.
**Normalization:** the 14 category codes repeated on all 555,719 payments. They are a repeated value moved into a lookup table. In 3NF.
**Keys:** surrogate `category_id`; `category_code` UNIQUE.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| category_id | NUMBER(10) | No | PK `pk_merchant_categories`; DEFAULT `seq_merchant_categories.NEXTVAL` | Short key used by MERCHANTS. |
| category_code | VARCHAR2(30) | No | `nn_merchant_categories_code`; UQ `uq_merchant_categories_code`; CK `ck_merchant_categories_code` (`^[a-z_]+$`) | The category name, in one consistent format (lower case and underscores) so the same category cannot be entered twice in a different case. |

### 2.5 MERCHANTS

**Purpose:** a shop that receives card payments.
**Normalization:** in Phase II the category depended on the merchant, not on the payment (transitive dependency `payment → merchant → category`), so merchants got their own table. In 3NF.
**Keys:** surrogate `merchant_id`. Phase II found 7 merchant names reused in two different categories, so a merchant is identified by **name and category together**: `uq_merchants_name_category`.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| merchant_id | NUMBER(10) | No | PK `pk_merchants`; DEFAULT `seq_merchants.NEXTVAL` | Short key used by TRANSACTIONS. |
| merchant_name | VARCHAR2(100) | No | `nn_merchants_merchant_name`; UQ `uq_merchants_name_category` (with category_id); CK `ck_merchants_merchant_name` (no `fraud_` prefix) | Shop name. The check makes sure the generator's `fraud_` prefix was removed during cleaning. |
| category_id | NUMBER(10) | No | `nn_merchants_category_id`; FK `fk_merchants_merchant_categories` | The shop's category. |

### 2.6 TRANSACTIONS

**Purpose:** one card payment. This is the main event the fraud rules check.
**Normalization:** after the splits above, every column depends only on the payment (`transaction_id`). The purchase location `merch_lat` / `merch_long` stays here because Phase II showed it changes for every payment of the same merchant. In 3NF.
**Keys:** surrogate `transaction_id` (raw row index + 1). The source reference `trans_num` is UNIQUE.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| transaction_id | NUMBER(10) | No | PK `pk_transactions`; DEFAULT `seq_transactions.NEXTVAL` | Raw row index + 1, so any row can be traced back to the CSV. New payments get the next sequence number. |
| trans_num | CHAR(32) | No | `nn_transactions_trans_num`; UQ `uq_transactions_trans_num`; CK `ck_transactions_trans_num` (32 hex) | Reference from the source system. Unique, so the same payment can never be loaded twice. |
| account_id | NUMBER(10) | No | `nn_transactions_account_id`; FK `fk_transactions_accounts` | The card that paid. |
| merchant_id | NUMBER(10) | No | `nn_transactions_merchant_id`; FK `fk_transactions_merchants` | The shop that was paid. |
| trans_datetime | DATE | No | `nn_transactions_trans_datetime`; CK `ck_transactions_trans_datetime` (≥ 2000-01-01) | Date and time of the payment (DATE stores seconds). The check catches broken date conversions. |
| amount | NUMBER(10,2) | No | `nn_transactions_amount`; CK `ck_transactions_amount` (> 0) | Amount in USD with cents. A payment of zero or less is not a payment. |
| merch_lat | NUMBER(9,6) | Yes | CK `ck_transactions_merch_lat` (−90 to 90) | Where the purchase happened. Optional, because online payments may have no location. |
| merch_long | NUMBER(9,6) | Yes | CK `ck_transactions_merch_long` (−180 to 180) | As above. |
| is_fraud | NUMBER(1) | No | `nn_transactions_is_fraud`; CK `ck_transactions_is_fraud` (0, 1); DEFAULT 0 | The dataset's own label (1 = fraud). Used to measure how well the rules work. New payments start as 0 (not known to be fraud). |

### 2.7 FRAUD_RULES

**Purpose:** a detection rule applied by the PL/SQL package (Phase V).
**Normalization:** rule details would repeat on every flag. Keeping them here once removes that repetition. In 3NF.
**Keys:** surrogate `rule_id`; `rule_code` UNIQUE.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| rule_id | NUMBER(10) | No | PK `pk_fraud_rules`; DEFAULT `seq_fraud_rules.NEXTVAL` | Key used by FRAUD_FLAGS. |
| rule_code | VARCHAR2(30) | No | `nn_fraud_rules_rule_code`; UQ `uq_fraud_rules_rule_code`; CK `ck_fraud_rules_rule_code` (upper case) | Short code the PL/SQL looks rules up by, e.g. HIGH_AMOUNT. |
| rule_name | VARCHAR2(100) | No | `nn_fraud_rules_rule_name` | Readable name for reports. |
| description | VARCHAR2(400) | Yes | — | What the rule checks. |
| threshold_value | NUMBER(10,2) | Yes | CK `ck_fraud_rules_threshold_value` (> 0) | The number the rule compares against (3 = "3× the average", 1000 = "1,000 USD"). Empty for rules without a threshold. Changing it tunes the rule without changing code. |
| risk_weight | NUMBER(3) | No | `nn_fraud_rules_risk_weight`; CK `ck_fraud_rules_risk_weight` (1–100) | Points the rule adds to an account's risk score (Phase V function). |
| is_active | CHAR(1) | No | `nn_fraud_rules_is_active`; CK `ck_fraud_rules_is_active` (Y, N); DEFAULT 'Y' | Switches a rule off without deleting it, so its old flags keep their rule. New rules are active by default. |

### 2.8 FRAUD_FLAGS (junction table)

**Purpose:** records that a rule flagged a payment. One transaction can be flagged by many rules, and one rule flags many transactions, so this table resolves the **many-to-many** relationship between TRANSACTIONS and FRAUD_RULES, and adds the review status.
**Normalization:** every column describes one flag. In 3NF.
**Keys:** surrogate `flag_id`, because `rule_id` can become NULL (ON DELETE SET NULL), so `(transaction_id, rule_id)` cannot be the primary key. That pair is UNIQUE, so a rule flags a payment at most once.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| flag_id | NUMBER(10) | No | PK `pk_fraud_flags`; DEFAULT `seq_fraud_flags.NEXTVAL` | Key used by AUDIT_LOG. |
| transaction_id | NUMBER(10) | No | `nn_fraud_flags_transaction_id`; FK `fk_fraud_flags_transactions` (ON DELETE CASCADE); UQ `uq_fraud_flags_txn_rule` (with rule_id) | The flagged payment. |
| rule_id | NUMBER(10) | Yes | FK `fk_fraud_flags_fraud_rules` (ON DELETE SET NULL) | The rule that raised the flag. Nullable so the flag survives if the rule is deleted. |
| flag_reason | VARCHAR2(200) | No | `nn_fraud_flags_flag_reason` | Readable reason, e.g. "Amount 4.2x the account average". |
| flag_status | VARCHAR2(10) | No | `nn_fraud_flags_flag_status`; CK `ck_fraud_flags_flag_status` (OPEN, CONFIRMED, DISMISSED); DEFAULT 'OPEN' | Review state. Every new flag starts OPEN. |
| flagged_at | DATE | No | `nn_fraud_flags_flagged_at`; DEFAULT `SYSDATE` | When the flag was raised. Filled automatically. |
| reviewed_at | DATE | Yes | CK `ck_fraud_flags_reviewed_at` (≥ flagged_at) | When an analyst reviewed it. Cannot be before the flag was raised. |
| reviewed_by | VARCHAR2(30) | Yes | CK `ck_fraud_flags_reviewed_by` (filled exactly when reviewed_at is) | Who reviewed it. The check keeps the two review columns consistent: both empty or both filled. |

### 2.9 AUDIT_LOG

**Purpose:** history of every insert, update or delete on FRAUD_FLAGS, written by a trigger in Phase V.
**Normalization:** every column describes one change. In 3NF.
**Keys:** surrogate `audit_id`. `flag_id` is deliberately **not** a foreign key: if it were, deleting a flag would be blocked or would delete its own history.

| Column | Data type | Null? | Constraint | Why / description |
|---|---|---|---|---|
| audit_id | NUMBER(10) | No | PK `pk_audit_log`; DEFAULT `seq_audit_log.NEXTVAL` | Key of the log entry. |
| flag_id | NUMBER(10) | No | `nn_audit_log_flag_id` (no FK on purpose) | The flag that changed. Kept even after the flag is deleted. |
| action | VARCHAR2(6) | No | `nn_audit_log_action`; CK `ck_audit_log_action` (INSERT, UPDATE, DELETE) | What happened. |
| old_status | VARCHAR2(10) | Yes | CK `ck_audit_log_old_status` | Status before the change (empty on INSERT). |
| new_status | VARCHAR2(10) | Yes | CK `ck_audit_log_new_status` | Status after the change (empty on DELETE). |
| changed_by | VARCHAR2(128) | No | `nn_audit_log_changed_by`; DEFAULT `USER` | Database user who made the change. 128 is Oracle's maximum user-name length. |
| changed_at | TIMESTAMP | No | `nn_audit_log_changed_at`; DEFAULT `SYSTIMESTAMP` | When it happened. TIMESTAMP keeps fractions of a second, so changes in the same second stay in order. |

---

## 3. Referential actions in Oracle

| Rule | Oracle support | What happens when the parent changes | When and why to apply it |
|---|---|---|---|
| ON DELETE CASCADE | Supported | Deleting the parent row automatically deletes every child row that points to it, in the same statement. | When the child only has meaning as part of the parent, so keeping it alone would leave a broken record. Example: a fraud flag without its payment. |
| ON DELETE SET NULL | Supported (FK column must be nullable) | Deleting the parent keeps the child rows, but their foreign-key column is emptied (set to NULL). | When the child is still worth keeping on its own, but the link may disappear. Example: flags stay on record after their rule is retired. |
| NO ACTION / RESTRICT | NO ACTION is Oracle's default (no clause written). RESTRICT is not an Oracle keyword. | The delete of the parent is rejected (ORA-02292) as long as any child row points to it. Nothing is changed. | When losing the children would lose important history. The parent can only go after its children are dealt with on purpose. Example: an account with payments. |
| ON UPDATE CASCADE | Not supported in Oracle | Not available: an update of a parent key that has children is rejected (ORA-02292). | In MySQL or PostgreSQL it would copy a changed key to all children. In Oracle the design avoids changing keys (section 4). |

### Foreign-key decision table

| Foreign key | Child table | Parent table | Rule chosen | Why this rule |
|---|---|---|---|---|
| `fk_zip_codes_cities` | ZIP_CODES | CITIES | NO ACTION | A city must not disappear while ZIP codes (and through them accounts) point to it. |
| `fk_accounts_zip_codes` | ACCOUNTS | ZIP_CODES | NO ACTION | Deleting a ZIP code must not silently remove or orphan cardholders. |
| `fk_merchants_merchant_categories` | MERCHANTS | MERCHANT_CATEGORIES | NO ACTION | A category in use cannot be removed. Merchants must be moved to another category first. |
| `fk_transactions_accounts` | TRANSACTIONS | ACCOUNTS | NO ACTION | Payment history is evidence for fraud cases and must never be lost by deleting an account. |
| `fk_transactions_merchants` | TRANSACTIONS | MERCHANTS | NO ACTION | Same reason: payments must stay even if a merchant is closed. |
| `fk_fraud_flags_transactions` | FRAUD_FLAGS | TRANSACTIONS | **ON DELETE CASCADE** | A flag means nothing without its payment. If a payment is removed (e.g. loaded by mistake), its flags go with it. |
| `fk_fraud_flags_fraud_rules` | FRAUD_FLAGS | FRAUD_RULES | **ON DELETE SET NULL** | If a rule is deleted, analysts still need its flags and their review history. The flag stays with rule_id empty. (Normally rules are switched off with is_active = 'N'.) |
| *(AUDIT_LOG.flag_id)* | AUDIT_LOG | FRAUD_FLAGS | no foreign key | History must survive the deletion of the flag it describes. |

All three rules are demonstrated in `database/tests/09_cascade_tests.sql`.

### 4. Key updates without ON UPDATE CASCADE

Oracle has no ON UPDATE CASCADE, so updating a parent key that has children fails with ORA-02292. This design avoids the problem: every key that children point to is a surrogate number from a sequence, has no business meaning, and therefore never needs to change. Business values that might change (a merchant's name, a category code) are ordinary columns protected by UNIQUE constraints and can be updated freely. If a key ever had to change, it is done in one transaction: insert the parent with the new key, update the children to point to it, then delete the old parent. `09_cascade_tests.sql` shows this.

---

## 5. Indexes (all in FRAUD_IDX)

| Index | Table (columns) | Type | Why |
|---|---|---|---|
| `pk_*` (9) | primary keys | unique (from the constraint) | Created by each PRIMARY KEY, placed in FRAUD_IDX with `USING INDEX`. |
| `uq_*` (7) | unique keys | unique (from the constraint) | Created by each UNIQUE constraint. They also speed up lookups by card hash, trans_num and category code during the load. |
| `idx_zip_codes_city_id` | ZIP_CODES (city_id) | normal | Foreign key: join to CITIES, and avoids a full scan and lock of ZIP_CODES when a city is deleted. |
| `idx_accounts_zip_code` | ACCOUNTS (zip_code) | normal | Foreign key: join from an account to its location. |
| `idx_merchants_category_id` | MERCHANTS (category_id) | normal | Foreign key. The unique index starts with merchant_name, so it cannot serve searches by category. |
| `idx_transactions_account_datetime` | TRANSACTIONS (account_id, trans_datetime) | **composite** | Covers the foreign key (leading column) and returns one account's payments already in date order. This is the query behind the HIGH_AMOUNT rule and the risk score. |
| `idx_transactions_merchant_id` | TRANSACTIONS (merchant_id) | normal | Foreign key: reports per merchant and the join to MERCHANTS. |
| `idx_transactions_trans_day` | TRANSACTIONS (TRUNC(trans_datetime)) | **function-based** | The daily summary filters and groups by calendar day. A normal index on trans_datetime could not be used for `TRUNC(...) = day`. |
| `idx_fraud_flags_rule_id` | FRAUD_FLAGS (rule_id) | normal | Foreign key with ON DELETE SET NULL: without it, deleting a rule scans and locks the whole flag table. |
| *(covered)* | FRAUD_FLAGS (transaction_id) | — | Already the leading column of `uq_fraud_flags_txn_rule`, which serves the foreign key and the ON DELETE CASCADE. A second index would be redundant. |
| `idx_fraud_flags_flag_status` | FRAUD_FLAGS (flag_status) | normal | The analysts' queue and `vw_open_flags` filter on `flag_status = 'OPEN'`. |
| `idx_audit_log_flag_id` | AUDIT_LOG (flag_id) | normal | Show the history of one flag. |

**Execution plan comparison** (`03_indexes.sql`): `SELECT trans_datetime, amount FROM transactions WHERE account_id = 42 ORDER BY trans_datetime DESC`. Before the index, Oracle reads the whole table (TABLE ACCESS FULL on 555,719 rows, plus a SORT). After it, Oracle reads only that account's entries (INDEX RANGE SCAN DESCENDING on `idx_transactions_account_datetime`), with no sort and a much lower cost.

---

## 6. Views

| View | Kind | What it is for |
|---|---|---|
| `vw_transaction_details` | Reporting, **WITH READ ONLY** | One readable row per payment: masked card, home city and state, merchant, category and number of flags (6 tables joined). It feeds the dashboard. WITH READ ONLY was chosen because the view is key-preserved for TRANSACTIONS: without it, an UPDATE through the view would change real payments. |
| `vw_daily_fraud_summary` | Summary (GROUP BY day) | Payments, amount, real fraud and flagged payments per day. These are the same figures the Phase V daily-summary cursor reports. |
| `vw_category_fraud_rates` | Summary (GROUP BY category) | Fraud rate and average amount per merchant category. |
| `vw_open_flags` | Protected, **WITH CHECK OPTION** | The analysts' queue of OPEN flags. CHECK OPTION rejects any insert or update through the view that would make the row leave the view (ORA-01402), so the queue cannot be used to close a flag without the review procedure and the audit log. |

---

## 7. Staging tables (not part of the model)

| Table | Purpose |
|---|---|
| `STG_TRANSACTIONS` | The raw CSV as loaded by SQL*Loader. All 23 columns are VARCHAR2, so no row is rejected for its type. |
| `STG_REJECTED` | Rows that could not be converted, kept with the reason (not deleted). |
| `STG_CLEANING_LOG` | How many rows each cleaning step changed. |
| `STG_CLEAN` | Typed, cleaned, anonymised copy that `07_load_tables.sql` loads from. |
