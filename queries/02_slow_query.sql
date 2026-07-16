-- =============================================================================
-- Scenario 02: Deeply Nested Subqueries vs CTE
-- Business Question: Monthly revenue by product category with YoY comparison
--                  and ranking within each region.
-- =============================================================================
--
-- WHY THIS IS SLOW:
-- -----------------
-- Nested subqueries in the SELECT and FROM clauses force PostgreSQL to
-- re-execute inner queries for each nesting level. The planner cannot
-- materialize intermediate results, so the sales_orders + items join is
-- computed multiple times (once per outer aggregation layer).
--
-- Subqueries in SELECT list are particularly expensive — they run after
-- the main join, preventing predicate pushdown and join reordering.
--
-- Estimated execution: ~1.8s (repeated scans of 8K orders × 3 nesting levels)
-- =============================================================================

SELECT
    outer_q.region,
    outer_q.category,
    outer_q.order_month,
    outer_q.monthly_revenue,

    -- Nested subquery in SELECT: prior year revenue (correlated, re-scans each row)
    (
        SELECT COALESCE(SUM(soi2.line_total), 0)
        FROM sales_orders so2
        JOIN sales_order_items soi2 ON soi2.order_id = so2.order_id
        JOIN products p2 ON p2.product_id = soi2.product_id
        JOIN branches b2 ON b2.branch_id = so2.branch_id
        WHERE b2.region = outer_q.region
          AND p2.category = outer_q.category
          AND DATE_TRUNC('month', so2.order_date) = outer_q.order_month - INTERVAL '1 year'
          AND so2.status = 'COMPLETED'
    ) AS prior_year_revenue,

    -- Another nested subquery: rank within region
    (
        SELECT COUNT(*) + 1
        FROM (
            SELECT
                b3.region,
                p3.category,
                DATE_TRUNC('month', so3.order_date) AS order_month,
                SUM(soi3.line_total) AS rev
            FROM sales_orders so3
            JOIN sales_order_items soi3 ON soi3.order_id = so3.order_id
            JOIN products p3 ON p3.product_id = soi3.product_id
            JOIN branches b3 ON b3.branch_id = so3.branch_id
            WHERE so3.status = 'COMPLETED'
            GROUP BY b3.region, p3.category, DATE_TRUNC('month', so3.order_date)
        ) inner_rank
        WHERE inner_rank.region = outer_q.region
          AND inner_rank.order_month = outer_q.order_month
          AND inner_rank.rev > outer_q.monthly_revenue
    ) AS category_rank_in_region

FROM (
    SELECT
        b.region,
        p.category,
        DATE_TRUNC('month', so.order_date) AS order_month,
        SUM(soi.line_total) AS monthly_revenue
    FROM sales_orders so
    JOIN sales_order_items soi ON soi.order_id = so.order_id
    JOIN products p ON p.product_id = soi.product_id
    JOIN branches b ON b.branch_id = so.branch_id
    WHERE so.status = 'COMPLETED'
      AND so.order_date >= '2024-01-01'
    GROUP BY b.region, p.category, DATE_TRUNC('month', so.order_date)
) outer_q
ORDER BY outer_q.region, outer_q.order_month, outer_q.monthly_revenue DESC;
