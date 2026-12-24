-- TheLook E-commerce Analysis (MySQL 8)
-- Data: synthetic TheLook dataset (Kaggle CSV copy). Analysis period: 2019 to 2023.
-- Revenue = all items except Cancelled and Returned (Shipped and Processing are included).

-- ============ 1. SETUP ============
CREATE DATABASE IF NOT EXISTS thelook;
USE thelook;

CREATE TABLE IF NOT EXISTS users (
  id INT PRIMARY KEY, first_name VARCHAR(100), last_name VARCHAR(100), email VARCHAR(255),
  age INT, gender VARCHAR(10), state VARCHAR(100), street_address VARCHAR(255),
  postal_code VARCHAR(30), city VARCHAR(100), country VARCHAR(100),
  latitude DOUBLE, longitude DOUBLE, traffic_source VARCHAR(50), created_at DATETIME
);

CREATE TABLE IF NOT EXISTS products (
  id INT PRIMARY KEY, cost DECIMAL(10,2), category VARCHAR(100), name VARCHAR(500),
  brand VARCHAR(255), retail_price DECIMAL(10,2), department VARCHAR(50),
  sku VARCHAR(100), distribution_center_id INT
);

CREATE TABLE IF NOT EXISTS order_items (
  id INT PRIMARY KEY, order_id INT, user_id INT, product_id INT, inventory_item_id INT,
  status VARCHAR(30), created_at DATETIME, shipped_at DATETIME, delivered_at DATETIME,
  returned_at DATETIME, sale_price DECIMAL(10,2)
);

CREATE TABLE IF NOT EXISTS orders (
  order_id INT PRIMARY KEY, user_id INT, status VARCHAR(30), gender VARCHAR(10),
  created_at DATETIME, returned_at DATETIME, shipped_at DATETIME,
  delivered_at DATETIME, num_of_item INT
);

CREATE TABLE IF NOT EXISTS distribution_centers (
  id INT PRIMARY KEY, name VARCHAR(100), latitude DOUBLE, longitude DOUBLE
);

-- ============ 2. LOAD DATA ============
-- Needs OPT_LOCAL_INFILE=1 in the Workbench connection settings.
SET GLOBAL local_infile = 1;

TRUNCATE TABLE users;
LOAD DATA LOCAL INFILE 'C:/ecommerce-analytics/data/users.csv'
INTO TABLE users CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(id, first_name, last_name, email, age, gender, state, street_address,
 postal_code, city, country, latitude, longitude, traffic_source, @c)
SET created_at = NULLIF(LEFT(@c,19),'');

TRUNCATE TABLE products;
LOAD DATA LOCAL INFILE 'C:/ecommerce-analytics/data/products.csv'
INTO TABLE products CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(id, cost, category, name, brand, retail_price, department, sku, @d)
SET distribution_center_id = TRIM(TRAILING '\r' FROM @d);

TRUNCATE TABLE order_items;
LOAD DATA LOCAL INFILE 'C:/ecommerce-analytics/data/order_items.csv'
INTO TABLE order_items CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(id, order_id, user_id, product_id, inventory_item_id, status, @c, @s, @d, @r, @p)
SET created_at = NULLIF(LEFT(@c,19),''), shipped_at = NULLIF(LEFT(@s,19),''),
    delivered_at = NULLIF(LEFT(@d,19),''), returned_at = NULLIF(LEFT(@r,19),''),
    sale_price = TRIM(TRAILING '\r' FROM @p);

TRUNCATE TABLE orders;
LOAD DATA LOCAL INFILE 'C:/ecommerce-analytics/data/orders.csv'
INTO TABLE orders CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(order_id, user_id, status, gender, @c, @r, @s, @d, @n)
SET created_at = NULLIF(LEFT(@c,19),''), returned_at = NULLIF(LEFT(@r,19),''),
    shipped_at = NULLIF(LEFT(@s,19),''), delivered_at = NULLIF(LEFT(@d,19),''),
    num_of_item = TRIM(TRAILING '\r' FROM @n);

TRUNCATE TABLE distribution_centers;
LOAD DATA LOCAL INFILE 'C:/ecommerce-analytics/data/distribution_centers.csv'
INTO TABLE distribution_centers CHARACTER SET utf8mb4
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 LINES
(id, name, latitude, @l)
SET longitude = TRIM(TRAILING '\r' FROM @l);

-- ============ 3. DATA CHECKS ============
SELECT 'users' AS table_name, COUNT(*) AS total_rows FROM users
UNION ALL SELECT 'products', COUNT(*) FROM products
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items
UNION ALL SELECT 'orders', COUNT(*) FROM orders
UNION ALL SELECT 'distribution_centers', COUNT(*) FROM distribution_centers;

SELECT COUNT(*) AS total_rows,
       SUM(sale_price IS NULL OR sale_price <= 0) AS bad_price,
       SUM(created_at IS NULL) AS missing_date,
       SUM(p.id IS NULL) AS missing_product,
       MIN(created_at) AS first_date,
       MAX(created_at) AS last_date
FROM order_items oi
LEFT JOIN products p ON p.id = oi.product_id;

-- ============ 4. MONTHLY TREND ============
WITH monthly AS (
  SELECT DATE_FORMAT(oi.created_at, '%Y-%m') AS month,
         COUNT(DISTINCT oi.order_id) AS orders,
         SUM(oi.sale_price) AS revenue,
         SUM(oi.sale_price - p.cost) AS gross_profit
  FROM order_items oi
  JOIN products p ON p.id = oi.product_id
  WHERE oi.status NOT IN ('Cancelled', 'Returned')
    AND oi.created_at < '2024-01-01'
  GROUP BY month
)
SELECT month, orders,
       ROUND(revenue, 2) AS revenue,
       ROUND(gross_profit, 2) AS gross_profit,
       ROUND(100 * gross_profit / revenue, 1) AS margin_pct,
       ROUND(100 * (revenue / LAG(revenue) OVER (ORDER BY month) - 1), 1) AS growth_pct
FROM monthly
ORDER BY month;

-- ============ 5. COHORT RETENTION ============
WITH purchases AS (
  SELECT DISTINCT user_id, EXTRACT(YEAR_MONTH FROM created_at) AS ym
  FROM order_items
  WHERE status NOT IN ('Cancelled', 'Returned')
    AND created_at < '2024-01-01'
),
cohorts AS (
  SELECT user_id, MIN(ym) AS cohort
  FROM purchases
  GROUP BY user_id
)
SELECT c.cohort,
  COUNT(DISTINCT c.user_id) AS customers,
  IF(PERIOD_ADD(c.cohort,1) <= 202312, ROUND(100 * COUNT(DISTINCT IF(PERIOD_DIFF(p.ym,c.cohort)=1, p.user_id, NULL)) / COUNT(DISTINCT c.user_id), 1), NULL) AS month_1,
  IF(PERIOD_ADD(c.cohort,3) <= 202312, ROUND(100 * COUNT(DISTINCT IF(PERIOD_DIFF(p.ym,c.cohort)=3, p.user_id, NULL)) / COUNT(DISTINCT c.user_id), 1), NULL) AS month_3,
  IF(PERIOD_ADD(c.cohort,6) <= 202312, ROUND(100 * COUNT(DISTINCT IF(PERIOD_DIFF(p.ym,c.cohort)=6, p.user_id, NULL)) / COUNT(DISTINCT c.user_id), 1), NULL) AS month_6,
  IF(PERIOD_ADD(c.cohort,12) <= 202312, ROUND(100 * COUNT(DISTINCT IF(PERIOD_DIFF(p.ym,c.cohort)=12, p.user_id, NULL)) / COUNT(DISTINCT c.user_id), 1), NULL) AS month_12
FROM cohorts c
JOIN purchases p ON p.user_id = c.user_id
GROUP BY c.cohort
ORDER BY c.cohort;

-- ============ 6. RFM SEGMENTATION ============
-- The view holds one row per customer. The Power BI file uses this result,
-- exported as data/rfm_segments.csv (set Workbench to "Don't Limit" first).
CREATE OR REPLACE VIEW rfm_segments AS
WITH base AS (
  SELECT user_id,
         DATEDIFF('2024-01-01', MAX(created_at)) AS recency_days,
         COUNT(DISTINCT order_id) AS frequency,
         SUM(sale_price) AS monetary
  FROM order_items
  WHERE status NOT IN ('Cancelled', 'Returned')
    AND created_at < '2024-01-01'
  GROUP BY user_id
),
scored AS (
  SELECT base.*,
         NTILE(5) OVER (ORDER BY recency_days DESC, user_id) AS r_score,
         NTILE(5) OVER (ORDER BY monetary, user_id) AS m_score
  FROM base
)
SELECT user_id, recency_days, frequency, monetary,
  CASE
    WHEN frequency >= 2 AND r_score >= 4 AND m_score >= 4 THEN 'Champions'
    WHEN frequency >= 2 AND r_score >= 3 THEN 'Loyal'
    WHEN frequency >= 2 THEN 'At Risk'
    WHEN r_score >= 4 THEN 'Recent One-time'
    WHEN m_score >= 4 THEN 'High Value One-time'
    ELSE 'Inactive One-time'
  END AS segment
FROM scored;

-- Segment summary
SELECT segment,
       COUNT(*) AS customers,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS customer_pct,
       ROUND(AVG(recency_days)) AS avg_recency_days,
       ROUND(AVG(monetary), 2) AS avg_spend,
       ROUND(SUM(monetary), 2) AS total_revenue
FROM rfm_segments
GROUP BY segment
ORDER BY total_revenue DESC;

-- Customer-level export
SELECT * FROM rfm_segments;

-- ============ 7. ROOT CAUSE: CANCELLATIONS AND RETURNS ============
-- 7a. Status mix
SELECT status, COUNT(*) AS items,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct,
       ROUND(SUM(sale_price), 2) AS sales_value
FROM order_items
WHERE created_at < '2024-01-01'
GROUP BY status
ORDER BY items DESC;

-- 7b. By category
SELECT p.category, COUNT(*) AS items,
       ROUND(100 * AVG(oi.status = 'Cancelled'), 1) AS cancel_pct,
       ROUND(100 * AVG(oi.status = 'Returned'), 1) AS return_pct,
       ROUND(SUM(IF(oi.status IN ('Cancelled','Returned'), oi.sale_price, 0)), 2) AS lost_value
FROM order_items oi
JOIN products p ON p.id = oi.product_id
WHERE oi.created_at < '2024-01-01'
GROUP BY p.category
ORDER BY lost_value DESC
LIMIT 10;

-- 7c. By warehouse
SELECT d.name AS warehouse, COUNT(*) AS items,
       ROUND(100 * AVG(oi.status = 'Cancelled'), 1) AS cancel_pct,
       ROUND(100 * AVG(oi.status = 'Returned'), 1) AS return_pct
FROM order_items oi
JOIN products p ON p.id = oi.product_id
JOIN distribution_centers d ON d.id = p.distribution_center_id
WHERE oi.created_at < '2024-01-01'
GROUP BY d.name
ORDER BY return_pct DESC;

-- 7d. Delivery time vs returns
SELECT CASE
         WHEN TIMESTAMPDIFF(HOUR, created_at, delivered_at) <= 48 THEN '1. 0-2 days'
         WHEN TIMESTAMPDIFF(HOUR, created_at, delivered_at) <= 96 THEN '2. 2-4 days'
         ELSE '3. 4+ days'
       END AS delivery_time,
       COUNT(*) AS delivered_items,
       ROUND(100 * AVG(status = 'Returned'), 1) AS return_pct
FROM order_items
WHERE status IN ('Complete','Returned')
  AND delivered_at IS NOT NULL
  AND created_at < '2024-01-01'
GROUP BY delivery_time
ORDER BY delivery_time;
