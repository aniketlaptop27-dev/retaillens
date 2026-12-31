-- Q8b. Late delivery rate by seller.
-- One row per seller with at least 50 delivered orders (smaller sellers swing
-- wildly: 1 late order out of 3 is 33%). Counted per order-seller pair. In the
-- 1% of orders with several sellers, the order's lateness is charged to each.
-- share_of_all_late_pct = this seller's late orders / all late order-seller pairs.
-- carrier_handoff_days = purchase to carrier pickup, the part the seller controls.
WITH order_seller AS (
    SELECT DISTINCT f.order_id, f.seller_key, f.is_late, f.delivery_days, f.days_vs_estimate,
           extract(epoch FROM f.delivered_carrier_ts - f.purchase_ts) / 86400.0 AS carrier_handoff_days
    FROM analytics.fact_order_items f
    WHERE f.is_late IS NOT NULL
),
by_seller AS (
    SELECT seller_key,
           count(*)                                 AS delivered_orders,
           count(*) FILTER (WHERE is_late)          AS late_orders,
           avg(is_late::int)                        AS late_rate,
           avg(delivery_days)                       AS avg_delivery_days,
           avg(carrier_handoff_days)                AS avg_carrier_handoff_days,
           sum(count(*) FILTER (WHERE is_late)) OVER () AS all_late
    FROM order_seller
    GROUP BY seller_key
)
SELECT rank() OVER (ORDER BY b.late_rate DESC, b.late_orders DESC) AS late_rank,
       s.seller_id,
       s.state                                         AS seller_state,
       s.city                                          AS seller_city,
       b.delivered_orders,
       b.late_orders,
       round(100 * b.late_rate, 2)                     AS late_pct,
       round(b.avg_delivery_days, 1)                   AS avg_delivery_days,
       round(b.avg_carrier_handoff_days, 1)            AS avg_carrier_handoff_days,
       round(100.0 * b.late_orders / b.all_late, 2)    AS share_of_all_late_pct
FROM by_seller b
JOIN analytics.dim_seller s USING (seller_key)
WHERE b.delivered_orders >= 50
ORDER BY late_rank, s.seller_id;
