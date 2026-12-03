# Keva_20251SEN240_credit-card-fraud-detection
# Credit Card Fraud Detection Rules with Oracle PL/SQL

**Student:** Nyirishema Kaliza Keva
**Student ID:** 20251SEN240
**Course:** INSY 8311, Database Programming (AUCA)
**Instructor:** Eric Maniraguha

## Problem Statement
Describe who loses money when fraudulent card payments go undetected, and why
manual checking is too slow. Keep it to one or two paragraphs.

## Objectives
**Main objective:** Build an Oracle database that flags unusual card transactions
using rules enforced in PL/SQL.

**Specific objectives:**
1. Store anonymized transactions, accounts, and fraud flags in 3NF tables.
2. Use a trigger to flag transactions whose amounts are unusually high for an account.
3. Use functions and procedures to calculate account risk scores.
4. Use cursors to produce a daily summary of flagged activity.
5. Provide an audit log of all changes to flags.

## Data Source
- **Dataset:** Credit Card Fraud Detection, Kaggle
- **Link:** //www.kaggle.com/datasets/kartik2112/fraud-detection
- **License:** [http://opendatacommons.org/licenses/dbcl/1.0/]
- **Size:** about 285,000 transactions
- **Note:** The dataset is anonymized. No personal information is used or stored.

## Innovation
**Option chosen:** Analytics layer / security dashboard
**Tool:** [Power BI or Grafana]
**What it does:** Shows flagged transactions, risk scores, and alerts from the
live Oracle database.
**How to run it:** See `innovation/README.md` (to be completed in Phase VII).

## Planned Tables
| Table | Purpose |
|-------|---------|
| ACCOUNTS | One row per cardholder account (anonymized ID) |
| TRANSACTIONS | One row per payment: amount, time, merchant category, label |
| FRAUD_FLAGS | Flags raised by rules, with reason and status |
| AUDIT_LOG | Records each insert, update, or delete on flags |

## Planned PL/SQL Features
| Feature | Use in this project |
|---------|---------------------|
| Trigger | Flags a transaction whose amount exceeds the account's average by a set factor |
| Function | Returns an account's risk score from recent flags |
| Procedure | Records a flag and writes to the audit log |
| Cursor | Loops through accounts to build the daily summary |
| Package | Groups the fraud rules and risk functions together |
| Exception handling | Handles missing accounts and invalid amounts |
## Phase I – Business Process Modeling

### Project Overview
[Briefly explain what your credit card fraud detection project does.]

### Business Process
[Briefly describe how a card transaction is checked and how suspicious transactions are handled.]

### Modeling Tool
[Write the tool you used to create your business process diagram.]

### Business Process Diagram
[Paste the published link to your diagram here.]

### Business Process Explanation
[Link to your explanation PDF in the repository.]

[Business Process Explanation](docs/business_process/business_process_explanation.pdf)

##  phase 2 
## Data Source
- **Dataset:** Credit Card Transactions Fraud Detection Dataset (Sparkov simulation), Kaggle
- **Link:** https://www.kaggle.com/datasets/kartik2112/fraud-detection
- **Licence:** CC0: Public Domain (confirm on the Kaggle page)
- **File used:** `data/raw/fraudTest.csv`, about 555,000 transactions from 2020 (exact count in the dataset card)
- **Note:** The data is simulated, so no real people are included. Names, streets and job titles are not loaded into the database, and card numbers are hashed.
- **Why not the ULB dataset:** it contains only PCA-transformed columns (V1–V28), with no card, merchant or category, so it cannot be normalised into related tables.

## Phase II – Data Sourcing, Normalization and Logical Design
| Deliverable | File |
|---|---|
| Raw data (unchanged) | [data/raw/fraudTest.csv](data/raw/) |
| Dataset card and quality report | [data/dataset_card.md](data/dataset_card.md) |
| Normalization UNF → 3NF and field mapping | [docs/design/normalization.md](docs/design/normalization.md) |
| Logical ERD (crow's foot) | [docs/design/erd.png](docs/design/erd.png) |
| Data dictionary | [docs/design/data_dictionary.md](docs/design/data_dictionary.md) |
| Profiling script | [scripts/phase2_profile.py](scripts/phase2_profile.py) |

**Tables (3NF):** CITIES, ZIP_CODES, ACCOUNTS, MERCHANT_CATEGORIES, MERCHANTS, TRANSACTIONS, FRAUD_RULES, FRAUD_FLAGS (junction), AUDIT_LOG.

To reproduce: `pip install pandas` then `python scripts/phase2_profile.py`. To trace one raw record into the tables: `python scripts/phase2_profile.py --trace 0`.



