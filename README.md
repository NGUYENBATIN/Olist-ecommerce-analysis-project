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

### Summary

| Priority | Recommendation | Based on | Main KPI to track |
|:-:|----------------|:-:|----------------|
| 🔴 High | 1. Fix late deliveries, starting with the slowest states | Q2, Q7 | Late delivery rate, low-review share |
| 🔴 High | 2. Build a second-purchase program | Q4, Q9 | Repeat purchase rate, month-1 retention |
| 🟠 Medium | 3. Rethink freight pricing in high-cost regions | Q8 | Freight %, orders per state |
| 🟠 Medium | 4. Reduce voucher cancellations | Q3 | Cancel rate by payment type |
| 🟡 Low | 5. Reduce dependence on a few top sellers | Q6 | Revenue share of top 10% sellers |

---

### 1. Fix late deliveries, starting with the slowest states 🔴

**What the data shows**
- Late orders receive a **1–2 star review 54.07%** of the time, vs **9.22%** for on-time orders. Their average score drops from **4.29 to 2.57**.
- The problem is concentrated geographically. **AL** (23.93% late, 24.5 days), **MA** (19.67%), **PI** (15.97%), **CE** (15.32%) and **SE** (15.22%) have the worst late rates, while **SP** delivers in 8.8 days with only 5.89% late.

**Why it matters**
Reviews are public and shape the purchase decisions of future customers. Every late order is roughly a coin flip on getting a bad review, which hurts both the seller's ranking and the marketplace's reputation.

**Actions**
1. **Set realistic delivery estimates by region.** Base the estimated date on each state's actual delivery time, so customers in the north and northeast are not promised SP-level speed.
2. **Send proactive delay alerts.** When an order is unlikely to arrive on time, notify the customer early with a new date. Tell, don't surprise.
3. **Add regional logistics capacity.** Evaluate partner carriers or small fulfilment hubs that serve the northeast (AL, MA, PI, CE, SE) instead of shipping everything from the southeast.
4. **Hold sellers accountable for handover time.** Track how long each seller takes to hand orders to the carrier, and flag sellers who are often slow.

**How to measure success**
Late delivery rate by state, low-review share, and average review score, tracked monthly on the *Delivery & Reviews* page. Since delivered orders are about 96.5K, every 1-point drop in the late rate means roughly 960 fewer late orders over the same period.

---

### 2. Build a second-purchase program 🔴

**What the data shows**
- Only **2,924 of 95,560 customers (3.06%)** ordered more than once; **96.94%** bought a single time.
- In most cohorts, only **0.3–0.6%** of customers come back in the month after their first purchase, and retention stays below 1% in every later month.

**Why it matters**
Olist is acquiring customers but almost never keeping them. All growth currently depends on finding new buyers, which is usually more expensive than selling again to existing ones. Even a small increase in repeat buying would add revenue without new acquisition cost.

**Actions**
1. **Post-delivery follow-up.** A few days after a positive review (4–5 stars), send an email or app message with a time-limited discount on the next order.
2. **Cross-sell by category.** Recommend related products based on the first purchase, for example accessories after electronics, or refills after health & beauty items.
3. **Re-engage before customers go cold.** Target customers 30–60 days after their first order, when retention is already falling.
4. **Exclude unhappy customers from promotions.** Customers who received a late order or left a low review need service recovery (an apology, a voucher) rather than a sales message.

**How to measure success**
Repeat purchase rate and month-1 retention in the cohort heatmap (*Cancellations & Customers* page). A realistic first target is to move month-1 retention from under 0.6% toward 1–2% for new cohorts.

---

### 3. Rethink freight pricing in high-cost regions 🟠

**What the data shows**
- Freight adds **26.3%** to item value in **MA**, and 24–25% in **RO, AM, SE and PI**.
- In **SP**, it adds only **13.9%**.

**Why it matters**
Customers in these states pay nearly twice as much in shipping for the same product. High shipping cost is a common reason for abandoning checkout, so these regions are likely under-served compared with their potential.

**Actions**
1. **Test a free-shipping threshold** (for example, free shipping above a minimum basket) in one or two high-freight states, and compare order volume and basket size against similar states without it.
2. **Encourage bundling.** Show "add one more item and save on shipping" prompts so freight is spread over more items.
3. **Negotiate regional carrier rates** using the order volume of the whole marketplace rather than per seller.
4. **Prioritise sellers located closer** to the customer in search results when they offer the same product.

**How to measure success**
Freight % by state, orders per state and average basket size, before and after the test.

---

### 4. Reduce voucher cancellations 🟠

**What the data shows**
- Orders paid with a **voucher are canceled 2.43%** of the time, about **4×** the rate of credit card (0.58%), boleto (0.48%) and debit card (0.46%).
- The highest-cancellation categories are **fixed_telephony (1.38%)**, **books_general_interest (1.37%)** and **home_appliances_2 (1.28%)**, and **RO** is the state with the highest rate (1.19%).

**Why it matters**
Each canceled order wastes the seller's preparation time and the customer's trust, and creates refund and support costs. Overall cancellations are low (0.63%), so this is a targeted problem, not a platform-wide one.

**Actions**
1. **Audit the voucher flow.** Check whether vouchers fail at payment, expire before confirmation, or carry conditions that customers only discover after ordering.
2. **Show voucher terms clearly at checkout**, including minimum spend, eligible categories and expiry date.
3. **Investigate the high-cancellation categories.** Look for stock-outs, misleading listings or long delivery estimates that make buyers change their mind.
4. **Capture a cancellation reason** at the moment of cancellation, so future analysis can explain *why* and not only *where*.

**How to measure success**
Cancel rate by payment type and by category, monthly. Target: bring voucher cancellations closer to the card-payment level.

---

### 5. Reduce dependence on a few top sellers 🟡

**What the data shows**
- The **top 10% of sellers (297)** generate **67.11%** of item revenue.
- The **bottom 50% (1,485 sellers)** generate only **3.31%**.
- The top 10 sellers alone account for R$ 1.75M of item revenue.

**Why it matters**
This concentration is common in marketplaces, but it creates risk. If a few large sellers leave, change platforms or suffer quality problems, a large part of revenue is affected at once.

**Actions**
1. **Grow the "Next 40%".** These 1,188 sellers already generate 29.58% of revenue. Offer them onboarding support, better listing tools and promotional slots to help them scale.
2. **Monitor top-seller health.** Track delivery speed, review score and cancellation rate for the top 10%, and act early on any decline.
3. **Review the long tail.** Understand why the bottom 50% sell so little: poor listings, uncompetitive prices or inactive accounts. Help the promising ones and deprioritise inactive ones.

**How to measure success**
Revenue share of the top 10% and of the next 40% of sellers (*Sellers* page), plus the number of sellers moving up a tier each quarter.

---

> **Note:** These are observational findings, not causal proof. For example, late delivery is strongly associated with low reviews, but may not be the only cause. Recommendations should be validated with experiments or newer data.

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
