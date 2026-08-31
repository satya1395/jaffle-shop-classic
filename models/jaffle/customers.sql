WITH customer_orders AS (
    SELECT customer_id,
           MIN(order_date) AS first_order,
           MAX(order_date) AS most_recent_order,
           COUNT(order_id) AS number_of_orders
    FROM jaffle.stg_orders
    GROUP BY customer_id
),
customer_payments AS (
    SELECT o.customer_id, SUM(p.amount) AS total_amount
    FROM jaffle.stg_payments p
    LEFT JOIN jaffle.stg_orders o USING (order_id)
    WHERE o.status NOT IN ('returned', 'return_pending')
    GROUP BY o.customer_id
)
SELECT c.customer_id, c.first_name, c.last_name,
       co.first_order, co.most_recent_order, co.number_of_orders,
       cp.total_amount AS customer_lifetime_value
FROM jaffle.stg_customers c
LEFT JOIN customer_orders  co USING (customer_id)
LEFT JOIN customer_payments cp USING (customer_id)
