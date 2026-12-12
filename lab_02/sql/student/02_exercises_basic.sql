
SELECT
    COALESCE(city, 'Unknown') AS city,
    COUNT(*) AS active_customers
FROM core.customers
WHERE status = 'active'
GROUP BY COALESCE(city, 'Unknown')
ORDER BY active_customers DESC, city;


SELECT
    product_id,
    product_name,
    category_id,
    unit_price,
    status
FROM core.products
ORDER BY unit_price DESC
LIMIT 10;

SELECT
    DATE_TRUNC('day', order_date)::date AS order_day,
    status,
    COUNT(*) AS total_orders
FROM core.orders
GROUP BY 1, 2
ORDER BY 1 DESC, 2;

SELECT
    DATE_TRUNC('month', order_date)::date AS order_month,
    COUNT(*) AS completed_orders,
    SUM(order_total) AS revenue,
    ROUND(AVG(order_total), 2) AS aov
FROM core.orders
WHERE status = 'completed'
GROUP BY 1
ORDER BY 1;

SELECT
    c.category_id,
    c.category_name,
    SUM(oi.quantity * oi.unit_price - oi.discount_amount) AS revenue
FROM core.order_items oi
JOIN core.orders o
    ON oi.order_id = o.order_id
JOIN core.products p
    ON oi.product_id = p.product_id
JOIN core.categories c
    ON p.category_id = c.category_id
WHERE o.status = 'completed'
GROUP BY c.category_id, c.category_name
ORDER BY revenue DESC;

SELECT
    cu.customer_id,
    cu.full_name,
    cu.city,
    COUNT(o.order_id) AS completed_orders,
    SUM(o.order_total) AS revenue
FROM core.orders o
JOIN core.customers cu
    ON o.customer_id = cu.customer_id
WHERE o.status = 'completed'
GROUP BY cu.customer_id, cu.full_name, cu.city
ORDER BY revenue DESC
LIMIT 10;

SELECT
    p.product_id,
    p.product_name,
    SUM(oi.quantity) AS total_quantity,
    SUM(oi.quantity * oi.unit_price - oi.discount_amount) AS revenue
FROM core.order_items oi
JOIN core.orders o
    ON oi.order_id = o.order_id
JOIN core.products p
    ON oi.product_id = p.product_id
WHERE o.status = 'completed'
GROUP BY p.product_id, p.product_name
ORDER BY total_quantity DESC
LIMIT 10;

SELECT
    COUNT(*) AS total_payments,
    SUM(CASE WHEN payment_status = 'success' THEN 1 ELSE 0 END) AS success_payments,
    ROUND(
        SUM(CASE WHEN payment_status = 'success' THEN 1 ELSE 0 END) * 100.0 / NULLIF(COUNT(*), 0),
        2
    ) AS payment_success_rate_pct
FROM core.payments;

SELECT
    channel,
    COUNT(*) AS completed_orders,
    SUM(order_total) AS revenue,
    ROUND(AVG(order_total), 2) AS aov
FROM core.orders
WHERE status = 'completed'
GROUP BY channel
ORDER BY revenue DESC;

WITH order_summary AS (
    SELECT SUM(order_total) AS total_orders_amount
    FROM core.orders
),
item_summary AS (
    SELECT SUM(quantity * unit_price - discount_amount) AS total_items_net_amount
    FROM core.order_items
)
SELECT
    o.total_orders_amount,
    i.total_items_net_amount,
    o.total_orders_amount - i.total_items_net_amount AS diff_amount
FROM order_summary o
CROSS JOIN item_summary i;