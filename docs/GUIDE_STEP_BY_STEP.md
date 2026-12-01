# Churn Project — Step-by-Step Guide

Integrated Project, L3 Business Computing BI (ESPRIT) — based on the tutors' repo
`Aymenbenbrik/ProjetIntegreLBC` and its 4 PDFs in `00_documentation/`.

> **Calendar** — Phase 1: week of 9/11 · Phase 2: week of 16/11 · Phase 3: 23/11 ·
> **Phase 4: 1/12** · **Phase 5 (final): 7/12/2026**.
> Grading: Data 10% · DWH/ETL 20% · Power BI 15% · **ML 25%** · Web+UML 15% · Code/report/oral 15%.
> Bonuses never compensate for a missing mandatory part.

---

## ⚠️ Rules that can cost you the project

1. **Never commit the data.** Your own repo must contain code only.
2. **Never send the data to an external service** (online AI assistant, hosted profiler, Databricks, Colab upload…) without the tutors' approval. Run everything locally. Share only code and aggregated results.
3. **No re-identification**, no guesses about which bank the data comes from — not in code, report or slides.
4. The **public web app** shows only aggregates and fictional profiles — never a customer row or ID.
5. **Each team member commits regularly on their own branch** (`feature/...`), merge into `main`.

---

## Step 0 — Set up the environment (do this first, 1 hour)

1. One member creates a **new GitHub repo** (do not fork the tutors' repo — it contains data). Invite the tutors and teammates as collaborators.
2. Copy the folder structure (`01_etl/` … `07_presentation/`), the READMEs and `requirements.txt` — **not** `data/` and **not** the PDFs if you prefer to keep it light.
3. Put the data **outside** the repo or in `data/` ignored by git.
4. Create `.gitignore` **before the first commit**:

```gitignore
# data — never commit
data/
*.csv
*.xlsx
*.parquet
*.pkl
*.joblib
*.h5
*.keras
*.pbix
# environment
venv/
.venv/
__pycache__/
.ipynb_checkpoints/
.env
```

5. Environment:

```bash
python -m venv venv
source venv/bin/activate        # Windows: venv\Scripts\activate
pip install -r requirements.txt
```

6. Fill in the team table in the main README, and split roles. A good split for 4 people:

| Member | Owns |
|---|---|
| A | Data understanding + Talend ETL |
| B | PostgreSQL DWH + Power BI/DAX |
| C | Time series (LSTM) |
| D | Churn ML + web app + UML |

Everyone writes their part of the report as they go.

---

## Step 1 — Data understanding (`01_etl/notebooks/01_univariate_analysis.ipynb`)

**Goal:** a documented notebook + a summary table per variable: *type, % missing, # outliers, method, proposed decision*.

### 1.1 Load and check
```python
import pandas as pd, numpy as np
df = pd.read_csv("../../data/data_churn.csv", dtype=str)   # read as text first
print(df.shape)                       # expect 483 536 x 32
print(df.duplicated().sum())          # exact duplicate rows
print(df["CUSTOMER_NO"].nunique(), df["ACCOUNT_NO"].nunique())  # ~363k / ~410k
refs = {n: pd.read_excel(f"../../data/{n}.xlsx") for n in
        ["ACCOUNT_CATEGORY","CLOSURE_REASON","CURRENCY","INDUSTRY","TARGET"]}
```
Check every code in the CSV exists in its reference file (orphan keys = a finding for the report).

### 1.2 Types
- Dates are `YYYYMMDD` → `pd.to_datetime(col, format="%Y%m%d", errors="coerce")`.
- Numeric: `SALARY`, `ACCT_BALANCE`, `AMOUNT`, `FIXEDRATE`, `BIRTH_PERIOD`.
- Everything else categorical.

### 1.3 Define grain and churn (write it in the notebook!)
- `churn = 1` if `ACCOUNT_STATUS == "Closed"`, `0` if `"Active"`, drop if empty.
- Rate depends on grain: ~40% of rows, ~36% of accounts, ~32% of customers. **Recommended analysis grain: the account** (dedupe on `ACCOUNT_NO`).

### 1.4 Univariate analysis
- Numeric: `describe()`, median, IQR, skewness, histogram + boxplot.
- Categorical: `value_counts(normalize=True)`, bar chart of top modalities.
- Derived: age (from `BIRTH_PERIOD`), customer seniority, account seniority (in days/years).

### 1.5 Missing values
```python
miss = df.isna().mean().mul(100).round(1).sort_values(ascending=False)
```
Distinguish **business blanks** (e.g. `ACCT_CLOSE_DATE` empty for active accounts — normal) vs **anonymisation blanks** (`SALARY` ~70%, product fields >85%).

### 1.6 Outliers
```python
def iqr_outliers(s):
    q1, q3 = s.quantile([.25, .75]); i = q3 - q1
    return ((s < q1 - 1.5*i) | (s > q3 + 1.5*i)).sum()
```
Also try z-score (|z|>3). **Interpret before removing**: negative balances = overdrawn accounts (normal); a spike at the maximum value = capping, not a real phenomenon.

### 1.7 Summary table (the actual deliverable)
| Variable | Type | % missing | # outliers (IQR) | Method | Decision |
|---|---|---|---|---|---|
| SALARY | numeric | ~70% | … | IQR | keep, impute median + flag "missing" |
| ACCT_BALANCE | numeric | … | ~32% | IQR | keep (debit accounts), **excluded from ML (leakage)** |
| … | | | | | |

**Bonus:** bivariate analysis (each variable × churn: churn rate by modality, chi² test, boxplots by churn).

---

## Step 2 — Data Warehouse + Talend ETL (`02_data_warehouse/`, `01_etl/talend/`)

### 2.1 Star schema design (grain = one account)

```
                 dim_date (role-playing: opening / close)
                        |
dim_customer ── fact_account ── dim_account_category
     |               |    \──── dim_currency
dim_industry    dim_branch  \── dim_closure_reason
dim_lob (TARGET)
```

- **Fact `fact_account`** — grain: *one row per account* (after dedup). Measures: `balance`, `amount`, `is_churn`, `account_seniority_days`, `nb_products`.
- **Dimensions:** `dim_customer` (nationality/residence region, marital status, birth period, nature, partyclass, KYC score, completed file, salary band, industry, LOB), `dim_branch`, `dim_account_category`, `dim_currency`, `dim_closure_reason`, `dim_date` (**you must build it** — no calendar is provided), optionally `dim_product`.
- Customers without account (~9% of rows) stay in `dim_customer` but don't produce fact rows — justify this.

### 2.2 SQL (`02_data_warehouse/schema/create_tables.sql`, run in pgAdmin)

```sql
CREATE SCHEMA IF NOT EXISTS dwh;

CREATE TABLE dwh.dim_date (
  date_key      INT PRIMARY KEY,          -- YYYYMMDD
  full_date     DATE NOT NULL,
  year          INT, quarter INT, month INT,
  iso_week      INT, week_start DATE
);
-- fill it once for the whole range:
INSERT INTO dwh.dim_date
SELECT to_char(d,'YYYYMMDD')::int, d, extract(year from d), extract(quarter from d),
       extract(month from d), extract(week from d), date_trunc('week', d)::date
FROM generate_series('1930-01-01'::date, '2035-12-31'::date, '1 day') d;

CREATE TABLE dwh.dim_customer (
  customer_key       SERIAL PRIMARY KEY,
  customer_no        VARCHAR(20) UNIQUE NOT NULL,
  nationality_region VARCHAR(20), residence_region VARCHAR(20),
  marital_status     CHAR(1), birth_period INT,
  cust_opening_date  DATE, nature_client VARCHAR(10), partyclass VARCHAR(30),
  lob_code           VARCHAR(20), industry_code CHAR(1),
  score_kyc          VARCHAR(10), completed_file BOOLEAN,
  last_review_date   DATE, salary NUMERIC
);

CREATE TABLE dwh.dim_branch           (branch_key SERIAL PRIMARY KEY, branch_group VARCHAR(10) UNIQUE);
CREATE TABLE dwh.dim_account_category (category_key SERIAL PRIMARY KEY, category_id VARCHAR(20) UNIQUE, label TEXT);
CREATE TABLE dwh.dim_currency         (currency_key SERIAL PRIMARY KEY, currency_code VARCHAR(10) UNIQUE, label TEXT);
CREATE TABLE dwh.dim_closure_reason   (reason_key SERIAL PRIMARY KEY, reason_id VARCHAR(20) UNIQUE, label TEXT);

CREATE TABLE dwh.fact_account (
  account_no        VARCHAR(20) PRIMARY KEY,
  customer_key      INT REFERENCES dwh.dim_customer,
  branch_key        INT REFERENCES dwh.dim_branch,
  category_key      INT REFERENCES dwh.dim_account_category,
  currency_key      INT REFERENCES dwh.dim_currency,
  reason_key        INT REFERENCES dwh.dim_closure_reason,
  opening_date_key  INT REFERENCES dwh.dim_date,
  close_date_key    INT REFERENCES dwh.dim_date,
  balance           NUMERIC,
  is_churn          SMALLINT NOT NULL,
  nb_products       INT
);
```
(Add `dim_industry` and `dim_lob` from `INDUSTRY.xlsx` / `TARGET.xlsx` the same way and reference them from `dim_customer` if you want a snowflake, or denormalise their labels into `dim_customer` for a pure star.)

### 2.3 Talend jobs (mandatory)
Create one job per step, e.g.:
1. `J01_load_references` — `tFileInputExcel` ×5 → `tMap` → `tDBOutput` (dims with labels).
2. `J02_dim_customer` — `tFileInputDelimited` (CSV) → `tUniqRow` on `CUSTOMER_NO` → `tMap` (convert dates with `TalendDate.parseDate("yyyyMMdd", row.X)`, `"YES"` → true) → `tDBOutput`.
3. `J03_dim_branch` — distinct `BRANCH_GROUP`.
4. `J04_fact_account` — CSV → filter empty `ACCOUNT_STATUS` → `tAggregateRow` grouped by `ACCOUNT_NO` (count products) → `tMap` with **lookups** on every dim to get surrogate keys → `tDBOutput`.
5. `J00_master` — `tRunJob` chaining them in order (dims first, then fact).

Use **context variables** for DB host/user/password — never hard-code the password, never export it. Export: right-click job → *Export Job* → put the `.zip` (without data) in `01_etl/talend/`. Draw the flow diagram (`01_etl/schema_flux.png`, draw.io).

### 2.4 Load controls (`02_data_warehouse/checks/checks.sql`)
```sql
SELECT count(*) FROM dwh.fact_account;                     -- = distinct accounts with status in source
SELECT count(*) FROM dwh.dim_customer;                     -- = distinct customers
SELECT avg(is_churn) FROM dwh.fact_account;                -- ≈ 0.36
SELECT count(*) FROM dwh.fact_account WHERE customer_key IS NULL;   -- orphans = 0
SELECT count(*) FROM dwh.fact_account WHERE is_churn=1 AND close_date_key IS NULL;
```
Compare each number with the same number computed in pandas → table in the report.

**Bonus:** SCD type 2 on `dim_customer` (`valid_from`, `valid_to`, `is_current`), Python pipeline with SQLAlchemy.

---

## Step 3 — Power BI + DAX (`03_power_bi/`)

1. Power BI Desktop → *Get data* → PostgreSQL → server `localhost`, database → import `dwh.*`.
2. Model view: check relationships (fact → dims, one-to-many). `dim_date` linked twice: opening (active) and close (inactive, used with `USERELATIONSHIP`). Mark `dim_date` as a date table.
3. DAX measures (document each one in `measures_dax.md`):

```dax
Nb Accounts         = DISTINCTCOUNT(fact_account[account_no])
Nb Closed Accounts  = CALCULATE([Nb Accounts], fact_account[is_churn] = 1)
Churn Rate          = DIVIDE([Nb Closed Accounts], [Nb Accounts])
Nb Customers        = DISTINCTCOUNT(fact_account[customer_key])
Average Balance     = AVERAGE(fact_account[balance])
Closures (by date)  = CALCULATE([Nb Closed Accounts],
                        USERELATIONSHIP(fact_account[close_date_key], dim_date[date_key]))
Avg Seniority (yrs) = AVERAGEX(fact_account,
                        DATEDIFF(RELATED(dim_date[full_date]), TODAY(), DAY) / 365.25)
```
(For seniority, prefer computing a fixed reference date = max date in the data rather than `TODAY()`, since dates are shifted.)

4. Minimum 3 pages:
   - **Overview**: cards (accounts, customers, churn rate, closures), weekly closures line chart, slicers.
   - **Churn analysis**: churn rate by age band, industry, seniority band, product, currency, partyclass; drill-down.
   - **Customer segmentation**: profiles (partyclass × nature × age), value (balance/amount bands), scatter.
5. Navigation buttons, tooltips, consistent theme. Screenshots (no customer rows!) → `03_power_bi/screenshots/`. **Never commit the `.pbix`** — give it to the tutors directly.

---

## Step 4 — Predictive models (`04_machine_learning/`) — 25% of the grade

### 4.1 KPI time series (`01_kpi_serie_temporelle.ipynb`)
**KPI:** weekly number of account closures (justify: lets the business anticipate churn waves and staff retention actions).

```python
acc = (df.dropna(subset=["ACCOUNT_NO"])
         .drop_duplicates("ACCOUNT_NO"))                 # account grain!
acc["close"] = pd.to_datetime(acc["ACCT_CLOSE_DATE"], format="%Y%m%d", errors="coerce")
s = (acc.dropna(subset=["close"])
        .groupby("close").size()
        .asfreq("W-MON", fill_value=0))                  # add zero weeks (~200 weeks)
```
Analyse: plot, rolling mean, STL decomposition, ACF/PACF, ADF test (stationarity).

**Spikes:** ~5 weeks hold ~half of the closures (mass operations). Detect them (e.g. `> median + 5*MAD`) and choose a treatment, then **justify it**:
- Option A (recommended): corrected series — replace spikes by a rolling median, model the corrected series, keep a `spike` flag.
- Option B: keep raw series + add an intervention variable (0/1) as an extra LSTM input.

### 4.2 LSTM/RNN (`02_lstm_rnn.ipynb`)
```python
from sklearn.preprocessing import MinMaxScaler
import tensorflow as tf
W, H = 8, 1                                  # 8 past weeks → next week
n_test = 30                                  # last ~30 weeks = test, NO shuffling
train, test = s[:-n_test], s[-n_test-W:]
sc = MinMaxScaler().fit(train.values.reshape(-1,1))   # fit on train only!
def windows(x):
    x = sc.transform(x.values.reshape(-1,1))
    X = np.array([x[i:i+W] for i in range(len(x)-W)]); y = x[W:]
    return X, y
Xtr, ytr = windows(train); Xte, yte = windows(test)
model = tf.keras.Sequential([tf.keras.layers.Input((W,1)),
                             tf.keras.layers.LSTM(32),
                             tf.keras.layers.Dense(1)])
model.compile("adam", "mse")
model.fit(Xtr, ytr, epochs=200, validation_split=0.15, shuffle=False,
          callbacks=[tf.keras.callbacks.EarlyStopping(patience=20, restore_best_weights=True)])
pred = sc.inverse_transform(model.predict(Xte)).ravel()
```
**Baselines:** naive (`y_t = y_{t-1}`), moving average, optionally ARIMA/SARIMA. Compare with **MAE and RMSE** on the same test weeks (not MAPE — zero weeks). If the LSTM loses, that's acceptable: say so and explain (≈200 points is small).

### 4.3 Churn ML (`03_churn_ml.ipynb`)
1. **Grain:** account. Target `is_churn`.
2. **Exclude (leakage):** `ACCT_CLOSE_DATE`, `CLOSURE_REASON`, `ACCT_BALANCE` and its missing flag, `PRODUCT_STATUS`; test `ACCOUNT_CATEGORY`, `CURRENCY`, `AMOUNT` (check their missing-rate by churn — if very different, exclude). Also all IDs.
3. **Features:** age band, marital status, regions, nature, partyclass, LOB, industry, KYC score, completed file, months since last review, customer seniority, account seniority*, nb accounts per customer, nb distinct products, branch group.
   *Careful: account seniority must be computed at a reference date **before** closure, otherwise closed accounts get a "frozen" seniority → leakage. Simplest: seniority at opening relative to the customer's opening date, or exclude it and justify.
4. **Split by customer:**
```python
from sklearn.model_selection import GroupShuffleSplit
gss = GroupShuffleSplit(n_splits=1, test_size=0.2, random_state=42)
tr_idx, te_idx = next(gss.split(X, y, groups=acc["CUSTOMER_NO"]))
```
5. **Models (≥3):** Logistic Regression (in a `Pipeline` with `OneHotEncoder` + `StandardScaler`), Random Forest, XGBoost (+ optional LightGBM).
6. **Metrics:** precision, recall, F1, ROC-AUC, **PR-AUC**, confusion matrix → table in `comparison.md`. ~36% positives = moderate imbalance; try `class_weight="balanced"` / `scale_pos_weight` and justify.
7. **Leakage check (put it in the report):** if AUC ≈ 0.99, a leaking variable remains — look at feature importances, remove, retrain. Show the before/after.
8. Tune the best one (`RandomizedSearchCV` with `GroupKFold`), interpret with **SHAP**, save with `joblib.dump(model, "models/model_final.joblib")` — **never commit it**.

---

## Step 5 — Web app + UML (`05_web_app/`) — final deadline 7/12

### 5.1 Streamlit app
```
05_web_app/
├── app.py                 # home: aggregated KPIs
├── pages/1_Prediction.py  # form → churn score
├── pages/2_Prevision_KPI.py
├── utils/model.py
├── artifacts/             # aggregates (CSV of KPIs, forecast) — NO customer rows
└── requirements.txt
```
- **Home:** churn rate, nb accounts, closures per week — loaded from a small **aggregated** file you export from the notebooks (e.g. `kpis.json`, `forecast.csv` with week + value only). These are allowed in the repo since they contain no customer row.
- **Prediction:** `st.form` with the model's inputs (selectboxes/sliders with fictional values) → `model.predict_proba` → show score + gauge.
- **KPI forecast:** chart of history (weekly totals) + LSTM forecast.

The model file: since it must stay out of the repo, either (a) host it in a private place and download it at startup (e.g. a private Hugging Face model repo with a token in Streamlit *secrets*), or (b) ask the tutors whether a model trained on non-identifying features may be committed. Check with them — don't guess.

**Deploy** early on Streamlit Community Cloud (connect GitHub → choose `05_web_app/app.py`) and put the URL in the main README.

### 5.2 UML (`05_web_app/docs/uml/`) — Mermaid/PlantUML/draw.io
- **Global use case:** actors *Business user / Manager*, *Admin*; use cases: view KPIs, get churn prediction, view KPI forecast, (admin) update model.
- **One sequence diagram:** prediction request — User → UI form → `PredictionService` → `ModelLoader` → model → score → UI.
- **Class diagram:** `App`, `KPIService`, `PredictionService`, `ForecastService`, `ModelLoader`, `CustomerProfile` (fictional input), `PredictionResult`.

**Bonus:** `tests/` with pytest (model loads, prediction in [0,1], app imports) + GitHub Actions workflow running pytest.

---

## Step 6 — Report (25–40 p) and presentation (20 min + 10 Q&A)

Report structure (write each part at each milestone, not at the end):
1. Cover + executive summary · 2. Context · 3. Data understanding · 4. Architecture (one big diagram: CSV/Excel → Talend → PostgreSQL → Power BI / Python ML → Streamlit) · 5. DWH & ETL · 6. Power BI & DAX · 7. Predictive models (**incl. leakage check**) · 8. Web app, deployment, UML · 9. Limits & perspectives · 10. Conclusion · 11. Appendix.

Presentation: ~20 slides, ≥5 min **live demo** + backup video, everyone speaks, explain choices for both a technical and a business audience.

---

## Final checklist

- [ ] Own GitHub repo, no data, regular commits by every member on branches
- [ ] Univariate notebook + summary table (missing, outliers, decisions)
- [ ] Star schema diagram + `create_tables.sql` + Talend jobs exported + control queries
- [ ] Power BI 3 pages, `measures_dax.md`, screenshots; `.pbix` given outside GitHub
- [ ] KPI series (weekly, zeros added, spikes treated) + LSTM vs baseline (MAE/RMSE)
- [ ] ≥3 churn models, customer-grouped split, full metrics, leakage check, SHAP
- [ ] Deployed app (KPIs, prediction form, forecast) + URL in README
- [ ] 3 UML diagrams
- [ ] Report PDF 25–40 p + slides
