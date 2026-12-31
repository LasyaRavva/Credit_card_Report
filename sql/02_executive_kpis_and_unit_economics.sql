-- ============================================================================
-- MODULE 02: EXECUTIVE KPIs, UNIT ECONOMICS & PARETO REVENUE CONCENTRATION
-- Purpose: Measure portfolio profitability, CAC ROI, channel performance,
--          occupation economics, and top-customer revenue concentration.
-- SQL Skills: CTEs, Window Functions (SUM() OVER, RANK(), PERCENT_RANK()),
--             Aggregations, Unit Economics Ratios
-- ============================================================================

-- Query 2.1: Executive Portfolio Scorecard
SELECT
    COUNT(*) AS total_accounts,
    ROUND(SUM(Total_Trans_Amt), 2) AS total_spend_usd,
    ROUND(SUM(Total_Revenue), 2) AS total_revenue_usd,
    ROUND(SUM(Customer_Acq_Cost), 2) AS total_cac_usd,
    ROUND(SUM(Net_Profit), 2) AS net_profit_usd,
    ROUND(AVG(CAC_ROI_Multiple), 2) AS avg_cac_roi_x,
    ROUND(100.0 * SUM(Delinquent_Acc) / COUNT(*), 2) AS delinquency_rate_pct,
    ROUND(AVG(Cust_Satisfaction_Score), 2) AS avg_csat_score
FROM vw_portfolio_360;

-- Query 2.2: Card Tier Unit Economics & Satisfaction Paradox
SELECT
    Card_Category,
    COUNT(*) AS accounts,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_portfolio,
    ROUND(AVG(Income), 0) AS avg_income_usd,
    ROUND(AVG(Total_Trans_Amt), 2) AS avg_spend_usd,
    ROUND(AVG(Total_Revenue), 2) AS avg_revenue_usd,
    ROUND(AVG(Customer_Acq_Cost), 2) AS avg_cac_usd,
    ROUND(AVG(Net_Profit), 2) AS avg_net_profit_usd,
    ROUND(AVG(CAC_ROI_Multiple), 2) AS avg_cac_roi_x,
    SUM(Delinquent_Acc) AS delinquent_accounts,
    ROUND(100.0 * SUM(Delinquent_Acc) / COUNT(*), 2) AS delinquency_rate_pct,
    ROUND(AVG(Cust_Satisfaction_Score), 2) AS avg_csat
FROM vw_portfolio_360
GROUP BY Card_Category
ORDER BY avg_net_profit_usd DESC;

-- Query 2.3: Occupation Segment Profitability vs Delinquency Risk
SELECT
    Customer_Job,
    COUNT(*) AS accounts,
    ROUND(AVG(Income), 0) AS avg_income_usd,
    ROUND(AVG(Total_Trans_Amt), 2) AS avg_spend_usd,
    ROUND(AVG(Net_Profit), 2) AS avg_net_profit_usd,
    ROUND(SUM(Net_Profit), 2) AS total_net_profit_usd,
    SUM(Delinquent_Acc) AS delinquent_accounts,
    ROUND(100.0 * SUM(Delinquent_Acc) / COUNT(*), 2) AS delinquency_rate_pct,
    RANK() OVER (ORDER BY AVG(Net_Profit) DESC) AS profit_rank
FROM vw_portfolio_360
GROUP BY Customer_Job
ORDER BY avg_net_profit_usd DESC;

-- Query 2.4: Payment Channel Risk-Return Profile (Chip vs Swipe vs Online)
SELECT
    Payment_Channel,
    COUNT(*) AS accounts,
    ROUND(SUM(Total_Trans_Amt), 2) AS total_spend_usd,
    ROUND(AVG(Total_Trans_Amt), 2) AS avg_spend_usd,
    ROUND(SUM(Total_Revenue), 2) AS total_revenue_usd,
    ROUND(AVG(Avg_Utilization_Ratio), 3) AS avg_utilization,
    SUM(Delinquent_Acc) AS delinquents,
    ROUND(100.0 * SUM(Delinquent_Acc) / COUNT(*), 2) AS delinquency_rate_pct
FROM vw_portfolio_360
GROUP BY Payment_Channel
ORDER BY total_revenue_usd DESC;

-- Query 2.5: Pareto Analysis (Running Total & Top 20% Revenue Share)
WITH ranked_clients AS (
    SELECT
        Client_Num,
        Card_Category,
        Customer_Job,
        Total_Revenue,
        Net_Profit,
        ROW_NUMBER() OVER (ORDER BY Total_Revenue DESC) AS revenue_rank,
        COUNT(*) OVER () AS total_clients,
        SUM(Total_Revenue) OVER (
            ORDER BY Total_Revenue DESC
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS cumulative_revenue,
        SUM(Total_Revenue) OVER () AS portfolio_revenue
    FROM vw_portfolio_360
)
SELECT
    Client_Num,
    Card_Category,
    Customer_Job,
    Total_Revenue,
    Net_Profit,
    revenue_rank,
    ROUND(100.0 * revenue_rank / total_clients, 1) AS top_pct_clients,
    ROUND(cumulative_revenue, 2) AS cumulative_revenue_usd,
    ROUND(100.0 * cumulative_revenue / portfolio_revenue, 2) AS cumulative_revenue_pct
FROM ranked_clients
WHERE revenue_rank <= 37 -- Top 20% of 185 clients
ORDER BY revenue_rank;
