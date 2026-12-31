"""Run the whole pipeline from scratch: load raw, profile, build analytics, check, analyse.

Stops at the first step that fails and exits with its code.

    python scripts/run_all.py
"""
from __future__ import annotations

import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
STEPS = [
    ("Load raw CSVs", ["load_raw.py", "--recreate"]),
    ("Profile raw data", ["profile_raw.py"]),
    ("Build analytics schema", ["build_analytics.py"]),
    ("Data quality checks", ["run_checks.py"]),
    ("Analysis queries -> outputs/*.csv", ["run_analysis.py"]),
]


def main() -> int:
    for i, (title, args) in enumerate(STEPS, 1):
        print(f"\n=== {i}/{len(STEPS)}  {title} ===", flush=True)
        code = subprocess.call([sys.executable, str(HERE / args[0]), *args[1:]])
        if code != 0:
            print(f"\nStopped: '{title}' failed (exit code {code}).")
            return code
    print("\nAll steps finished.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
