-- =============================================================================
-- Scenario 05: WHERE for Row Filtering, HAVING for Aggregates Only
-- Business Question: Same premium customer high-balance report.
-- =============================================================================
--
-- OPTIMIZATION TECHNIQUE:
-- -----------------------
-- Push row-level predicates to WHERE clause:
--   - segment_name filter → eliminates ~83% of customers before join
--   - opened_date filter → applied per account row before GROUP BY
--   - status = 'ACTIVE' → reduces aggregation input
--
-- Reserve HAVING exclusively for aggregate conditions (SUM, COUNT thresholds).
-- This reduces the working set entering the HashAggregate node dramatically.
--
-- Estimated execution: ~0.06s (93% reduction — smaller hash table, fewer groups)
-- =============================================================================

SELECT
    c.customer_id,
    c.customer_number,
    cs.segment_name,
    COUNT(a.account_id)       AS account_count,
    SUM(a.balance)            AS total_balance,
    MIN(a.opened_date)        AS earliest_account_opened

FROM customers c
INNER JOIN customer_segments cs ON cs.segment_id = c.segment_id
INNER JOIN accounts a           ON a.customer_id = c.customer_id
                              AND a.status = 'ACTIVE'
                              AND a.opened_date > '2020-01-01'

WHERE cs.segment_name = 'Premium Banking'
  AND c.kyc_verified = TRUE

GROUP BY
    c.customer_id,
    c.customer_number,
    cs.segment_name

-- HAVING only for aggregate-level conditions
HAVING SUM(a.balance) > 25000

ORDER BY total_balance DESC;
