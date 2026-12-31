-- Q3. Top 10 product categories by revenue, and their share of total revenue.
-- The 11th row, "All other categories", makes the shares add up to 100%.
-- Also shows orders, average item price and the cumulative share (how
-- concentrated revenue is). An order with items from two categories counts
-- once in each, so the orders column adds up to slightly more than all orders.
WITH by_category AS (
    SELECT p.category,
           sum(f.price)               AS revenue,
           count(DISTINCT f.order_id) AS orders,
           count(*)                   AS items_sold,
           avg(f.price)               AS avg_item_price
    FROM analytics.fact_order_items f
    JOIN analytics.dim_product p USING (product_key)
    WHERE f.is_revenue
    GROUP BY p.category
),
ranked AS (
    SELECT *,
           rank() OVER (ORDER BY revenue DESC)  AS revenue_rank,
           sum(revenue) OVER ()                 AS total_revenue,
           count(*) OVER ()                     AS category_count
    FROM by_category
),
top10 AS (
    SELECT revenue_rank, category, revenue, orders, items_sold, avg_item_price, total_revenue
    FROM ranked WHERE revenue_rank <= 10
    UNION ALL
    SELECT 11, 'All other categories (' || (max(category_count) - 10) || ')',
           sum(revenue), sum(orders)::int, sum(items_sold)::int, sum(revenue) / sum(items_sold), max(total_revenue)
    FROM ranked WHERE revenue_rank > 10
)
SELECT revenue_rank,
       category,
       round(revenue, 2)                                AS revenue,
       orders,
       items_sold,
       round(avg_item_price, 2)                         AS avg_item_price,
       round(100.0 * revenue / total_revenue, 2)        AS share_pct,
       round(100.0 * sum(revenue) OVER (ORDER BY revenue_rank) / total_revenue, 2) AS cumulative_share_pct
FROM top10
ORDER BY revenue_rank;
