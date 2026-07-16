-- =============================================================================
-- Scenario 05: HAVING Used for Row-Level Filtering (Anti-Pattern)
-- Business Question: List customers with Premium segment who have total balance
--                  over $25,000 and opened accounts after 2020.
-- =============================================================================
--
-- WHY THIS IS SLOW:
-- -----------------
-- Using HAVING to filter on non-aggregated columns (segment, opened_date)
-- forces PostgreSQL to:
--   1. Join ALL customers → accounts → segments first
--   2. Aggregate the entire dataset into groups
--   3. Only THEN discard rows that don't match HAVING predicates
--
-- WHERE filters rows BEFORE aggregation (cheaper). HAVING filters AFTER.
-- Mixing row-level conditions in HAVING prevents early row elimination.
--
-- Estimated execution: ~0.9s (full join + group + late filter on 3,500 accounts)
-- =============================================================================

SELECT
    c.customer_id,
    c.customer_number,
    cs.segment_name,
    COUNT(a.account_id)       AS account_count,
    SUM(a.balance)            AS total_balance,
    MIN(a.opened_date)        AS earliest_account_opened

FROM customers c
JOIN customer_segments cs ON cs.segment_id = c.segment_id
JOIN accounts a           ON a.customer_id = c.customer_id

GROUP BY
    c.customer_id,
    c.customer_number,
    cs.segment_name

-- Row-level filters incorrectly placed in HAVING (evaluated post-aggregation)
HAVING cs.segment_name = 'Premium Banking'
   AND MIN(a.opened_date) > '2020-01-01'
   AND SUM(a.balance) > 25000
   AND COUNT(a.account_id) >= 1

ORDER BY total_balance DESC;
