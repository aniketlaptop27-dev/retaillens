-- Q2. Average order value (AOV) and how it changed over time.
-- AOV = item revenue / delivered orders. Freight is shown separately and as an
-- "AOV with freight" column, because the shopper pays it but Olist's sellers
-- don't keep it. Also shows items per order and the 3-month rolling AOV, to
-- separate a real shift from month-to-month noise. Growth only inside the
-- analysis window (the months before it have 1 to 750 orders).
WITH orders AS (
    SELECT f.order_id,
           d.year_month,
           d.in_analysis_window,
           sum(f.price)         AS order_revenue,
           sum(f.freight_value) AS order_freight,
           count(*)             AS items
    FROM analytics.fact_order_items f
    JOIN analytics.dim_date d ON d.date_key = f.purchase_date_key
    WHERE f.is_revenue
    GROUP BY f.order_id, d.year_month, d.in_analysis_window
),
monthly AS (
    SELECT year_month,
           bool_and(in_analysis_window)                AS in_analysis_window,
           count(*)                                    AS orders,
           avg(order_revenue)                          AS aov,
           avg(order_revenue + order_freight)          AS aov_with_freight,
           percentile_cont(0.5) WITHIN GROUP (ORDER BY order_revenue) AS median_order_value,
           avg(items)                                  AS items_per_order,
           sum(order_revenue)                          AS revenue
    FROM orders
    GROUP BY year_month
)
SELECT year_month,
       in_analysis_window,
       orders,
       round(aov, 2)                                  AS aov,
       round(aov_with_freight, 2)                     AS aov_with_freight,
       round(median_order_value::numeric, 2)          AS median_order_value,
       round(items_per_order, 3)                      AS items_per_order,
       round(sum(revenue) OVER r3 / sum(orders) OVER r3, 2) AS aov_rolling_3m,
       CASE WHEN in_analysis_window THEN
           round(100.0 * (aov / lag(aov) OVER (ORDER BY year_month) - 1), 1) END AS aov_mom_pct
FROM monthly
WINDOW r3 AS (ORDER BY year_month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)
ORDER BY year_month;
