-- =====================================================================
-- Churn project — Data warehouse (PostgreSQL)
-- Star schema at ACCOUNT grain: one row in fact_account per ACCOUNT_NO
--
-- How to run: pgAdmin → create database "churn_dwh" → Query Tool → open
-- this file → Execute (F5). The script can be re-run: it drops and
-- recreates everything.
--
-- Two schemas:
--   stg  = staging: raw copy of the source files, all text (loaded by Talend J01/J02)
--   dwh  = star schema: dimensions + fact (loaded by Talend J03–J06)
-- =====================================================================

DROP SCHEMA IF EXISTS dwh CASCADE;
DROP SCHEMA IF EXISTS stg CASCADE;
CREATE SCHEMA stg;
CREATE SCHEMA dwh;

-- ---------------------------------------------------------------------
-- 1. STAGING — exact copy of the sources, every column as text
-- ---------------------------------------------------------------------
CREATE TABLE stg.churn_raw (
    customer_no         TEXT,
    account_no          TEXT,
    nationality_region  TEXT,
    residence_region    TEXT,
    marital_status      TEXT,
    cust_opening_date   TEXT,
    birth_period        TEXT,
    nature_client       TEXT,
    branch_group        TEXT,
    score_kyc           TEXT,
    completed_file      TEXT,
    last_review_date    TEXT,
    next_review_date    TEXT,     -- source column is NEXT__REVIEW_DATE (double underscore)
    account_status      TEXT,
    acct_opening_date   TEXT,
    account_category    TEXT,
    account_type_desc   TEXT,
    currency            TEXT,
    acct_close_date     TEXT,
    closure_reason      TEXT,
    acct_balance        TEXT,
    industry            TEXT,
    salary              TEXT,
    product_group       TEXT,
    product_line        TEXT,
    startdate           TEXT,
    maturitydate        TEXT,
    amount              TEXT,
    fixedrate           TEXT,
    product_status      TEXT,
    partyclass          TEXT,
    lob                 TEXT
);

-- The 5 reference files have the same shape: a code + a DESCRIPTION
CREATE TABLE stg.ref_account_category (category_id   TEXT, description TEXT);
CREATE TABLE stg.ref_closure_reason   (reason_id     TEXT, description TEXT);
CREATE TABLE stg.ref_currency         (currency_code TEXT, description TEXT);
CREATE TABLE stg.ref_industry         (industry_code TEXT, description TEXT);
CREATE TABLE stg.ref_target           (target_code   TEXT, description TEXT);

-- ---------------------------------------------------------------------
-- 2. DIMENSIONS
-- Each dimension has a surrogate key (SERIAL) and an "Unknown" member
-- with key -1, so the fact table never has a NULL foreign key.
-- ---------------------------------------------------------------------

-- 2.1 Date dimension (no calendar is provided: we generate it)
CREATE TABLE dwh.dim_date (
    date_key      INT PRIMARY KEY,      -- YYYYMMDD, -1 = no date
    full_date     DATE,
    year          INT,
    quarter       INT,
    month         INT,
    month_name    VARCHAR(10),
    iso_week      INT,
    week_start    DATE,                 -- Monday of the week (closures are weekly)
    day_of_week   INT                   -- 1 = Monday … 7 = Sunday
);

INSERT INTO dwh.dim_date VALUES (-1, NULL, NULL, NULL, NULL, 'Unknown', NULL, NULL, NULL);

INSERT INTO dwh.dim_date
SELECT TO_CHAR(d, 'YYYYMMDD')::INT,
       d::DATE,
       EXTRACT(YEAR    FROM d)::INT,
       EXTRACT(QUARTER FROM d)::INT,
       EXTRACT(MONTH   FROM d)::INT,
       TO_CHAR(d, 'FMMonth'),
       EXTRACT(WEEK    FROM d)::INT,
       DATE_TRUNC('week', d)::DATE,
       EXTRACT(ISODOW  FROM d)::INT
FROM GENERATE_SERIES('1900-01-01'::DATE, '2099-12-31'::DATE, INTERVAL '1 day') AS d;

-- 2.2 Small dimensions from the reference files
CREATE TABLE dwh.dim_account_category (
    category_key  SERIAL PRIMARY KEY,
    category_id   VARCHAR(20) UNIQUE NOT NULL,
    description   VARCHAR(100)
);
CREATE TABLE dwh.dim_closure_reason (
    reason_key    SERIAL PRIMARY KEY,
    reason_id     VARCHAR(20) UNIQUE NOT NULL,
    description   VARCHAR(100)
);
CREATE TABLE dwh.dim_currency (
    currency_key  SERIAL PRIMARY KEY,
    currency_code VARCHAR(10) UNIQUE NOT NULL,
    description   VARCHAR(100)
);
CREATE TABLE dwh.dim_industry (
    industry_key  SERIAL PRIMARY KEY,
    industry_code VARCHAR(10) UNIQUE NOT NULL,
    description   VARCHAR(100)
);
CREATE TABLE dwh.dim_lob (                       -- line of business (TARGET.xlsx)
    lob_key       SERIAL PRIMARY KEY,
    lob_code      VARCHAR(10) UNIQUE NOT NULL,
    description   VARCHAR(100)
);
CREATE TABLE dwh.dim_branch (
    branch_key    SERIAL PRIMARY KEY,
    branch_group  VARCHAR(10) UNIQUE NOT NULL,   -- AG01…AG20, AG00 = masked
    is_masked     BOOLEAN NOT NULL DEFAULT FALSE
);

-- 2.3 Customer dimension (one row per CUSTOMER_NO)
CREATE TABLE dwh.dim_customer (
    customer_key        SERIAL PRIMARY KEY,
    customer_no         VARCHAR(20) UNIQUE NOT NULL,
    nationality_region  VARCHAR(30),
    residence_region    VARCHAR(30),
    marital_status      VARCHAR(10),       -- C, M, D, V or 'Unknown'
    birth_period        INT,               -- start of the 5-year band, NULL if unknown
    age_band            VARCHAR(20),       -- e.g. '30-39', 'Unknown'
    cust_opening_date   DATE,
    nature_client       VARCHAR(10),       -- PPH, PM, PRO, TRPP, TRPM
    partyclass          VARCHAR(30),       -- Retail, Premium, Corporate Small, Corporate
    score_kyc           VARCHAR(20),
    completed_file      BOOLEAN NOT NULL DEFAULT FALSE,
    last_review_date    DATE,
    next_review_date    DATE,
    salary              NUMERIC(14, 2),
    salary_known        BOOLEAN NOT NULL DEFAULT FALSE,
    industry_key        INT NOT NULL DEFAULT -1 REFERENCES dwh.dim_industry (industry_key),
    lob_key             INT NOT NULL DEFAULT -1 REFERENCES dwh.dim_lob (lob_key)
);

-- Unknown members (key -1)
INSERT INTO dwh.dim_account_category VALUES (-1, 'UNKNOWN', 'Unknown');
INSERT INTO dwh.dim_closure_reason   VALUES (-1, 'NONE',    'Not closed / unknown');
INSERT INTO dwh.dim_currency         VALUES (-1, 'UNK',     'Unknown');
INSERT INTO dwh.dim_industry         VALUES (-1, '?',       'Unknown');
INSERT INTO dwh.dim_lob              VALUES (-1, '?',       'Unknown');
INSERT INTO dwh.dim_branch           VALUES (-1, 'UNKNOWN', FALSE);
INSERT INTO dwh.dim_customer (customer_key, customer_no) VALUES (-1, 'UNKNOWN');

-- ---------------------------------------------------------------------
-- 3. FACT TABLE — grain: one row per account (ACCOUNT_NO)
-- Rows without ACCOUNT_NO or without ACCOUNT_STATUS are not loaded here
-- (customers without an account stay in dim_customer).
-- ---------------------------------------------------------------------
CREATE TABLE dwh.fact_account (
    account_no          VARCHAR(20) PRIMARY KEY,           -- degenerate dimension
    customer_key        INT NOT NULL REFERENCES dwh.dim_customer         (customer_key),
    branch_key          INT NOT NULL REFERENCES dwh.dim_branch           (branch_key),
    category_key        INT NOT NULL REFERENCES dwh.dim_account_category (category_key),
    currency_key        INT NOT NULL REFERENCES dwh.dim_currency         (currency_key),
    reason_key          INT NOT NULL REFERENCES dwh.dim_closure_reason   (reason_key),
    opening_date_key    INT NOT NULL REFERENCES dwh.dim_date             (date_key),
    close_date_key      INT NOT NULL REFERENCES dwh.dim_date             (date_key),  -- -1 if active
    account_status      VARCHAR(10) NOT NULL,              -- Active / Closed
    is_churn            SMALLINT NOT NULL CHECK (is_churn IN (0, 1)),
    balance             NUMERIC(16, 2),                    -- NULL kept as NULL (do not replace by 0)
    nb_products         INT NOT NULL DEFAULT 0,            -- source rows for this account
    nb_product_groups   INT NOT NULL DEFAULT 0,            -- distinct PRODUCT_GROUP
    total_amount        NUMERIC(16, 2),                    -- sum of AMOUNT (capped values)
    lifetime_days       INT,                               -- close (or reference) date − opening date
    dq_close_before_open BOOLEAN NOT NULL DEFAULT FALSE    -- data-quality flag (see phase 1)
);

-- Indexes on foreign keys (faster Power BI queries and checks)
CREATE INDEX ix_fact_customer   ON dwh.fact_account (customer_key);
CREATE INDEX ix_fact_open_date  ON dwh.fact_account (opening_date_key);
CREATE INDEX ix_fact_close_date ON dwh.fact_account (close_date_key);
CREATE INDEX ix_fact_category   ON dwh.fact_account (category_key);
CREATE INDEX ix_fact_branch     ON dwh.fact_account (branch_key);

-- ---------------------------------------------------------------------
-- 4. Convenience view for Power BI / Python (flat, one row per account)
-- ---------------------------------------------------------------------
CREATE VIEW dwh.v_account_churn AS
SELECT f.account_no,
       f.account_status,
       f.is_churn,
       f.balance,
       f.nb_products,
       f.nb_product_groups,
       f.lifetime_days,
       od.full_date        AS opening_date,
       cd.full_date        AS close_date,
       cd.week_start       AS close_week,
       c.customer_no,
       c.nationality_region,
       c.residence_region,
       c.marital_status,
       c.age_band,
       c.nature_client,
       c.partyclass,
       c.score_kyc,
       c.completed_file,
       c.salary_known,
       i.description       AS industry,
       l.description       AS line_of_business,
       b.branch_group,
       ac.description      AS account_category,
       cu.description      AS currency,
       r.description       AS closure_reason
FROM dwh.fact_account f
JOIN dwh.dim_customer         c  ON c.customer_key  = f.customer_key
JOIN dwh.dim_industry         i  ON i.industry_key  = c.industry_key
JOIN dwh.dim_lob              l  ON l.lob_key       = c.lob_key
JOIN dwh.dim_branch           b  ON b.branch_key    = f.branch_key
JOIN dwh.dim_account_category ac ON ac.category_key = f.category_key
JOIN dwh.dim_currency         cu ON cu.currency_key = f.currency_key
JOIN dwh.dim_closure_reason   r  ON r.reason_key    = f.reason_key
JOIN dwh.dim_date             od ON od.date_key     = f.opening_date_key
JOIN dwh.dim_date             cd ON cd.date_key     = f.close_date_key;
