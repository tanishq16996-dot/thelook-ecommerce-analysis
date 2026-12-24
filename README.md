# TheLook E-commerce: Sales, Retention and Returns Analysis

Analysis of an online clothing retailer using **MySQL** and **Power BI**, covering sales trend, cohort retention, RFM customer segmentation and root cause checks on cancellations and returns.

## Business questions

1. How are revenue and profit changing over time?
2. Do customers come back after their first purchase?
3. Which customers matter most?
4. Where are sales lost to cancellations and returns?

## Data

- [TheLook e-commerce dataset (Kaggle copy)](https://www.kaggle.com/datasets/mustafakeser4/looker-ecommerce-bigquery-dataset). It is **synthetic**, so the findings describe sample data, not a real business.
- Tables used: `users`, `orders`, `order_items`, `products`, `distribution_centers`.
- Analysis period: 2019 to 2023. January 2024 is excluded because it is incomplete.
- Data files are not included in this repository.

**Definitions:** Revenue includes all items except Cancelled and Returned, so Shipped and Processing items are counted. Gross profit is sale price minus product cost.

## Dashboard

![Sales overview](images/sales_overview.png)
![Customer segments](images/customers.png)
![Returns and cancellations](images/returns.png)

## Key findings

**Sales**
- Revenue of 7.51M and gross profit of 3.89M (about 52% margin) from about 87K orders.
- Monthly revenue grew strongly over the period, peaking in December 2023.

**Retention**
- About 70% of the 62,125 customers ordered only once.
- Next-month retention rose from 4.9% (April 2023 cohort) to 13.0% (November 2023 cohort), but most customers still did not return the following month.

**Customer segments (RFM)**
- Champions are 11.5% of customers and bring about 25% of revenue.
- High Value One-time customers bring about 20% of revenue.

**Cancellations and returns**
- 14.9% of items were cancelled and 10.0% returned, worth 2.49M in sales value.
- Outerwear & Coats and Jeans have the highest lost sales value, mainly because their sales are large. Their rates are similar to other categories.
- No clear cause was found by category, warehouse or delivery time. Rates are close across all groups.

## Recommendations

- Encourage a second purchase from recent one-time buyers.
- Reward Champions and run win-back offers for At Risk customers.
- Review Outerwear & Coats and Jeans first, where the most value is at stake.
- Start recording cancellation and return reasons.

### Proposed A/B test (not yet run)
Randomly split first-time buyers into two groups. One receives a second-order discount and the other does not. Compare the 30-day repeat purchase rate and the profit after discount.

## Method

- **MySQL 8:** loading, data checks, joins, CTEs, window functions (`LAG`, `NTILE`) and a view.
- **RFM rules:** recency and spend are scored from 1 to 5. Frequency is split into one order or two or more. Segment names and thresholds are my own choices.
- **Power BI:** three-page dashboard with DAX measures, built from the CSV files and the exported RFM result.

## Files

- `thelook_analysis.sql`: full SQL script
- `images/`: dashboard screenshots

## How to run

1. Download the CSV files into `C:/ecommerce-analytics/data` (or change the paths in the script).
2. In MySQL Workbench, add `OPT_LOCAL_INFILE=1` to the connection's advanced settings.
3. Run `thelook_analysis.sql`. It empties and reloads the five tables.
