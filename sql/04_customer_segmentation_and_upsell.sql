-- ============================================================================
-- MODULE 04: CUSTOMER SEGMENTATION, GOLD UPSELL & VIP CHURN WATCHLIST
-- Purpose: Segment all 185 clients via SQL quartiles (NTILE), pinpoint high-value
--          Blue/Silver clients ready for Gold upgrades, and diagnose the Gold
--          satisfaction paradox.
-- SQL Skills: NTILE(4), PERCENT_RANK(), Multi-dimensional Segmentation,
--             Partitioned Benchmarks
-- ============================================================================

-- Query 4.1: RFM-Inspired Value & Engagement Quartile Segmentation
WITH quartiles AS (
    SELECT
        Client_Num,
        Card_Category,
        Customer_Job,
        Income,
        Total_Trans_Amt,
        Total_Trans_Ct,
        Total_Revenue,
        Net_Profit,
        Cust_Satisfaction_Score,
        Delinquent_Acc,
        NTILE(4) OVER (ORDER BY Total_Trans_Amt ASC) AS spend_quartile,
        NTILE(4) OVER (ORDER BY Total_Revenue ASC) AS revenue_quartile
    FROM vw_portfolio_360
),
segmented AS (
    SELECT
        *,
        CASE
            WHEN spend_quartile = 4 AND revenue_quartile = 4 AND Delinquent_Acc = 0 THEN 'Champions'
            WHEN spend_quartile >= 3 AND Delinquent_Acc = 0 THEN 'Loyal High-Spenders'
            WHEN Delinquent_Acc = 1 OR (Cust_Satisfaction_Score <= 2 AND revenue_quartile >= 3) THEN 'At-Risk / Needs Retention'
            ELSE 'Core / Growth Opportunity'
        END AS customer_segment
    FROM quartiles
)
SELECT
    customer_segment,
    COUNT(*) AS accounts,
    ROUND(AVG(Income), 0) AS avg_income_usd,
    ROUND(AVG(Total_Trans_Amt), 2) AS avg_spend_usd,
    ROUND(AVG(Total_Revenue), 2) AS avg_revenue_usd,
    ROUND(SUM(Net_Profit), 2) AS total_net_profit_usd,
    ROUND(AVG(Cust_Satisfaction_Score), 2) AS avg_csat,
    SUM(Delinquent_Acc) AS delinquents
FROM segmented
GROUP BY customer_segment
ORDER BY total_net_profit_usd DESC;

-- Query 4.2: Top Gold-Card Upgrade Candidates
-- Criteria: Currently Blue or Silver, Income >= $80K, Spend >= $6K, 0 Delinquencies
SELECT
    Client_Num,
    Card_Category AS current_tier,
    Customer_Job,
    Income,
    Total_Trans_Amt,
    Total_Trans_Ct,
    Credit_Limit,
    Total_Revenue AS current_revenue_usd,
    Cust_Satisfaction_Score,
    RANK() OVER (ORDER BY Total_Trans_Amt DESC, Income DESC) AS upgrade_priority_rank
FROM vw_portfolio_360
WHERE Card_Category IN ('Blue', 'Silver')
  AND Income >= 80000
  AND Total_Trans_Amt >= 6000
  AND Delinquent_Acc = 0
ORDER BY upgrade_priority_rank;

-- Query 4.3: VIP Retention Alert — Gold Cardholders & Low-CSAT High Earners
-- Note: Computes portfolio_avg_csat BEFORE filtering so the benchmark stays 3.49 across all 185 rows.
WITH benchmarked AS (
    SELECT
        Client_Num,
        Card_Category,
        Customer_Job,
        Expense_Type,
        Payment_Channel,
        Income,
        Total_Trans_Amt,
        Total_Revenue,
        Cust_Satisfaction_Score,
        Delinquent_Acc,
        ROUND(AVG(Cust_Satisfaction_Score) OVER (), 2) AS portfolio_avg_csat
    FROM vw_portfolio_360
)
SELECT
    Client_Num,
    Card_Category,
    Customer_Job,
    Expense_Type,
    Payment_Channel,
    Income,
    Total_Trans_Amt,
    Total_Revenue,
    Cust_Satisfaction_Score,
    portfolio_avg_csat,
    ROUND(Cust_Satisfaction_Score - portfolio_avg_csat, 2) AS csat_gap_vs_portfolio
FROM benchmarked
WHERE Card_Category = 'Gold'
   OR (Total_Revenue >= 1500 AND Cust_Satisfaction_Score <= 2 AND Delinquent_Acc = 0)
ORDER BY Card_Category DESC, Cust_Satisfaction_Score ASC, Total_Revenue DESC;
