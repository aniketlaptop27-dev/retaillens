-- Q7. RFM segmentation into 5 named segments, with counts and revenue.
-- The scores and segments are computed once in sql/03_analytics_schema.sql and
-- stored on dim_customer, so this query and the Power BI report read the same
-- values. The rules:
-- R = days since the last delivered order, measured from 2018-08-30 (the day
--     after the last delivered purchase). M = total item revenue.
-- F = number of different days with a delivered order. 98% of customers have
--     exactly 1, so a frequency quintile would put almost everyone in the same
--     bucket. F is used as a yes/no instead: did they come back on a later day?
--     (Days, not orders: same-day split checkouts are not loyalty; see Q5.)
-- R and M are scored 1-5 with NTILE (5 = most recent / highest spend); ties
-- are broken by customer_key so the result is the same on every run.
-- Customers with no delivered order (segment 'No delivered order') are left out.
SELECT rfm_segment                                            AS segment,
       CASE rfm_segment
           WHEN 'Loyal repeaters'       THEN 'Bought on 2+ different days'
           WHEN 'Recent big spenders'   THEN '1 purchase day, R 4-5, M 4-5'
           WHEN 'Recent small spenders' THEN '1 purchase day, R 4-5, M 1-3'
           WHEN 'Lapsed big spenders'   THEN '1 purchase day, R 1-3, M 4-5'
           ELSE                              '1 purchase day, R 1-3, M 1-3'
       END                                                    AS rule,
       count(*)                                               AS customers,
       round(100.0 * count(*) / sum(count(*)) OVER (), 2)     AS pct_of_customers,
       round(sum(lifetime_revenue), 2)                        AS revenue,
       round(100.0 * sum(lifetime_revenue) / sum(sum(lifetime_revenue)) OVER (), 2) AS pct_of_revenue,
       round(avg(recency_days))::int                          AS avg_recency_days,
       round(avg(delivered_orders), 2)                        AS avg_orders,
       round(avg(lifetime_revenue), 2)                        AS avg_revenue_per_customer,
       min(lifetime_revenue)                                  AS min_spend,
       max(lifetime_revenue)                                  AS max_spend
FROM analytics.dim_customer
WHERE rfm_segment <> 'No delivered order'
GROUP BY rfm_segment
ORDER BY sum(lifetime_revenue) DESC;
