<!-- Replace the "Data Source" section of README.md with this, and add the Phase II section after Phase I. -->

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
