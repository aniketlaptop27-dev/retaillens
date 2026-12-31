-- Q9. Review score for late versus on-time deliveries.
-- One review per order (cleaning Rule 3). Rows: on-time and late totals, then
-- finer bands of days early/late, then orders that never arrived, for scale.
-- days_vs_estimate = delivery date - estimated date (> 0 means late).
WITH reviews AS (
    SELECT r.review_score, r.is_negative, r.has_comment, r.is_late, r.days_vs_estimate, r.order_status
    FROM analytics.fact_reviews r
),
banded AS (
    SELECT *,
           CASE
               WHEN is_late IS NULL AND order_status <> 'delivered' THEN 'Never delivered (canceled, stuck)'
               WHEN is_late IS NULL           THEN NULL     -- 8 delivered orders with no date
               WHEN days_vs_estimate <= -15   THEN 'On time: 15+ days early'
               WHEN days_vs_estimate <= -8    THEN 'On time: 8-14 days early'
               WHEN days_vs_estimate <= 0     THEN 'On time: 0-7 days early'
               WHEN days_vs_estimate <= 3     THEN 'Late: 1-3 days'
               WHEN days_vs_estimate <= 7     THEN 'Late: 4-7 days'
               WHEN days_vs_estimate <= 14    THEN 'Late: 8-14 days'
               ELSE                                'Late: 15+ days'
           END AS band,
           CASE
               WHEN is_late IS NULL AND order_status <> 'delivered' THEN 9
               WHEN days_vs_estimate <= -15 THEN 3 WHEN days_vs_estimate <= -8 THEN 4
               WHEN days_vs_estimate <= 0 THEN 5   WHEN days_vs_estimate <= 3 THEN 6
               WHEN days_vs_estimate <= 7 THEN 7   WHEN days_vs_estimate <= 14 THEN 8
               ELSE 8.5
           END AS sort_key
    FROM reviews
),
rows AS (
    SELECT CASE WHEN is_late THEN 'All late' ELSE 'All on time' END AS delivery, CASE WHEN is_late THEN 2 ELSE 1 END AS sort_key,
           review_score, is_negative, has_comment
    FROM banded WHERE is_late IS NOT NULL
    UNION ALL
    SELECT band, sort_key, review_score, is_negative, has_comment
    FROM banded WHERE band IS NOT NULL
)
SELECT delivery,
       count(*)                                                   AS reviews,
       round(avg(review_score), 2)                                AS avg_score,
       round(100.0 * avg(is_negative::int), 1)                    AS pct_score_1_or_2,
       round(100.0 * avg((review_score = 5)::int), 1)             AS pct_score_5,
       round(100.0 * avg(has_comment::int), 1)                    AS pct_with_comment
FROM rows
GROUP BY delivery, sort_key
ORDER BY sort_key;
