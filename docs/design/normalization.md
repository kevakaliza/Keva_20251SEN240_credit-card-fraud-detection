# Phase II: Normalization (UNF → 1NF → 2NF → 3NF)

**Raw file:** `data/raw/fraudTest.csv` (see `data/dataset_card.md`)
**Result:** 9 tables in Third Normal Form. Six are built from the raw data and three are filled by the PL/SQL fraud rules.

The sample rows in this document are real rows from the raw file. `scripts/phase2_profile.py` copies them in, using the first card in the file (its first three payments) and one payment by a second card.

---

## 1. Starting point

The download is one wide CSV with 23 columns per row. Every row repeats information that belongs to something other than the payment:

| Values that repeat in every row of… | Columns | Becomes |
|---|---|---|
| the same card | first, last, gender, street, city, state, zip, lat, long, city_pop, job, dob | **ACCOUNTS** |
| the same ZIP code | city, state, lat, long | **ZIP_CODES** |
| the same city | city_pop | **CITIES** |
| the same merchant | category | **MERCHANTS** |
| the same category | category text (14 values) | **MERCHANT_CATEGORIES** |
| nothing, unique to the payment | trans_num, date-time, amt, merch_lat, merch_long, is_fraud | **TRANSACTIONS** |

The project also needs three tables that the raw file does not contain:

- **FRAUD_RULES**: the rules the PL/SQL package applies, such as "amount is 3× the account average".
- **FRAUD_FLAGS**: one transaction can be flagged by many rules, and one rule flags many transactions. This **many-to-many** relationship is resolved by FRAUD_FLAGS as a junction table.
- **AUDIT_LOG**: one row for every insert, update or delete on FRAUD_FLAGS.

---

## 2. UNF: Unnormalized form

The data is shown here the way a card statement holds it: one record per card, with that card's payments as a **repeating group** inside a single field.

<!-- AUTO:unf:start -->
| cc_num | first | last | gender | street | city | state | zip | lat | long | city_pop | job | dob | transactions (trans_num / date-time / merchant / category / amt / is_fraud) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 2291163933867244 | Jeff | Elliott | M | 351 Darlene Green | Columbia | SC | 29209 | 33.9659 | -80.9355 | 333497 | Mechanical engineer | 1968-03-19 | 2da90c7d… / 2020-06-21 12:14:25 / fraud_Kirlin and Sons / personal_care / 2.86 / 0<br>2ba65201… / 2020-06-21 15:39:04 / fraud_Goyette-Gerhold / kids_pets / 17.15 / 0<br>373feae8… / 2020-06-22 15:24:57 / fraud_Abernathy and Sons / food_dining / 89.55 / 0 |
| 3573030041201292 | Joanne | Williams | F | 3638 Marsh Union | Altonah | UT | 84002 | 40.3207 | -110.436 | 302 | Sales professional, IT | 1990-01-17 | 324cc204… / 2020-06-21 12:14:33 / fraud_Sporer-Keebler / personal_care / 29.84 / 0 |
<!-- AUTO:unf:end -->

**Problem:** the `transactions` field holds a list of values, so it is not atomic, and the list grows with every payment.

---

## 3. 1NF: First normal form

**Change:** the repeating group is removed. There is now one row per payment, and every cell holds a single value.
**Key:** (`cc_num`, `trans_num`)

<!-- AUTO:1nf:start -->
| cc_num | trans_num | trans_date_trans_time | unix_time | merchant | category | amt | merch_lat | merch_long | is_fraud | first | last | gender | street | city | state | zip | lat | long | city_pop | job | dob |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 2291163933867244 | 2da90c7d74bd46a0caf3777415b3ebd3 | 2020-06-21 12:14:25 | 1371816865 | fraud_Kirlin and Sons | personal_care | 2.86 | 33.986391 | -81.200714 | 0 | Jeff | Elliott | M | 351 Darlene Green | Columbia | SC | 29209 | 33.9659 | -80.9355 | 333497 | Mechanical engineer | 1968-03-19 |
| 2291163933867244 | 2ba65201d0c9119227e27b6640ff4415 | 2020-06-21 15:39:04 | 1371829144 | fraud_Goyette-Gerhold | kids_pets | 17.15 | 34.235448 | -81.649282 | 0 | Jeff | Elliott | M | 351 Darlene Green | Columbia | SC | 29209 | 33.9659 | -80.9355 | 333497 | Mechanical engineer | 1968-03-19 |
| 2291163933867244 | 373feae82bc309c74b479ffd50b5934b | 2020-06-22 15:24:57 | 1371914697 | fraud_Abernathy and Sons | food_dining | 89.55 | 34.667974 | -81.204201 | 0 | Jeff | Elliott | M | 351 Darlene Green | Columbia | SC | 29209 | 33.9659 | -80.9355 | 333497 | Mechanical engineer | 1968-03-19 |
| 3573030041201292 | 324cc204407e99f51b0d6ca0055005e7 | 2020-06-21 12:14:33 | 1371816873 | fraud_Sporer-Keebler | personal_care | 29.84 | 39.450497999999996 | -109.960431 | 0 | Joanne | Williams | F | 3638 Marsh Union | Altonah | UT | 84002 | 40.3207 | -110.436 | 302 | Sales professional, IT | 1990-01-17 |
<!-- AUTO:1nf:end -->

**Dependency removed:** the *repeating group* of payments was removed by giving each payment its own row, which makes every column atomic.

**Problem that remains:** the cardholder's details are copied onto every payment that card makes. The dataset card counts how many payments each card has.

---

## 4. 2NF: Second normal form

**Change:** columns that depend on only **part** of the key are moved to their own table.

The cardholder columns (first, last, gender, street, city, state, zip, lat, long, city_pop, job, dob) depend on `cc_num` alone, not on the payment. They move to **ACCOUNT**, which is stored once per card. The payment columns depend on the whole key and stay in **TRANSACTION**.

**ACCOUNT** (key: `cc_num`)

<!-- AUTO:2nf_card:start -->
| cc_num | first | last | gender | street | city | state | zip | lat | long | city_pop | job | dob |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 2291163933867244 | Jeff | Elliott | M | 351 Darlene Green | Columbia | SC | 29209 | 33.9659 | -80.9355 | 333497 | Mechanical engineer | 1968-03-19 |
| 3573030041201292 | Joanne | Williams | F | 3638 Marsh Union | Altonah | UT | 84002 | 40.3207 | -110.436 | 302 | Sales professional, IT | 1990-01-17 |
<!-- AUTO:2nf_card:end -->

**TRANSACTION** (key: `cc_num`, `trans_num`)

<!-- AUTO:2nf_txn:start -->
| cc_num | trans_num | trans_date_trans_time | unix_time | merchant | category | amt | merch_lat | merch_long | is_fraud |
|---|---|---|---|---|---|---|---|---|---|
| 2291163933867244 | 2da90c7d74bd46a0caf3777415b3ebd3 | 2020-06-21 12:14:25 | 1371816865 | fraud_Kirlin and Sons | personal_care | 2.86 | 33.986391 | -81.200714 | 0 |
| 2291163933867244 | 2ba65201d0c9119227e27b6640ff4415 | 2020-06-21 15:39:04 | 1371829144 | fraud_Goyette-Gerhold | kids_pets | 17.15 | 34.235448 | -81.649282 | 0 |
| 2291163933867244 | 373feae82bc309c74b479ffd50b5934b | 2020-06-22 15:24:57 | 1371914697 | fraud_Abernathy and Sons | food_dining | 89.55 | 34.667974 | -81.204201 | 0 |
| 3573030041201292 | 324cc204407e99f51b0d6ca0055005e7 | 2020-06-21 12:14:33 | 1371816873 | fraud_Sporer-Keebler | personal_care | 29.84 | 39.450497999999996 | -109.960431 | 0 |
<!-- AUTO:2nf_txn:end -->

**Dependency removed:** a *partial dependency*. Cardholder details depend only on `cc_num`, which is part of the composite key, so they moved to ACCOUNT.

> Note: `trans_num` is unique on its own (checked in the dataset card), so it is also a candidate key of TRANSACTION. In 3NF a surrogate `transaction_id` becomes the primary key, `trans_num` is kept as a unique column, and `cc_num` becomes a foreign key through `account_id`.

---

## 5. 3NF: Third normal form

**Change:** columns that depend on another **non-key** column are moved out. Each split below is backed by a dependency check in the dataset card.

### 5.1 In TRANSACTION

| Transitive dependency | Split |
|---|---|
| `trans_num → merchant → category` | Merchant details move to **MERCHANTS** (merchant name + category). Category is a repeated value with 14 codes, so it gets its own lookup, **MERCHANT_CATEGORIES**. |

> **Finding from the data:** 7 of the 693 merchant names appear under two categories. The generator reused the same fake company name in two category lists, so these are different merchants. A merchant is therefore identified by **(merchant name, category)**: each MERCHANTS row has exactly one category, and `merchant_name` is unique only together with `category_id`. This gives 700 merchants. The dependency `merchant → category` still holds once a merchant is defined this way, so MERCHANTS stays in 3NF.
| `trans_num → trans_date_trans_time → unix_time` | `unix_time` is just another form of the date-time, and the quality check shows it does not even agree with it. It is **dropped**, not split. |

`merch_lat` and `merch_long` **stay** in TRANSACTIONS. The dependency check shows that one merchant appears at many different coordinates, so the location belongs to the purchase, not to the merchant.

### 5.2 In ACCOUNT

| Transitive dependency | Split |
|---|---|
| `cc_num → zip → city, state, lat, long` | ZIP code details move to **ZIP_CODES**. ACCOUNTS keeps only `zip_code` as a foreign key. |
| `zip → (city, state) → city_pop` | Population belongs to the city, so it moves to **CITIES**, and ZIP_CODES points to the city. |

**Dependency removed:** *transitive dependencies*. Category depended on the merchant rather than the payment, and the city, state, coordinates and population depended on the ZIP code or city rather than the card. Each moved to the table of the attribute it actually depends on.

### 5.3 Final 3NF tables with real rows

At this step the design also applies the anonymisation decisions from the field mapping (section 7):

- Surrogate keys replace text keys.
- Names, street and job are not loaded.
- `cc_num` becomes `card_hash` + `card_last4`.
- `dob` becomes `birth_year`.

IDs are numbered in the order values first appear in the file, which is how Phase IV will load them.

**CITIES**

<!-- AUTO:3nf_cities:start -->
| city_id | city_name | state_code | population |
|---|---|---|---|
| 1 | Columbia | SC | 333497 |
| 2 | Altonah | UT | 302 |
<!-- AUTO:3nf_cities:end -->

**ZIP_CODES**

<!-- AUTO:3nf_zips:start -->
| zip_code | city_id | latitude | longitude |
|---|---|---|---|
| 29209 | 1 | 33.9659 | -80.9355 |
| 84002 | 2 | 40.3207 | -110.436 |
<!-- AUTO:3nf_zips:end -->

**ACCOUNTS**

<!-- AUTO:3nf_accounts:start -->
| account_id | card_hash | card_last4 | gender | birth_year | zip_code |
|---|---|---|---|---|---|
| 1 | cc6c29f3a68db9ec | 7244 | M | 1968 | 29209 |
| 2 | b47e8dca60eb54c7 | 1292 | F | 1990 | 84002 |
<!-- AUTO:3nf_accounts:end -->

**MERCHANT_CATEGORIES**

<!-- AUTO:3nf_categories:start -->
| category_id | category_code |
|---|---|
| 1 | personal_care |
| 5 | kids_pets |
| 7 | food_dining |
<!-- AUTO:3nf_categories:end -->

**MERCHANTS**

<!-- AUTO:3nf_merchants:start -->
| merchant_id | merchant_name | category_id |
|---|---|---|
| 1 | Kirlin and Sons | 1 |
| 334 | Goyette-Gerhold | 5 |
| 329 | Abernathy and Sons | 7 |
| 2 | Sporer-Keebler | 1 |
<!-- AUTO:3nf_merchants:end -->

**TRANSACTIONS**

<!-- AUTO:3nf_txn:start -->
| transaction_id | trans_num | account_id | merchant_id | trans_datetime | amount | merch_lat | merch_long | is_fraud |
|---|---|---|---|---|---|---|---|---|
| 1 | 2da90c7d74bd46a0caf3777415b3ebd3 | 1 | 1 | 2020-06-21 12:14:25 | 2.86 | 33.986391 | -81.200714 | 0 |
| 607 | 2ba65201d0c9119227e27b6640ff4415 | 1 | 334 | 2020-06-21 15:39:04 | 17.15 | 34.235448 | -81.649282 | 0 |
| 4325 | 373feae82bc309c74b479ffd50b5934b | 1 | 329 | 2020-06-22 15:24:57 | 89.55 | 34.667974 | -81.204201 | 0 |
| 2 | 324cc204407e99f51b0d6ca0055005e7 | 2 | 2 | 2020-06-21 12:14:33 | 29.84 | 39.450497999999996 | -109.960431 | 0 |
<!-- AUTO:3nf_txn:end -->

### 5.4 Tables filled by the system (not from the raw file)

These tables are already in 3NF because every column depends only on the table's own key.

| Table | Key | Columns | Why it is separate |
|---|---|---|---|
| FRAUD_RULES | rule_id | rule_code, rule_name, description, threshold_value, risk_weight, is_active | One rule applies to many transactions. Storing rule details on each flag would repeat them. |
| FRAUD_FLAGS | flag_id | transaction_id (FK), rule_id (FK), flag_reason, flag_status, flagged_at, reviewed_at, reviewed_by | Junction table resolving TRANSACTIONS ⟷ FRAUD_RULES (many-to-many). (transaction_id, rule_id) is unique. |
| AUDIT_LOG | audit_id | flag_id, action, old_status, new_status, changed_by, changed_at | History of changes to flags. `flag_id` is recorded but not enforced as a foreign key, so history survives when a flag is deleted. |

---

## 6. Final schema (3NF)

```
CITIES              (city_id PK, city_name, state_code, population)                 UNIQUE(city_name, state_code)
ZIP_CODES           (zip_code PK, city_id FK→CITIES, latitude, longitude)
ACCOUNTS            (account_id PK, card_hash UNIQUE, card_last4, gender, birth_year, zip_code FK→ZIP_CODES)
MERCHANT_CATEGORIES (category_id PK, category_code UNIQUE)
MERCHANTS           (merchant_id PK, merchant_name, category_id FK→MERCHANT_CATEGORIES)    UNIQUE(merchant_name, category_id)
TRANSACTIONS        (transaction_id PK, trans_num UNIQUE, account_id FK→ACCOUNTS, merchant_id FK→MERCHANTS,
                     trans_datetime, amount, merch_lat, merch_long, is_fraud)
FRAUD_RULES         (rule_id PK, rule_code UNIQUE, rule_name, description, threshold_value, risk_weight, is_active)
FRAUD_FLAGS         (flag_id PK, transaction_id FK→TRANSACTIONS, rule_id FK→FRAUD_RULES, flag_reason,
                     flag_status, flagged_at, reviewed_at, reviewed_by)                UNIQUE(transaction_id, rule_id)
AUDIT_LOG           (audit_id PK, flag_id, action, old_status, new_status, changed_by, changed_at)
```

---

## 7. Field mapping (raw column → target)

Every raw column is either mapped to a target column or dropped, with the reason. The *Conversion* column becomes the Phase IV cleaning checklist.

| # | Raw field | Target table.column | Conversion needed in Phase IV |
|---|---|---|---|
| 0 | *(unnamed index)* | TRANSACTIONS.transaction_id (index + 1) | text → NUMBER; +1 so IDs start at 1 |
| 1 | trans_date_trans_time | TRANSACTIONS.trans_datetime | text `YYYY-MM-DD HH24:MI:SS` → DATE/TIMESTAMP |
| 2 | cc_num | ACCOUNTS.card_hash, ACCOUNTS.card_last4; links rows to ACCOUNTS.account_id | text → SHA-256 hash (first 16 hex chars) + last 4 digits; full number **not stored** |
| 3 | merchant | MERCHANTS.merchant_name | strip the `fraud_` prefix (generator artefact); trim; deduplicate on (name, category), since 7 names are reused across 2 categories |
| 4 | category | MERCHANT_CATEGORIES.category_code | trim; deduplicate; MERCHANTS.category_id gets the lookup ID |
| 5 | amt | TRANSACTIONS.amount | text → NUMBER (2 decimals); reject ≤ 0 |
| 6 | first | **dropped** | personal name; not needed by any rule |
| 7 | last | **dropped** | personal name; not needed by any rule |
| 8 | gender | ACCOUNTS.gender | check only `F`/`M` |
| 9 | street | **dropped** | street address; personal data |
| 10 | city | CITIES.city_name | trim; check one spelling per city |
| 11 | state | CITIES.state_code | trim; uppercase; 2 letters |
| 12 | zip | ZIP_CODES.zip_code, ACCOUNTS.zip_code | keep as **text**, left-padded to 5 digits (`01001` loses its leading zero as a number) |
| 13 | lat | ZIP_CODES.latitude | text → NUMBER |
| 14 | long | ZIP_CODES.longitude | text → NUMBER |
| 15 | city_pop | CITIES.population | text → NUMBER (integer) |
| 16 | job | **dropped** | not used by any rule; with gender, birth year and ZIP it could help identify a person |
| 17 | dob | ACCOUNTS.birth_year | text → DATE, then keep the year only (anonymisation) |
| 18 | trans_num | TRANSACTIONS.trans_num | keep as text; must be unique |
| 19 | unix_time | **dropped** | duplicates `trans_date_trans_time`, and the dataset card shows the two disagree |
| 20 | merch_lat | TRANSACTIONS.merch_lat | text → NUMBER |
| 21 | merch_long | TRANSACTIONS.merch_long | text → NUMBER |
| 22 | is_fraud | TRANSACTIONS.is_fraud | text → NUMBER(1); check only 0/1. This is the dataset's own label, **not** a rule flag. |

The raw data does **not** feed FRAUD_RULES, FRAUD_FLAGS or AUDIT_LOG. They are filled by the PL/SQL package and triggers.

### Cleaning checklist for Phase IV

1. Convert `trans_date_trans_time` to DATE and `dob` to a year.
2. Convert `amt`, `lat`, `long`, `merch_lat`, `merch_long`, `city_pop` and `is_fraud` from text to NUMBER.
3. Keep `zip` as text and left-pad it to 5 digits.
4. Strip `fraud_` from merchant names, and trim spaces in every text column. Load MERCHANTS as distinct (name, category) pairs.
5. Hash `cc_num`, keep the last 4 digits, and do not store the full number.
6. Drop `first`, `last`, `street`, `job` and `unix_time`.
7. Load in this order: CITIES → ZIP_CODES → ACCOUNTS → MERCHANT_CATEGORIES → MERCHANTS → TRANSACTIONS.
8. Fix any issue counted in the dataset card's quality table, such as duplicates, bad dates, spelling variants or non-numeric values.

---

## 8. If a dependency check fails

The design depends on the checks in the dataset card. If the script reports violations:

- **merchant → category fails:** a merchant name appears under more than one category. **This happened (7 names).** Resolution used: identify a merchant by (name, category), with `UNIQUE(merchant_name, category_id)` in MERCHANTS (see 5.1).
- **zip → city, state or zip → lat, long fails:** some ZIP codes map to more than one city or location. Drop ZIP_CODES, put `zip_code`, `latitude`, `longitude` and `city_id` directly in ACCOUNTS, and note it here.
- **city, state → city_pop fails:** population changes within a city. Move `population` to ZIP_CODES.
- **cc_num → cardholder columns fails:** one card has two different holders. Report it as a quality issue and decide in Phase IV which version to keep.

---

## 9. In-class demo (5 minutes)

1. Open `data/raw/fraudTest.csv` and pick a row, for example the first data row (index 0).
2. Run `python scripts/phase2_profile.py --trace 0`. It prints every raw value next to the table and column it goes to, with the generated IDs.
3. Walk the row through the forms in this document: UNF, then 1NF (its own row), then 2NF (the card details go to ACCOUNT), then 3NF (the ZIP to ZIP_CODES, the city to CITIES, the merchant to MERCHANTS, the category to MERCHANT_CATEGORIES).
4. Point out the dropped fields (`first`, `last`, `street`, `job`, `unix_time`) and why each was dropped.
5. Finish on `erd.png`.
