# 04 — Machine Learning

Put here the **predictive models** of phase 4:

- The **chosen KPI**, its justification and the analysis of its time series.
- The **Deep Learning (LSTM / RNN)** time series model, compared with a simple baseline.
- The **churn Machine Learning** notebooks.
- The **target leakage** check (see the data description document, section 5.1).
- The model comparison table and interpretability (feature importance, SHAP).
- *Bonus*: several KPIs.

Saved models stay **out of the repository**: some may contain training data.

## Minimum expected content

- **Time series**: LSTM or RNN evaluated on the end of the series, with MAE and RMSE, against a naive forecast.
- **Churn**: at least 3 models compared (e.g. logistic regression, Random Forest, XGBoost).
- Churn metrics: precision, recall, F1, ROC-AUC, PR-AUC, with a split by customer.
- Justification of the final model.

## Suggested structure

```
04_machine_learning/
├── notebooks/
│   ├── 01_kpi_time_series.ipynb
│   ├── 02_lstm_rnn.ipynb
│   └── 03_churn_ml.ipynb
├── src/
│   └── train.py
├── models/
│   └── final_model.pkl   # local only, never committed
├── comparison.md         # model comparison table
└── README.md
```
