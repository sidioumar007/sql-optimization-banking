-- =============================================================================
-- Scenario 07: Correlated Subquery with IN (Anti-Pattern)
-- Business Question: Find customers who purchased insurance products but have
--                  no active chequing account (cross-sell opportunity list).
-- =============================================================================
--
-- WHY THIS IS SLOW:
-- -----------------
-- IN (SELECT ... WHERE outer.customer_id = inner.customer_id) is syntactic
-- sugar for a correlated subquery. PostgreSQL executes the inner query once
-- per outer row, checking membership each time.
--
-- For 2,000 customers, this means 2,000 separate scans of sales_orders,
-- sales_order_items, products, and accounts. IN also handles NULLs poorly
-- (UNKNOWN logic can produce unexpected empty results).
--
-- Estimated execution: ~1.6s (correlated loop × 2K customers)
-- =============================================================================

SELECT
    c.customer_id,
    c.customer_number,
    c.first_name || ' ' || c.last_name AS customer_name,
    c.email,
    cs.segment_name,

    -- Correlated IN subquery: insurance purchase check (re-executed per customer)
    (
        SELECT MAX(so.order_date)
        FROM sales_orders so
        JOIN sales_order_items soi ON soi.order_id = so.order_id
        JOIN products p ON p.product_id = soi.product_id
        WHERE so.customer_id = c.customer_id
          AND p.category = 'Insurance'
          AND so.status = 'COMPLETED'
    ) AS last_insurance_purchase

FROM customers c
JOIN customer_segments cs ON cs.segment_id = c.segment_id

WHERE
    c.kyc_verified = TRUE

    -- Correlated IN: has insurance purchase
    AND c.customer_id IN (
        SELECT so.customer_id
        FROM sales_orders so
        JOIN sales_order_items soi ON soi.order_id = so.order_id
        JOIN products p ON p.product_id = soi.product_id
        WHERE so.customer_id = c.customer_id
          AND p.category = 'Insurance'
          AND so.status = 'COMPLETED'
    )

    -- Correlated NOT IN: no active chequing (NULL trap + per-row scan)
    AND c.customer_id NOT IN (
        SELECT a.customer_id
        FROM accounts a
        JOIN account_types at ON at.account_type_id = a.account_type_id
        WHERE a.customer_id = c.customer_id
          AND at.type_name LIKE '%Chequing%'
          AND a.status = 'ACTIVE'
    )

ORDER BY c.customer_id;
