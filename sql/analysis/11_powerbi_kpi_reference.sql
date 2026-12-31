-- 11. Power BI KPI reference: the value each card and spot check must show.
-- Each row computes a measure from powerbi/measures.dax the same way DAX does,
-- under the filter in the "powerbi_filter" column. powerbi/CHECKLIST.md walks
-- through them. "day3_source" says where the same number appears in Day 3.
-- Values are rounded the way the card is formatted.
WITH f AS (
    SELECT f.*, d.date, d.year_month, c.state, p.category, c.rfm_segment, c.cohort
    FROM analytics.fact_order_items f
    JOIN analytics.dim_date d     ON d.date_key = f.purchase_date_key
    JOIN analytics.dim_customer c USING (customer_key)
    JOIN analytics.dim_product p  USING (product_key)
),
rev AS (SELECT * FROM f WHERE is_revenue),
totals AS (SELECT sum(price) AS revenue, count(DISTINCT order_id) AS orders FROM rev),
cust_days AS (
    SELECT customer_key, count(DISTINCT purchase_date_key) AS days FROM rev GROUP BY customer_key
),
deliv AS (
    SELECT DISTINCT order_id, state, is_late, delivery_days FROM f WHERE is_late IS NOT NULL
),
r AS (
    SELECT 1 AS n, 'Total Revenue' AS kpi, 'none' AS powerbi_filter,
           round(revenue, 0)::text AS expected, '01_monthly_revenue (sum of revenue)' AS day3_source FROM totals
    UNION ALL SELECT 2, 'Orders', 'none', orders::text, '05_repeat_customers (All customers row, orders)' FROM totals
    UNION ALL SELECT 3, 'Customers', 'none', (SELECT count(*) FROM cust_days)::text,
                     '05_repeat_customers (All customers row, customers)'
    UNION ALL SELECT 4, 'Average Order Value', 'none', round(revenue / orders, 2)::text, 'findings.md Q2 (R$137.04)' FROM totals
    UNION ALL SELECT 5, 'Freight % of Revenue', 'none',
                     round(100 * (SELECT sum(freight_value) FROM rev) / revenue, 1) || '%', 'new on Day 4' FROM totals
    UNION ALL SELECT 6, 'Repeat Customer %', 'none',
                     round(100.0 * count(*) FILTER (WHERE days >= 2) / count(*), 2) || '%',
                     '05_repeat_customers (came back on a later day)' FROM cust_days
    UNION ALL SELECT 7, 'Late Delivery %', 'none',
                     round(100.0 * count(*) FILTER (WHERE is_late) / count(*), 2) || '%',
                     '08a_late_delivery_by_state (All states row)' FROM deliv
    UNION ALL SELECT 8, 'Average Delivery Days', 'none', round(avg(delivery_days), 1)::text,
                     '08a_late_delivery_by_state (All states row)' FROM deliv
    UNION ALL SELECT 9, 'Average Review Score', 'none',
                     round(avg(review_score), 2)::text, 'new on Day 4 (all reviewed orders)' FROM analytics.fact_reviews
    UNION ALL SELECT 10, 'Total Revenue', 'date 2018-01-01 to 2018-08-31',
                     round(sum(price) FILTER (WHERE date BETWEEN '2018-01-01' AND '2018-08-31'), 0)::text,
                     '01_monthly_revenue (2018-01 to 2018-08)' FROM rev
    UNION ALL SELECT 11, 'Revenue YoY %', 'date 2018-01-01 to 2018-08-31',
                     round(100 * (sum(price) FILTER (WHERE date BETWEEN '2018-01-01' AND '2018-08-31')
                                / sum(price) FILTER (WHERE date BETWEEN '2017-01-01' AND '2017-08-31') - 1), 1) || '%',
                     'findings.md Q1 (+141%)' FROM rev
    UNION ALL SELECT 12, 'Revenue MoM %', 'month 2018-08 only',
                     round(100 * (sum(price) FILTER (WHERE year_month = '2018-08')
                                / sum(price) FILTER (WHERE year_month = '2018-07') - 1), 1) || '%',
                     '01_monthly_revenue (2018-08 revenue_mom_pct)' FROM rev
    UNION ALL SELECT 13, 'Revenue MoM %', 'month 2017-11 only',
                     round(100 * (sum(price) FILTER (WHERE year_month = '2017-11')
                                / sum(price) FILTER (WHERE year_month = '2017-10') - 1), 1) || '%',
                     '01_monthly_revenue (2017-11 revenue_mom_pct)' FROM rev
    UNION ALL SELECT 14, 'Total Revenue', 'state SP',
                     round(sum(price) FILTER (WHERE state = 'SP'), 0)::text, '04_revenue_by_state (SP)' FROM rev
    UNION ALL SELECT 15, 'Late Delivery %', 'state RJ',
                     round(100.0 * count(*) FILTER (WHERE is_late AND state = 'RJ') / count(*) FILTER (WHERE state = 'RJ'), 2) || '%',
                     '08a_late_delivery_by_state (RJ)' FROM deliv
    UNION ALL SELECT 16, 'Revenue % of Total', 'category Health Beauty',
                     round(100 * sum(price) FILTER (WHERE category = 'Health Beauty') / sum(price), 2) || '%',
                     '03_top_categories (Health Beauty share_pct)' FROM rev
    UNION ALL SELECT 17, 'Revenue % of Total', 'RFM segment Lapsed big spenders',
                     round(100 * sum(price) FILTER (WHERE rfm_segment = 'Lapsed big spenders') / sum(price), 2) || '%',
                     '07_rfm_segments (Lapsed big spenders pct_of_revenue)' FROM rev
    UNION ALL SELECT 18, 'Cohort Retention %', 'cohort 2017-05, month 1',
                     round(100.0 * count(DISTINCT customer_key) FILTER (WHERE cohort = '2017-05' AND months_since_first_order = 1)
                                 / count(DISTINCT customer_key) FILTER (WHERE cohort = '2017-05' AND months_since_first_order = 0), 2) || '%',
                     '06_cohort_retention (2017-05, m1)' FROM rev
    UNION ALL SELECT 19, 'Returning Customer %', 'month 2018-08 only',
                     round(100.0 * count(DISTINCT customer_key) FILTER (WHERE year_month = '2018-08' AND is_returning_purchase)
                                 / count(DISTINCT customer_key) FILTER (WHERE year_month = '2018-08'), 2) || '%',
                     'new on Day 4' FROM rev
    UNION ALL SELECT 20, 'Average Review Score', 'review delivery band Late: 4-7 days',
                     round(avg(review_score), 2)::text, '09_reviews_late_vs_on_time (Late: 4-7 days)'
              FROM analytics.fact_reviews WHERE delivery_band = 'Late: 4-7 days'
)
SELECT n, kpi, powerbi_filter, expected, day3_source FROM r ORDER BY n;
