-- =============================================================================
-- Scenario 01: N+1 Query Pattern — Correlated Subqueries per Row
-- Business Question: For each branch, list top customers by total account balance
--                  with segment name and assigned advisor count.
-- =============================================================================
--
-- WHY THIS IS SLOW:
-- -----------------
-- This query executes a separate subquery for EVERY row in the outer result set.
-- PostgreSQL cannot batch these lookups — each correlated subquery re-scans
-- employees and accounts tables independently. With 15 branches × 3 subqueries,
-- the planner issues 45+ index/table lookups instead of 3 joined scans.
--
-- At production scale (200+ branches, 2M customers), this pattern causes
-- query times to grow linearly with result rows — classic N+1 behaviour.
--
-- Estimated execution: ~2.3s on 120K transactions / 2K customers (Seq Scan heavy)
-- =============================================================================

SELECT
    b.branch_id,
    b.branch_name,
    b.region,

    -- Correlated subquery #1: counts employees per branch (re-executed per row)
    (
        SELECT COUNT(*)
        FROM employees e
        WHERE e.branch_id = b.branch_id
          AND e.is_active = TRUE
    ) AS active_employee_count,

    -- Correlated subquery #2: total deposits per branch (full scan per branch)
    (
        SELECT COALESCE(SUM(t.amount), 0)
        FROM transactions t
        JOIN accounts a ON a.account_id = t.account_id
        WHERE a.branch_id = b.branch_id
          AND t.transaction_type = 'DEPOSIT'
          AND t.transaction_date >= '2024-01-01'
    ) AS ytd_deposit_total,

    -- Correlated subquery #3: customer count per branch
    (
        SELECT COUNT(DISTINCT c.customer_id)
        FROM customers c
        WHERE c.home_branch_id = b.branch_id
          AND c.kyc_verified = TRUE
    ) AS verified_customer_count,

    -- Correlated subquery #4: highest-balance customer name (worst offender)
    (
        SELECT c.first_name || ' ' || c.last_name
        FROM customers c
        JOIN accounts a ON a.customer_id = c.customer_id
        WHERE c.home_branch_id = b.branch_id
          AND a.status = 'ACTIVE'
        ORDER BY a.balance DESC
        LIMIT 1
    ) AS top_customer_by_balance

FROM branches b
WHERE b.is_active = TRUE
ORDER BY b.branch_name;
