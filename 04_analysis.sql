-- =====================================================================
-- Retail Store Analytics | 04_analysis.sql                  (PostgreSQL)
--
--   Section A  Q1  - Q3    Data preparation
--   Section B  Q4  - Q16   Business questions
--   Section C  Q17 - Q21   Advanced SQL (window functions, RFM, cohort)
--   Section D  Q22 - Q25   Management summary
--
-- Terms used below (all amounts include tax):
--   gross sales = total of sale rows (NOT is_return)
--   returns     = total of return rows (is_return), a negative number
--   net revenue = gross sales + returns
-- =====================================================================

-- =====================================================================
-- SECTION A. DATA PREPARATION
-- =====================================================================

-- Q1. How many rows are in each table, and how many transactions are returns?
SELECT (SELECT COUNT(*) FROM customer)                          AS customers,
       (SELECT COUNT(*) FROM prod_cat_info)                     AS products,
       (SELECT COUNT(*) FROM transactions)                      AS transactions,
       (SELECT COUNT(*) FROM transactions WHERE is_return)  AS return_transactions;

-- Q2. What time range does the data cover, in days, months and years?
SELECT MIN(tran_date)                                         AS first_date,
       MAX(tran_date)                                         AS last_date,
       MAX(tran_date) - MIN(tran_date)                        AS days_covered,
       EXTRACT(YEAR  FROM AGE(MAX(tran_date), MIN(tran_date))) * 12
     + EXTRACT(MONTH FROM AGE(MAX(tran_date), MIN(tran_date))) AS full_months,
       EXTRACT(YEAR  FROM AGE(MAX(tran_date), MIN(tran_date))) AS full_years
FROM transactions;

-- Q3. Which category does the subcategory "DIY" belong to?
SELECT prod_cat, prod_subcat
FROM prod_cat_info
WHERE prod_subcat = 'DIY';

-- =====================================================================
-- SECTION B. BUSINESS QUESTIONS
-- =====================================================================

-- Q4. Which channel is used the most?
SELECT store_type,
       COUNT(*) AS transactions,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_transactions
FROM transactions
GROUP BY store_type
ORDER BY transactions DESC;

-- Q5a. How many male and female customers are there?
SELECT COALESCE(gender, 'Unknown') AS gender,
       COUNT(*) AS customers
FROM customer
GROUP BY COALESCE(gender, 'Unknown')
ORDER BY customers DESC;

-- Q5b. Which city has the most customers?
SELECT city_code, COUNT(*) AS customers
FROM customer
WHERE city_code IS NOT NULL
GROUP BY city_code
ORDER BY customers DESC
LIMIT 1;

-- Q6a. Which subcategories are in Books?
SELECT prod_subcat
FROM prod_cat_info
WHERE prod_cat = 'Books'
ORDER BY prod_subcat;

-- Q6b. What is the largest quantity ever ordered in one transaction?
SELECT MAX(qty) AS max_quantity
FROM transactions;

-- Q7. What is the net revenue from Electronics and Books?
SELECT COALESCE(p.prod_cat, 'Both together') AS prod_cat,
       ROUND(SUM(t.total_amt), 2) AS net_revenue
FROM transactions AS t
JOIN prod_cat_info AS p
  ON p.prod_cat_code = t.prod_cat_code
 AND p.prod_sub_cat_code = t.prod_subcat_code
WHERE p.prod_cat IN ('Electronics', 'Books')
GROUP BY ROLLUP (p.prod_cat)
ORDER BY p.prod_cat NULLS LAST;

-- Q8. Which customers have more than 10 purchases, not counting returns?
SELECT cust_id, COUNT(*) AS purchases
FROM transactions
WHERE NOT is_return
GROUP BY cust_id
HAVING COUNT(*) > 10
ORDER BY purchases DESC, cust_id;

-- Q9. What is the net revenue from Electronics and Clothing at Flagship stores?
SELECT ROUND(SUM(t.total_amt), 2) AS net_revenue
FROM transactions AS t
JOIN prod_cat_info AS p
  ON p.prod_cat_code = t.prod_cat_code
 AND p.prod_sub_cat_code = t.prod_subcat_code
WHERE p.prod_cat IN ('Electronics', 'Clothing')
  AND t.store_type = 'Flagship store';

-- Q10. What is the net revenue from male customers in Electronics, by subcategory?
SELECT p.prod_subcat,
       ROUND(SUM(t.total_amt), 2) AS net_revenue
FROM transactions AS t
JOIN customer AS c
  ON c.customer_id = t.cust_id
JOIN prod_cat_info AS p
  ON p.prod_cat_code = t.prod_cat_code
 AND p.prod_sub_cat_code = t.prod_subcat_code
WHERE c.gender = 'M'
  AND p.prod_cat = 'Electronics'
GROUP BY p.prod_subcat
ORDER BY net_revenue DESC;

-- Q11. What share of all sales and of all returns comes from each of the
--      top 5 subcategories by sales?
--      (grouped by category too, because names like "Women" repeat)
WITH subcat AS (
  SELECT p.prod_cat,
         p.prod_subcat,
         SUM(CASE WHEN NOT t.is_return THEN t.total_amt ELSE 0 END) AS sales,
         SUM(CASE WHEN t.is_return THEN t.total_amt ELSE 0 END) AS returns_amt
  FROM transactions AS t
  JOIN prod_cat_info AS p
    ON p.prod_cat_code = t.prod_cat_code
   AND p.prod_sub_cat_code = t.prod_subcat_code
  GROUP BY p.prod_cat, p.prod_subcat
)
SELECT prod_cat,
       prod_subcat,
       ROUND(100 * sales / SUM(sales) OVER (), 2)             AS pct_of_sales,
       ROUND(100 * returns_amt / SUM(returns_amt) OVER (), 2) AS pct_of_returns
FROM subcat
ORDER BY sales DESC
LIMIT 5;

-- Q12. What is the net revenue from customers aged 25-35 in the last 30 days
--      of the data? The last transaction date is used as "today".
SELECT ROUND(SUM(t.total_amt), 2) AS net_revenue
FROM transactions AS t
JOIN customer AS c ON c.customer_id = t.cust_id
WHERE c.age_at_data_end BETWEEN 25 AND 35
  AND t.tran_date > (SELECT MAX(tran_date) FROM transactions) - INTERVAL '30 days';

-- Q13. Which category had the highest value of returns in the last 3 months?
SELECT p.prod_cat,
       ROUND(ABS(SUM(t.total_amt)), 2) AS return_value
FROM transactions AS t
JOIN prod_cat_info AS p
  ON p.prod_cat_code = t.prod_cat_code
 AND p.prod_sub_cat_code = t.prod_subcat_code
WHERE t.is_return
  AND t.tran_date > (SELECT MAX(tran_date) FROM transactions) - INTERVAL '3 months'
GROUP BY p.prod_cat
ORDER BY return_value DESC
LIMIT 1;

-- Q14. Which store type sells the most, by value and by quantity? (sales only)
SELECT store_type,
       ROUND(SUM(total_amt), 2)                   AS gross_sales,
       SUM(qty)                                   AS units_sold,
       RANK() OVER (ORDER BY SUM(total_amt) DESC) AS rank_by_value,
       RANK() OVER (ORDER BY SUM(qty) DESC)       AS rank_by_quantity
FROM transactions
WHERE NOT is_return
GROUP BY store_type
ORDER BY rank_by_value;

-- Q15. Which categories have an average transaction value above the overall average?
--      (net: returns are included)
SELECT p.prod_cat,
       ROUND(AVG(t.total_amt), 2) AS avg_revenue,
       ROUND((SELECT AVG(total_amt) FROM transactions), 2) AS overall_avg
FROM transactions AS t
JOIN prod_cat_info AS p
  ON p.prod_cat_code = t.prod_cat_code
 AND p.prod_sub_cat_code = t.prod_subcat_code
GROUP BY p.prod_cat
HAVING AVG(t.total_amt) > (SELECT AVG(total_amt) FROM transactions)
ORDER BY avg_revenue DESC;

-- Q16. For the top 5 categories by quantity sold, what are the average and
--      total net revenue of each subcategory?
WITH top_categories AS (
  SELECT prod_cat_code
  FROM transactions
  WHERE NOT is_return
  GROUP BY prod_cat_code
  ORDER BY SUM(qty) DESC
  LIMIT 5
)
SELECT p.prod_cat,
       p.prod_subcat,
       ROUND(AVG(t.total_amt), 2) AS avg_revenue,
       ROUND(SUM(t.total_amt), 2) AS total_revenue
FROM transactions AS t
JOIN top_categories AS tc
  ON tc.prod_cat_code = t.prod_cat_code
JOIN prod_cat_info AS p
  ON p.prod_cat_code = t.prod_cat_code
 AND p.prod_sub_cat_code = t.prod_subcat_code
GROUP BY p.prod_cat, p.prod_subcat
ORDER BY p.prod_cat, total_revenue DESC;

-- =====================================================================
-- SECTION C. ADVANCED SQL
-- =====================================================================

-- Q17. Who are the top 3 customers by net spend in each city?
WITH customer_spend AS (
  SELECT c.city_code,
         c.customer_id,
         SUM(t.total_amt) AS net_spend
  FROM transactions AS t
  JOIN customer AS c ON c.customer_id = t.cust_id
  WHERE c.city_code IS NOT NULL
  GROUP BY c.city_code, c.customer_id
),
ranked AS (
  SELECT city_code,
         customer_id,
         net_spend,
         RANK() OVER (PARTITION BY city_code ORDER BY net_spend DESC) AS city_rank
  FROM customer_spend
)
SELECT city_code, city_rank, customer_id, ROUND(net_spend, 2) AS net_spend
FROM ranked
WHERE city_rank <= 3
ORDER BY city_code, city_rank;

-- Q18. How does net revenue change from month to month?
--      Two months are incomplete, so do not read their growth as real:
--      January 2011 starts on the 25th, and very few rows exist after 20 February 2014.
WITH monthly AS (
  SELECT TO_CHAR(tran_date, 'YYYY-MM') AS sales_month,
         SUM(total_amt) AS net_revenue
  FROM transactions
  GROUP BY TO_CHAR(tran_date, 'YYYY-MM')
)
SELECT sales_month,
       ROUND(net_revenue, 2) AS net_revenue,
       ROUND(LAG(net_revenue) OVER (ORDER BY sales_month), 2) AS previous_month,
       ROUND(100 * (net_revenue - LAG(net_revenue) OVER (ORDER BY sales_month))
                 / LAG(net_revenue) OVER (ORDER BY sales_month), 1) AS growth_pct
FROM monthly
ORDER BY sales_month;

-- Q19. RFM segmentation: which customers should marketing target?
--      Recency   = days since the last purchase
--      Frequency = number of purchases
--      Monetary  = net spend
--      NTILE(5) gives each a score from 1 (worst) to 5 (best).
--      cust_id breaks ties, so the scores are the same on every run.
CREATE OR REPLACE VIEW v_rfm AS
WITH base AS (
  SELECT cust_id,
         (SELECT MAX(tran_date) FROM transactions)
       - MAX(CASE WHEN NOT is_return THEN tran_date END)           AS recency_days,
         SUM(CASE WHEN NOT is_return THEN 1 ELSE 0 END)            AS frequency,
         SUM(total_amt)                                            AS monetary
  FROM transactions
  GROUP BY cust_id
  HAVING SUM(CASE WHEN NOT is_return THEN 1 ELSE 0 END) > 0
),
scored AS (
  SELECT cust_id, recency_days, frequency, monetary,
         NTILE(5) OVER (ORDER BY recency_days DESC, cust_id) AS r_score,
         NTILE(5) OVER (ORDER BY frequency, cust_id)         AS f_score,
         NTILE(5) OVER (ORDER BY monetary, cust_id)          AS m_score
  FROM base
)
SELECT cust_id, recency_days, frequency, monetary, r_score, f_score, m_score,
       CASE
         WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champions'
         WHEN r_score >= 3 AND f_score + m_score >= 6        THEN 'Loyal'
         WHEN r_score <= 2 AND f_score + m_score >= 6        THEN 'At-risk'
         WHEN r_score <= 2                                   THEN 'Lost'
         ELSE 'Occasional'                 -- bought recently, but little so far
       END AS segment
FROM scored;

-- Q19a. Size and value of each segment
SELECT segment,
       COUNT(*)                                               AS customers,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)       AS pct_customers,
       ROUND(AVG(recency_days), 0)                            AS avg_recency_days,
       ROUND(AVG(frequency), 1)                               AS avg_purchases,
       ROUND(AVG(monetary), 2)                                AS avg_net_spend,
       ROUND(100 * SUM(monetary) / SUM(SUM(monetary)) OVER (), 1) AS pct_net_revenue
FROM v_rfm
GROUP BY segment
ORDER BY avg_net_spend DESC;

-- Q19b. The 10 most valuable at-risk customers, to contact first
SELECT cust_id, recency_days, frequency, ROUND(monetary, 2) AS net_spend
FROM v_rfm
WHERE segment = 'At-risk'
ORDER BY monetary DESC
LIMIT 10;

-- Q20. What is the return rate of each category, by count and by value?
SELECT p.prod_cat,
       SUM(CASE WHEN t.qty > 0 THEN 1 ELSE 0 END) AS sales_count,
       SUM(CASE WHEN t.qty < 0 THEN 1 ELSE 0 END) AS return_count,
       ROUND(100 * SUM(CASE WHEN t.qty < 0 THEN 1 ELSE 0 END)::NUMERIC
                 / SUM(CASE WHEN t.qty > 0 THEN 1 ELSE 0 END), 1) AS return_rate_pct,
       ROUND(100 * ABS(SUM(CASE WHEN t.qty < 0 THEN t.total_amt ELSE 0 END))
                 / SUM(CASE WHEN t.qty > 0 THEN t.total_amt ELSE 0 END), 1) AS return_value_pct
FROM transactions AS t
JOIN prod_cat_info AS p
  ON p.prod_cat_code = t.prod_cat_code
 AND p.prod_sub_cat_code = t.prod_subcat_code
GROUP BY p.prod_cat
ORDER BY return_rate_pct DESC, return_value_pct DESC;

-- Q21. Cohort analysis: of the customers who first bought in a given month,
--      what percentage bought again 1, 2, 3, 6 and 12 months later?
--      NULL means that month is after the end of the data.
WITH purchases AS (
  SELECT DISTINCT cust_id,
         DATE_TRUNC('month', tran_date)::DATE AS purchase_month
  FROM transactions
  WHERE NOT is_return
),
cohorts AS (
  SELECT cust_id, MIN(purchase_month) AS cohort_month
  FROM purchases
  GROUP BY cust_id
),
activity AS (
  SELECT c.cohort_month,
         (EXTRACT(YEAR FROM p.purchase_month) - EXTRACT(YEAR FROM c.cohort_month)) * 12
       + EXTRACT(MONTH FROM p.purchase_month) - EXTRACT(MONTH FROM c.cohort_month) AS month_no,
         COUNT(*) AS active_customers
  FROM cohorts AS c
  JOIN purchases AS p ON p.cust_id = c.cust_id
  GROUP BY c.cohort_month, month_no
),
last_month AS (
  SELECT MAX(purchase_month) AS data_end FROM purchases
),
pivoted AS (
  SELECT cohort_month,
         (EXTRACT(YEAR FROM data_end) - EXTRACT(YEAR FROM cohort_month)) * 12
       + EXTRACT(MONTH FROM data_end) - EXTRACT(MONTH FROM cohort_month) AS months_observed,
         SUM(CASE WHEN month_no = 0  THEN active_customers ELSE 0 END) AS m0,
         SUM(CASE WHEN month_no = 1  THEN active_customers ELSE 0 END) AS m1,
         SUM(CASE WHEN month_no = 2  THEN active_customers ELSE 0 END) AS m2,
         SUM(CASE WHEN month_no = 3  THEN active_customers ELSE 0 END) AS m3,
         SUM(CASE WHEN month_no = 6  THEN active_customers ELSE 0 END) AS m6,
         SUM(CASE WHEN month_no = 12 THEN active_customers ELSE 0 END) AS m12
  FROM activity
  CROSS JOIN last_month
  GROUP BY cohort_month, data_end
)
SELECT TO_CHAR(cohort_month, 'YYYY-MM') AS cohort,
       m0 AS new_customers,
       CASE WHEN months_observed >= 1  THEN ROUND(100 * m1  / m0, 1) END AS month_1_pct,
       CASE WHEN months_observed >= 2  THEN ROUND(100 * m2  / m0, 1) END AS month_2_pct,
       CASE WHEN months_observed >= 3  THEN ROUND(100 * m3  / m0, 1) END AS month_3_pct,
       CASE WHEN months_observed >= 6  THEN ROUND(100 * m6  / m0, 1) END AS month_6_pct,
       CASE WHEN months_observed >= 12 THEN ROUND(100 * m12 / m0, 1) END AS month_12_pct
FROM pivoted
ORDER BY cohort_month;

-- =====================================================================
-- SECTION D. MANAGEMENT SUMMARY
-- =====================================================================

-- Q22. What are gross sales, returns and net revenue?
SELECT ROUND(SUM(CASE WHEN NOT is_return THEN total_amt ELSE 0 END), 2) AS gross_sales,
       ROUND(SUM(CASE WHEN is_return THEN total_amt ELSE 0 END), 2) AS returns_amt,
       ROUND(SUM(total_amt), 2) AS net_revenue,
       ROUND(100 * ABS(SUM(CASE WHEN is_return THEN total_amt ELSE 0 END))
                 / SUM(CASE WHEN NOT is_return THEN total_amt ELSE 0 END), 1) AS returns_pct_of_gross
FROM transactions;

-- Q23. How is net revenue trending by year? (2014 has January and February only)
SELECT EXTRACT(YEAR FROM tran_date) AS sales_year,
       ROUND(SUM(total_amt), 2) AS net_revenue
FROM transactions
GROUP BY EXTRACT(YEAR FROM tran_date)
ORDER BY sales_year;

-- Q24a. Net revenue by channel
SELECT store_type,
       COUNT(*) AS transactions,
       ROUND(SUM(total_amt), 2) AS net_revenue,
       ROUND(100 * SUM(total_amt) / SUM(SUM(total_amt)) OVER (), 1) AS pct_of_net
FROM transactions
GROUP BY store_type
ORDER BY net_revenue DESC;

-- Q24b. Net revenue by category
SELECT p.prod_cat,
       ROUND(SUM(t.total_amt), 2) AS net_revenue,
       ROUND(100 * SUM(t.total_amt) / SUM(SUM(t.total_amt)) OVER (), 1) AS pct_of_net
FROM transactions AS t
JOIN prod_cat_info AS p
  ON p.prod_cat_code = t.prod_cat_code
 AND p.prod_sub_cat_code = t.prod_subcat_code
GROUP BY p.prod_cat
ORDER BY net_revenue DESC;

-- Q24c. Top 5 subcategories by net revenue
SELECT p.prod_cat, p.prod_subcat,
       ROUND(SUM(t.total_amt), 2) AS net_revenue
FROM transactions AS t
JOIN prod_cat_info AS p
  ON p.prod_cat_code = t.prod_cat_code
 AND p.prod_sub_cat_code = t.prod_subcat_code
GROUP BY p.prod_cat, p.prod_subcat
ORDER BY net_revenue DESC
LIMIT 5;

-- Q25. Which age groups do customers and revenue come from?
SELECT CASE
         WHEN c.age_at_data_end < 25 THEN 'Under 25'
         WHEN c.age_at_data_end <= 35 THEN '25-35'
         ELSE 'Over 35'
       END AS age_group,
       COUNT(DISTINCT c.customer_id) AS customers,
       ROUND(COALESCE(SUM(t.total_amt), 0), 2) AS net_revenue,
       MIN(c.age_at_data_end) AS youngest,
       MAX(c.age_at_data_end) AS oldest
FROM customer AS c
LEFT JOIN transactions AS t ON t.cust_id = c.customer_id
GROUP BY age_group
ORDER BY youngest;
