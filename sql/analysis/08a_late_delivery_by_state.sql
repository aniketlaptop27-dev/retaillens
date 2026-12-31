-- Q8a. Late delivery rate by customer state.
-- Late = delivered after the estimated date (cleaning Rule 2). Counted per
-- order, over delivered orders with a delivery date (is_late not NULL).
-- Shows promised vs actual days, so you can see whether a state is late
-- because delivery is slow or because the promise is tight. Last row = all states.
WITH orders AS (
    SELECT c.state, f.is_late, f.delivery_days, f.promised_days, f.days_vs_estimate
    FROM analytics.fact_order_items f
    JOIN analytics.dim_customer c USING (customer_key)
    WHERE f.is_first_item_in_order AND f.is_late IS NOT NULL
),
by_state AS (
    SELECT coalesce(state, 'All states')                          AS state,
           grouping(state)                                        AS is_total,
           count(*)                                               AS delivered_orders,
           count(*) FILTER (WHERE is_late)                        AS late_orders,
           avg(is_late::int)                                      AS late_rate,
           avg(delivery_days)                                     AS avg_delivery_days,
           avg(promised_days)                                     AS avg_promised_days,
           avg(days_vs_estimate) FILTER (WHERE is_late)           AS avg_days_late_when_late
    FROM orders
    GROUP BY ROLLUP (state)
)
SELECT CASE WHEN is_total = 0 THEN rank() OVER (PARTITION BY is_total ORDER BY late_rate DESC) END AS late_rank,
       state,
       delivered_orders,
       late_orders,
       round(100 * late_rate, 2)               AS late_pct,
       round(avg_delivery_days, 1)             AS avg_delivery_days,
       round(avg_promised_days, 1)             AS avg_promised_days,
       round(avg_days_late_when_late, 1)       AS avg_days_late_when_late
FROM by_state
ORDER BY is_total, late_rate DESC;
