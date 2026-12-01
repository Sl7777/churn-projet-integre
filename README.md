# Integrated Project — Customer Churn Analysis and Prediction

> **School**: ESPRIT School of Business — Bachelor (L3) Business Computing BI
> **Project tutors**: Aymen Ben Brik and Hela Hammami
> **Year**: 2026

End-to-end decision-support solution to understand, measure and anticipate churn:
data understanding → Talend ETL → PostgreSQL data warehouse → Power BI reporting →
predictive models (LSTM/RNN + Machine Learning) → deployed web application.

**Deployed application**: _to be completed (URL)_

## Team

| Name | Main role | Branch |
|---|---|---|
| _To be completed_ | Data understanding + Talend ETL | `feature/etl` |
| _To be completed_ | Data warehouse + Power BI / DAX | `feature/dwh-powerbi` |
| _To be completed_ | Time series (LSTM/RNN) | `feature/time-series` |
| _To be completed_ | Churn ML + web app + UML | `feature/ml-webapp` |

## Repository structure

| Folder | Content |
|---|---|
| `01_etl/` | Univariate analysis (notebooks), exported Talend jobs, pipeline diagram |
| `02_data_warehouse/` | PostgreSQL SQL scripts, star schema, load checks |
| `03_power_bi/` | Screenshots and DAX measure documentation (`.pbix` delivered outside GitHub) |
| `04_machine_learning/` | Time series (LSTM/RNN) and churn notebooks |
| `05_web_app/` | Web application, UML diagrams, deployment |
| `06_report/` | Report sources and final PDF |
| `07_presentation/` | Defense slides |
| `docs/` | Team working guide |
| `data/` | **Local only, ignored by git** (see `data/README.md`) |

## Installation

Prerequisites: Python **3.11 or 3.12** (TensorFlow), Git, PostgreSQL + pgAdmin, Talend, Power BI Desktop.

```bash
git clone <repository-url>
cd churn-projet-integre
python3.12 -m venv venv
source venv/bin/activate        # Windows: venv\Scripts\activate
pip install -r requirements.txt
```

Then copy the data files into `data/` (see `data/README.md`).

## Rules

- No data in the repository: `data/`, `*.csv`, `*.xlsx`, `*.pkl`, `*.pbix` are ignored.
- No re-identification attempt and no assumption about the origin of the data.
- The public application only shows aggregates and fictional profiles.
- Each member works on their own `feature/...` branch and opens a Pull Request to `main`.

## Deliverables

1. GitHub repository link · 2. PDF report (`06_report/`) · 3. Slides (`07_presentation/`) ·
4. Application URL · 5. UML diagrams (`05_web_app/docs/uml/`)
