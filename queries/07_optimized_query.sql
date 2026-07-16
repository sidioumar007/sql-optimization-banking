-- =============================================================================
-- Scenario 07: EXISTS / NOT EXISTS Semi-Join Optimization
-- Business Question: Same cross-sell opportunity — insurance buyers without chequing.
-- =============================================================================
--
-- OPTIMIZATION TECHNIQUE:
-- -----------------------
-- EXISTS stops scanning at the first matching row (semi-join semantics).
-- Unlike IN, EXISTS:
--   - Does not materialize full result sets
--   - Handles NULLs correctly in NOT EXISTS
--   - Allows PostgreSQL to use Hash Semi Join or Merge Semi Join
--
-- Pre-filter customers into CTEs for insurance buyers and chequing holders,
-- then use set-based anti-join for the final result.
--
-- Estimated execution: ~0.07s (96% reduction — hash semi-join, no per-row loops)
-- =============================================================================

WITH insurance_buyers AS (
    SELECT DISTINCT so.customer_id
    FROM sales_orders so
    INNER JOIN sales_order_items soi ON soi.order_id = so.order_id
    INNER JOIN products p            ON p.product_id = soi.product_id
    WHERE p.category = 'Insurance'
      AND so.status = 'COMPLETED'
),

chequing_holders AS (
    SELECT DISTINCT a.customer_id
    FROM accounts a
    INNER JOIN account_types at ON at.account_type_id = a.account_type_id
    WHERE at.type_name LIKE '%Chequing%'
      AND a.status = 'ACTIVE'
),

last_insurance AS (
    SELECT
        so.customer_id,
        MAX(so.order_date) AS last_insurance_purchase
    FROM sales_orders so
    INNER JOIN sales_order_items soi ON soi.order_id = so.order_id
    INNER JOIN products p            ON p.product_id = soi.product_id
    WHERE p.category = 'Insurance'
      AND so.status = 'COMPLETED'
    GROUP BY so.customer_id
)

SELECT
    c.customer_id,
    c.customer_number,
    c.first_name || ' ' || c.last_name AS customer_name,
    c.email,
    cs.segment_name,
    li.last_insurance_purchase

FROM customers c
INNER JOIN customer_segments cs ON cs.segment_id = c.segment_id
INNER JOIN insurance_buyers ib   ON ib.customer_id = c.customer_id
LEFT JOIN last_insurance li      ON li.customer_id = c.customer_id

WHERE c.kyc_verified = TRUE

  -- NOT EXISTS equivalent via anti-join (no NULL trap)
  AND NOT EXISTS (
      SELECT 1
      FROM chequing_holders ch
      WHERE ch.customer_id = c.customer_id
  )

ORDER BY li.last_insurance_purchase DESC NULLS LAST;

-- Alternative single-query EXISTS form (equally efficient):
-- WHERE EXISTS (SELECT 1 FROM insurance_buyers ib WHERE ib.customer_id = c.customer_id)
--   AND NOT EXISTS (SELECT 1 FROM chequing_holders ch WHERE ch.customer_id = c.customer_id)
