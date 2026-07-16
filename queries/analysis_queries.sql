-- ============================================
-- E-Commerce Analytics: Business Question Queries
-- ============================================

-- Q1: Who are our top 10 customers by lifetime spend?
-- Technique: Window function (RANK)
SELECT 
    c.customer_id,
    c.first_name || ' ' || c.last_name AS customer_name,
    SUM(p.amount) AS total_spent,
    RANK() OVER (ORDER BY SUM(p.amount) DESC) AS spend_rank
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id
JOIN payments p ON o.order_id = p.order_id
GROUP BY c.customer_id, c.first_name, c.last_name
ORDER BY spend_rank
LIMIT 10;


-- Q2: How has cumulative revenue grown over time?
-- Technique: Window function (running SUM OVER)
SELECT 
    order_date,
    SUM(amount) AS daily_revenue,
    SUM(SUM(amount)) OVER (ORDER BY order_date) AS running_total
FROM payments p
JOIN orders o ON p.order_id = o.order_id
GROUP BY order_date
ORDER BY order_date;


-- Q3: What's the best-selling product within each category?
-- Technique: CTE + window function (ROW_NUMBER with PARTITION BY)
WITH product_sales AS (
    SELECT 
        pr.category_id,
        pr.product_id,
        pr.product_name,
        SUM(oi.quantity) AS total_units_sold,
        ROW_NUMBER() OVER (PARTITION BY pr.category_id ORDER BY SUM(oi.quantity) DESC) AS rank_in_category
    FROM products pr
    JOIN order_items oi ON pr.product_id = oi.product_id
    GROUP BY pr.category_id, pr.product_id, pr.product_name
)
SELECT c.category_name, ps.product_name, ps.total_units_sold
FROM product_sales ps
JOIN categories c ON ps.category_id = c.category_id
WHERE ps.rank_in_category = 1
ORDER BY ps.total_units_sold DESC;


-- Q4: Which customers are at risk of churn (no orders in 60+ days)?
-- Technique: HAVING with date interval
SELECT c.customer_id, c.first_name, c.last_name, c.email, MAX(o.order_date) AS last_order_date
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id
GROUP BY c.customer_id, c.first_name, c.last_name, c.email
HAVING MAX(o.order_date) < (CURRENT_DATE - INTERVAL '60 days')
ORDER BY last_order_date;


-- Q5: Which customers spend more than the average customer?
-- Technique: Correlated subquery + derived table
SELECT 
    c.customer_id,
    c.first_name || ' ' || c.last_name AS customer_name,
    (SELECT SUM(p.amount) 
     FROM orders o 
     JOIN payments p ON o.order_id = p.order_id 
     WHERE o.customer_id = c.customer_id) AS total_spent
FROM customers c
WHERE (SELECT SUM(p.amount) 
       FROM orders o 
       JOIN payments p ON o.order_id = p.order_id 
       WHERE o.customer_id = c.customer_id) > 
      (SELECT AVG(customer_total) FROM 
        (SELECT SUM(p.amount) AS customer_total 
         FROM orders o JOIN payments p ON o.order_id = p.order_id 
         GROUP BY o.customer_id) sub)
ORDER BY total_spent DESC;


-- Q6: Is revenue growing or shrinking month-over-month?
-- Technique: CTE + window function (LAG)
WITH monthly_revenue AS (
    SELECT 
        DATE_TRUNC('month', o.order_date) AS month,
        SUM(p.amount) AS revenue
    FROM orders o
    JOIN payments p ON o.order_id = p.order_id
    GROUP BY DATE_TRUNC('month', o.order_date)
)
SELECT 
    month,
    revenue,
    LAG(revenue) OVER (ORDER BY month) AS prev_month_revenue,
    ROUND(((revenue - LAG(revenue) OVER (ORDER BY month)) / LAG(revenue) OVER (ORDER BY month)) * 100, 2) AS pct_change
FROM monthly_revenue
ORDER BY month;


-- Q7: Which payment method drives the most revenue?
-- Technique: Grouped aggregation
SELECT 
    payment_method,
    COUNT(*) AS num_orders,
    ROUND(AVG(amount), 2) AS avg_order_value,
    ROUND(SUM(amount), 2) AS total_revenue
FROM payments
GROUP BY payment_method
ORDER BY total_revenue DESC;