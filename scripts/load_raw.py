"""Load the 9 Olist CSVs into the raw schema.

Safe to run twice: every run empties the raw tables and reloads them inside one
transaction, so the database ends up either fully loaded or unchanged.

    python scripts/load_raw.py              # create the raw schema if missing, then load
    python scripts/load_raw.py --recreate   # drop and recreate the raw schema first
"""
from __future__ import annotations

import argparse
import io
import sys
import time

import pandas as pd
from sqlalchemy import text

from db import ROOT, get_engine, raw_data_dir

SCHEMA_SQL = ROOT / "sql" / "01_raw_schema.sql"

# Load order respects foreign keys: parents before children.
TABLES: list[tuple[str, str]] = [
    ("customers", "olist_customers_dataset.csv"),
    ("geolocation", "olist_geolocation_dataset.csv"),
    ("sellers", "olist_sellers_dataset.csv"),
    ("product_category_name_translation", "product_category_name_translation.csv"),
    ("products", "olist_products_dataset.csv"),
    ("orders", "olist_orders_dataset.csv"),
    ("order_items", "olist_order_items_dataset.csv"),
    ("order_payments", "olist_order_payments_dataset.csv"),
    ("order_reviews", "olist_order_reviews_dataset.csv"),
]

INTEGER_TYPES = {"integer", "smallint", "bigint"}


def table_columns(conn, table: str) -> dict[str, str]:
    """Loadable columns of raw.<table> in order, with their data types (identity columns skipped)."""
    rows = conn.execute(
        text(
            """
            SELECT column_name, data_type
            FROM information_schema.columns
            WHERE table_schema = 'raw' AND table_name = :t AND is_identity = 'NO'
            ORDER BY ordinal_position
            """
        ),
        {"t": table},
    ).all()
    return {name: dtype for name, dtype in rows}


def read_csv(path, columns: dict[str, str]) -> pd.DataFrame:
    # Everything as text first: keeps zip-code leading zeros and lets Postgres parse
    # dates and decimals. Only empty cells become NULL.
    df = pd.read_csv(path, dtype=str, keep_default_na=False, na_values=[""], encoding="utf-8")
    missing = set(columns) - set(df.columns)
    extra = set(df.columns) - set(columns)
    if missing or extra:
        raise SystemExit(f"{path.name}: column mismatch. Missing {sorted(missing)}, unexpected {sorted(extra)}")
    df = df[list(columns)]
    for col, dtype in columns.items():
        if dtype in INTEGER_TYPES:
            # Some integer columns are written as "40.0" in the CSV.
            df[col] = pd.to_numeric(df[col]).astype("Int64")
    return df


def copy_frame(conn, table: str, df: pd.DataFrame) -> None:
    buf = io.StringIO()
    df.to_csv(buf, index=False, header=False, na_rep="")
    buf.seek(0)
    cols = ", ".join(df.columns)
    raw_conn = conn.connection.driver_connection  # psycopg 3 connection
    with raw_conn.cursor() as cur:
        with cur.copy(f"COPY raw.{table} ({cols}) FROM STDIN WITH (FORMAT csv, NULL '')") as copy:
            copy.write(buf.getvalue())


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--recreate", action="store_true", help="drop and recreate the raw schema before loading")
    args = parser.parse_args()

    data_dir = raw_data_dir()
    missing_files = [f for _, f in TABLES if not (data_dir / f).exists()]
    if missing_files:
        print(f"Missing CSVs in {data_dir}:", *missing_files, sep="\n  ")
        print("Download the Olist dataset from Kaggle and unzip it into that folder.")
        return 1

    engine = get_engine()
    started = time.perf_counter()
    with engine.begin() as conn:  # one transaction: all tables load, or none change
        schema_exists = conn.execute(text("SELECT to_regclass('raw.orders') IS NOT NULL")).scalar()
        if args.recreate or not schema_exists:
            print("Creating raw schema from", SCHEMA_SQL.relative_to(ROOT))
            conn.exec_driver_sql(SCHEMA_SQL.read_text(encoding="utf-8"))

        all_tables = ", ".join(f"raw.{t}" for t, _ in TABLES)
        conn.execute(text(f"TRUNCATE {all_tables} RESTART IDENTITY"))

        csv_rows: dict[str, int] = {}
        for table, filename in TABLES:
            df = read_csv(data_dir / filename, table_columns(conn, table))
            copy_frame(conn, table, df)
            csv_rows[table] = len(df)

        db_rows = {t: conn.execute(text(f"SELECT count(*) FROM raw.{t}")).scalar() for t, _ in TABLES}

    print(f"\n{'table':<36}{'csv rows':>12}{'db rows':>12}")
    for table, _ in TABLES:
        flag = "" if csv_rows[table] == db_rows[table] else "  <-- MISMATCH"
        print(f"raw.{table:<32}{csv_rows[table]:>12,}{db_rows[table]:>12,}{flag}")
    print(f"{'total':<36}{sum(csv_rows.values()):>12,}{sum(db_rows.values()):>12,}")
    print(f"\nLoaded in {time.perf_counter() - started:.1f}s")
    return 0 if csv_rows == db_rows else 1


if __name__ == "__main__":
    sys.exit(main())
