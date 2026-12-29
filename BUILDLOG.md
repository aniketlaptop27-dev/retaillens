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
