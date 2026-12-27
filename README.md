# Retail Store Sales Analysis with SQL

A PostgreSQL project by **Swastika Ghosal**. It turns three raw CSV files into a tested database, then uses SQL to study three years of sales, returns and customers.

This project is based on a course project brief. The data is the public Retail Shop Case Study ([Kaggle](https://www.kaggle.com/datasets/amark720/retail-shop-case-study-dataset), [GitHub mirror](https://github.com/mrinalcs/sql-retail-data-analysis)).

---

## 1. Project description

The store in this case study sells six product categories through four channels: an online shop, flagship stores, MBR outlets and TeleShop. Its sales records are spread over three files, with mixed date styles, repeated rows, and returns stored next to sales.

The project has two goals:

- **Build data that can be trusted:** load it, clean it, and prove with tests that it is correct.
- **Explain the business with it:** answer 25 questions, from simple counts to customer segmentation.

The answers are meant to help with four decisions:

| Decision | What the analysis provides |
|---|---|
| Where to invest | Revenue by channel, category and year |
| Which customers to contact | Top spenders per city and RFM segments |
| How to cut losses | Return rates by category |
| Whether customers come back | Monthly growth and cohort analysis |

## 2. Dataset

| File | One row is | Rows |
|---|---|---|
| `Customer.csv` | A customer, with date of birth, gender and city number | 5,647 |
| `Transactions.csv` | A sale or a return | 23,053 |
| `prod_cat_info.csv` | A category and subcategory pair | 23 |

[DATA_PROFILE.md](DATA_PROFILE.md) explains every column.

**How the tables connect**

- Each transaction belongs to one customer, through the customer number.
- Each transaction belongs to one product, through the category code **and** the subcategory code. Subcategory codes repeat across categories, so joining on that code alone gives wrong totals.

---

## 3. Data cleaning (SQL, PostgreSQL syntax)

The CSV files first go into staging tables where every column is text. `02_clean.sql` then checks them and fills the final tables. This is the step for transactions:

```sql
WITH unique_rows AS (
  SELECT DISTINCT * FROM transactions_stg
),
date_parts AS (
  SELECT u.*, STRING_TO_ARRAY(TRANSLATE(u.tran_date, '/', '-'), '-') AS dmy
  FROM unique_rows AS u
)
INSERT INTO transactions (transaction_id, cust_id, tran_date, prod_subcat_code, prod_cat_code,
                          qty, rate, tax, total_amt, store_type, is_return)
SELECT CAST(transaction_id AS BIGINT),
       CAST(cust_id AS INT),
       MAKE_DATE(dmy[3]::INT, dmy[2]::INT, dmy[1]::INT),     -- year, month, day
       CAST(prod_subcat_code AS INT),
       CAST(prod_cat_code AS INT),
       CAST(qty AS INT),
       CAST(rate AS NUMERIC(10,2)),
       CAST(tax AS NUMERIC(12,3)),
       CAST(total_amt AS NUMERIC(12,3)),
       TRIM(store_type),
       CAST(qty AS INT) < 0                                  -- a negative quantity is a return
FROM date_parts;
```

What the cleaning found, and what was done:

| Issue | Found | Action |
|---|---|---|
| Two date styles | 13,929 dates like `28-02-2014` and 9,124 like `12/2/2014`, all with the day first | Converted to one DATE column |
| Repeated rows | 13, all of them returns | Removed, leaving 23,040 rows |
| Returns mixed with sales | 2,177 rows with a negative quantity, or 2,164 without the repeats | Marked with an `is_return` column |
| Repeated transaction numbers | A return has the same number as its sale | Added a separate key, `tran_key` |
| Missing values | 2 customers without a gender and 2 without a city | Stored as NULL |
| Incomplete months | Data starts on 25 January 2011, and only 10 rows are later than 20 February 2014 | Kept, but not used to judge growth |

---

## 4. Analysis (EDA with SQL)

Amounts include tax. **Net revenue** = gross sales + returns, where returns are negative.

**Data preparation**

| Q | Question | Answer |
|---|---|---|
| 1 | Rows in each table; returns | 5,647 customers, 23 products, 23,040 transactions, of which 2,164 are returns |
| 2 | Time range | 25 Jan 2011 to 28 Feb 2014: 1,130 days, 37 full months, 3 full years |
| 3 | Category of "DIY" | Books |

**Business questions**

| Q | Question | Answer |
|---|---|---|
| 4 | Most used channel | e-Shop: 9,304 transactions (40.4%) |
| 5 | Customers by gender; largest city | 2,892 male, 2,753 female, 2 unknown. City 3 has the most (595) |
| 6 | Books subcategories; largest quantity | Academic, Children, Comics, DIY, Fiction, Non-Fiction. Largest quantity: 5 |
| 7 | Net revenue, Electronics + Books | ₹23,563,298 (Books ₹12,832,593, Electronics ₹10,730,706) |
| 8 | Customers with more than 10 purchases | 6 customers, with 11 purchases each |
| 9 | Electronics + Clothing at Flagship stores | ₹3,409,559 net |
| 10 | Male customers in Electronics | Mobiles ₹1.20 M, Cameras ₹1.17 M, Audio and video ₹1.14 M, Personal Appliances ₹1.11 M, Computers ₹1.09 M |
| 11 | Top 5 subcategories: % of sales / % of returns | Mobiles 4.61 / 4.36, Fiction 4.58 / 4.46, Children 4.54 / 4.50, Footwear Kids 4.46 / 4.86, Tools 4.40 / 4.16 |
| 12 | Customers aged 25–35, last 30 days | ₹385,940 net |
| 13 | Highest return value, last 3 months | Books: ₹134,409 |
| 14 | Top store type by value and quantity | e-Shop on both: ₹22.19 M gross, 25,435 units |
| 15 | Categories above the overall average (₹2,109.87) | Electronics ₹2,192.18, Books ₹2,115.49, Clothing ₹2,111.87 |
| 16 | Subcategories of the top 5 categories | 21 rows. Highest total: Mobiles ₹2.25 M. Highest average: Audio and video ₹2,247.96 |

**Advanced SQL**

| Q | Question | Answer |
|---|---|---|
| 17 | Top customers per city | Highest net spend overall: customer 271834 in city 9, ₹41,510 |
| 18 | Month-on-month growth | Complete months stay between ₹1.09 M and ₹1.50 M, with no lasting upward trend |
| 19 | RFM segments | See the table below |
| 20 | Return rate by category | Bags 11.6%, Electronics 9.1%, the other four 10.6% each |
| 21 | Cohort analysis | In most cohorts, roughly 7–12% of customers buy in any given later month |

**RFM segments (Q19)**

| Segment | Customers | % of customers | Avg days since purchase | Avg purchases | Avg net spend | % of net revenue |
|---|---|---|---|---|---|---|
| Champions | 906 | 16.5% | 73 | 6.1 | ₹15,814 | 29.5% |
| Loyal | 1,272 | 23.1% | 147 | 4.6 | ₹10,931 | 28.6% |
| At-risk | 863 | 15.7% | 440 | 4.5 | ₹11,745 | 20.9% |
| Occasional | 1,125 | 20.4% | 134 | 2.6 | ₹4,343 | 10.1% |
| Lost | 1,340 | 24.3% | 578 | 2.1 | ₹3,998 | 11.0% |

**Management summary**

| Q | Question | Answer |
|---|---|---|
| 22 | Gross, returns, net | ₹54.45 M, −₹5.84 M (10.7% of gross), ₹48.61 M |
| 23 | Net revenue by year | 2011 ₹14.74 M, 2012 ₹15.92 M, 2013 ₹15.71 M, 2014 ₹2.24 M (January and February only) |
| 24 | Net revenue by channel | e-Shop ₹19.84 M, Flagship ₹9.72 M, MBR ₹9.67 M, TeleShop ₹9.37 M |
| 24 | Net revenue by category | Books ₹12.83 M, Electronics ₹10.73 M, Home and kitchen ₹8.44 M, Clothing ₹6.25 M, Footwear ₹6.23 M, Bags ₹4.13 M |
| 25 | Customers and revenue by age | 25–35: 2,710 customers, ₹23.26 M. Over 35: 1,993, ₹17.30 M. Under 25: 944, ₹8.05 M |

---

## 5. Testing

**A. Data tests.** All 12 pass.

| # | Test | Expected | Actual | Status |
|---|---|---|---|---|
| 1 | Transactions after removing duplicates | 23,040 | 23,040 | PASS |
| 2 | Customers loaded | 5,647 | 5,647 | PASS |
| 3 | Orphan customers | 0 | 0 | PASS |
| 4 | Orphan products | 0 | 0 | PASS |
| 5 | Raw rows after the two-column product join | 23,053 | 23,053 | PASS |
| 6 | Raw rows after a wrong one-column join | 57,166 | 57,166 | PASS |
| 7 | Rows breaking the tax rule | 0 | 0 | PASS |
| 8 | Rows breaking the amount rule | 0 | 0 | PASS |
| 9 | Rows where quantity and amount signs differ | 0 | 0 | PASS |
| 10 | Returns without a matching sale (known data issue) | 2 | 2 | PASS |
| 11 | Net minus (gross + returns) | 0 | 0 | PASS |
| 12 | Dates outside the documented range | 0 | 0 | PASS |

**B. Statistical tests** at the 5% significance level. `03_tests.sql` calculates the statistics; the p-values were calculated outside SQL

| Hypothesis | Statistic | Critical value | p-value | Result |
|---|---|---|---|---|
| H₀: category mix is independent of store type (chi-square, 15 df) | 8.676 | 24.996 | 0.89 | **Fail to reject:** no evidence that the mix differs by channel |
| H₀: average purchase value of male = female customers (Welch t-test) | −0.32 | ±1.96 | 0.75 | **Fail to reject:** ₹2,604 vs ₹2,613 per purchase, no significant difference |

---

## 6. Observations (from this data)

1. **Revenue is flat.** Net revenue rose 8% in 2012, then slipped 1% in 2013.
2. **e-Shop is the largest channel.** It brings in 40.8% of net revenue, about twice as much as each other channel.
3. **Books and Electronics earn almost half** of net revenue (48.5%). Bags earn the least (8.5%).
4. **Returns cost ₹5.84 M.** The rate is similar everywhere, with Bags highest and Electronics lowest.
5. **Champions and Loyal customers matter most.** They are 40% of buyers and bring in 58% of net revenue.
6. **At-risk customers are worth winning back.** They spent more on average than Loyal customers, but last bought about 440 days ago.
7. **Customers are young:** 21 to 44 years old. The 25–35 group is the largest, with 48% of customers and of net revenue.
8. **Channels sell a similar mix.** Store type and category show no significant relationship.

## 7. Recommendations

| Priority | Action | Reason |
|---|---|---|
| 1 | Send win-back offers to At-risk customers, starting with the ten in Q19b | 863 customers who spent ₹11,745 each on average have not bought for about 440 days |
| 2 | Give Champions and Loyal customers a reward scheme | 40% of buyers bring in 58% of net revenue |
| 3 | Put new marketing budget into e-Shop first, while keeping the other channels running | It earns 40.8% of net revenue, but the other three together earn 59.2% |
| 4 | Record why items are returned, beginning with Bags | Returns cost ₹5.84 M, and the data does not say why they happen |
| 5 | Test offers on Books and Electronics, and compare the months before and after | They earn 48.5% of net revenue, and total revenue has stopped growing |

## 8. Deliverables

All queries are written in PostgreSQL.

| File | What it does |
|---|---|
| [01_schema.sql](01_schema.sql) | Creates the staging and clean tables, and loads the CSV files |
| [02_clean.sql](02_clean.sql) | Checks the raw data, fixes types and dates, removes duplicates, flags returns |
| [03_tests.sql](03_tests.sql) | 12 data tests with a PASS/FAIL report, and 2 statistical tests |
| [04_analysis.sql](04_analysis.sql) | 25 numbered questions with their queries |
| [README.md](README.md) | Results tables, observations and recommendations |
| [PROJECT_SUMMARY.md](PROJECT_SUMMARY.md) | Short summary of the project |
| [DATA_PROFILE.md](DATA_PROFILE.md) | Meaning, range and blanks of every column in the source data |
| [LICENSE](LICENSE) | MIT license |
| [data/](data) | The three source CSV files |

**How to run**

1. Create an empty database: `CREATE DATABASE retail_store_sql;`
2. Open `psql` on that database. In pgAdmin, right-click the database and choose *PSQL Tool*.
3. Go to the project folder, using forward slashes, and run the four files in order:

```
\cd 'C:/projects/Retail_Store_SQL'
\i 01_schema.sql
\i 02_clean.sql
\i 03_tests.sql
\i 04_analysis.sql
```

`01_schema.sql` loads the CSV files with `\copy`, which is a `psql` command, so it does not run in pgAdmin's Query Tool. The other three files run in both.
