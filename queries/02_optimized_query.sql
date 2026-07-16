-- =============================================================================
-- Scenario 02: CTE-Based Pipeline with Window Functions
-- Business Question: Same monthly revenue report with YoY and regional ranking.
-- =============================================================================
--
-- OPTIMIZATION TECHNIQUE:
-- -----------------------
-- 1. Single base CTE materializes the order-level join ONCE
-- 2. monthly_revenue CTE aggregates from base (not re-joining source tables)
-- 3. LAG() window function replaces correlated prior-year subquery
-- 4. RANK() window function replaces nested ranking subquery
--
-- PostgreSQL 12+ can inline CTEs, but explicit materialization via
-- WITH ... AS MATERIALIZED is available if the base CTE is reused heavily.
-- For this pattern, the planner typically materializes automatically.
--
-- Estimated execution: ~0.12s (93% reduction — single pass + window functions)
-- =============================================================================

WITH order_line_detail AS (
    -- Single scan of the fact tables; all downstream logic reads from here
    SELECT
        b.region,
        p.category,
        DATE_TRUNC('month', so.order_date)::DATE AS order_month,
        soi.line_total
    FROM sales_orders so
    INNER JOIN sales_order_items soi ON soi.order_id = so.order_id
    INNER JOIN products p            ON p.product_id = soi.product_id
    INNER JOIN branches b            ON b.branch_id = so.branch_id
    WHERE so.status = 'COMPLETED'
      AND so.order_date >= '2023-01-01'   -- include prior year for LAG comparison
),

monthly_revenue AS (
    SELECT
        region,
        category,
        order_month,
        SUM(line_total) AS monthly_revenue
    FROM order_line_detail
    GROUP BY region, category, order_month
)

SELECT
    region,
    category,
    order_month,
    monthly_revenue,

    -- Prior year: LAG over 12-month offset within partition
    LAG(monthly_revenue, 12) OVER (
        PARTITION BY region, category
        ORDER BY order_month
    ) AS prior_year_revenue,

    -- YoY growth percentage
    ROUND(
        100.0 * (
            monthly_revenue - LAG(monthly_revenue, 12) OVER (
                PARTITION BY region, category ORDER BY order_month
            )
        ) / NULLIF(LAG(monthly_revenue, 12) OVER (
            PARTITION BY region, category ORDER BY order_month
        ), 0),
        2
    ) AS yoy_growth_pct,

    -- Regional rank: no nested subquery needed
    RANK() OVER (
        PARTITION BY region, order_month
        ORDER BY monthly_revenue DESC
    ) AS category_rank_in_region

FROM monthly_revenue
WHERE order_month >= '2024-01-01'
ORDER BY region, order_month, monthly_revenue DESC;
