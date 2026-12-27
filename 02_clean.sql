-- =====================================================================
-- Retail Store Analytics | 02_clean.sql                     (PostgreSQL)
-- Checks the raw data, then fills the clean tables from staging.
-- Safe to run again: the clean tables are emptied first.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. Look at the raw data before changing anything
-- ---------------------------------------------------------------------

-- 1a. Two date formats, both day first: 'dd-mm-yyyy' and 'd/m/yyyy'
SELECT CASE WHEN tran_date LIKE '%/%' THEN 'd/m/yyyy' ELSE 'dd-mm-yyyy' END AS date_format,
       COUNT(*) AS row_count
FROM transactions_stg
GROUP BY date_format
ORDER BY row_count DESC;

-- 1b. Missing values in the customer file
SELECT SUM(CASE WHEN COALESCE(gender, '') = ''    THEN 1 ELSE 0 END) AS blank_gender,
       SUM(CASE WHEN COALESCE(city_code, '') = '' THEN 1 ELSE 0 END) AS blank_city_code
FROM customer_stg;

-- 1c. Exact duplicate rows
SELECT (SELECT COUNT(*) FROM transactions_stg)
     - (SELECT COUNT(*) FROM (SELECT DISTINCT * FROM transactions_stg) AS d) AS duplicate_rows;

-- ---------------------------------------------------------------------
-- 2. Empty the clean tables
-- ---------------------------------------------------------------------
TRUNCATE TABLE transactions, customer, prod_cat_info RESTART IDENTITY;

-- ---------------------------------------------------------------------
-- 3. Products: cast the codes to numbers
-- ---------------------------------------------------------------------
INSERT INTO prod_cat_info (prod_cat_code, prod_cat, prod_sub_cat_code, prod_subcat)
SELECT prod_cat_code::INT,
       TRIM(prod_cat),
       prod_sub_cat_code::INT,
       TRIM(prod_subcat)
FROM prod_cat_info_stg;

-- ---------------------------------------------------------------------
-- 4. Customers: convert DOB to DATE, turn blanks into NULL
--    (reports show the NULLs as 'Unknown')
-- ---------------------------------------------------------------------
INSERT INTO customer (customer_id, dob, gender, city_code)
SELECT customer_id::INT,
       TO_DATE(dob, 'DD-MM-YYYY'),
       NULLIF(TRIM(gender), ''),
       NULLIF(TRIM(city_code), '')::INT
FROM customer_stg;

-- ---------------------------------------------------------------------
-- 5. Transactions: one date format, numeric types, no duplicates,
--    and a flag for returns
-- ---------------------------------------------------------------------
INSERT INTO transactions (transaction_id, cust_id, tran_date, prod_subcat_code, prod_cat_code,
                          qty, rate, tax, total_amt, store_type, is_return)
SELECT DISTINCT                                              -- drops exact duplicate rows
       transaction_id::BIGINT,
       cust_id::INT,
       TO_DATE(REPLACE(tran_date, '/', '-'), 'DD-MM-YYYY'),
       prod_subcat_code::INT,
       prod_cat_code::INT,
       qty::INT,
       rate::NUMERIC,
       tax::NUMERIC,
       total_amt::NUMERIC,
       TRIM(store_type),
       qty::INT < 0                                          -- returns have a negative quantity
FROM transactions_stg;

-- ---------------------------------------------------------------------
-- 6. Customer age on the last date in the data
-- ---------------------------------------------------------------------
UPDATE customer
SET age_at_data_end = EXTRACT(YEAR FROM AGE((SELECT MAX(tran_date) FROM transactions), dob));

-- ---------------------------------------------------------------------
-- 7. Result of the cleaning. Expected: 5647, 23, 23040
-- ---------------------------------------------------------------------
SELECT 'customer' AS table_name, COUNT(*) AS clean_rows FROM customer
UNION ALL
SELECT 'prod_cat_info', COUNT(*) FROM prod_cat_info
UNION ALL
SELECT 'transactions', COUNT(*) FROM transactions;
