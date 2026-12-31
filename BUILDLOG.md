# Build log

## Day 1: 2026-12-29

**Built:** the repo scaffold (Docker Compose for PostgreSQL 16, `.env.example`, requirements), a `raw` schema with one table per Olist CSV, an idempotent loader, a profiling script that writes `docs/data_profile.md`, the data dictionary, and this README. All 9 CSVs (1,550,922 rows) load in about 16 seconds, and every primary and foreign key holds.

**Decision: keys only where the data proves them, and the raw layer stays as-is.** I checked uniqueness before declaring keys instead of assuming the documented ones. `review_id` repeats on 814 rows, so `order_reviews` uses the pair (`review_id`, `order_id`). There is no foreign key from products to the category translation table, because 2 categories have no translation. Zip codes don't link to geolocation, because there are many points per prefix and 157 customer prefixes are missing. Source column names, including the dataset's `lenght` misspelling, are kept, and fixes are left to Day 2. Raw data stays a faithful copy, so any cleaning rule can be traced back to it.

**Problems and fixes:**
- *Re-running the loader.* A plain append would double every table. The loader now truncates and reloads all 9 tables inside one transaction, so a failed run leaves the database unchanged and a second run gives identical counts. It also compares CSV rows with database rows and exits with an error on any mismatch.
- *Unreadable error when Postgres is down.* A missing database produced a 60-line SQLAlchemy traceback. `db.py` now tests the connection first and says what to do: start `docker compose up -d` and check the port and password in `.env`.
- *Types that pandas guesses wrong.* Zip prefixes lose their leading zeros if read as numbers. Every CSV is read as text, integer columns are converted explicitly, and Postgres parses dates and decimals during `COPY`.
- *Profiling numbers that looked wrong.* Months with fewer than 1,000 orders first showed only months that had data, which hid November 2016 (0 orders). The monthly count now uses a calendar of every month, so gaps show up.

**Next (Day 2):** clean the data and build the star schema. That means one review per order, English categories including the 2 missing ones, dropping orders with no items from sales, one geolocation point per zip, and checking the 4 outlier shipping dates. Then the fact and dimension tables for Power BI.

## Day 2: 2026-12-29

**Built:** the cleaning rules ([docs/cleaning_rules.md](docs/cleaning_rules.md)), an `analytics` star schema with 3 facts and 4 dimensions (`sql/03_analytics_schema.sql`, built by `build_analytics.py` in about 10 seconds), 25 data quality checks that must return zero rows (`sql/checks.sql` with `run_checks.py`), the Mermaid diagram in [docs/model.md](docs/model.md), and `run_all.py`, which runs the whole pipeline from an empty database.

**Decision: revenue means delivered orders only.** The obvious alternative was every order except canceled ones, which adds R$273k (2.0%). I checked the open statuses first. Every order in invoiced, processing, created or approved, and 1,103 of the 1,107 shipped orders, had passed its estimated delivery date before the data ends. They are stuck, not in transit, so counting them would report sales that never completed. Every order still sits in the fact table with its status and flags, so the other definition stays one filter away.

**Problems and fixes:**
- *Duplicate reviews that disagree.* 547 orders have more than one review, and in 202 of them the scores differ, so averaging would blend an old opinion with a new one. I kept the latest answered review per order. The average score is unchanged to four decimals (4.0864).
- *Customers who move.* `customer_id` is new for every order, so I keyed the customer dimension on the person (`customer_unique_id`). Then 39 people turned out to have ordered from two states. The dimension takes the address from their latest order, which is documented as a rule.
- *Delivery dates where they shouldn't be.* 6 canceled orders have a delivery date, and 8 delivered orders have none. The facts null out delivery fields unless the order is delivered with a date, and `is_late` stays NULL rather than false, so these orders drop out of the late rate instead of counting as on time.
- *Bad translations.* Two categories had no English name, and four English names had typos (`costruction`, `fashio`, `confort`). A mapping table fixes both, and the 610 products with no category become `unknown` instead of being dropped.
- *Checks that could pass by accident.* A check that never fails proves nothing. I broke two prices on purpose: three checks failed with the offending rows printed and the script exited 1. Then I rebuilt and all 25 passed.

**Next (Day 3):** SQL analysis on the star schema covering revenue trends, repeat customers, category performance, delivery by region and seller, and what drives bad reviews.

## Day 3: 2026-12-31

**Built:** 11 analysis queries in `sql/analysis/` covering the 10 business questions (late delivery is split into one query by state and one by seller). `run_analysis.py` saves each result to `outputs/*.csv` and is now step 5 of `run_all.py`. The answers, number first, are in [docs/findings.md](docs/findings.md), and the README now has a Key findings section.

**Decision: count a repeat customer by purchase days, not orders.** The literal question gives 3.0% (2,801 customers with 2+ orders). Looking at the gap to the second order, 829 second orders were placed on the same day as the first. 786 of those customers never came back: their basket had been split into several orders at checkout. I report both numbers, 3.0% as asked and 2.2% for people who returned on a later day. RFM uses the stricter one, so "Loyal repeaters" means people who actually came back.

**Problems and fixes:**
- *Growth rates that meant nothing.* The first months have 0 to 750 orders, which gave month-on-month growth of +1,025,573% and −100%. Growth is now shown only inside the Feb 2017 to Aug 2018 analysis window. The zero-sale month (Nov 2016) still appears as 0, so the gap is visible.
- *RFM with no F.* 98% of customers have a single purchase day, so a frequency quintile would put almost everyone in one bucket. F became a yes/no ("came back?"), and R and M are quintiles with a tie-breaker so the segments are identical on every run.
- *Counts written as 1.0, 2.0.* A blank in an integer column (a rank on a total row, sums inside a UNION) made pandas write floats. The runner now converts whole-number float columns to integers before saving.
- *Cohort cells the data can't see.* The August 2018 cohort has no month 1 yet. Unobserved cells are left empty rather than 0, and the average row is weighted only over cohorts that reached each month.
- *Two findings that sounded right but weren't.* "About 2.5% of a cohort returns within a year" came from adding the monthly rates, which double-counts. A direct count gives 3.0%. I re-checked every number in `findings.md` against the CSVs or a direct query.

**Surprises:** same-day split orders inflating the repeat rate; Rio de Janeiro late 2.7× as often as São Paulo next door; late rates of 14–19% in Feb–Mar 2018 against 3–7% normally; orders 8+ days late scoring as badly as orders that never arrived.

**Next (Day 4):** Power BI build guide and DAX measures on the star schema.
