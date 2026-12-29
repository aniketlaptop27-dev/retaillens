# Data dictionary: raw Olist tables

The Olist dataset is a real, anonymised sample of about 100,000 orders placed on Olist, a Brazilian marketplace that connects small sellers to large online stores, between September 2016 and October 2018. Money is in Brazilian reais (R$). Timestamps are local Brazilian time with no time zone.

Every table lives in the `raw` schema and keeps the source column names, including the dataset's own misspelling `lenght`. Cleaning and renaming happen on Day 2. Row counts and data quality are in [data_profile.md](data_profile.md).

## How the tables connect

```
customers ──< orders ──< order_items >── products >·· product_category_name_translation
                  │            │
                  │            └──────>── sellers
                  ├──< order_payments
                  └──< order_reviews

customers.zip / sellers.zip ··> geolocation.zip   (many points per zip, no FK)
```

`──<` = one-to-many with a foreign key. `··>` = a lookup with no foreign key, because not every value has a match.

**The one thing to remember:** `customer_id` is created fresh for every order, so it is effectively an order-level id. The real person is `customer_unique_id`. Count customers, repeat buyers and lifetime value with `customer_unique_id`.

---

## raw.orders: one row per order (99,441)

The centre of the model. Every other order-level table joins on `order_id`.

| Column | Meaning |
|---|---|
| `order_id` (PK) | Unique order id. |
| `customer_id` (FK → customers) | The order-level customer id (see the note above). |
| `order_status` | Where the order ended up: `delivered` (97%), `shipped`, `canceled`, `unavailable`, `invoiced`, `processing`, `created`, `approved`. |
| `order_purchase_timestamp` | When the customer placed the order. **The date to use for revenue and trends.** |
| `order_approved_at` | When the payment was approved. Empty for 160 orders. |
| `order_delivered_carrier_date` | When the seller handed the parcel to the carrier. |
| `order_delivered_customer_date` | When the customer received it. Empty for orders not delivered. |
| `order_estimated_delivery_date` | The delivery date promised to the customer at purchase. Compare it with the actual delivery date to measure late deliveries. |

## raw.order_items: one row per item in an order (112,650)

Revenue comes from here. An order with 3 units of a product has 3 rows.

| Column | Meaning |
|---|---|
| `order_id` (FK → orders) | The order. |
| `order_item_id` | Item number inside the order: 1, 2, 3 … (up to 21). With `order_id` it forms the PK. |
| `product_id` (FK → products) | What was sold. |
| `seller_id` (FK → sellers) | Who sold it. One order can have items from several sellers. |
| `shipping_limit_date` | Deadline for the seller to hand the item to the carrier. |
| `price` | Item price in R$, without freight (R$0.85 to R$6,735). |
| `freight_value` | Shipping charged for this item in R$. If an order has several items, the order's freight is split across them. |

**Gross merchandise value (GMV)** of an order = sum of `price`; what the customer paid ≈ sum of `price + freight_value`.

## raw.order_payments: one row per payment method used (103,886)

| Column | Meaning |
|---|---|
| `order_id` (FK → orders) | The order. |
| `payment_sequential` | 1 for the first payment method, 2 for the second, and so on. A customer can split an order, e.g. a voucher plus a credit card. With `order_id` it forms the PK. |
| `payment_type` | `credit_card`, `boleto` (a Brazilian bank slip paid in cash or online), `voucher`, `debit_card`, or `not_defined` (3 rows, all R$0). |
| `payment_installments` | Number of monthly instalments chosen (1 to 24). Common for credit cards in Brazil. |
| `payment_value` | Amount paid with this method in R$. |

## raw.order_reviews: one row per review and order pair (99,224)

Customers get a satisfaction survey after delivery (or after the estimated date).

| Column | Meaning |
|---|---|
| `review_id` | Review id. **Not unique on its own:** 814 rows reuse a review_id across orders. |
| `order_id` (FK → orders) | The order reviewed. 551 extra rows give an order a second review. PK is (`review_id`, `order_id`). |
| `review_score` | 1 (worst) to 5 (best). The main satisfaction measure. |
| `review_comment_title` | Optional title, in Portuguese. Empty for 88% of reviews. |
| `review_comment_message` | Optional comment, in Portuguese. Empty for 59%. |
| `review_creation_date` | When the survey was sent to the customer. |
| `review_answer_timestamp` | When the customer answered it. |

## raw.customers: one row per customer_id (99,441)

| Column | Meaning |
|---|---|
| `customer_id` (PK) | Order-level customer id; joins to `orders.customer_id`. |
| `customer_unique_id` | The real person. 96,096 people; 3% placed more than one order. |
| `customer_zip_code_prefix` | First 5 digits of the delivery postcode, stored as text to keep leading zeros. |
| `customer_city` | City name, lower case without accents. |
| `customer_state` | Two-letter Brazilian state code (27 states, e.g. `SP` São Paulo, `RJ` Rio de Janeiro). |

## raw.sellers: one row per seller (3,095)

| Column | Meaning |
|---|---|
| `seller_id` (PK) | Seller id; joins to `order_items.seller_id`. |
| `seller_zip_code_prefix` | First 5 digits of the seller's postcode. |
| `seller_city` | Seller's city. |
| `seller_state` | Seller's state (23 states). Comparing it with the customer's state shows interstate shipping. |

## raw.products: one row per product (32,951)

| Column | Meaning |
|---|---|
| `product_id` (PK) | Product id; joins to `order_items.product_id`. |
| `product_category_name` | Category in Portuguese (73 categories). Empty for 610 products. Translate with the table below. |
| `product_name_lenght` | Number of characters in the product name (source spelling). |
| `product_description_lenght` | Number of characters in the description. |
| `product_photos_qty` | Number of photos in the listing. |
| `product_weight_g` | Weight in grams. |
| `product_length_cm`, `product_height_cm`, `product_width_cm` | Package dimensions in centimetres. Size and weight drive freight cost. |

Product names and descriptions themselves are not in the dataset, only their lengths.

## raw.product_category_name_translation: one row per category (71)

| Column | Meaning |
|---|---|
| `product_category_name` (PK) | Category name in Portuguese, as used in `products`. |
| `product_category_name_english` | English name, e.g. `beleza_saude` → `health_beauty`. Two categories in `products` (`pc_gamer`, `portateis_cozinha_e_preparadores_de_alimentos`) are missing here; Day 2 adds them. |

## raw.geolocation: sampled coordinates per zip prefix (1,000,163)

| Column | Meaning |
|---|---|
| `geolocation_id` (PK) | Surrogate key added by us; the source has no key. |
| `geolocation_zip_code_prefix` | 5-digit postcode prefix. 19,015 distinct prefixes, each with many sampled points. |
| `geolocation_lat`, `geolocation_lng` | Latitude and longitude of one sampled address. |
| `geolocation_city`, `geolocation_state` | City and state for that point. |

Use it only for maps. It needs one point per zip prefix first (Day 2), and 157 customer prefixes and 7 seller prefixes have no match at all.
