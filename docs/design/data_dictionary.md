# Data Dictionary (logical design)

Oracle data types and sizes are added in Phase IV.

**Key:** PK = primary key · FK = foreign key · Req = value required (NOT NULL) · Unique = no two rows may share the value

---

## CITIES
One row per city where cardholders live.

| Column | Key | Meaning | Req | Unique |
|---|---|---|---|---|
| city_id | PK | Surrogate identifier for the city | Yes | Yes |
| city_name | | City name as given in the data | Yes | With state_code |
| state_code | | Two-letter US state code | Yes | With city_name |
| population | | Population of the city | No | No |

Unique together: (city_name, state_code). Two states can each have a city with the same name.

## ZIP_CODES
One row per ZIP code, with its location.

| Column | Key | Meaning | Req | Unique |
|---|---|---|---|---|
| zip_code | PK | Five-digit ZIP code, stored as text | Yes | Yes |
| city_id | FK → CITIES | City the ZIP code belongs to | Yes | No |
| latitude | | Latitude of the ZIP area | Yes | No |
| longitude | | Longitude of the ZIP area | Yes | No |

## ACCOUNTS
One row per card account (anonymised cardholder).

| Column | Key | Meaning | Req | Unique |
|---|---|---|---|---|
| account_id | PK | Surrogate identifier for the account | Yes | Yes |
| card_hash | | One-way hash of the card number, used to match rows without storing the number | Yes | Yes |
| card_last4 | | Last four digits of the card, for display | Yes | No |
| gender | | `F` or `M` | Yes | No |
| birth_year | | Cardholder's year of birth | No | No |
| zip_code | FK → ZIP_CODES | Home ZIP code of the cardholder | Yes | No |

## MERCHANT_CATEGORIES
Lookup of merchant categories (14 in the data).

| Column | Key | Meaning | Req | Unique |
|---|---|---|---|---|
| category_id | PK | Surrogate identifier for the category | Yes | Yes |
| category_code | | Category name, e.g. `grocery_pos`, `shopping_net` (`_net` = online, `_pos` = in person) | Yes | Yes |

## MERCHANTS
One row per merchant.

| Column | Key | Meaning | Req | Unique |
|---|---|---|---|---|
| merchant_id | PK | Surrogate identifier for the merchant | Yes | Yes |
| merchant_name | | Merchant name with the `fraud_` generator prefix removed | Yes | With category_id |
| category_id | FK → MERCHANT_CATEGORIES | The merchant's category | Yes | With merchant_name |

Unique together: (merchant_name, category_id). Seven names in the data are used by two different merchants in different categories.

## TRANSACTIONS
One row per card payment.

| Column | Key | Meaning | Req | Unique |
|---|---|---|---|---|
| transaction_id | PK | Surrogate identifier (raw row index + 1) | Yes | Yes |
| trans_num | | Transaction reference from the source data | Yes | Yes |
| account_id | FK → ACCOUNTS | Card that made the payment | Yes | No |
| merchant_id | FK → MERCHANTS | Merchant that was paid | Yes | No |
| trans_datetime | | Date and time of the payment | Yes | No |
| amount | | Amount paid in US dollars; must be greater than 0 | Yes | No |
| merch_lat | | Latitude where the purchase happened | No | No |
| merch_long | | Longitude where the purchase happened | No | No |
| is_fraud | | Label from the dataset: 1 = fraud, 0 = legitimate. Used to test the rules, **not** set by them. | Yes | No |

## FRAUD_RULES
The detection rules the PL/SQL package applies.

| Column | Key | Meaning | Req | Unique |
|---|---|---|---|---|
| rule_id | PK | Surrogate identifier for the rule | Yes | Yes |
| rule_code | | Short code, e.g. `HIGH_AMOUNT` | Yes | Yes |
| rule_name | | Readable name of the rule | Yes | No |
| description | | What the rule checks | No | No |
| threshold_value | | Number the rule compares against, e.g. 3 = "3× the account average" | No | No |
| risk_weight | | Points this rule adds to an account's risk score | Yes | No |
| is_active | | Y/N: whether the rule is currently applied | Yes | No |

## FRAUD_FLAGS
Junction table: which rules flagged which transactions (resolves TRANSACTIONS ⟷ FRAUD_RULES, many-to-many).

| Column | Key | Meaning | Req | Unique |
|---|---|---|---|---|
| flag_id | PK | Surrogate identifier for the flag | Yes | Yes |
| transaction_id | FK → TRANSACTIONS | Transaction that was flagged | Yes | With rule_id |
| rule_id | FK → FRAUD_RULES | Rule that raised the flag | Yes | With transaction_id |
| flag_reason | | Explanation, e.g. "amount 4.2× account average" | Yes | No |
| flag_status | | `OPEN`, `CONFIRMED` or `DISMISSED` | Yes | No |
| flagged_at | | When the flag was raised | Yes | No |
| reviewed_at | | When an analyst reviewed it | No | No |
| reviewed_by | | Who reviewed it | No | No |

Unique together: (transaction_id, rule_id). A rule flags a given transaction at most once.

## AUDIT_LOG
History of every change to FRAUD_FLAGS.

| Column | Key | Meaning | Req | Unique |
|---|---|---|---|---|
| audit_id | PK | Surrogate identifier for the log entry | Yes | Yes |
| flag_id | | Flag that changed. Recorded but **not** enforced as a FK, so the log keeps entries for deleted flags. | Yes | No |
| action | | `INSERT`, `UPDATE` or `DELETE` | Yes | No |
| old_status | | flag_status before the change (empty on INSERT) | No | No |
| new_status | | flag_status after the change (empty on DELETE) | No | No |
| changed_by | | Database user who made the change | Yes | No |
| changed_at | | When the change happened | Yes | No |

---

## Relationships

| Parent | Child | Cardinality | Optionality | Meaning |
|---|---|---|---|---|
| CITIES | ZIP_CODES | 1 : many | Each ZIP code has exactly one city; a city has zero or more ZIP codes | ZIP code lies in a city |
| ZIP_CODES | ACCOUNTS | 1 : many | Each account has exactly one home ZIP code; a ZIP code has zero or more accounts | Cardholder lives in a ZIP area |
| ACCOUNTS | TRANSACTIONS | 1 : many | Each transaction has exactly one account; an account has zero or more transactions | Card makes payments |
| MERCHANT_CATEGORIES | MERCHANTS | 1 : many | Each merchant has exactly one category; a category has zero or more merchants | Merchant is classified |
| MERCHANTS | TRANSACTIONS | 1 : many | Each transaction has exactly one merchant; a merchant has zero or more transactions | Merchant is paid |
| TRANSACTIONS | FRAUD_FLAGS | 1 : many | Each flag has exactly one transaction; a transaction has zero or more flags | Transaction is flagged |
| FRAUD_RULES | FRAUD_FLAGS | 1 : many | Each flag has exactly one rule; a rule has zero or more flags | Rule raises flags |
| FRAUD_FLAGS | AUDIT_LOG | 1 : many (not enforced) | Each log entry refers to one flag; a flag has one or more log entries | Changes to a flag are logged |
