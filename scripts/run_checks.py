"""Run the data quality checks in sql/checks.sql.

Every check must return zero rows. Prints PASS or FAIL for each, shows up to 5
offending rows for a failure, and exits with code 1 if anything failed, so it can
stop a pipeline or CI job.

    python scripts/run_checks.py
"""
from __future__ import annotations

import re
import sys

from sqlalchemy import text

from db import ROOT, get_engine

CHECKS_FILE = ROOT / "sql" / "checks.sql"


def parse_checks(sql: str) -> list[tuple[str, str]]:
    """Split the file on '-- check: <name>' lines into (name, query) pairs."""
    parts = re.split(r"^--\s*check:\s*(.+)$", sql, flags=re.MULTILINE)
    checks = []
    for name, body in zip(parts[1::2], parts[2::2]):
        query = "\n".join(l for l in body.splitlines() if not l.strip().startswith("--")).strip().rstrip(";")
        if query:
            checks.append((name.strip(), query))
    return checks


def main() -> int:
    checks = parse_checks(CHECKS_FILE.read_text(encoding="utf-8"))
    if not checks:
        print(f"No checks found in {CHECKS_FILE}")
        return 1

    engine = get_engine()
    failed = []
    with engine.connect() as conn:
        if not conn.execute(text("SELECT to_regclass('analytics.fact_order_items') IS NOT NULL")).scalar():
            print("The analytics schema is missing. Run:  python scripts/build_analytics.py")
            return 1
        for i, (name, query) in enumerate(checks, 1):
            result = conn.execute(text(query))
            rows = result.fetchmany(5)
            if not rows:
                print(f"  PASS  {i:>2}. {name}")
                continue
            total = len(rows) + len(result.fetchall())
            failed.append(name)
            print(f"  FAIL  {i:>2}. {name}  ->  {total} row(s)")
            print("          " + " | ".join(result.keys()))
            for r in rows:
                print("          " + " | ".join(str(v) for v in r))

    print()
    if failed:
        print("=" * 60)
        print(f"DATA QUALITY FAILED: {len(failed)} of {len(checks)} checks returned rows.")
        print("=" * 60)
        return 1
    print(f"All {len(checks)} checks passed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
