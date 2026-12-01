"""Expected values for the load checks, computed directly from the source files.

Run from the project root (with the venv activated):
    python 02_data_warehouse/checks/source_counts.py

Prints aggregates only (no customer row). Compare them with checks.sql.
"""
from pathlib import Path

import pandas as pd

DATA = Path(__file__).resolve().parents[2] / "data"

raw = pd.read_csv(DATA / "data_churn.csv", dtype=str, keep_default_na=False)
raw = raw.apply(lambda s: s.str.strip())

with_status = raw[(raw["ACCOUNT_NO"] != "") & (raw["ACCOUNT_STATUS"] != "")]
acc = with_status.drop_duplicates("ACCOUNT_NO")
balance = pd.to_numeric(acc["ACCT_BALANCE"].replace("", None), errors="coerce")

open_d = pd.to_datetime(acc["ACCT_OPENING_DATE"], format="%Y%m%d", errors="coerce")
close_d = pd.to_datetime(acc["ACCT_CLOSE_DATE"], format="%Y%m%d", errors="coerce")

ref_date = pd.concat([open_d, close_d,
                      pd.to_datetime(raw["LAST_REVIEW_DATE"], format="%Y%m%d", errors="coerce")]).max()

rows = {
    "REF_DATE for Talend context (YYYYMMDD)": int(ref_date.strftime("%Y%m%d")),
    "stg rows": len(raw),
    "stg distinct customers": raw["CUSTOMER_NO"].nunique(),
    "stg distinct accounts (incl. empty)": raw["ACCOUNT_NO"].nunique(),
    "dim_customer (distinct customers)": raw.loc[raw["CUSTOMER_NO"] != "", "CUSTOMER_NO"].nunique(),
    "dim_branch (distinct branch groups)": raw.loc[raw["BRANCH_GROUP"] != "", "BRANCH_GROUP"].nunique(),
    "fact_account (accounts with a status)": len(acc),
    "closed accounts": int((acc["ACCOUNT_STATUS"] == "Closed").sum()),
    "churn rate (account grain) %": round(100 * (acc["ACCOUNT_STATUS"] == "Closed").mean(), 2),
    "closed accounts without close date": int(((acc["ACCOUNT_STATUS"] == "Closed") & close_d.isna()).sum()),
    "active accounts with close date": int(((acc["ACCOUNT_STATUS"] == "Active") & close_d.notna()).sum()),
    "close before open": int((close_d < open_d).sum()),
    "sum of balances (rounded)": round(balance.sum()),
    "null balances": int(balance.isna().sum()),
    "accounts linked to >1 customer": int((with_status.groupby("ACCOUNT_NO")["CUSTOMER_NO"].nunique() > 1).sum()),
}
for name in ["ACCOUNT_CATEGORY", "CLOSURE_REASON", "CURRENCY", "INDUSTRY", "TARGET"]:
    rows[f"ref {name.lower()}"] = len(pd.read_excel(DATA / f"{name}.xlsx", dtype=str))

width = max(map(len, rows))
for k, v in rows.items():
    print(f"{k:<{width}}  {v:>14,}" if isinstance(v, int) else f"{k:<{width}}  {v:>14}")
