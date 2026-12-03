# 04 — Machine Learning

Predictive models of phase 4. Results and model choices: **[comparison.md](comparison.md)**.

| File | Content |
|---|---|
| `notebooks/01_kpi_time_series.ipynb` | KPI choice (weekly account closures), series construction (account grain, 0-closure weeks added), mass-operation weeks (5 weeks, 51% of closures) and their treatment, STL, ACF/PACF, ADF test, bonus KPIs by segment |
| `notebooks/02_lstm_rnn.ipynb` | LSTM on sliding windows vs naive and seasonal naive, last 40 weeks, MAE / RMSE, bonus KPIs |
| `notebooks/03_churn_ml.ipynb` | Churn prediction: leakage check, split by customer, logistic regression / Random Forest / XGBoost, metrics, tuning, feature importance, SHAP |
| `src/prep.py` | Shared data preparation (account grain, weekly series, mass weeks, features without leakage) |
| `figures/` | Charts exported by the notebooks (aggregates only, no customer data) |
| `comparison.md` | Comparison tables and justification of the final models |
| `models/` | Saved models (LSTM, XGBoost) — **local only, git-ignored, never committed** |

## How to run

1. Put `data_churn.csv` in `data/` at the root of the repository (never committed).
2. Activate the virtual environment and install the requirements (`pip install -r requirements.txt`, plus `pip install shap`).
3. Run the notebooks in order, with the venv as Jupyter kernel: 01 → 02 → 03. They create `figures/` and `models/`.

## Main results

- **Time series:** LSTM MAE 405.9 / RMSE 657.5 vs naive 478.3 / 859.5 on the last 40 weeks (−15% MAE).
- **Churn:** tuned XGBoost, ROC-AUC 0.762, PR-AUC 0.630, recall 0.719, precision 0.556 (with a leakage check: 0.94 with leaking variables vs 0.76 without).
