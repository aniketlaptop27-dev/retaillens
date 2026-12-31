-- Q1. Monthly revenue and order count, with month-over-month growth.
-- Revenue = item price on delivered orders (cleaning Rule 1), by purchase month.
-- Every calendar month from the first to the last sale is listed, so a month
-- with no sales shows as 0 instead of disappearing. Growth is shown only for
-- months inside the analysis window (Feb 2017 to Aug 2018); before that, months
-- have 0 to 750 orders and growth rates like +1,025,573% mean nothing.
WITH months AS (
    SELECT DISTINCT d.year_month, d.month_start, d.in_analysis_window
    FROM analytics.dim_date d
    WHERE d.date BETWEEN (SELECT min(purchase_ts)::date FROM analytics.fact_order_items WHERE is_revenue)
                     AND (SELECT max(purchase_ts)::date FROM analytics.fact_order_items WHERE is_revenue)
),
sales AS (
    SELECT d.year_month,
           sum(f.price)                                  AS revenue,
           count(*) FILTER (WHERE f.is_first_item_in_order) AS orders
    FROM analytics.fact_order_items f
    JOIN analytics.dim_date d ON d.date_key = f.purchase_date_key
    WHERE f.is_revenue
    GROUP BY d.year_month
),
monthly AS (
    SELECT m.year_month, m.in_analysis_window,
           coalesce(s.revenue, 0) AS revenue,
           coalesce(s.orders, 0)  AS orders
    FROM months m
    LEFT JOIN sales s USING (year_month)
)
SELECT year_month,
       in_analysis_window,
       revenue,
       orders,
       CASE WHEN in_analysis_window THEN
           round(100.0 * (revenue / nullif(lag(revenue) OVER w, 0) - 1), 1) END AS revenue_mom_pct,
       CASE WHEN in_analysis_window THEN
           round(100.0 * (orders::numeric / nullif(lag(orders) OVER w, 0) - 1), 1) END AS orders_mom_pct,
       round(100.0 * revenue / sum(revenue) OVER (), 2) AS share_of_total_pct
FROM monthly
WINDOW w AS (ORDER BY year_month)
ORDER BY year_month;
