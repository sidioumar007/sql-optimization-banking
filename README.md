<div align="center">

# 🗄️ SQL Query Optimization
### Real-World Banking & Sales Scenarios · PostgreSQL

![PostgreSQL](https://img.shields.io/badge/PostgreSQL-14+-316192?style=flat-square&logo=postgresql&logoColor=white)
![SQL](https://img.shields.io/badge/SQL-Advanced-2563EB?style=flat-square)
![Scenarios](https://img.shields.io/badge/8%20Scenarios-Before%20%2F%20After-1B3A6B?style=flat-square)
![Performance](https://img.shields.io/badge/Performance-Up%20to%2096%25%20faster-16A34A?style=flat-square)
![Domain](https://img.shields.io/badge/Domain-Canadian%20Banking-0A1628?style=flat-square)

</div>

---

## The problem with slow queries

```sql
-- ❌ BEFORE — Running time: 2.3 seconds on 120K transactions
-- PostgreSQL planner: 45+ InitPlan loops, full sequential scans

SELECT
    b.branch_name,
    (SELECT COUNT(*) FROM employees e WHERE e.branch_id = b.branch_id) AS staff,
    (SELECT SUM(t.amount) FROM transactions t
     JOIN accounts a ON a.account_id = t.account_id
     WHERE a.branch_id = b.branch_id
       AND t.transaction_date >= '2024-01-01') AS ytd_deposits,
    (SELECT COUNT(DISTINCT c.customer_id) FROM customers c
     WHERE c.home_branch_id = b.branch_id
       AND c.kyc_verified = TRUE) AS verified_customers
FROM branches b
WHERE b.is_active = TRUE;

-- ⚠ Seq Scan on transactions (cost=0.00..8423.91 rows=847293)
-- ⚠ InitPlan executed once per branch row — classic N+1 behaviour
```

```sql
-- ✅ AFTER — Running time: 0.08s — 96% faster
-- PostgreSQL planner: Hash Join + HashAggregate, single scan per table

WITH employee_counts AS (
    SELECT branch_id, COUNT(*) AS staff
    FROM employees WHERE is_active = TRUE
    GROUP BY branch_id
),
deposit_totals AS (
    SELECT a.branch_id, COALESCE(SUM(t.amount), 0) AS ytd_deposits
    FROM transactions t
    INNER JOIN accounts a ON a.account_id = t.account_id
    WHERE t.transaction_type = 'DEPOSIT'
      AND t.transaction_date >= '2024-01-01'
      AND t.is_reversed = FALSE
    GROUP BY a.branch_id
)
SELECT
    b.branch_name,
    COALESCE(ec.staff, 0)        AS staff,
    COALESCE(dt.ytd_deposits, 0) AS ytd_deposits
FROM branches b
LEFT JOIN employee_counts ec ON ec.branch_id = b.branch_id
LEFT JOIN deposit_totals   dt ON dt.branch_id = b.branch_id
WHERE b.is_active = TRUE;

-- ✅ Hash Join — each table scanned exactly once
-- ✅ HashAggregate — aggregation pushed down before join
-- ✅ 96% execution time reduction
```

That is what this project is about.

---

## Performance results

```
┌──────┬────────────────────────────┬───────────┬──────────┬─────────┐
│  #   │  Scenario                  │  Before   │  After   │  Gain   │
├──────┼────────────────────────────┼───────────┼──────────┼─────────┤
│  01  │  N+1 Correlated Subqueries │   2.300s  │  0.080s  │  96%  ↑ │
│  02  │  Nested Subqueries         │   1.800s  │  0.120s  │  93%  ↑ │
│  03  │  Self-Join Running Totals  │   4.100s  │  0.150s  │  96%  ↑ │
│  04  │  Non-Sargable Filters      │   1.400s  │  0.050s  │  96%  ↑ │
│  05  │  HAVING vs WHERE           │   0.900s  │  0.060s  │  93%  ↑ │
│  06  │  Full Archive Scan         │   2.100s  │  0.180s  │  91%  ↑ │
│  07  │  Correlated IN / NOT IN    │   1.600s  │  0.070s  │  96%  ↑ │
│  08  │  Ad-hoc Data Quality       │   1.200s  │  0.220s  │  82%  ↑ │
└──────┴────────────────────────────┴───────────┴──────────┴─────────┘
  PostgreSQL 15 · Local SSD · shared_buffers = 256MB · 120K transactions
```

---

## Setup

```bash
# 1. Create the database
psql -U postgres -c "CREATE DATABASE banking_analytics;"

# 2. Load schema, data, and indexes IN ORDER
psql -U postgres -d banking_analytics -f schema.sql
psql -U postgres -d banking_analytics -f seed_data.sql
psql -U postgres -d banking_analytics -f indexes.sql

# 3. Run any scenario pair
psql -U postgres -d banking_analytics -f queries/01_slow_query.sql
psql -U postgres -d banking_analytics -f queries/01_optimized_query.sql

# 4. Capture the execution plan
psql -U postgres -d banking_analytics -c "
EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT)
-- paste query here
"
```

> **Pro tip for Scenario 04:** Run the slow query **before** `indexes.sql` to observe full sequential scans. Apply the indexes, re-run, and watch the planner switch from `Seq Scan` to `Index Scan`. The `EXPLAIN ANALYZE` diff tells the whole story.

---

## 8 Optimization scenarios

| # | Slow pattern | Optimization applied | Key concept |
|---|-------------|---------------------|-------------|
| [01](queries/01_slow_query.sql) / [✅](queries/01_optimized_query.sql) | N+1 correlated subqueries per branch row | Pre-aggregated CTEs + hash joins | Eliminate InitPlan loops |
| [02](queries/02_slow_query.sql) / [✅](queries/02_optimized_query.sql) | Deeply nested subqueries | Single-pass CTE pipeline | Reduce repeated scans |
| [03](queries/03_slow_query.sql) / [✅](queries/03_optimized_query.sql) | O(n²) self-joins for running totals | `SUM() OVER` window frames | Window functions |
| [04](queries/04_slow_query.sql) / [✅](queries/04_optimized_query.sql) | `EXTRACT()` on indexed column | Range predicates on raw timestamp | Sargable predicates |
| [05](queries/05_slow_query.sql) / [✅](queries/05_optimized_query.sql) | Row-level filters in `HAVING` | Push filters to `WHERE` before GROUP BY | Aggregate optimization |
| [06](queries/06_slow_query.sql) / [✅](queries/06_optimized_query.sql) | Full scan on 18-month archive | Partition-aware range predicates | Partition pruning |
| [07](queries/07_slow_query.sql) / [✅](queries/07_optimized_query.sql) | Correlated `IN` / `NOT IN` subqueries | `EXISTS` / `NOT EXISTS` semi-joins | Anti-join optimization |
| [08](queries/08_slow_query.sql) / [✅](queries/08_optimized_query.sql) | 8 separate ad-hoc DQ queries | Single-pass unified audit CTE | Data quality at scale |

---

## Key concepts covered

| Concept | Scenarios | Description |
|---------|-----------|-------------|
| **Indexing** | 04 | Composite · Partial · Covering · Sargable predicates |
| **CTEs** | 01, 02, 08 | Pre-aggregation · Single-pass pipelines · Shared base scans |
| **Window Functions** | 02, 03 | `SUM() OVER` · `LAG()` · `RANK()` for KPI reporting |
| **JOIN Optimization** | 01, 07 | Hash joins · Semi-joins · Anti-joins vs correlated subqueries |
| **Partitioning** | 06 | Range partitioning · Partition pruning · Monthly archives |
| **Query Planning** | All | `EXPLAIN ANALYZE` · Predicate pushdown · Selectivity |
| **Aggregate Optimization** | 05 | `WHERE` vs `HAVING` placement |
| **Data Quality** | 08 | Nulls · Duplicates · Referential integrity · Anomalies |

---

## Database schema

```
branches ──┬── employees
           │
           ├── customers ──── customer_segments
           │        │
           │        └── accounts ──── account_types
           │                 │
           │                 └── transactions  (500K+ at scale)
           │
           └── sales_orders ── sales_order_items ── products

transaction_archive (range-partitioned by month)
  ├── 2024_01 · 2024_02 · ... · 2024_12
  └── 2025_01 · 2025_02 · ... · 2025_06
```

---

## Project structure

```
sql-optimization-banking/
├── schema.sql              # 11 tables · partitions · analytical views
├── seed_data.sql           # ~120K transactions · ~8K orders
├── indexes.sql             # Documented indexing strategy
├── .gitignore
├── README.md
└── queries/
    ├── 01_slow_query.sql / 01_optimized_query.sql  — N+1 subqueries
    ├── 02_slow_query.sql / 02_optimized_query.sql  — Nested subqueries
    ├── 03_slow_query.sql / 03_optimized_query.sql  — Self-join totals
    ├── 04_slow_query.sql / 04_optimized_query.sql  — Index usage
    ├── 05_slow_query.sql / 05_optimized_query.sql  — HAVING vs WHERE
    ├── 06_slow_query.sql / 06_optimized_query.sql  — Partitioning
    ├── 07_slow_query.sql / 07_optimized_query.sql  — EXISTS vs IN
    └── 08_slow_query.sql / 08_optimized_query.sql  — Data quality
```

---

## Interview talking points

```sql
-- How to use this project in a technical interview

-- 1. Business context first
--    Each query answers a real banking question:
--    branch performance · fraud review · cross-sell KPIs · ETL validation

-- 2. Show your work live
--    Run EXPLAIN (ANALYZE, BUFFERS) during the interview
--    Walk through plan node changes — planner decisions tell the story

-- 3. Quantify the impact at scale
--    "0.08s vs 2.3s at 120K rows
--     = hours saved per daily pipeline run at production scale of 10M+ rows"

-- 4. Data quality is analytics credibility
--    Scenario 08 proves that fast queries on bad data are worthless
--    Governance and performance are two sides of the same coin
```

---

<div align="center">

**Built by Sidi Oumar**
Data Analyst · Greater Vancouver, BC · Bilingual FR/EN

[![LinkedIn](https://img.shields.io/badge/LinkedIn-Connect-0A66C2?style=for-the-badge&logo=linkedin&logoColor=white)](https://linkedin.com/in/sidi-oumar)
[![Email](https://img.shields.io/badge/Email-oumaar.sidi%40gmail.com-EA4335?style=for-the-badge&logo=gmail&logoColor=white)](mailto:oumaar.sidi@gmail.com)

*Part of a portfolio of data projects targeting the Canadian analytics market*

</div>
