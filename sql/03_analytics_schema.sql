-- RetailLens: analytics schema (Day 2)
-- A star schema built from the raw tables, following the rules in docs/cleaning_rules.md.
-- Facts:      fact_order_items, fact_payments, fact_reviews
-- Dimensions: dim_customer, dim_product, dim_seller, dim_date
--
-- Built as real tables (not views) so Power BI imports small integer keys quickly and
-- the primary and foreign keys below enforce the model on every rebuild.
-- Safe to run again: drops and recreates the whole analytics schema.

DROP SCHEMA IF EXISTS analytics CASCADE;
CREATE SCHEMA analytics;

-- ---------------------------------------------------------------------------
-- Helpers (kept in the schema so the rules are visible next to the model)
-- ---------------------------------------------------------------------------

-- Rule 4: English category names. Fills the 2 categories missing from the source
-- translation table and fixes the source's typos.
CREATE TABLE analytics.category_map (
    category_name_pt  text PRIMARY KEY,
    category_name_en  text NOT NULL
);
INSERT INTO analytics.category_map
SELECT product_category_name,
       CASE product_category_name_english
           WHEN 'costruction_tools_garden' THEN 'construction_tools_garden'
           WHEN 'costruction_tools_tools'  THEN 'construction_tools_tools'
           WHEN 'fashio_female_clothing'   THEN 'fashion_female_clothing'
           WHEN 'home_confort'             THEN 'home_comfort'
           ELSE product_category_name_english
       END
FROM raw.product_category_name_translation;
INSERT INTO analytics.category_map VALUES
    ('pc_gamer', 'pc_gamer'),
    ('portateis_cozinha_e_preparadores_de_alimentos', 'kitchen_portables_and_food_preparers');

-- One point per zip prefix: the average of the sampled points that fall inside
-- Brazil's bounding box (42 raw points lie outside it and are ignored).
CREATE TABLE analytics.zip_location (
    zip_code_prefix  varchar(5) PRIMARY KEY,
    lat              double precision NOT NULL,
    lng              double precision NOT NULL
);
INSERT INTO analytics.zip_location
SELECT geolocation_zip_code_prefix, avg(geolocation_lat), avg(geolocation_lng)
FROM raw.geolocation
WHERE geolocation_lat BETWEEN -33.75 AND 5.27
  AND geolocation_lng BETWEEN -73.99 AND -34.79
GROUP BY 1;

-- ---------------------------------------------------------------------------
-- dim_date: every day from 2016-01-01 to 2018-12-31
-- ---------------------------------------------------------------------------
CREATE TABLE analytics.dim_date (
    date_key             integer   PRIMARY KEY,           -- yyyymmdd
    date                 date      NOT NULL UNIQUE,
    year                 smallint  NOT NULL,
    quarter              smallint  NOT NULL,
    quarter_label        text      NOT NULL,              -- 2017 Q3
    month                smallint  NOT NULL,
    month_name           text      NOT NULL,              -- January
    month_short          text      NOT NULL,              -- Jan
    year_month           text      NOT NULL,              -- 2017-08
    month_start          date      NOT NULL,
    day_of_month         smallint  NOT NULL,
    weekday              smallint  NOT NULL,              -- 1 = Monday ... 7 = Sunday
    weekday_name         text      NOT NULL,
    is_weekend           boolean   NOT NULL,
    in_analysis_window   boolean   NOT NULL               -- 2017-02-01 to 2018-08-31 (Rule 6)
);
INSERT INTO analytics.dim_date
SELECT to_char(d, 'YYYYMMDD')::int,
       d,
       extract(year FROM d),
       extract(quarter FROM d),
       extract(year FROM d) || ' Q' || extract(quarter FROM d),
       extract(month FROM d),
       trim(to_char(d, 'Month')),
       to_char(d, 'Mon'),
       to_char(d, 'YYYY-MM'),
       date_trunc('month', d)::date,
       extract(day FROM d),
       extract(isodow FROM d),
       trim(to_char(d, 'Day')),
       extract(isodow FROM d) IN (6, 7),
       d BETWEEN DATE '2017-02-01' AND DATE '2018-08-31'
FROM generate_series(DATE '2016-01-01', DATE '2018-12-31', interval '1 day') AS g(ts)
CROSS JOIN LATERAL (SELECT g.ts::date AS d) x;

-- ---------------------------------------------------------------------------
-- dim_customer: one row per real person (customer_unique_id)
-- Location = the address on their most recent order (39 people used 2+ states).
-- ---------------------------------------------------------------------------
CREATE TABLE analytics.dim_customer (
    customer_key        integer     PRIMARY KEY,
    customer_unique_id  char(32)    NOT NULL UNIQUE,
    zip_code_prefix     varchar(5)  NOT NULL,
    city                text        NOT NULL,
    state               char(2)     NOT NULL,
    lat                 double precision,
    lng                 double precision,
    first_order_date    date        NOT NULL,
    last_order_date     date        NOT NULL,
    orders_placed       integer     NOT NULL,             -- all statuses
    is_repeat_customer  boolean     NOT NULL              -- 2+ orders placed
);
INSERT INTO analytics.dim_customer
WITH per_order AS (
    SELECT c.customer_unique_id, c.customer_zip_code_prefix, c.customer_city, c.customer_state,
           o.order_purchase_timestamp,
           row_number() OVER (PARTITION BY c.customer_unique_id
                              ORDER BY o.order_purchase_timestamp DESC, o.order_id) AS rn,
           count(*)  OVER (PARTITION BY c.customer_unique_id) AS n_orders,
           min(o.order_purchase_timestamp) OVER (PARTITION BY c.customer_unique_id) AS first_ts,
           max(o.order_purchase_timestamp) OVER (PARTITION BY c.customer_unique_id) AS last_ts
    FROM raw.customers c
    JOIN raw.orders o ON o.customer_id = c.customer_id
)
SELECT row_number() OVER (ORDER BY p.first_ts, p.customer_unique_id)::int,
       p.customer_unique_id, p.customer_zip_code_prefix, p.customer_city, p.customer_state,
       z.lat, z.lng, p.first_ts::date, p.last_ts::date, p.n_orders, p.n_orders > 1
FROM per_order p
LEFT JOIN analytics.zip_location z ON z.zip_code_prefix = p.customer_zip_code_prefix
WHERE p.rn = 1;

-- Bridge from the order-level customer_id to the person, used to build the facts.
CREATE TEMP TABLE customer_lookup AS
SELECT c.customer_id, d.customer_key
FROM raw.customers c
JOIN analytics.dim_customer d USING (customer_unique_id);

-- ---------------------------------------------------------------------------
-- dim_product (Rule 4: English names; 'unknown' when the source has no category)
-- ---------------------------------------------------------------------------
CREATE TABLE analytics.dim_product (
    product_key             integer   PRIMARY KEY,
    product_id              char(32)  NOT NULL UNIQUE,
    category_name_pt        text,                         -- NULL in the source for 610 products
    category_name_en        text      NOT NULL,           -- 'unknown' when missing
    category                text      NOT NULL,           -- display name: 'Health Beauty'
    name_length             integer,
    description_length      integer,
    photos_qty              integer,
    weight_g                integer,
    length_cm               integer,
    height_cm               integer,
    width_cm                integer,
    volume_cm3              integer
);
INSERT INTO analytics.dim_product
SELECT row_number() OVER (ORDER BY p.product_id)::int,
       p.product_id,
       p.product_category_name,
       coalesce(m.category_name_en, 'unknown'),
       initcap(replace(coalesce(m.category_name_en, 'unknown'), '_', ' ')),
       p.product_name_lenght,
       p.product_description_lenght,
       p.product_photos_qty,
       p.product_weight_g,
       p.product_length_cm,
       p.product_height_cm,
       p.product_width_cm,
       p.product_length_cm * p.product_height_cm * p.product_width_cm
FROM raw.products p
LEFT JOIN analytics.category_map m ON m.category_name_pt = p.product_category_name;

-- ---------------------------------------------------------------------------
-- dim_seller
-- ---------------------------------------------------------------------------
CREATE TABLE analytics.dim_seller (
    seller_key       integer     PRIMARY KEY,
    seller_id        char(32)    NOT NULL UNIQUE,
    zip_code_prefix  varchar(5)  NOT NULL,
    city             text        NOT NULL,
    state            char(2)     NOT NULL,
    lat              double precision,
    lng              double precision
);
INSERT INTO analytics.dim_seller
SELECT row_number() OVER (ORDER BY s.seller_id)::int,
       s.seller_id, s.seller_zip_code_prefix, s.seller_city, s.seller_state, z.lat, z.lng
FROM raw.sellers s
LEFT JOIN analytics.zip_location z ON z.zip_code_prefix = s.seller_zip_code_prefix;

-- ---------------------------------------------------------------------------
-- fact_order_items: one row per item sold (orders with no items have no rows)
-- Rules 1-2: revenue = delivered orders; delivery measures only for delivered
-- orders that have a delivery date, otherwise NULL.
-- ---------------------------------------------------------------------------
CREATE TABLE analytics.fact_order_items (
    order_id                  char(32)       NOT NULL,
    order_item_id             integer        NOT NULL,
    customer_key              integer        NOT NULL REFERENCES analytics.dim_customer,
    product_key               integer        NOT NULL REFERENCES analytics.dim_product,
    seller_key                integer        NOT NULL REFERENCES analytics.dim_seller,
    purchase_date_key         integer        NOT NULL REFERENCES analytics.dim_date,
    delivered_date_key        integer                 REFERENCES analytics.dim_date,
    estimated_date_key        integer        NOT NULL REFERENCES analytics.dim_date,
    order_status              text           NOT NULL,
    is_revenue                boolean        NOT NULL,   -- order_status = 'delivered'
    is_canceled               boolean        NOT NULL,   -- canceled or unavailable
    is_first_item_in_order    boolean        NOT NULL,   -- count orders with this, not rows
    items_in_order            integer        NOT NULL,
    price                     numeric(10,2)  NOT NULL,
    freight_value             numeric(10,2)  NOT NULL,
    item_total                numeric(10,2)  NOT NULL,   -- price + freight
    purchase_ts               timestamp      NOT NULL,
    approved_ts               timestamp,
    delivered_carrier_ts      timestamp,
    delivered_customer_ts     timestamp,                 -- NULL unless delivered with a date
    estimated_delivery_date   date           NOT NULL,
    shipping_limit_ts         timestamp      NOT NULL,
    delivery_days             integer,                   -- purchase date -> delivery date
    promised_days             integer        NOT NULL,   -- purchase date -> estimated date
    days_vs_estimate          integer,                   -- delivery - estimate; > 0 = late
    is_late                   boolean,                   -- NULL when not measurable
    is_interstate             boolean        NOT NULL,   -- seller and customer in different states
    PRIMARY KEY (order_id, order_item_id)
);
INSERT INTO analytics.fact_order_items
WITH o AS (
    SELECT o.*,
           CASE WHEN o.order_status = 'delivered' THEN o.order_delivered_customer_date END AS delivered_ts
    FROM raw.orders o
)
SELECT i.order_id,
       i.order_item_id,
       cl.customer_key,
       dp.product_key,
       ds.seller_key,
       to_char(o.order_purchase_timestamp, 'YYYYMMDD')::int,
       to_char(o.delivered_ts, 'YYYYMMDD')::int,
       to_char(o.order_estimated_delivery_date, 'YYYYMMDD')::int,
       o.order_status,
       o.order_status = 'delivered',
       o.order_status IN ('canceled', 'unavailable'),
       i.order_item_id = 1,
       count(*) OVER (PARTITION BY i.order_id),
       i.price,
       i.freight_value,
       i.price + i.freight_value,
       o.order_purchase_timestamp,
       o.order_approved_at,
       o.order_delivered_carrier_date,
       o.delivered_ts,
       o.order_estimated_delivery_date::date,
       i.shipping_limit_date,
       o.delivered_ts::date - o.order_purchase_timestamp::date,
       o.order_estimated_delivery_date::date - o.order_purchase_timestamp::date,
       o.delivered_ts::date - o.order_estimated_delivery_date::date,
       o.delivered_ts::date > o.order_estimated_delivery_date::date,   -- NULL when no delivery
       dc.state <> ds.state
FROM raw.order_items i
JOIN o                         ON o.order_id = i.order_id
JOIN customer_lookup cl        ON cl.customer_id = o.customer_id
JOIN analytics.dim_customer dc ON dc.customer_key = cl.customer_key
JOIN analytics.dim_product dp  ON dp.product_id = i.product_id
JOIN analytics.dim_seller ds   ON ds.seller_id = i.seller_id;

-- ---------------------------------------------------------------------------
-- fact_payments: one row per payment method used on an order
-- ---------------------------------------------------------------------------
CREATE TABLE analytics.fact_payments (
    order_id              char(32)       NOT NULL,
    payment_sequential    integer        NOT NULL,
    customer_key          integer        NOT NULL REFERENCES analytics.dim_customer,
    purchase_date_key     integer        NOT NULL REFERENCES analytics.dim_date,
    order_status          text           NOT NULL,
    is_revenue            boolean        NOT NULL,
    payment_type          text           NOT NULL,
    installments          integer        NOT NULL,
    payment_value         numeric(10,2)  NOT NULL,
    PRIMARY KEY (order_id, payment_sequential)
);
INSERT INTO analytics.fact_payments
SELECT p.order_id, p.payment_sequential, cl.customer_key,
       to_char(o.order_purchase_timestamp, 'YYYYMMDD')::int,
       o.order_status, o.order_status = 'delivered',
       p.payment_type, p.payment_installments, p.payment_value
FROM raw.order_payments p
JOIN raw.orders o        ON o.order_id = p.order_id
JOIN customer_lookup cl  ON cl.customer_id = o.customer_id;

-- ---------------------------------------------------------------------------
-- fact_reviews: one row per order (Rule 3: latest answered review wins)
-- Delivery outcome copied in so review-vs-delivery analysis needs no fact-to-fact join.
-- ---------------------------------------------------------------------------
CREATE TABLE analytics.fact_reviews (
    order_id              char(32)   PRIMARY KEY,
    review_id             char(32)   NOT NULL,
    customer_key          integer    NOT NULL REFERENCES analytics.dim_customer,
    purchase_date_key     integer    NOT NULL REFERENCES analytics.dim_date,
    review_date_key       integer    NOT NULL REFERENCES analytics.dim_date,
    order_status          text       NOT NULL,
    review_score          smallint   NOT NULL CHECK (review_score BETWEEN 1 AND 5),
    is_negative           boolean    NOT NULL,           -- score 1 or 2
    is_positive           boolean    NOT NULL,           -- score 4 or 5
    has_comment           boolean    NOT NULL,
    review_created_date   date       NOT NULL,
    review_answered_ts    timestamp  NOT NULL,
    answer_hours          numeric(8,1) NOT NULL,
    delivery_days         integer,
    days_vs_estimate      integer,
    is_late               boolean,
    reviews_for_order     integer    NOT NULL            -- > 1 means duplicates were dropped
);
INSERT INTO analytics.fact_reviews
WITH ranked AS (
    SELECT r.*,
           row_number() OVER (PARTITION BY r.order_id
                              ORDER BY r.review_answer_timestamp DESC, r.review_creation_date DESC, r.review_id) AS rn,
           count(*) OVER (PARTITION BY r.order_id) AS n
    FROM raw.order_reviews r
)
SELECT r.order_id, r.review_id, cl.customer_key,
       to_char(o.order_purchase_timestamp, 'YYYYMMDD')::int,
       to_char(r.review_creation_date, 'YYYYMMDD')::int,
       o.order_status,
       r.review_score,
       r.review_score <= 2,
       r.review_score >= 4,
       r.review_comment_message IS NOT NULL OR r.review_comment_title IS NOT NULL,
       r.review_creation_date::date,
       r.review_answer_timestamp,
       round(extract(epoch FROM r.review_answer_timestamp - r.review_creation_date) / 3600.0, 1),
       d.delivery_days, d.days_vs_estimate, d.is_late,
       r.n
FROM ranked r
JOIN raw.orders o        ON o.order_id = r.order_id
JOIN customer_lookup cl  ON cl.customer_id = o.customer_id
LEFT JOIN (
    SELECT DISTINCT order_id, delivery_days, days_vs_estimate, is_late
    FROM analytics.fact_order_items
) d ON d.order_id = r.order_id
WHERE r.rn = 1;

-- ---------------------------------------------------------------------------
-- Day 4: columns for Power BI. Computed here, once, so the report and the
-- Day 3 SQL read the same values instead of re-deriving them in DAX.
-- ---------------------------------------------------------------------------

-- State names and one map point per state (average of its customers' zip points).
-- Power BI maps place "SP" or "Amazonas" wrongly without help; exact
-- coordinates avoid geocoding altogether.
CREATE TABLE analytics.state_names (
    state       char(2) PRIMARY KEY,
    state_name  text    NOT NULL,
    region      text    NOT NULL
);
INSERT INTO analytics.state_names VALUES
    ('AC','Acre','North'), ('AL','Alagoas','Northeast'), ('AM','Amazonas','North'),
    ('AP','Amapá','North'), ('BA','Bahia','Northeast'), ('CE','Ceará','Northeast'),
    ('DF','Distrito Federal','Center-West'), ('ES','Espírito Santo','Southeast'),
    ('GO','Goiás','Center-West'), ('MA','Maranhão','Northeast'), ('MG','Minas Gerais','Southeast'),
    ('MS','Mato Grosso do Sul','Center-West'), ('MT','Mato Grosso','Center-West'),
    ('PA','Pará','North'), ('PB','Paraíba','Northeast'), ('PE','Pernambuco','Northeast'),
    ('PI','Piauí','Northeast'), ('PR','Paraná','South'), ('RJ','Rio de Janeiro','Southeast'),
    ('RN','Rio Grande do Norte','Northeast'), ('RO','Rondônia','North'), ('RR','Roraima','North'),
    ('RS','Rio Grande do Sul','South'), ('SC','Santa Catarina','South'), ('SE','Sergipe','Northeast'),
    ('SP','São Paulo','Southeast'), ('TO','Tocantins','North');

ALTER TABLE analytics.dim_customer
    ADD COLUMN state_name        text,
    ADD COLUMN region            text,
    ADD COLUMN state_lat         double precision,
    ADD COLUMN state_lng         double precision,
    ADD COLUMN delivered_orders  integer NOT NULL DEFAULT 0,   -- delivered orders only
    ADD COLUMN purchase_days     integer NOT NULL DEFAULT 0,   -- distinct days with a delivered order
    ADD COLUMN lifetime_revenue  numeric(12,2) NOT NULL DEFAULT 0,
    ADD COLUMN cohort_month      date,                         -- month of first delivered order
    ADD COLUMN cohort            text,                         -- same, as 'YYYY-MM' for matrix rows
    ADD COLUMN recency_days      integer,                      -- days before 2018-08-30
    ADD COLUMN r_score           smallint,                     -- 1-5, 5 = most recent
    ADD COLUMN m_score           smallint,                     -- 1-5, 5 = highest spend
    ADD COLUMN rfm_segment       text,
    ADD COLUMN rfm_segment_sort  smallint;

UPDATE analytics.dim_customer c
SET state_name = s.state_name, region = s.region
FROM analytics.state_names s
WHERE s.state = c.state;

UPDATE analytics.dim_customer c
SET state_lat = p.lat, state_lng = p.lng
FROM (SELECT state, avg(lat) AS lat, avg(lng) AS lng
      FROM analytics.dim_customer WHERE lat IS NOT NULL GROUP BY state) p
WHERE p.state = c.state;

-- RFM (same rules as sql/analysis/07_rfm_segments.sql, which now reads these columns)
WITH per_customer AS (
    SELECT customer_key,
           count(DISTINCT order_id)                    AS delivered_orders,
           count(DISTINCT purchase_ts::date)           AS purchase_days,
           sum(price)                                  AS lifetime_revenue,
           date_trunc('month', min(purchase_ts))::date AS cohort_month,
           DATE '2018-08-30' - max(purchase_ts)::date  AS recency_days
    FROM analytics.fact_order_items
    WHERE is_revenue
    GROUP BY customer_key
),
scored AS (
    SELECT *,
           ntile(5) OVER (ORDER BY recency_days DESC, customer_key) AS r_score,
           ntile(5) OVER (ORDER BY lifetime_revenue, customer_key)  AS m_score
    FROM per_customer
)
UPDATE analytics.dim_customer c
SET delivered_orders = s.delivered_orders,
    purchase_days    = s.purchase_days,
    lifetime_revenue = s.lifetime_revenue,
    cohort_month     = s.cohort_month,
    cohort           = to_char(s.cohort_month, 'YYYY-MM'),
    recency_days     = s.recency_days,
    r_score          = s.r_score,
    m_score          = s.m_score,
    rfm_segment      = CASE
                           WHEN s.purchase_days >= 2               THEN 'Loyal repeaters'
                           WHEN s.r_score >= 4 AND s.m_score >= 4  THEN 'Recent big spenders'
                           WHEN s.r_score >= 4                     THEN 'Recent small spenders'
                           WHEN s.m_score >= 4                     THEN 'Lapsed big spenders'
                           ELSE                                         'Lapsed small spenders'
                       END
FROM scored s
WHERE s.customer_key = c.customer_key;

UPDATE analytics.dim_customer
SET rfm_segment = coalesce(rfm_segment, 'No delivered order'),
    rfm_segment_sort = CASE coalesce(rfm_segment, 'No delivered order')
                           WHEN 'Loyal repeaters'       THEN 1
                           WHEN 'Recent big spenders'   THEN 2
                           WHEN 'Recent small spenders' THEN 3
                           WHEN 'Lapsed big spenders'   THEN 4
                           WHEN 'Lapsed small spenders' THEN 5
                           ELSE 6
                       END;
ALTER TABLE analytics.dim_customer
    ALTER COLUMN state_name SET NOT NULL,
    ALTER COLUMN rfm_segment SET NOT NULL,
    ALTER COLUMN rfm_segment_sort SET NOT NULL;

-- Cohort position and returning purchases on each delivered order item.
ALTER TABLE analytics.fact_order_items
    ADD COLUMN months_since_first_order integer,   -- 0 = cohort month; NULL unless is_revenue
    ADD COLUMN is_returning_purchase    boolean;   -- delivered, on a later day than the first; NULL unless is_revenue

WITH firsts AS (
    SELECT customer_key,
           min(purchase_ts)::date                      AS first_delivered_day,
           date_trunc('month', min(purchase_ts))::date AS cohort_month
    FROM analytics.fact_order_items
    WHERE is_revenue
    GROUP BY customer_key
)
UPDATE analytics.fact_order_items f
SET months_since_first_order =
        (extract(year  FROM age(date_trunc('month', f.purchase_ts), c.cohort_month)) * 12
       + extract(month FROM age(date_trunc('month', f.purchase_ts), c.cohort_month)))::int,
    is_returning_purchase = f.purchase_ts::date > c.first_delivered_day
FROM firsts c
WHERE c.customer_key = f.customer_key AND f.is_revenue;

-- Delivery band on reviews (same bands as sql/analysis/09_reviews_late_vs_on_time.sql)
ALTER TABLE analytics.fact_reviews
    ADD COLUMN delivery_band      text,
    ADD COLUMN delivery_band_sort smallint;
UPDATE analytics.fact_reviews
SET (delivery_band, delivery_band_sort) = (
    SELECT b, s FROM (VALUES (
        CASE
            WHEN is_late IS NULL AND order_status <> 'delivered' THEN 'Never delivered'
            WHEN is_late IS NULL           THEN 'Delivered, no date'
            WHEN days_vs_estimate <= -15   THEN 'On time: 15+ days early'
            WHEN days_vs_estimate <= -8    THEN 'On time: 8-14 days early'
            WHEN days_vs_estimate <= 0     THEN 'On time: 0-7 days early'
            WHEN days_vs_estimate <= 3     THEN 'Late: 1-3 days'
            WHEN days_vs_estimate <= 7     THEN 'Late: 4-7 days'
            WHEN days_vs_estimate <= 14    THEN 'Late: 8-14 days'
            ELSE                                'Late: 15+ days'
        END,
        CASE
            WHEN is_late IS NULL AND order_status <> 'delivered' THEN 8
            WHEN is_late IS NULL           THEN 9
            WHEN days_vs_estimate <= -15   THEN 1
            WHEN days_vs_estimate <= -8    THEN 2
            WHEN days_vs_estimate <= 0     THEN 3
            WHEN days_vs_estimate <= 3     THEN 4
            WHEN days_vs_estimate <= 7     THEN 5
            WHEN days_vs_estimate <= 14    THEN 6
            ELSE                                7
        END)) v(b, s));
ALTER TABLE analytics.fact_reviews
    ALTER COLUMN delivery_band SET NOT NULL,
    ALTER COLUMN delivery_band_sort SET NOT NULL;

-- Indexes for the joins Day 3 analysis will make
CREATE INDEX ON analytics.fact_order_items (customer_key);
CREATE INDEX ON analytics.fact_order_items (product_key);
CREATE INDEX ON analytics.fact_order_items (seller_key);
CREATE INDEX ON analytics.fact_order_items (purchase_date_key);
CREATE INDEX ON analytics.fact_payments (customer_key);
CREATE INDEX ON analytics.fact_reviews (customer_key);

ANALYZE analytics.dim_date, analytics.dim_customer, analytics.dim_product, analytics.dim_seller,
        analytics.fact_order_items, analytics.fact_payments, analytics.fact_reviews;
