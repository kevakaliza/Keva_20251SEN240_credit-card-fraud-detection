# ============================================================================
# INSY 8311 - Database Development with PL/SQL | Capstone Phase VII
# Student    : Nyirishema Kaliza Keva
# Student ID : 20251SEN240
# Group      : Tuesday (tue)
# Project    : Credit Card Fraud Detection Rules with Oracle PL/SQL
# PDB        : tue_20251sen240_keva_fraud_db
# Script     : innovation/app.py
# Purpose    : Fraud & Security Dashboard (Streamlit). It logs in to the PDB
#              as KEVA_APP, reads the vw_app_* views live, and makes every
#              change by calling fraud_pkg. It never runs INSERT / UPDATE /
#              DELETE itself, so the Phase V rules and the Phase VI
#              weekday / holiday triggers still decide every change.
# Run        : streamlit run innovation/app.py
# ============================================================================
import datetime as dt
import os
import uuid

import oracledb          # thin mode: no Oracle Client install needed
import pandas as pd
import streamlit as st

OWNER = "KEVA_ADMIN"     # schema that owns the tables, views and package
DEFAULT_DSN = os.getenv("KEVA_DSN", "localhost:1521/tue_20251sen240_keva_fraud_db")
DEFAULT_USER = os.getenv("KEVA_USER", "keva_app")

st.set_page_config(page_title="Keva | Fraud & Security Dashboard", page_icon="🛡️", layout="wide")


# ----------------------------------------------------------------------------
# Connection: typed in the sidebar, kept only in this browser session.
# Nothing is saved to a file.
# ----------------------------------------------------------------------------
def connect(user, password, dsn):
    conn = oracledb.connect(user=user, password=password, dsn=dsn)
    with conn.cursor() as cur:
        cur.execute("SELECT SYS_CONTEXT('USERENV','CON_NAME'), USER FROM dual")
        pdb, who = cur.fetchone()
    return conn, pdb, who


def oracle_message(err):
    """First line of an Oracle error, e.g. 'ORA-20100: DENIED: ...'."""
    error = err.args[0]
    text = getattr(error, "message", str(error))
    return text.splitlines()[0]


def query(sql, params=None):
    with st.session_state.conn.cursor() as cur:
        cur.execute(sql, params or {})
        cols = [d[0].lower() for d in cur.description]
        return pd.DataFrame(cur.fetchall(), columns=cols)


@st.cache_data(ttl=300, show_spinner="Reading from Oracle...")
def cached(sql, _stamp):
    """Heavy read-only queries, kept for 5 minutes or until Refresh."""
    return query(sql)


def fresh():
    st.session_state.stamp = dt.datetime.now().isoformat()


def v(name):
    return f"{OWNER}.{name}"


# ----------------------------------------------------------------------------
# Sidebar: login
# ----------------------------------------------------------------------------
st.sidebar.title("🛡️ Fraud & Security")
st.sidebar.caption("Keva · 20251SEN240 · tue")

if "conn" not in st.session_state:
    with st.sidebar.form("login"):
        st.write("**Connect to the PDB**")
        user = st.text_input("User", DEFAULT_USER)
        password = st.text_input("Password", type="password")
        dsn = st.text_input("Host:port/PDB", DEFAULT_DSN)
        go = st.form_submit_button("Connect")
    if go:
        try:
            st.session_state.conn, st.session_state.pdb, st.session_state.who = connect(user, password, dsn)
            fresh()
            st.rerun()
        except oracledb.Error as e:
            st.sidebar.error(oracle_message(e))
    st.title("Credit Card Fraud Detection — live dashboard")
    st.info("Log in on the left with the KEVA_APP account to read the live database.")
    st.stop()

if "stamp" not in st.session_state:
    fresh()

st.sidebar.success(f"PDB: **{st.session_state.pdb}**\n\nUser: **{st.session_state.who}**")
if st.sidebar.button("🔄 Refresh data"):
    fresh()
    st.rerun()
if st.sidebar.button("Log out"):
    st.session_state.conn.close()
    for key in ("conn", "pdb", "who"):
        st.session_state.pop(key, None)
    st.rerun()

page = st.sidebar.radio("Page", ["Overview", "Flags & review", "Account risk",
                                 "New payment", "Security monitor"])

# ----------------------------------------------------------------------------
# Banner on every page: is a change allowed today? (Phase VI rule)
# ----------------------------------------------------------------------------
today = query(f"SELECT today, day_status, holiday_name FROM {v('VW_APP_TODAY')}").iloc[0]
day_txt = pd.Timestamp(today.today).strftime("%A %d %B %Y")
if today.day_status == "ALLOWED":
    st.success(f"Today is {day_txt}: a weekend, so changes are ALLOWED.")
elif today.day_status == "HOLIDAY":
    st.error(f"Today is {day_txt}, a public holiday ({today.holiday_name}): every change will be DENIED by the triggers.")
else:
    st.warning(f"Today is {day_txt}, a weekday: every change will be DENIED by the triggers and written to the audit log.")


# ============================================================================
# 1. OVERVIEW
# ============================================================================
if page == "Overview":
    st.title("Overview")
    k = query(f"SELECT * FROM {v('VW_APP_KPIS')}").iloc[0]
    c = st.columns(4)
    c[0].metric("Payments", f"{int(k.payments):,}")
    c[1].metric("Fraudulent payments", f"{int(k.fraud_payments):,}", f"{k.fraud_pct}% of all", delta_color="off")
    c[2].metric("Fraud loss (USD)", f"{float(k.fraud_loss):,.2f}")
    c[3].metric("Open flags", f"{int(k.open_flags):,}")
    c = st.columns(4)
    c[0].metric("Confirmed flags", f"{int(k.confirmed_flags):,}")
    c[1].metric("Dismissed flags", f"{int(k.dismissed_flags):,}")
    c[2].metric("Denied change attempts", f"{int(k.denied_attempts):,}")

    daily = cached(f"SELECT * FROM {v('VW_DAILY_FRAUD_SUMMARY')} ORDER BY trans_day", st.session_state.stamp)
    daily["trans_day"] = pd.to_datetime(daily["trans_day"])
    first, last = daily.trans_day.min().date(), daily.trans_day.max().date()
    period = st.date_input("Period", (first, last), min_value=first, max_value=last)
    if isinstance(period, tuple) and len(period) == 2:
        daily = daily[(daily.trans_day.dt.date >= period[0]) & (daily.trans_day.dt.date <= period[1])]

    left, right = st.columns(2)
    with left:
        st.subheader("Fraud vs flagged payments per day")
        st.line_chart(daily.set_index("trans_day")[["fraud_transactions", "flagged_transactions"]])
    with right:
        st.subheader("Money spent per month (USD)")
        monthly = daily.groupby(daily.trans_day.dt.to_period("M").astype(str))[["total_amount"]].sum()
        st.bar_chart(monthly)

    st.subheader("Fraud rate by merchant category")
    cats = cached(f"SELECT * FROM {v('VW_CATEGORY_FRAUD_RATES')} ORDER BY fraud_pct DESC", st.session_state.stamp)
    pick = st.multiselect("Categories", cats.category_code.tolist())
    shown = cats[cats.category_code.isin(pick)] if pick else cats
    st.bar_chart(shown.set_index("category_code")[["fraud_pct"]], horizontal=True)
    st.dataframe(shown, hide_index=True, width="stretch")


# ============================================================================
# 2. FLAGS & REVIEW
# ============================================================================
elif page == "Flags & review":
    st.title("Flags & review")
    flags = cached(f"SELECT * FROM {v('VW_APP_FLAGS')} ORDER BY flag_id", st.session_state.stamp)

    c = st.columns(3)
    status = c[0].selectbox("Status", ["OPEN", "CONFIRMED", "DISMISSED", "(all)"])
    rule = c[1].selectbox("Rule", ["(all)"] + sorted(flags.rule_code.dropna().unique().tolist()))
    cat = c[2].selectbox("Category", ["(all)"] + sorted(flags.category_code.unique().tolist()))
    view = flags
    if status != "(all)":
        view = view[view.flag_status == status]
    if rule != "(all)":
        view = view[view.rule_code == rule]
    if cat != "(all)":
        view = view[view.category_code == cat]
    st.caption(f"{len(view):,} flags")
    st.dataframe(view.head(500), hide_index=True, width="stretch")

    st.subheader("Review flags  →  fraud_pkg.review_flags")
    st.caption("The app only calls the package. On a weekday or holiday the trigger on FRAUD_FLAGS refuses "
               "the UPDATE, nothing changes, and the attempt is written to the audit log.")
    open_ids = flags[flags.flag_status == "OPEN"].flag_id.astype(int).tolist()
    with st.form("review"):
        ids = st.multiselect("Open flags to review", open_ids[:2000])
        decision = st.radio("Decision", ["CONFIRMED", "DISMISSED"], horizontal=True)
        reviewer = st.text_input("Reviewed by", "keva_analyst", max_chars=30)
        send = st.form_submit_button("Save decision")
    if send:
        if not ids:
            st.error("Choose at least one flag.")
        else:
            conn = st.session_state.conn
            id_list = conn.gettype("SYS.ODCINUMBERLIST").newobject()
            id_list.extend(ids)
            with conn.cursor() as cur:
                done = cur.var(int)
                try:
                    cur.callproc(f"{OWNER}.fraud_pkg.review_flags", [id_list, decision, reviewer, done])
                    st.success(f"{done.getvalue()} flag(s) marked {decision}.")
                    fresh()
                except oracledb.Error as e:
                    st.error(oracle_message(e))
                    fresh()

    st.subheader("Safe search  →  pr_search_flags")
    st.caption("Values go in as bind variables, and the sort column must pass DBMS_ASSERT and a whitelist. "
               "Try a sort column like  FLAG_ID; DROP TABLE fraud_flags  — it is refused.")
    with st.form("search"):
        c = st.columns(3)
        s_status = c[0].selectbox("Status ", ["OPEN", "CONFIRMED", "DISMISSED"])
        s_rule = c[1].text_input("Rule code (blank = all)", "")
        s_sort = c[2].text_input("Sort column", "FLAG_ID")
        look = st.form_submit_button("Search")
    if look:
        with st.session_state.conn.cursor() as cur:
            found, first_ids = cur.var(int), cur.var(str)
            try:
                cur.callproc(f"{OWNER}.pr_search_flags",
                             [s_status, s_rule or None, s_sort, found, first_ids])
                st.success(f"Found {found.getvalue():,} flag(s). First ids: {first_ids.getvalue() or '-'}")
            except oracledb.Error as e:
                st.error(oracle_message(e))


# ============================================================================
# 3. ACCOUNT RISK
# ============================================================================
elif page == "Account risk":
    st.title("Account risk")
    st.caption("Score = fn_account_risk_score (risk points of open + confirmed flags per payment). "
               "Band = fraud_pkg.account_risk_band: LOW < 1 ≤ MEDIUM < 3 ≤ HIGH.")
    risk = cached(f"SELECT * FROM {v('VW_APP_ACCOUNT_RISK')} ORDER BY risk_score DESC", st.session_state.stamp)

    c = st.columns(3)
    for col, band in zip(c, ["HIGH", "MEDIUM", "LOW"]):
        col.metric(f"{band} accounts", int((risk.risk_band == band).sum()))

    top = st.slider("How many accounts", 5, 50, 15)
    st.subheader(f"Top {top} accounts by risk score")
    chart = risk.head(top).copy()
    chart["account"] = chart.account_id.astype(int).astype(str) + "  " + chart.card
    st.bar_chart(chart.set_index("account")[["risk_score"]], horizontal=True)

    bands = st.multiselect("Show bands", ["HIGH", "MEDIUM", "LOW"], ["HIGH", "MEDIUM"])
    st.dataframe(risk[risk.risk_band.isin(bands)], hide_index=True, width="stretch")


# ============================================================================
# 4. NEW PAYMENT
# ============================================================================
elif page == "New payment":
    st.title("Register a payment  →  fraud_pkg.register_transaction")
    st.caption("The package checks the input, stores the payment, runs every active rule, and commits. "
               "The compound trigger on TRANSACTIONS decides first whether today allows the INSERT.")
    merchants = cached(f"SELECT * FROM {v('VW_APP_MERCHANTS')} ORDER BY merchant_name", st.session_state.stamp)
    accounts = cached(f"SELECT account_id, card, home_city FROM {v('VW_APP_ACCOUNT_RISK')} ORDER BY account_id",
                      st.session_state.stamp)
    acc_label = {int(r.account_id): f"{int(r.account_id)}  {r.card}  ({r.home_city})" for r in accounts.itertuples()}
    mer_label = {int(r.merchant_id): f"{r.merchant_name}  [{r.category_code}]" for r in merchants.itertuples()}

    with st.form("payment"):
        account_id = st.selectbox("Card account", list(acc_label), format_func=acc_label.get)
        merchant_id = st.selectbox("Merchant", list(mer_label), format_func=mer_label.get)
        amount = st.number_input("Amount (USD)", min_value=0.0, value=120.0, step=10.0)
        c = st.columns(2)
        day = c[0].date_input("Date", dt.date.today(), max_value=dt.date.today())
        time = c[1].time_input("Time", (dt.datetime.now() - dt.timedelta(minutes=1)).time().replace(second=0, microsecond=0))
        pay = st.form_submit_button("Register payment")
    if pay:
        with st.session_state.conn.cursor() as cur:
            new_id, flags_raised = cur.var(int), cur.var(int)
            try:
                cur.callproc(f"{OWNER}.fraud_pkg.register_transaction",
                             [uuid.uuid4().hex, account_id, merchant_id,
                              dt.datetime.combine(day, time), amount, new_id, flags_raised])
                n = flags_raised.getvalue()
                if n:
                    st.warning(f"Payment {new_id.getvalue()} stored. The rules raised {n} flag(s).")
                else:
                    st.success(f"Payment {new_id.getvalue()} stored. No rule was broken.")
            except oracledb.Error as e:
                st.error(oracle_message(e))
            fresh()


# ============================================================================
# 5. SECURITY MONITOR
# ============================================================================
elif page == "Security monitor":
    st.title("Security monitor  (DML_AUDIT_LOG)")
    audit = query(f"SELECT * FROM {v('VW_APP_DML_AUDIT')} ORDER BY audit_id DESC")
    if audit.empty:
        st.info("No change has been attempted yet.")
        st.stop()
    audit["day"] = pd.to_datetime(audit.attempted_at).dt.date

    c = st.columns(4)
    c[0].metric("Attempts logged", len(audit))
    c[1].metric("Denied", int((audit.result == "DENIED").sum()))
    c[2].metric("Allowed", int((audit.result == "ALLOWED").sum()))
    c[3].metric("Denied today", int(((audit.result == "DENIED") & (audit.day == dt.date.today())).sum()))

    users = st.multiselect("Database users", sorted(audit.db_user.unique()))
    if users:
        audit = audit[audit.db_user.isin(users)]

    left, right = st.columns(2)
    with left:
        st.subheader("Denied attempts per user per day")
        denied = audit[audit.result == "DENIED"]
        if denied.empty:
            st.write("None.")
        else:
            st.bar_chart(denied.pivot_table(index="day", columns="db_user", values="audit_id",
                                            aggfunc="count", fill_value=0))
    with right:
        st.subheader("Attempts by table and result")
        st.bar_chart(audit.pivot_table(index="table_name", columns="result", values="audit_id",
                                       aggfunc="count", fill_value=0))

    st.subheader("Latest attempts")
    st.dataframe(audit.drop(columns="day").head(100), hide_index=True, width="stretch")

    st.subheader("Public holidays (changes denied)")
    st.dataframe(query(f"SELECT * FROM {v('VW_APP_HOLIDAYS')} ORDER BY holiday_date"),
                 hide_index=True, width="stretch")
