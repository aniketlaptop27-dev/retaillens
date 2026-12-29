-- RetailLens: raw layer
-- One table per Olist CSV, loaded as-is (source column names kept, including the
-- dataset's own spelling "lenght"). Cleaning and renaming happen on Day 2.
--
-- Keys:
--   * Primary keys only where the data is unique (checked in docs/data_profile.md).
--   * Foreign keys only where every child row has a parent in the data.
--   * No FK from products to the category translation table: two categories in
--     products have no translation row. No FK from zip codes to geolocation:
--     geolocation has many rows per zip prefix, and some zips are missing from it.
--
-- Safe to run again: it drops and recreates the whole raw schema.

DROP SCHEMA IF EXISTS raw CASCADE;
CREATE SCHEMA raw;

-- olist_customers_dataset.csv
-- customer_id is per order; customer_unique_id identifies the real person.
CREATE TABLE raw.customers (
    customer_id               char(32)     PRIMARY KEY,
    customer_unique_id        char(32)     NOT NULL,
    customer_zip_code_prefix  varchar(5)   NOT NULL,  -- text: keeps leading zeros
    customer_city             text         NOT NULL,
    customer_state            char(2)      NOT NULL
);

-- olist_geolocation_dataset.csv
-- Many rows per zip prefix (one per sampled address), so a surrogate key.
CREATE TABLE raw.geolocation (
    geolocation_id               bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    geolocation_zip_code_prefix  varchar(5)        NOT NULL,
    geolocation_lat              double precision  NOT NULL,
    geolocation_lng              double precision  NOT NULL,
    geolocation_city             text              NOT NULL,
    geolocation_state            char(2)           NOT NULL
);

-- olist_sellers_dataset.csv
CREATE TABLE raw.sellers (
    seller_id               char(32)    PRIMARY KEY,
    seller_zip_code_prefix  varchar(5)  NOT NULL,
    seller_city             text        NOT NULL,
    seller_state            char(2)     NOT NULL
);

-- product_category_name_translation.csv
CREATE TABLE raw.product_category_name_translation (
    product_category_name          text  PRIMARY KEY,
    product_category_name_english  text  NOT NULL
);

-- olist_products_dataset.csv (source spelling "lenght" kept on purpose)
CREATE TABLE raw.products (
    product_id                  char(32)  PRIMARY KEY,
    product_category_name       text,
    product_name_lenght         integer,
    product_description_lenght  integer,
    product_photos_qty          integer,
    product_weight_g            integer,
    product_length_cm           integer,
    product_height_cm           integer,
    product_width_cm            integer
);

-- olist_orders_dataset.csv
CREATE TABLE raw.orders (
    order_id                       char(32)   PRIMARY KEY,
    customer_id                    char(32)   NOT NULL REFERENCES raw.customers (customer_id),
    order_status                   text       NOT NULL,
    order_purchase_timestamp       timestamp  NOT NULL,
    order_approved_at              timestamp,
    order_delivered_carrier_date   timestamp,
    order_delivered_customer_date  timestamp,
    order_estimated_delivery_date  timestamp  NOT NULL
);

-- olist_order_items_dataset.csv: one row per item in an order
CREATE TABLE raw.order_items (
    order_id             char(32)       NOT NULL REFERENCES raw.orders (order_id),
    order_item_id        integer        NOT NULL,
    product_id           char(32)       NOT NULL REFERENCES raw.products (product_id),
    seller_id            char(32)       NOT NULL REFERENCES raw.sellers (seller_id),
    shipping_limit_date  timestamp      NOT NULL,
    price                numeric(10,2)  NOT NULL,
    freight_value        numeric(10,2)  NOT NULL,
    PRIMARY KEY (order_id, order_item_id)
);

-- olist_order_payments_dataset.csv: one row per payment method used on an order
CREATE TABLE raw.order_payments (
    order_id              char(32)       NOT NULL REFERENCES raw.orders (order_id),
    payment_sequential    integer        NOT NULL,
    payment_type          text           NOT NULL,
    payment_installments  integer        NOT NULL,
    payment_value         numeric(10,2)  NOT NULL,
    PRIMARY KEY (order_id, payment_sequential)
);

-- olist_order_reviews_dataset.csv
-- review_id alone is not unique (the same review can cover several orders),
-- so the key is the pair.
CREATE TABLE raw.order_reviews (
    review_id                char(32)   NOT NULL,
    order_id                 char(32)   NOT NULL REFERENCES raw.orders (order_id),
    review_score             smallint   NOT NULL CHECK (review_score BETWEEN 1 AND 5),
    review_comment_title     text,
    review_comment_message   text,
    review_creation_date     timestamp  NOT NULL,
    review_answer_timestamp  timestamp  NOT NULL,
    PRIMARY KEY (review_id, order_id)
);

-- Indexes on FK columns used in joins (Postgres does not create these itself)
CREATE INDEX ON raw.orders (customer_id);
CREATE INDEX ON raw.order_items (product_id);
CREATE INDEX ON raw.order_items (seller_id);
CREATE INDEX ON raw.order_reviews (order_id);
CREATE INDEX ON raw.geolocation (geolocation_zip_code_prefix);
CREATE INDEX ON raw.customers (customer_unique_id);
