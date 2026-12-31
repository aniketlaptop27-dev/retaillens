# Recommendations

Five actions for the Olist marketplace, ordered by how much they move the numbers.

**Where the numbers come from:**
- **Evidence:** taken from `outputs/12_recommendation_evidence.csv` (query `sql/analysis/12_recommendation_evidence.sql`) or the Day 3 outputs named next to each one.
- **Expected impact:** an estimate under the assumption stated each time. These are not forecasts.
- **Time span:** the data covers Sep 2016 to Aug 2018, so "per period" means those two years.

| # | Recommendation | Evidence | Expected impact |
|---|---|---|---|
| 1 | Fix the carrier leg in Rio de Janeiro, Bahia and Ceará | late 12.1–13.7% vs 6.77% nationally; late orders score 2.02 points lower | ~924 fewer late orders; review score in those states 3.96 → ~4.07 |
| 2 | Book delivery capacity before peak months | 13.5% late in 4 peak months vs 4.3% in the rest; 55% of all late orders | ~1,200 fewer late orders if the excess is halved |
| 3 | Put 30 chronically late sellers on a delivery standard | 16.4% late on 3,387 orders, 2.4× the national rate | ~328 fewer late orders |
| 4 | Win back lapsed big spenders | 21,047 customers hold 42.9% of revenue and haven't bought in ~11 months | ~R$283k if 5% buy once more |
| 5 | Ask for the second purchase before day 74 | only 2.16% of customers ever return; median return takes 74 days | ~R$128k per +1 point of repeat rate |

---

## 1. Fix the carrier leg in Rio de Janeiro, Bahia and Ceará

**Evidence**
- Among states with 1,000+ delivered orders, Ceará (13.7%), Bahia (12.2%) and Rio de Janeiro (12.1%) have the highest late rates. Each is roughly twice the national 6.77%.
- Together they account for 2,068 late orders out of 16,886 (`08a_late_delivery_by_state`).
- A late order scores **2.02 points lower** on average: 2.27 against 4.29 (`09_reviews_late_vs_on_time`).
- The delay sits with the carrier, not the seller. Late orders spend 28 days with the carrier against 8 for on-time orders (findings Q8).
- Alagoas, Maranhão and Sergipe have even higher rates (15–21%), but only 1,453 orders between them. They are worth watching, but they are not where the volume is.

**Action:** review carrier performance on routes into RJ, BA and CE. Move volume to the carriers with better on-time rates on those routes. Until delivery improves, widen the estimated delivery date there, so promises match reality.

**Expected impact:** if the three states reach the national late rate, there are **~924 fewer late orders** over a period like this one. The average review score in those states rises from **3.96 to ~4.07**, assuming the avoided late orders score like on-time ones.

**How to measure:** track the monthly late delivery rate for RJ, BA and CE on the Operations page; the target is 6.8% or lower. Track the average review score in those states as the outcome. If carriers change on only some routes, compare those routes with the unchanged ones.

## 2. Book delivery capacity before peak months

**Evidence**
- In four months the late rate was **13.5%**: November and December 2017 (Black Friday and Christmas), and February and March 2018. In the other 15 months of the analysis window it was **4.3%**.
- Those four months hold **54.8% of all late orders**: 2,447 more late orders than the normal rate would give.
- The data doesn't explain the February–March 2018 spike. A carrier strike or a capacity problem are possible causes, and the first step is to ask the logistics team what happened.

**Action:**
- Agree extra carrier capacity before November.
- Pad the estimated delivery date during peaks, rather than promising normal speed.
- Watch the late rate weekly during peak, not monthly.

**Expected impact:** halving the peak excess means **~1,200 fewer late orders** per period like this one. Since a late order costs about 2 review points, that's roughly 2,400 review points recovered.

**How to measure:** compare the weekly late rate in the next peak period with this baseline (13.5%). Also track the share of late orders that fall in peak months; the target is well below 55%.

## 3. Put 30 chronically late sellers on a delivery standard

**Evidence**
- **30 sellers** with 50+ orders are late on at least twice the national rate. Together they are late **16.4%** of the time, on 3,387 orders (557 late, 8.5% of all late orders).
- On late orders, sellers take 6 days to hand over to the carrier against 3 days on time. The handoff is the part a seller controls.
- Lateness is concentrated across sellers in general: **98 of 2,970 sellers produce half of all late orders**. Many of those are simply busy, though (8.1% late against 5.7% for the rest), so the 30 above are the better target (`08b_late_delivery_by_seller`).

**Action:** give each seller a monthly scorecard showing late rate and handoff days. Set a standard: hand over within 3 days, and stay below twice the national late rate. Warn sellers who miss it, then lower their search ranking if they keep missing.

**Expected impact:** if the 30 sellers reach the national rate, there are **~328 fewer late orders** per period, and fewer 1–2 star reviews attached to their listings.

**How to measure:** track each flagged seller's late rate and average handoff days month by month, against their own baseline. Check that the seller table on the Operations page gets shorter at the top.

## 4. Win back lapsed big spenders

**Evidence:** **21,047 customers (22.5%)** made one purchase (on a single day) worth about R$110 or more and haven't bought in about 11 months. They hold **42.9% of all revenue (R$5.67M)**, averaging **R$269** each (`07_rfm_segments`). They are the biggest pool of value the business is not using.

**Action:**
- Run a win-back campaign aimed at the categories these customers bought from: email, plus a time-limited voucher.
- Hold out a random 10% who get nothing, to measure the real effect.
- Start with customers whose first order arrived on time. Customers who got a late order score it 2.27 on average, so they are less likely to respond.

**Expected impact:** if **5%** of them buy once more at their average spend, that brings in **~R$283k**, about 2% of total revenue for the period.

**How to measure:** the reactivation rate (share who order within 90 days) in the campaign group against the holdout, and incremental revenue per customer contacted against the voucher cost.

## 5. Ask for the second purchase before day 74

**Evidence**
- Only **2.16%** of customers ever buy again on a later day (`05_repeat_customers`).
- No monthly cohort ever brings back more than 0.72% of its customers in any one month (`06_cohort_retention`).
- Those who do return take a median of **74 days**.

**Action:** set up a post-delivery journey: a thank-you message, a review request, then a relevant offer at around day 30–60, before the typical return window closes. Only start it once the order has arrived. Asking someone to buy again while their order is late works against you, which is another reason recommendations 1–3 come first.

**Expected impact:** each **+1 point** of repeat rate is **~934 more returning customers**. At one extra order each, at the average order value of R$137, that's about **R$128k** per period.

**How to measure:** the 90-day repeat rate, against a control group that doesn't get the journey. Then watch month-1 to month-3 retention in the cohort matrix on the Customers page.

---

## Caveats

- **These are correlations, not experiments.** Late delivery and low scores go together strongly, but the estimates assume that fixing lateness recovers the score gap. Each action above includes a control group or baseline, so the real effect can be measured.
- **The data ends in August 2018 and is Brazilian.** The patterns (peak strain, regional carrier gaps, low retention) are common in marketplaces. The exact numbers should be re-checked on current data before setting targets.
- **Impact estimates overlap.** Recommendations 1, 2 and 3 can hit the same late orders (a late order in RJ in November from a flagged seller), so don't add their impacts together.
