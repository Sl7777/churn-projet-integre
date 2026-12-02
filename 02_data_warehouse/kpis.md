# KPIs — definitions and calculation rules

All KPIs are computed on the star schema loaded by Talend (`dwh` schema).
**Grain: one row of `dwh.fact_account` = one account** (`ACCOUNT_NO`).
Churn = an account whose status is `Closed` (`is_churn = 1`).

> Amounts are rounded and capped in the source and the largest customers are capped at 100 rows:
> use monetary KPIs to **compare** segments, not as absolute values.

## 1. Volume and churn

| # | KPI | Definition | SQL (PostgreSQL) | DAX (Power BI) |
|---|---|---|---|---|
| K1 | Number of accounts | Accounts with a status | `COUNT(*) FROM dwh.fact_account` | `Accounts = COUNTROWS(fact_account)` |
| K2 | Closed accounts | Accounts with status Closed | `SUM(is_churn)` | `Closed Accounts = SUM(fact_account[is_churn])` |
| K3 | Active accounts | Accounts with status Active | `COUNT(*) - SUM(is_churn)` | `Active Accounts = [Accounts] - [Closed Accounts]` |
| K4 | **Churn rate** | Closed accounts / accounts | `AVG(is_churn::NUMERIC) * 100` | `Churn Rate = DIVIDE([Closed Accounts], [Accounts])` |
| K5 | Customers | Distinct customers holding at least one account | `COUNT(DISTINCT customer_key)` | `Customers = DISTINCTCOUNT(fact_account[customer_key])` |
| K6 | Churned customers | Customers whose accounts are **all** closed | see query below | see measure below |

## 2. Time (weekly closures — the KPI used for the time series in phase 4)

| # | KPI | Definition | SQL | DAX |
|---|---|---|---|---|
| K7 | **Weekly closures** | Accounts closed per week (`dim_date.week_start` of the close date) | `GROUP BY d.week_start` on `close_date_key` | `Closures = CALCULATE([Closed Accounts], USERELATIONSHIP(fact_account[close_date_key], dim_date[date_key]))` |
| K8 | Openings per period | Accounts opened per week/month | `GROUP BY` on `opening_date_key` | `Openings = [Accounts]` (active relationship on opening date) |
| K9 | Average account lifetime | Days between opening and closing (or reference date for active accounts) | `AVG(lifetime_days)` | `Avg Lifetime (days) = AVERAGE(fact_account[lifetime_days])` |
| K10 | Average lifetime of closed accounts | Same, closed accounts only | `AVG(lifetime_days) FILTER (WHERE is_churn = 1)` | `CALCULATE([Avg Lifetime (days)], fact_account[is_churn] = 1)` |

## 3. Value and products

| # | KPI | Definition | SQL | DAX |
|---|---|---|---|---|
| K11 | Total balance | Sum of account balances (NULL ignored) | `SUM(balance)` | `Total Balance = SUM(fact_account[balance])` |
| K12 | Average balance | Average of known balances | `AVG(balance)` | `Avg Balance = AVERAGE(fact_account[balance])` |
| K13 | Products per account | Average number of product rows per account | `AVG(nb_products)` | `Avg Products = AVERAGE(fact_account[nb_products])` |
| K14 | Product families per account | Average number of distinct product groups | `AVG(nb_product_groups)` | `Avg Product Groups = AVERAGE(fact_account[nb_product_groups])` |

## 4. Data quality

| # | KPI | Definition | SQL |
|---|---|---|---|
| Q1 | Closed before opened | Accounts whose close date is before the opening date | `COUNT(*) FILTER (WHERE dq_close_before_open)` |
| Q2 | Unknown balance | Accounts without balance (kept NULL, not 0) | `COUNT(*) FILTER (WHERE balance IS NULL)` |
| Q3 | Unknown opening date | Accounts with `opening_date_key = -1` | `COUNT(*) FILTER (WHERE opening_date_key = -1)` |
| Q4 | Orphan keys | Fact rows pointing to an "Unknown" (-1) dimension member | `COUNT(*) FILTER (WHERE customer_key = -1 OR branch_key = -1 ...)` |

## Reference values after the full load (J00_master)

| KPI | Value |
|---|---|
| K1 Number of accounts | 410,309 |
| K2 Closed accounts | 148,215 |
| K4 Churn rate | 36.12 % |
| Customers in `dim_customer` | 363,024 (+1 Unknown row) |
| Branch groups in `dim_branch` | 21 (+1 Unknown row) |
| Q1 Closed before opened | 20,166 |
| Q2 Unknown balance | 100,478 |
| Fact rows with unknown customer | 0 |

Q1 differs from `source_counts.py` (17,946) because, when an account has several close dates in the
source, the warehouse keeps the **earliest** one (`MIN`), while the script keeps the first row it reads.

## Useful queries

```sql
-- K4 churn rate by segment (here: customer class)
SELECT c.partyclass, COUNT(*) AS accounts, ROUND(AVG(f.is_churn::NUMERIC) * 100, 2) AS churn_rate_pct
FROM dwh.fact_account f JOIN dwh.dim_customer c ON c.customer_key = f.customer_key
GROUP BY c.partyclass ORDER BY churn_rate_pct DESC;

-- K6 churned customers (all their accounts are closed)
SELECT COUNT(*) FROM (
  SELECT customer_key FROM dwh.fact_account GROUP BY customer_key HAVING MIN(is_churn) = 1
) t;

-- K7 weekly closures (time series for phase 4)
SELECT d.week_start, COUNT(*) AS closures
FROM dwh.fact_account f JOIN dwh.dim_date d ON d.date_key = f.close_date_key
WHERE f.is_churn = 1 AND f.close_date_key <> -1
GROUP BY d.week_start ORDER BY d.week_start;
```

```dax
-- K6 churned customers
Churned Customers =
COUNTROWS (
    FILTER (
        VALUES ( fact_account[customer_key] ),
        CALCULATE ( MIN ( fact_account[is_churn] ) ) = 1
    )
)
```

> Leakage warning (phase 4): `balance`, `close_date_key`, `reason_key`, `lifetime_days` and `account_status`
> describe the closure itself — they are fine for reporting but must **not** be used as features to predict churn.
