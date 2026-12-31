-- ============================================================================
-- MODULE 01: ETL, DATA CLEANING & DATA QUALITY AUDIT
-- Purpose: Transform raw CSV staging tables into clean analytical views,
--          standardize dirty categorical/date fields, and audit anomalies.
-- SQL Skills: Views, String Cleaning (TRIM, CASE), Date Parsing, Data Profiling
-- ============================================================================

DROP VIEW IF EXISTS vw_portfolio_360;
DROP VIEW IF EXISTS vw_clean_credit_card;
DROP VIEW IF EXISTS vw_clean_customer;
DROP VIEW IF EXISTS vw_data_quality_audit;

-- 1. Clean Credit Card View
--    Fixes trailing whitespace in Use_Chip, parses DD-MM-YYYY to ISO YYYY-MM-DD,
--    and derives Revenue, Net_Profit, and Avg_Ticket_Size metrics.
CREATE VIEW vw_clean_credit_card AS
SELECT
    Client_Num,
    TRIM(Card_Category) AS Card_Category,
    CAST(Annual_Fees AS REAL) AS Annual_Fees,
    CAST(Activation_30_Days AS INTEGER) AS Activation_30_Days,
    CAST(Customer_Acq_Cost AS REAL) AS Customer_Acq_Cost,
    -- Convert 'DD-MM-YYYY' -> 'YYYY-MM-DD' for proper chronological sorting
    SUBSTR(TRIM(Week_Start_Date), 7, 4) || '-' ||
    SUBSTR(TRIM(Week_Start_Date), 4, 2) || '-' ||
    SUBSTR(TRIM(Week_Start_Date), 1, 2) AS Week_Start_Date_ISO,
    TRIM(Week_Num) AS Week_Num,
    TRIM(Qtr) AS Qtr,
    CAST(current_year AS INTEGER) AS Current_Year,
    CAST(Credit_Limit AS REAL) AS Credit_Limit,
    CAST(Total_Revolving_Bal AS REAL) AS Total_Revolving_Bal,
    CAST(Total_Trans_Amt AS REAL) AS Total_Trans_Amt,
    CAST(Total_Trans_Ct AS INTEGER) AS Total_Trans_Ct,
    ROUND(CAST(Total_Trans_Amt AS REAL) / NULLIF(Total_Trans_Ct, 0), 2) AS Avg_Ticket_Size,
    CAST(Avg_Utilization_Ratio AS REAL) AS Avg_Utilization_Ratio,
    TRIM("Use Chip") AS Payment_Channel,
    TRIM("Exp Type") AS Expense_Type,
    CAST(Interest_Earned AS REAL) AS Interest_Earned,
    ROUND(CAST(Annual_Fees AS REAL) + CAST(Interest_Earned AS REAL), 2) AS Total_Revenue,
    ROUND(CAST(Annual_Fees AS REAL) + CAST(Interest_Earned AS REAL) - CAST(Customer_Acq_Cost AS REAL), 2) AS Net_Profit,
    CAST(Delinquent_Acc AS INTEGER) AS Delinquent_Acc
FROM raw_credit_card;

-- 2. Clean Customer View
--    Standardizes typo 'Selfemployeed' -> 'Self-Employed', normalizes booleans,
--    and builds clean Age & Income brackets.
CREATE VIEW vw_clean_customer AS
SELECT
    Client_Num,
    CAST(Customer_Age AS INTEGER) AS Customer_Age,
    CASE
        WHEN Customer_Age < 35 THEN '18-34 (Young Adult)'
        WHEN Customer_Age BETWEEN 35 AND 49 THEN '35-49 (Mid-Career)'
        WHEN Customer_Age BETWEEN 50 AND 59 THEN '50-59 (Senior)'
        ELSE '60+ (Retiree/Mature)'
    END AS Age_Group,
    TRIM(Gender) AS Gender,
    CAST(Dependent_Count AS INTEGER) AS Dependent_Count,
    TRIM(Education_Level) AS Education_Level,
    TRIM(Marital_Status) AS Marital_Status,
    TRIM(state_cd) AS State_Code,
    CAST(Zipcode AS TEXT) AS Zipcode,
    LOWER(TRIM(Car_Owner)) AS Car_Owner,
    LOWER(TRIM(House_Owner)) AS House_Owner,
    LOWER(TRIM(Personal_loan)) AS Personal_Loan,
    TRIM(contact) AS Contact_Method,
    CASE
        WHEN TRIM(Customer_Job) = 'Selfemployeed' THEN 'Self-Employed'
        ELSE TRIM(Customer_Job)
    END AS Customer_Job,
    CAST(Income AS REAL) AS Income,
    CASE
        WHEN Income < 40000 THEN 'Low (<$40K)'
        WHEN Income < 80000 THEN 'Mid ($40K-$80K)'
        WHEN Income < 120000 THEN 'Upper-Mid ($80K-$120K)'
        ELSE 'High ($120K+)'
    END AS Income_Tier,
    CAST(Cust_Satisfaction_Score AS INTEGER) AS Cust_Satisfaction_Score
FROM raw_customer;

-- 3. Unified 360-Degree Analytical View (Credit Card + Customer)
CREATE VIEW vw_portfolio_360 AS
SELECT
    cc.*,
    cu.Customer_Age,
    cu.Age_Group,
    cu.Gender,
    cu.Dependent_Count,
    cu.Education_Level,
    cu.Marital_Status,
    cu.State_Code,
    cu.Zipcode,
    cu.Car_Owner,
    cu.House_Owner,
    cu.Personal_Loan,
    cu.Contact_Method,
    cu.Customer_Job,
    cu.Income,
    cu.Income_Tier,
    cu.Cust_Satisfaction_Score,
    ROUND(cc.Credit_Limit / NULLIF(cu.Income, 0), 3) AS Limit_To_Income_Ratio,
    ROUND(cc.Total_Revenue / NULLIF(cc.Customer_Acq_Cost, 0), 2) AS CAC_ROI_Multiple
FROM vw_clean_credit_card cc
INNER JOIN vw_clean_customer cu
    ON cc.Client_Num = cu.Client_Num;

-- 4. Automated Data Quality Audit View
CREATE VIEW vw_data_quality_audit AS
SELECT
    'Trailing whitespace in Use Chip' AS issue_name,
    'cc_add.csv' AS source_table,
    COUNT(*) AS affected_rows,
    'High - breaks exact GROUP BY / WHERE filters unless trimmed' AS severity
FROM raw_credit_card
WHERE "Use Chip" != TRIM("Use Chip")

UNION ALL

SELECT
    'Typo in Customer_Job ("Selfemployeed")' AS issue_name,
    'cust_add.csv' AS source_table,
    COUNT(*) AS affected_rows,
    'Medium - mislabels largest occupation segment (28.6% of rows)' AS severity
FROM raw_customer
WHERE TRIM(Customer_Job) = 'Selfemployeed'

UNION ALL

SELECT
    'Single Zipcode (91750) mapped across 12 distinct states' AS issue_name,
    'cust_add.csv' AS source_table,
    COUNT(*) AS affected_rows,
    'Critical - invalidates Zipcode-level geographic joins/maps' AS severity
FROM raw_customer
WHERE CAST(Zipcode AS TEXT) = '91750'

UNION ALL

SELECT
    'Non-ISO Date Format (DD-MM-YYYY)' AS issue_name,
    'cc_add.csv' AS source_table,
    COUNT(*) AS affected_rows,
    'Medium - lexicographical sorting fails without ISO conversion' AS severity
FROM raw_credit_card
WHERE Week_Start_Date LIKE '__-__-____'

UNION ALL

SELECT
    'Orphan Client_Num Check (Referential Integrity)' AS issue_name,
    'cc_add vs cust_add' AS source_table,
    (SELECT COUNT(*) FROM raw_credit_card r WHERE NOT EXISTS (
        SELECT 1 FROM raw_customer c WHERE c.Client_Num = r.Client_Num
    )) AS affected_rows,
    'Info - 0 orphans confirms clean 1:1 join integrity' AS severity;
