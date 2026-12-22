# Methodology

This document explains how the data was cleaned and how each metric in the analysis is defined.
All SQL lives in [`sql/olist_analysis.sql`](../sql/olist_analysis.sql).

---

## 1. Data Pipeline

```
9 raw CSV files
      │  load into PostgreSQL (Step 1)
      ▼
Raw tables: orders, order_items, order_payments, order_reviews,
            customers, sellers, products, translation, geolocation
      │  clean and reshape (Step 2)
      ▼
Star schema: fact_orders, fact_order_items,
             dim_customers, dim_products, dim_sellers, dim_date, geo_zip
      │  business questions and views (Step 3)
      ▼
Power BI dashboard (Import mode)
```

### Raw row counts after loading

| Table | Rows |
|-------|-----:|
| geolocation | 1,000,163 |
| order_items | 112,650 |
| order_payments | 103,886 |
| order_reviews | 99,224 |
| orders | 99,441 |
| customers | 99,441 |

---

## 2. Cleaning Decisions

| Issue | Decision |
|-------|----------|
| An order can have several payments, items and reviews | `fact_orders` aggregates them to **one row per order**: summed payments, item count, item price and freight, and the **latest review** (by answer timestamp). |
| `customer_id` changes with every order | Customers are identified by **`customer_unique_id`** for repeat-purchase and cohort analysis. |
| Category names are in Portuguese | Translated with the `translation` table. Two categories missing from it are mapped manually (`pc_gamer`, `portateis_cozinha_e_preparadores_de_alimentos` → `portable_kitchen_food_preparers`). Products with no category become `unknown`. |
| Geolocation has many rows per zip prefix | `geo_zip` keeps one row per prefix with averaged latitude and longitude. |
| Payments exceed item price + freight | 775 orders have payments but no items (603 `unavailable`, 164 `canceled`). They explain almost all of the gap and are excluded from revenue. |
| Review CSV contains commas and line breaks in comments | Loaded with `COPY` and quote handling; row count verified at 99,224. |

---

## 3. Metric Definitions

### Revenue

| Metric | Definition | Used in |
|--------|------------|---------|
| **Revenue** | `SUM(payment_total)` of orders with `order_status = 'delivered'` (includes freight) | KPI card, Q1 |
| **Item revenue** | `SUM(price)` of items in delivered orders (excludes freight) | Q5, Q6 |
| **Avg order value** | Revenue ÷ delivered orders | KPI card, Q1 |

### Delivery

| Metric | Definition |
|--------|------------|
| **On time** | `order_delivered_customer_date <= order_estimated_delivery_date` |
| **Late** | Delivered after the estimated date |
| **Delivery days** | `(order_delivered_customer_date − order_purchase_timestamp)` in days, averaged per group |
| **Late delivery rate** | Late orders ÷ delivered orders that have a delivery date |
| **On-time rate** | On-time orders ÷ delivered orders that have a delivery date |

> **8 delivered orders have no delivery date**, so `on_time` is `NULL`. They are excluded from both the numerator and the denominator of every delivery metric, in SQL and in Power BI.

### Reviews

| Metric | Definition |
|--------|------------|
| **Avg review score** | Mean `review_score` (1–5) of delivered orders with a review |
| **Low-review share** | Share of reviewed orders with `review_score <= 2` |

Q2 compares both metrics for on-time vs late orders, using only delivered orders with a delivery date **and** a review.

### Cancellations

**Cancel rate** = orders with `order_status = 'canceled'` ÷ all orders in the group.

| Breakdown | Counting rule |
|-----------|---------------|
| By category | An order with items in several categories counts **once per category**. |
| By state | Customer state from `fact_orders`. |
| By payment type | An order paid with several payment types counts **once per type**. |

Groups with **fewer than 100 orders are excluded** so that a handful of cancellations cannot produce an extreme rate.

### Freight share

**Freight %** = `SUM(freight_total) ÷ SUM(items_price)` for delivered orders, per state.
This is a **weighted ratio** (total freight over total item value), not an average of per-order ratios, so large orders are not underweighted.

---

## 4. Customer Analysis

### Repeat purchase rate (Q4)

1. Exclude canceled orders.
2. Count distinct orders per `customer_unique_id`.
3. **Repeat customer** = 2 or more orders.
4. **Repeat purchase rate** = repeat customers ÷ all customers.

Result: 2,924 repeat customers out of 95,560 (3.06%).

### Cohort retention (Q9)

1. **Cohort month** = month of a customer's first non-canceled order.
2. **Activity** = every month in which the customer placed a non-canceled order.
3. **month_no** = number of months between the activity month and the cohort month (0 = first month).
4. **Retention %** = customers active in `month_no` ÷ customers in the cohort.

Notes:
- `month_no = 0` is always 100%.
- Months with no returning customers produce no row, so they show as blank in the heatmap.
- The Power BI heatmap shows only cohorts with **100 or more customers**; 2016-09 (2 customers) and 2016-12 (1 customer) are too small to interpret.
- Recent cohorts (mid-2018) have only 1–3 months of follow-up, so their retention is understated.

---

## 5. Seller Concentration (Q6)

1. Compute **item revenue** per seller from delivered orders (2,970 sellers).
2. Rank sellers by revenue and split them into 10 equal groups with `NTILE(10)`.
3. Group deciles into tiers:

| Tier | Deciles |
|------|---------|
| Top 10% | 1 |
| Next 40% | 2–5 |
| Bottom 50% | 6–10 |

4. For each tier, report its share of sellers and its share of revenue.

---

## 6. Validation

Every dashboard number was checked against the SQL output in DBeaver:

| Check | SQL | Power BI |
|-------|-----|----------|
| Revenue | R$ 15.42M | R$ 15.42M |
| Low-review share (late / on time) | 54.07% / 9.22% | 54.07% / 9.22% |
| Repeat customers | 2,924 of 95,560 | 2.92K / 92.64K one-time |
| Seller tier revenue total | 13,221,498 | 13,221,498 |
| Top seller revenue | 226,987.93 | 226,987.93 |
| Late rate (SP / RS) | 5.89% / 7.15% | 5.89% / 7.15% |

Two mismatches were found and fixed during validation:
- **Low-review share** for late orders first showed 54.02% because Power BI grouped the 8 orders with no delivery date as "late". The `Delivery Status` column now returns BLANK for them, and they are filtered out.
- **Late delivery rate** by state was slightly higher in Power BI for the same reason; the measure now excludes orders with a blank `on_time`.
