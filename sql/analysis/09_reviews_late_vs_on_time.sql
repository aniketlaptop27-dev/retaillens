-- Q9. Review score for late versus on-time deliveries.
-- One review per order (cleaning Rule 3). Rows: on-time and late totals, then
-- finer bands of days early/late, then orders that never arrived, for scale.
-- The bands are stored on fact_reviews (delivery_band, built in
-- sql/03_analytics_schema.sql) so Power BI uses the same ones.
-- days_vs_estimate = delivery date - estimated date (> 0 means late).
-- The 8 delivered orders with no delivery date are left out.
WITH rows AS (
    SELECT CASE WHEN is_late THEN 'All late' ELSE 'All on time' END AS delivery,
           CASE WHEN is_late THEN 0.2 ELSE 0.1 END                 AS sort_key,
           review_score, is_negative, has_comment
    FROM analytics.fact_reviews
    WHERE is_late IS NOT NULL
    UNION ALL
    SELECT CASE delivery_band WHEN 'Never delivered' THEN 'Never delivered (canceled, stuck)' ELSE delivery_band END,
           delivery_band_sort, review_score, is_negative, has_comment
    FROM analytics.fact_reviews
    WHERE delivery_band <> 'Delivered, no date'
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
