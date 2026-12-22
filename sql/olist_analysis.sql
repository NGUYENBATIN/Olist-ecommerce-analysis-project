
-- ============================================================
-- OLIST E-COMMERCE ANALYSIS (2016-2018)
-- PostgreSQL | Database: olist
-- ============================================================


-- ============================================================
-- STEP 1: CREATE DATABASE AND RAW TABLES
-- ============================================================

CREATE DATABASE olist;


CREATE TABLE translation (
  product_category_name TEXT PRIMARY KEY,
  product_category_name_english TEXT
);

CREATE TABLE customers (
  customer_id TEXT PRIMARY KEY,
  customer_unique_id TEXT,
  customer_zip_code_prefix TEXT,
  customer_city TEXT,
  customer_state TEXT
);

CREATE TABLE sellers (
  seller_id TEXT PRIMARY KEY,
  seller_zip_code_prefix TEXT,
  seller_city TEXT,
  seller_state TEXT
);

CREATE TABLE products (
  product_id TEXT PRIMARY KEY,
  product_category_name TEXT,
  product_name_lenght INT,
  product_description_lenght INT,
  product_photos_qty INT,
  product_weight_g INT,
  product_length_cm INT,
  product_height_cm INT,
  product_width_cm INT
);

CREATE TABLE orders (
  order_id TEXT PRIMARY KEY,
  customer_id TEXT REFERENCES customers(customer_id),
  order_status TEXT,
  order_purchase_timestamp TIMESTAMP,
  order_approved_at TIMESTAMP,
  order_delivered_carrier_date TIMESTAMP,
  order_delivered_customer_date TIMESTAMP,
  order_estimated_delivery_date TIMESTAMP
);

CREATE TABLE order_items (
  order_id TEXT REFERENCES orders(order_id),
  order_item_id INT,
  product_id TEXT REFERENCES products(product_id),
  seller_id TEXT REFERENCES sellers(seller_id),
  shipping_limit_date TIMESTAMP,
  price NUMERIC(10,2),
  freight_value NUMERIC(10,2),
  PRIMARY KEY (order_id, order_item_id)
);

CREATE TABLE order_payments (
  order_id TEXT REFERENCES orders(order_id),
  payment_sequential INT,
  payment_type TEXT,
  payment_installments INT,
  payment_value NUMERIC(10,2),
  PRIMARY KEY (order_id, payment_sequential)
);

CREATE TABLE order_reviews (
  review_id TEXT,
  order_id TEXT REFERENCES orders(order_id),
  review_score INT,
  review_comment_title TEXT,
  review_comment_message TEXT,
  review_creation_date TIMESTAMP,
  review_answer_timestamp TIMESTAMP
);

CREATE TABLE geolocation (
  geolocation_zip_code_prefix TEXT,
  geolocation_lat DOUBLE PRECISION,
  geolocation_lng DOUBLE PRECISION,
  geolocation_city TEXT,
  geolocation_state TEXT
);


TRUNCATE translation, customers, sellers, products, orders, order_items, order_payments, order_reviews, geolocation;


-- Check row counts
SELECT 'customers' AS state, COUNT(*) FROM customers
UNION ALL SELECT 'orders', COUNT(*) FROM orders
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items
UNION ALL SELECT 'order_payments', COUNT(*) FROM order_payments
UNION ALL SELECT 'order_reviews', COUNT(*) FROM order_reviews
UNION ALL SELECT 'products', COUNT(*) FROM products
UNION ALL SELECT 'sellers', COUNT(*) FROM sellers
UNION ALL SELECT 'translation', COUNT(*) FROM translation
UNION ALL SELECT 'geolocation', COUNT(*) FROM geolocation;


-- ============================================================
-- STEP 2: CLEAN DATA
-- ============================================================

-- 2.1 fact_orders: one row per order
--     (payments, items and latest review aggregated per order_id)
CREATE TABLE fact_orders AS
WITH pay AS (
  SELECT order_id, SUM(payment_value) AS payment_total
  FROM order_payments
  GROUP BY order_id
),
itm AS (
  SELECT order_id, COUNT(*) AS n_items, SUM(price) AS items_price, SUM(freight_value) AS freight_total
  FROM order_items
  GROUP BY order_id
),
rev AS (
  SELECT DISTINCT ON (order_id) order_id, review_score, review_answer_timestamp
  FROM order_reviews
  ORDER BY order_id, review_answer_timestamp DESC NULLS LAST
)
SELECT
  o.order_id, c.customer_unique_id, c.customer_state, o.order_status,
  o.order_purchase_timestamp, o.order_delivered_customer_date, o.order_estimated_delivery_date,
  pay.payment_total, itm.n_items, itm.items_price, itm.freight_total, rev.review_score,
  (o.order_delivered_customer_date <= o.order_estimated_delivery_date) AS on_time
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id
LEFT JOIN pay ON pay.order_id = o.order_id
LEFT JOIN itm ON itm.order_id = o.order_id
LEFT JOIN rev ON rev.order_id = o.order_id;

SELECT COUNT(*) AS rows_total, COUNT(DISTINCT order_id) AS distinct_orders FROM fact_orders;
-- 2.2 fact_order_items: one row per product within an order
--     (English category names, with 2 manual fixes)
CREATE TABLE fact_order_items as 
SELECT
  oi.order_id,
  oi.order_item_id,
  oi.product_id,
  oi.seller_id,
  o.order_status,
  oi.price,
  oi.freight_value,
  COALESCE(
    t.product_category_name_english,
    CASE p.product_category_name
      WHEN 'pc_gamer' THEN 'pc_gamer'
      WHEN 'portateis_cozinha_e_preparadores_de_alimentos' THEN 'portable_kitchen_food_preparers'
    END,
    'unknown'
  ) AS category_en
FROM order_items oi
JOIN orders o ON o.order_id = oi.order_id
LEFT JOIN products p ON p.product_id = oi.product_id
LEFT JOIN translation t ON t.product_category_name = p.product_category_name;


SELECT COUNT(*) FROM fact_order_items;
-- 2.3 geo_zip: one row per zip code prefix
--     (averaged coordinates, cleaned city name)
CREATE TABLE geo_zip AS
SELECT
  geolocation_zip_code_prefix AS zip,
  AVG(geolocation_lat) AS lat,
  AVG(geolocation_lng) AS lng,
  MIN(TRIM(geolocation_city)) AS city,
  MIN(geolocation_state) AS state
FROM geolocation
GROUP BY geolocation_zip_code_prefix;

-- 2.4 Reconciliation: total payments should be close to total items + freight
SELECT
  ROUND(SUM(payment_total), 2) AS total_payments,
  ROUND(SUM(items_price + freight_total), 2) AS total_items_plus_freight
FROM fact_orders;

-- Where does the payment gap come from? Group the difference by order status.
SELECT order_status,
       ROUND(SUM(payment_total - (items_price + freight_total)), 2) AS gap
FROM fact_orders
GROUP BY order_status
ORDER BY gap DESC;

-- Orders with payments but no items: are they the source of the gap?
SELECT order_status,
       COUNT(*) AS order_count,
       ROUND(SUM(payment_total), 2) AS total_payments
FROM fact_orders
WHERE items_price IS NULL
GROUP BY order_status
ORDER BY order_count DESC;
-- 775 orders have payments but no order items (603 unavailable, 164 canceled).
-- They explain almost all of the payment gap, so they are excluded from revenue.
-- Revenue definition: payment_total of orders with order_status = 'delivered'.

-- Verify row counts of the cleaned tables and the reviews load
SELECT 'fact_orders (distinct orders)' AS check_name,
       COUNT(DISTINCT order_id)       AS actual
FROM fact_orders
UNION ALL SELECT 'fact_order_items', COUNT(*) FROM fact_order_items
UNION ALL SELECT 'order_reviews',    COUNT(*) FROM order_reviews
UNION ALL SELECT 'geo_zip',          COUNT(*) FROM geo_zip;

-- 2.5 Dimension tables

-- dim_customers: one row per real customer (customer_unique_id)
-- Expect ~96,096 rows
CREATE TABLE dim_customers AS
SELECT
  customer_unique_id,
  MIN(customer_city) AS customer_city,
  MIN(customer_state) AS customer_state,
  MIN(customer_zip_code_prefix) AS customer_zip_code_prefix
FROM customers
GROUP BY customer_unique_id;

SELECT COUNT(*) AS rows_total FROM dim_customers;

-- dim_products: one row per product, English category name (with the 2 manual fixes)
-- Expect 32,951 rows
CREATE TABLE dim_products AS
SELECT
  p.product_id,
  COALESCE(
    t.product_category_name_english,
    CASE p.product_category_name
      WHEN 'pc_gamer' THEN 'pc_gamer'
      WHEN 'portateis_cozinha_e_preparadores_de_alimentos' THEN 'portable_kitchen_food_preparers'
    END,
    'unknown'
  ) AS category_en,
  p.product_weight_g,
  p.product_length_cm,
  p.product_height_cm,
  p.product_width_cm,
  p.product_photos_qty
FROM products p
LEFT JOIN translation t ON t.product_category_name = p.product_category_name;

SELECT COUNT(*) AS rows_total FROM dim_products;

-- dim_sellers: one row per seller
-- Expect 3,095 rows
CREATE TABLE dim_sellers AS
SELECT
  seller_id,
  seller_city,
  seller_state,
  seller_zip_code_prefix
FROM sellers;

SELECT COUNT(*) AS rows_total FROM dim_sellers;

-- dim_date: one row per calendar day, covering the order date range
-- Used for time-based slicing in Power BI
CREATE TABLE dim_date AS
SELECT
  d::date AS date_day,
  EXTRACT(YEAR FROM d)::int AS year,
  EXTRACT(QUARTER FROM d)::int AS quarter,
  EXTRACT(MONTH FROM d)::int AS month,
  TO_CHAR(d, 'YYYY-MM') AS year_month,
  TO_CHAR(d, 'Mon') AS month_name,
  TO_CHAR(d, 'Dy') AS weekday_name
FROM generate_series(
  (SELECT MIN(order_purchase_timestamp)::date FROM fact_orders),
  (SELECT MAX(order_purchase_timestamp)::date FROM fact_orders),
  INTERVAL '1 day'
) AS d;

SELECT COUNT(*) AS rows_total FROM dim_date;


-- ============================================================
-- STEP 3: BUSINESS QUESTIONS
-- ============================================================

-- Definitions:
--   Revenue       = payment_total of orders with order_status = 'delivered'
--   Late delivery = delivered_customer_date > estimated_delivery_date
--   Cancel rate   = canceled orders / all orders in the group (groups with < 100 orders excluded)
--   Repeat rate   = customers with 2+ non-canceled orders / all customers


-- Q1. How do monthly orders and revenue trend, and which months peak?
-- Monthly delivered orders, revenue and average order value
SELECT
  DATE_TRUNC('month', order_purchase_timestamp) AS order_month,
  COUNT(*) AS delivered_orders,
  ROUND(SUM(payment_total), 2) AS revenue,
  ROUND(AVG(payment_total), 2) AS avg_order_value
FROM fact_orders
WHERE order_status = 'delivered' AND payment_total IS NOT NULL
GROUP BY 1
ORDER BY 1;


-- Q2. Do late deliveries lead to lower review scores?
-- Late delivery vs review score (delivered orders with a delivery date and a review)
SELECT
  CASE WHEN on_time THEN 'on time' ELSE 'late' END AS delivery_status,
  COUNT(*) AS delivered_orders,
  ROUND(AVG(review_score), 2) AS avg_review_score,
  ROUND(100.0 * AVG(CASE WHEN review_score <= 2 THEN 1 ELSE 0 END), 2) AS low_review_pct
FROM fact_orders
WHERE order_status = 'delivered'
  AND on_time IS NOT NULL
  AND review_score IS NOT NULL
GROUP BY on_time
ORDER BY on_time DESC;


-- Q3. Which categories, states and payment types have the highest cancellation rates?

-- Q3a. Cancellation rate by product category
--      (orders with items in several categories count once per category)
WITH order_cat AS (
  SELECT DISTINCT i.order_id, i.category_en, f.order_status
  FROM fact_order_items i
  JOIN fact_orders f ON f.order_id = i.order_id
)
SELECT
  category_en,
  COUNT(*) AS orders,
  ROUND(100.0 * AVG(CASE WHEN order_status = 'canceled' THEN 1 ELSE 0 END), 2) AS cancel_rate_pct
FROM order_cat
GROUP BY category_en
HAVING COUNT(*) >= 100
ORDER BY cancel_rate_pct DESC;


-- Q3b. Cancellation rate by customer state
SELECT
  customer_state,
  COUNT(*) AS orders,
  ROUND(100.0 * AVG(CASE WHEN order_status = 'canceled' THEN 1 ELSE 0 END), 2) AS cancel_rate_pct
FROM fact_orders
GROUP BY customer_state
HAVING COUNT(*) >= 100
ORDER BY cancel_rate_pct DESC;


-- Q3c. Cancellation rate by payment type
--      (orders paid with several types count once per type)
WITH order_pay AS (
  SELECT DISTINCT p.order_id, p.payment_type, f.order_status
  FROM order_payments p
  JOIN fact_orders f ON f.order_id = p.order_id
)
SELECT
  payment_type,
  COUNT(*) AS orders,
  ROUND(100.0 * AVG(CASE WHEN order_status = 'canceled' THEN 1 ELSE 0 END), 2) AS cancel_rate_pct
FROM order_pay
GROUP BY payment_type
HAVING COUNT(*) >= 100
ORDER BY cancel_rate_pct DESC;


-- Q4. What share of customers buy more than once?
-- Repeat purchase rate (customers identified by customer_unique_id, non-canceled orders)
WITH per_customer AS (
  SELECT customer_unique_id, COUNT(DISTINCT order_id) AS n_orders
  FROM fact_orders
  WHERE order_status <> 'canceled'
  GROUP BY customer_unique_id
)
SELECT
  COUNT(*) AS customers,
  SUM(CASE WHEN n_orders > 1 THEN 1 ELSE 0 END) AS repeat_customers,
  ROUND(100.0 * AVG(CASE WHEN n_orders > 1 THEN 1 ELSE 0 END), 2) AS repeat_rate_pct
FROM per_customer;


-- Q5. Top 10 categories by revenue and share (delivered orders, item price)
WITH cat AS (
  SELECT i.category_en, SUM(i.price) AS revenue
  FROM fact_order_items i
  JOIN fact_orders f ON f.order_id = i.order_id
  WHERE f.order_status = 'delivered'
  GROUP BY i.category_en
)
SELECT
  category_en,
  ROUND(revenue, 2) AS revenue,
  ROUND(100.0 * revenue / SUM(revenue) OVER (), 2) AS share_pct
FROM cat
ORDER BY revenue DESC
LIMIT 10;


-- Q6. Sellers grouped into 3 tiers by revenue (+ seller segments)
-- Top 10% = decile 1, next 40% = deciles 2-5, bottom 50% = deciles 6-10
WITH s AS (
  SELECT i.seller_id, SUM(i.price) AS revenue
  FROM fact_order_items i
  JOIN fact_orders f ON f.order_id = i.order_id
  WHERE f.order_status = 'delivered'
  GROUP BY i.seller_id
),
r AS (
  SELECT seller_id, revenue, NTILE(10) OVER (ORDER BY revenue DESC) AS decile
  FROM s
),
t AS (
  SELECT seller_id, revenue,
    CASE WHEN decile = 1 THEN 'Top 10%'
         WHEN decile <= 5 THEN 'Next 40%'
         ELSE 'Bottom 50%' END AS tier
  FROM r
)
SELECT
  tier,
  COUNT(*) AS sellers,
  ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS seller_share_pct,
  ROUND(SUM(revenue), 2) AS revenue,
  ROUND(100.0 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 2) AS revenue_share_pct
FROM t
GROUP BY tier
ORDER BY revenue DESC;

-- Top 10 sellers by revenue
SELECT i.seller_id, ROUND(SUM(i.price), 2) AS revenue
FROM fact_order_items i
JOIN fact_orders f ON f.order_id = i.order_id
WHERE f.order_status = 'delivered'
GROUP BY i.seller_id
ORDER BY revenue DESC
LIMIT 10;

-- View: seller tiers (used by Power BI)
CREATE VIEW v_seller_tiers AS
WITH seller_rev AS (
  SELECT i.seller_id, SUM(i.price) AS revenue
  FROM fact_order_items i
  JOIN fact_orders f ON f.order_id = i.order_id
  WHERE f.order_status = 'delivered'
  GROUP BY i.seller_id
),
ranked AS (
  SELECT seller_id, revenue, NTILE(10) OVER (ORDER BY revenue DESC) AS decile
  FROM seller_rev
),
tiered AS (
  SELECT seller_id, revenue,
    CASE WHEN decile = 1 THEN 'Top 10%'
         WHEN decile BETWEEN 2 AND 5 THEN 'Next 40%'
         ELSE 'Bottom 50%' END AS seller_tier
  FROM ranked
)
SELECT seller_tier,
  COUNT(*) AS sellers,
  ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS seller_share_pct,
  ROUND(SUM(revenue), 2) AS revenue,
  ROUND(100.0 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 2) AS revenue_share_pct
FROM tiered
GROUP BY seller_tier;


-- Q7. Average delivery days and late rate by customer state
-- Only delivered orders, states with at least 100 orders
SELECT
  customer_state,
  COUNT(*) AS orders,
  ROUND(AVG(EXTRACT(EPOCH FROM (order_delivered_customer_date - order_purchase_timestamp)) / 86400), 1) AS avg_delivery_days,
  ROUND(100.0 * AVG(CASE WHEN on_time THEN 0 ELSE 1 END), 2) AS late_pct
FROM fact_orders
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL
GROUP BY customer_state
HAVING COUNT(*) >= 100
ORDER BY avg_delivery_days DESC;


-- Q8. Freight as a percentage of item value, by customer state
-- Weighted ratio: total freight / total item price
SELECT
  customer_state,
  COUNT(*) AS orders,
  ROUND(100.0 * SUM(freight_total) / NULLIF(SUM(items_price), 0), 2) AS freight_pct
FROM fact_orders
WHERE order_status = 'delivered'
  AND items_price IS NOT NULL
GROUP BY customer_state
HAVING COUNT(*) >= 100
ORDER BY freight_pct DESC;


-- Q9. Cohort: retention by first-purchase month (non-canceled orders)
-- month_no 0 = the first month, 1 = one month later, and so on
WITH first_order AS (
  SELECT customer_unique_id,
    DATE_TRUNC('month', MIN(order_purchase_timestamp)) AS cohort_month
  FROM fact_orders
  WHERE order_status <> 'canceled'
  GROUP BY customer_unique_id
),
activity AS (
  SELECT DISTINCT customer_unique_id,
    DATE_TRUNC('month', order_purchase_timestamp) AS order_month
  FROM fact_orders
  WHERE order_status <> 'canceled'
),
joined AS (
  SELECT fo.cohort_month, a.customer_unique_id,
    (EXTRACT(YEAR FROM a.order_month) - EXTRACT(YEAR FROM fo.cohort_month)) * 12
    + (EXTRACT(MONTH FROM a.order_month) - EXTRACT(MONTH FROM fo.cohort_month)) AS month_no
  FROM first_order fo
  JOIN activity a ON a.customer_unique_id = fo.customer_unique_id
),
cohort_size AS (
  SELECT cohort_month, COUNT(*) AS size
  FROM first_order
  GROUP BY cohort_month
)
SELECT
  j.cohort_month,
  c.size AS cohort_customers,
  j.month_no,
  ROUND(100.0 * COUNT(DISTINCT j.customer_unique_id) / c.size, 2) AS retention_pct
FROM joined j
JOIN cohort_size c ON c.cohort_month = j.cohort_month
GROUP BY j.cohort_month, c.size, j.month_no
ORDER BY j.cohort_month, j.month_no;



-- ============================================================
-- VIEWS USED BY POWER BI
-- ============================================================

-- View: cancel rate by payment type
CREATE VIEW v_cancel_by_payment AS
WITH order_pay AS (
  SELECT DISTINCT p.order_id, p.payment_type, f.order_status
  FROM order_payments p
  JOIN fact_orders f ON f.order_id = p.order_id
)
SELECT payment_type,
       COUNT(*) AS orders,
       ROUND(100.0 * AVG(CASE WHEN order_status = 'canceled' THEN 1 ELSE 0 END), 2) AS cancel_rate_pct
FROM order_pay
GROUP BY payment_type
HAVING COUNT(*) >= 100;

-- View: cohort retention (same logic as Q9)
CREATE VIEW v_cohort_retention AS
WITH first_order AS (
  SELECT customer_unique_id,
    DATE_TRUNC('month', MIN(order_purchase_timestamp)) AS cohort_month
  FROM fact_orders
  WHERE order_status <> 'canceled'
  GROUP BY customer_unique_id
),
activity AS (
  SELECT DISTINCT customer_unique_id,
    DATE_TRUNC('month', order_purchase_timestamp) AS order_month
  FROM fact_orders
  WHERE order_status <> 'canceled'
),
joined AS (
  SELECT fo.cohort_month, a.customer_unique_id,
    (EXTRACT(YEAR FROM a.order_month) - EXTRACT(YEAR FROM fo.cohort_month)) * 12
    + (EXTRACT(MONTH FROM a.order_month) - EXTRACT(MONTH FROM fo.cohort_month)) AS month_no
  FROM first_order fo
  JOIN activity a ON a.customer_unique_id = fo.customer_unique_id
),
cohort_size AS (
  SELECT cohort_month, COUNT(*) AS size
  FROM first_order
  GROUP BY cohort_month
)
SELECT
  j.cohort_month,
  c.size AS cohort_customers,
  j.month_no,
  ROUND(100.0 * COUNT(DISTINCT j.customer_unique_id) / c.size, 2) AS retention_pct
FROM joined j
JOIN cohort_size c ON c.cohort_month = j.cohort_month
GROUP BY j.cohort_month, c.size, j.month_no
ORDER BY j.cohort_month, j.month_no;



