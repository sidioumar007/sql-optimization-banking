-- =============================================================================
-- SQL Query Optimization Portfolio — Database Schema
-- Author: Sidi Oumar
-- Target: PostgreSQL 14+
-- Domain: Retail Banking & Cross-Sell Sales Analytics
-- =============================================================================

-- Drop existing objects (safe re-run for local development)
DROP TABLE IF EXISTS sales_order_items CASCADE;
DROP TABLE IF EXISTS sales_orders CASCADE;
DROP TABLE IF EXISTS transactions CASCADE;
DROP TABLE IF EXISTS transaction_archive CASCADE;
DROP TABLE IF EXISTS accounts CASCADE;
DROP TABLE IF EXISTS account_types CASCADE;
DROP TABLE IF EXISTS products CASCADE;
DROP TABLE IF EXISTS customers CASCADE;
DROP TABLE IF EXISTS customer_segments CASCADE;
DROP TABLE IF EXISTS employees CASCADE;
DROP TABLE IF EXISTS branches CASCADE;

-- -----------------------------------------------------------------------------
-- Reference & Dimension Tables
-- -----------------------------------------------------------------------------

CREATE TABLE branches (
    branch_id       SERIAL PRIMARY KEY,
    branch_code     VARCHAR(10)  NOT NULL UNIQUE,
    branch_name     VARCHAR(100) NOT NULL,
    region          VARCHAR(50)  NOT NULL,   -- e.g. Ontario, Quebec, BC
    city            VARCHAR(50)  NOT NULL,
    province_code   CHAR(2)      NOT NULL,   -- Canadian province abbreviations
    opened_date     DATE         NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE
);

CREATE TABLE employees (
    employee_id     SERIAL PRIMARY KEY,
    branch_id       INTEGER      NOT NULL REFERENCES branches(branch_id),
    employee_code   VARCHAR(15)  NOT NULL UNIQUE,
    first_name      VARCHAR(50)  NOT NULL,
    last_name       VARCHAR(50)  NOT NULL,
    role            VARCHAR(50)  NOT NULL,   -- Teller, Advisor, Branch Manager
    hire_date       DATE         NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE
);

CREATE TABLE customer_segments (
    segment_id      SERIAL PRIMARY KEY,
    segment_code    VARCHAR(20)  NOT NULL UNIQUE,
    segment_name    VARCHAR(50)  NOT NULL,
    risk_profile    VARCHAR(20)  NOT NULL,   -- LOW, MEDIUM, HIGH
    min_balance     NUMERIC(12, 2)
);

CREATE TABLE customers (
    customer_id     SERIAL PRIMARY KEY,
    segment_id      INTEGER      REFERENCES customer_segments(segment_id),
    home_branch_id  INTEGER      NOT NULL REFERENCES branches(branch_id),
    customer_number VARCHAR(20)  NOT NULL UNIQUE,
    first_name      VARCHAR(50)  NOT NULL,
    last_name       VARCHAR(50)  NOT NULL,
    email           VARCHAR(120),
    phone           VARCHAR(20),
    date_of_birth   DATE,
    province_code   CHAR(2),
    kyc_verified    BOOLEAN      NOT NULL DEFAULT FALSE,
    created_at      TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at      TIMESTAMP
);

CREATE TABLE account_types (
    account_type_id SERIAL PRIMARY KEY,
    type_code       VARCHAR(20)  NOT NULL UNIQUE,
    type_name       VARCHAR(50)  NOT NULL,
    interest_rate   NUMERIC(6, 4),
    monthly_fee     NUMERIC(8, 2) NOT NULL DEFAULT 0.00,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE
);

CREATE TABLE accounts (
    account_id      SERIAL PRIMARY KEY,
    customer_id     INTEGER      NOT NULL REFERENCES customers(customer_id),
    account_type_id INTEGER      NOT NULL REFERENCES account_types(account_type_id),
    branch_id       INTEGER      NOT NULL REFERENCES branches(branch_id),
    account_number  VARCHAR(20)  NOT NULL UNIQUE,
    balance         NUMERIC(14, 2) NOT NULL DEFAULT 0.00,
    status          VARCHAR(20)  NOT NULL DEFAULT 'ACTIVE',  -- ACTIVE, FROZEN, CLOSED
    opened_date     DATE         NOT NULL,
    closed_date     DATE,
    CONSTRAINT chk_account_closed_date CHECK (closed_date IS NULL OR closed_date >= opened_date)
);

CREATE TABLE products (
    product_id      SERIAL PRIMARY KEY,
    product_code    VARCHAR(20)  NOT NULL UNIQUE,
    product_name    VARCHAR(100) NOT NULL,
    category        VARCHAR(50)  NOT NULL,   -- Insurance, Investment, Lending, Card
    unit_price      NUMERIC(10, 2) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE
);

-- -----------------------------------------------------------------------------
-- Fact Tables — High Volume
-- -----------------------------------------------------------------------------

CREATE TABLE sales_orders (
    order_id        SERIAL PRIMARY KEY,
    customer_id     INTEGER      NOT NULL REFERENCES customers(customer_id),
    employee_id     INTEGER      NOT NULL REFERENCES employees(employee_id),
    branch_id       INTEGER      NOT NULL REFERENCES branches(branch_id),
    order_number    VARCHAR(25)  NOT NULL UNIQUE,
    order_date      TIMESTAMP    NOT NULL,
    status          VARCHAR(20)  NOT NULL DEFAULT 'COMPLETED',
    total_amount    NUMERIC(12, 2),
    CONSTRAINT chk_order_total_nonneg CHECK (total_amount IS NULL OR total_amount >= 0)
);

CREATE TABLE sales_order_items (
    order_item_id   SERIAL PRIMARY KEY,
    order_id        INTEGER      NOT NULL REFERENCES sales_orders(order_id),
    product_id      INTEGER      NOT NULL REFERENCES products(product_id),
    quantity        INTEGER      NOT NULL CHECK (quantity > 0),
    unit_price      NUMERIC(10, 2) NOT NULL,
    line_total      NUMERIC(12, 2) NOT NULL,
    CONSTRAINT chk_line_total_nonneg CHECK (line_total >= 0)
);

-- Core transactional ledger — primary optimization target (~500K+ rows at scale)
CREATE TABLE transactions (
    transaction_id   BIGSERIAL PRIMARY KEY,
    account_id       INTEGER      NOT NULL REFERENCES accounts(account_id),
    transaction_type VARCHAR(20)  NOT NULL,  -- DEPOSIT, WITHDRAWAL, TRANSFER_IN, TRANSFER_OUT, FEE, INTEREST
    amount           NUMERIC(12, 2) NOT NULL,
    balance_after    NUMERIC(14, 2),
    description      VARCHAR(255),
    transaction_date TIMESTAMP    NOT NULL,
    reference_number VARCHAR(50),
    channel          VARCHAR(20)  NOT NULL,  -- ATM, BRANCH, ONLINE, MOBILE, WIRE
    is_reversed      BOOLEAN      NOT NULL DEFAULT FALSE
);

-- Partitioned archive for historical time-series analysis (Scenario 06)
CREATE TABLE transaction_archive (
    archive_id       BIGSERIAL,
    transaction_id   BIGINT       NOT NULL,
    account_id       INTEGER      NOT NULL,
    transaction_type VARCHAR(20)  NOT NULL,
    amount           NUMERIC(12, 2) NOT NULL,
    transaction_date TIMESTAMP    NOT NULL,
    partition_month  DATE         NOT NULL,
    PRIMARY KEY (archive_id, partition_month)
) PARTITION BY RANGE (partition_month);

-- Monthly partitions for 2024–2025 (extend as needed in production)
CREATE TABLE transaction_archive_2024_01 PARTITION OF transaction_archive
    FOR VALUES FROM ('2024-01-01') TO ('2024-02-01');
CREATE TABLE transaction_archive_2024_02 PARTITION OF transaction_archive
    FOR VALUES FROM ('2024-02-01') TO ('2024-03-01');
CREATE TABLE transaction_archive_2024_03 PARTITION OF transaction_archive
    FOR VALUES FROM ('2024-03-01') TO ('2024-04-01');
CREATE TABLE transaction_archive_2024_04 PARTITION OF transaction_archive
    FOR VALUES FROM ('2024-04-01') TO ('2024-05-01');
CREATE TABLE transaction_archive_2024_05 PARTITION OF transaction_archive
    FOR VALUES FROM ('2024-05-01') TO ('2024-06-01');
CREATE TABLE transaction_archive_2024_06 PARTITION OF transaction_archive
    FOR VALUES FROM ('2024-06-01') TO ('2024-07-01');
CREATE TABLE transaction_archive_2024_07 PARTITION OF transaction_archive
    FOR VALUES FROM ('2024-07-01') TO ('2024-08-01');
CREATE TABLE transaction_archive_2024_08 PARTITION OF transaction_archive
    FOR VALUES FROM ('2024-08-01') TO ('2024-09-01');
CREATE TABLE transaction_archive_2024_09 PARTITION OF transaction_archive
    FOR VALUES FROM ('2024-09-01') TO ('2024-10-01');
CREATE TABLE transaction_archive_2024_10 PARTITION OF transaction_archive
    FOR VALUES FROM ('2024-10-01') TO ('2024-11-01');
CREATE TABLE transaction_archive_2024_11 PARTITION OF transaction_archive
    FOR VALUES FROM ('2024-11-01') TO ('2024-12-01');
CREATE TABLE transaction_archive_2024_12 PARTITION OF transaction_archive
    FOR VALUES FROM ('2024-12-01') TO ('2025-01-01');
CREATE TABLE transaction_archive_2025_01 PARTITION OF transaction_archive
    FOR VALUES FROM ('2025-01-01') TO ('2025-02-01');
CREATE TABLE transaction_archive_2025_02 PARTITION OF transaction_archive
    FOR VALUES FROM ('2025-02-01') TO ('2025-03-01');
CREATE TABLE transaction_archive_2025_03 PARTITION OF transaction_archive
    FOR VALUES FROM ('2025-03-01') TO ('2025-04-01');
CREATE TABLE transaction_archive_2025_04 PARTITION OF transaction_archive
    FOR VALUES FROM ('2025-04-01') TO ('2025-05-01');
CREATE TABLE transaction_archive_2025_05 PARTITION OF transaction_archive
    FOR VALUES FROM ('2025-05-01') TO ('2025-06-01');
CREATE TABLE transaction_archive_2025_06 PARTITION OF transaction_archive
    FOR VALUES FROM ('2025-06-01') TO ('2025-07-01');

-- -----------------------------------------------------------------------------
-- Analytical Views (non-materialized — for reporting layer)
-- -----------------------------------------------------------------------------

CREATE OR REPLACE VIEW vw_customer_account_summary AS
SELECT
    c.customer_id,
    c.customer_number,
    c.first_name || ' ' || c.last_name AS customer_name,
    cs.segment_name,
    b.branch_name,
    COUNT(a.account_id)                  AS account_count,
    COALESCE(SUM(a.balance), 0)          AS total_balance
FROM customers c
JOIN customer_segments cs ON cs.segment_id = c.segment_id
JOIN branches b           ON b.branch_id = c.home_branch_id
LEFT JOIN accounts a      ON a.customer_id = c.customer_id AND a.status = 'ACTIVE'
GROUP BY c.customer_id, c.customer_number, c.first_name, c.last_name,
         cs.segment_name, b.branch_name;

COMMENT ON TABLE transactions IS 'High-volume ledger table — primary candidate for indexing and partition strategies';
COMMENT ON TABLE transaction_archive IS 'Range-partitioned historical store for time-bounded analytical queries';
