/* PhonePe UPI Transaction Analysis (MySQL)
   Counts use ALL payment attempts.
   Money figures use SUCCESSFUL payments only. */

USE sales_db;

-- =============================================
-- 1. GET TO KNOW THE DATA
-- =============================================

-- What does the table look like?
DESCRIBE phonepe;
SELECT * FROM phonepe LIMIT 10;

-- How many records do we have?
SELECT COUNT(*) AS total_records FROM phonepe;

-- Is any transaction ID repeated?
SELECT Transaction_ID, COUNT(*) AS times_seen
FROM phonepe
GROUP BY Transaction_ID
HAVING COUNT(*) > 1;

-- =============================================
-- 2. CHECK DATA QUALITY
-- =============================================

-- How many values are missing in each column?
SELECT
  SUM(Transaction_ID IS NULL)      AS transaction_id,
  SUM(Transaction_Date IS NULL)    AS date_,
  SUM(Transaction_Time IS NULL)    AS time_,
  SUM(UPI_App IS NULL)             AS upi_app,
  SUM(Customer_ID IS NULL)         AS customer_id,
  SUM(Age_Group IS NULL)           AS age_group,
  SUM(Gender IS NULL)              AS gender,
  SUM(State IS NULL)               AS state,
  SUM(City IS NULL)                AS city,
  SUM(Merchant_Name IS NULL)       AS merchant_name,
  SUM(Merchant_Category IS NULL)   AS category,
  SUM(Transaction_Type IS NULL)    AS transaction_type,
  SUM(Payment_Mode IS NULL)        AS payment_mode,
  SUM(Bank_Name IS NULL)           AS bank_name,
  SUM(Amount_INR IS NULL)          AS amount,
  SUM(Cashback_INR IS NULL)        AS cashback,
  SUM(Transaction_Fee_INR IS NULL) AS fee,
  SUM(Status IS NULL)              AS status_,
  SUM(Failure_Reason IS NULL)      AS failure_reason,
  SUM(Device_OS IS NULL)           AS device_os,
  SUM(Risk_Score IS NULL)          AS risk_score,
  SUM(Is_Suspected_Fraud IS NULL)  AS fraud_flag
FROM phonepe;

-- Are any states or cities just empty text?
SELECT * FROM phonepe WHERE TRIM(State) = '' OR TRIM(City) = '';

-- Which statuses have no failure reason?
SELECT Status, COUNT(*) AS total
FROM phonepe
WHERE Failure_Reason IS NULL OR TRIM(Failure_Reason) = ''
GROUP BY Status;

-- Problem: failed payments with no reason
SELECT * FROM phonepe
WHERE Status = 'Failed'
  AND (Failure_Reason IS NULL OR TRIM(Failure_Reason) = '');

-- Problem: successful payments that have a failure reason
SELECT * FROM phonepe
WHERE Status = 'Success' AND TRIM(Failure_Reason) <> '';

-- A shortcut for successful payments only
CREATE OR REPLACE VIEW successful AS
SELECT * FROM phonepe WHERE Status = 'Success';

-- =============================================
-- 3. HEADLINE NUMBERS
-- =============================================

SELECT COUNT(*) AS total_attempts,
       COUNT(DISTINCT Customer_ID) AS unique_customers,
       ROUND(SUM(Status = 'Success') * 100 / COUNT(*), 2) AS success_rate
FROM phonepe;

-- Payment value, average payment, cashback and fees
SELECT ROUND(SUM(Amount_INR), 2)          AS total_value,
       ROUND(AVG(Amount_INR), 2)          AS average_payment,
       ROUND(SUM(Cashback_INR), 2)        AS total_cashback,
       ROUND(SUM(Transaction_Fee_INR), 2) AS total_fees
FROM successful;

-- =============================================
-- 4. TRENDS OVER TIME
-- =============================================

-- Attempts and value for each day
SELECT Transaction_Date,
       COUNT(*) AS attempts,
       ROUND(SUM(IF(Status = 'Success', Amount_INR, 0)), 2) AS value
FROM phonepe
GROUP BY Transaction_Date
ORDER BY Transaction_Date;

-- Which weekday brings the most money?
SELECT DAYNAME(Transaction_Date) AS day_name,
       ROUND(SUM(Amount_INR), 2) AS value
FROM successful
GROUP BY day_name
ORDER BY FIELD(day_name, 'Monday','Tuesday','Wednesday',
               'Thursday','Friday','Saturday','Sunday');

-- =============================================
-- 5. CUSTOMERS
-- =============================================

-- How do age groups differ?
SELECT Age_Group,
       COUNT(*) AS payments,
       ROUND(SUM(Amount_INR), 2) AS value,
       ROUND(AVG(Amount_INR), 2) AS average_payment
FROM successful
GROUP BY Age_Group
ORDER BY value DESC;

-- How do genders differ?
SELECT Gender, COUNT(*) AS payments, ROUND(SUM(Amount_INR), 2) AS value
FROM successful
GROUP BY Gender;

-- Who are the top 10 spenders?
SELECT Customer_ID, ROUND(SUM(Amount_INR), 2) AS total_spent
FROM successful
GROUP BY Customer_ID
ORDER BY total_spent DESC
LIMIT 10;

-- =============================================
-- 6. MERCHANTS, APPS AND BANKS
-- =============================================

-- Top 10 merchants by value
SELECT Merchant_Name, COUNT(*) AS payments, ROUND(SUM(Amount_INR), 2) AS value
FROM successful
GROUP BY Merchant_Name
ORDER BY value DESC
LIMIT 10;

-- Top 10 merchants by number of attempts
SELECT Merchant_Name, COUNT(*) AS attempts
FROM phonepe
GROUP BY Merchant_Name
ORDER BY attempts DESC
LIMIT 10;

-- Which categories do best?
SELECT Merchant_Category,
       COUNT(*) AS payments,
       ROUND(SUM(Amount_INR), 2)   AS value,
       ROUND(AVG(Amount_INR), 2)   AS average_payment,
       ROUND(SUM(Cashback_INR), 2) AS cashback
FROM successful
GROUP BY Merchant_Category
ORDER BY value DESC;

-- Which UPI apps are used most and fail least?
SELECT UPI_App,
       COUNT(*) AS attempts,
       SUM(Status = 'Success') AS successful_payments,
       ROUND(SUM(Status = 'Success') * 100 / COUNT(*), 2) AS success_rate,
       ROUND(SUM(IF(Status = 'Success', Amount_INR, 0)), 2) AS value
FROM phonepe
GROUP BY UPI_App
ORDER BY success_rate DESC;

-- Same question for banks
SELECT Bank_Name,
       COUNT(*) AS attempts,
       SUM(Status = 'Success') AS successful_payments,
       ROUND(SUM(Status = 'Success') * 100 / COUNT(*), 2) AS success_rate,
       ROUND(SUM(IF(Status = 'Success', Amount_INR, 0)), 2) AS value
FROM phonepe
GROUP BY Bank_Name
ORDER BY success_rate DESC;

-- Which payment mode moves the most money?
SELECT Payment_Mode, ROUND(SUM(Amount_INR), 2) AS value
FROM successful
GROUP BY Payment_Mode
ORDER BY value DESC;

-- =============================================
-- 7. STATES AND CITIES
-- =============================================

SELECT State,
       COUNT(*) AS attempts,
       COUNT(DISTINCT Customer_ID) AS customers,
       ROUND(SUM(IF(Status = 'Success', Amount_INR, 0)), 2) AS value,
       ROUND(AVG(IF(Status = 'Success', Amount_INR, NULL)), 2) AS average_payment
FROM phonepe
GROUP BY State
ORDER BY value DESC;

-- Top 10 cities by value
SELECT City, ROUND(SUM(Amount_INR), 2) AS value
FROM successful
GROUP BY City
ORDER BY value DESC
LIMIT 10;

-- Top 10 cities by number of attempts
SELECT City, COUNT(*) AS attempts
FROM phonepe
GROUP BY City
ORDER BY attempts DESC
LIMIT 10;

-- Which UPI app leads in each state?
SELECT State, UPI_App, ROUND(SUM(Amount_INR), 2) AS value
FROM successful
GROUP BY State, UPI_App
ORDER BY State, value DESC;

-- What is the number one category in each state?
WITH category_value AS (
  SELECT State, Merchant_Category, SUM(Amount_INR) AS value
  FROM successful
  GROUP BY State, Merchant_Category
),
ranked AS (
  SELECT *,
         DENSE_RANK() OVER (PARTITION BY State ORDER BY value DESC) AS position_
  FROM category_value
)
SELECT State, Merchant_Category, value
FROM ranked
WHERE position_ = 1;

-- =============================================
-- 8. FRAUD, RISK AND FAILURES
-- =============================================

-- What share of attempts is suspected fraud?
SELECT COUNT(*) AS attempts,
       SUM(Is_Suspected_Fraud = 'Yes') AS suspected,
       ROUND(SUM(Is_Suspected_Fraud = 'Yes') * 100 / COUNT(*), 2) AS suspected_pct
FROM phonepe;

-- Where are suspected cases found?
SELECT State, COUNT(*) AS suspected FROM phonepe
WHERE Is_Suspected_Fraud = 'Yes' GROUP BY State ORDER BY suspected DESC;

SELECT UPI_App, COUNT(*) AS suspected FROM phonepe
WHERE Is_Suspected_Fraud = 'Yes' GROUP BY UPI_App ORDER BY suspected DESC;

SELECT Bank_Name, COUNT(*) AS suspected FROM phonepe
WHERE Is_Suspected_Fraud = 'Yes' GROUP BY Bank_Name ORDER BY suspected DESC;

-- High-risk transactions (score 80 or more)
SELECT Transaction_ID, Customer_ID, Amount_INR, Risk_Score
FROM phonepe
WHERE Risk_Score >= 80
ORDER BY Risk_Score DESC;

-- Average risk score by state
SELECT State, ROUND(AVG(Risk_Score), 2) AS average_risk
FROM phonepe
GROUP BY State
ORDER BY average_risk DESC;

-- Why do payments fail?
SELECT Failure_Reason, COUNT(*) AS total
FROM phonepe
WHERE Status = 'Failed'
GROUP BY Failure_Reason
ORDER BY total DESC;

-- How many payments are in each status?
SELECT Status, COUNT(*) AS total
FROM phonepe
GROUP BY Status;