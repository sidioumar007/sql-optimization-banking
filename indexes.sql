-- =============================================================================
-- Indexing Strategy — Banking & Sales Analytics Database
-- Author: Sidi Oumar
--
-- Run AFTER schema.sql and seed_data.sql
-- Use EXPLAIN (ANALYZE, BUFFERS) before/after to validate index usage
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. TRANSACTIONS — Primary optimization target (120K+ rows at demo scale)
-- -----------------------------------------------------------------------------

-- Composite B-tree: covers Scenario 04 (date range + type filter)
-- Column order: equality columns first (transaction_type), then range (date)
CREATE INDEX idx_transactions_date_type
    ON transactions (transaction_type, transaction_date DESC)
    WHERE is_reversed = FALSE;

COMMENT ON INDEX idx_transactions_date_type IS
    'Partial composite index for fraud/ops queries filtering by type and date range. '
    'Partial predicate excludes reversed transactions (low selectivity noise).';

-- Account-level transaction history lookups
CREATE INDEX idx_transactions_account_date
    ON transactions (account_id, transaction_date DESC);

-- Channel-based reporting filters
CREATE INDEX idx_transactions_channel_date
    ON transactions (channel, transaction_date DESC)
    WHERE is_reversed = FALSE;

-- Reference number uniqueness checks (Scenario 08)
CREATE INDEX idx_transactions_reference
    ON transactions (reference_number)
    WHERE reference_number IS NOT NULL;

-- -----------------------------------------------------------------------------
-- 2. ACCOUNTS — Customer balance and branch reporting
-- -----------------------------------------------------------------------------

CREATE INDEX idx_accounts_customer_status
    ON accounts (customer_id, status)
    INCLUDE (balance, opened_date, branch_id);

COMMENT ON INDEX idx_accounts_customer_status IS
    'Covering index for customer account aggregations — avoids heap lookups for balance/opened_date.';

CREATE INDEX idx_accounts_branch_status
    ON accounts (branch_id, status);

CREATE INDEX idx_accounts_number
    ON accounts (account_number);

-- -----------------------------------------------------------------------------
-- 3. CUSTOMERS — Segmentation and branch assignment
-- -----------------------------------------------------------------------------

CREATE INDEX idx_customers_segment
    ON customers (segment_id)
    WHERE kyc_verified = TRUE;

CREATE INDEX idx_customers_branch
    ON customers (home_branch_id);

CREATE INDEX idx_customers_number
    ON customers (customer_number);

-- -----------------------------------------------------------------------------
-- 4. SALES — Order analytics and cross-sell queries
-- -----------------------------------------------------------------------------

CREATE INDEX idx_sales_orders_customer_date
    ON sales_orders (customer_id, order_date DESC)
    WHERE status = 'COMPLETED';

CREATE INDEX idx_sales_orders_branch_date
    ON sales_orders (branch_id, order_date DESC);

CREATE INDEX idx_sales_order_items_order
    ON sales_order_items (order_id)
    INCLUDE (product_id, line_total);

CREATE INDEX idx_products_category
    ON products (category)
    WHERE is_active = TRUE;

-- -----------------------------------------------------------------------------
-- 5. EMPLOYEES & BRANCHES — Org hierarchy lookups
-- -----------------------------------------------------------------------------

CREATE INDEX idx_employees_branch_active
    ON employees (branch_id)
    WHERE is_active = TRUE;

CREATE INDEX idx_branches_region
    ON branches (region)
    WHERE is_active = TRUE;

-- -----------------------------------------------------------------------------
-- 6. TRANSACTION ARCHIVE — Partition-level indexes (Scenario 06)
-- -----------------------------------------------------------------------------
-- Create matching indexes on each partition for partition-pruned queries.
-- PostgreSQL does NOT automatically propagate indexes to existing partitions
-- when using CREATE INDEX ON parent — use ON ONLY or per-partition creation.

CREATE INDEX idx_archive_2024_04_account
    ON transaction_archive_2024_04 (account_id, transaction_date);

CREATE INDEX idx_archive_2024_05_account
    ON transaction_archive_2024_05 (account_id, transaction_date);

CREATE INDEX idx_archive_2024_06_account
    ON transaction_archive_2024_06 (account_id, transaction_date);

-- Parent-level index template (applied to future partitions via ATTACH)
CREATE INDEX idx_transaction_archive_month_type
    ON transaction_archive (partition_month, transaction_type);

COMMENT ON INDEX idx_transaction_archive_month_type IS
    'Partition-key-leading index ensures partition pruning + efficient intra-partition scans.';

-- -----------------------------------------------------------------------------
-- 7. STATISTICS — Keep planner estimates accurate after bulk loads
-- -----------------------------------------------------------------------------

ALTER TABLE transactions ALTER COLUMN transaction_type SET STATISTICS 1000;
ALTER TABLE transactions ALTER COLUMN channel SET STATISTICS 500;
ALTER TABLE customers ALTER COLUMN segment_id SET STATISTICS 500;

ANALYZE transactions;
ANALYZE accounts;
ANALYZE customers;
ANALYZE sales_orders;
ANALYZE sales_order_items;
ANALYZE transaction_archive;

-- -----------------------------------------------------------------------------
-- Index Maintenance Notes (Production)
-- -----------------------------------------------------------------------------
-- • Monitor bloat: SELECT * FROM pg_stat_user_indexes WHERE idx_scan = 0;
-- • Reindex concurrently during low-traffic windows: REINDEX INDEX CONCURRENTLY idx_name;
-- • Drop unused indexes — each index adds write overhead on INSERT/UPDATE
-- • Use pg_stat_statements to identify queries missing index support
