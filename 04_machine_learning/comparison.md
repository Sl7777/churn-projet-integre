# Model comparison — phase 4

## Part A — Time series: weekly account closures

**KPI:** number of accounts closed per week (account grain, weeks with 0 closures included, 202 weeks from April 2020 to February 2024).
**Series modelled:** corrected for the 5 mass-operation weeks (> 3,500 closures, 51% of all closures), see `notebooks/01_kpi_time_series.ipynb`.
**Evaluation:** last 40 weeks (22 May 2023 → 19 February 2024), one-step-ahead forecasts, time-ordered split. Metrics in number of closures per week (no MAPE: undefined for weeks with 0 closures).

| Model | MAE | RMSE | MAE vs naive |
|---|---|---|---|
| **LSTM** (12-week window, log1p + MinMax fitted on train) | **405.9** | **657.5** | **−15.1%** |
| Naive (next week = last week) | 478.3 | 859.5 | reference |
| Seasonal naive (same week one year earlier) | 635.8 | 899.1 | +32.9% |

**Retained model: LSTM.** It beats the naive baseline on both MAE (−15%) and RMSE (−24%). The seasonal naive is the worst (no yearly seasonality, see notebook 01).

### Bonus — several KPIs (same protocol)

| KPI | Naive MAE | Seasonal naive MAE | LSTM MAE | Naive RMSE | Seasonal naive RMSE | LSTM RMSE |
|---|---|---|---|---|---|---|
| Retail closures / week | 284.6 | 451.1 | **217.5** | 588.0 | 711.3 | **388.3** |
| Non-retail closures / week | **104.6** | 171.0 | 144.1 | **144.2** | 203.1 | 172.8 |

The LSTM wins for Retail closures; for non-Retail closures (smaller, more irregular series) the naive forecast stays better.

## Part B — Churn prediction (account level)

**Target:** account closed (`ACCOUNT_STATUS = Closed`), 410,309 accounts, churn rate 36.1%.
**Split:** `GroupShuffleSplit` by customer, 80/20 (test: 82,264 accounts, 63,808 customers never seen in training). Threshold 0.5, class weights for the imbalance.
**Features (no leakage):** age, customer seniority, months since last / to next KYC review, salary, number of accounts of the customer, completed file, nationality and residence region, marital status, nature of client, branch group, KYC score, industry, party class, line of business.

### Leakage check

| XGBoost, same split | ROC-AUC | PR-AUC |
|---|---|---|
| With leaking variables (balance missing, account category, product status) | 0.942 | 0.936 |
| **Without leaking variables (used)** | **0.760** | **0.629** |

Excluded columns: `ACCT_CLOSE_DATE`, `CLOSURE_REASON`, `ACCT_BALANCE` (and its missingness), `ACCT_OPENING_DATE`, `ACCOUNT_CATEGORY`, `ACCOUNT_TYPE_DESC`, `CURRENCY`, `PRODUCT_GROUP`, `PRODUCT_LINE`, `AMOUNT`, `PRODUCT_STATUS` (emptied or changed after the closure).

### Models on the test set

| Model | Precision | Recall | F1 | ROC-AUC | PR-AUC |
|---|---|---|---|---|---|
| **XGBoost (tuned)** | **0.556** | **0.719** | **0.627** | **0.762** | **0.630** |
| XGBoost (default) | 0.554 | 0.718 | 0.626 | 0.760 | 0.629 |
| Random Forest | 0.554 | 0.715 | 0.624 | 0.759 | 0.622 |
| Logistic regression | 0.514 | 0.628 | 0.565 | 0.685 | 0.547 |

**Tuning:** `RandomizedSearchCV` (10 candidates, `GroupKFold` 3 folds by customer, PR-AUC). Best: 500 trees, max_depth 6, learning_rate 0.05, min_child_weight 10, subsample 0.8, colsample_bytree 1.0. Cross-validation PR-AUC 0.632.

**Retained model: tuned XGBoost.** It is the best on every metric; it detects 72% of the accounts that close (recall) with 56% precision, against a 36% baseline. Random Forest is very close; logistic regression is clearly below (non-linear relationships).

**Main drivers (SHAP):** months to the next KYC review, months since the last review, number of accounts of the customer, age, customer seniority, completed client file, salary.

Saved with `joblib` in `models/` (git-ignored, never committed).
