-- =============================================================================
-- Scenario 04: Index-Friendly Predicate Design
-- Business Question: Same fraud review query — mobile/online withdrawals > $500
-- =============================================================================
--
-- OPTIMIZATION TECHNIQUE:
-- -----------------------
-- 1. Replace EXTRACT() with sargable range predicates on transaction_date
--    → enables B-tree index range scan (idx_transactions_date_type)
-- 2. Replace OR with IN clause for cleaner index intersection
-- 3. Apply high-selectivity filters on transactions BEFORE joining
-- 4. Requires indexes from indexes.sql (composite + partial indexes)
--
-- Sargable = Search ARGument ABLE — predicates written so the index can be used
--
-- Estimated execution: ~0.05s (96% reduction with Index Scan + Bitmap Heap Scan)
-- Verify with: EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT)
-- =============================================================================

SELECT
    t.transaction_id,
    t.transaction_date,
    t.amount,
    t.channel,
    t.reference_number,
    a.account_number,
    c.customer_number,
    c.first_name || ' ' || c.last_name AS customer_name,
    c.email,
    b.branch_name

FROM transactions t
INNER JOIN accounts a  ON a.account_id = t.account_id
INNER JOIN customers c ON c.customer_id = a.customer_id
INNER JOIN branches b  ON b.branch_id = a.branch_id

WHERE
    -- Sargable date range (index-friendly)
    t.transaction_date >= '2024-01-01'
    AND t.transaction_date < '2024-04-01'

    -- IN preferred over OR for planner index selection
    AND t.transaction_type IN ('WITHDRAWAL', 'TRANSFER_OUT')

    AND t.channel IN ('MOBILE', 'ONLINE')
    AND ABS(t.amount) > 500
    AND t.is_reversed = FALSE

ORDER BY t.transaction_date DESC;
