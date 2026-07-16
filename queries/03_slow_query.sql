-- =============================================================================
-- Scenario 03: Running Totals via Self-Join (Anti-Pattern)
-- Business Question: Daily cumulative deposit volume per region for KPI dashboard
-- =============================================================================
--
-- WHY THIS IS SLOW:
-- -----------------
-- Self-join approach compares every row to every prior row (O(n²) complexity).
-- For 540 days × 8 regions = 4,320 daily buckets, this generates ~9.3M row
-- comparisons. Each comparison requires a join condition on date ordering.
--
-- This pattern was common pre-2003 (before window functions) and still
-- appears in legacy reporting queries. It does not scale.
--
-- Estimated execution: ~4.1s (nested loop join on growing intermediate set)
-- =============================================================================

SELECT
    daily.region,
    daily.trade_date,
    daily.daily_deposits,

    -- Self-join: sum all prior days' deposits for running total
    (
        SELECT COALESCE(SUM(prior.daily_deposits), 0)
        FROM (
            SELECT
                b2.region,
                DATE(t2.transaction_date) AS trade_date,
                SUM(t2.amount) AS daily_deposits
            FROM transactions t2
            JOIN accounts a2 ON a2.account_id = t2.account_id
            JOIN branches b2 ON b2.branch_id = a2.branch_id
            WHERE t2.transaction_type = 'DEPOSIT'
              AND t2.is_reversed = FALSE
              AND t2.transaction_date >= '2024-01-01'
              AND t2.transaction_date < '2025-01-01'
            GROUP BY b2.region, DATE(t2.transaction_date)
        ) prior
        WHERE prior.region = daily.region
          AND prior.trade_date <= daily.trade_date
    ) AS running_total_deposits,

    -- Running transaction count (another self-join)
    (
        SELECT COALESCE(SUM(prior.daily_txn_count), 0)
        FROM (
            SELECT
                b3.region,
                DATE(t3.transaction_date) AS trade_date,
                COUNT(*) AS daily_txn_count
            FROM transactions t3
            JOIN accounts a3 ON a3.account_id = t3.account_id
            JOIN branches b3 ON b3.branch_id = a3.branch_id
            WHERE t3.transaction_type = 'DEPOSIT'
              AND t3.is_reversed = FALSE
              AND t3.transaction_date >= '2024-01-01'
              AND t3.transaction_date < '2025-01-01'
            GROUP BY b3.region, DATE(t3.transaction_date)
        ) prior
        WHERE prior.region = daily.region
          AND prior.trade_date <= daily.trade_date
    ) AS running_txn_count

FROM (
    SELECT
        b.region,
        DATE(t.transaction_date) AS trade_date,
        SUM(t.amount) AS daily_deposits
    FROM transactions t
    JOIN accounts a ON a.account_id = t.account_id
    JOIN branches b ON b.branch_id = a.branch_id
    WHERE t.transaction_type = 'DEPOSIT'
      AND t.is_reversed = FALSE
      AND t.transaction_date >= '2024-01-01'
      AND t.transaction_date < '2025-01-01'
    GROUP BY b.region, DATE(t.transaction_date)
) daily
ORDER BY daily.region, daily.trade_date;
