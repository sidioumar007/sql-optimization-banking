-- =============================================================================
-- Scenario 01: N+1 → JOIN Optimization with Pre-Aggregated CTEs
-- Business Question: Same as slow version — branch performance dashboard.
-- =============================================================================
--
-- OPTIMIZATION TECHNIQUE:
-- -----------------------
-- Replace correlated subqueries with LEFT JOINs to pre-aggregated CTEs.
-- Each source table is scanned ONCE, grouped by branch_id, then joined.
-- PostgreSQL can parallelize these aggregation CTEs and use hash joins.
--
-- Key principles:
--   1. Aggregate first, join second (reduce row count before join)
--   2. Filter early in CTEs (transaction_date, is_active)
--   3. DISTINCT ON for top-N-per-group instead of ORDER BY in subquery
--
-- Estimated execution: ~0.08s (96% reduction vs correlated subquery approach)
-- EXPLAIN (ANALYZE, BUFFERS) should show: Hash Join + HashAggregate, no InitPlan loops
-- =============================================================================

WITH employee_counts AS (
    SELECT
        branch_id,
        COUNT(*) AS active_employee_count
    FROM employees
    WHERE is_active = TRUE
    GROUP BY branch_id
),

deposit_totals AS (
    SELECT
        a.branch_id,
        COALESCE(SUM(t.amount), 0) AS ytd_deposit_total
    FROM transactions t
    INNER JOIN accounts a ON a.account_id = t.account_id
    WHERE t.transaction_type = 'DEPOSIT'
      AND t.transaction_date >= '2024-01-01'
      AND t.is_reversed = FALSE
    GROUP BY a.branch_id
),

verified_customers AS (
    SELECT
        home_branch_id AS branch_id,
        COUNT(*) AS verified_customer_count
    FROM customers
    WHERE kyc_verified = TRUE
    GROUP BY home_branch_id
),

top_customers AS (
    SELECT DISTINCT ON (c.home_branch_id)
        c.home_branch_id AS branch_id,
        c.first_name || ' ' || c.last_name AS top_customer_by_balance
    FROM customers c
    INNER JOIN accounts a ON a.customer_id = c.customer_id
    WHERE a.status = 'ACTIVE'
    ORDER BY c.home_branch_id, a.balance DESC
)

SELECT
    b.branch_id,
    b.branch_name,
    b.region,
    COALESCE(ec.active_employee_count, 0)     AS active_employee_count,
    COALESCE(dt.ytd_deposit_total, 0)         AS ytd_deposit_total,
    COALESCE(vc.verified_customer_count, 0)     AS verified_customer_count,
    tc.top_customer_by_balance
FROM branches b
LEFT JOIN employee_counts    ec ON ec.branch_id = b.branch_id
LEFT JOIN deposit_totals       dt ON dt.branch_id = b.branch_id
LEFT JOIN verified_customers   vc ON vc.branch_id = b.branch_id
LEFT JOIN top_customers        tc ON tc.branch_id = b.branch_id
WHERE b.is_active = TRUE
ORDER BY b.branch_name;
