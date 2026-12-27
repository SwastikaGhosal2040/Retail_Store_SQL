-- =====================================================================
-- Retail Store Analytics | 01_schema.sql                    (PostgreSQL)
-- Creates the tables and loads the three CSV files.
--
-- Run order: 01_schema.sql -> 02_clean.sql -> 03_tests.sql -> 04_analysis.sql
--
-- BEFORE RUNNING
--   1. Create an empty database (once):
--          CREATE DATABASE retail_store_sql;
--   2. Open psql on that database. In pgAdmin, right-click the database
--      and choose "PSQL Tool". (\copy is a psql command, so this file does
--      not run in pgAdmin's Query Tool. The other three files run in both.)
--   3. Go to the repository folder, using forward slashes, then run the file:
--          \cd 'C:/projects/Retail_Store_SQL'
--          \i 01_schema.sql
--
-- Running this file again rebuilds every table of the project.
-- =====================================================================

-- Dependent objects first
DROP VIEW  IF EXISTS v_rfm;
DROP TABLE IF EXISTS transactions;
DROP TABLE IF EXISTS customer;
DROP TABLE IF EXISTS prod_cat_info;
DROP TABLE IF EXISTS transactions_stg;
DROP TABLE IF EXISTS customer_stg;
DROP TABLE IF EXISTS prod_cat_info_stg;

-- ---------------------------------------------------------------------
-- 1. Staging tables: every column is TEXT, so no row fails on load
-- ---------------------------------------------------------------------
CREATE TABLE customer_stg (
  customer_id  TEXT,
  dob          TEXT,
  gender       TEXT,
  city_code    TEXT
);

CREATE TABLE prod_cat_info_stg (
  prod_cat_code      TEXT,
  prod_cat           TEXT,
  prod_sub_cat_code  TEXT,
  prod_subcat        TEXT
);

CREATE TABLE transactions_stg (
  transaction_id    TEXT,
  cust_id           TEXT,
  tran_date         TEXT,
  prod_subcat_code  TEXT,
  prod_cat_code     TEXT,
  qty               TEXT,
  rate              TEXT,
  tax               TEXT,
  total_amt         TEXT,
  store_type        TEXT
);

-- ---------------------------------------------------------------------
-- 2. Clean tables: correct data types, keys and indexes
-- ---------------------------------------------------------------------
CREATE TABLE customer (
  customer_id      INT         PRIMARY KEY,
  dob              DATE        NOT NULL,
  gender           VARCHAR(1),            -- 2 customers have no gender
  city_code        INT,                   -- 2 customers have no city
  age_at_data_end  INT                    -- age on the last transaction date
);

CREATE TABLE prod_cat_info (
  prod_cat_code      INT          NOT NULL,
  prod_cat           VARCHAR(50)  NOT NULL,
  prod_sub_cat_code  INT          NOT NULL,
  prod_subcat        VARCHAR(50)  NOT NULL,
  PRIMARY KEY (prod_cat_code, prod_sub_cat_code)   -- both columns identify a product
);

-- transaction_id is NOT unique (a return reuses the id of its sale),
-- so the table has its own surrogate key.
CREATE TABLE transactions (
  tran_key          SERIAL         PRIMARY KEY,
  transaction_id    BIGINT         NOT NULL,
  cust_id           INT            NOT NULL REFERENCES customer (customer_id),
  tran_date         DATE           NOT NULL,
  prod_subcat_code  INT            NOT NULL,
  prod_cat_code     INT            NOT NULL,
  qty               INT            NOT NULL,   -- negative for returns
  rate              NUMERIC(10,2)  NOT NULL,   -- negative for returns
  tax               NUMERIC(12,3)  NOT NULL,
  total_amt         NUMERIC(12,3)  NOT NULL,   -- negative for returns
  store_type        VARCHAR(20)    NOT NULL,
  is_return         BOOLEAN        NOT NULL,
  FOREIGN KEY (prod_cat_code, prod_subcat_code)
    REFERENCES prod_cat_info (prod_cat_code, prod_sub_cat_code)
);

CREATE INDEX idx_transaction_id ON transactions (transaction_id);
CREATE INDEX idx_tran_cust_id   ON transactions (cust_id);
CREATE INDEX idx_tran_date      ON transactions (tran_date);

-- ---------------------------------------------------------------------
-- 3. Load the raw CSV files into staging
-- ---------------------------------------------------------------------
\copy customer_stg FROM 'data/Customer.csv' CSV HEADER
\copy prod_cat_info_stg FROM 'data/prod_cat_info.csv' CSV HEADER
\copy transactions_stg FROM 'data/Transactions.csv' CSV HEADER

-- Expected: 5647, 23, 23053
SELECT 'customer_stg' AS table_name, COUNT(*) AS rows_loaded FROM customer_stg
UNION ALL
SELECT 'prod_cat_info_stg', COUNT(*) FROM prod_cat_info_stg
UNION ALL
SELECT 'transactions_stg', COUNT(*) FROM transactions_stg;
