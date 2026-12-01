# 02 — Data Warehouse

PostgreSQL star schema at **account grain**, loaded by the Talend jobs described in
[`01_etl/talend/TALEND_JOBS.md`](../01_etl/talend/TALEND_JOBS.md).

## Contents

| File | Description |
|---|---|
| `schema/create_tables.sql` | Creates the `stg` (staging) and `dwh` (star schema) schemas, the date dimension, the "Unknown" members and a flat view `dwh.v_account_churn` |
| `checks/checks.sql` | Load checks: volumes, source vs warehouse, referential integrity, business consistency |
| `checks/source_counts.py` | Expected values computed from the source files (aggregates only) + `REF_DATE` for Talend |

## Star schema

```mermaid
erDiagram
    fact_account }o--|| dim_customer : customer_key
    fact_account }o--|| dim_branch : branch_key
    fact_account }o--|| dim_account_category : category_key
    fact_account }o--|| dim_currency : currency_key
    fact_account }o--|| dim_closure_reason : reason_key
    fact_account }o--|| dim_date : "opening_date_key"
    fact_account }o--|| dim_date : "close_date_key"
    dim_customer }o--|| dim_industry : industry_key
    dim_customer }o--|| dim_lob : lob_key

    fact_account {
        string account_no PK
        int is_churn
        numeric balance
        int nb_products
        int nb_product_groups
        numeric total_amount
        int lifetime_days
        bool dq_close_before_open
    }
```

**Grain**: one row per account (`ACCOUNT_NO`) with a status. Justification: churn is defined as an account
closure, and the raw file repeats each account on several rows (customer × account × product).
Customers without an account stay in `dim_customer` but have no fact row.

**Design choices**
- `dim_date` is generated (no calendar provided) and used twice (role-playing: opening and close date).
- Every dimension has an **Unknown member (key -1)**: the fact table never has a NULL foreign key;
  an active account has `close_date_key = -1`.
- `dim_industry` and `dim_lob` hang off `dim_customer` (light snowflake) because they describe the customer.
- `balance` stays NULL when missing (never replaced by 0) — it is a leakage variable for ML but useful for reporting.

## How to run (Windows, pgAdmin)

1. pgAdmin → right-click *Databases* → *Create* → `churn_dwh`.
2. Select `churn_dwh` → *Query Tool* → open `schema/create_tables.sql` → *Execute* (F5).
3. Run the Talend master job `J00_master`.
4. Run `checks/checks.sql`, then from the project root:
   ```bat
   python 02_data_warehouse\checks\source_counts.py
   ```
   and compare both outputs.
