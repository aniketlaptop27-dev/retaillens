# Analytics model (star schema)

Built by `sql/03_analytics_schema.sql` into the `analytics` schema. The rules behind it are in [cleaning_rules.md](cleaning_rules.md), and `sql/checks.sql` tests them.

```mermaid
erDiagram
    dim_date ||--o{ fact_order_items : "purchase / delivered / estimated"
    dim_customer ||--o{ fact_order_items : buys
    dim_product ||--o{ fact_order_items : "sold as"
    dim_seller ||--o{ fact_order_items : sells
    dim_customer ||--o{ fact_payments : pays
    dim_date ||--o{ fact_payments : "purchase date"
    dim_customer ||--o{ fact_reviews : reviews
    dim_date ||--o{ fact_reviews : "review / purchase date"

    fact_order_items {
        char order_id PK
        int order_item_id PK
        int customer_key FK
        int product_key FK
        int seller_key FK
        int purchase_date_key FK
        int delivered_date_key FK "NULL if not delivered"
        int estimated_date_key FK
        text order_status
        bool is_revenue "delivered only"
        bool is_canceled
        bool is_first_item_in_order "for counting orders"
        numeric price
        numeric freight_value
        numeric item_total
        int delivery_days
        int promised_days
        int days_vs_estimate
        bool is_late
        bool is_interstate
        int months_since_first_order "cohort position (Day 4)"
        bool is_returning_purchase "bought on an earlier day (Day 4)"
    }
    fact_payments {
        char order_id PK
        int payment_sequential PK
        int customer_key FK
        int purchase_date_key FK
        text order_status
        bool is_revenue
        text payment_type
        int installments
        numeric payment_value
    }
    fact_reviews {
        char order_id PK "one review per order"
        char review_id
        int customer_key FK
        int purchase_date_key FK
        int review_date_key FK
        smallint review_score
        bool is_negative
        bool has_comment
        numeric answer_hours
        int delivery_days
        bool is_late
        text delivery_band "e.g. Late: 4-7 days (Day 4)"
    }
    dim_customer {
        int customer_key PK
        char customer_unique_id UK "one row per person"
        text city
        char state
        float lat
        float lng
        date first_order_date
        int orders_placed
        bool is_repeat_customer
        text state_name "Day 4"
        float state_lat "state map point (Day 4)"
        text cohort "first delivered month (Day 4)"
        int purchase_days "Day 4"
        text rfm_segment "Day 4"
    }
    dim_product {
        int product_key PK
        char product_id UK
        text category_name_en "never null"
        text category "display name"
        int weight_g
        int volume_cm3
        int photos_qty
    }
    dim_seller {
        int seller_key PK
        char seller_id UK
        text city
        char state
        float lat
        float lng
    }
    dim_date {
        int date_key PK "yyyymmdd"
        date date
        int year
        int quarter
        int month
        text month_name
        text year_month
        int weekday "1 = Monday"
        text weekday_name
        bool is_weekend
        bool in_analysis_window "2017-02 to 2018-08"
    }
```

## Tables

| Table | Grain | Rows |
|---|---|---|
| `fact_order_items` | one item in an order | 112,650 |
| `fact_payments` | one payment method used on an order | 103,886 |
| `fact_reviews` | one order's review (the latest, if duplicated) | 98,673 |
| `dim_customer` | one person (`customer_unique_id`) | 96,096 |
| `dim_product` | one product | 32,951 |
| `dim_seller` | one seller | 3,095 |
| `dim_date` | one day, 2016-01-01 to 2018-12-31 | 1,096 |

## How to use it

- **Revenue** = `SUM(price) WHERE is_revenue`. Freight is reported separately.
- **Orders** = `COUNT(*) WHERE is_first_item_in_order` (or a distinct count of `order_id`). Never count fact rows as orders.
- **Late rate** = late orders ÷ orders where `is_late IS NOT NULL`, on first items only.
- **Monthly trends:** filter `dim_date.in_analysis_window`.
- `dim_date` has three relationships to `fact_order_items`. In Power BI, purchase date is the active one, and the others are used with `USERELATIONSHIP`.
- Orders with no items (775, nearly all canceled or unavailable) are not in `fact_order_items`. They still appear in `fact_payments` and `fact_reviews` if they have rows there.
- `analytics.category_map`, `analytics.zip_location` and `analytics.state_names` are helper tables used to build the dimensions. Do not import them into Power BI.

## Columns added for Power BI (Day 4)

Computed once in SQL so the report and the Day 3 queries read the same values. Q7 (RFM) and Q9 (reviews) now use them, and their CSVs did not change.

| Table | Columns | Used for |
|---|---|---|
| `dim_customer` | `state_name`, `region`, `state_lat`, `state_lng` | the state map (exact points, no geocoding) |
| `dim_customer` | `delivered_orders`, `purchase_days`, `lifetime_revenue`, `cohort_month`, `cohort` | customer value and cohort rows |
| `dim_customer` | `recency_days`, `r_score`, `m_score`, `rfm_segment`, `rfm_segment_sort` | RFM segments |
| `fact_order_items` | `months_since_first_order`, `is_returning_purchase` | cohort matrix columns, returning-customer trend |
| `fact_reviews` | `delivery_band`, `delivery_band_sort` | review score by delivery outcome |

The Power BI measures are in `powerbi/measures.dax`, and the build steps are in `powerbi/BUILD_GUIDE.md`.
