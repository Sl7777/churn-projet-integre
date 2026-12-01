# 01 — ETL

Put here the **data understanding** work (phase 1) and the **Talend** flows (phase 2):

- Univariate analysis notebook, with counts of missing values and outliers.
- Exported **Talend** jobs (mandatory), without data files or passwords.
- Pipeline diagram.
- Consistency checks on the transformed data.
- *Bonus*: scraping, bivariate analysis, SSIS, Databricks, Python pipeline.

## Contents

| File | Description |
|---|---|
| `notebooks/01_univariate_analysis.ipynb` | Phase 1: integrity, target and grain, missing values, univariate analysis, outliers |
| `variables_summary.md` | Summary table per variable: type, % missing, outliers, method, decision |
| `figures/` | Charts exported by the notebook (aggregates only) |
| `talend/` | Exported Talend jobs (phase 2) |

## Suggested structure

```
01_etl/
├── notebooks/
│   └── 01_univariate_analysis.ipynb
├── talend/              # exported jobs
├── pipeline_diagram.png
└── README.md            # this file
```
