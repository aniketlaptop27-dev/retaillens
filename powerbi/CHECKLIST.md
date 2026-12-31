# Power BI build checklist

Tick each box as you go. In Cursor, change `[ ]` to `[x]`. The step numbers match [BUILD_GUIDE.md](BUILD_GUIDE.md).

## Setup
- [ ] 0. `python scripts\run_all.py` ends with `All 32 checks passed.` and `All steps finished.`
- [ ] 1. Options set: Azure Maps on; import relationships, autodetect and Auto date/time off
- [ ] 2. Connected to `localhost:5433` / `retaillens`, and loaded the 7 `analytics` tables
- [ ] 2. Queries renamed without the `analytics` prefix; `dim_date[date]` is type Date
- [ ] 3. Row counts match (fact_order_items 112,650 … dim_date 1,096)

## Model
- [ ] 4a. 8 relationships, all one-to-many, single direction, active
- [ ] 4b. `dim_date` marked as date table on `date`
- [ ] 4c. Sort by column set for month_name, weekday_name, rfm_segment, delivery_band
- [ ] 4d. Don't summarize set on lat/lng (and Latitude/Longitude data category), delivery_days, months_since_first_order, review_score, the `_key` columns
- [ ] 5. `_Measures` table holds all 21 measures, each formatted
- [ ] 5. Test card shows Total Revenue R$13.22M
- [ ] 6. Theme applied; canvas 16:9; pages named Executive overview, Customers, Operations

## Pages
- [ ] 7. Executive overview: title, 2 slicers, 6 cards, map, trend, top 10 categories
- [ ] 8. Customers: title, 4 cards, cohort matrix, RFM bars, returning-customer trend
- [ ] 9. Operations: title, 4 cards, late % by state, review score by delivery, delivery days, seller table
- [ ] Every visual has a written title (no "Sum of price by …")
- [ ] Positions follow the tables in the guide; nothing overlaps; 24 px edges

## Numbers
- [ ] 10. All 20 KPI checks below match
- [ ] 11. Saved as `powerbi\RetailLens.pbix`

## Export
- [ ] PDF exported to `docs\RetailLens_report.pdf`
- [ ] 4 screenshots saved in `docs\screenshots\`

---

## Check every KPI against SQL

The expected values come from `outputs\11_powerbi_kpi_reference.csv`, which `run_all.py` writes. Each one is computed in SQL exactly the way the DAX measure computes it, and the last column of the CSV says where the same number appeared on Day 3. Open the CSV in Cursor next to Power BI. If a check fails, the report is wrong, not the SQL: the SQL went through Day 2's 32 checks.

### How to check one number
1. Add a scratch page (**+** at the bottom), and delete it when you're done.
2. Drop a **Card** on it and put the measure from the **KPI** column into it. Set the card's display units to **None**, so it shows the full number instead of R$13.22M.
3. If the **Filter in Power BI** column says something other than "none", drag that field into the card's **Filters on this visual** and set it:
   - **date range:** drag `dim_date[date]` → **Advanced filtering** → *is on or after* `01/01/2018` **And** *is on or before* `31/08/2018`.

     Type the dates in your PC's date format.
   - **month:** drag `dim_date[year_month]` → tick only that month (for example `2018-08`).
   - **state:** `dim_customer[state]` → tick the state code.
   - **category / segment / band:** tick the one value in `dim_product[category]`, `dim_customer[rfm_segment]` or `fact_reviews[delivery_band]`.
   - **cohort 2017-05, month 1:** use the cohort matrix on the Customers page instead. Read row `2017-05`, column `1`.
4. Compare. It must match to the decimals shown. A difference in the last decimal is not okay. It means a filter or a measure is off.

### The 20 checks

| ✓ | # | KPI (measure) | Filter in Power BI | Expected | Same number on Day 3 |
|---|---|---|---|---|---|
| [ ] | 1 | Total Revenue | none | 13,221,498 | `01_monthly_revenue`, sum of revenue |
| [ ] | 2 | Orders | none | 96,478 | `05_repeat_customers`, last row |
| [ ] | 3 | Customers | none | 93,358 | `05_repeat_customers`, last row |
| [ ] | 4 | Average Order Value | none | 137.04 | findings.md Q2 |
| [ ] | 5 | Freight % of Revenue | none | 16.6% | new |
| [ ] | 6 | Repeat Customer % | none | 2.16% | `05_repeat_customers`, "came back on a later day" |
| [ ] | 7 | Late Delivery % | none | 6.77% | `08a_late_delivery_by_state`, All states |
| [ ] | 8 | Average Delivery Days | none | 12.5 | `08a_late_delivery_by_state`, All states |
| [ ] | 9 | Average Review Score | none | 4.09 | new |
| [ ] | 10 | Total Revenue | date 2018-01-01 to 2018-08-31 | 7,218,125 | `01_monthly_revenue`, 2018-01 to 2018-08 |
| [ ] | 11 | Revenue YoY % | date 2018-01-01 to 2018-08-31 | 141.1% | findings.md Q1 |
| [ ] | 12 | Revenue MoM % | month 2018-08 | -3.4% | `01_monthly_revenue`, 2018-08 |
| [ ] | 13 | Revenue MoM % | month 2017-11 | 52.4% | `01_monthly_revenue`, 2017-11 |
| [ ] | 14 | Total Revenue | state SP | 5,069,548 | `04_revenue_by_state`, SP |
| [ ] | 15 | Late Delivery % | state RJ | 12.11% | `08a_late_delivery_by_state`, RJ |
| [ ] | 16 | Revenue % of Total | category Health Beauty | 9.33% | `03_top_categories`, Health Beauty |
| [ ] | 17 | Revenue % of Total | RFM segment Lapsed big spenders | 42.87% | `07_rfm_segments`, Lapsed big spenders |
| [ ] | 18 | Cohort Retention % | cohort 2017-05, month 1 | 0.46% | `06_cohort_retention`, 2017-05, m1 |
| [ ] | 19 | Returning Customer % | month 2018-08 | 2.98% | new |
| [ ] | 20 | Average Review Score | delivery band Late: 4-7 days | 2.10 | `09_reviews_late_vs_on_time`, Late: 4-7 days |

**Also check the visuals.** Every chart on the three pages has a **Check:** line in the build guide, for example "Alagoas is first at 21.4%". Tick them off as you build.

### If a number doesn't match

| Symptom | Most likely cause |
|---|---|
| Revenue too high | The card uses `price` (summed over all statuses) instead of the *Total Revenue* measure |
| Orders 112,650 or similar | Rows were counted instead of using the *Orders* measure |
| Customers 99,441 or 96,096 | The count used `customer_id` or all of `dim_customer` instead of the *Customers* measure |
| Late % 6.62% | Divided by all orders (98,666, incl. canceled) instead of delivered orders with a date; use the *Late Delivery %* measure |
| MoM / YoY blank or odd | `dim_date` not marked as date table, or the date column is Date/Time |
| Health Beauty share 15% (not 9.33%) | The measure used was "% of visual total" from Show value as; use *Revenue % of Total* |

---

## Export (after every check passes)

Export these 5 files exactly, with these names. Day 5 links them from the README.

| File | What it is | How |
|---|---|---|
| `docs\RetailLens_report.pdf` | the whole report, 3 pages | **File → Export → Export to PDF**, then save as that name |
| `docs\screenshots\01_executive_overview.png` | page 1 | Snipping Tool, see below |
| `docs\screenshots\02_customers.png` | page 2 | Snipping Tool |
| `docs\screenshots\03_operations.png` | page 3 | Snipping Tool |
| `docs\screenshots\04_data_model.png` | the 7 tables and 8 relationships | Snipping Tool in **Model view** |

**Before exporting**
- Delete the scratch page.
- Clear the slicers on page 1 so the date covers the full range and the category is "All". To clear a slicer, hover over it and click the eraser icon.
- In **Format page**, make sure no page is hidden.
- Save.

**Screenshots, the same way for each page**
1. Maximise Power BI Desktop. On a laptop, press F11 or close other windows.
2. Collapse the Filters, Visualizations and Data panes with the `>>` arrows at their tops, so the canvas fills the window.
3. **View → Page view → Fit to page.**
4. Click on empty canvas so no visual is selected and no borders or handles show.
5. Press **Win + Shift + S**, choose **Rectangle**, and drag exactly around the grey canvas, edge to edge.
6. Click the notification and save as PNG with the name from the table. Create `docs\screenshots\` the first time.

For `04_data_model.png`, go to **Model view**, arrange the boxes so no lines cross the table names, click **Fit to screen** (bottom right), and snip the diagram.

Image width: aim for at least 1600 px. Snipping at 100% screen zoom on a 1080p screen gives about 1700 px, which is fine.

**Commit after exporting**, as written in the Day 4 delivery notes: `powerbi/RetailLens.pbix`, the PDF and the 4 PNGs.
