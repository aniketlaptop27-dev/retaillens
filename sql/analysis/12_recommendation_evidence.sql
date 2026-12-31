-- 12. Evidence and impact estimates behind docs/recommendations.md.
-- One row per number used in the recommendations, so each claim can be traced.
-- Impact rows are estimates under the stated assumption, not forecasts.
-- Delivery numbers are per order, over delivered orders with a delivery date.
WITH orders AS (                         -- one row per delivered, measurable order
    SELECT DISTINCT f.order_id, c.state, f.is_late, d.year_month, d.in_analysis_window
    FROM analytics.fact_order_items f
    JOIN analytics.dim_customer c USING (customer_key)
    JOIN analytics.dim_date d ON d.date_key = f.purchase_date_key
    WHERE f.is_late IS NOT NULL
),
reviews AS (
    SELECT r.is_late, r.review_score, c.state
    FROM analytics.fact_reviews r
    JOIN analytics.dim_customer c USING (customer_key)
    WHERE r.is_late IS NOT NULL
),
national AS (
    SELECT avg(is_late::int) AS late_rate FROM orders
),
score_gap AS (                           -- review score lost per late order, nationally
    SELECT avg(review_score) FILTER (WHERE NOT is_late) - avg(review_score) FILTER (WHERE is_late) AS gap
    FROM reviews
),
-- R1: worst three states by late rate among states with 1,000+ delivered orders
-- (the very highest rates, AL/MA/SE, come from a few hundred orders each)
state_rates AS (
    SELECT state, count(*) AS orders, count(*) FILTER (WHERE is_late) AS late, avg(is_late::int) AS late_rate
    FROM orders GROUP BY state HAVING count(*) >= 1000
),
worst3 AS (
    SELECT * FROM state_rates ORDER BY late_rate DESC LIMIT 3
),
-- R2: sellers who together produce half of all late orders
seller_late AS (
    SELECT f.seller_key, count(DISTINCT f.order_id) AS orders,
           count(DISTINCT f.order_id) FILTER (WHERE f.is_late) AS late
    FROM analytics.fact_order_items f
    WHERE f.is_late IS NOT NULL
    GROUP BY f.seller_key
),
seller_ranked AS (
    SELECT *, sum(late) OVER (ORDER BY late DESC, seller_key) AS cum_late, sum(late) OVER () AS all_late
    FROM seller_late
),
top_sellers AS (
    SELECT * FROM seller_ranked WHERE cum_late - late < all_late / 2.0
),
problem_sellers AS (                     -- 50+ orders and late at least twice the national rate
    SELECT * FROM seller_late
    WHERE orders >= 50 AND late::numeric / orders >= 2 * (SELECT late_rate FROM national)
),
top_rate_states AS (                     -- highest late rates of all, any volume
    SELECT state, count(*) AS orders, count(*) FILTER (WHERE is_late) AS late, avg(is_late::int) AS late_rate
    FROM orders GROUP BY state ORDER BY late_rate DESC LIMIT 3
),
-- R3 and R4: customers
lapsed AS (
    SELECT count(*) AS customers, sum(lifetime_revenue) AS revenue, avg(lifetime_revenue) AS avg_spend
    FROM analytics.dim_customer WHERE rfm_segment = 'Lapsed big spenders'
),
cust AS (
    SELECT count(*) FILTER (WHERE delivered_orders > 0) AS customers,
           count(*) FILTER (WHERE purchase_days >= 2)   AS repeaters
    FROM analytics.dim_customer
),
aov AS (
    SELECT sum(price) / count(DISTINCT order_id) AS aov FROM analytics.fact_order_items WHERE is_revenue
),
-- R5: peak months vs the rest of the analysis window
months AS (
    SELECT year_month, count(*) AS orders, count(*) FILTER (WHERE is_late) AS late
    FROM orders WHERE in_analysis_window GROUP BY year_month
),
peak AS (
    SELECT sum(orders) AS orders, sum(late) AS late FROM months
    WHERE year_month IN ('2017-11', '2017-12', '2018-02', '2018-03')
),
normal AS (
    SELECT sum(late)::numeric / sum(orders) AS late_rate FROM months
    WHERE year_month NOT IN ('2017-11', '2017-12', '2018-02', '2018-03')
),
rows AS (
    -- R1
    SELECT 1 AS rec, 1 AS n, 'Worst 3 states by late rate (1,000+ orders)' AS metric,
           (SELECT string_agg(state || ' ' || round(100 * late_rate, 1) || '%', ', ' ORDER BY late_rate DESC) FROM worst3) AS value
    UNION ALL SELECT 1, 9, 'Highest late rates of all states (any volume), with orders',
           (SELECT string_agg(state || ' ' || round(100 * late_rate, 1) || '% of ' || orders, ', ' ORDER BY late_rate DESC) FROM top_rate_states)
    UNION ALL SELECT 1, 2, 'Delivered orders in the worst 3 states', (SELECT sum(orders)::text FROM worst3)
    UNION ALL SELECT 1, 3, 'Late orders in the worst 3 states', (SELECT sum(late)::text FROM worst3)
    UNION ALL SELECT 1, 4, 'National late rate', (SELECT round(100 * late_rate, 2) || '%' FROM national)
    UNION ALL SELECT 1, 5, 'Review score gap, on time minus late (points)', (SELECT round(gap, 2)::text FROM score_gap)
    UNION ALL SELECT 1, 6, 'Late orders avoided if the 3 states reach the national rate',
           (SELECT round(sum(late) - sum(orders) * (SELECT late_rate FROM national))::text FROM worst3)
    UNION ALL SELECT 1, 7, 'Average review score in the worst 3 states, now',
           (SELECT round(avg(review_score), 2)::text FROM reviews WHERE state IN (SELECT state FROM worst3))
    UNION ALL SELECT 1, 8, 'Average review score in the worst 3 states, at the national late rate (est.)',
           (SELECT round(avg(review_score) + (SELECT round(sum(late) - sum(orders) * (SELECT late_rate FROM national)) FROM worst3)
                         * (SELECT gap FROM score_gap) / count(*), 2)::text
            FROM reviews WHERE state IN (SELECT state FROM worst3))
    -- R2
    UNION ALL SELECT 2, 1, 'Sellers with a measured delivery', (SELECT count(*)::text FROM seller_late)
    UNION ALL SELECT 2, 2, 'Sellers producing half of all late orders', (SELECT count(*)::text FROM top_sellers)
    UNION ALL SELECT 2, 3, 'Late rate of those sellers', (SELECT round(100.0 * sum(late) / sum(orders), 2) || '%' FROM top_sellers)
    UNION ALL SELECT 2, 4, 'Late rate of all other sellers',
           (SELECT round(100.0 * sum(late) / sum(orders), 2) || '%' FROM seller_late WHERE seller_key NOT IN (SELECT seller_key FROM top_sellers))
    UNION ALL SELECT 2, 5, 'Late orders avoided if those sellers matched the others (est.)',
           (SELECT round(sum(t.late) - sum(t.orders) * (SELECT sum(late)::numeric / sum(orders) FROM seller_late
                                                        WHERE seller_key NOT IN (SELECT seller_key FROM top_sellers)))::text
            FROM top_sellers t)
    UNION ALL SELECT 2, 6, 'Sellers with 50+ orders late at 2x the national rate or worse', (SELECT count(*)::text FROM problem_sellers)
    UNION ALL SELECT 2, 7, 'Their orders / late orders', (SELECT sum(orders) || ' / ' || sum(late) FROM problem_sellers)
    UNION ALL SELECT 2, 8, 'Their late rate', (SELECT round(100.0 * sum(late) / sum(orders), 1) || '%' FROM problem_sellers)
    UNION ALL SELECT 2, 9, 'Late orders avoided if they reach the national rate (est.)',
           (SELECT round(sum(late) - sum(orders) * (SELECT late_rate FROM national))::text FROM problem_sellers)
    -- R3
    UNION ALL SELECT 3, 1, 'Lapsed big spenders (customers)', (SELECT customers::text FROM lapsed)
    UNION ALL SELECT 3, 2, 'Lapsed big spenders: lifetime revenue (R$)', (SELECT round(revenue)::text FROM lapsed)
    UNION ALL SELECT 3, 3, 'Lapsed big spenders: average spend per customer (R$)', (SELECT round(avg_spend, 2)::text FROM lapsed)
    UNION ALL SELECT 3, 4, 'Revenue if 5% of them buy once more at their average spend (est., R$)',
           (SELECT round(customers * 0.05 * avg_spend)::text FROM lapsed)
    -- R4
    UNION ALL SELECT 4, 1, 'Customers who came back on a later day', (SELECT round(100.0 * repeaters / customers, 2) || '%' FROM cust)
    UNION ALL SELECT 4, 2, 'Median days from first purchase to return', (SELECT median_days_to_return::text
           FROM (SELECT * FROM (VALUES (1)) v(x)) d,
                LATERAL (SELECT percentile_cont(0.5) WITHIN GROUP (ORDER BY gap)::int AS median_days_to_return
                         FROM (SELECT day - lag(day) OVER (PARTITION BY customer_key ORDER BY day) AS gap,
                                      row_number() OVER (PARTITION BY customer_key ORDER BY day) AS rn
                               FROM (SELECT DISTINCT customer_key, purchase_ts::date AS day
                                     FROM analytics.fact_order_items WHERE is_revenue) p) g
                         WHERE rn = 2) m)
    UNION ALL SELECT 4, 3, 'Extra repeat customers per +1 point of repeat rate', (SELECT round(customers * 0.01)::text FROM cust)
    UNION ALL SELECT 4, 4, 'Revenue per +1 point of repeat rate, one extra order each at average order value (est., R$)',
           (SELECT round(customers * 0.01 * (SELECT aov FROM aov))::text FROM cust)
    -- R5
    UNION ALL SELECT 5, 1, 'Late rate in peak months (2017-11, 2017-12, 2018-02, 2018-03)',
           (SELECT round(100.0 * late / orders, 2) || '%' FROM peak)
    UNION ALL SELECT 5, 2, 'Late rate in the other 15 months of the analysis window', (SELECT round(100 * late_rate, 2) || '%' FROM normal)
    UNION ALL SELECT 5, 3, 'Orders in the 4 peak months', (SELECT orders::text FROM peak)
    UNION ALL SELECT 5, 4, 'Excess late orders in peak months vs the normal rate',
           (SELECT round(late - orders * (SELECT late_rate FROM normal))::text FROM peak)
    UNION ALL SELECT 5, 5, 'Share of all late orders (analysis window) that fall in the 4 peak months',
           (SELECT round(100.0 * (SELECT late FROM peak) / sum(late), 1) || '%' FROM months)
)
SELECT rec AS recommendation, n, metric, value FROM rows ORDER BY rec, n;
