-- RetailLens: data quality checks on the analytics schema.
-- Every check must return ZERO rows. Each returned row is a violation.
-- scripts/run_checks.py runs them one by one and fails if any returns a row.
-- Format: a line "-- check: <name>", then one SELECT ending with ";".

-- ===================== Values =====================

-- check: no negative or zero prices
SELECT order_id, order_item_id, price FROM analytics.fact_order_items WHERE price <= 0;

-- check: no negative freight
SELECT order_id, order_item_id, freight_value FROM analytics.fact_order_items WHERE freight_value < 0;

-- check: item_total equals price plus freight
SELECT order_id, order_item_id FROM analytics.fact_order_items WHERE item_total <> price + freight_value;

-- check: no negative payments or installments
SELECT order_id, payment_sequential FROM analytics.fact_payments WHERE payment_value < 0 OR installments < 0;

-- check: review scores between 1 and 5
SELECT order_id, review_score FROM analytics.fact_reviews WHERE review_score NOT BETWEEN 1 AND 5;

-- ===================== Dates =====================

-- check: delivery date not before purchase date
SELECT order_id, purchase_ts, delivered_customer_ts FROM analytics.fact_order_items
WHERE delivered_customer_ts < purchase_ts;

-- check: delivery_days and is_late agree with the dates
SELECT order_id, order_item_id FROM analytics.fact_order_items
WHERE delivered_customer_ts IS NOT NULL
  AND (delivery_days <> delivered_customer_ts::date - purchase_ts::date
       OR is_late <> (delivered_customer_ts::date > estimated_delivery_date));

-- check: delivery measures only on delivered orders (Rule 2)
SELECT order_id, order_status FROM analytics.fact_order_items
WHERE order_status <> 'delivered'
  AND (delivered_customer_ts IS NOT NULL OR delivery_days IS NOT NULL OR is_late IS NOT NULL);

-- check: no purchase dates in the future of the data export
SELECT order_id, purchase_ts FROM analytics.fact_order_items WHERE purchase_ts > TIMESTAMP '2018-12-31';

-- ===================== Every fact row has its dimension =====================

-- check: fact_order_items -> dim_customer
SELECT f.order_id FROM analytics.fact_order_items f
LEFT JOIN analytics.dim_customer d USING (customer_key) WHERE d.customer_key IS NULL;

-- check: fact_order_items -> dim_product
SELECT f.order_id FROM analytics.fact_order_items f
LEFT JOIN analytics.dim_product d USING (product_key) WHERE d.product_key IS NULL;

-- check: fact_order_items -> dim_seller
SELECT f.order_id FROM analytics.fact_order_items f
LEFT JOIN analytics.dim_seller d USING (seller_key) WHERE d.seller_key IS NULL;

-- check: fact_order_items -> dim_date (purchase, delivery, estimate)
SELECT f.order_id FROM analytics.fact_order_items f
WHERE NOT EXISTS (SELECT 1 FROM analytics.dim_date d WHERE d.date_key = f.purchase_date_key)
   OR NOT EXISTS (SELECT 1 FROM analytics.dim_date d WHERE d.date_key = f.estimated_date_key)
   OR (f.delivered_date_key IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM analytics.dim_date d WHERE d.date_key = f.delivered_date_key));

-- check: fact_payments -> dim_customer and dim_date
SELECT f.order_id FROM analytics.fact_payments f
WHERE NOT EXISTS (SELECT 1 FROM analytics.dim_customer d WHERE d.customer_key = f.customer_key)
   OR NOT EXISTS (SELECT 1 FROM analytics.dim_date d WHERE d.date_key = f.purchase_date_key);

-- check: fact_reviews -> dim_customer and dim_date
SELECT f.order_id FROM analytics.fact_reviews f
WHERE NOT EXISTS (SELECT 1 FROM analytics.dim_customer d WHERE d.customer_key = f.customer_key)
   OR NOT EXISTS (SELECT 1 FROM analytics.dim_date d WHERE d.date_key = f.review_date_key);

-- ===================== Grain and keys =====================

-- check: fact_reviews has one row per order (Rule 3)
SELECT order_id, count(*) FROM analytics.fact_reviews GROUP BY order_id HAVING count(*) > 1;

-- check: dim_customer has one row per person (Rule 5)
SELECT customer_unique_id, count(*) FROM analytics.dim_customer GROUP BY 1 HAVING count(*) > 1;

-- check: every order has exactly one first item
SELECT order_id FROM analytics.fact_order_items GROUP BY order_id
HAVING count(*) FILTER (WHERE is_first_item_in_order) <> 1;

-- check: every product has an English category (Rule 4)
SELECT product_id FROM analytics.dim_product WHERE category_name_en IS NULL OR category IS NULL;

-- check: revenue flag means delivered (Rule 1)
SELECT order_id, order_status FROM analytics.fact_order_items WHERE is_revenue <> (order_status = 'delivered');

-- ===================== Nothing lost between raw and analytics =====================

-- check: every raw order item is in the fact table
SELECT 'raw items' AS source, (SELECT count(*) FROM raw.order_items) AS raw_rows,
       (SELECT count(*) FROM analytics.fact_order_items) AS fact_rows
WHERE (SELECT count(*) FROM raw.order_items) <> (SELECT count(*) FROM analytics.fact_order_items);

-- check: item value matches raw to the cent
SELECT (SELECT sum(price) FROM raw.order_items) AS raw_price, (SELECT sum(price) FROM analytics.fact_order_items) AS fact_price
WHERE (SELECT sum(price) FROM raw.order_items) <> (SELECT sum(price) FROM analytics.fact_order_items);

-- check: every raw payment is in fact_payments
SELECT (SELECT count(*) FROM raw.order_payments) AS raw_rows, (SELECT count(*) FROM analytics.fact_payments) AS fact_rows
WHERE (SELECT count(*) FROM raw.order_payments) <> (SELECT count(*) FROM analytics.fact_payments);

-- check: every reviewed order is in fact_reviews
SELECT (SELECT count(DISTINCT order_id) FROM raw.order_reviews) AS raw_orders, (SELECT count(*) FROM analytics.fact_reviews) AS fact_rows
WHERE (SELECT count(DISTINCT order_id) FROM raw.order_reviews) <> (SELECT count(*) FROM analytics.fact_reviews);

-- check: every person who ordered is in dim_customer
SELECT (SELECT count(DISTINCT customer_unique_id) FROM raw.customers) AS raw_people, (SELECT count(*) FROM analytics.dim_customer) AS dim_rows
WHERE (SELECT count(DISTINCT customer_unique_id) FROM raw.customers) <> (SELECT count(*) FROM analytics.dim_customer);
