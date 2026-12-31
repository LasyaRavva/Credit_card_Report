"""Build the SQLite analytical database from raw CSV files and create SQL views."""

from pathlib import Path
import sqlite3
import pandas as pd

BASE_DIR = Path(__file__).resolve().parent.parent
DB_PATH = BASE_DIR / "credit_card_analytics.db"
CC_CSV = BASE_DIR / "cc_add.csv"
CUST_CSV = BASE_DIR / "cust_add.csv"
ETL_SQL = BASE_DIR / "sql" / "01_etl_and_data_quality.sql"


def build_database() -> None:
    """Load raw CSVs into SQLite and apply module 01 ETL views."""
    cc_df = pd.read_csv(CC_CSV)
    cust_df = pd.read_csv(CUST_CSV)

    if DB_PATH.exists():
        DB_PATH.unlink()

    with sqlite3.connect(DB_PATH) as conn:
        cc_df.to_sql("raw_credit_card", conn, if_exists="replace", index=False)
        cust_df.to_sql("raw_customer", conn, if_exists="replace", index=False)

        conn.execute(
            "CREATE UNIQUE INDEX IF NOT EXISTS idx_raw_cc_client ON raw_credit_card(Client_Num);"
        )
        conn.execute(
            "CREATE UNIQUE INDEX IF NOT EXISTS idx_raw_cust_client ON raw_customer(Client_Num);"
        )

        etl_script = ETL_SQL.read_text(encoding="utf-8")
        conn.executescript(etl_script)
        conn.commit()

        row_counts = {
            "raw_credit_card": conn.execute("SELECT COUNT(*) FROM raw_credit_card").fetchone()[0],
            "raw_customer": conn.execute("SELECT COUNT(*) FROM raw_customer").fetchone()[0],
            "vw_portfolio_360": conn.execute("SELECT COUNT(*) FROM vw_portfolio_360").fetchone()[0],
        }
        audit_rows = pd.read_sql("SELECT * FROM vw_data_quality_audit", conn)

    print(f"Database created at: {DB_PATH}")
    print("Row counts:", row_counts)
    print("\n--- Data Quality Audit ---")
    print(audit_rows.to_string(index=False))


if __name__ == "__main__":
    build_database()
