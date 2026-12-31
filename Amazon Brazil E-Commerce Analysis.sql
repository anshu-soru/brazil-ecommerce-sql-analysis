USE amazon;
SHOW TABLES;
SELECT 'orders' AS table_name, COUNT(*) AS row_count
FROM
    orders
UNION ALL
SELECT 'order_items', COUNT(*)
FROM
    order_items
UNION ALL
SELECT 'customers', COUNT(*)
FROM
    customers
UNION ALL
SELECT 'products', COUNT(*)
FROM
    products;
    
-- Q1. Find the total number of orders fulfilled by each seller state.

SELECT s.seller_state, COUNT(DISTINCT oi.order_id) AS total_orders
FROM
    order_items oi
    JOIN sellers s
        ON s.seller_id = oi.seller_id
GROUP BY
    s.seller_state
ORDER BY
    total_orders DESC;

/* Q2. For each product category, calculate the cumulative revenue generated as orders come in over time. */

SELECT
    t.product_category_name_english AS category,
    DATE(o.order_purchase_timestamp) AS order_date,
    round(SUM(oi.price), 2) AS daily_revenue,
    ROUND(
        SUM(SUM(oi.price)) OVER (PARTITION BY t.product_category_name_english ORDER BY
            DATE(o.order_purchase_timestamp)), 2
    ) AS cumulative_revenue
FROM
    order_items oi
    JOIN orders o
        ON oi.order_id = o.order_id
    JOIN products p
        ON oi.product_id = p.product_id
    JOIN product_category_name_translation t
        ON p.product_category_name = t.product_category_name
WHERE
    o.order_status = 'delivered'
GROUP BY
    category,
    order_date
ORDER BY
    category,
    order_date;

/* Q3. Which payment method do customers use the most, and what is the average order value for each payment type? */
-- Context: Finance team needs this before renegotiating payment provider contracts to see which method dominates and where high-value orders cluster.

SELECT
    payment_type,
    COUNT(DISTINCT order_id) AS total_orders,
    ROUND(AVG(payment_value), 2) AS avg_order_value,
    ROUND(SUM(payment_value), 2) AS total_payment_value
FROM
    order_payments
GROUP BY
    payment_type
ORDER BY
    total_orders DESC;

-- Q4. Find the customer who has spent the most money across all their orders.
-- Context: CRM team is launching a premium loyalty tier and wants to identify the single highest-spending customer to onboard them and understand a top-tier profile.

SELECT
    customer_unique_id,
    customer_state,
    customer_city,
    COUNT(DISTINCT (o.order_id)) AS total_orders,
    SUM(payment_value) AS total_spent
FROM
    customers c
    JOIN orders o
        ON c.customer_id = o.customer_id
    JOIN order_payments op
        ON op.order_id = o.order_id
GROUP BY
    customer_unique_id,
    customer_state,
    customer_city
ORDER BY
    total_spent DESC
LIMIT 1;


-- Q5. Find the average review score for each product category.
-- Context: Customer experience team tracks satisfaction at the category level to spot fulfillment issues, quality problems, or listing mismatches and prioritize fixes.

SELECT
    pt.product_category_name_english AS category,
    COUNT(r.review_id) AS total_reviews,
    ROUND(AVG(r.review_score), 2) AS avg_review
FROM order_reviews r
JOIN order_items oi
    ON oi.order_id = r.order_id
JOIN products p
    ON p.product_id = oi.product_id
JOIN product_category_name_translation pt
    ON pt.product_category_name = p.product_category_name
GROUP BY
    pt.product_category_name_english     # having count(r.review_id)>=100 with this we can remove tiny categories
ORDER BY
    avg_review ASC;


-- Q6. Find the total number of orders placed by each customer, broken down by the state they live in.
-- Context: Regional marketing team is planning state-level campaigns to target low-frequency states with acquisition offers and reward high-frequency states with loyalty perks.

SELECT 
    c.customer_state,
    c.customer_unique_id,
    COUNT(DISTINCT (o.order_id)) AS total_orders
FROM
    customers c
        JOIN
    orders o ON c.customer_id = o.customer_id
GROUP BY c.customer_state , c.customer_unique_id
ORDER BY total_orders DESC , c.customer_state;

-- Q7. Identify sellers who registered on the platform but have never fulfilled a single order.
-- Context: Seller growth team runs quarterly re-engagement campaigns targeting dormant sellers to nudge them or review for removal.

select s.seller_id,s.seller_state,s.seller_city from sellers s left join order_items oi on s.seller_id = oi.seller_id 
where oi.seller_id is null;

SELECT COUNT(DISTINCT seller_id) FROM sellers;
SELECT COUNT(DISTINCT seller_id) FROM order_items;

-- Q8. Find the top 5 product categories by total revenue.
-- Context: Merchandising team uses top revenue categories to decide homepage placement and promotional budget before major sales events (Black Friday Brazil, Dia das Mães, Cyber Monday).

SELECT
    t.product_category_name_english AS category,
    ROUND(SUM(oi.price), 2) AS total_revenue
FROM order_items oi
JOIN orders o
    ON oi.order_id = o.order_id
JOIN products p
    ON oi.product_id = p.product_id
JOIN product_category_name_translation t
    ON p.product_category_name = t.product_category_name
WHERE o.order_status = 'delivered'
GROUP BY
    t.product_category_name_english
ORDER BY
    total_revenue DESC
LIMIT 5;

-- Q9. Find the median delivery time (in days) between order placement and actual delivery.

WITH delivery_times AS (
    SELECT
        DATEDIFF(order_delivered_customer_date, order_purchase_timestamp) AS delivery_days,
        NTILE(2) OVER (
            ORDER BY DATEDIFF(order_delivered_customer_date, order_purchase_timestamp)
        ) AS half_group
    FROM orders
    WHERE order_status = 'delivered'
      AND order_delivered_customer_date IS NOT NULL
)
SELECT
    MAX(delivery_days) AS median_delivery_days
FROM delivery_times
WHERE half_group = 1;

-- Q10. Find all products that have never been ordered.
-- Context: Catalogue operations team does a quarterly clean-up of dead listings to review, reprice, or remove.

SELECT
    p.product_id,
    p.product_category_name
FROM products p
LEFT JOIN order_items oi
    ON p.product_id = oi.product_id
WHERE oi.product_id IS NULL;

SELECT COUNT(DISTINCT product_id) FROM products;
SELECT COUNT(DISTINCT product_id) FROM order_items;

-- Q11. Find sellers who have fulfilled more orders than the average seller on the platform.

WITH seller_orders AS (
    SELECT
        seller_id,
        COUNT(DISTINCT order_id) AS total_orders
    FROM order_items
    GROUP BY seller_id
)
SELECT
    seller_id,
    total_orders
FROM seller_orders
WHERE total_orders > (SELECT AVG(total_orders) FROM seller_orders)
ORDER BY total_orders DESC;

-- Q12. Find which Brazilian states have the highest average customer review score for orders delivered there.
-- Context: Last-mile delivery experience varies across Brazil (e.g., São Paulo & Rio vs. North/Northeast). Helps CX team correlate destination with satisfaction to improve logistics.
SELECT
    c.customer_state,
    COUNT(r.review_id) AS total_reviews,
    ROUND(AVG(r.review_score), 2) AS avg_review_score
FROM customers c
JOIN orders o
    ON c.customer_id = o.customer_id
JOIN order_reviews r
    ON o.order_id = r.order_id
WHERE o.order_status = 'delivered'
GROUP BY
    c.customer_state
ORDER BY
    avg_review_score DESC;
    
    -- Q13. Identify customers who have placed orders but never left a review.

SELECT DISTINCT
    c.customer_unique_id,
    c.customer_id,
    c.customer_state,
    o.order_id,
    r.review_id AS review_check
FROM customers c
JOIN orders o
    ON c.customer_id = o.customer_id
LEFT JOIN order_reviews r
    ON o.order_id = r.order_id
WHERE r.order_id IS NULL;

-- Q14. Find the month with the highest number of orders placed across the entire platform.
-- Context: Demand forecasting team uses the historical peak order month to plan warehouse capacity, temporary delivery staff, and marketing campaigns for the next peak season.

SELECT
    DATE_FORMAT(order_purchase_timestamp, '%Y-%m') AS order_month,
    COUNT(DISTINCT order_id) AS total_orders
FROM orders
WHERE order_purchase_timestamp IS NOT NULL
GROUP BY
    DATE_FORMAT(order_purchase_timestamp, '%Y-%m')
ORDER BY
    total_orders DESC
LIMIT 1;
