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

*To be completed with `notebooks/03_churn_ml.ipynb`.*
