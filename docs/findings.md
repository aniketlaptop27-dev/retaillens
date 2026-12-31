# Findings (Day 3: SQL analysis)

Each answer comes from one query in `sql/analysis/`. The full result is in the CSV of the same name in `outputs/`.

**Definitions** (from [cleaning_rules.md](cleaning_rules.md)):
- **Revenue** is item price on delivered orders only. Freight is excluded.
- **Customer** means a person (`customer_unique_id`).
- **Monthly trends** use February 2017 to August 2018.
- **Late** means delivered after the estimated date.

## 1. Monthly revenue and orders
`01_monthly_revenue`

**Revenue grew 141% year on year (R$2.99M → R$7.22M, Jan–Aug 2017 vs Jan–Aug 2018), but it has been flat since January 2018.** Every month of 2018 lands between R$0.83M and R$0.98M. The best month was November 2017 at R$988k (+52% month on month, Black Friday), followed by a 27% drop in December. Order counts move with revenue almost exactly.

## 2. Average order value
`02_average_order_value`

**R$137.04 per order (R$159.83 including freight), with no trend over time.** Monthly AOV stays between R$124 and R$148. Growth came entirely from more orders, not bigger ones. The median order is only R$80–90, so a minority of large orders lifts the average. Orders average 1.14 items.

## 3. Top 10 categories
`03_top_categories`

**The top 10 categories bring in 62.4% of revenue. The top 3 bring in 25.9%: Health & Beauty 9.3%, Watches & Gifts 8.8% and Bed, Bath & Table 7.7%.** The other 64 categories share the remaining 37.6%. Watches & Gifts makes its revenue on fewer, pricier items (R$199 per item against R$93 for Bed, Bath & Table).

## 4. Revenue by state
`04_revenue_by_state`

**São Paulo alone is 38.3% of revenue and 42.0% of orders. SP, RJ and MG together are 63.4%.** Customers in the far north and northeast place fewer orders but bigger ones. Paraíba's AOV is R$218, against R$125 in São Paulo. They also pay more freight: 22–28% on top of the order value, against 14% in SP.

## 5. Repeat customer rate
`05_repeat_customers`

**3.0% of customers placed more than one order (2,801 of 93,358). Only 2.2% actually came back on a later day.** ⚠ *Surprise:* 786 of the "repeaters" (28%) placed all their orders on the same day. Their basket was split into several orders at checkout, so they never returned. Those who did return took a median of 74 days and spent R$271 each, roughly double a one-time buyer.

## 6. Cohort retention
`06_cohort_retention`

**On average, only 0.48% of a monthly cohort buys again the next month, and no month after that reaches 0.5%.** Of the customers who first bought between February and August 2017, only 3.0% bought again in a later month within a year. No cohort stands out, so this is a business-wide pattern: Olist acquires customers but does not keep them.

## 7. RFM segments
`07_rfm_segments`

**"Lapsed big spenders" are 22.5% of customers but 42.9% of revenue.** These are one-time buyers who spent about R$110 or more (the top two spend quintiles) and haven't ordered in about 11 months. They are the largest pool of value to win back. Frequency was scored as yes/no ("came back on a later day?") rather than in quintiles, because 98% of customers bought only once.

| Segment | Customers | Revenue share |
|---|---|---|
| Lapsed big spenders | 22.5% | 42.9% |
| Recent big spenders | 15.8% | 29.6% |
| Lapsed small spenders | 36.4% | 14.4% |
| Recent small spenders | 23.1% | 9.0% |
| Loyal repeaters | 2.2% | 4.1% |

## 8. Late delivery by state and seller
`08a_late_delivery_by_state`, `08b_late_delivery_by_seller`

**6.77% of delivered orders were late. The rate ranges from 21.4% in Alagoas (AL) to 2.8% in Amazonas (AM).** ⚠ *Surprise:* Rio de Janeiro is late 12.1% of the time, 2.7× São Paulo's 4.5%, even though it sits next door and has the second-highest volume. It accounts for 1,496 late orders, the most of any state after SP.

Among the 425 sellers with at least 50 orders, the median late rate is 5.7% and the worst is 30.1%. Lateness is concentrated: **98 of 2,970 sellers (3%) produce half of all late orders** (corrected on Day 5 from 96; see BUILDLOG). The carrier leg drives it more than the seller does. Late orders spent 28 days with the carrier against 8 for on-time orders, while sellers took only 3 days longer to hand them over (6 vs 3). ⚠ *Surprise:* the late rate spiked to 12% around Black Friday 2017 and to 14–19% in February and March 2018, against 3–7% in most months.

## 9. Reviews: late vs on time
`09_reviews_late_vs_on_time`

**Late orders average 2.27 stars against 4.29 for on-time orders, and 62.4% of them score 1 or 2 (against 9.3%).** Even 1–3 days late drops the average to 3.29. From 8 days late onward, scores are as bad as for orders that never arrived (1.7 stars). Arriving early earns almost nothing extra: 4.32 for 15+ days early against 4.19 for 0–7 days early.

## 10. Payment mix
`10_payment_mix`

**Credit card pays for 77.0% of orders and 78.5% of value, with an average of 3.5 instalments.** Two-thirds of card payments are split into instalments, and 16% into 7 or more. Boleto (bank slip) is next with 19.9% of orders, then voucher (3.8%, mostly alongside a card) and debit card (1.5%).

## What this points to (for Day 5)

- **Retention is the biggest gap.** 2.2% real repeat rate, and 43% of revenue sits with big spenders who haven't returned.
- **Delivery reliability protects reviews.** A few days late costs a full star. The problem is concentrated in a few states (northeast, RJ), a few sellers, and two peak periods.
- **Growth has stalled in 2018.** AOV is flat, so the next gain has to come from repeat purchases or larger baskets.
