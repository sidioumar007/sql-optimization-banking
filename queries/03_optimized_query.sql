-- =============================================================================
-- Scenario 03: Window Functions for Running Totals (KPI Reporting)
-- Business Question: Same daily cumulative deposit dashboard by region.
-- =============================================================================
--
-- OPTIMIZATION TECHNIQUE:
-- -----------------------
-- SUM() OVER (PARTITION BY ... ORDER BY ... ROWS UNBOUNDED PRECEDING)
-- computes running totals in a single ordered pass — O(n log n) for sort,
-- O(n) for the window frame scan. No self-join, no correlated subquery.
--
-- Additional optimizations:
--   - Filter transactions in CTE before joining to branches
--   - Use DATE_TRUNC for consistent date bucketing
--   - Add 7-day moving average for richer KPI context
--
-- Estimated execution: ~0.15s (96% reduction vs self-join approach)
-- =============================================================================

WITH daily_deposits AS (
    SELECT
        b.region,
        DATE_TRUNC('day', t.transaction_date)::DATE AS trade_date,
        SUM(t.amount)                          AS daily_deposits,
        COUNT(*)                               AS daily_txn_count
    FROM transactions t
    INNER JOIN accounts a ON a.account_id = t.account_id
    INNER JOIN branches b ON b.branch_id = a.branch_id
    WHERE t.transaction_type = 'DEPOSIT'
      AND t.is_reversed = FALSE
      AND t.transaction_date >= '2024-01-01'
      AND t.transaction_date < '2025-01-01'
    GROUP BY b.region, DATE_TRUNC('day', t.transaction_date)::DATE
)

SELECT
    region,
    trade_date,
    daily_deposits,
    daily_txn_count,

    -- Running total: single window frame scan
    SUM(daily_deposits) OVER (
        PARTITION BY region
        ORDER BY trade_date
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS running_total_deposits,

    SUM(daily_txn_count) OVER (
        PARTITION BY region
        ORDER BY trade_date
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS running_txn_count,

    -- 7-day moving average for trend analysis
    ROUND(
        AVG(daily_deposits) OVER (
            PARTITION BY region
            ORDER BY trade_date
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ),
        2
    ) AS deposit_7day_avg,

    -- Day-over-day change percentage
    ROUND(
        100.0 * (
            daily_deposits - LAG(daily_deposits) OVER (
                PARTITION BY region ORDER BY trade_date
            )
        ) / NULLIF(LAG(daily_deposits) OVER (
            PARTITION BY region ORDER BY trade_date
        ), 0),
        2
    ) AS dod_change_pct

FROM daily_deposits
ORDER BY region, trade_date;
