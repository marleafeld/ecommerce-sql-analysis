-- ============================================================
-- E-Commerce Customer Retention & Sales Performance Analysis
-- ============================================================

-- ------------------------------------------------------------
-- SECTION 1: DATA QUALITY CHECKS
-- ------------------------------------------------------------

-- 1.1 Check for orphaned orders (customer_id not in customers table)
SELECT o.order_id, o.customer_id
FROM orders o
LEFT JOIN customers c ON o.customer_id = c.customer_id
WHERE c.customer_id IS NULL;

-- 1.2 Check for orders with no line items
SELECT o.order_id
FROM orders o
LEFT JOIN order_items oi ON o.order_id = oi.order_id
WHERE oi.order_id IS NULL;

-- 1.3 Check for duplicate payments per order
SELECT order_id, COUNT(*) AS payment_count
FROM payments
GROUP BY order_id
HAVING COUNT(*) > 1;

-- ------------------------------------------------------------
-- SECTION 2: CORE BUSINESS QUESTIONS (joins, aggregation)
-- ------------------------------------------------------------

-- 2.1 Monthly revenue trend
SELECT
    strftime('%Y-%m', o.order_date) AS order_month,
    ROUND(SUM(p.payment_value), 2) AS monthly_revenue,
    COUNT(DISTINCT o.order_id) AS order_count
FROM orders o
JOIN payments p ON o.order_id = p.order_id
GROUP BY order_month
ORDER BY order_month;

-- 2.2 Revenue by product category
SELECT
    pr.category,
    ROUND(SUM(pr.price * oi.quantity), 2) AS category_revenue,
    COUNT(DISTINCT oi.order_id) AS orders_with_category
FROM order_items oi
JOIN products pr ON oi.product_id = pr.product_id
GROUP BY pr.category
ORDER BY category_revenue DESC;

-- 2.3 Average delivery time by customer state
SELECT
    c.customer_state,
    ROUND(AVG(o.delivery_days), 1) AS avg_delivery_days,
    COUNT(o.order_id) AS num_orders
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
GROUP BY c.customer_state
ORDER BY avg_delivery_days DESC;

-- 2.4 Repeat vs one-time customers
SELECT
    CASE WHEN order_count = 1 THEN 'One-time' ELSE 'Repeat' END AS customer_type,
    COUNT(*) AS num_customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS pct_of_customers
FROM (
    SELECT customer_id, COUNT(*) AS order_count
    FROM orders
    GROUP BY customer_id
) t
GROUP BY customer_type;

-- ------------------------------------------------------------
-- SECTION 3: WINDOW FUNCTION ANALYSIS
-- ------------------------------------------------------------

-- 3.1 Running (cumulative) monthly revenue
WITH monthly AS (
    SELECT
        strftime('%Y-%m', o.order_date) AS order_month,
        SUM(p.payment_value) AS monthly_revenue
    FROM orders o
    JOIN payments p ON o.order_id = p.order_id
    GROUP BY order_month
)
SELECT
    order_month,
    ROUND(monthly_revenue, 2) AS monthly_revenue,
    ROUND(SUM(monthly_revenue) OVER (ORDER BY order_month), 2) AS running_total_revenue
FROM monthly
ORDER BY order_month;

-- 3.2 Month-over-month revenue growth (%) using LAG()
WITH monthly AS (
    SELECT
        strftime('%Y-%m', o.order_date) AS order_month,
        SUM(p.payment_value) AS monthly_revenue
    FROM orders o
    JOIN payments p ON o.order_id = p.order_id
    GROUP BY order_month
)
SELECT
    order_month,
    ROUND(monthly_revenue, 2) AS monthly_revenue,
    ROUND(
        100.0 * (monthly_revenue - LAG(monthly_revenue) OVER (ORDER BY order_month))
        / LAG(monthly_revenue) OVER (ORDER BY order_month), 1
    ) AS mom_growth_pct
FROM monthly
ORDER BY order_month;

-- 3.3 Rank products within each category by revenue
WITH product_revenue AS (
    SELECT
        pr.product_id,
        pr.category,
        ROUND(SUM(pr.price * oi.quantity), 2) AS revenue
    FROM order_items oi
    JOIN products pr ON oi.product_id = pr.product_id
    GROUP BY pr.product_id, pr.category
)
SELECT
    category,
    product_id,
    revenue,
    RANK() OVER (PARTITION BY category ORDER BY revenue DESC) AS rank_in_category
FROM product_revenue
QUALIFY rank_in_category <= 3
ORDER BY category, rank_in_category;
-- Note: SQLite doesn't support QUALIFY natively. If running on SQLite,
-- wrap this in an outer SELECT with a WHERE clause instead (see below).

-- SQLite-compatible version of 3.3:
WITH product_revenue AS (
    SELECT
        pr.product_id,
        pr.category,
        ROUND(SUM(pr.price * oi.quantity), 2) AS revenue
    FROM order_items oi
    JOIN products pr ON oi.product_id = pr.product_id
    GROUP BY pr.product_id, pr.category
),
ranked AS (
    SELECT
        category,
        product_id,
        revenue,
        RANK() OVER (PARTITION BY category ORDER BY revenue DESC) AS rank_in_category
    FROM product_revenue
)
SELECT * FROM ranked WHERE rank_in_category <= 3
ORDER BY category, rank_in_category;

-- ------------------------------------------------------------
-- SECTION 4: COHORT RETENTION ANALYSIS
-- ------------------------------------------------------------

-- 4.1 Assign each customer a signup cohort (month of first order),
--     then measure what % of each cohort is still ordering N months later.
WITH first_order AS (
    SELECT customer_id, MIN(order_date) AS first_order_date
    FROM orders
    GROUP BY customer_id
),
cohort_orders AS (
    SELECT
        o.customer_id,
        strftime('%Y-%m', f.first_order_date) AS cohort_month,
        CAST(
            (julianday(strftime('%Y-%m-01', o.order_date)) -
             julianday(strftime('%Y-%m-01', f.first_order_date))) / 30 AS INTEGER
        ) AS month_number
    FROM orders o
    JOIN first_order f ON o.customer_id = f.customer_id
),
cohort_size AS (
    SELECT cohort_month, COUNT(DISTINCT customer_id) AS num_customers
    FROM cohort_orders
    WHERE month_number = 0
    GROUP BY cohort_month
),
retention AS (
    SELECT
        co.cohort_month,
        co.month_number,
        COUNT(DISTINCT co.customer_id) AS active_customers
    FROM cohort_orders co
    GROUP BY co.cohort_month, co.month_number
)
SELECT
    r.cohort_month,
    r.month_number,
    cs.num_customers AS cohort_size,
    r.active_customers,
    ROUND(100.0 * r.active_customers / cs.num_customers, 1) AS retention_pct
FROM retention r
JOIN cohort_size cs ON r.cohort_month = cs.cohort_month
ORDER BY r.cohort_month, r.month_number;
