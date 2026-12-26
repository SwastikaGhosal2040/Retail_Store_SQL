-- =====================================================================
-- Retail Store Analytics | 02_clean.sql                      (MySQL 8.0)
-- Checks the raw data, then fills the clean tables from staging.
-- Safe to run again: the clean tables are emptied first.
-- =====================================================================

USE retail_store_sql;

-- ---------------------------------------------------------------------
-- 1. Look at the raw data before changing anything
-- ---------------------------------------------------------------------

-- 1a. Two date formats, both day first: 'dd-mm-yyyy' and 'd/m/yyyy'
SELECT CASE WHEN tran_date LIKE '%/%' THEN 'd/m/yyyy' ELSE 'dd-mm-yyyy' END AS date_format,
       COUNT(*) AS row_count
FROM transactions_stg
GROUP BY date_format;

-- 1b. Missing values in the customer file
SELECT SUM(gender = '')                                  AS blank_gender,
       SUM(TRIM(TRAILING '\r' FROM city_code) = '')      AS blank_city_code
FROM customer_stg;

-- 1c. Exact duplicate rows
SELECT (SELECT COUNT(*) FROM transactions_stg)
     - (SELECT COUNT(*) FROM (SELECT DISTINCT * FROM transactions_stg) AS d) AS duplicate_rows;

-- ---------------------------------------------------------------------
-- 2. Empty the clean tables (child table first)
--    The WHERE on the key keeps Workbench's safe-update mode happy.
-- ---------------------------------------------------------------------
DELETE FROM transactions  WHERE tran_key > 0;
DELETE FROM customer      WHERE customer_id > 0;
DELETE FROM prod_cat_info WHERE prod_cat_code > 0;

-- ---------------------------------------------------------------------
-- 3. Products: cast the codes to numbers
-- ---------------------------------------------------------------------
INSERT INTO prod_cat_info (prod_cat_code, prod_cat, prod_sub_cat_code, prod_subcat)
SELECT CAST(prod_cat_code AS SIGNED),
       TRIM(prod_cat),
       CAST(prod_sub_cat_code AS SIGNED),
       TRIM(TRIM(TRAILING '\r' FROM prod_subcat))
FROM prod_cat_info_stg;

-- ---------------------------------------------------------------------
-- 4. Customers: convert DOB to DATE, turn blanks into NULL
--    (reports show the NULLs as 'Unknown')
-- ---------------------------------------------------------------------
INSERT INTO customer (customer_id, dob, gender, city_code)
SELECT CAST(customer_id AS SIGNED),
       STR_TO_DATE(dob, '%d-%m-%Y'),
       NULLIF(TRIM(gender), ''),
       CAST(NULLIF(TRIM(TRAILING '\r' FROM city_code), '') AS SIGNED)
FROM customer_stg;

-- ---------------------------------------------------------------------
-- 5. Transactions: one date format, numeric types, no duplicates,
--    and a flag for returns
-- ---------------------------------------------------------------------
INSERT INTO transactions (transaction_id, cust_id, tran_date, prod_subcat_code, prod_cat_code,
                          qty, rate, tax, total_amt, store_type, is_return)
SELECT DISTINCT                                              -- drops exact duplicate rows
       CAST(transaction_id AS SIGNED),
       CAST(cust_id AS SIGNED),
       STR_TO_DATE(REPLACE(tran_date, '/', '-'), '%d-%m-%Y'),
       CAST(prod_subcat_code AS SIGNED),
       CAST(prod_cat_code AS SIGNED),
       CAST(qty AS SIGNED),
       CAST(rate AS DECIMAL(10,2)),
       CAST(tax AS DECIMAL(12,3)),
       CAST(total_amt AS DECIMAL(12,3)),
       TRIM(TRIM(TRAILING '\r' FROM store_type)),
       CASE WHEN CAST(qty AS SIGNED) < 0 THEN 1 ELSE 0 END   -- returns have a negative quantity
FROM transactions_stg;

-- ---------------------------------------------------------------------
-- 6. Customer age on the last date in the data
-- ---------------------------------------------------------------------
SET @data_end = (SELECT MAX(tran_date) FROM transactions);

UPDATE customer
SET age_at_data_end = TIMESTAMPDIFF(YEAR, dob, @data_end)
WHERE customer_id > 0;

-- ---------------------------------------------------------------------
-- 7. Result of the cleaning. Expected: 5647, 23, 23040
-- ---------------------------------------------------------------------
SELECT 'customer' AS table_name, COUNT(*) AS clean_rows FROM customer
UNION ALL
SELECT 'prod_cat_info', COUNT(*) FROM prod_cat_info
UNION ALL
SELECT 'transactions', COUNT(*) FROM transactions;
