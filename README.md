# RetailLens

Retail sales analysis of a Brazilian e-commerce marketplace, from raw CSVs to a Power BI dashboard with recommendations.

> **Status: Day 2 of 5.** Raw data loaded and profiled, cleaned into a star schema, and guarded by 25 data quality checks. SQL analysis and the dashboard follow on Days 3–5.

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

## Stack

PostgreSQL 16 (Docker) · Python 3.12 + pandas + SQLAlchemy (loading) · SQL (analysis) · Power BI Desktop + DAX (dashboard)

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

`run_all.py` runs these four steps in order and stops at the first failure:

| Step | Script | What it does |
|---|---|---|
| 1 | `load_raw.py --recreate` | builds the `raw` schema and loads all 9 CSVs (~20 s) |
| 2 | `profile_raw.py` | rewrites `docs/data_profile.md` |
| 3 | `build_analytics.py` | rebuilds the `analytics` star schema (~10 s) |
| 4 | `run_checks.py` | runs `sql/checks.sql`; exits 1 if any check returns rows |

Every step is safe to run again.

## Project layout

```
sql/        01_raw_schema.sql (raw tables), 02_profile_raw.sql (profiling queries),
            03_analytics_schema.sql (star schema), checks.sql (data quality checks)
scripts/    run_all.py, load_raw.py, profile_raw.py, build_analytics.py, run_checks.py,
            db.py (connection from .env)
docs/       data_dictionary.md, data_profile.md, cleaning_rules.md, model.md
notebooks/  ad-hoc exploration only
data/raw/   the Olist CSVs (gitignored)
```

## Screenshots

Dashboard screenshots arrive with the Power BI build on Day 4.

## Key findings so far

- **R$13.22M of delivered revenue** across 96,478 orders. Only delivered orders count; the 1,721 orders stuck in shipped, invoiced or processing were almost all past their delivery estimate when the data ends.
- **Only 3.1% of 96,096 customers bought twice.** Growth depends on new customers, so retention is the first business question to dig into.
- **Late delivery is what sinks reviews.** 6.8% of delivered orders arrived late. Late orders average **2.3 stars against 4.3** for on-time orders, and **62% of them get a 1 or 2**, against 9%. Day 3 breaks this down by region and seller.
- The top categories by revenue are Health & Beauty, Watches & Gifts and Bed, Bath & Table.

Full analysis and recommendations come on Days 3–5.
