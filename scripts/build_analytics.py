"""Build the analytics star schema from the raw tables.

Runs sql/03_analytics_schema.sql in one transaction (it drops and recreates the
analytics schema, so it is safe to run again) and prints row counts.

    python scripts/build_analytics.py
"""
from __future__ import annotations

import sys
import time

from sqlalchemy import text

from db import ROOT, get_engine

SQL_FILE = ROOT / "sql" / "03_analytics_schema.sql"
TABLES = ["dim_date", "dim_customer", "dim_product", "dim_seller",
          "fact_order_items", "fact_payments", "fact_reviews"]


def main() -> int:
    engine = get_engine()
    started = time.perf_counter()
    with engine.begin() as conn:
        if not conn.execute(text("SELECT to_regclass('raw.orders') IS NOT NULL")).scalar():
            print("The raw schema is missing. Run:  python scripts/load_raw.py --recreate")
            return 1
        conn.exec_driver_sql(SQL_FILE.read_text(encoding="utf-8"))
        counts = {t: conn.execute(text(f"SELECT count(*) FROM analytics.{t}")).scalar() for t in TABLES}

    print(f"\n{'table':<30}{'rows':>12}")
    for t in TABLES:
        print(f"analytics.{t:<20}{counts[t]:>12,}")
    print(f"\nBuilt in {time.perf_counter() - started:.1f}s")
    return 0


if __name__ == "__main__":
    sys.exit(main())
