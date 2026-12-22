# Olist E-commerce Performance Analysis (2016–2018)

End-to-end analysis of ~100K orders from **Olist**, a Brazilian e-commerce marketplace.
Raw CSVs are loaded into **PostgreSQL**, cleaned into fact and dimension tables with **SQL**, used to answer 9 business questions, and presented in a 4-page **Power BI** dashboard.

![Sales Overview](screenshots/01_sales_overview.png)

---

## Table of Contents

1. [Business Questions](#business-questions)
2. [Tools & Data](#tools--data)
3. [Repository Structure](#repository-structure)
4. [Data Model](#data-model)
5. [Dashboard](#dashboard)
6. [Key Insights](#key-insights)
7. [Recommendations](#recommendations)
8. [How to Reproduce](#how-to-reproduce)
9. [Limitations](#limitations)
10. [Documentation](#documentation)

---

## Business Questions

| # | Question | Dashboard page |
|---|----------|----------------|
| Q1 | How do monthly orders and revenue trend, and which months peak? | Sales Overview |
| Q2 | Do late deliveries lead to lower review scores? | Delivery & Reviews |
| Q3 | Which categories, states and payment types have the highest cancellation rates? | Cancellations & Customers |
| Q4 | What share of customers buy more than once? | Cancellations & Customers |
| Q5 | Which product categories generate the most revenue? | Sales Overview |
| Q6 | How concentrated is revenue among sellers? | Sellers |
| Q7 | Which states have the longest delivery times and highest late rates? | Delivery & Reviews |
| Q8 | How large is freight cost relative to item value, by state? | Delivery & Reviews |
| Q9 | How well are customers retained after their first purchase (cohort)? | Cancellations & Customers |

---

## Tools & Data

| Layer | Tool |
|-------|------|
| Database | PostgreSQL (Docker) |
| SQL client | DBeaver |
| Visualization | Power BI Desktop (Import mode) |
| Version control | Git / GitHub |

**Data source:** [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (Kaggle): 9 CSV files covering orders, items, payments, reviews, customers, sellers, products, category translations and geolocation, from Sep 2016 to Aug 2018.

> The raw CSV files (~145 MB) are **not included** in this repo because of their size. Download them from Kaggle (see [How to Reproduce](#how-to-reproduce)).

---

## Repository Structure

```
Olist-ecommerce-analysis-project/
├── Dashboard/
│   └── Olist e-commerce performance dashboard.pbix   # Power BI report (data included)
├── docs/
│   ├── measures.md        # DAX measures and calculated columns
│   └── methodology.md     # Metric definitions and analysis logic
├── screenshots/           # Dashboard page images
├── sql/
│   └── olist_analysis.sql # Create tables, clean data, business questions, views
├── .gitignore
└── README.md
```

---

## Data Model

Raw tables are reshaped into a star schema in SQL (`sql/olist_analysis.sql`, Step 2).

| Table | Grain | Notes |
|-------|-------|-------|
| `fact_orders` | 1 row per order | Payments, items and the latest review aggregated per order; `on_time` flag |
| `fact_order_items` | 1 row per item in an order | English category names (2 manual translation fixes) |
| `dim_customers` | 1 row per real customer (`customer_unique_id`) | |
| `dim_products` | 1 row per product | |
| `dim_sellers` | 1 row per seller | |
| `dim_date` | 1 row per calendar day | Used for time slicing in Power BI |
| `geo_zip` | 1 row per zip prefix | Averaged coordinates |

Three SQL views feed specific visuals: `v_cancel_by_payment`, `v_cohort_retention`, `v_seller_tiers`.

---

## Dashboard

All four pages share the same **Year**, **State** and **Category** slicers.

### 1. Sales Overview
*Answers Q1 and Q5: How is the business growing, and what sells?*

- **6 KPI cards:** Revenue, Delivered Orders, Avg Order Value, On-time Rate, Cancel Rate, Repeat Purchase Rate
- **Monthly Revenue** (line) and **Monthly Delivered Orders** (column), from Sep 2016 to Aug 2018
- **Top 10 Categories by Revenue** (bar)

![Sales Overview](screenshots/01_sales_overview.png)

### 2. Delivery & Reviews
*Answers Q2, Q7 and Q8: How does delivery affect customer satisfaction, and where is it weakest?*

- **Review Score** and **Low-Review Share** by delivery status (on time vs late)
- **Avg Delivery Days by State** and **Late Delivery Rate by State**
- **Freight Share of Item Value by State**

![Delivery & Reviews](screenshots/02_delivery_reviews.png)

### 3. Cancellations & Customers
*Answers Q3, Q4 and Q9: Where do orders get canceled, and do customers come back?*

- **Cancel Rate** by category (top 10), state and payment type (groups with ≥ 100 orders)
- **Repeat Purchase Rate** card and **One-time vs Repeat Customers** split
- **Cohort Retention** heatmap by first-purchase month

![Cancellations & Customers](screenshots/03_cancellations_customers.png)

### 4. Sellers
*Answers Q6: How concentrated is revenue among sellers?*

- **Revenue Share by Seller Tier**: share of sellers vs share of revenue for the top 10%, next 40% and bottom 50%
- **Top 10 Sellers by Revenue** table with seller state and city

![Sellers](screenshots/04_sellers.png)

---

## Key Insights

### Headline KPIs

| Revenue | Delivered orders | Avg order value | On-time rate | Cancel rate | Repeat purchase rate |
|:-:|:-:|:-:|:-:|:-:|:-:|
| **R$ 15.42M** | **96.5K** | **R$ 159.85** | **91.89%** | **0.63%** | **3.06%** |

### 1. Late delivery is the strongest driver of bad reviews (Q2)

| Delivery status | Orders | Avg review score | Low-review share (≤ 2 stars) |
|---|--:|--:|--:|
| On time | 88,163 | 4.29 | 9.22% |
| Late | 7,661 | 2.57 | **54.07%** |

More than half of late orders receive a 1–2 star review, almost **6×** the rate of on-time orders.

### 2. Delivery speed and freight cost vary sharply by region (Q7, Q8)

- **SP** delivers fastest (8.8 days, 5.89% late) and has the lowest freight share (13.9% of item value).
- Northern and northeastern states wait 2–3× longer: **AM** 26.4 days, **AL** 24.5 days (23.93% late), **PA** 23.8 days.
- Freight costs **26.3%** of item value in **MA** and around 24–25% in RO, AM, SE and PI.

### 3. Vouchers carry the highest cancellation risk (Q3)

| Payment type | Orders | Cancel rate |
|---|--:|--:|
| Voucher | 3,866 | **2.43%** |
| Credit card | 76,505 | 0.58% |
| Boleto | 19,784 | 0.48% |
| Debit card | 1,528 | 0.46% |

The highest-cancellation categories (≥ 100 orders) are fixed_telephony (1.38%), books_general_interest (1.37%) and home_appliances_2 (1.28%). Among states, RO leads at 1.19%.

### 4. Almost no customers come back (Q4, Q9)

- Only **2,924 of 95,560** customers (**3.06%**) placed more than one order; **96.94%** bought once.
- In most cohorts, only **0.3–0.6%** of customers return in the month after their first purchase.

### 5. Revenue is concentrated in a few categories and sellers (Q5, Q6)

- The top 10 categories generate **62.4%** of item revenue, led by health_beauty (9.3%), watches_gifts (8.8%) and bed_bath_table (7.7%).
- Seller revenue is highly concentrated:

| Seller tier | Sellers | Share of sellers | Share of revenue |
|---|--:|--:|--:|
| Top 10% | 297 | 10% | **67.11%** |
| Next 40% | 1,188 | 40% | 29.58% |
| Bottom 50% | 1,485 | 50% | 3.31% |

### 6. Demand grew fast and peaked in November 2017 (Q1)

Monthly delivered orders rose from ~750 in Jan 2017 to a peak of **7,289 in Nov 2017** (Black Friday), then stabilised at around 6,000–7,000 orders and R$ 1.0–1.1M per month through mid-2018.

---

## Recommendations

| # | Recommendation | Based on |
|---|----------------|----------|
| 1 | **Fix delivery in the slowest states.** Prioritise logistics capacity in AL, MA, PA, SE and CE, and send proactive delay notifications when an order is at risk of being late. | Q2, Q7 |
| 2 | **Review regional freight pricing.** Test free-shipping thresholds or order bundling in high-freight states (MA, RO, AM) and track the effect on conversion. | Q8 |
| 3 | **Reduce voucher cancellations.** Audit the voucher checkout and confirmation flow, and make voucher conditions clear before the order is placed. | Q3 |
| 4 | **Build a second-purchase program.** Send post-purchase emails with a second-order incentive, targeting customers who left a positive review. | Q4, Q9 |
| 5 | **Lower dependence on top sellers.** Support "Next 40%" sellers to grow, and monitor delivery quality of top sellers to reduce concentration risk. | Q6 |

> These are observational findings, not causal proof. For example, late delivery is strongly associated with low reviews, but may not be the only cause. Recommendations should be validated with experiments or newer data.

---

## How to Reproduce

1. **Download the data** from [Kaggle](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) and put the 9 CSV files in a folder named `Olist project datasets/` at the repo root.
2. **Start PostgreSQL** (for example in Docker) and create a database named `olist`.
3. **Run `sql/olist_analysis.sql` step by step:**
   - **Step 1:** create the raw tables, then import the CSVs (load parent tables first: customers, sellers, products, translation → orders → items, payments, reviews).
   - **Step 2:** build the fact and dimension tables.
   - **Step 3:** run the business questions and create the views.
   > Do not run the `TRUNCATE` statement after loading data: it empties all raw tables.
4. **Open the dashboard:** `Dashboard/Olist e-commerce performance dashboard.pbix` in Power BI Desktop. To refresh from your own database, update the PostgreSQL connection under *Transform data → Data source settings*.

---

## Limitations

- **Time range:** data ends in Aug 2018; the last cohorts have little follow-up time, so their retention is understated.
- **Small groups excluded:** categories, states and payment types with fewer than 100 orders are excluded from rate comparisons. Very small cohorts (2016-09 with 2 customers, 2016-12 with 1) are not meaningful.
- **Missing delivery dates:** 8 delivered orders have no delivery date; they are excluded from on-time, late-rate and delivery-time metrics.
- **Two revenue definitions:**
  - *Revenue* (KPIs, Q1) = payment total of delivered orders, including freight → R$ 15.42M.
  - *Item revenue* (Q5, Q6) = item price of delivered orders, excluding freight → R$ 13.22M.
- **Orders without items:** 775 orders have payments but no items (mostly unavailable or canceled); they explain the gap between payments and item value and are excluded from revenue.
- **Uncategorised products:** 1,451 orders contain products with no category and appear as `unknown`.
- **Manual refresh:** the Power BI report uses Import mode and is refreshed manually.

---

## Documentation

- [`docs/methodology.md`](docs/methodology.md): metric definitions, data cleaning and analysis logic
- [`docs/measures.md`](docs/measures.md): DAX measures and calculated columns used in Power BI
- [`sql/olist_analysis.sql`](sql/olist_analysis.sql): full SQL script

---

**Author:** Nguyen Ba Tin · [GitHub](https://github.com/NGUYENBATIN)
