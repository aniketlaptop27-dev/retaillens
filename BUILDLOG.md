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

## Day 4: 2026-12-31

**Built:** everything needed to build the Power BI report by hand.
- [powerbi/measures.dax](powerbi/measures.dax): 21 commented measures, including the 11 asked for.
- [powerbi/BUILD_GUIDE.md](powerbi/BUILD_GUIDE.md): a step-by-step guide covering connection, model, measures, three pages with exact visual positions, and a colour and layout guide.
- `powerbi/retaillens_theme.json`: the report theme.
- [powerbi/CHECKLIST.md](powerbi/CHECKLIST.md): a tick list, 20 KPI checks and the export list.
- New columns on the star schema for the report, 7 new data quality checks (32 in total), and `sql/analysis/11_powerbi_kpi_reference.sql`, which computes the value each card must show.

The report itself (`RetailLens.pbix`, screenshots, PDF) is built from the guide in Power BI Desktop.

**Decision: compute segments, cohorts and bands in SQL, not in DAX.** RFM segments, cohort months, "returning purchase" flags and review delivery bands could all be calculated in Power BI. But then the same rule would exist twice, once in the Day 3 SQL and once in DAX, and the two would drift apart. These are now columns on the star schema. Q7 and Q9 were rewritten to read them, and their CSVs came out byte-identical, which proves the columns match Day 3. DAX only does what has to react to filters: totals, ratios and time comparisons.

**Problems and fixes:**
- *A 5-minute build.* The first version of the returning-purchase column looked up each customer's first order with a subquery per row, 93,000 lookups with no index yet. Rewriting it as one grouped join brought the full build back to 22 seconds.
- *A DAX trap with blanks.* In DAX, `BLANK() = FALSE()` is true, so a late-rate denominator written as "is_late is true or false" would quietly count the 8 orders with no delivery date as on time. The measures use `NOT ISBLANK(...)`, and the reason is written next to them.
- *YoY over the whole range is meaningless.* With no date filter, "same period last year" compares 2016–2018 with 2015–2017. *Revenue YoY %* returns blank for periods over a year, and *Revenue MoM %* returns blank unless exactly one month is in view. The guide tells you to show a hint on the card instead of a misleading number.
- *Maps.* Power BI's Bing map visual is being retired in favour of Azure Maps, and a state code like "SP" or a name like "Amazonas" can geocode to the wrong country. The model now carries one exact latitude and longitude per state, so the map needs no geocoding.
- *Checking a report I can't open.* I can't run Power BI. Every card's expected value is computed in SQL with the same definition as its measure (`outputs/11_powerbi_kpi_reference.csv`) and traced back to a Day 3 CSV, so any mistake in the build shows up as a mismatch in the checklist.

**Next (Day 5):** recommendations from the findings, final README polish with the screenshots, and a last end-to-end run.

**Update (2027-01-01): report built.** The pages were generated from code instead of clicked together. I added the measures to the model in one TMDL script and placed one visual by hand. Then I saved the report as a Power BI project (`.pbip`), where every visual is a small JSON file, and wrote `powerbi/build_report_pages.py` to generate all 3 pages: fields, exact positions on the layout grid, titles, sorting, filters and colours. Only the state map was set up in Desktop. Before building any page, I ran all 20 KPI checks as one DAX query in Power BI's DAX query view, and every value matched `outputs/11_powerbi_kpi_reference.csv` to 4 decimals. Two fixes came out of looking at the result. The YoY card showed "(Blank)" over the full date range, so a text measure (*Revenue YoY Label*) now shows "—". The map needed its latitude and longitude averaged per state rather than listed raw. The screenshots and the PDF export are in `docs/`.

## Day 5: 2027-01-01

**Built:**
- [docs/dashboard_check.md](docs/dashboard_check.md): every number in the exported report compared with the SQL.
- [docs/recommendations.md](docs/recommendations.md): five actions, each with its evidence, expected impact and how to measure it. Every number comes from the new query `sql/analysis/12_recommendation_evidence.sql`.
- One-command rebuild: `scripts/run_all.py` now ends with the headline numbers, and a `Makefile` gives the same commands on Mac and Linux.
- The final README: flow diagram, reproduction steps, screenshots, top 5 findings and limitations.

**Decision: aim the delivery recommendation at volume, not at the highest late rates.** The worst late rates are in Alagoas (21%), Maranhão and Sergipe, but those three states have only 1,453 orders between them. Among states with 1,000+ orders, the worst are Ceará, Bahia and Rio de Janeiro: 16,886 orders and 2,068 late ones. Fixing those three removes about 924 late orders; fixing the top-rate states would remove about 160. The same reasoning applied to sellers. The 98 sellers behind half of all late orders are mostly just busy (8.1% late against 5.7% for the rest), so the recommendation targets the 30 sellers who are both busy and late at least twice the national rate.

**Problems and fixes:**
- *A Day 3 number was wrong.* "96 sellers produce half of the late orders" used a running total with no tie-breaker. Postgres's default window frame adds up tied sellers together, so the threshold was reached a couple of sellers early. With a row-by-row running total the answer is 98. Corrected in `findings.md`.
- *The dashboard check found no number mismatches, but it did find two display flaws.* The "Top 10 categories" chart showed only 8 bars without scrolling, so the screenshot left out two categories, and the YoY card's label was cut off. Both are fixed in `build_report_pages.py`: a taller chart with the value axis hidden, and a shorter label. The pages need regenerating and re-exporting for the screenshots to show it.
- *Reading numbers out of a PDF.* In layout mode, the text extractor mixed columns from neighbouring visuals onto one line, so the cohort row for 2017-04 picked up "Lapsed big spenders 42.9%". Reading-order mode keeps each visual's text together. My first parser also took the R$ 13M card and the R$ 0.5M axis labels for category bars. Matching only bar labels (`R$ x.xxM`) fixed it.

**Next:** none for this build. Possible extensions: publish the report to the Power BI service with a scheduled refresh, and run the second-purchase journey (recommendation 5) as an A/B test.

## Week summary

| Day | Built | Proof it works |
|---|---|---|
| 1 | Docker PostgreSQL, a loader for the 9 CSVs, raw schema with keys, data profile and dictionary | 1,550,922 rows loaded, counts match the CSVs, reruns are identical |
| 2 | Cleaning rules and a star schema (3 facts, 4 dims) | 25 data quality checks that fail loudly, tested by breaking data on purpose |
| 3 | 10 business questions in SQL (CTEs, window functions), results as CSVs, findings | Every claim re-checked against the CSVs; two wrong claims caught and fixed |
| 4 | Power BI model, 22 DAX measures, theme, a 3-page report generated from code | 20 KPI checks in DAX match the SQL to 4 decimals |
| 5 | Dashboard check, recommendations, one-command rebuild, final README | 230 numbers on the report match the SQL; a full rebuild from raw CSVs takes ~45 s |

**What went well:**
- **Checking each layer against the one before** (CSV → raw → star schema → SQL → DAX → PDF) caught real mistakes: a hidden zero-sale month, double-counted retention, same-day split orders inflating the repeat rate, and a window-frame bug.
- **Computing segments, cohorts and bands once, in SQL,** kept the dashboard and the analysis from ever disagreeing.

**What I'd do differently:** write the KPI reference query (Day 4) on Day 2. It doubles as a regression test, and would have caught the seller-count bug on day 3.
