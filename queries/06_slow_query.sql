-- =============================================================================
-- Scenario 06: Full Table Scan on Unpartitioned Time-Series Data
-- Business Question: Q2 2024 archived transaction summary by type and channel
-- =============================================================================
--
-- WHY THIS IS SLOW:
-- -----------------
-- Querying transaction_archive without a partition key in the WHERE clause
-- forces PostgreSQL to scan ALL monthly partitions (18 partitions × ~6,700 rows).
-- Even with a date filter on transaction_date (not partition_month), the
-- planner cannot prune partitions because the partition key differs from
-- the filter column.
--
-- This simulates querying a large monolithic archive table — common in
-- systems that grew without partition strategy.
--
-- Estimated execution: ~2.1s at scale (linear growth with archive history)
-- =============================================================================

SELECT
    t.transaction_type,
    t.channel,
    DATE_TRUNC('week', t.transaction_date) AS txn_week,
    COUNT(*)                               AS txn_count,
    SUM(t.amount)                          AS total_amount,
    AVG(t.amount)                          AS avg_amount,
    PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY t.amount) AS p95_amount

FROM (
    -- Simulates querying archive as a single flat table (no partition pruning)
    SELECT
        transaction_id,
        account_id,
        transaction_type,
        amount,
        transaction_date,
        'MOBILE' AS channel  -- archive lacks channel; simulated for report shape
    FROM transaction_archive
) t

WHERE
    -- Filter on transaction_date, NOT partition_month → no pruning
    t.transaction_date >= '2024-04-01'
    AND t.transaction_date < '2024-07-01'

GROUP BY
    t.transaction_type,
    t.channel,
    DATE_TRUNC('week', t.transaction_date)

ORDER BY txn_week, total_amount DESC;
