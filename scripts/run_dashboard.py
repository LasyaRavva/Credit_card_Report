"""Local web server for the Interactive SQL Credit Card Analytics Workbench."""

from __future__ import annotations

import argparse
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import re
import sqlite3
import time
import webbrowser

BASE_DIR = Path(__file__).resolve().parent.parent
DB_PATH = BASE_DIR / "credit_card_analytics.db"
SQL_DIR = BASE_DIR / "sql"
DASHBOARD_HTML = BASE_DIR / "dashboard" / "index.html"


def get_ro_connection() -> sqlite3.Connection:
    """Open SQLite connection in read-only URI mode."""
    uri = f"file:{DB_PATH.as_posix()}?mode=ro"
    conn = sqlite3.connect(uri, uri=True)
    conn.row_factory = sqlite3.Row
    return conn


def run_select_query(sql_text: str) -> dict:
    """Validate and execute a read-only SQL query and return columns, rows, and timing."""
    cleaned = sql_text.strip().rstrip(";").strip()
    if not cleaned:
        raise ValueError("Query cannot be empty.")

    # Strip leading SQL comments to validate first keyword
    no_comments = re.sub(r"(--[^\n]*\n|/\*.*?\*/)", "", cleaned, flags=re.DOTALL).strip()
    first_word = (no_comments.split(None, 1)[0] if no_comments else "").upper()
    if first_word not in {"SELECT", "WITH", "PRAGMA", "EXPLAIN"}:
        raise ValueError("Only read-only SELECT / WITH queries are allowed in the workbench.")

    start = time.perf_counter()
    with get_ro_connection() as conn:
        cursor = conn.execute(cleaned)
        columns = [desc[0] for desc in (cursor.description or [])]
        rows = [dict(row) for row in cursor.fetchall()]
    elapsed_ms = round((time.perf_counter() - start) * 1000, 2)
    return {
        "columns": columns,
        "rows": rows,
        "row_count": len(rows),
        "execution_ms": elapsed_ms,
    }


def load_sql_presets() -> list[dict]:
    """Parse all SQL modules into structured presets for the workbench."""
    presets: list[dict] = []
    # Include Data Quality Audit preset from module 01
    presets.append(
        {
            "id": "1.1",
            "module": "01 · ETL & Data Quality",
            "title": "Data Quality Audit Report (vw_data_quality_audit)",
            "skills": ["Views", "TRIM()", "Data Profiling", "Referential Integrity"],
            "sql": "SELECT *\nFROM vw_data_quality_audit;",
        }
    )
    presets.append(
        {
            "id": "1.2",
            "module": "01 · ETL & Data Quality",
            "title": "Cleaned 360° Portfolio Sample (vw_portfolio_360)",
            "skills": ["INNER JOIN", "ISO Date Conversion", "Derived KPIs"],
            "sql": (
                "SELECT Client_Num, Card_Category, Customer_Job, Payment_Channel,\n"
                "       Week_Start_Date_ISO, Income, Credit_Limit, Limit_To_Income_Ratio,\n"
                "       Total_Trans_Amt, Total_Revenue, Net_Profit, CAC_ROI_Multiple,\n"
                "       Cust_Satisfaction_Score, Delinquent_Acc\n"
                "FROM vw_portfolio_360\n"
                "ORDER BY Total_Revenue DESC\n"
                "LIMIT 25;"
            ),
        }
    )

    module_labels = {
        "02": "02 · Unit Economics & Pareto",
        "03": "03 · Credit Risk Scoring",
        "04": "04 · Segmentation & Upsell",
        "05": "05 · What-If Simulations",
    }
    pattern = re.compile(r"^--\s*(Query\s+([\d.]+):\s*(.*?))$", re.MULTILINE)

    for sql_file in sorted(SQL_DIR.glob("0[2-5]_*.sql")):
        mod_num = sql_file.name[:2]
        mod_label = module_labels.get(mod_num, sql_file.stem)
        text = sql_file.read_text(encoding="utf-8")
        matches = list(pattern.finditer(text))
        for idx, m in enumerate(matches):
            qid = m.group(2).strip()
            title = m.group(3).strip()
            start = m.end()
            end = matches[idx + 1].start() if idx + 1 < len(matches) else len(text)
            body = text[start:end].strip()
            presets.append(
                {
                    "id": qid,
                    "module": mod_label,
                    "title": title,
                    "skills": infer_skills(body),
                    "sql": body,
                }
            )
    return presets


def infer_skills(sql_body: str) -> list[str]:
    """Detect SQL techniques present in a query for recruiter skill badges."""
    upper = sql_body.upper()
    tags = []
    if "WITH " in upper:
        tags.append("CTEs")
    if "OVER (" in upper or "OVER(" in upper:
        tags.append("Window Functions")
    if "NTILE(" in upper:
        tags.append("NTILE Quartiles")
    if "RANK(" in upper or "ROW_NUMBER(" in upper:
        tags.append("Ranking")
    if "CASE" in upper:
        tags.append("CASE Logic")
    if "CROSS JOIN" in upper:
        tags.append("Scenario Modeling")
    return tags or ["SQL Aggregation"]


def load_overview_payload() -> dict:
    """Run core dashboard queries and bundle them for the frontend."""
    presets = {p["id"]: p["sql"] for p in load_sql_presets()}
    clients_sql = """
    WITH scored AS (
        SELECT
            *,
            CASE WHEN Avg_Utilization_Ratio >= 0.50 THEN 30
                 WHEN Avg_Utilization_Ratio >= 0.30 THEN 15 ELSE 0 END AS util_pts,
            CASE WHEN Income < 45000 THEN 25
                 WHEN Income < 65000 THEN 10 ELSE 0 END AS income_pts,
            CASE WHEN Cust_Satisfaction_Score <= 2 THEN 25
                 WHEN Cust_Satisfaction_Score = 3 THEN 10 ELSE 0 END AS csat_pts,
            CASE WHEN Total_Revolving_Bal >= 1500 THEN 20 ELSE 0 END AS rev_bal_pts,
            CASE WHEN Card_Category IN ('Blue', 'Silver')
                  AND Income >= 80000
                  AND Total_Trans_Amt >= 6000
                  AND Delinquent_Acc = 0 THEN 1 ELSE 0 END AS gold_upgrade_eligible
        FROM vw_portfolio_360
    )
    SELECT
        *,
        (util_pts + income_pts + csat_pts + rev_bal_pts) AS risk_score,
        CASE
            WHEN (util_pts + income_pts + csat_pts + rev_bal_pts) >= 60 THEN 'High Risk'
            WHEN (util_pts + income_pts + csat_pts + rev_bal_pts) >= 30 THEN 'Medium Risk'
            ELSE 'Low Risk'
        END AS risk_tier
    FROM scored
    ORDER BY Total_Revenue DESC
    """
    return {
        "scorecard": run_select_query(presets["2.1"])["rows"][0],
        "card_tiers": run_select_query(presets["2.2"])["rows"],
        "jobs": run_select_query(presets["2.3"])["rows"],
        "channels": run_select_query(presets["2.4"])["rows"],
        "risk_tiers": run_select_query(presets["3.1"])["rows"],
        "risk_watchlist": run_select_query(presets["3.2"])["rows"],
        "segments": run_select_query(presets["4.1"])["rows"],
        "gold_upgrades": run_select_query(presets["4.2"])["rows"],
        "vip_retention": run_select_query(presets["4.3"])["rows"],
        "gold_sim": run_select_query(presets["5.1"])["rows"][0],
        "risk_sim": run_select_query(presets["5.2"])["rows"][0],
        "expense_types": run_select_query(presets["5.3"])["rows"],
        "data_audit": run_select_query(presets["1.1"])["rows"],
        "clients": run_select_query(clients_sql)["rows"],
    }


class DashboardHandler(BaseHTTPRequestHandler):
    """HTTP request handler serving static UI and SQL JSON APIs."""

    def _send_json(self, payload: dict | list, status: int = HTTPStatus.OK) -> None:
        raw = json.dumps(payload).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def do_GET(self) -> None:  # noqa: N802
        if self.path in {"/", "/index.html"}:
            html = DASHBOARD_HTML.read_bytes()
            self.send_response(HTTPStatus.OK)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(html)))
            self.end_headers()
            self.wfile.write(html)
            return

        if self.path == "/api/overview":
            self._send_json(load_overview_payload())
            return

        if self.path == "/api/presets":
            self._send_json({"presets": load_sql_presets()})
            return

        self._send_json({"error": "Not found"}, status=HTTPStatus.NOT_FOUND)

    def do_POST(self) -> None:  # noqa: N802
        if self.path != "/api/query":
            self._send_json({"error": "Not found"}, status=HTTPStatus.NOT_FOUND)
            return

        length = int(self.headers.get("Content-Length", "0"))
        body = json.loads(self.rfile.read(length).decode("utf-8"))
        sql_text = body.get("sql", "")
        try:
            result = run_select_query(sql_text)
            self._send_json(result)
        except Exception as exc:  # noqa: BLE001
            self._send_json({"error": str(exc)}, status=HTTPStatus.BAD_REQUEST)

    def log_message(self, format: str, *args) -> None:  # noqa: A003
        # Keep console output clean
        return


def main() -> None:
    env_port = os.environ.get("PORT")
    default_port = int(env_port) if env_port else 8765
    default_host = "0.0.0.0" if env_port else "127.0.0.1"

    parser = argparse.ArgumentParser(description="Serve SQL Credit Analytics Dashboard")
    parser.add_argument("--host", default=default_host, help="Bind host (0.0.0.0 for cloud)")
    parser.add_argument("--port", type=int, default=default_port, help="Port to listen on")
    parser.add_argument("--no-open", action="store_true", help="Do not auto-open browser")
    args = parser.parse_args()

    if not DB_PATH.exists():
        raise FileNotFoundError(f"Database not found at {DB_PATH}. Run scripts/build_db.py first.")

    server = ThreadingHTTPServer((args.host, args.port), DashboardHandler)
    url = f"http://{args.host}:{args.port}"
    print(f"SQL Credit Analytics Dashboard running at {url}")
    print("Press Ctrl+C to stop.")
    if not args.no_open and not env_port:
        webbrowser.open(f"http://127.0.0.1:{args.port}")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nShutting down server.")
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
