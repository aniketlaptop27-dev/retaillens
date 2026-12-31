-- Q6. Monthly cohort retention table.
-- Cohort = the month of a customer's first delivered order. Month N retention =
-- % of the cohort who placed another delivered order N months later.
-- Cohorts start Feb 2017 (analysis window). Cells the data can't observe yet
-- (after Aug 2018) are empty, not 0. The last row is the weighted average over
-- the cohorts that reached each month. Month 0 (the first month) is 100% by
-- definition and is left out; same-month second orders don't count as retention.
WITH orders AS (
    SELECT DISTINCT f.customer_key, d.month_start
    FROM analytics.fact_order_items f
    JOIN analytics.dim_date d ON d.date_key = f.purchase_date_key
    WHERE f.is_revenue
),
first_month AS (
    SELECT customer_key, min(month_start) AS cohort_month
    FROM orders GROUP BY customer_key
),
activity AS (
    SELECT fm.cohort_month,
           o.customer_key,
           (extract(year FROM age(o.month_start, fm.cohort_month)) * 12
            + extract(month FROM age(o.month_start, fm.cohort_month)))::int AS month_number
    FROM orders o
    JOIN first_month fm USING (customer_key)
    WHERE fm.cohort_month >= DATE '2017-02-01'
),
grid AS (                -- customers active per cohort and month number
    SELECT cohort_month, month_number, count(DISTINCT customer_key) AS active
    FROM activity GROUP BY cohort_month, month_number
),
sizes AS (
    SELECT cohort_month, active AS cohort_size,
           (extract(year FROM age(DATE '2018-08-01', cohort_month)) * 12
            + extract(month FROM age(DATE '2018-08-01', cohort_month)))::int AS months_observed
    FROM grid WHERE month_number = 0
),
cells AS (               -- one row per cohort x month 1..12, with NULL past the data
    SELECT s.cohort_month, s.cohort_size, m.month_number,
           CASE WHEN m.month_number <= s.months_observed THEN coalesce(g.active, 0) END AS active
    FROM sizes s
    CROSS JOIN generate_series(1, 12) AS m(month_number)
    LEFT JOIN grid g ON g.cohort_month = s.cohort_month AND g.month_number = m.month_number
),
table_rows AS (
    SELECT to_char(cohort_month, 'YYYY-MM') AS cohort, 0 AS sort_key, cohort_size,
           month_number, 100.0 * active / cohort_size AS pct
    FROM cells
    UNION ALL
    SELECT 'Weighted average', 1, sum(cohort_size) FILTER (WHERE month_number = 1),
           month_number, 100.0 * sum(active) / sum(cohort_size) FILTER (WHERE active IS NOT NULL)
    FROM cells GROUP BY month_number
)
SELECT cohort,
       max(cohort_size)::int AS cohort_size,
       round(max(pct) FILTER (WHERE month_number = 1), 2)  AS m1,
       round(max(pct) FILTER (WHERE month_number = 2), 2)  AS m2,
       round(max(pct) FILTER (WHERE month_number = 3), 2)  AS m3,
       round(max(pct) FILTER (WHERE month_number = 4), 2)  AS m4,
       round(max(pct) FILTER (WHERE month_number = 5), 2)  AS m5,
       round(max(pct) FILTER (WHERE month_number = 6), 2)  AS m6,
       round(max(pct) FILTER (WHERE month_number = 7), 2)  AS m7,
       round(max(pct) FILTER (WHERE month_number = 8), 2)  AS m8,
       round(max(pct) FILTER (WHERE month_number = 9), 2)  AS m9,
       round(max(pct) FILTER (WHERE month_number = 10), 2) AS m10,
       round(max(pct) FILTER (WHERE month_number = 11), 2) AS m11,
       round(max(pct) FILTER (WHERE month_number = 12), 2) AS m12
FROM table_rows
GROUP BY cohort, sort_key
ORDER BY sort_key, cohort;
