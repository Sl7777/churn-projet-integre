# Talend jobs — what was built

Talend Open Studio for Data Integration **8.0.1**, project **`pi_churn`**.
Export: [`talend_jobs.zip`](talend_jobs.zip) (Repository → Job Designs → *Import items* to reopen it).
Target: the star schema created by [`02_data_warehouse/schema/create_tables.sql`](../../02_data_warehouse/schema/create_tables.sql)
(database `churn_dwh`, schemas `stg` and `dwh`). Pipeline diagram: [`../pipeline_diagram.png`](../pipeline_diagram.png).

| Job | Role | Components | Rows loaded |
|---|---|---|---|
| **J00_master** | Reset + run the whole chain | `tDBRow` → 5 × `tRunJob` (OnSubjobOk, order 1→5) | — |
| **J01_stg_churn** | CSV → `stg.churn_raw` | `tFileInputDelimited` → `tDBOutput` | 483,536 |
| **J02_stg_references** | 5 Excel → `stg.ref_*` | 5 × (`tFileInputExcel` → `tDBOutput`) | 14 · 12 · 5 · 22 · 6 |
| **J03_dim_references** | 6 small dimensions | 6 × (`tDBInput` (SQL) → `tDBOutput`) | 14 · 12 · 5 · 22 · 6 · 21 |
| **J04_dim_customer** | `dwh.dim_customer` | `tDBInput` (SQL) → `tDBOutput` | 363,024 |
| **J05_fact_account** | `dwh.fact_account` | `tDBInput` (SQL) → `tDBOutput` | 410,309 |

> Note: the first plan (J01–J06) had a separate job for `dim_branch`; it is now the 6th subjob of J03,
> so `dim_customer` is J04 and `fact_account` is J05.

---

## 0. Shared setup (Repository)

1. **pgAdmin**: database `churn_dwh` → Query Tool → open and run `create_tables.sql` (only needed once, or to rebuild the structure).
2. **Metadata → Db Connections → `churn_dwh`** (PostgreSQL, `localhost:5432`, user `postgres`).
   *Additional parameters*: `currentSchema=stg,dwh` — so the output components only need the table name.
   Table schemas retrieved for all `stg.*` tables and `dwh.dim_*` / `dwh.fact_account`.
3. **Contexts → `ctx_churn`**, imported in every job:

   | Variable | Value |
   |---|---|
   | `DATA_DIR` | folder holding the data files, ending with `/` (e.g. `C:/Users/<you>/Desktop/churn-projet-integre/data/`) |
   | `REF_DATE` | `20240219` — latest date in the source (printed by `02_data_warehouse/checks/source_counts.py`) |

4. Every `tDBInput` / `tDBOutput`: *Database* PostgreSQL → *Property Type* Repository (`churn_dwh`) → *Schema* Repository (the target table).
   Outputs: *Action on table* = **Default**, *Action on data* = **Insert**, *Die on error* ticked.
5. `tFileInputExcel` needs the Apache POI library: Component tab → **Install…** → *Download and install all modules*.

Design choice: the transformations are written as **SQL in the `tDBInput`** (ELT inside PostgreSQL) and Talend moves the rows.
The input query returns the columns in the same order and types as the repository schema of the target table,
so input and output share the same schema and are linked directly.
Surrogate keys are generated with `ROW_NUMBER()`; every dimension keeps its **Unknown member (key -1)** created by `create_tables.sql`.

## J01_stg_churn — CSV → `stg.churn_raw`

- `tFileInputDelimited`: file `context.DATA_DIR + "data_churn.csv"`, separator `","`, header `1`, *Die on error*.
  Schema = repository schema of `stg.churn_raw` (32 columns, all String, same order as the CSV header).
- `tDBOutput`: table `churn_raw`, insert.

## J02_stg_references — 5 Excel → `stg.ref_*`

Five subjobs `tFileInputExcel` → `tDBOutput`, xlsx format, *All sheets*, header `1`:

| File | Table |
|---|---|
| `ACCOUNT_CATEGORY.xlsx` | `ref_account_category` |
| `CLOSURE_REASON.xlsx` | `ref_closure_reason` |
| `CURRENCY.xlsx` | `ref_currency` |
| `INDUSTRY.xlsx` | `ref_industry` |
| `TARGET.xlsx` | `ref_target` |

## J03_dim_references — 6 small dimensions

One subjob per dimension, `tDBInput` → `tDBOutput`. Example (`dim_account_category`):

```sql
SELECT ROW_NUMBER() OVER (ORDER BY TRIM(category_id))::INT AS category_key,
       TRIM(category_id) AS category_id, TRIM(description) AS description
FROM stg.ref_account_category
WHERE NULLIF(TRIM(category_id), '') IS NOT NULL
```

Same pattern for `dim_closure_reason` (`reason_id`), `dim_currency` (`currency_code`), `dim_industry` (`industry_code`).

`dim_lob` — the TARGET codes are numeric cells in Excel and can be read as `"1.0"`, so the decimal part is removed:

```sql
SELECT ROW_NUMBER() OVER (ORDER BY SPLIT_PART(TRIM(target_code), '.', 1))::INT AS lob_key,
       SPLIT_PART(TRIM(target_code), '.', 1) AS lob_code, TRIM(description) AS description
FROM stg.ref_target WHERE NULLIF(TRIM(target_code), '') IS NOT NULL
```

`dim_branch` — distinct branch groups from the main file, `AG00` flagged as masked:

```sql
SELECT ROW_NUMBER() OVER (ORDER BY b.branch_group)::INT AS branch_key, b.branch_group,
       (b.branch_group = 'AG00') AS is_masked
FROM (SELECT DISTINCT TRIM(branch_group) AS branch_group FROM stg.churn_raw
      WHERE NULLIF(TRIM(branch_group), '') IS NOT NULL) b
```

## J04_dim_customer — one row per customer

`DISTINCT ON (customer_no)` keeps one row per customer; text is cleaned (`'' → NULL` / `'Unknown'`),
dates are typed (`TO_DATE(..., 'YYYYMMDD')`), the age band is computed from `BIRTH_PERIOD` and `REF_DATE`
(middle of the 5-year band), `COMPLETED_FILE = 'YES'` becomes a boolean, and the industry / line-of-business
keys are looked up (`-1` when unknown). Full query: Component tab of `tDBInput_1` in the export.

Main expressions:

```sql
LEFT('" + context.REF_DATE + "', 4)::INT - NULLIF(TRIM(birth_period), '')::INT - 2  AS age
CASE WHEN age < 25 THEN '<25' WHEN age < 35 THEN '25-34' ... ELSE '65+' END         AS age_band
COALESCE(TRIM(completed_file) = 'YES', FALSE)                                       AS completed_file
COALESCE(i.industry_key, -1), COALESCE(l.lob_key, -1)        -- LEFT JOIN dim_industry / dim_lob
```

## J05_fact_account — one row per account

Aggregation of `stg.churn_raw` to the **account grain** (`GROUP BY account_no`, only rows with an account and a status),
then `LEFT JOIN` to every dimension (`-1` when not found):

| Fact column | Rule |
|---|---|
| `customer_key`, `branch_key`, `category_key`, `currency_key`, `reason_key` | lookup on the business code, `-1` if missing |
| `opening_date_key`, `close_date_key` | `YYYYMMDD` of the earliest date, `-1` if missing (active account → `-1`) |
| `is_churn` | `1` if status = `Closed`, else `0` |
| `balance` | account balance, **NULL kept** (not replaced by 0) |
| `nb_products`, `nb_product_groups`, `total_amount` | `COUNT(*)`, distinct product groups, `SUM(amount)` |
| `lifetime_days` | (close date, or `REF_DATE` if active) − opening date |
| `dq_close_before_open` | data-quality flag: close date < opening date |

When an account has several close dates / closure reasons in the source, the **earliest** (`MIN`) is kept.

## J00_master — run everything

1. `tDBRow` (repository connection) empties staging and warehouse but keeps the Unknown members:

```sql
TRUNCATE stg.churn_raw, stg.ref_account_category, stg.ref_closure_reason, stg.ref_currency,
         stg.ref_industry, stg.ref_target;
DELETE FROM dwh.fact_account;
DELETE FROM dwh.dim_customer         WHERE customer_key <> -1;
DELETE FROM dwh.dim_branch           WHERE branch_key   <> -1;
DELETE FROM dwh.dim_account_category WHERE category_key <> -1;
DELETE FROM dwh.dim_closure_reason   WHERE reason_key   <> -1;
DELETE FROM dwh.dim_currency         WHERE currency_key <> -1;
DELETE FROM dwh.dim_industry         WHERE industry_key <> -1;
DELETE FROM dwh.dim_lob              WHERE lob_key      <> -1;
```

2. Five `tRunJob` (J01 … J05) triggered by **OnSubjobOk** in order 1 → 5, *Transmit whole context* and *Die on child error* ticked.

The whole load can be re-run at any time with one click on J00_master (≈ 1–2 minutes).

---

## Load results and checks

Run `02_data_warehouse/checks/checks.sql` in pgAdmin and compare with `python 02_data_warehouse/checks/source_counts.py`.

| Check | Source | Warehouse |
|---|---|---|
| Staging rows | 483,536 | 483,536 |
| Customers | 363,024 | 363,024 (+1 Unknown) |
| Branch groups | 21 | 21 (+1 Unknown) |
| Accounts (fact rows) | 410,309 | 410,309 |
| Closed accounts | 148,215 | 148,215 (churn rate 36.12 %) |
| Fact rows with unknown customer | — | 0 |
| Closed before opened | 17,946 | 20,166 * |

\* Different by design: the warehouse keeps the earliest close date when an account has several, the script keeps the first row read.

Screenshots of each job after a run: [`06_report/figures/talend_j0*.png`](../../06_report/figures/).

## Exporting again

Repository → right-click **Job Designs** → **Export items** → select the jobs, `ctx_churn` and the `churn_dwh` connection
→ archive file `01_etl/talend/talend_jobs.zip`. Check that the archive contains **no data file**.
