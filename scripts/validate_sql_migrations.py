#!/usr/bin/env python3
"""Parse every Supabase migration with PostgreSQL's SQL grammar via pglast."""

from pathlib import Path
import sys

from pglast import parse_sql
from pglast.parser import ParseError

ROOT = Path(__file__).resolve().parents[1]
MIGRATIONS = ROOT / "supabase" / "migrations"


def main() -> int:
    paths = sorted(MIGRATIONS.glob("*.sql"))
    if not paths:
        print(f"No SQL migrations found in {MIGRATIONS}", file=sys.stderr)
        return 1

    failures = 0
    for path in paths:
        try:
            parse_sql(path.read_text(encoding="utf-8"))
        except (ParseError, UnicodeDecodeError) as exc:
            failures += 1
            print(f"FAIL {path.relative_to(ROOT)}: {exc}", file=sys.stderr)
        else:
            print(f"PASS {path.relative_to(ROOT)}")

    if failures:
        print(f"{failures} migration file(s) failed SQL parsing.", file=sys.stderr)
        return 1

    print(f"Validated PostgreSQL statement syntax for {len(paths)} migration file(s).")
    print("Note: this does not execute PL/pgSQL function bodies or apply the migrations.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
