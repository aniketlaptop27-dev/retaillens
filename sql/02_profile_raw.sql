-- RetailLens: profiling queries for the raw schema (Day 1).
-- scripts/profile_raw.py runs these same checks and writes docs/data_profile.md.
-- Run by hand with: psql ... -f sql/02_profile_raw.sql

-- 1. Row counts
SELECT 'customers' AS table_name, count(*) FROM raw.customers
UNION ALL SELECT 'geolocation', count(*) FROM raw.geolocation
UNION ALL SELECT 'sellers', count(*) FROM raw.sellers
UNION ALL SELECT 'product_category_name_translation', count(*) FROM raw.product_category_name_translation
UNION ALL SELECT 'products', count(*) FROM raw.products
UNION ALL SELECT 'orders', count(*) FROM raw.orders
UNION ALL SELECT 'order_items', count(*) FROM raw.order_items
UNION ALL SELECT 'order_payments', count(*) FROM raw.order_payments
UNION ALL SELECT 'order_reviews', count(*) FROM raw.order_reviews;

-- 2. Nulls per column (example for orders; the script covers every table)
SELECT count(*) FILTER (WHERE order_approved_at IS NULL)             AS approved_at_null,
       count(*) FILTER (WHERE order_delivered_carrier_date IS NULL)  AS carrier_date_null,
       count(*) FILTER (WHERE order_delivered_customer_date IS NULL) AS delivered_date_null
FROM raw.orders;

-- 3. Duplicate keys
SELECT count(*) - count(DISTINCT customer_unique_id) AS customers_sharing_a_person FROM raw.customers;
SELECT count(*) - count(DISTINCT review_id)          AS repeated_review_ids        FROM raw.order_reviews;
SELECT count(*) - count(DISTINCT order_id)           AS orders_with_2plus_reviews  FROM raw.order_reviews;
SELECT count(*) - count(DISTINCT (geolocation_zip_code_prefix, geolocation_lat, geolocation_lng,
                                  geolocation_city, geolocation_state))  AS exact_duplicate_geo_rows
FROM raw.geolocation;

-- 4. Date ranges
SELECT min(order_purchase_timestamp), max(order_purchase_timestamp) FROM raw.orders;

-- 5. Orders by status
SELECT order_status, count(*), round(100.0 * count(*) / sum(count(*)) OVER (), 2) AS pct
FROM raw.orders GROUP BY order_status ORDER BY count(*) DESC;

-- 6. Orphans between tables
SELECT count(*) AS orders_without_items
FROM raw.orders o WHERE NOT EXISTS (SELECT 1 FROM raw.order_items i WHERE i.order_id = o.order_id);

SELECT count(*) AS orders_without_payments
FROM raw.orders o WHERE NOT EXISTS (SELECT 1 FROM raw.order_payments p WHERE p.order_id = o.order_id);

SELECT count(DISTINCT p.product_category_name) AS categories_without_translation
FROM raw.products p
WHERE p.product_category_name IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM raw.product_category_name_translation t
                  WHERE t.product_category_name = p.product_category_name);
