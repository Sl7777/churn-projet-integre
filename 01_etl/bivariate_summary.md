# Bivariate analysis — summary (bonus, phase 1)

Notebook: [`notebooks/02_bivariate_analysis.ipynb`](notebooks/02_bivariate_analysis.ipynb) ·
Figures: [`figures/bivariate_categorical.png`](figures/bivariate_categorical.png), [`figures/bivariate_numerical.png`](figures/bivariate_numerical.png)

**Grain:** one row per account (410,309 accounts, overall churn rate **36.12 %**).
**Methods:** categorical → churn rate per modality, chi² test, **Cramér's V**; numerical → Mann-Whitney U test, **rank-biserial** effect size.
With 410k rows every test is "significant" (p < 0.001), so variables are ranked by **effect size**, not by p-value.

## Categorical variables × churn (sorted by Cramér's V)

| Variable | Modalities | Cramér's V | Churn rate range (modalities ≥ 500 accounts) | Reading |
|---|---|---|---|---|
| ACCOUNT_CATEGORY | 15 | **0.790** | 7.5 % → 100 % | ⚠️ leakage: empty category = 100 % churn |
| CURRENCY | 6 | **0.760** | 14.7 % → 100 % | ⚠️ leakage: empty currency = 100 % churn |
| completed_file | 2 | 0.207 | 26.4 % (YES) → 46.3 % (no) | strongest usable signal |
| age_band | 6 | 0.124 | 15.5 % (<25) → 43.7 % (25-34) | young adults churn most, under-25 least |
| BRANCH_GROUP | 21 | 0.076 | 24.1 % → 45.0 % | moderate differences between branch groups |
| LOB | 6 | 0.075 | 28.6 % → 50.2 % | line 13 churns most |
| SCORE_KYC | 6 | 0.074 | 26.8 % → 39.9 % | |
| PARTYCLASS | 4 | 0.072 | 28.6 % → 46.4 % | |
| INDUSTRY | 21 | 0.051 | 24.8 % → 49.3 % | weak |
| RESIDENCE_REGION | 6 | 0.040 | 35.8 % → 49.5 % | weak |
| NATIONALITY_REGION | 6 | 0.036 | 35.8 % → 47.2 % | weak |
| MARITAL_STATUS | 5 | 0.035 | 30.8 % → 40.8 % | weak |
| NATURE_CLIENT | 4 | 0.029 | 32.5 % → 36.7 % | almost none |
| salary_known | 2 | 0.017 | 34.9 % → 36.7 % | almost none |

## Numerical variables × churn

| Variable | n | Median closed / active | Mean closed / active | Rank-biserial | Reading |
|---|---|---|---|---|---|
| nb_product_groups | 410,309 | 0 / 1 | 0.24 / 0.85 | **0.613** | ⚠️ leakage: products are gone once the account is closed |
| nb_products | 410,309 | 1 / 1 | 1.20 / 1.00 | -0.096 | small |
| salary | 128,212 | 600 / 600 | 886 / 940 | 0.024 | negligible |
| customer_seniority_years | 407,662 | 12.1 / 13.1 | 12.8 / 12.6 | -0.017 | negligible |
| age | 361,530 | 47 / 47 | 48.7 / 48.5 | 0.011 | negligible as a number — but non-linear (see age_band) |

## Conclusions for the next phases

1. **Target leakage (phase 4):** `ACCOUNT_CATEGORY` / `CURRENCY` when empty, `nb_product_groups`, and also
   `ACCT_BALANCE`, `ACCT_CLOSE_DATE`, `CLOSURE_REASON`, product status and dates describe the account **after** its
   closure. They must not be used as-is to predict churn (an empty value can be turned into a "missing" flag only if it
   is known *before* the closure — otherwise drop it).
2. **Useful features:** `completed_file`, `age_band` (keep the bands — the effect of age is not linear),
   `LOB`, `SCORE_KYC`, `PARTYCLASS`, `BRANCH_GROUP`, `INDUSTRY`, plus the customer seniority.
3. **Power BI (phase 3):** the "Churn analysis" page can directly use these cuts: completed file, age band,
   line of business, customer class, branch group.
