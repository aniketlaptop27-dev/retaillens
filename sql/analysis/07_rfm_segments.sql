-- Q7. RFM segmentation into 5 named segments, with counts and revenue.
-- R = days since the last delivered order, measured from 2018-08-30 (the day
--     after the last delivered purchase). M = total item revenue.
-- F = number of different days with a delivered order. 98% of customers have
--     exactly 1, so a frequency quintile would put almost everyone in the same
--     bucket. F is used as a yes/no instead: did they come back on a later day?
--     (Days, not orders: same-day split checkouts are not loyalty; see Q5.)
-- R and M are scored 1-5 with NTILE (5 = most recent / highest spend); ties
-- are broken by customer_key so the result is the same on every run.
WITH per_customer AS (
    SELECT customer_key,
           DATE '2018-08-30' - max(purchase_ts)::date AS recency_days,
           count(DISTINCT purchase_ts::date)          AS frequency,
           count(DISTINCT order_id)                   AS orders,
           sum(price)                                 AS monetary
    FROM analytics.fact_order_items
    WHERE is_revenue
    GROUP BY customer_key
),
scored AS (
    SELECT *,
           ntile(5) OVER (ORDER BY recency_days DESC, customer_key) AS r_score,
           ntile(5) OVER (ORDER BY monetary, customer_key)          AS m_score
    FROM per_customer
),
segmented AS (
    SELECT *,
           CASE
               WHEN frequency >= 2                  THEN 'Loyal repeaters'
               WHEN r_score >= 4 AND m_score >= 4   THEN 'Recent big spenders'
               WHEN r_score >= 4                    THEN 'Recent small spenders'
               WHEN m_score >= 4                    THEN 'Lapsed big spenders'
               ELSE                                      'Lapsed small spenders'
           END AS segment
    FROM scored
)
SELECT segment,
       CASE segment
           WHEN 'Loyal repeaters'       THEN 'Bought on 2+ different days'
           WHEN 'Recent big spenders'   THEN '1 purchase day, R 4-5, M 4-5'
           WHEN 'Recent small spenders' THEN '1 purchase day, R 4-5, M 1-3'
           WHEN 'Lapsed big spenders'   THEN '1 purchase day, R 1-3, M 4-5'
           ELSE                              '1 purchase day, R 1-3, M 1-3'
       END                                                    AS rule,
       count(*)                                               AS customers,
       round(100.0 * count(*) / sum(count(*)) OVER (), 2)     AS pct_of_customers,
       round(sum(monetary), 2)                                AS revenue,
       round(100.0 * sum(monetary) / sum(sum(monetary)) OVER (), 2) AS pct_of_revenue,
       round(avg(recency_days))::int                          AS avg_recency_days,
       round(avg(orders), 2)                                  AS avg_orders,
       round(avg(monetary), 2)                                AS avg_revenue_per_customer,
       min(monetary)                                          AS min_spend,
       max(monetary)                                          AS max_spend
FROM segmented
GROUP BY segment
ORDER BY sum(monetary) DESC;
