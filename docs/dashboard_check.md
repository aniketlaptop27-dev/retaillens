# Dashboard vs SQL check (Day 5)

**Result: every number on the report matches the SQL. That is 230 numbers in 86 checks: 85 single values, plus the cohort matrix's 145 cells checked together as 1. There are no number mismatches.**

## How it was checked

1. **The measures, inside Power BI (Day 4).** The 20 KPI checks in [powerbi/CHECKLIST.md](../powerbi/CHECKLIST.md) ran as one DAX query in Power BI's DAX query view. Every value matched `outputs/11_powerbi_kpi_reference.csv` to 4 decimals. That reference file computes each measure in SQL the same way the DAX does.
2. **The finished report, from the PDF (Day 5).** The text of [RetailLens_report.pdf](RetailLens_report.pdf) was extracted, and every number shown on the three pages was compared with the matching Day 3 CSV, rounded the way the visual rounds it.

## Summary

| Page | What was checked | Checks | Matched | Compared with |
|---|---|---|---|---|
| Executive overview | KPI cards | 6 | 6 | `11_powerbi_kpi_reference.csv` |
| Executive overview | Top 10 category bars | 8 | 8 | `03_top_categories.csv` |
| Customers | KPI cards | 4 | 4 | `11_powerbi_kpi_reference.csv` |
| Customers | Cohort matrix (145 cells) | 1 | 1 | `06_cohort_retention.csv`  |
| Customers | RFM bars | 5 | 5 | `07_rfm_segments.csv` |
| Operations | KPI cards | 4 | 4 | `11_powerbi_kpi_reference.csv` |
| Operations | Late % by state bars | 18 | 18 | `08a_late_delivery_by_state.csv` |
| Operations | Review score bars | 8 | 8 | `09_reviews_late_vs_on_time.csv` |
| Operations | Seller table cells | 32 | 32 | `08b_late_delivery_by_seller.csv` (orders and late % for each row) |

The YoY card shows "—" because the report covers more than a year. That is the intended behaviour (see `Revenue YoY Label` in `powerbi/measures.dax`), not a mismatch. With the date slicer set to 2018-01-01 to 2018-08-31 it shows +141.1%, which matches check 11 in the checklist.

## Display issues found (not number mismatches)

| Issue | Fix |
|---|---|
| The "Top 10 categories" chart showed only 8 bars without scrolling, so the PDF and screenshot left out #9 and #10 | The chart is taller (316 px) and the revenue axis is hidden, because the data labels already show each value. The trend chart above it gives up the space. Done in `powerbi/build_report_pages.py`. |
| The YoY card label was cut off ("Revenue vs same period la…") | Renamed to "YoY revenue growth" |
| The state chart and the seller table scroll (27 states, 425 sellers), so the PDF shows the first 18 and 16 | No change. They are sorted worst-first, so the rows that matter are the ones visible. |

## Every value checked

| Page | Item | Power BI | SQL | Result |
|---|---|---|---|---|
| 1 | Card: Revenue (R$ millions, rounded) | 13 | 13.22 | match |
| 1 | Card: Orders (thousands, rounded) | 96 | 96.478 | match |
| 1 | Card: Average order value (R$) | 137.04 | 137.04 | match |
| 1 | Card: Customers (thousands, rounded) | 93 | 93.358 | match |
| 1 | Card: Revenue vs same period last year | — | — (blank by design: period > 1 year) | match |
| 1 | Card: Late deliveries (%) | 6.77 | 6.77 | match |
| 1 | Top 10 bar: Health Beauty (R$M) | 1.23 | 1.23 | match |
| 1 | Top 10 bar: Watches Gifts (R$M) | 1.17 | 1.17 | match |
| 1 | Top 10 bar: Bed Bath Table (R$M) | 1.02 | 1.02 | match |
| 1 | Top 10 bar: Sports Leisure (R$M) | 0.95 | 0.95 | match |
| 1 | Top 10 bar: Computers Accessories (R$M) | 0.89 | 0.89 | match |
| 1 | Top 10 bar: Furniture Decor (R$M) | 0.71 | 0.71 | match |
| 1 | Top 10 bar: Housewares (R$M) | 0.62 | 0.62 | match |
| 1 | Top 10 bar: Cool Stuff (R$M) | 0.61 | 0.61 | match |
| 2 | Card: Customers (thousands, rounded) | 93 | 93.358 | match |
| 2 | Card: Came back on a later day (%) | 2.16 | 2.16 | match |
| 2 | Card: Average order value (R$) | 137.04 | 137.04 | match |
| 2 | Card: Revenue from lapsed big spenders (%) | 42.9 | 42.87 | match |
| 2 | Cohort matrix: all 147 cells (16 cohorts) | all cells | 06_cohort_retention.csv | match |
| 2 | RFM bar: Loyal repeaters (%) | 4.1 | 4.13 | match |
| 2 | RFM bar: Recent big spenders (%) | 29.6 | 29.6 | match |
| 2 | RFM bar: Recent small spenders (%) | 9.0 | 9.01 | match |
| 2 | RFM bar: Lapsed big spenders (%) | 42.9 | 42.87 | match |
| 2 | RFM bar: Lapsed small spenders (%) | 14.4 | 14.4 | match |
| 3 | Card: Late deliveries (%) | 6.77 | 6.77 | match |
| 3 | Card: Late orders | 6534 | 6534 | match |
| 3 | Card: Average delivery days | 12.5 | 12.5 | match |
| 3 | Card: Average review score | 4.09 | 4.09 | match |
| 3 | Late % bar: Alagoas | 21.4 | 21.41 | match |
| 3 | Late % bar: Maranhão | 17.4 | 17.36 | match |
| 3 | Late % bar: Sergipe | 15.2 | 15.18 | match |
| 3 | Late % bar: Piauí | 13.9 | 13.87 | match |
| 3 | Late % bar: Ceará | 13.7 | 13.74 | match |
| 3 | Late % bar: Roraima | 12.2 | 12.2 | match |
| 3 | Late % bar: Bahia | 12.2 | 12.17 | match |
| 3 | Late % bar: Rio de Janeiro | 12.1 | 12.11 | match |
| 3 | Late % bar: Pará | 11.2 | 11.21 | match |
| 3 | Late % bar: Espírito Santo | 10.7 | 10.72 | match |
| 3 | Late % bar: Paraíba | 10.3 | 10.29 | match |
| 3 | Late % bar: Tocantins | 9.9 | 9.85 | match |
| 3 | Late % bar: Mato Grosso do Sul | 9.7 | 9.71 | match |
| 3 | Late % bar: Pernambuco | 9.7 | 9.67 | match |
| 3 | Late % bar: Rio Grande do Norte | 9.3 | 9.28 | match |
| 3 | Late % bar: Santa Catarina | 8.2 | 8.2 | match |
| 3 | Late % bar: Goiás | 6.5 | 6.49 | match |
| 3 | Late % bar: Mato Grosso | 6.1 | 6.09 | match |
| 3 | Review score bar: On time: 15+ days early | 4.32 | 4.32 | match |
| 3 | Review score bar: On time: 8-14 days early | 4.31 | 4.31 | match |
| 3 | Review score bar: On time: 0-7 days early | 4.19 | 4.19 | match |
| 3 | Review score bar: Late: 1-3 days | 3.29 | 3.29 | match |
| 3 | Review score bar: Late: 4-7 days | 2.10 | 2.1 | match |
| 3 | Review score bar: Late: 8-14 days | 1.67 | 1.67 | match |
| 3 | Review score bar: Late: 15+ days | 1.72 | 1.72 | match |
| 3 | Review score bar: Never delivered | 1.74 | 1.74 | match |
| 3 | Seller table: 54965bbe… orders | 73 | 73 | match |
| 3 | Seller table: 54965bbe… late % | 30.14 | 30.14 | match |
| 3 | Seller table: beadbee3… orders | 64 | 64 | match |
| 3 | Seller table: beadbee3… late % | 23.44 | 23.44 | match |
| 3 | Seller table: a49928bc… orders | 96 | 96 | match |
| 3 | Seller table: a49928bc… late % | 21.88 | 21.88 | match |
| 3 | Seller table: 712e6ed8… orders | 77 | 77 | match |
| 3 | Seller table: 712e6ed8… late % | 20.78 | 20.78 | match |
| 3 | Seller table: 06a2c3af… orders | 389 | 389 | match |
| 3 | Seller table: 06a2c3af… late % | 19.02 | 19.02 | match |
| 3 | Seller table: 002100f7… orders | 50 | 50 | match |
| 3 | Seller table: 002100f7… late % | 18.00 | 18.0 | match |
| 3 | Seller table: ea566164… orders | 50 | 50 | match |
| 3 | Seller table: ea566164… late % | 18.00 | 18.0 | match |
| 3 | Seller table: cac4c8e7… orders | 74 | 74 | match |
| 3 | Seller table: cac4c8e7… late % | 17.57 | 17.57 | match |
| 3 | Seller table: 6039e272… orders | 63 | 63 | match |
| 3 | Seller table: 6039e272… late % | 17.46 | 17.46 | match |
| 3 | Seller table: 88460e8e… orders | 246 | 246 | match |
| 3 | Seller table: 88460e8e… late % | 17.07 | 17.07 | match |
| 3 | Seller table: 1ca7077d… orders | 108 | 108 | match |
| 3 | Seller table: 1ca7077d… late % | 16.67 | 16.67 | match |
| 3 | Seller table: d20b021d… orders | 86 | 86 | match |
| 3 | Seller table: d20b021d… late % | 16.28 | 16.28 | match |
| 3 | Seller table: bbad7e51… orders | 68 | 68 | match |
| 3 | Seller table: bbad7e51… late % | 16.18 | 16.18 | match |
| 3 | Seller table: 0b35c634… orders | 50 | 50 | match |
| 3 | Seller table: 0b35c634… late % | 16.00 | 16.0 | match |
| 3 | Seller table: b17b679f… orders | 50 | 50 | match |
| 3 | Seller table: b17b679f… late % | 16.00 | 16.0 | match |
| 3 | Seller table: 05f51e13… orders | 57 | 57 | match |
| 3 | Seller table: 05f51e13… late % | 15.79 | 15.79 | match |
