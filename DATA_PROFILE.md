# Data dictionary and profile

This page describes each column in the three source files. The counts and ranges come from SQL queries on the staging tables, so they show the raw data before cleaning.

## Customers: `data/Customer.csv`

One row per customer, 5,647 rows.

| Column | Meaning | Range or values | Distinct | Blank |
|---|---|---|---|---|
| `customer_Id` | Unique customer number (primary key) | 266783 to 275265 | 5,647 | 0 |
| `DOB` | Date of birth, day first | 2 Jan 1970 to 29 Dec 1992 | 4,056 | 0 |
| `Gender` | M or F | M 2,892, F 2,753 | 2 | 2 |
| `city_code` | City number. City names are not provided | 1 to 10 | 10 | 2 |

141 customers have no transactions at all.

## Transactions: `data/Transactions.csv`

One row per sale or return, 23,053 rows. No column has blanks.

| Column | Meaning | Range or values | Distinct |
|---|---|---|---|
| `transaction_id` | Transaction number, shared by a sale and its return | 11-digit or shorter number | 20,878 |
| `cust_id` | Customer who bought (links to `customer_Id`) | | 5,506 |
| `tran_date` | Date, day first, written in two styles | 25 Jan 2011 to 28 Feb 2014 | 1,129 days |
| `prod_subcat_code` | Subcategory number, only meaningful together with `prod_cat_code` | 1 to 12 | 12 |
| `prod_cat_code` | Category number | 1 to 6 | 6 |
| `Qty` | Units, negative for a return | −5 to 5, never 0 | 10 |
| `Rate` | Price per unit, negative for a return | −1,499 to 1,500 | 2,551 |
| `Tax` | Tax on the row, always positive | 7.35 to 787.50 | 4,194 |
| `total_amt` | Row total including tax, negative for a return | −8,270.925 to 8,287.50 | 5,764 |
| `Store_type` | Sales channel | See below | 4 |

| Channel | Raw rows |
|---|---|
| e-Shop | 9,311 |
| MBR | 4,661 |
| Flagship store | 4,577 |
| TeleShop | 4,504 |

## Products: `data/prod_cat_info.csv`

One row per category and subcategory pair, 23 rows, no blanks. The number in brackets is `prod_sub_cat_code`.

| `prod_cat_code` | `prod_cat` | `prod_subcat` |
|---|---|---|
| 1 | Clothing | Women (1), Kids (3), Mens (4) |
| 2 | Footwear | Mens (1), Women (3), Kids (4) |
| 3 | Electronics | Mobiles (4), Computers (5), Personal Appliances (8), Cameras (9), Audio and video (10) |
| 4 | Bags | Mens (1), Women (4) |
| 5 | Books | Comics (3), DIY (6), Fiction (7), Non-Fiction (10), Children (11), Academic (12) |
| 6 | Home and kitchen | Furnishing (2), Kitchen (10), Bath (11), Tools (12) |

The same subcategory number means different things in different categories. For example, 4 is Mens in Clothing, Kids in Footwear and Mobiles in Electronics. This is why products must be joined on both codes.
