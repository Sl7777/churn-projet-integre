# Talend jobs — step-by-step recipe

Target: the star schema created by `02_data_warehouse/schema/create_tables.sql`
(database `churn_dwh`, schemas `stg` and `dwh`).

```mermaid
flowchart LR
    CSV[data_churn.csv] --> J01[J01_stg_churn]
    XLS[5 Excel reference files] --> J02[J02_stg_references]
    J01 --> STG[(stg schema)]
    J02 --> STG
    STG --> J03[J03_dim_references] --> DWH[(dwh schema)]
    STG --> J04[J04_dim_branch] --> DWH
    STG --> J05[J05_dim_customer] --> DWH
    STG --> J06[J06_fact_account] --> DWH
    DWH --> PBI[Power BI]
```

Order: **J01 → J02 → J03 → J04 → J05 → J06** (dimensions before the fact). `J00_master` chains them.

---

## 0. Before you start

1. **pgAdmin**: create the database `churn_dwh`, open the Query Tool, run
   `02_data_warehouse/schema/create_tables.sql`.
   Re-run this script **before every full reload**: it empties everything and recreates the "Unknown" (-1) rows.
2. **Talend**: create a project `CHURN_PROJECT`.
3. **Context variables** (Repository → Contexts → Create context group `ctx_churn`):

   | Variable | Type | Example value |
   |---|---|---|
   | `DB_HOST` | String | `localhost` |
   | `DB_PORT` | String | `5432` |
   | `DB_NAME` | String | `churn_dwh` |
   | `DB_USER` | String | `postgres` |
   | `DB_PASSWORD` | Password | *(your password — never committed)* |
   | `DATA_DIR` | String | `C:/Users/<you>/Desktop/churn-projet-integre/data/` |
   | `REF_DATE` | String | value printed by `python 02_data_warehouse/checks/source_counts.py` (YYYYMMDD) |

4. **DB connection** (Repository → Metadata → Db Connections → PostgreSQL): use the context variables
   (`context.DB_HOST`, …). Every `tDBInput` / `tDBOutput` below uses this repository connection.
5. Add `ctx_churn` to every job (Contexts tab → import from repository).

> Tip: for big jobs (J05, J06) set Run → Advanced settings → JVM argument `-Xmx2048m`.

---

## J01_stg_churn — CSV → `stg.churn_raw`

`tFileInputDelimited` → `tDBOutput`

- **tFileInputDelimited**
  - File name: `context.DATA_DIR + "data_churn.csv"`
  - Field separator: `","` · Header: `1` · Encoding: `UTF-8`
  - Schema: the 32 columns, **all of type String** (dates and numbers are converted later).
    Name them like the staging table (`customer_no`, …, `next_review_date` for `NEXT__REVIEW_DATE`).
  - Advanced: tick *Trim all columns*. Tick *CSV options* if fields can contain quotes.
- **tDBOutput** → table `stg.churn_raw`, Action on table: *Default*, Action on data: *Insert*,
  Advanced: *Use batch size* `10000`.

Expected: as many rows as the CSV (check with `source_counts.py`).

## J02_stg_references — 5 Excel files → `stg.ref_*`

Five subjobs, one per file, each: `tFileInputExcel` → `tDBOutput`

| File | Sheet columns | Target table |
|---|---|---|
| `ACCOUNT_CATEGORY.xlsx` | CATEGORY_ID, DESCRIPTION | `stg.ref_account_category` |
| `CLOSURE_REASON.xlsx` | REASON_ID, DESCRIPTION | `stg.ref_closure_reason` |
| `CURRENCY.xlsx` | CURRENCY_CODE, DESCRIPTION | `stg.ref_currency` |
| `INDUSTRY.xlsx` | INDUSTRY_CODE, DESCRIPTION | `stg.ref_industry` |
| `TARGET.xlsx` | TARGET_CODE, DESCRIPTION | `stg.ref_target` |

`tFileInputExcel`: file `context.DATA_DIR + "CURRENCY.xlsx"` (etc.), *Read excel2007 file format (xlsx)*, Header `1`, both columns String.
Link the subjobs with **OnSubjobOk**.

## J03_dim_references — `stg.ref_*` → 5 small dimensions

Five subjobs: `tDBInput` → `tMap` → `tDBOutput`

- **tDBInput** query, e.g. `"SELECT TRIM(currency_code) AS code, TRIM(description) AS description FROM stg.ref_currency"`
- **tMap**: map `code` → `currency_code`, `description` → `description`. Filter: `row1.code != null && !row1.code.isEmpty()`.
- **tDBOutput** → `dwh.dim_currency`, Action on data: *Insert*. Do **not** map the key column (it is a SERIAL).

Same for `dim_account_category`, `dim_closure_reason`, `dim_industry`, `dim_lob` (from `stg.ref_target`).

## J04_dim_branch — distinct branch groups

`tDBInput` → `tMap` → `tDBOutput`

- Query: `"SELECT DISTINCT branch_group FROM stg.churn_raw WHERE branch_group IS NOT NULL AND branch_group <> ''"`
- tMap: `is_masked` = `"AG00".equals(row1.branch_group)`
- Output: `dwh.dim_branch` (insert, no key column).

## J05_dim_customer — one row per customer

```
tDBInput (customers) ──► tMap ──► tDBOutput (dwh.dim_customer)
                          ▲  ▲
   tDBInput dim_industry ─┘  └─ tDBInput dim_lob        (lookups)
```

- **Main tDBInput** — one row per customer (the first one found):
  ```sql
  "SELECT DISTINCT ON (customer_no) *
   FROM stg.churn_raw
   WHERE customer_no IS NOT NULL AND customer_no <> ''
   ORDER BY customer_no"
  ```
- **Lookup 1**: `"SELECT industry_code, industry_key FROM dwh.dim_industry"` — join `row1.industry` = `industry_code`, *Left Outer Join*.
- **Lookup 2**: `"SELECT lob_code, lob_key FROM dwh.dim_lob"` — join `row1.lob` = `lob_code`, *Left Outer Join*.
- **tMap output expressions** (`row1` = main flow, `row2`/`row3` = lookups):

  | Output column | Expression |
  |---|---|
  | `customer_no` | `row1.customer_no` |
  | `nationality_region` | `row1.nationality_region` |
  | `residence_region` | `row1.residence_region` |
  | `marital_status` | `row1.marital_status == null \|\| row1.marital_status.isEmpty() ? "Unknown" : row1.marital_status` |
  | `birth_period` (Integer) | `row1.birth_period == null \|\| row1.birth_period.isEmpty() ? null : Integer.parseInt(row1.birth_period)` |
  | `age_band` | see *Var* below |
  | `cust_opening_date` (Date) | `row1.cust_opening_date == null \|\| row1.cust_opening_date.isEmpty() ? null : TalendDate.parseDate("yyyyMMdd", row1.cust_opening_date)` |
  | `nature_client`, `partyclass` | same as source; empty → `"Unknown"` |
  | `score_kyc` | empty → `"Unknown"` |
  | `completed_file` (Boolean) | `"YES".equals(row1.completed_file)` |
  | `last_review_date`, `next_review_date` (Date) | same pattern as `cust_opening_date` |
  | `salary` (BigDecimal) | `row1.salary == null \|\| row1.salary.isEmpty() ? null : new BigDecimal(row1.salary)` |
  | `salary_known` (Boolean) | `row1.salary != null && !row1.salary.isEmpty()` |
  | `industry_key` (Integer) | `row2.industry_key == null ? -1 : row2.industry_key` |
  | `lob_key` (Integer) | `row3.lob_key == null ? -1 : row3.lob_key` |

  **Var** (tMap variables panel):
  - `age` = `row1.birth_period == null || row1.birth_period.isEmpty() ? null : Integer.parseInt(context.REF_DATE.substring(0,4)) - Integer.parseInt(row1.birth_period) - 2`
  - `age_band` = `Var.age == null ? "Unknown" : Var.age < 25 ? "<25" : Var.age < 35 ? "25-34" : Var.age < 45 ? "35-44" : Var.age < 55 ? "45-54" : Var.age < 65 ? "55-64" : "65+"`
- **tDBOutput** → `dwh.dim_customer`, insert, batch `10000`, key column not mapped.

## J06_fact_account — one row per account

```
tDBInput (accounts, aggregated) ──► tMap ──► tDBOutput (dwh.fact_account)
                                     ▲          └─► reject output → tLogRow / tFileOutputDelimited (reject count)
  lookups: dim_customer, dim_branch, dim_account_category, dim_currency, dim_closure_reason
```

- **Main tDBInput** — the aggregation to the account grain:
  ```sql
  "SELECT account_no,
          MIN(customer_no)                         AS customer_no,
          MIN(branch_group)                        AS branch_group,
          MIN(account_status)                      AS account_status,
          MIN(acct_opening_date)                   AS acct_opening_date,
          MIN(NULLIF(acct_close_date, ''))         AS acct_close_date,
          MIN(NULLIF(account_category, ''))        AS account_category,
          MIN(NULLIF(currency, ''))                AS currency,
          MIN(NULLIF(closure_reason, ''))          AS closure_reason,
          MIN(NULLIF(acct_balance, '')::NUMERIC)   AS balance,
          COUNT(*)                                 AS nb_products,
          COUNT(DISTINCT NULLIF(product_group, '')) AS nb_product_groups,
          SUM(NULLIF(amount, '')::NUMERIC)         AS total_amount
   FROM stg.churn_raw
   WHERE account_no <> '' AND account_status <> ''
   GROUP BY account_no"
  ```
- **Lookups** (all *Left Outer Join*, *Load once*):
  - `SELECT customer_no, customer_key FROM dwh.dim_customer` on `customer_no`
  - `SELECT branch_group, branch_key FROM dwh.dim_branch` on `branch_group`
  - `SELECT category_id, category_key FROM dwh.dim_account_category` on `account_category`
  - `SELECT currency_code, currency_key FROM dwh.dim_currency` on `currency`
  - `SELECT reason_id, reason_key FROM dwh.dim_closure_reason` on `closure_reason`
- **Var**:
  - `openD` = `row1.acct_opening_date == null || row1.acct_opening_date.isEmpty() ? null : TalendDate.parseDate("yyyyMMdd", row1.acct_opening_date)`
  - `closeD` = `row1.acct_close_date == null ? null : TalendDate.parseDate("yyyyMMdd", row1.acct_close_date)`
  - `endD` = `Var.closeD != null ? Var.closeD : TalendDate.parseDate("yyyyMMdd", context.REF_DATE)`
- **Output expressions**:

  | Output column | Expression |
  |---|---|
  | `account_no` | `row1.account_no` |
  | `customer_key` | `rowC.customer_key == null ? -1 : rowC.customer_key` (same pattern for branch, category, currency, reason) |
  | `opening_date_key` | `Var.openD == null ? -1 : Integer.parseInt(row1.acct_opening_date)` |
  | `close_date_key` | `Var.closeD == null ? -1 : Integer.parseInt(row1.acct_close_date)` |
  | `account_status` | `row1.account_status` |
  | `is_churn` (Short) | `"Closed".equals(row1.account_status) ? (short)1 : (short)0` |
  | `balance` | `row1.balance` (keep null) |
  | `nb_products`, `nb_product_groups`, `total_amount` | from the query |
  | `lifetime_days` | `Var.openD == null ? null : (int) TalendDate.diffDate(Var.endD, Var.openD, "dd")` |
  | `dq_close_before_open` | `Var.openD != null && Var.closeD != null && Var.closeD.before(Var.openD)` |

- Add a second tMap output **`rejects`** with *Catch lookup inner join reject* = true on the customer lookup
  (or a filter `rowC.customer_key == null`) → `tFileOutputDelimited` to a local file **outside the repo**, and
  `tLogRow` with the count. This shows data-quality control.
- **tDBOutput** → `dwh.fact_account`, insert, batch `10000`.

## J00_master — run everything

`tPrejob` → `tRunJob(J01)` → OnSubjobOk → `tRunJob(J02)` → … → `tRunJob(J06)` → `tPostjob` / `tWarn` "load finished".
In each `tRunJob`, tick *Transmit whole context*.

---

## After the load

1. Run `02_data_warehouse/checks/checks.sql` in pgAdmin.
2. Run `python 02_data_warehouse/checks/source_counts.py` and compare the values.
3. Put the comparison table and screenshots of each job in the report.

## Export to GitHub

Right-click each job (or the project) → **Export Job** / **Export items** → save the `.zip` in `01_etl/talend/`.
Before committing, open the zip and check: **no data file, no password** (the password is only a context value — set it to empty before exporting).
