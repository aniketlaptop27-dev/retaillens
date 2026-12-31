-- Q10. Payment type mix and average instalments, for delivered orders.
-- A payment row is one method used on an order; 3% of orders use two or more
-- (mostly a voucher plus a card), so orders_using adds up to more than all orders.
-- Instalments only exist for credit cards; every other type is always 1.
WITH payments AS (
    SELECT p.*
    FROM analytics.fact_payments p
    WHERE p.is_revenue
)
SELECT payment_type,
       count(*)                                                          AS payments,
       count(DISTINCT order_id)                                          AS orders_using,
       round(100.0 * count(DISTINCT order_id)
             / (SELECT count(DISTINCT order_id) FROM payments), 2)        AS pct_of_orders,
       round(sum(payment_value), 2)                                      AS payment_value,
       round(100.0 * sum(payment_value) / sum(sum(payment_value)) OVER (), 2) AS pct_of_value,
       round(avg(payment_value), 2)                                      AS avg_payment_value,
       round(avg(installments), 2)                                       AS avg_installments,
       round(sum(installments * payment_value) / sum(payment_value), 2)  AS value_weighted_installments,
       round(100.0 * avg((installments > 1)::int), 1)                    AS pct_paid_in_installments,
       round(100.0 * avg((installments >= 7)::int), 1)                   AS pct_7plus_installments,
       max(installments)                                                 AS max_installments
FROM payments
GROUP BY payment_type
ORDER BY sum(payment_value) DESC;
