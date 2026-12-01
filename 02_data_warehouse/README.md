# 02 — Data Warehouse

Put here everything related to the **dimensional model** and the data warehouse:

- **PostgreSQL** SQL scripts that create the tables (facts + dimensions), run with **pgAdmin**.
- Queries that check the load performed by Talend.
- Star schema diagram.
- Documentation of the KPIs and their calculation rules.

## Suggested structure

```
02_data_warehouse/
├── schema/
│   ├── create_tables.sql
│   └── star_schema.png
├── checks/
│   └── checks.sql
├── kpis.md              # list and formula of each KPI
└── README.md
```
