# 03 — Power BI

Interactive report on the PostgreSQL data warehouse (`churn_dwh`, schema `dwh`).
The **`.pbix` file is not committed** (it contains the data — blocked by `.gitignore`); it is handed in separately.

## Contents

| File | Description |
|---|---|
| `measures_dax.md` | Every DAX measure: formula, format, meaning, value |
| `screenshots/page1_overview.png` | Page 1 — Overview |
| `screenshots/page2_churn_analysis.png` | Page 2 — Churn analysis |
| `screenshots/page3_segmentation.png` | Page 3 — Customer segmentation |
| `screenshots/model.png` | Data model (relationships) |
| `screenshots/report.pdf` | Full report exported from Power BI (aggregates only) |

## Connection and model

- **Get data → PostgreSQL database** · server `localhost` · database `churn_dwh` · mode **Import** · database credentials.
- Tables imported: `fact_account` and the 8 dimensions of schema `dwh` (no staging tables).
- Power Query: tables renamed (no `dwh ` prefix), `dim_date` filtered to **1975–2030**.
- Relationships: star schema, many (`fact_account`) → one (dimension), single direction;
  `dim_industry` and `dim_lob` are linked to `dim_customer` (snowflake branch).
- `dim_date` is role-playing: **opening date = active** relationship, **close date = inactive**
  (used by the `Closures` measure with `USERELATIONSHIP`).
- `dim_date` marked as date table (`full_date`).

## Report pages

Every page has the same two drop-down filters (synchronised): **Branch group** and **Customer class**.
Cross-filtering is on: clicking a bar filters the other visuals of the page.

| Page | Visuals | Interactivity |
|---|---|---|
| **1. Overview** | 5 KPI cards (accounts, closed accounts, churn rate, customers, avg lifetime) · closures over time by close date · closures by reason · active vs closed | Drill-down year → month on the time chart |
| **2. Churn analysis** | Churn rate by age band, KYC score, client file complete, line of business, industry, account opening year, branch group | Matrix with drill-down customer class → client type → age band |
| **3. Customer segmentation** | Avg balance vs churn (scatter, size = accounts) · accounts by class and client type · avg balance by class · accounts by line of business → industry (treemap) · churn by account category · churn by currency | Treemap drill-down, cross-filtering |

![Overview](screenshots/page1_overview.png)
![Churn analysis](screenshots/page2_churn_analysis.png)
![Segmentation](screenshots/page3_segmentation.png)

## Key findings

- **36.12 %** of the 410,309 accounts are closed.
- Closures are concentrated in a few peaks: **September 2020, April 2021 and November 2022**.
- **Incomplete client file → 46 % churn** vs 26 % when complete — the strongest usable signal.
- **Age 25–34 churn most (44 %), under 25 least (16 %)**.
- **Corporate (46 %) and Premium (45 %)** churn more than Retail (36 %) and Corporate Small (29 %).
- Branch groups range from **≈ 24 % to 45 %** churn (AG06 highest).
- Unknown account category / currency = 100 % churn: **leakage** (fields emptied after closure), not a business signal.

## How to open the report

1. Run the warehouse load (Talend `J00_master`, see `01_etl/talend/TALEND_JOBS.md`).
2. Open `churnBI.pbix` in Power BI Desktop → **Home → Refresh** (enter the PostgreSQL password if asked).
