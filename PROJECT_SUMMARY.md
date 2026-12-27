# Project Summary: Retail Store Analytics (SQL)

**Author:** Swastika Ghosal  
**Tool:** PostgreSQL  
**Data period:** 25 January 2011 to 28 February 2014

## 1. Objective

A retailer sells clothing, footwear, electronics, books, bags and home goods through four channels: e-Shop, Flagship stores, MBR outlets and TeleShop. This project uses SQL to find out what sells, which channel performs best, who the most valuable customers are, and how much is lost to returns.

## 2. Data

| Table | Raw rows | Clean rows | Contents |
|---|---|---|---|
| Customer | 5,647 | 5,647 | Date of birth, gender, city |
| Transactions | 23,053 | 23,040 | Sales and returns, with quantity, rate, tax, amount and channel |
| Product categories | 23 | 23 | 6 categories and their subcategories |

## 3. Method

| Step | File | Work done |
|---|---|---|
| 1. Load | `01_schema.sql` | Loaded the CSV files into text staging tables, and created typed tables with primary and foreign keys |
| 2. Clean | `02_clean.sql` | Converted two date formats into one, removed 13 duplicate rows, turned blanks into NULL, flagged returns and calculated customer age |
| 3. Test | `03_tests.sql` | Ran 12 data tests, which all pass, and 2 statistical tests |
| 4. Analyse | `04_analysis.sql` | Answered 25 business questions |

**SQL used:** joins, aggregation with `GROUP BY` and `HAVING`, `CASE`, subqueries, CTEs, a view, date functions, and the window functions `RANK`, `LAG`, `NTILE` and `SUM() OVER`.

## 4. Key results

Net revenue is gross sales minus returns. Amounts include tax.

| Measure | Result |
|---|---|
| Gross sales | ₹54.45 M |
| Returns | ₹5.84 M (10.7% of gross sales) |
| **Net revenue** | **₹48.61 M** |
| Net revenue by year | 2011: ₹14.74 M, 2012: ₹15.92 M, 2013: ₹15.71 M |
| Largest channel | e-Shop: ₹19.84 M (40.8%) |
| Largest category | Books: ₹12.83 M (26.4%) |
| Largest subcategory | Electronics, Mobiles: ₹2.25 M |
| Return rate (returns per 100 sales) | Highest: Bags, 11.6%. Lowest: Electronics, 9.1% |
| Largest age group | 25–35: 48% of customers and of net revenue |

## 5. Main findings

1. **Revenue is flat.** It grew 8% in 2012, then fell 1% in 2013.
2. **e-Shop leads clearly.** It earns about twice as much as each of the other channels.
3. **Books and Electronics** together earn 48.5% of net revenue.
4. **The best customers matter most.** In the RFM segmentation, Champions and Loyal customers are 40% of buyers and bring in 58% of net revenue.
5. **863 valuable customers are at risk.** They spent ₹11,745 each on average, but last bought about 440 days ago.
6. **Channels sell a similar mix.** The chi-square test found no significant link between channel and category.
7. **Men and women spend about the same** per purchase: ₹2,604 and ₹2,613. The difference is not significant.

## 6. Recommendations

1. Invest in e-Shop, the strongest channel.
2. Reduce returns, starting with Bags. Each percentage point is worth about ₹0.5 M.
3. Run promotions in Books and Electronics to restart growth.
4. Contact at-risk customers with win-back offers, beginning with the highest spenders.
5. Start a loyalty programme for Champions and Loyal customers.
6. Aim campaigns at the 25–35 age group.

## 7. Limitations

- January 2011 starts on the 25th, and only 10 rows exist after 20 February 2014, so those months are not comparable with the others.
- Two returns have no matching sale in the data.
- The data has no cost figures, so the analysis covers revenue, not profit.
- The RFM segment cut-offs are a choice made for this project. Different cut-offs would change the segment sizes.

Full results for all 25 questions are in the [README](README.md).
