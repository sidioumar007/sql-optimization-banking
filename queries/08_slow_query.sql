-- =============================================================================
-- Scenario 08: Data Quality Validation — Comprehensive Audit Suite
-- Business Question: Pre-ETL / pre-reporting data quality checks across
--                  customers, accounts, and transactions.
-- =============================================================================
--
-- WHY THIS IS SLOW (when run as separate ad-hoc queries):
-- -----------------
-- Data quality checks are often written as 15+ individual SELECT statements,
-- each scanning the same tables independently. This consolidated audit query
-- uses multiple full table scans without shared CTEs or temp tables.
--
-- In production pipelines, this pattern delays DAG completion and wastes
-- compute. The optimized version uses a single-pass CTE architecture.
--
-- Estimated execution: ~1.2s (6 independent full scans of core tables)
-- =============================================================================

-- Check 1: Duplicate customer numbers
SELECT 'duplicate_customer_numbers' AS check_name, COUNT(*) AS issue_count
FROM (
    SELECT customer_number
    FROM customers
    GROUP BY customer_number
    HAVING COUNT(*) > 1
) dups;

-- Check 2: NULL emails in verified customers
SELECT 'null_email_verified_customers' AS check_name, COUNT(*) AS issue_count
FROM customers
WHERE kyc_verified = TRUE AND email IS NULL;

-- Check 3: Orphan customers (invalid segment)
SELECT 'orphan_segment_customers' AS check_name, COUNT(*) AS issue_count
FROM customers c
LEFT JOIN customer_segments cs ON cs.segment_id = c.segment_id
WHERE c.segment_id IS NULL OR cs.segment_id IS NULL;

-- Check 4: Duplicate account numbers
SELECT 'duplicate_account_numbers' AS check_name, COUNT(*) AS issue_count
FROM (
    SELECT account_number
    FROM accounts
    GROUP BY account_number
    HAVING COUNT(*) > 1
) dups;

-- Check 5: Accounts with negative balance (business rule violation)
SELECT 'negative_balance_accounts' AS check_name, COUNT(*) AS issue_count
FROM accounts
WHERE balance < 0 AND status = 'ACTIVE';

-- Check 6: Duplicate transaction references
SELECT 'duplicate_transaction_references' AS check_name, COUNT(*) AS issue_count
FROM (
    SELECT reference_number
    FROM transactions
    WHERE reference_number IS NOT NULL
    GROUP BY reference_number
    HAVING COUNT(*) > 1
) dups;

-- Check 7: Orphan transactions (account_id not in accounts) — full scan each side
SELECT 'orphan_transactions' AS check_name, COUNT(*) AS issue_count
FROM transactions t
WHERE NOT EXISTS (
    SELECT a.account_id
    FROM accounts a
    WHERE a.account_id = t.account_id
);

-- Check 8: Archive referential integrity — orphan account_ids
SELECT 'orphan_archive_records' AS check_name, COUNT(*) AS issue_count
FROM transaction_archive ta
WHERE ta.account_id NOT IN (SELECT account_id FROM accounts);
