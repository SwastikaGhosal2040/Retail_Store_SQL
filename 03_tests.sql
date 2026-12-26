-- =====================================================================
-- Retail Store Analytics | 03_tests.sql                      (MySQL 8.0)
-- Part A: data tests. Each one compares an actual number with the expected one.
-- Part B: statistical tests, with the statistic calculated in SQL.
-- =====================================================================

USE retail_store_sql;

-- =====================================================================
-- PART A. DATA TESTS
-- =====================================================================
DROP TABLE IF EXISTS test_results;

CREATE TABLE test_results (
  test_no         INT           NOT NULL PRIMARY KEY,
  test_name       VARCHAR(100)  NOT NULL,
  expected_value  DECIMAL(18,3) NOT NULL,
  actual_value    DECIMAL(18,3) NOT NULL
);

-- T1. Row count after removing 13 duplicates from 23,053 rows
INSERT INTO test_results
SELECT 1, 'Transactions after removing duplicates', 23040, COUNT(*)
FROM transactions;

-- T2. Customer row count
INSERT INTO test_results
SELECT 2, 'Customers loaded', 5647, COUNT(*)
FROM customer;

-- T3. Every transaction belongs to a known customer
INSERT INTO test_results
SELECT 3, 'Orphan customers', 0, COUNT(*)
FROM transactions AS t
LEFT JOIN customer AS c ON c.customer_id = t.cust_id
WHERE c.customer_id IS NULL;

-- T4. Every transaction belongs to a known product (two-column join)
INSERT INTO test_results
SELECT 4, 'Orphan products', 0, COUNT(*)
FROM transactions AS t
LEFT JOIN prod_cat_info AS p
       ON p.prod_cat_code = t.prod_cat_code
      AND p.prod_sub_cat_code = t.prod_subcat_code
WHERE p.prod_cat_code IS NULL;

-- T5. On the raw data, the two-column join keeps the row count
INSERT INTO test_results
SELECT 5, 'Raw rows after the two-column product join', 23053, COUNT(*)
FROM transactions_stg AS t
JOIN prod_cat_info_stg AS p
  ON p.prod_cat_code = t.prod_cat_code
 AND p.prod_sub_cat_code = t.prod_subcat_code;

-- T6. A join on the subcategory code alone is wrong: it multiplies rows
INSERT INTO test_results
SELECT 6, 'Raw rows after a wrong one-column join', 57166, COUNT(*)
FROM transactions_stg AS t
JOIN prod_cat_info_stg AS p
  ON p.prod_sub_cat_code = t.prod_subcat_code;

-- T7. Tax is 10.5% of quantity x rate
INSERT INTO test_results
SELECT 7, 'Rows breaking the tax rule', 0, COUNT(*)
FROM transactions
WHERE ABS(tax - 0.105 * qty * rate) > 0.01;

-- T8. Total amount = quantity x rate + tax (stored as a negative for returns)
INSERT INTO test_results
SELECT 8, 'Rows breaking the amount rule', 0, COUNT(*)
FROM transactions
WHERE ABS(ABS(total_amt) - (ABS(qty * rate) + tax)) > 0.01;

-- T9. Returns have a negative amount and sales a positive one
INSERT INTO test_results
SELECT 9, 'Rows where quantity and amount signs differ', 0, COUNT(*)
FROM transactions
WHERE SIGN(qty) <> SIGN(total_amt);

-- T10. Every return should have a sale. 2 do not: a known data issue
INSERT INTO test_results
SELECT 10, 'Returns without a matching sale (known issue)', 2, COUNT(DISTINCT r.transaction_id)
FROM transactions AS r
LEFT JOIN transactions AS s
       ON s.transaction_id = r.transaction_id
      AND s.is_return = 0
WHERE r.is_return = 1
  AND s.transaction_id IS NULL;

-- T11. Net revenue = gross sales + returns
INSERT INTO test_results
SELECT 11, 'Net minus (gross + returns)', 0,
       SUM(total_amt)
     - (SUM(CASE WHEN is_return = 0 THEN total_amt ELSE 0 END)
      + SUM(CASE WHEN is_return = 1 THEN total_amt ELSE 0 END))
FROM transactions;

-- T12. All dates fall in the documented range
INSERT INTO test_results
SELECT 12, 'Dates outside 25 Jan 2011 - 28 Feb 2014', 0, COUNT(*)
FROM transactions
WHERE tran_date NOT BETWEEN '2011-01-25' AND '2014-02-28';

-- Test report: every row should say PASS
SELECT test_no, test_name, expected_value, actual_value,
       CASE WHEN expected_value = actual_value THEN 'PASS' ELSE 'FAIL' END AS status
FROM test_results
ORDER BY test_no;

-- Details for T10: the returns that have no sale
SELECT r.transaction_id, r.cust_id, r.tran_date, r.qty, r.total_amt, r.store_type
FROM transactions AS r
LEFT JOIN transactions AS s
       ON s.transaction_id = r.transaction_id
      AND s.is_return = 0
WHERE r.is_return = 1
  AND s.transaction_id IS NULL;

-- =====================================================================
-- PART B. STATISTICAL TESTS
-- MySQL has no p-value function, so each statistic is compared with
-- the critical value at the 5% significance level.
-- =====================================================================

-- S1. Chi-square test of independence
--     H0: the category mix does not depend on the store type
--     Degrees of freedom = (4 stores - 1) x (6 categories - 1) = 15
--     Critical value (5%, 15 df) = 24.996
WITH observed AS (
  SELECT store_type, prod_cat_code, COUNT(*) AS obs
  FROM transactions
  GROUP BY store_type, prod_cat_code
),
with_expected AS (
  SELECT obs,
         SUM(obs) OVER (PARTITION BY store_type)
       * SUM(obs) OVER (PARTITION BY prod_cat_code)
       / SUM(obs) OVER () AS expct
  FROM observed
)
SELECT ROUND(SUM(POWER(obs - expct, 2) / expct), 3) AS chi_square,
       24.996 AS critical_value,
       CASE WHEN SUM(POWER(obs - expct, 2) / expct) > 24.996
            THEN 'Reject H0' ELSE 'Fail to reject H0' END AS decision
FROM with_expected;

-- S2. Welch t-test
--     H0: male and female customers have the same average purchase value
--     Sales only. With samples this large the critical value is 1.96
WITH stats AS (
  SELECT c.gender,
         COUNT(*)               AS n,
         AVG(t.total_amt)       AS mean_amt,
         VAR_SAMP(t.total_amt)  AS var_amt
  FROM transactions AS t
  JOIN customer AS c ON c.customer_id = t.cust_id
  WHERE t.is_return = 0
    AND c.gender IS NOT NULL
  GROUP BY c.gender
)
SELECT ROUND(m.mean_amt, 2) AS male_avg,
       ROUND(f.mean_amt, 2) AS female_avg,
       ROUND((m.mean_amt - f.mean_amt) / SQRT(m.var_amt / m.n + f.var_amt / f.n), 3) AS t_statistic,
       1.96 AS critical_value,
       CASE WHEN ABS((m.mean_amt - f.mean_amt) / SQRT(m.var_amt / m.n + f.var_amt / f.n)) > 1.96
            THEN 'Reject H0' ELSE 'Fail to reject H0' END AS decision
FROM stats AS m
JOIN stats AS f ON m.gender = 'M' AND f.gender = 'F';
