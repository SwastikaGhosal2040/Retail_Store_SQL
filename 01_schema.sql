-- =====================================================================
-- Retail Store Analytics | 01_schema.sql                     (MySQL 8.0)
-- Creates the database and tables, then loads the three CSV files.
--
-- Run order: 01_schema.sql -> 02_clean.sql -> 03_tests.sql -> 04_analysis.sql
--
-- BEFORE RUNNING
--   1. Allow local files on the server (once, needs an admin user):
--          SET GLOBAL local_infile = 1;
--   2. Allow them in the client:
--          MySQL Workbench: Edit Connection > Advanced > Others:
--                           OPT_LOCAL_INFILE=1      (then reconnect)
--          Command line:    mysql --local-infile=1 -u root -p
--   3. The paths below are relative to the repository folder. In Workbench,
--      replace them with full paths, using forward slashes, for example
--          'C:/projects/Retail_Store_SQL/data/Customer.csv'
--
-- Running this file again rebuilds every table in retail_store_sql.
-- =====================================================================

CREATE DATABASE IF NOT EXISTS retail_store_sql
  DEFAULT CHARACTER SET utf8mb4;

USE retail_store_sql;

-- Child table first, because of its foreign keys
DROP TABLE IF EXISTS transactions;
DROP TABLE IF EXISTS customer;
DROP TABLE IF EXISTS prod_cat_info;
DROP TABLE IF EXISTS transactions_stg;
DROP TABLE IF EXISTS customer_stg;
DROP TABLE IF EXISTS prod_cat_info_stg;

-- ---------------------------------------------------------------------
-- 1. Staging tables: every column is text, so no row fails on load
-- ---------------------------------------------------------------------
CREATE TABLE customer_stg (
  customer_id  VARCHAR(50),
  dob          VARCHAR(50),
  gender       VARCHAR(50),
  city_code    VARCHAR(50)
);

CREATE TABLE prod_cat_info_stg (
  prod_cat_code      VARCHAR(50),
  prod_cat           VARCHAR(50),
  prod_sub_cat_code  VARCHAR(50),
  prod_subcat        VARCHAR(50)
);

CREATE TABLE transactions_stg (
  transaction_id    VARCHAR(50),
  cust_id           VARCHAR(50),
  tran_date         VARCHAR(50),
  prod_subcat_code  VARCHAR(50),
  prod_cat_code     VARCHAR(50),
  qty               VARCHAR(50),
  rate              VARCHAR(50),
  tax               VARCHAR(50),
  total_amt         VARCHAR(50),
  store_type        VARCHAR(50)
);

-- ---------------------------------------------------------------------
-- 2. Clean tables: correct data types, keys and indexes
-- ---------------------------------------------------------------------
CREATE TABLE customer (
  customer_id      INT         NOT NULL,
  dob              DATE        NOT NULL,
  gender           CHAR(1)     NULL,      -- 2 customers have no gender
  city_code        INT         NULL,      -- 2 customers have no city
  age_at_data_end  INT         NULL,      -- age on the last transaction date
  PRIMARY KEY (customer_id)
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
  tran_key          INT            NOT NULL AUTO_INCREMENT,
  transaction_id    BIGINT         NOT NULL,
  cust_id           INT            NOT NULL,
  tran_date         DATE           NOT NULL,
  prod_subcat_code  INT            NOT NULL,
  prod_cat_code     INT            NOT NULL,
  qty               INT            NOT NULL,   -- negative for returns
  rate              DECIMAL(10,2)  NOT NULL,   -- negative for returns
  tax               DECIMAL(12,3)  NOT NULL,
  total_amt         DECIMAL(12,3)  NOT NULL,   -- negative for returns
  store_type        VARCHAR(20)    NOT NULL,
  is_return         TINYINT        NOT NULL,   -- 1 = return, 0 = sale
  PRIMARY KEY (tran_key),
  INDEX idx_transaction_id (transaction_id),
  INDEX idx_tran_date (tran_date),
  CONSTRAINT fk_tran_customer FOREIGN KEY (cust_id)
    REFERENCES customer (customer_id),
  CONSTRAINT fk_tran_product FOREIGN KEY (prod_cat_code, prod_subcat_code)
    REFERENCES prod_cat_info (prod_cat_code, prod_sub_cat_code)
);

-- ---------------------------------------------------------------------
-- 3. Load the raw CSV files into staging
--    (a Windows '\r' at the end of a line is removed in 02_clean.sql)
-- ---------------------------------------------------------------------
LOAD DATA LOCAL INFILE 'data/Customer.csv'
INTO TABLE customer_stg
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

LOAD DATA LOCAL INFILE 'data/prod_cat_info.csv'
INTO TABLE prod_cat_info_stg
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

LOAD DATA LOCAL INFILE 'data/Transactions.csv'
INTO TABLE transactions_stg
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

-- Expected: 5647, 23, 23053
SELECT 'customer_stg' AS table_name, COUNT(*) AS rows_loaded FROM customer_stg
UNION ALL
SELECT 'prod_cat_info_stg', COUNT(*) FROM prod_cat_info_stg
UNION ALL
SELECT 'transactions_stg', COUNT(*) FROM transactions_stg;
