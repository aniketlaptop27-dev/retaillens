"""Run every query in sql/analysis/ and save each result to outputs/<name>.csv.

    python scripts/run_analysis.py            # all queries
    python scripts/run_analysis.py 03 07      # only files starting with 03 or 07

Each .sql file holds one SELECT. The CSV takes the file's name, e.g.
sql/analysis/03_top_categories.sql -> outputs/03_top_categories.csv.
"""
from __future__ import annotations

import sys
import time

import pandas as pd
from sqlalchemy import text

from db import ROOT, get_engine

SQL_DIR = ROOT / "sql" / "analysis"
OUT_DIR = ROOT / "outputs"


def main(prefixes: list[str]) -> int:
    files = sorted(SQL_DIR.glob("*.sql"))
    if prefixes:
        files = [f for f in files if f.name.startswith(tuple(prefixes))]
    if not files:
        print(f"No matching .sql files in {SQL_DIR}")
        return 1

    engine = get_engine()
    OUT_DIR.mkdir(exist_ok=True)
    with engine.connect() as conn:
        if not conn.execute(text("SELECT to_regclass('analytics.fact_order_items') IS NOT NULL")).scalar():
            print("The analytics schema is missing. Run:  python scripts/build_analytics.py")
            return 1

        print(f"{'query':<34}{'rows':>6}{'cols':>6}{'secs':>7}")
        for f in files:
            started = time.perf_counter()
            try:
                df = pd.read_sql_query(text(f.read_text(encoding="utf-8")), conn)
            except Exception as exc:  # show which file broke, then stop
                print(f"\nFAILED: {f.name}\n{exc}")
                return 1
            # Whole-number columns with a blank (e.g. a rank on a total row) come
            # back as floats (1.0, 2.0); write them as integers instead.
            for col in df.select_dtypes("float").columns:
                if df[col].dropna().mod(1).eq(0).all() and df[col].notna().any():
                    df[col] = df[col].astype("Int64")
            out = OUT_DIR / f"{f.stem}.csv"
            df.to_csv(out, index=False, lineterminator="\n")
            print(f"{f.stem:<34}{len(df):>6}{len(df.columns):>6}{time.perf_counter() - started:>7.1f}")

    print(f"\nSaved {len(files)} CSV file(s) to {OUT_DIR.relative_to(ROOT)}/")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
