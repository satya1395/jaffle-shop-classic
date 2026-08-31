SELECT id AS payment_id, order_id, payment_method,
       amount / 100.0 AS amount          -- cents -> dollars
FROM raw.payments
