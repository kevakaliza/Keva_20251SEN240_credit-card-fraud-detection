#!/usr/bin/env python3
# ============================================================================
# INSY 8311 - Database Development with PL/SQL | Capstone Phase II
# Student    : Nyirishema Kaliza Keva
# Student ID : 20251SEN240
# Group      : Tuesday (tue)
# Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
# Script     : scripts/phase2_profile.py
# Purpose    : Profile data/raw/fraudTest.csv and fill the facts, quality
#              and dependency tables of data/dataset_card.md
# ============================================================================
"""
Phase II helper for the Credit Card Fraud Detection project (INSY 8311).

It reads the raw file in data/raw/ WITHOUT changing it, and:
  1. counts data-quality issues and writes them into data/dataset_card.md
  2. checks the functional dependencies the 3NF design relies on
  3. writes real sample rows for every normal form into docs/design/normalization.md
  4. --trace N : prints where every value of raw row N ends up (for the in-class demo)

Usage (from the repository root):
    pip install pandas
    python scripts/phase2_profile.py              # profile + fill the docs
    python scripts/phase2_profile.py --trace 0    # demo: follow raw row 0 into the 3NF tables

Only the blocks between <!-- AUTO:xxx:start --> and <!-- AUTO:xxx:end --> are rewritten.
"""
import argparse
import hashlib
import sys
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "data" / "raw" / "fraudTest.csv"
CARD = ROOT / "data" / "dataset_card.md"
NORM = ROOT / "docs" / "design" / "normalization.md"

TEXT_COLS = ["merchant", "category", "first", "last", "gender", "street",
             "city", "state", "job", "trans_num"]
HOLDER_COLS = ["first", "last", "gender", "street", "city", "state", "zip",
               "lat", "long", "city_pop", "job", "dob"]
TXN_COLS = ["trans_num", "trans_date_trans_time", "unix_time", "merchant",
            "category", "amt", "merch_lat", "merch_long", "is_fraud"]


# --------------------------------------------------------------------------- helpers
def load(path: Path) -> pd.DataFrame:
    if not path.exists():
        sys.exit(f"Raw file not found: {path}\nDownload fraudTest.csv from Kaggle and put it in data/raw/.")
    # Read everything as text so we see the file exactly as stored.
    df = pd.read_csv(path, dtype=str, keep_default_na=False)
    first = df.columns[0]
    if first.startswith("Unnamed") or first == "":
        df = df.rename(columns={first: "row_index"})
    return df


def md_table(rows, headers) -> str:
    def cell(v):
        return str(v).replace("|", "\\|").replace("\n", "<br>")
    out = ["| " + " | ".join(headers) + " |", "|" + "---|" * len(headers)]
    for r in rows:
        out.append("| " + " | ".join(cell(v) for v in r) + " |")
    return "\n".join(out)


def fill(path: Path, name: str, content: str) -> None:
    text = path.read_text(encoding="utf-8")
    start, end = f"<!-- AUTO:{name}:start -->", f"<!-- AUTO:{name}:end -->"
    if start not in text or end not in text:
        print(f"  ! markers for '{name}' not found in {path.name}; skipped")
        return
    before = text.split(start)[0]
    after = text.split(end)[1]
    path.write_text(f"{before}{start}\n{content}\n{end}{after}", encoding="utf-8")


def card_hash(cc: str) -> str:
    return hashlib.sha256(cc.encode()).hexdigest()[:16]


def strip_prefix(m: str) -> str:
    return m[6:] if m.startswith("fraud_") else m


# --------------------------------------------------------------------------- surrogate keys
def build_keys(df):
    """IDs in order of first appearance in the file, so Phase IV can load them the same way."""
    keys = {}
    keys["account"] = {cc: i + 1 for i, cc in enumerate(pd.unique(df["cc_num"]))}
    cities = df[["city", "state"]].drop_duplicates()
    keys["city"] = {(r.city, r.state): i + 1 for i, r in enumerate(cities.itertuples())}
    keys["category"] = {c: i + 1 for i, c in enumerate(pd.unique(df["category"]))}
    merchants = df[["merchant", "category"]].drop_duplicates()
    keys["merchant"] = {(r.merchant, r.category): i + 1 for i, r in enumerate(merchants.itertuples())}
    return keys


# --------------------------------------------------------------------------- quality
def quality(df, path):
    q = []  # (check, count, note)
    n = len(df)
    data_cols = [c for c in df.columns if c != "row_index"]

    empties = {c: int((df[c].str.strip() == "").sum()) for c in data_cols}
    total_empty = sum(empties.values())
    worst = ", ".join(f"{c}: {v}" for c, v in empties.items() if v) or "none"
    q.append(("Empty / missing cells (all columns)", total_empty, worst))

    q.append(("Exact duplicate rows (ignoring the index column)",
              int(df.duplicated(subset=data_cols).sum()), ""))
    q.append(("Duplicate trans_num values", int(df["trans_num"].duplicated().sum()),
              "trans_num should be unique"))
    q.append(("Duplicate (cc_num, trans_num) pairs",
              int(df.duplicated(subset=["cc_num", "trans_num"]).sum()), "1NF key check"))

    ts = pd.to_datetime(df["trans_date_trans_time"], format="%Y-%m-%d %H:%M:%S", errors="coerce")
    q.append(("trans_date_trans_time not a valid date-time", int(ts.isna().sum()),
              f"stored as text; range {ts.min()} to {ts.max()}"))

    ux = pd.to_datetime(pd.to_numeric(df["unix_time"], errors="coerce"), unit="s", errors="coerce")
    gap_days = (ts - ux).dt.total_seconds() / 86400
    off = int((gap_days.abs() > 1).sum())
    q.append(("unix_time disagrees with trans_date_trans_time by > 1 day", off,
              f"median gap {gap_days.median():.0f} days; unix_time will be dropped"))

    dob = pd.to_datetime(df["dob"], format="%Y-%m-%d", errors="coerce")
    q.append(("dob not a valid date", int(dob.isna().sum()), "stored as text"))

    amt = pd.to_numeric(df["amt"], errors="coerce")
    q.append(("amt not numeric", int(amt.isna().sum()),
              f"min {amt.min()}, max {amt.max()}, median {amt.median()}"))
    q.append(("amt <= 0", int((amt <= 0).sum()), ""))

    cc_bad = int((~df["cc_num"].str.fullmatch(r"\d+")).sum())
    lengths = df.drop_duplicates("cc_num")["cc_num"].str.len().value_counts().sort_index()
    q.append(("cc_num not all digits", cc_bad,
              "distinct cards by digit count: " + ", ".join(f"{k} digits: {v}" for k, v in lengths.items())))

    bad_label = int((~df["is_fraud"].isin(["0", "1"])).sum())
    fraud = int((df["is_fraud"] == "1").sum())
    q.append(("is_fraud not 0 or 1", bad_label, f"fraud rows: {fraud} ({fraud / n:.2%})"))

    pref_rows = int(df["merchant"].str.startswith("fraud_").sum())
    q.append(('merchant names starting with "fraud_"', pref_rows,
              f"{df['merchant'].nunique()} distinct merchants; prefix is a generator artefact, not a label"))

    ws = {c: int((df[c] != df[c].str.strip()).sum()) for c in TEXT_COLS}
    q.append(("Text cells with leading/trailing spaces", sum(ws.values()),
              ", ".join(f"{c}: {v}" for c, v in ws.items() if v) or "none"))

    c = df.drop_duplicates(["city", "state"])
    spell = c.assign(k=c["city"].str.lower().str.strip()).groupby(["k", "state"])["city"].nunique()
    q.append(("Cities spelled more than one way (same state)", int((spell > 1).sum()), ""))

    short_zip = df.drop_duplicates("zip")["zip"].str.len().lt(5).sum()
    q.append(("ZIP codes shorter than 5 digits (leading zero lost)", int(short_zip),
              "distinct ZIP codes; pad to 5 digits in Phase IV"))

    # stored-as-text numbers
    for col in ["lat", "long", "merch_lat", "merch_long", "city_pop", "zip"]:
        bad = int(pd.to_numeric(df[col], errors="coerce").isna().sum())
        q.append((f"{col} not numeric", bad, "stored as text"))

    facts = {
        "rows": n,
        "columns": len(df.columns),
        "bytes": path.stat().st_size,
        "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
        "first": ts.min(), "last": ts.max(), "fraud": fraud,
        "cards": df["cc_num"].nunique(), "merchants": df["merchant"].nunique(),
        "categories": df["category"].nunique(),
        "cities": len(c), "states": df["state"].nunique(), "zips": df["zip"].nunique(),
        "jobs": df["job"].nunique(),
    }
    return q, facts


def dependencies(df):
    """Checks for the dependencies the design depends on. 0 violations = dependency holds."""
    checks = [
        ("cc_num → all cardholder columns", ["cc_num"], HOLDER_COLS,
         "ACCOUNTS holds cardholder data once per card"),
        ("trans_num → cc_num", ["trans_num"], ["cc_num"], "each transaction belongs to one card"),
        ("merchant name → category", ["merchant"], ["category"],
         "names reused in two categories are different merchants, so MERCHANTS is unique on (name, category)"),
        ("merchant name, category → category (merchant identity)", ["merchant", "category"], ["category"],
         "holds by definition: each MERCHANTS row has one category"),
        ("zip → city, state", ["zip"], ["city", "state"], "ZIP_CODES points to one city"),
        ("zip → lat, long", ["zip"], ["lat", "long"], "home coordinates belong to the ZIP code"),
        ("city, state → city_pop", ["city", "state"], ["city_pop"], "population belongs to the city"),
        ("merchant → merch_lat, merch_long", ["merchant"], ["merch_lat", "merch_long"],
         "expected to FAIL: purchase location changes per transaction, so it stays in TRANSACTIONS"),
    ]
    out = []
    for label, lhs, rhs, why in checks:
        g = df.drop_duplicates(lhs + rhs).groupby(lhs, sort=False).size()
        out.append((label, int((g > 1).sum()), int(len(g)), why))
    return out


# --------------------------------------------------------------------------- samples
def samples(df, keys):
    card_a = df.iloc[0]["cc_num"]
    a = df[df["cc_num"] == card_a].head(3)
    b = df[df["cc_num"] != card_a].head(1)
    s = pd.concat([a, b])
    holders = s.drop_duplicates("cc_num")
    blocks = {}

    # UNF: one row per card, transactions as a repeating group in one cell
    rows = []
    for cc, grp in s.groupby("cc_num", sort=False):
        h = grp.iloc[0]
        txns = "<br>".join(
            f"{t.trans_num[:8]}… / {t.trans_date_trans_time} / {t.merchant} / {t.category} / {t.amt} / {t.is_fraud}"
            for t in grp.itertuples())
        rows.append([cc] + [h[c] for c in HOLDER_COLS] + [txns])
    blocks["unf"] = md_table(rows, ["cc_num"] + HOLDER_COLS +
                             ["transactions (trans_num / date-time / merchant / category / amt / is_fraud)"])

    one = ["cc_num"] + TXN_COLS + HOLDER_COLS
    blocks["1nf"] = md_table(s[one].values.tolist(), one)

    blocks["2nf_card"] = md_table(holders[["cc_num"] + HOLDER_COLS].values.tolist(), ["cc_num"] + HOLDER_COLS)
    t2 = ["cc_num"] + TXN_COLS
    blocks["2nf_txn"] = md_table(s[t2].values.tolist(), t2)

    # 3NF (final logical tables, after the anonymisation decisions in the field mapping)
    cities = holders.drop_duplicates(["city", "state"])
    blocks["3nf_cities"] = md_table(
        [[keys["city"][(r.city, r.state)], r.city, r.state, r.city_pop] for r in cities.itertuples()],
        ["city_id", "city_name", "state_code", "population"])
    zips = holders.drop_duplicates("zip")
    blocks["3nf_zips"] = md_table(
        [[r.zip, keys["city"][(r.city, r.state)], r.lat, r.long] for r in zips.itertuples()],
        ["zip_code", "city_id", "latitude", "longitude"])
    blocks["3nf_accounts"] = md_table(
        [[keys["account"][r.cc_num], card_hash(r.cc_num), r.cc_num[-4:], r.gender, r.dob[:4], r.zip]
         for r in holders.itertuples()],
        ["account_id", "card_hash", "card_last4", "gender", "birth_year", "zip_code"])
    cats = s.drop_duplicates("category")
    blocks["3nf_categories"] = md_table(
        [[keys["category"][r.category], r.category] for r in cats.itertuples()],
        ["category_id", "category_code"])
    merch = s.drop_duplicates(["merchant", "category"])
    blocks["3nf_merchants"] = md_table(
        [[keys["merchant"][(r.merchant, r.category)], strip_prefix(r.merchant), keys["category"][r.category]]
         for r in merch.itertuples()],
        ["merchant_id", "merchant_name", "category_id"])
    blocks["3nf_txn"] = md_table(
        [[int(r.row_index) + 1, r.trans_num, keys["account"][r.cc_num], keys["merchant"][(r.merchant, r.category)],
          r.trans_date_trans_time, r.amt, r.merch_lat, r.merch_long, r.is_fraud] for r in s.itertuples()],
        ["transaction_id", "trans_num", "account_id", "merchant_id", "trans_datetime",
         "amount", "merch_lat", "merch_long", "is_fraud"])
    return blocks


# --------------------------------------------------------------------------- trace (class demo)
def trace(df, keys, i):
    r = df.iloc[i]
    acc, cid = keys["account"][r.cc_num], keys["city"][(r.city, r.state)]
    mid, catid = keys["merchant"][(r.merchant, r.category)], keys["category"][r.category]
    rows = [
        ("(index)", r.row_index, "TRANSACTIONS.transaction_id", int(r.row_index) + 1),
        ("trans_date_trans_time", r.trans_date_trans_time, "TRANSACTIONS.trans_datetime", r.trans_date_trans_time + "  (text -> DATE/TIMESTAMP)"),
        ("cc_num", r.cc_num, "ACCOUNTS.card_hash / card_last4", f"{card_hash(r.cc_num)} / {r.cc_num[-4:]}  (account_id {acc})"),
        ("merchant", r.merchant, "MERCHANTS.merchant_name", f"{strip_prefix(r.merchant)}  (merchant_id {mid})"),
        ("category", r.category, "MERCHANT_CATEGORIES.category_code", f"{r.category}  (category_id {catid})"),
        ("amt", r.amt, "TRANSACTIONS.amount", r.amt + "  (text -> NUMBER)"),
        ("first", r["first"], "dropped", "personal name"),
        ("last", r["last"], "dropped", "personal name"),
        ("gender", r.gender, "ACCOUNTS.gender", r.gender),
        ("street", r.street, "dropped", "street address"),
        ("city", r.city, "CITIES.city_name", f"{r.city}  (city_id {cid})"),
        ("state", r.state, "CITIES.state_code", r.state),
        ("zip", r.zip, "ZIP_CODES.zip_code (and ACCOUNTS.zip_code FK)", r.zip),
        ("lat", r.lat, "ZIP_CODES.latitude", r.lat),
        ("long", r.long, "ZIP_CODES.longitude", r.long),
        ("city_pop", r.city_pop, "CITIES.population", r.city_pop),
        ("job", r.job, "dropped", "not used by any rule; quasi-identifier"),
        ("dob", r.dob, "ACCOUNTS.birth_year", r.dob[:4]),
        ("trans_num", r.trans_num, "TRANSACTIONS.trans_num", r.trans_num),
        ("unix_time", r.unix_time, "dropped", "duplicates trans_date_trans_time (and disagrees with it)"),
        ("merch_lat", r.merch_lat, "TRANSACTIONS.merch_lat", r.merch_lat),
        ("merch_long", r.merch_long, "TRANSACTIONS.merch_long", r.merch_long),
        ("is_fraud", r.is_fraud, "TRANSACTIONS.is_fraud", r.is_fraud),
    ]
    w = [max(len(str(x[k])) for x in rows) for k in range(3)]
    print(f"\nRaw row {i} of {RAW.name}\n")
    print(f"{'raw column'.ljust(w[0])}  {'raw value'.ljust(w[1])}  {'goes to'.ljust(w[2])}  stored as")
    print("-" * (sum(w) + 40))
    for a, b, c, d in rows:
        print(f"{str(a).ljust(w[0])}  {str(b).ljust(w[1])}  {c.ljust(w[2])}  {d}")
    print()


# --------------------------------------------------------------------------- main
def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--raw", type=Path, default=RAW)
    ap.add_argument("--trace", type=int, help="print where raw row N ends up")
    args = ap.parse_args()

    print(f"Reading {args.raw} ...")
    df = load(args.raw)
    keys = build_keys(df)

    if args.trace is not None:
        trace(df, keys, args.trace)
        return

    q, f = quality(df, args.raw)
    deps = dependencies(df)

    fill(CARD, "facts", md_table([
        ["File", args.raw.name],
        ["Size", f"{f['bytes']:,} bytes ({f['bytes'] / 1_048_576:.1f} MB)"],
        ["SHA-256", f"`{f['sha256']}`"],
        ["Rows (records)", f"{f['rows']:,}"],
        ["Columns", f"{f['columns']} (including the unnamed index column)"],
        ["Transaction dates", f"{f['first']} to {f['last']}"],
        ["Fraud rows (is_fraud = 1)", f"{f['fraud']:,} ({f['fraud'] / f['rows']:.2%})"],
        ["Distinct cards", f"{f['cards']:,}"],
        ["Distinct merchants", f"{f['merchants']:,}"],
        ["Distinct categories", f"{f['categories']:,}"],
        ["Distinct cities / states / ZIP codes", f"{f['cities']:,} / {f['states']:,} / {f['zips']:,}"],
        ["Distinct job titles", f"{f['jobs']:,}"],
    ], ["Item", "Value"]))
    fill(CARD, "quality", md_table(q, ["Check", "Count", "Detail"]))
    fill(CARD, "deps", md_table([(a, b, c, d) for a, b, c, d in deps],
                                ["Dependency", "Violations", "Groups checked", "Why it matters"]))

    blocks = samples(df, keys)
    for name, content in blocks.items():
        fill(NORM, name, content)

    print("\nQuality checks")
    for c, n, d in q:
        print(f"  {n:>9,}  {c}")
    reused = int((df.drop_duplicates(["merchant", "category"]).groupby("merchant").size() > 1).sum())
    if reused:
        print(f"\nNote: {reused} merchant names appear in more than one category; each (name, category) pair is a separate merchant.")
    print("\nDependency checks (0 violations = holds)")
    for a, b, c, d in deps:
        print(f"  {b:>6,} / {c:<6,}  {a}")
    expected = ("merchant → merch", "merchant name → category")
    bad = [d for d in deps if d[1] and not d[0].startswith(expected)]
    if bad:
        print("\n  ! Some dependencies the design assumes do not fully hold:")
        for a, b, *_ in bad:
            print(f"    - {a}: {b} violation(s). See 'If a dependency check fails' in normalization.md.")
    print(f"\nUpdated {CARD.relative_to(ROOT)} and {NORM.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
