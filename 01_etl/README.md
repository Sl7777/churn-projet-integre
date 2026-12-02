# 01 — ETL

**Data understanding** (phase 1) and **Talend** flows (phase 2).

## Contents

| File | Description |
|---|---|
| `notebooks/01_univariate_analysis.ipynb` | Phase 1: integrity, target and grain, missing values, univariate analysis, outliers |
| `variables_summary.md` | Summary table per variable: type, % missing, outliers, method, decision |
| `notebooks/02_bivariate_analysis.ipynb` | *Bonus* — each variable × churn: chi² / Cramér's V, Mann-Whitney / rank-biserial |
| `bivariate_summary.md` | *Bonus* — results of the bivariate analysis, leakage warnings, useful features |
| `figures/` | Charts exported by the notebooks (aggregates only) |
| `pipeline_diagram.png` | ETL pipeline: sources → Talend jobs → `stg` → `dwh` (star schema) → uses |
| `talend/talend_jobs.zip` | Exported Talend jobs J00_master, J01 … J05, context `ctx_churn`, connection `churn_dwh` |
| `talend/TALEND_JOBS.md` | What each job does, the SQL used, load results |

## Pipeline

![ETL pipeline](pipeline_diagram.png)

| Job | Load | Rows |
|---|---|---|
| J01_stg_churn | CSV → `stg.churn_raw` | 483,536 |
| J02_stg_references | 5 Excel → `stg.ref_*` | 14 · 12 · 5 · 22 · 6 |
| J03_dim_references | 5 reference dimensions + `dim_branch` | 14 · 12 · 5 · 22 · 6 · 21 |
| J04_dim_customer | `dwh.dim_customer` | 363,024 |
| J05_fact_account | `dwh.fact_account` | 410,309 |
| **J00_master** | reset + J01 → J05 in one run | — |

Consistency checks on the loaded data: [`02_data_warehouse/checks/`](../02_data_warehouse/checks/).

## How to run

1. Copy the data files into `data/` (ignored by git).
2. Notebooks: `pip install -r requirements.txt`, then run them from `01_etl/notebooks/`.
3. Talend: import `talend/talend_jobs.zip` (Repository → Import items), set `ctx_churn.DATA_DIR` and the
   PostgreSQL password, run `create_tables.sql` once in pgAdmin, then run **J00_master**.
