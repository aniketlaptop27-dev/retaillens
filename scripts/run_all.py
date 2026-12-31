"""Rebuild everything from the raw CSVs with one command.

Loads the 9 CSVs into PostgreSQL, profiles them, builds the analytics star schema,
runs the data quality checks, and writes every analysis result to outputs/. Stops at
the first step that fails and exits with its code. Ends with the headline numbers,
which should match the Power BI cards.

    python scripts/run_all.py      (or: make all)

Then open powerbi/RetailLens.pbix and click Home -> Refresh.
"""
from __future__ import annotations

import csv
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
STEPS = [
    ("Load raw CSVs", ["load_raw.py", "--recreate"]),
    ("Profile raw data", ["profile_raw.py"]),
    ("Build analytics schema", ["build_analytics.py"]),
    ("Data quality checks", ["run_checks.py"]),
    ("Analysis queries -> outputs/*.csv", ["run_analysis.py"]),
]


def print_headline() -> None:
    """Print the unfiltered KPI values from the Power BI reference file."""
    ref = HERE.parent / "outputs" / "11_powerbi_kpi_reference.csv"
    with ref.open(encoding="utf-8") as fh:
        rows = [r for r in csv.DictReader(fh) if r["powerbi_filter"] == "none"]
    print("\nHeadline numbers (should match the Power BI cards):")
    for r in rows:
        print(f"  {r['kpi']:<24}{r['expected']:>14}")


def main() -> int:
    started = time.perf_counter()
    for i, (title, args) in enumerate(STEPS, 1):
        print(f"\n=== {i}/{len(STEPS)}  {title} ===", flush=True)
        code = subprocess.call([sys.executable, str(HERE / args[0]), *args[1:]])
        if code != 0:
            print(f"\nStopped: '{title}' failed (exit code {code}).")
            return code
    print_headline()
    print(f"\nAll steps finished in {time.perf_counter() - started:.0f}s.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
