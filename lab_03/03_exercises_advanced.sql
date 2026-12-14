-- Buổi 3
-- TODO 1: Refactor business report bằng CTE nhiều bước
WITH completed_item_sales AS (
	SELECT 
		o.order_id,
		o.channel,
		oi.product_id,
		oi.quantity,
		(oi.quantity * oi.unit_price - oi.discount_amount) AS item_revenue
	FROM core.orders AS o
	JOIN core.order_items oi ON o.order_id = oi.order_id
	WHERE o.status = 'completed'
),
category_channel_summary AS (
    SELECT 
        c.category_name,
        cis.channel,
        COUNT(DISTINCT cis.order_id) AS completed_orders,
        SUM(cis.quantity) AS total_units,
        SUM(cis.item_revenue) AS revenue
    FROM completed_item_sales cis
    JOIN core.products p 
        ON cis.product_id = p.product_id
    JOIN core.categories c 
        ON p.category_id = c.category_id
    GROUP BY c.category_name, cis.channel
)
SELECT 
	category_name,
	channel,
	completed_orders,
	total_units,
	revenue,
	ROUND(revenue * 100.0 / SUM(revenue) OVER (), 2) AS revenue_share_pct
FROM category_channel_summary 
ORDER BY revenue DESC;


-- TODO 2: Running revenue theo ngày
WITH daily_sales AS (
    SELECT
        DATE_TRUNC('day', order_date)::date AS order_day,
        COUNT(order_id) AS completed_orders,
        SUM(order_total) AS daily_revenue
    FROM core.orders
    WHERE status = 'completed'
    GROUP BY 1
)
SELECT
    order_day,
    completed_orders,
    daily_revenue,
    SUM(daily_revenue) OVER (
        ORDER BY order_day	
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS running_revenue
FROM daily_sales
ORDER BY order_day;
-- TODO 3: DENSE_RANK product trong từng category
WITH product_revenue AS (
    SELECT
        c.category_id,
        c.category_name,
        p.product_id,
        p.product_name,
        SUM(oi.quantity) AS total_quantity,
        SUM(oi.quantity * oi.unit_price - oi.discount_amount) AS revenue
    FROM core.order_items oi
    JOIN core.orders o
        ON oi.order_id = o.order_id
    JOIN core.products p
        ON oi.product_id = p.product_id
    JOIN core.categories c
        ON p.category_id = c.category_id
    WHERE o.status = 'completed'
    GROUP BY c.category_id, c.category_name, p.product_id, p.product_name
)
SELECT
    category_name,
    product_id,
    product_name,
    total_quantity,
    revenue,
    DENSE_RANK() OVER (
        PARTITION BY category_id
        ORDER BY revenue DESC
    ) AS rank_in_category
FROM product_revenue
ORDER BY category_name, rank_in_category, product_id;
-- TODO 4: first_purchase, recency, frequency, monetary
WITH reference_date AS (
    SELECT MAX(order_date)::date AS snapshot_date
    FROM core.orders
    WHERE status = 'completed'
),
customer_rfm AS (
    SELECT
        customer_id,
        MIN(order_date)::date AS first_purchase,
        MAX(order_date)::date AS last_purchase,
        COUNT(DISTINCT order_id) AS frequency,
        SUM(order_total) AS monetary
    FROM core.orders
    WHERE status = 'completed'
    GROUP BY customer_id
)
SELECT
    cu.customer_id,
    cu.full_name,
    cu.city,
    r.first_purchase,
    r.last_purchase,
    (rd.snapshot_date - r.last_purchase) AS recency_days,
    r.frequency,
    r.monetary
FROM customer_rfm r
JOIN core.customers cu
    ON r.customer_id = cu.customer_id
CROSS JOIN reference_date rd
ORDER BY r.monetary DESC, r.frequency DESC;
-- TODO 5: cohort_month × activity_month
WITH monthly_orders AS (
    SELECT DISTINCT
        customer_id,
        DATE_TRUNC('month', order_date)::date AS activity_month
    FROM core.orders
    WHERE status = 'completed'
),
customer_cohorts AS (
    SELECT
        customer_id,
        MIN(activity_month) AS cohort_month
    FROM monthly_orders
    GROUP BY customer_id
),
cohort_counts AS (
    SELECT
        cc.cohort_month,
        mo.activity_month,
        (
            (EXTRACT(YEAR FROM mo.activity_month) - EXTRACT(YEAR FROM cc.cohort_month)) * 12
            + (EXTRACT(MONTH FROM mo.activity_month) - EXTRACT(MONTH FROM cc.cohort_month))
        )::int AS month_index,
        COUNT(DISTINCT mo.customer_id) AS active_customers
    FROM customer_cohorts cc
    JOIN monthly_orders mo
        ON cc.customer_id = mo.customer_id
    GROUP BY 1, 2, 3
)
SELECT
    cohort_month,
    activity_month,
    month_index,
    active_customers,
    FIRST_VALUE(active_customers) OVER (
        PARTITION BY cohort_month
        ORDER BY month_index
    ) AS cohort_size,
    ROUND(
        active_customers * 100.0 / FIRST_VALUE(active_customers) OVER (
            PARTITION BY cohort_month
            ORDER BY month_index
        ),
        2
    ) AS retention_rate_pct
FROM cohort_counts
ORDER BY cohort_month, month_index;
