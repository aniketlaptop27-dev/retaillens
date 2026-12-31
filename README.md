# RetailLens

Retail sales analysis of a Brazilian e-commerce marketplace: raw CSVs → PostgreSQL star schema → SQL analysis → Power BI dashboard → business recommendations.

## Business problem

Olist connects thousands of small sellers to Brazilian shoppers. Management wants to know:
- where revenue comes from and whether it is still growing;
- whether customers come back;
- what drives bad reviews;
- what to fix first.

This project answers those questions with numbers that are checked end to end, then turns them into [five recommendations](docs/recommendations.md).

## Dataset

[Olist Brazilian E-Commerce Public Dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (Kaggle, CC BY-NC-SA 4.0). It has 9 CSVs covering about 99k orders, 96k customers and 3k sellers, from September 2016 to October 2018. The CSVs are not committed: download them into `data/raw/`.

## Stack

| Layer | Tools |
|---|---|
| Database | PostgreSQL 16 in Docker |
| Loading and checks | Python 3.12, pandas, SQLAlchemy |
| Modelling and analysis | SQL (CTEs, window functions) |
| Dashboard | Power BI Desktop, DAX |

## How it fits together

```mermaid
flowchart LR
    A["9 Olist CSVs<br/>data/raw/"] -->|load_raw.py| B[("PostgreSQL<br/>raw schema")]
    B -->|03_analytics_schema.sql| C[("analytics schema<br/>star: 3 facts, 4 dims")]
    C -->|checks.sql| D{"32 data<br/>quality checks"}
    C -->|sql/analysis/*.sql| E["outputs/*.csv<br/>findings, recommendations"]
    C -->|Import| F["Power BI<br/>22 DAX measures, 3 pages"]
    E -.->|KPI reference| F
    F --> G["docs/screenshots<br/>RetailLens_report.pdf"]
```

## How to reproduce

You need Docker Desktop, Python 3.12 and, for the dashboard, Power BI Desktop (Windows).

```bash
cp .env.example .env                 # Windows: copy .env.example .env  (then set a password)
docker compose up -d                 # PostgreSQL on localhost:5433
python -m venv .venv
source .venv/bin/activate            # Windows: .venv\Scripts\activate
pip install -r requirements.txt
# put the 9 Olist CSVs in data/raw/, then:
python scripts/run_all.py            # or: make all
```

**One command rebuilds everything from the raw CSVs in about 45 seconds.** It loads them, profiles them, builds the star schema, runs the 32 data quality checks (it stops if any fails), writes every analysis result to `outputs/`, and prints the headline numbers. Then open `powerbi/RetailLens.pbix` and click **Home → Refresh**. The cards should show the same headline numbers.

## Dashboard

Three pages: Executive overview, Customers, Operations. All of them are in [docs/RetailLens_report.pdf](docs/RetailLens_report.pdf).

![Executive overview](docs/screenshots/01_executive_overview.png)

| Customers | Operations |
|---|---|
| ![Customers](docs/screenshots/02_customers.png) | ![Operations](docs/screenshots/03_operations.png) |

Every number on the report was checked against the SQL: 20 measures in Power BI, plus 230 numbers in the exported PDF, with no mismatches ([docs/dashboard_check.md](docs/dashboard_check.md)).

## Top 5 findings

1. **Late delivery is what sinks reviews.** Late orders average **2.27 stars against 4.29** for on-time ones, and 62% of them get a 1 or 2. Even 1–3 days late costs a full star.
2. **Lateness piles up in a few months.** Four months (Nov–Dec 2017, Feb–Mar 2018) were late **13.5%** of the time against 4.3% in the rest, and hold **55% of all late orders**.
3. **Delivery is a regional, carrier-side problem.** Rio de Janeiro is late **12.1%** of the time, 2.7× São Paulo's 4.5%. Late orders spend 28 days with the carrier against 8 for on-time orders.
4. **Customers don't come back.** Only **2.16%** bought again on a later day; 28% of the apparent repeaters had just split one basket into several orders. Lapsed one-time big spenders are 22.5% of customers but **42.9% of revenue**.
5. **Growth has stalled.** Revenue was **R$13.2M** in total, and Jan–Aug 2018 was up 141% on the same months of 2017. But monthly revenue has been flat since January 2018, and order value has stayed near R$137 throughout.

All 10 questions with their numbers: [docs/findings.md](docs/findings.md). What to do about them: [docs/recommendations.md](docs/recommendations.md).

## Limitations

- **Brazil, 2016–2018.** The data ends in October 2018, and trends use Feb 2017 to Aug 2018 because the other months are thin. Patterns may not hold for other markets or for today.
- **A public sample, not the whole business.** Olist released about 100k anonymised orders. There is no cost, margin, marketing or traffic data, so the project can't measure profit, acquisition cost or conversion.
- **Revenue is item price on delivered orders only**, with freight excluded. Around 1,700 orders stuck in shipped, invoiced or processing are left out ([cleaning rules](docs/cleaning_rules.md)).
- **Customers are approximate.** `customer_unique_id` is the only person identifier. Locations are zip-prefix centroids, so the map is per state, not per address.
- **Correlation, not causation.** "Late orders score 2 points lower" is observed, not tested. The impact figures in the recommendations are estimates with stated assumptions, and each one comes with a way to measure the real effect.
- **The dashboard needs the local database.** Power BI imports from PostgreSQL on `localhost:5433`, so refreshing it needs Docker running. Nothing is published online.

## Project layout

```
scripts/       run_all.py (one command), load_raw.py, profile_raw.py, build_analytics.py,
               run_checks.py, run_analysis.py, db.py
sql/           01_raw_schema.sql, 02_profile_raw.sql, 03_analytics_schema.sql, checks.sql
sql/analysis/  01–10 business questions, 11 Power BI KPI reference, 12 recommendation evidence
outputs/       one CSV per analysis query
powerbi/       RetailLens.pbix, RetailLens.pbip (text version), build_report_pages.py,
               measures.dax, retaillens_theme.json, BUILD_GUIDE.md, CHECKLIST.md
docs/          findings, recommendations, dashboard_check, cleaning_rules, model (star schema),
               data_dictionary, data_profile, screenshots/, RetailLens_report.pdf
```

The build is documented day by day in [BUILDLOG.md](BUILDLOG.md).
