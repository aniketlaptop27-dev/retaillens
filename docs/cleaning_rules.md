# Cleaning rules

The rules applied when building the `analytics` schema from `raw`, based on [data_profile.md](data_profile.md). Each rule is coded in `sql/03_analytics_schema.sql` and tested in `sql/checks.sql`. The raw tables are never changed.

## Rule 1: Revenue means delivered orders

**Rule:** an order counts as revenue only when `order_status = 'delivered'`. Revenue is the sum of item `price`, and freight is reported separately. Every order with items stays in the facts with its status, `is_revenue` and `is_canceled` flags, so canceled and stuck orders can still be analysed.

| Status | Orders with items | Item value (R$) | Counted as revenue |
|---|---|---|---|
| delivered | 96,478 | 13,221,498 | **Yes** |
| shipped | 1,106 | 150,727 | No |
| canceled | 461 | 95,235 | No (`is_canceled`) |
| invoiced | 312 | 61,526 | No |
| processing | 301 | 60,439 | No |
| unavailable | 6 | 2,008 | No (`is_canceled`) |
| approved | 2 | 210 | No |

**Why:** every non-delivered, non-canceled order is stuck. All 314 invoiced, 301 processing, 7 created or approved and 1,103 of 1,107 shipped orders had passed their estimated delivery date before the data ends, yet show no delivery. They are not sales in progress. Counting them as revenue would add R$273k (2.0%) the business never confirmed. Delivered-only revenue is the conservative, auditable figure.

**Exception kept:** one delivered order (`bfbd0f9bdef84302105ad712db648a6c`, 3 items) has no payment record. It stays in revenue because its items and delivery are real, and it simply has no rows in `fact_payments`.

## Rule 2: Delivery measures only where delivery is known

**Rule:** `delivery_days`, `days_vs_estimate`, `is_late` and `delivered_customer_ts` are filled only for delivered orders that have a customer delivery date. Otherwise they are NULL; no dates are invented.

- **8 delivered orders with no delivery date:** stay in revenue, but are left out of delivery KPIs (the NULL `is_late` excludes them automatically).
- **6 canceled orders that have a delivery date:** the date is ignored (set to NULL in the facts). A canceled order cannot be "on time".
- **Late:** `is_late` is true when the delivery date is after the estimated date, compared as calendar dates. On the delivery day itself it counts as on time. Result: 6,534 of 96,470 measurable orders (6.77%) were late.
- **delivery_days** = delivery date − purchase date in whole days. **promised_days** = estimated date − purchase date.
- **1,359 orders handed to the carrier before approval** are kept as-is. Those two timestamps are not used in any KPI.
- **4 items with a shipping limit date in 2020** are kept. `shipping_limit_ts` is not used in any KPI.

## Rule 3: One review per order, the latest answered

**Rule:** `fact_reviews` has exactly one row per order. When an order has several reviews (547 orders, 551 extra rows), the one with the latest `review_answer_timestamp` is kept. Ties fall back to the latest creation date, then `review_id`. `reviews_for_order` records how many there were.

**Why:** the duplicates disagree on the score in 202 of the 547 orders, so averaging them would mix an old opinion with a new one. The latest answer is the customer's final word. Dropping 551 of 99,224 rows (0.6%) moves the average score by less than 0.01.

Orders with no review (768) have no row in `fact_reviews`; they are not scored as anything.

## Rule 4: Every product gets an English category

**Rule:** `dim_product.category_name_en` is never empty.

- **Missing from the translation table:** `pc_gamer` → `pc_gamer`; `portateis_cozinha_e_preparadores_de_alimentos` → `kitchen_portables_and_food_preparers` (13 products).
- **No category in the source** (610 products): `unknown`. Kept rather than dropped, because they carry real sales.
- **Typos in the source translations fixed:** `costruction_tools_garden`, `costruction_tools_tools`, `fashio_female_clothing`, `home_confort`.
- **Display name for reports:** `category`, e.g. `health_beauty` → `Health Beauty`.

The full mapping lives in `analytics.category_map`.

## Rule 5: Customers are people, not order ids

**Rule:** `dim_customer` has one row per `customer_unique_id` (96,096 people), and every fact links to the person through `customer_key`. The customer's location is the address on their most recent order. Only 39 people ordered from more than one state, so this choice barely moves any regional figure.

## Rule 6: Analysis window for trends

**Rule:** `dim_date.in_analysis_window` marks 2017-02-01 to 2018-08-31. Monthly trend charts filter on it, because the months before and after have fewer than 1,000 orders each. Totals that are not trends (for example, revenue by category) use all data.

## Rule 7: Locations are one point per zip prefix

**Rule:** latitude and longitude come from the average of the geolocation points for each zip prefix. The 42 sampled points outside Brazil's bounding box are ignored. 269 customers and 7 sellers have no match, so their coordinates are NULL; their state and city are still known.

## What is not cleaned (on purpose)

- **Order totals:** payments differ from items + freight by more than R$1 in 249 orders, mostly instalment interest. Revenue comes from items, and payments are analysed separately, so this is not reconciled.
- **City names** are used as given (lower case, no accents). State is the reliable geography.
- **64 reviews created before their purchase date** are kept as-is. Only the score is used.
