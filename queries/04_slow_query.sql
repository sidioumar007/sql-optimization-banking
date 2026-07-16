-- =============================================================================
-- Scenario 04: Unindexed Filter on High-Volume Transaction Table
-- Business Question: Find all mobile-channel withdrawals over $500 in Q1 2024
--                  with customer details for fraud review.
-- =============================================================================
--
-- WHY THIS IS SLOW:
-- -----------------
-- Without supporting indexes, PostgreSQL performs a Sequential Scan on the
-- 120K+ row transactions table. Functions on indexed columns (e.g.,
-- DATE(transaction_date)) and OR conditions prevent index usage even when
-- indexes exist.
--
-- This query also applies filters AFTER joining all tables, forcing a
-- nested loop through the full transaction history.
--
-- Run WITHOUT indexes.sql applied to observe Seq Scan behaviour.
-- Estimated execution: ~1.4s (full table scan + nested loop joins)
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
JOIN accounts a   ON a.account_id = t.account_id
JOIN customers c  ON c.customer_id = a.customer_id
JOIN branches b   ON b.branch_id = a.branch_id

WHERE
    -- Function on column prevents index usage
    EXTRACT(QUARTER FROM t.transaction_date) = 1
    AND EXTRACT(YEAR FROM t.transaction_date) = 2024

    -- OR condition defeats composite index selectivity
    AND (t.transaction_type = 'WITHDRAWAL' OR t.transaction_type = 'TRANSFER_OUT')

    AND t.channel IN ('MOBILE', 'ONLINE')
    AND ABS(t.amount) > 500
    AND t.is_reversed = FALSE

ORDER BY t.transaction_date DESC;
