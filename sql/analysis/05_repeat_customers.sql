-- Q5. Repeat customer rate: customers with more than one delivered order.
-- Customer = a person (customer_unique_id), not the per-order customer_id,
-- which would show 0% repeat. Orders = delivered orders (cleaning Rule 1).
--
-- Two repeat rates:
--   * 2+ orders: the question as asked.
--   * 2+ purchase days: 28% of "repeaters" placed all their orders on the same
--     day (a basket split into separate orders at checkout). They never came
--     back, so this stricter rate is the one that measures retention.
-- median_days_to_return = median days from the first purchase day to the next one.
WITH per_customer AS (
    SELECT customer_key,
           count(DISTINCT order_id)          AS orders,
           count(DISTINCT purchase_ts::date) AS purchase_days,
           sum(price)                        AS revenue
    FROM analytics.fact_order_items
    WHERE is_revenue
    GROUP BY customer_key
),
purchase_days AS (
    SELECT DISTINCT customer_key, purchase_ts::date AS day
    FROM analytics.fact_order_items
    WHERE is_revenue
),
return_gap AS (                     -- days from 1st to 2nd purchase day
    SELECT customer_key,
           day - lag(day) OVER (PARTITION BY customer_key ORDER BY day) AS gap_days,
           row_number() OVER (PARTITION BY customer_key ORDER BY day)  AS n
    FROM purchase_days
),
groups AS (
    SELECT CASE WHEN orders >= 4 THEN '4+ orders'
                WHEN orders = 1  THEN '1 order'
                ELSE orders || ' orders' END AS customer_group,
           least(orders, 4) AS sort_key, orders, purchase_days, revenue
    FROM per_customer
),
rows AS (
    SELECT customer_group, sort_key, count(*) AS customers, sum(orders) AS orders, sum(revenue) AS revenue
    FROM groups GROUP BY customer_group, sort_key
    UNION ALL
    SELECT 'Repeat: 2+ orders', 5, count(*), sum(orders), sum(revenue)
    FROM groups WHERE orders > 1
    UNION ALL
    SELECT 'Repeat: 2+ orders, all on one day', 6, count(*), sum(orders), sum(revenue)
    FROM groups WHERE orders > 1 AND purchase_days = 1
    UNION ALL
    SELECT 'Repeat: came back on a later day', 7, count(*), sum(orders), sum(revenue)
    FROM groups WHERE purchase_days > 1
    UNION ALL
    SELECT 'All customers with a delivered order', 8, count(*), sum(orders), sum(revenue)
    FROM groups
)
SELECT r.customer_group,
       r.customers::int                            AS customers,
       round(100.0 * r.customers / t.customers, 2) AS pct_of_customers,
       r.orders::int                               AS orders,
       round(100.0 * r.orders / t.orders, 2)       AS pct_of_orders,
       round(r.revenue, 2)                         AS revenue,
       round(100.0 * r.revenue / t.revenue, 2)     AS pct_of_revenue,
       round(r.revenue / r.customers, 2)           AS revenue_per_customer,
       CASE WHEN r.sort_key = 7 THEN
           (SELECT percentile_cont(0.5) WITHIN GROUP (ORDER BY gap_days) FROM return_gap WHERE n = 2)::int
       END                                         AS median_days_to_return
FROM rows r
CROSS JOIN (SELECT * FROM rows WHERE sort_key = 8) t
ORDER BY r.sort_key;
