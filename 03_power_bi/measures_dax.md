# DAX measures — Power BI report `churnBI.pbix`

All measures are stored in the **`fact_account`** table (calculator icon in the Data pane).
Grain of `fact_account`: **one row = one account**. Churn = account with status `Closed` (`is_churn = 1`).
Definitions and SQL equivalents: [`02_data_warehouse/kpis.md`](../02_data_warehouse/kpis.md).

## Measures used in the report

| Measure | DAX | Format | Meaning | Value (all data) |
|---|---|---|---|---|
| **Accounts** | `COUNTROWS(fact_account)` | Whole number | Number of accounts with a status | 410,309 |
| **Closed Accounts** | `SUM(fact_account[is_churn])` | Whole number | Accounts with status Closed | 148,215 |
| **Active Accounts** | `[Accounts] - [Closed Accounts]` | Whole number | Accounts still open | 262,094 |
| **Churn Rate** | `DIVIDE([Closed Accounts], [Accounts])` | Percentage, 2 decimals | Share of closed accounts — main KPI | 36.12 % |
| **Customers** | `DISTINCTCOUNT(fact_account[customer_key])` | Whole number | Customers holding at least one account | 319,040 |
| **Closures** | `CALCULATE([Closed Accounts], USERELATIONSHIP(fact_account[close_date_key], dim_date[date_key]))` | Whole number | Closed accounts dated by their **close date** (time chart) | 148,215 |
| **Avg Lifetime (days)** | `AVERAGE(fact_account[lifetime_days])` | Whole number | Days between opening and closing (or the reference date for active accounts) | 2,691 |
| **Avg Balance** | `AVERAGE(fact_account[balance])` | Whole number | Average account balance (unknown balances are ignored, not counted as 0) | — |

### Why `USERELATIONSHIP`?

`dim_date` is a **role-playing dimension**: `fact_account` is linked to it twice.

| Relationship | Status | Used by |
|---|---|---|
| `fact_account[opening_date_key]` → `dim_date[date_key]` | **active** | every visual by default (e.g. *Churn rate by account opening year*) |
| `fact_account[close_date_key]` → `dim_date[date_key]` | **inactive** | only the `Closures` measure, through `USERELATIONSHIP` |

Power BI allows only one active relationship between two tables, so `Closures` switches to the close date
inside the measure. This is what makes *Account closures over time (by close date)* correct.

### Why `DIVIDE` and not `/`?

`DIVIDE` returns blank instead of an error when a filter leaves 0 accounts (e.g. an empty slicer selection).

## Additional measures (optional — not used in the current pages)

| Measure | DAX | Meaning |
|---|---|---|
| Churned Customers | `COUNTROWS(FILTER(VALUES(fact_account[customer_key]), CALCULATE(MIN(fact_account[is_churn])) = 1))` | Customers whose accounts are **all** closed |
| Customer Churn Rate | `DIVIDE([Churned Customers], [Customers])` | Churn at customer level |
| Avg Lifetime Closed (days) | `CALCULATE([Avg Lifetime (days)], fact_account[is_churn] = 1)` | Lifetime of closed accounts only |
| Total Balance | `SUM(fact_account[balance])` | Sum of balances |
| Avg Products | `AVERAGE(fact_account[nb_products])` | Product rows per account |
| Overall Churn Rate | `CALCULATE([Churn Rate], ALL(fact_account), ALL(dim_customer), ALL(dim_branch), ALL(dim_account_category), ALL(dim_currency), ALL(dim_date))` | Churn rate ignoring every filter (benchmark) |
| Churn Rate vs Overall | `[Churn Rate] - [Overall Churn Rate]` | Gap of a segment to the overall rate (in points) |

## Reading notes

- **Unknown category / currency = 100 % churn**: these fields are emptied in the source **after** the account is closed
  (target leakage). Shown on the segmentation page with an explicit title; they must not be used as ML features.
- **Corporate has a negative average balance** (≈ −146K): mostly credit / overdraft accounts.
- **Customers (319,040) < rows of `dim_customer` (363,025)**: about 44K customers have no account in the source.
