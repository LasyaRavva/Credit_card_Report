"""Execute all analytical SQL modules against credit_card_analytics.db and print results."""

from pathlib import Path
import re
import sqlite3
import pandas as pd

BASE_DIR = Path(__file__).resolve().parent.parent
DB_PATH = BASE_DIR / "credit_card_analytics.db"
SQL_DIR = BASE_DIR / "sql"


def parse_named_queries(sql_text: str) -> list[tuple[str, str]]:
    """Split a SQL file into (title, query_sql) pairs based on `-- Query X.Y:` headers."""
    pattern = re.compile(r"^--\s*(Query\s+[\d.]+:.*?)$", re.MULTILINE)
    matches = list(pattern.finditer(sql_text))
    queries = []
    for idx, match in enumerate(matches):
        title = match.group(1).strip()
        start = match.end()
        end = matches[idx + 1].start() if idx + 1 < len(matches) else len(sql_text)
        body = sql_text[start:end].strip()
        # Split statements inside the block (usually 1 SELECT per block)
        for stmt in [s.strip() for s in body.split(";") if s.strip()]:
            queries.append((title, stmt))
    return queries


def main() -> None:
    """Run all analytical SQL files (02-05) and print formatted tables."""
    with sqlite3.connect(DB_PATH) as conn:
        for sql_file in sorted(SQL_DIR.glob("0[2-5]_*.sql")):
            print(f"\n{'=' * 78}")
            print(f"FILE: {sql_file.name}")
            print(f"{'=' * 78}")
            for title, query in parse_named_queries(sql_file.read_text(encoding="utf-8")):
                print(f"\n>> {title}")
                df = pd.read_sql(query, conn)
                print(df.to_string(index=False))


if __name__ == "__main__":
    main()
