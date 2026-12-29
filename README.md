# RetailLens

Retail sales analysis of a Brazilian e-commerce marketplace, from raw CSVs to a Power BI dashboard with recommendations.

> **Status: Day 1 of 5.** Raw data loaded into PostgreSQL and profiled. Cleaning, star schema, SQL analysis and the dashboard follow on Days 2–5.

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

# 4. Put the 9 Olist CSVs in data/raw/, then load and profile
python scripts/load_raw.py --recreate   # builds the raw schema and loads all 9 tables (~20 s)
python scripts/profile_raw.py           # rewrites docs/data_profile.md
```

`load_raw.py` is safe to run again: it reloads every table inside one transaction.

## Project layout

```
sql/        01_raw_schema.sql (raw tables, keys), 02_profile_raw.sql (profiling queries)
scripts/    load_raw.py, profile_raw.py, db.py (connection from .env)
docs/       data_dictionary.md, data_profile.md
notebooks/  ad-hoc exploration only
data/raw/   the Olist CSVs (gitignored)
```

## Screenshots

Dashboard screenshots arrive with the Power BI build on Day 4.

## Key findings so far (from data profiling)

- **99,441 orders**, 97% delivered. Monthly trends should use **Feb 2017 to Aug 2018**; the months before and after are too thin.
- **Only 3.1% of 96,096 customers bought twice.** Growth depends on new customers, which makes retention the first business question to dig into.
- **6.8% of delivered orders arrived late**, and **14.7% of reviews score 1 or 2**. Day 3 tests how closely the two are linked.

Full analysis and recommendations come on Days 3–5.
