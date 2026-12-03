"""Shared data preparation for the phase 4 notebooks.

Everything is computed at the ACCOUNT grain (1 row = 1 account), the same
grain as dwh.fact_account. The raw file is read from data/ (never committed).
"""
from pathlib import Path

import numpy as np
import pandas as pd

REF_DATE = pd.Timestamp("2024-02-19")   # snapshot date of the file (latest date in the data)

# Variables that give away the answer (target leakage) -> never used as features.
LEAKY_COLUMNS = {
    "ACCT_CLOSE_DATE": "only filled for closed accounts",
    "CLOSURE_REASON": "only filled for closed accounts",
    "ACCT_BALANCE": "emptied after closure (missing for 68% of closed accounts, 0% of active)",
    "ACCT_OPENING_DATE": "emptied after closure (same 68%)",
    "ACCOUNT_CATEGORY": "emptied after closure (same 68%)",
    "ACCOUNT_TYPE_DESC": "emptied after closure (same 68%)",
    "CURRENCY": "emptied after closure (same 68%)",
    "PRODUCT_GROUP": "missing for 76% of closed vs 15% of active accounts",
    "PRODUCT_LINE": "missing for 76% of closed vs 15% of active accounts",
    "AMOUNT": "missing for 78% of closed vs 15% of active accounts",
    "PRODUCT_STATUS": "values such as CLOSE / PENDING.CLOSURE describe the closure",
    "ACCOUNT_STATUS": "this IS the target",
}

CATEGORICAL = ["NATIONALITY_REGION", "RESIDENCE_REGION", "MARITAL_STATUS", "NATURE_CLIENT",
               "BRANCH_GROUP", "SCORE_KYC", "INDUSTRY", "PARTYCLASS", "LOB"]
NUMERIC = ["age", "customer_seniority_years", "months_since_last_review",
           "months_to_next_review", "salary", "n_accounts_customer", "completed_file"]


def load_raw(data_dir="../../data"):
    """Read data_churn.csv as text and strip spaces."""
    path = Path(data_dir) / "data_churn.csv"
    raw = pd.read_csv(path, dtype=str, keep_default_na=False)
    return raw.apply(lambda s: s.str.strip())


def _to_date(s):
    return pd.to_datetime(s.replace("", None), format="%Y%m%d", errors="coerce")


def accounts(raw):
    """One row per account (rows without ACCOUNT_NO are customers without an account)."""
    acc = raw[raw["ACCOUNT_NO"] != ""]
    first = acc.groupby("ACCOUNT_NO", sort=False).first()
    # the earliest non-empty date of the account (an account can have several product rows)
    for col in ["ACCT_CLOSE_DATE", "ACCT_OPENING_DATE"]:
        first[col] = acc[acc[col] != ""].groupby("ACCOUNT_NO")[col].min().reindex(first.index).fillna("")
    first["n_rows"] = acc.groupby("ACCOUNT_NO").size()
    first["is_churn"] = (first["ACCOUNT_STATUS"] == "Closed").astype(int)
    return first.reset_index()


# ---------------------------------------------------------------- time series
def weekly_closures(acc, mask=None):
    """Weekly number of closed accounts (week starting Monday), weeks with 0 closures added."""
    a = acc if mask is None else acc[mask]
    d = _to_date(a.loc[a["is_churn"] == 1, "ACCT_CLOSE_DATE"]).dropna()
    week = d - pd.to_timedelta(d.dt.weekday, unit="D")
    s = week.value_counts().sort_index()
    full = pd.date_range(s.index.min(), s.index.max(), freq="W-MON")
    s = s.reindex(full, fill_value=0)
    s.index.name = "week_start"
    s.name = "closures"
    return s


MASS_THRESHOLD = 3500   # see notebook 01, section 4 (sensitivity table)


def mass_weeks(s, threshold=MASS_THRESHOLD):
    """Weeks hit by a mass closure operation."""
    return s > threshold


def corrected_series(s, is_mass, k=4):
    """Replace each mass week by the median of the k regular weeks before and after it."""
    out = s.astype(float).copy()
    regular = s[~is_mass]
    for wk in s.index[is_mass]:
        before = regular[regular.index < wk].tail(k)
        after = regular[regular.index > wk].head(k)
        out[wk] = float(np.median(pd.concat([before, after])))
    out.name = "closures_corrected"
    return out


# ---------------------------------------------------------------- churn ML
def churn_dataset(acc, ref_date=REF_DATE):
    """Features (no leakage), target and groups (customer) at the account grain."""
    n_acc = acc.groupby("CUSTOMER_NO")["ACCOUNT_NO"].nunique()
    X = pd.DataFrame(index=acc.index)
    X["age"] = ref_date.year - pd.to_numeric(acc["BIRTH_PERIOD"].replace("", None))
    X["customer_seniority_years"] = (ref_date - _to_date(acc["CUST_OPENING_DATE"])).dt.days / 365.25
    X["months_since_last_review"] = (ref_date - _to_date(acc["LAST_REVIEW_DATE"])).dt.days / 30.44
    X["months_to_next_review"] = (_to_date(acc["NEXT__REVIEW_DATE"]) - ref_date).dt.days / 30.44
    X["salary"] = pd.to_numeric(acc["SALARY"].replace("", None))
    X["n_accounts_customer"] = acc["CUSTOMER_NO"].map(n_acc)
    X["completed_file"] = (acc["COMPLETED_FILE"] == "YES").astype(int)
    for c in CATEGORICAL:
        X[c] = acc[c].replace("", "UNKNOWN")
    X = X[NUMERIC + CATEGORICAL]
    return X, acc["is_churn"], acc["CUSTOMER_NO"]


def leaky_dataset(acc, X):
    """Same features + leaky ones, only to DEMONSTRATE the leakage (never for the final model)."""
    L = X.copy()
    L["balance_missing"] = (acc["ACCT_BALANCE"] == "").astype(int)
    L["ACCOUNT_CATEGORY"] = acc["ACCOUNT_CATEGORY"].replace("", "UNKNOWN")
    L["PRODUCT_STATUS"] = acc["PRODUCT_STATUS"].replace("", "UNKNOWN")
    return L
