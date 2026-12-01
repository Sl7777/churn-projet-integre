-- =====================================================================
-- Load checks: compare the warehouse with the source.
-- Run in pgAdmin (Query Tool) after the Talend master job J00 has run.
-- Compare each result with the "expected" value printed by
--   python 02_data_warehouse/checks/source_counts.py
-- and copy both columns into the report (section "DWH and ETL").
-- =====================================================================

-- 1. Staging = source file ------------------------------------------------
SELECT 'stg rows'                AS check_name, COUNT(*) AS value FROM stg.churn_raw
UNION ALL SELECT 'stg distinct customers', COUNT(DISTINCT customer_no) FROM stg.churn_raw
UNION ALL SELECT 'stg distinct accounts',  COUNT(DISTINCT account_no)  FROM stg.churn_raw
UNION ALL SELECT 'ref account_category',   COUNT(*) FROM stg.ref_account_category
UNION ALL SELECT 'ref closure_reason',     COUNT(*) FROM stg.ref_closure_reason
UNION ALL SELECT 'ref currency',           COUNT(*) FROM stg.ref_currency
UNION ALL SELECT 'ref industry',           COUNT(*) FROM stg.ref_industry
UNION ALL SELECT 'ref target (lob)',       COUNT(*) FROM stg.ref_target;

-- 2. Volumes in the star schema (the -1 "Unknown" members are excluded) ----
SELECT 'dim_customer'           AS table_name, COUNT(*) AS nb_rows FROM dwh.dim_customer         WHERE customer_key <> -1
UNION ALL SELECT 'dim_branch',           COUNT(*) FROM dwh.dim_branch           WHERE branch_key   <> -1
UNION ALL SELECT 'dim_account_category', COUNT(*) FROM dwh.dim_account_category WHERE category_key <> -1
UNION ALL SELECT 'dim_closure_reason',   COUNT(*) FROM dwh.dim_closure_reason   WHERE reason_key   <> -1
UNION ALL SELECT 'dim_currency',         COUNT(*) FROM dwh.dim_currency         WHERE currency_key <> -1
UNION ALL SELECT 'dim_industry',         COUNT(*) FROM dwh.dim_industry         WHERE industry_key <> -1
UNION ALL SELECT 'dim_lob',              COUNT(*) FROM dwh.dim_lob              WHERE lob_key      <> -1
UNION ALL SELECT 'fact_account',         COUNT(*) FROM dwh.fact_account;

-- 3. Source vs fact: number of accounts with a status, closed accounts, churn rate
WITH src AS (
    SELECT COUNT(DISTINCT account_no)                                         AS accounts,
           COUNT(DISTINCT account_no) FILTER (WHERE account_status = 'Closed') AS closed
    FROM stg.churn_raw
    WHERE account_no IS NOT NULL AND account_no <> ''
      AND account_status IS NOT NULL AND account_status <> ''
), dwh AS (
    SELECT COUNT(*) AS accounts, SUM(is_churn) AS closed FROM dwh.fact_account
)
SELECT src.accounts AS src_accounts, dwh.accounts AS dwh_accounts,
       src.closed   AS src_closed,   dwh.closed   AS dwh_closed,
       ROUND(100.0 * src.closed / NULLIF(src.accounts, 0), 2) AS src_churn_pct,
       ROUND(100.0 * dwh.closed / NULLIF(dwh.accounts, 0), 2) AS dwh_churn_pct,
       CASE WHEN src.accounts = dwh.accounts AND src.closed = dwh.closed THEN 'OK' ELSE 'MISMATCH' END AS status
FROM src, dwh;

-- 4. Referential integrity: facts pointing to the "Unknown" member --------
--    (should be 0 for customer; small and explained for the others)
SELECT 'unknown customer'  AS check_name, COUNT(*) AS nb FROM dwh.fact_account WHERE customer_key = -1
UNION ALL SELECT 'unknown branch',          COUNT(*) FROM dwh.fact_account WHERE branch_key   = -1
UNION ALL SELECT 'unknown category',        COUNT(*) FROM dwh.fact_account WHERE category_key = -1
UNION ALL SELECT 'unknown currency',        COUNT(*) FROM dwh.fact_account WHERE currency_key = -1
UNION ALL SELECT 'unknown opening date',    COUNT(*) FROM dwh.fact_account WHERE opening_date_key = -1
UNION ALL SELECT 'customer without industry', COUNT(*) FROM dwh.dim_customer WHERE industry_key = -1 AND customer_key <> -1
UNION ALL SELECT 'customer without lob',      COUNT(*) FROM dwh.dim_customer WHERE lob_key      = -1 AND customer_key <> -1;

-- 5. Business consistency ---------------------------------------------------
-- 5.1 A closed account must have a close date; an active one must not
SELECT account_status,
       COUNT(*)                                   AS accounts,
       COUNT(*) FILTER (WHERE close_date_key = -1)  AS without_close_date,
       COUNT(*) FILTER (WHERE close_date_key <> -1) AS with_close_date
FROM dwh.fact_account
GROUP BY account_status;

-- 5.2 is_churn agrees with the status
SELECT COUNT(*) AS inconsistent_churn_flag
FROM dwh.fact_account
WHERE (account_status = 'Closed' AND is_churn <> 1)
   OR (account_status = 'Active' AND is_churn <> 0);

-- 5.3 Closure reason only for closed accounts
SELECT account_status, COUNT(*) FILTER (WHERE reason_key <> -1) AS with_reason
FROM dwh.fact_account GROUP BY account_status;

-- 5.4 Data-quality flag: closed before opened (known anomaly from phase 1)
SELECT COUNT(*) FILTER (WHERE dq_close_before_open) AS close_before_open,
       COUNT(*)                                       AS accounts
FROM dwh.fact_account;

-- 6. Measures: sum of balances, source vs warehouse (one balance per account)
WITH src AS (
    SELECT DISTINCT ON (account_no) account_no, NULLIF(acct_balance, '')::NUMERIC AS balance
    FROM stg.churn_raw
    WHERE account_no <> '' AND account_status <> ''
    ORDER BY account_no
)
SELECT (SELECT ROUND(SUM(balance)) FROM src)               AS src_sum_balance,
       (SELECT ROUND(SUM(balance)) FROM dwh.fact_account)  AS dwh_sum_balance,
       (SELECT COUNT(*) FROM src WHERE balance IS NULL)    AS src_null_balance,
       (SELECT COUNT(*) FROM dwh.fact_account WHERE balance IS NULL) AS dwh_null_balance;

-- 7. Churn rate by partyclass (quick sanity check before Power BI) -------
SELECT c.partyclass,
       COUNT(*)                          AS accounts,
       ROUND(100.0 * AVG(f.is_churn), 1) AS churn_pct
FROM dwh.fact_account f
JOIN dwh.dim_customer c ON c.customer_key = f.customer_key
GROUP BY c.partyclass
ORDER BY accounts DESC;
