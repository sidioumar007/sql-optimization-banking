-- =============================================================================
-- Seed Data — Banking & Sales Analytics
-- Run after schema.sql. Uses generate_series for scalable sample volumes.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Branches (15 Canadian retail locations)
-- -----------------------------------------------------------------------------
INSERT INTO branches (branch_code, branch_name, region, city, province_code, opened_date) VALUES
('TOR-001', 'Bay Street Financial Centre',   'Greater Toronto',  'Toronto',       'ON', '2010-03-15'),
('TOR-002', 'Scarborough Town Centre',       'Greater Toronto',  'Scarborough',   'ON', '2012-06-01'),
('MTL-001', 'Rue Sainte-Catherine',          'Montreal Metro',   'Montreal',      'QC', '2008-11-20'),
('MTL-002', 'Laval Carrefour',               'Montreal Metro',   'Laval',         'QC', '2015-01-10'),
('VAN-001', 'Granville Street',              'Pacific',          'Vancouver',     'BC', '2009-07-04'),
('VAN-002', 'Burnaby Metrotown',             'Pacific',          'Burnaby',       'BC', '2014-09-18'),
('CGY-001', 'Stephen Avenue',                'Prairies',         'Calgary',       'AB', '2011-02-28'),
('EDM-001', 'Jasper Avenue',                 'Prairies',         'Edmonton',      'AB', '2013-05-12'),
('OTT-001', 'Rideau Centre',                 'National Capital', 'Ottawa',        'ON', '2010-08-30'),
('WPG-001', 'Portage Place',                 'Prairies',         'Winnipeg',      'MB', '2016-04-22'),
('HAL-001', 'Barrington Street',             'Atlantic',         'Halifax',       'NS', '2017-10-05'),
('QBC-001', 'Grande Allée',                  'Quebec City',      'Quebec City',   'QC', '2018-03-14'),
('SAS-001', 'Broadway Avenue',               'Prairies',         'Saskatoon',     'SK', '2019-06-19'),
('VIC-001', 'Douglas Street',                'Pacific',          'Victoria',      'BC', '2020-01-08'),
('REG-001', 'Victoria Avenue',               'Prairies',         'Regina',        'SK', '2021-11-30');

-- -----------------------------------------------------------------------------
-- Employees (~45 staff across branches)
-- -----------------------------------------------------------------------------
INSERT INTO employees (branch_id, employee_code, first_name, last_name, role, hire_date)
SELECT
    b.branch_id,
    'EMP-' || LPAD((ROW_NUMBER() OVER (ORDER BY b.branch_id, gs.n))::TEXT, 4, '0'),
    (ARRAY['Amara','Benjamin','Chloe','Daniel','Elena','Farid','Grace','Hassan','Isabelle','James',
           'Keiko','Liam','Mei','Noah','Olivia','Priya','Quinn','Ravi','Sophie','Thomas'])[1 + (gs.n % 20)],
    (ARRAY['Chen','Dupont','Singh','MacDonald','OBrien','Patel','Roy','Tremblay','Wong','Nguyen',
           'Kowalski','Fernandez','Ahmed','Johnson','Martin','Lee','Gagnon','Sharma','Campbell','Wilson'])[1 + (gs.n % 20)],
    (ARRAY['Teller','Teller','Financial Advisor','Financial Advisor','Branch Manager'])[1 + (gs.n % 5)],
    DATE '2015-01-01' + ((gs.n * 47 + b.branch_id * 13) % 3000)
FROM branches b
CROSS JOIN generate_series(1, 3) AS gs(n);

-- -----------------------------------------------------------------------------
-- Customer Segments
-- -----------------------------------------------------------------------------
INSERT INTO customer_segments (segment_code, segment_name, risk_profile, min_balance) VALUES
('RETAIL',    'Retail Banking',       'LOW',    0.00),
('PREMIUM',   'Premium Banking',      'LOW',    25000.00),
('BUSINESS',  'Small Business',       'MEDIUM', 50000.00),
('PRIVATE',   'Private Wealth',       'LOW',    250000.00),
('YOUTH',     'Youth & Student',      'LOW',    0.00),
('SENIOR',    'Senior Banking',       'LOW',    5000.00);

-- -----------------------------------------------------------------------------
-- Customers (2,000 synthetic profiles)
-- -----------------------------------------------------------------------------
INSERT INTO customers (segment_id, home_branch_id, customer_number, first_name, last_name,
                       email, phone, date_of_birth, province_code, kyc_verified, created_at)
SELECT
    1 + (gs.n % 6),
    1 + (gs.n % 15),
    'CUST-' || LPAD(gs.n::TEXT, 6, '0'),
    (ARRAY['Aiden','Brooke','Cameron','Diana','Ethan','Fatima','Gavin','Hannah','Ivan','Julia',
           'Kyle','Lena','Marcus','Nadia','Owen','Paige','Quentin','Rosa','Samuel','Tara'])[1 + (gs.n % 20)],
    (ARRAY['Anderson','Bouchard','Clarke','Desai','Evans','Fortin','Gomez','Hughes','Ibrahim','Jones',
           'Khan','Lavoie','Morris','Nelson','OConnell','Park','Quintero','Ross','Stewart','Taylor'])[1 + ((gs.n * 7) % 20)],
    'customer' || gs.n || '@email.example.ca',
    '416-555-' || LPAD((1000 + (gs.n % 9000))::TEXT, 4, '0'),
    DATE '1955-01-01' + ((gs.n * 137) % 20000),
    (ARRAY['ON','QC','BC','AB','MB','SK','NS'])[1 + (gs.n % 7)],
    (gs.n % 17) <> 0,
    TIMESTAMP '2020-01-01' + (gs.n % 1800) * INTERVAL '1 day'
FROM generate_series(1, 2000) AS gs(n);

-- Introduce intentional data quality issues for Scenario 08
UPDATE customers SET email = NULL WHERE customer_id IN (12, 45, 78, 201, 555);
UPDATE customers SET segment_id = NULL WHERE customer_id = 999;
INSERT INTO customers (segment_id, home_branch_id, customer_number, first_name, last_name,
                       email, kyc_verified, created_at)
VALUES (NULL, 1, 'CUST-DUP-001', 'Duplicate', 'Test', 'dup@test.ca', FALSE, NOW());  -- orphan segment

-- -----------------------------------------------------------------------------
-- Account Types
-- -----------------------------------------------------------------------------
INSERT INTO account_types (type_code, type_name, interest_rate, monthly_fee) VALUES
('CHK-BASIC',  'Chequing Basic',        0.0000,  4.95),
('CHK-PREM',   'Chequing Premium',      0.0005,  14.95),
('SAV-HISA',   'High Interest Savings', 0.0400,  0.00),
('SAV-TFSA',   'TFSA Savings',          0.0350,  0.00),
('SAV-RRSP',   'RRSP Savings',          0.0300,  0.00),
('BUS-OPER',   'Business Operating',    0.0010,  25.00),
('BUS-PAY',    'Business Payroll',      0.0000,  35.00);

-- -----------------------------------------------------------------------------
-- Accounts (~3,500 accounts — avg 1.75 per customer)
-- -----------------------------------------------------------------------------
INSERT INTO accounts (customer_id, account_type_id, branch_id, account_number, balance, status, opened_date)
SELECT
    c.customer_id,
    1 + ((c.customer_id * 3 + gs.n) % 7),
    c.home_branch_id,
    'ACCT-' || LPAD((c.customer_id * 10 + gs.n)::TEXT, 8, '0'),
    ROUND((RANDOM() * 85000 + 500)::NUMERIC, 2),
    CASE WHEN (c.customer_id % 97) = 0 THEN 'CLOSED' ELSE 'ACTIVE' END,
    DATE '2018-01-01' + ((c.customer_id + gs.n * 11) % 2500)
FROM customers c
CROSS JOIN generate_series(1, CASE WHEN c.customer_id % 3 = 0 THEN 2 ELSE 1 END) AS gs(n)
WHERE c.customer_number NOT LIKE 'CUST-DUP%';

-- Duplicate account number for data quality testing
INSERT INTO accounts (customer_id, account_type_id, branch_id, account_number, balance, status, opened_date)
SELECT customer_id, account_type_id, branch_id, 'ACCT-DUP-TEST', 100.00, 'ACTIVE', CURRENT_DATE
FROM accounts LIMIT 1;

-- -----------------------------------------------------------------------------
-- Products (cross-sell catalogue)
-- -----------------------------------------------------------------------------
INSERT INTO products (product_code, product_name, category, unit_price) VALUES
('INS-LIFE-01',   'Term Life Insurance 20yr',     'Insurance',   89.99),
('INS-HOME-01',   'Home Insurance Premium',       'Insurance',   145.00),
('INS-AUTO-01',   'Auto Insurance Standard',      'Insurance',   112.50),
('INV-ETF-01',    'Balanced ETF Portfolio',       'Investment',  0.00),
('INV-GIC-1YR',   '1-Year GIC 4.5%',              'Investment',  5000.00),
('INV-GIC-5YR',   '5-Year GIC 5.1%',              'Investment',  5000.00),
('LND-LOC-01',    'Personal Line of Credit',      'Lending',     0.00),
('LND-MTG-01',    'Fixed Rate Mortgage',          'Lending',     0.00),
('CRD-VISA-01',   'Visa Classic Credit Card',     'Card',        0.00),
('CRD-VISA-02',   'Visa Infinite Rewards',        'Card',        149.00),
('CRD-MC-01',     'Mastercard World Elite',       'Card',        199.00),
('BUS-CC-01',     'Business Credit Card',         'Card',        99.00);

-- -----------------------------------------------------------------------------
-- Sales Orders & Line Items (~8,000 orders over 18 months)
-- -----------------------------------------------------------------------------
INSERT INTO sales_orders (customer_id, employee_id, branch_id, order_number, order_date, status, total_amount)
SELECT
    1 + (gs.n % 2000),
    1 + (gs.n % 45),
    1 + (gs.n % 15),
    'ORD-2024-' || LPAD(gs.n::TEXT, 6, '0'),
    TIMESTAMP '2024-01-01' + (gs.n % 540) * INTERVAL '1 day' + (gs.n % 24) * INTERVAL '1 hour',
    CASE WHEN gs.n % 50 = 0 THEN 'CANCELLED' WHEN gs.n % 23 = 0 THEN 'PENDING' ELSE 'COMPLETED' END,
    NULL  -- computed after line items
FROM generate_series(1, 8000) AS gs(n);

INSERT INTO sales_order_items (order_id, product_id, quantity, unit_price, line_total)
SELECT
    o.order_id,
    1 + ((o.order_id * 7 + gs.n) % 12),
    1 + (gs.n % 3),
    p.unit_price,
    p.unit_price * (1 + (gs.n % 3))
FROM sales_orders o
CROSS JOIN generate_series(1, 1 + (o.order_id % 3)) AS gs(n)
JOIN products p ON p.product_id = 1 + ((o.order_id * 7 + gs.n) % 12);

UPDATE sales_orders so
SET total_amount = agg.line_sum
FROM (
    SELECT order_id, SUM(line_total) AS line_sum
    FROM sales_order_items
    GROUP BY order_id
) agg
WHERE so.order_id = agg.order_id;

-- -----------------------------------------------------------------------------
-- Transactions (~120,000 ledger entries — 18 months of activity)
-- -----------------------------------------------------------------------------
INSERT INTO transactions (account_id, transaction_type, amount, balance_after, description,
                          transaction_date, reference_number, channel, is_reversed)
SELECT
    1 + (gs.n % 3500),
    (ARRAY['DEPOSIT','WITHDRAWAL','TRANSFER_IN','TRANSFER_OUT','FEE','INTEREST'])[1 + (gs.n % 6)],
    ROUND((CASE WHEN gs.n % 6 IN (1, 4) THEN -1 ELSE 1 END) * (RANDOM() * 2500 + 10)::NUMERIC, 2),
    ROUND((RANDOM() * 50000)::NUMERIC, 2),
    'Transaction ref ' || gs.n,
    TIMESTAMP '2024-01-01' + (gs.n % 540) * INTERVAL '1 day' + (gs.n % 1440) * INTERVAL '1 minute',
    'TXN-' || LPAD(gs.n::TEXT, 8, '0'),
    (ARRAY['ATM','BRANCH','ONLINE','MOBILE','WIRE'])[1 + (gs.n % 5)],
    (gs.n % 500) = 0
FROM generate_series(1, 120000) AS gs(n);

-- Duplicate reference for data quality testing
INSERT INTO transactions (account_id, transaction_type, amount, balance_after, description,
                          transaction_date, reference_number, channel)
SELECT account_id, transaction_type, amount, balance_after, 'DUPLICATE REF TEST',
       transaction_date, 'TXN-DUP-REF-001', channel
FROM transactions WHERE transaction_id = 100 LIMIT 1;

INSERT INTO transactions (account_id, transaction_type, amount, balance_after, description,
                          transaction_date, reference_number, channel)
SELECT account_id, transaction_type, amount, balance_after, 'DUPLICATE REF TEST',
       transaction_date, 'TXN-DUP-REF-001', channel
FROM transactions WHERE transaction_id = 200 LIMIT 1;

-- -----------------------------------------------------------------------------
-- Transaction Archive (partitioned — mirrors subset of transactions)
-- -----------------------------------------------------------------------------
INSERT INTO transaction_archive (transaction_id, account_id, transaction_type, amount,
                                 transaction_date, partition_month)
SELECT
    t.transaction_id,
    t.account_id,
    t.transaction_type,
    t.amount,
    t.transaction_date,
    DATE_TRUNC('month', t.transaction_date)::DATE
FROM transactions t
WHERE t.transaction_date >= '2024-01-01'
  AND t.transaction_date < '2025-07-01';

-- Orphan transaction for referential integrity test (no matching account in live table)
INSERT INTO transaction_archive (transaction_id, account_id, transaction_type, amount,
                                 transaction_date, partition_month)
VALUES (999999999, 999999, 'DEPOSIT', 100.00, '2024-06-15 10:00:00', '2024-06-01');

-- -----------------------------------------------------------------------------
-- Update statistics for query planner (run after bulk load)
-- -----------------------------------------------------------------------------
ANALYZE branches;
ANALYZE employees;
ANALYZE customer_segments;
ANALYZE customers;
ANALYZE account_types;
ANALYZE accounts;
ANALYZE products;
ANALYZE sales_orders;
ANALYZE sales_order_items;
ANALYZE transactions;
ANALYZE transaction_archive;
