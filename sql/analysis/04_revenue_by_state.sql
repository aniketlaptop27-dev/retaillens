-- Q4. Revenue and orders by customer state (the state on the customer's latest order).
-- Includes customers, AOV, revenue per customer, and each state's share of
-- revenue and of orders.
WITH by_state AS (
    SELECT c.state,
           sum(f.price)                                       AS revenue,
           count(*) FILTER (WHERE f.is_first_item_in_order)   AS orders,
           count(DISTINCT f.customer_key)                     AS customers,
           sum(f.freight_value)                               AS freight
    FROM analytics.fact_order_items f
    JOIN analytics.dim_customer c USING (customer_key)
    WHERE f.is_revenue
    GROUP BY c.state
)
SELECT rank() OVER (ORDER BY revenue DESC)                     AS revenue_rank,
       state,
       round(revenue, 2)                                       AS revenue,
       orders,
       customers,
       round(revenue / orders, 2)                              AS aov,
       round(freight / orders, 2)                              AS avg_freight_per_order,
       round(100.0 * freight / revenue, 1)                     AS freight_pct_of_revenue,
       round(100.0 * revenue / sum(revenue) OVER (), 2)        AS revenue_share_pct,
       round(100.0 * orders / sum(orders) OVER (), 2)          AS orders_share_pct,
       round(100.0 * sum(revenue) OVER (ORDER BY revenue DESC) / sum(revenue) OVER (), 2) AS cumulative_share_pct
FROM by_state
ORDER BY revenue DESC;
