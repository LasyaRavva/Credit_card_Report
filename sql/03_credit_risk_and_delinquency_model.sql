-- ============================================================================
-- MODULE 03: CREDIT RISK & DELINQUENCY EARLY-WARNING MODEL (PURE SQL)
-- Purpose: Build a deterministic 100-point SQL Risk Score combining utilization,
--          revolving balance, income stress, limit-to-income overextension,
--          and customer dissatisfaction, then measure model lift.
-- SQL Skills: Multi-CTE Pipelines, Complex CASE Logic, Risk Lift Calculation,
--             Window Partition Averages
-- ============================================================================

-- Query 3.1: Risk Model Calibration & Lift Validation
WITH risk_features AS (
    SELECT
        Client_Num,
        Card_Category,
        Customer_Job,
        Income,
        Credit_Limit,
        Limit_To_Income_Ratio,
        Total_Revolving_Bal,
        Avg_Utilization_Ratio,
        Cust_Satisfaction_Score,
        Total_Revenue,
        Delinquent_Acc,
        -- Factor 1: Credit Utilization Stress (0-30 pts)
        CASE
            WHEN Avg_Utilization_Ratio >= 0.50 THEN 30
            WHEN Avg_Utilization_Ratio >= 0.30 THEN 15
            ELSE 0
        END AS util_pts,
        -- Factor 2: Income Vulnerability (0-25 pts)
        CASE
            WHEN Income < 45000 THEN 25
            WHEN Income < 65000 THEN 10
            ELSE 0
        END AS income_pts,
        -- Factor 3: Low CSAT Early-Churn/Distress Signal (0-25 pts)
        CASE
            WHEN Cust_Satisfaction_Score <= 2 THEN 25
            WHEN Cust_Satisfaction_Score = 3 THEN 10
            ELSE 0
        END AS csat_pts,
        -- Factor 4: High Revolving Balance Carry (0-20 pts)
        CASE
            WHEN Total_Revolving_Bal >= 1500 THEN 20
            ELSE 0
        END AS rev_bal_pts
    FROM vw_portfolio_360
),
scored AS (
    SELECT
        *,
        (util_pts + income_pts + csat_pts + rev_bal_pts) AS risk_score,
        CASE
            WHEN (util_pts + income_pts + csat_pts + rev_bal_pts) >= 60 THEN 'High Risk (60-100)'
            WHEN (util_pts + income_pts + csat_pts + rev_bal_pts) >= 30 THEN 'Medium Risk (30-59)'
            ELSE 'Low Risk (0-29)'
        END AS risk_tier
    FROM risk_features
)
SELECT
    risk_tier,
    COUNT(*) AS accounts,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_accounts,
    SUM(Delinquent_Acc) AS delinquent_count,
    ROUND(100.0 * SUM(Delinquent_Acc) / NULLIF(SUM(SUM(Delinquent_Acc)) OVER (), 0), 1) AS pct_of_all_delinquencies,
    ROUND(100.0 * SUM(Delinquent_Acc) / COUNT(*), 2) AS tier_delinquency_rate_pct,
    ROUND(AVG(Total_Revenue), 2) AS avg_revenue_at_risk_usd
FROM scored
GROUP BY risk_tier
ORDER BY tier_delinquency_rate_pct DESC;

-- Query 3.2: High-Risk Active Accounts Watchlist (Non-Delinquent Early Warnings)
-- Accounts scoring >= 60 that are NOT YET delinquent (preventive intervention targets)
WITH scored AS (
    SELECT
        Client_Num,
        Card_Category,
        Customer_Job,
        Payment_Channel,
        Income,
        Credit_Limit,
        Limit_To_Income_Ratio,
        Total_Revolving_Bal,
        Avg_Utilization_Ratio,
        Cust_Satisfaction_Score,
        Total_Revenue,
        Delinquent_Acc,
        (CASE WHEN Avg_Utilization_Ratio >= 0.50 THEN 30 WHEN Avg_Utilization_Ratio >= 0.30 THEN 15 ELSE 0 END) +
        (CASE WHEN Income < 45000 THEN 25 WHEN Income < 65000 THEN 10 ELSE 0 END) +
        (CASE WHEN Cust_Satisfaction_Score <= 2 THEN 25 WHEN Cust_Satisfaction_Score = 3 THEN 10 ELSE 0 END) +
        (CASE WHEN Total_Revolving_Bal >= 1500 THEN 20 ELSE 0 END) AS risk_score
    FROM vw_portfolio_360
)
SELECT
    Client_Num,
    Card_Category,
    Customer_Job,
    Payment_Channel,
    Income,
    Credit_Limit,
    Limit_To_Income_Ratio,
    Avg_Utilization_Ratio,
    Total_Revolving_Bal,
    Cust_Satisfaction_Score,
    risk_score,
    Total_Revenue
FROM scored
WHERE risk_score >= 60
  AND Delinquent_Acc = 0
ORDER BY risk_score DESC, Total_Revolving_Bal DESC;

-- Query 3.3: Credit Over-Extension Audit (Limit-to-Income Ratio >= 0.40)
SELECT
    Client_Num,
    Card_Category,
    Customer_Job,
    Income,
    Credit_Limit,
    Limit_To_Income_Ratio,
    Total_Revolving_Bal,
    Delinquent_Acc,
    Cust_Satisfaction_Score
FROM vw_portfolio_360
WHERE Limit_To_Income_Ratio >= 0.40
ORDER BY Limit_To_Income_Ratio DESC;
