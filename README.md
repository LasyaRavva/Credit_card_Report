# Credit Card Portfolio Intelligence & SQL Risk Analytics Workbench

An end-to-end **SQL & Data Analytics portfolio project** built on credit card transaction and customer demographic data (`cc_add.csv` & `cust_add.csv` — 185 matched accounts, **$1.01M** spend, **$190.59K** revenue). Designed to demonstrate **production SQL engineering, data quality auditing, credit risk scoring, customer segmentation, and executive decision modeling** alongside an interactive **Live SQL Workbench & Analytics Dashboard**.

---

## Architecture

```mermaid
flowchart LR
    A["Raw CSVs (cc_add.csv & cust_add.csv)"] --> B["scripts/build_db.py (SQLite Staging + Indexes)"]
    B --> C["01_etl_and_data_quality.sql (Cleaning Views & Anomaly Audit)"]
    C --> D["02 Unit Economics & Pareto"]
    C --> E["03 SQL Credit Risk Model"]
    C --> F["04 Segmentation & Gold Upsell"]
    C --> G["05 What-If Revenue Simulations"]
    D & E & F & G --> H["Interactive Web Dashboard & Live SQL Workbench (scripts/run_dashboard.py)"]
```

---

## Key Business Findings & Quantified Impact

| Area | SQL Discovery | Business Recommendation & Impact |
| :--- | :--- | :--- |
| **Gold Card Upsell** | **24 Blue/Silver clients** earn **≥ $80K** (avg $143.5K), spend **≥ $6K** (avg $13.6K — higher than current Gold), with **0 delinquencies**. | Launch targeted Gold upgrade campaign: projects **+$8,640.24 incremental revenue (+17.1% lift)** on that pool. |
| **SQL Credit Risk Model** | Pure-SQL 100-pt risk score (`Utilization`, `Income`, `CSAT`, `Revolving Balance`) isolates **45 High-Risk accounts** (24.3% of base) holding **70% of all delinquencies** (**15.56%** rate vs 5.41% baseline). | Intervene on **38 non-delinquent High-Risk watchlist accounts**; 50% mitigation on exposed delinquent balances protects **$6,676** directly and **$30,381** in healthy revenue. |
| **VIP Satisfaction Paradox** | `Gold` cards earn **$2,356 avg net profit** & **0% delinquency**, yet post the **lowest CSAT (3.20 vs 3.49 avg)** — top 2 Gold travel spenders (`922719672`, `966406115`) both gave **CSAT = 1**. | Immediate VIP concierge outreach to high-revenue, low-CSAT clients (including #1 portfolio earner `943826301`, **$4,614.40** revenue, CSAT = 1). |
| **Channel & Job Risk** | `Chip` cards drive 53.6% higher spend than `Swipe`, but carry **11.63% delinquency** (3× Swipe's 3.82%). `Self-Employed` accounts for **40% of delinquencies** and lowest net profit (**$580/acct**). | Tighten credit-limit-to-income underwriting on `Self-Employed` & `Chip` travel tiers (`Travel` averages **$10,103 spend** but **13.33% delinquency**). |
| **Pareto Concentration** | Window-function running totals show the **top 20% of clients (37 accounts)** generate **42.32% ($80,663)** of total portfolio revenue. | Shift retention budget toward `Champions` (**26 accounts** generating **$61,050** net profit with 0 delinquencies). |
| **Data Quality Audit** | Caught **183/185 rows** across **12 US states** mapped to one Zipcode (`91750`), **185 rows** with trailing spaces in `Use Chip`, **53 rows** misspelled `Selfemployeed`, and `DD-MM-YYYY` text dates. | Prevented broken geographic maps and misgrouped aggregations via SQL cleaning views (`vw_portfolio_360`, `vw_data_quality_audit`). |

---

## SQL Skills Demonstrated

| SQL Module | Techniques Used |
| :--- | :--- |
| [sql/01_etl_and_data_quality.sql](sql/01_etl_and_data_quality.sql) | `CREATE VIEW`, `TRIM()`, `SUBSTR()` ISO date parsing, `CASE` standardization, `UNION ALL` automated data-quality checks, `NOT EXISTS` referential integrity |
| [sql/02_executive_kpis_and_unit_economics.sql](sql/02_executive_kpis_and_unit_economics.sql) | Multi-CTE pipelines, `SUM() OVER ()` share-of-total, `RANK() OVER`, `ROW_NUMBER()`, cumulative running totals (`ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW`) |
| [sql/03_credit_risk_and_delinquency_model.sql](sql/03_credit_risk_and_delinquency_model.sql) | Deterministic 100-point risk scoring in SQL, tier lift validation, `NULLIF` safe division, over-extension ratio screening (`Limit_To_Income_Ratio`) |
| [sql/04_customer_segmentation_and_upsell.sql](sql/04_customer_segmentation_and_upsell.sql) | `NTILE(4)` quartile segmentation, window benchmark computed pre-filter (`AVG() OVER ()`), multi-criteria candidate ranking |
| [sql/05_what_if_simulations.sql](sql/05_what_if_simulations.sql) | `CROSS JOIN` benchmark simulation, baseline-vs-projected scenario deltas, conditional aggregation |

---

## Quick Start

```bash
# 1. Build the SQLite database and apply ETL/Audit views
python scripts/build_db.py

# 2. (Optional) Run all 16 analytical SQL queries in the terminal
python scripts/run_all_sql.py

# 3. Launch the Interactive Dashboard & Live SQL Workbench
python scripts/run_dashboard.py
```

Then open `http://127.0.0.1:8765` in your browser to explore:
- **Executive Insights:** KPI scorecards, risk lift bars, occupation unit economics, and card-tier CSAT analysis.
- **Live SQL Workbench:** Click any of the 16 curated SQL queries or write your own custom `SELECT` / `WITH` SQL queries live against `credit_card_analytics.db` (read-only mode) with CSV export.
- **Target Lists & Data Audit:** Filterable Gold upgrade candidates, preventive high-risk watchlist, and automated data quality audit.

---

## Resume & Interview Kit (Ready to Use)

### Resume Bullet Points
- **Engineered an end-to-end SQL Credit Card Risk & Revenue Analytics pipeline** across 185 matched customer accounts ($1.01M spend, $190.6K revenue), implementing SQL cleaning views (`TRIM`, ISO date parsing, `CASE` normalization) that caught a critical 183-row Zipcode-to-State mapping anomaly and categorical typos prior to modeling.
- **Built a deterministic 100-point Credit Risk Scoring model in pure SQL** using multi-CTE pipelines and window functions (`NTILE`, `RANK`, `SUM() OVER`), isolating 24.3% of accounts that captured **70% of total delinquencies** (15.56% vs. 5.41% portfolio baseline) and identifying 38 at-risk active accounts for preventive outreach.
- **Quantified +$8,640 (+17.1%) incremental revenue upside** by ranking 24 high-income, zero-delinquency Blue/Silver cardholders for Gold tier upgrades via SQL scenario modeling (`CROSS JOIN` benchmarks) and surfacing a VIP CSAT churn paradox among top Gold travel spenders.
- **Developed an interactive Python + SQLite Live SQL Workbench & Executive Dashboard** enabling real-time read-only SQL querying, execution-time benchmarking, and one-click CSV exports with zero external dependencies.

### 30-Second Recruiter Pitch
> *"I took raw incremental credit card and customer CSVs and built a full SQL analytics system—starting with an automated SQL data quality audit that caught a 183-row Zipcode anomaly, then building a pure-SQL credit risk scoring model that captures 70% of delinquencies, a Pareto & quartile segmentation model, and a live SQL workbench that quantifies a +17.1% revenue lift from 24 targeted Gold upgrades."*
