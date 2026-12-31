# RetailLens

Retail sales analysis of a Brazilian e-commerce marketplace, from raw CSVs to a Power BI dashboard with recommendations.

> **Status: Day 4 of 5.** Data loaded, cleaned into a star schema, checked, analysed with 10 SQL questions, and turned into a 3-page Power BI report whose numbers match the SQL. Recommendations and polish follow on Day 5.

## Business problem

Olist connects thousands of small sellers to Brazilian shoppers. The questions this project answers for the marketplace:

- **Revenue:** how much is sold, how it trends, and which months and regions drive it.
- **Customers:** how many buy again, and what they are worth.
- **Products:** which categories carry revenue, and which underperform.
- **Delivery:** how often orders arrive late, and where.
- **Reviews:** what drives low scores, and what to fix first.

## Data

[Olist Brazilian E-Commerce Public Dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (Kaggle): 9 CSVs, about 100k orders from September 2016 to October 2018. The CSVs are not committed; download them into `data/raw/`.

- What each table means: [docs/data_dictionary.md](docs/data_dictionary.md)
- Row counts and data quality: [docs/data_profile.md](docs/data_profile.md)
- Cleaning rules (what counts as revenue, late, etc.): [docs/cleaning_rules.md](docs/cleaning_rules.md)
- Star schema diagram and table grains: [docs/model.md](docs/model.md)
- Answers to the 10 analysis questions: [docs/findings.md](docs/findings.md)

## Stack

PostgreSQL 16 (Docker) · Python 3.12 + pandas + SQLAlchemy (loading) · SQL (analysis) · Power BI Desktop + DAX (dashboard, built from [powerbi/BUILD_GUIDE.md](powerbi/BUILD_GUIDE.md))

## How to run

Needs Docker Desktop and Python 3.12.

```bash
# 1. Settings: copy the template, then set your own password in .env
cp .env.example .env              # Windows cmd: copy .env.example .env

# 2. Start PostgreSQL (host port 5433 by default; change POSTGRES_PORT in .env)
docker compose up -d

# 3. Python environment
python -m venv .venv
source .venv/bin/activate        # Windows: .venv\Scripts\activate
pip install -r requirements.txt

# 4. Put the 9 Olist CSVs in data/raw/, then run everything
python scripts/run_all.py
```

`run_all.py` runs these five steps in order and stops at the first failure:

| Step | Script | What it does |
|---|---|---|
| 1 | `load_raw.py --recreate` | builds the `raw` schema and loads all 9 CSVs (~20 s) |
| 2 | `profile_raw.py` | rewrites `docs/data_profile.md` |
| 3 | `build_analytics.py` | rebuilds the `analytics` star schema (~25 s) |
| 4 | `run_checks.py` | runs the 32 checks in `sql/checks.sql`; exits 1 if any returns rows |
| 5 | `run_analysis.py` | runs each query in `sql/analysis/` and saves it to `outputs/*.csv`, including the Power BI KPI reference |

Every step is safe to run again.

**Power BI report:** with the database running, open `powerbi/RetailLens.pbix` and click **Home → Refresh**. The same report is also saved as a Power BI project (`powerbi/RetailLens.pbip`), and its pages are generated from code by `powerbi/build_report_pages.py`. To build it by hand instead, follow [powerbi/BUILD_GUIDE.md](powerbi/BUILD_GUIDE.md), then check the numbers with [powerbi/CHECKLIST.md](powerbi/CHECKLIST.md).

## Project layout

```
sql/        01_raw_schema.sql (raw tables), 02_profile_raw.sql (profiling queries),
            03_analytics_schema.sql (star schema), checks.sql (data quality checks)
sql/analysis/  one query per business question (01 to 10), 11 = Power BI KPI reference
scripts/    run_all.py, load_raw.py, profile_raw.py, build_analytics.py, run_checks.py,
            run_analysis.py, db.py (connection from .env)
outputs/    one CSV per analysis query
powerbi/    RetailLens.pbix, RetailLens.pbip (+ .Report/.SemanticModel folders), build_report_pages.py,
            measures.dax, retaillens_theme.json, BUILD_GUIDE.md, CHECKLIST.md
docs/       data_dictionary.md, data_profile.md, cleaning_rules.md, model.md, findings.md
notebooks/  ad-hoc exploration only
data/raw/   the Olist CSVs (gitignored)
```

## Screenshots

Three report pages built in Power BI Desktop. The full report is in [docs/RetailLens_report.pdf](docs/RetailLens_report.pdf).

| Executive overview | Customers | Operations |
|---|---|---|
| ![Executive overview](docs/screenshots/01_executive_overview.png) | ![Customers](docs/screenshots/02_customers.png) | ![Operations](docs/screenshots/03_operations.png) |

## Key findings

- **Growth stalled in 2018.** Total revenue is R$13.2M, and Jan–Aug 2018 was up 141% on the same months of 2017, but monthly revenue has been flat since January 2018 at R$0.83M–0.98M a month. Order value is stuck at about R$137.
- **Customers don't come back.** Only 2.2% bought again on a later day; a further 0.8% looked like repeaters but had only split one basket into several orders. "Lapsed big spenders" (one-time buyers of R$110+) are 22.5% of customers but **43% of revenue**.
- **Late delivery costs a full star or more.** Late orders average **2.27 stars against 4.29**. Lateness is concentrated: Alagoas is late 21% of the time and Rio 12% (vs São Paulo's 4.5%), and 3% of sellers cause half of all late orders.
- **São Paulo is 38% of revenue.** The top 10 categories make up 62%, led by Health & Beauty. Credit cards pay for 77% of orders, at 3.5 instalments on average.

Details and the numbers behind them: [docs/findings.md](docs/findings.md).
