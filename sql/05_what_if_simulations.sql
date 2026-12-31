-- ============================================================================
-- MODULE 05: WHAT-IF SCENARIO SIMULATIONS (BUSINESS IMPACT QUANTIFICATION)
-- Purpose: Quantify dollar revenue & risk impact of strategic initiatives
--          using SQL scenario modeling for executive/recruiter presentations.
-- SQL Skills: Baseline vs Scenario CTEs, Conditional Aggregation, Impact Delta
-- ============================================================================

-- Query 5.1: Scenario A — Gold Upgrade Program Impact on 24 Qualified Accounts
-- Benchmarks current Gold avg annual fee & revenue vs the 24 eligible Blue/Silver accounts.
WITH gold_benchmark AS (
    SELECT
        AVG(Annual_Fees) AS gold_avg_fee,
        AVG(Total_Revenue) AS gold_avg_rev
    FROM vw_portfolio_360
    WHERE Card_Category = 'Gold'
),
upgrade_pool AS (
    SELECT
        Client_Num,
        Card_Category,
        Annual_Fees AS current_fee,
        Total_Revenue AS current_rev
    FROM vw_portfolio_360
    WHERE Card_Category IN ('Blue', 'Silver')
      AND Income >= 80000
      AND Total_Trans_Amt >= 6000
      AND Delinquent_Acc = 0
)
SELECT
    COUNT(*) AS eligible_accounts,
    ROUND(SUM(u.current_rev), 2) AS current_pool_revenue_usd,
    ROUND(SUM(g.gold_avg_rev), 2) AS projected_gold_revenue_usd,
    ROUND(SUM(g.gold_avg_rev - u.current_rev), 2) AS incremental_revenue_upside_usd,
    ROUND(100.0 * SUM(g.gold_avg_rev - u.current_rev) / SUM(u.current_rev), 1) AS revenue_lift_pct
FROM upgrade_pool u
CROSS JOIN gold_benchmark g;

-- Query 5.2: Scenario B — Preventive Intervention on High-Risk Accounts (Score >= 60)
-- Estimates revenue protected if credit limit capping / outreach halves high-risk delinquency.
WITH scored AS (
    SELECT
        Client_Num,
        Total_Revenue,
        Total_Revolving_Bal,
        Delinquent_Acc,
        (CASE WHEN Avg_Utilization_Ratio >= 0.50 THEN 30 WHEN Avg_Utilization_Ratio >= 0.30 THEN 15 ELSE 0 END) +
        (CASE WHEN Income < 45000 THEN 25 WHEN Income < 65000 THEN 10 ELSE 0 END) +
        (CASE WHEN Cust_Satisfaction_Score <= 2 THEN 25 WHEN Cust_Satisfaction_Score = 3 THEN 10 ELSE 0 END) +
        (CASE WHEN Total_Revolving_Bal >= 1500 THEN 20 ELSE 0 END) AS risk_score
    FROM vw_portfolio_360
)
SELECT
    COUNT(*) AS high_risk_total_accounts,
    SUM(Delinquent_Acc) AS current_delinquent_accounts,
    ROUND(SUM(CASE WHEN Delinquent_Acc = 1 THEN Total_Revolving_Bal ELSE 0 END), 2) AS delinquent_balance_exposed_usd,
    ROUND(0.5 * SUM(CASE WHEN Delinquent_Acc = 1 THEN Total_Revolving_Bal ELSE 0 END), 2) AS balance_saved_at_50pct_mitigation_usd,
    ROUND(SUM(CASE WHEN Delinquent_Acc = 0 THEN Total_Revenue ELSE 0 END), 2) AS healthy_high_risk_revenue_protected_usd
FROM scored
WHERE risk_score >= 60;

-- Query 5.3: Expense Category Concentration & Growth Levers
SELECT
    Expense_Type,
    COUNT(*) AS accounts,
    ROUND(SUM(Total_Trans_Amt), 2) AS total_spend_usd,
    ROUND(AVG(Total_Trans_Amt), 2) AS avg_spend_per_card_usd,
    ROUND(SUM(Total_Revenue), 2) AS total_revenue_usd,
    ROUND(100.0 * SUM(Total_Revenue) / SUM(SUM(Total_Revenue)) OVER (), 1) AS share_of_revenue_pct,
    SUM(Delinquent_Acc) AS delinquents,
    ROUND(100.0 * SUM(Delinquent_Acc) / COUNT(*), 2) AS delinquency_rate_pct
FROM vw_portfolio_360
GROUP BY Expense_Type
ORDER BY total_revenue_usd DESC;
