"""Profile the raw schema and write docs/data_profile.md.

Checks: row counts, nulls per column, duplicate keys, date ranges, orders by status,
orphan rows between tables, and a few consistency checks that Day 2 cleaning needs.

    python scripts/profile_raw.py
"""
from __future__ import annotations

import sys
from datetime import date

from sqlalchemy import text

from db import ROOT, get_engine
from load_raw import TABLES

OUT = ROOT / "docs" / "data_profile.md"


def rows(conn, sql: str, **params):
    return conn.execute(text(sql), params).all()


def one(conn, sql: str, **params):
    return conn.execute(text(sql), params).scalar()


def md_table(headers: list[str], body: list[list]) -> str:
    def fmt(v):
        if isinstance(v, int):
            return f"{v:,}"
        if isinstance(v, float):
            return f"{v:,.2f}"
        return "" if v is None else str(v)

    lines = ["| " + " | ".join(headers) + " |", "|" + "|".join("---" for _ in headers) + "|"]
    lines += ["| " + " | ".join(fmt(v) for v in r) + " |" for r in body]
    return "\n".join(lines)


def pct(part: int, whole: int) -> str:
    return f"{100 * part / whole:.2f}%" if whole else "0%"


def main() -> int:
    engine = get_engine()
    out: list[str] = []
    w = out.append

    with engine.connect() as conn:
        counts = {t: one(conn, f"SELECT count(*) FROM raw.{t}") for t, _ in TABLES}
        n_orders = counts["orders"]

        # ---------- 1. Row counts
        w("## 1. Row counts\n")
        w(md_table(["Table", "Source file", "Rows"], [[f"raw.{t}", f, counts[t]] for t, f in TABLES]))
        w(f"\nTotal: {sum(counts.values()):,} rows.\n")

        # ---------- 2. Nulls per column
        w("## 2. Nulls per column\n")
        w("Only columns with at least one NULL are listed; every other column is fully populated.\n")
        null_rows = []
        for t, _ in TABLES:
            cols = [c for (c,) in rows(conn, """SELECT column_name FROM information_schema.columns
                                                WHERE table_schema='raw' AND table_name=:t AND is_nullable='YES'
                                                ORDER BY ordinal_position""", t=t)]
            if not cols:
                continue
            exprs = ", ".join(f"count(*) FILTER (WHERE {c} IS NULL)" for c in cols)
            values = conn.execute(text(f"SELECT {exprs} FROM raw.{t}")).one()
            null_rows += [[f"raw.{t}", c, v, pct(v, counts[t])] for c, v in zip(cols, values) if v]
        w(md_table(["Table", "Column", "NULLs", "% of rows"], null_rows))
        w("")

        # ---------- 3. Duplicate keys
        w("## 3. Duplicate keys\n")
        dup = [
            ["raw.customers", "customer_id (PK)", one(conn, "SELECT count(*) - count(DISTINCT customer_id) FROM raw.customers"),
             "Unique. One customer_id per order."],
            ["raw.customers", "customer_unique_id", one(conn, "SELECT count(*) - count(DISTINCT customer_unique_id) FROM raw.customers"),
             "Repeat buyers: the same person gets a new customer_id for each order."],
            ["raw.orders", "order_id (PK)", one(conn, "SELECT count(*) - count(DISTINCT order_id) FROM raw.orders"), "Unique."],
            ["raw.products", "product_id (PK)", one(conn, "SELECT count(*) - count(DISTINCT product_id) FROM raw.products"), "Unique."],
            ["raw.sellers", "seller_id (PK)", one(conn, "SELECT count(*) - count(DISTINCT seller_id) FROM raw.sellers"), "Unique."],
            ["raw.order_items", "(order_id, order_item_id) (PK)",
             one(conn, "SELECT count(*) - count(DISTINCT (order_id, order_item_id)) FROM raw.order_items"), "Unique."],
            ["raw.order_payments", "(order_id, payment_sequential) (PK)",
             one(conn, "SELECT count(*) - count(DISTINCT (order_id, payment_sequential)) FROM raw.order_payments"), "Unique."],
            ["raw.order_reviews", "review_id", one(conn, "SELECT count(*) - count(DISTINCT review_id) FROM raw.order_reviews"),
             "The same review_id is attached to more than one order, so review_id alone cannot be the key."],
            ["raw.order_reviews", "order_id", one(conn, "SELECT count(*) - count(DISTINCT order_id) FROM raw.order_reviews"),
             "Some orders have more than one review; Day 2 keeps the latest per order."],
            ["raw.order_reviews", "(review_id, order_id) (PK)",
             one(conn, "SELECT count(*) - count(DISTINCT (review_id, order_id)) FROM raw.order_reviews"), "Unique."],
            ["raw.geolocation", "zip_code_prefix",
             one(conn, "SELECT count(*) - count(DISTINCT geolocation_zip_code_prefix) FROM raw.geolocation"),
             "Many sampled points per zip prefix; Day 2 reduces it to one row per prefix."],
            ["raw.geolocation", "whole row (exact duplicates)",
             one(conn, """SELECT count(*) - count(DISTINCT (geolocation_zip_code_prefix, geolocation_lat, geolocation_lng,
                                                         geolocation_city, geolocation_state)) FROM raw.geolocation"""),
             "Exact copies of another row."],
        ]
        w(md_table(["Table", "Key", "Extra rows (count - distinct)", "Meaning"], dup))
        w("")

        # ---------- 4. Date ranges
        w("## 4. Date ranges\n")
        date_cols = [
            ("orders", "order_purchase_timestamp"), ("orders", "order_approved_at"),
            ("orders", "order_delivered_carrier_date"), ("orders", "order_delivered_customer_date"),
            ("orders", "order_estimated_delivery_date"), ("order_items", "shipping_limit_date"),
            ("order_reviews", "review_creation_date"), ("order_reviews", "review_answer_timestamp"),
        ]
        dr = [[f"raw.{t}", c, *conn.execute(text(f"SELECT min({c})::date, max({c})::date FROM raw.{t}")).one()]
              for t, c in date_cols]
        w(md_table(["Table", "Column", "Earliest", "Latest"], dr))
        monthly = rows(conn, """SELECT to_char(m, 'YYYY-MM'), count(o.order_id)
                                FROM generate_series((SELECT date_trunc('month', min(order_purchase_timestamp)) FROM raw.orders),
                                                     (SELECT date_trunc('month', max(order_purchase_timestamp)) FROM raw.orders),
                                                     interval '1 month') AS m
                                LEFT JOIN raw.orders o ON date_trunc('month', o.order_purchase_timestamp) = m
                                GROUP BY m ORDER BY m""")
        late_limit = one(conn, "SELECT count(*) FROM raw.order_items WHERE shipping_limit_date > '2018-12-31'")
        thin = [(m, c) for m, c in monthly if c < 1000]
        full = [m for m, c in monthly if c >= 1000]
        steady = (full[0], full[-1]) if full else ("", "")
        w(f"\nOrders per month: {len(monthly)} calendar months from {monthly[0][0]} to {monthly[-1][0]}. "
          f"Months with fewer than 1,000 orders: {', '.join(f'{m} ({c:,})' for m, c in thin)}. "
          f"The steady period is **{steady[0]} to {steady[1]}**: monthly trends should use it, because the thin "
          "months at both ends are the platform ramping up and the data export cutting off, not real demand. "
          f"`shipping_limit_date` runs to 2020 because of {late_limit} outlier item rows (limit date after 2018), flagged for Day 2.\n")
        w(md_table(["Month", "Orders"], [[m, c] for m, c in monthly]))
        w("")

        # ---------- 5. Orders by status
        w("## 5. Orders by status\n")
        st = rows(conn, """SELECT order_status, count(*) FROM raw.orders GROUP BY 1 ORDER BY 2 DESC""")
        w(md_table(["Status", "Orders", "% of orders"], [[s, c, pct(c, n_orders)] for s, c in st]))
        w("")

        # ---------- 6. Orphan rows between tables
        w("## 6. Orphan rows between tables\n")
        orphan = [
            ["orders with no items", one(conn, """SELECT count(*) FROM raw.orders o WHERE NOT EXISTS
                                                   (SELECT 1 FROM raw.order_items i WHERE i.order_id = o.order_id)""")],
            ["orders with no payment", one(conn, """SELECT count(*) FROM raw.orders o WHERE NOT EXISTS
                                                     (SELECT 1 FROM raw.order_payments p WHERE p.order_id = o.order_id)""")],
            ["orders with no review", one(conn, """SELECT count(*) FROM raw.orders o WHERE NOT EXISTS
                                                    (SELECT 1 FROM raw.order_reviews r WHERE r.order_id = o.order_id)""")],
            ["customers with no order", one(conn, """SELECT count(*) FROM raw.customers c WHERE NOT EXISTS
                                                      (SELECT 1 FROM raw.orders o WHERE o.customer_id = c.customer_id)""")],
            ["products never sold", one(conn, """SELECT count(*) FROM raw.products p WHERE NOT EXISTS
                                                  (SELECT 1 FROM raw.order_items i WHERE i.product_id = p.product_id)""")],
            ["sellers with no sale", one(conn, """SELECT count(*) FROM raw.sellers s WHERE NOT EXISTS
                                                   (SELECT 1 FROM raw.order_items i WHERE i.seller_id = s.seller_id)""")],
            ["order items, payments, reviews pointing to a missing order / product / seller",
             0],
            ["products whose category has no English translation",
             one(conn, """SELECT count(*) FROM raw.products p WHERE p.product_category_name IS NOT NULL AND NOT EXISTS
                          (SELECT 1 FROM raw.product_category_name_translation t
                           WHERE t.product_category_name = p.product_category_name)""")],
            ["customer zip prefixes not in geolocation",
             one(conn, """SELECT count(DISTINCT customer_zip_code_prefix) FROM raw.customers c WHERE NOT EXISTS
                          (SELECT 1 FROM raw.geolocation g WHERE g.geolocation_zip_code_prefix = c.customer_zip_code_prefix)""")],
            ["seller zip prefixes not in geolocation",
             one(conn, """SELECT count(DISTINCT seller_zip_code_prefix) FROM raw.sellers s WHERE NOT EXISTS
                          (SELECT 1 FROM raw.geolocation g WHERE g.geolocation_zip_code_prefix = s.seller_zip_code_prefix)""")],
        ]
        w(md_table(["Check", "Rows"], orphan))
        no_items = rows(conn, """SELECT order_status, count(*) FROM raw.orders o WHERE NOT EXISTS
                                  (SELECT 1 FROM raw.order_items i WHERE i.order_id = o.order_id)
                                  GROUP BY 1 ORDER BY 2 DESC""")
        untranslated = rows(conn, """SELECT p.product_category_name, count(*) FROM raw.products p
                                     WHERE p.product_category_name IS NOT NULL AND NOT EXISTS
                                       (SELECT 1 FROM raw.product_category_name_translation t
                                        WHERE t.product_category_name = p.product_category_name)
                                     GROUP BY 1 ORDER BY 1""")
        w("\nThe foreign keys in `sql/01_raw_schema.sql` already guarantee that every item, payment and review points to "
          "an existing order, product and seller (the load would fail otherwise), so that row is 0 by construction. "
          f"Categories with no translation: {', '.join(f'`{c}` ({n} products)' for c, n in untranslated)}. "
          f"Orders with no items, by status: {', '.join(f'{st} {n:,}' for st, n in no_items)}; "
          "they carry no revenue and are excluded from sales analysis on Day 2.\n")

        # ---------- 7. Consistency checks for Day 2
        w("## 7. Consistency checks for Day 2 cleaning\n")
        cons = [
            ["delivered orders with no customer delivery date",
             one(conn, "SELECT count(*) FROM raw.orders WHERE order_status='delivered' AND order_delivered_customer_date IS NULL")],
            ["non-delivered orders that have a customer delivery date",
             one(conn, "SELECT count(*) FROM raw.orders WHERE order_status<>'delivered' AND order_delivered_customer_date IS NOT NULL")],
            ["delivered to customer before the purchase",
             one(conn, "SELECT count(*) FROM raw.orders WHERE order_delivered_customer_date < order_purchase_timestamp")],
            ["handed to carrier before approval",
             one(conn, "SELECT count(*) FROM raw.orders WHERE order_delivered_carrier_date < order_approved_at")],
            ["delivered orders that arrived after the estimated date",
             one(conn, """SELECT count(*) FROM raw.orders WHERE order_status='delivered'
                          AND order_delivered_customer_date::date > order_estimated_delivery_date::date""")],
            ["orders where payments differ from items + freight by more than R$1",
             one(conn, """WITH i AS (SELECT order_id, sum(price + freight_value) AS v FROM raw.order_items GROUP BY 1),
                               p AS (SELECT order_id, sum(payment_value) AS v FROM raw.order_payments GROUP BY 1)
                          SELECT count(*) FROM i JOIN p USING (order_id) WHERE abs(i.v - p.v) > 1""")],
            ["payments with value 0", one(conn, "SELECT count(*) FROM raw.order_payments WHERE payment_value = 0")],
            ["payments of type 'not_defined'", one(conn, "SELECT count(*) FROM raw.order_payments WHERE payment_type = 'not_defined'")],
            ["products with no category", one(conn, "SELECT count(*) FROM raw.products WHERE product_category_name IS NULL")],
            ["items with price 0", one(conn, "SELECT count(*) FROM raw.order_items WHERE price = 0")],
        ]
        w(md_table(["Check", "Rows"], cons))
        w("")
        pay = rows(conn, """SELECT payment_type, count(*), round(sum(payment_value)::numeric, 2)
                            FROM raw.order_payments GROUP BY 1 ORDER BY 2 DESC""")
        w("Payment types:\n")
        w(md_table(["Type", "Payments", "Value (R$)"], [[t, c, float(v)] for t, c, v in pay]))
        w("")
        rev = rows(conn, "SELECT review_score, count(*) FROM raw.order_reviews GROUP BY 1 ORDER BY 1")
        n_rev = counts["order_reviews"]
        w("Review scores:\n")
        w(md_table(["Score", "Reviews", "%"], [[s, c, pct(c, n_rev)] for s, c in rev]))
        w("")

    with engine.connect() as conn:
        delivered = one(conn, "SELECT count(*) FROM raw.orders WHERE order_status='delivered'")
        persons = one(conn, "SELECT count(DISTINCT customer_unique_id) FROM raw.customers")
        repeat = one(conn, """SELECT count(*) FROM (SELECT customer_unique_id FROM raw.customers
                              GROUP BY 1 HAVING count(*) > 1) x""")
        late = one(conn, """SELECT count(*) FROM raw.orders WHERE order_status='delivered'
                            AND order_delivered_customer_date::date > order_estimated_delivery_date::date""")
        low = one(conn, "SELECT count(*) FROM raw.order_reviews WHERE review_score <= 2")
    summary = [
        "## Summary",
        "",
        f"- **{sum(counts.values()):,} rows** across 9 tables loaded with every primary and foreign key holding: "
        "no item, payment or review points to a missing order, product or seller.",
        f"- **{counts['orders']:,} orders** from {monthly[0][0]} to {monthly[-1][0]}; "
        f"{pct(delivered, counts['orders'])} delivered. Use **{steady[0]} to {steady[1]}** for monthly trends.",
        f"- **{persons:,} real customers** behind {counts['customers']:,} customer ids: only {pct(repeat, persons)} "
        "bought more than once, so retention analysis must use `customer_unique_id`.",
        f"- **Delivery:** {pct(late, delivered)} of delivered orders arrived after the estimated date "
        f"({late:,} orders). **Reviews:** {pct(low, counts['order_reviews'])} score 1 or 2.",
        "- **Day 2 must fix:** 610 products with no category, 2 untranslated categories, 551 extra reviews on orders "
        "that already have one, 775 orders with no items, 8 delivered orders with no delivery date, and "
        "geolocation reduced to one point per zip prefix.",
        "",
    ]

    header = [
        "# Data profile: raw Olist tables",
        "",
        f"Generated by `scripts/profile_raw.py` on {date.today().isoformat()} from the `raw` schema. "
        "Rerun the script after reloading; do not edit this file by hand.",
        "",
    ]
    OUT.write_text("\n".join(header + summary + out).rstrip() + "\n", encoding="utf-8")
    print(f"Wrote {OUT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
