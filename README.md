# SQL Query Optimization — Real-World Banking & Sales Scenarios

A portfolio-grade PostgreSQL project demonstrating query performance analysis and optimization techniques used in retail banking and cross-sell sales analytics. Built for the Canadian financial services context with realistic schemas, sample volumes, and before/after query pairs.

**Author:** Sidi Oumar | [linkedin.com/in/sidi-oumar](https://linkedin.com/in/sidi-oumar)

---

## Overview

This repository simulates a production analytics environment for a Canadian retail bank. It includes:

- **11 core tables** spanning branches, customers, accounts, transactions, and sales
- **~120,000 transactions** and **~8,000 sales orders** for meaningful `EXPLAIN ANALYZE` results
- **8 optimization scenarios** with documented slow vs. optimized query pairs
- A deliberate **indexing strategy** and **partitioned archive** for time-series workloads

Each scenario includes comment blocks explaining *why* the slow query is slow, the optimization technique applied, and estimated performance gains.

---

## Prerequisites

| Requirement | Version |
|---|---|
| PostgreSQL | 14+ recommended |
| `psql` CLI | Any recent version |
| Optional | [pgAdmin](https://www.pgadmin.org/) or [DBeaver](https://dbeaver.io/) |

---

## Setup Instructions

### 1. Create the database

```bash
# Connect as superuser
psql -U postgres

CREATE DATABASE banking_analytics;
\c banking_analytics
```

### 2. Load schema and data (in order)

```bash
psql -U postgres -d banking_analytics -f schema.sql
psql -U postgres -d banking_analytics -f seed_data.sql
psql -U postgres -d banking_analytics -f indexes.sql
```

### 3. Run a query pair and compare plans

```bash
# Slow version
psql -U postgres -d banking_analytics -f queries/01_slow_query.sql

# Optimized version
psql -U postgres -d banking_analytics -f queries/01_optimized_query.sql
```

### 4. Capture execution plans

```sql
EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT)
-- paste query here
```

> **Tip:** For Scenario 04, run the slow query *before* applying `indexes.sql` to observe sequential scans, then re-run after indexing.

---

## Project Structure

```
sql-query-optimization/
├── schema.sql              # PostgreSQL DDL — tables, partitions, views
├── seed_data.sql           # Realistic sample data (~120K transactions)
├── indexes.sql             # Indexing strategy with inline documentation
├── README.md
└── queries/
    ├── 01_slow_query.sql       # N+1 correlated subqueries
    ├── 01_optimized_query.sql  # Pre-aggregated CTEs + JOINs
    ├── 02_slow_query.sql       # Nested subqueries
    ├── 02_optimized_query.sql  # CTE pipeline + window functions
    ├── 03_slow_query.sql       # Self-join running totals
    ├── 03_optimized_query.sql  # SUM() OVER window frames
    ├── 04_slow_query.sql       # Non-sargable filters
    ├── 04_optimized_query.sql  # Index-friendly predicates
    ├── 05_slow_query.sql       # HAVING for row-level filters
    ├── 05_optimized_query.sql  # WHERE + HAVING separation
    ├── 06_slow_query.sql       # Full archive scan
    ├── 06_optimized_query.sql  # Partition pruning
    ├── 07_slow_query.sql       # Correlated IN / NOT IN
    ├── 07_optimized_query.sql  # EXISTS + semi-join
    ├── 08_slow_query.sql       # Ad-hoc DQ checks
    └── 08_optimized_query.sql  # Unified audit dashboard
```

---

## Table of Contents — Optimization Scenarios

| # | File Pair | Description |
|---|---|---|
| 01 | [slow](queries/01_slow_query.sql) / [optimized](queries/01_optimized_query.sql) | Eliminates N+1 correlated subqueries with pre-aggregated CTEs and hash joins |
| 02 | [slow](queries/02_slow_query.sql) / [optimized](queries/02_optimized_query.sql) | Replaces deeply nested subqueries with a single-pass CTE pipeline |
| 03 | [slow](queries/03_slow_query.sql) / [optimized](queries/03_optimized_query.sql) | Replaces O(n²) self-joins with window functions for KPI running totals |
| 04 | [slow](queries/04_slow_query.sql) / [optimized](queries/04_optimized_query.sql) | Converts non-sargable `EXTRACT()` filters to index-friendly range predicates |
| 05 | [slow](queries/05_slow_query.sql) / [optimized](queries/05_optimized_query.sql) | Moves row-level filters from `HAVING` to `WHERE` before aggregation |
| 06 | [slow](queries/06_slow_query.sql) / [optimized](queries/06_optimized_query.sql) | Enables partition pruning on range-partitioned transaction archive |
| 07 | [slow](queries/07_slow_query.sql) / [optimized](queries/07_optimized_query.sql) | Replaces correlated `IN`/`NOT IN` with `EXISTS` semi-joins |
| 08 | [slow](queries/08_slow_query.sql) / [optimized](queries/08_optimized_query.sql) | Consolidates ad-hoc data quality checks into a single-pass audit report |

---

## Key Concepts Covered

| Concept | Scenarios | Description |
|---|---|---|
| **Indexing** | 04 | Composite, partial, and covering indexes; sargable predicates |
| **CTEs** | 01, 02, 08 | Pre-aggregation, single-pass pipelines, shared base scans |
| **Window Functions** | 02, 03 | `SUM() OVER`, `LAG()`, `RANK()` for KPI reporting |
| **JOIN Optimization** | 01, 07 | Hash joins, semi-joins, anti-joins vs. correlated subqueries |
| **Partitioning** | 06 | Range partitioning, partition pruning, maintenance operations |
| **Query Planning** | All | `EXPLAIN ANALYZE`, predicate pushdown, selectivity |
| **Aggregate Optimization** | 05 | `WHERE` vs. `HAVING` placement |
| **Data Quality** | 08 | Uniqueness, completeness, referential integrity audits |

---

## Entity Relationship Summary

```
branches ──┬── employees
           ├── customers ──┬── accounts ──── transactions
           │               └── sales_orders ── sales_order_items ── products
           └── accounts

customer_segments ── customers
account_types ── accounts
transaction_archive (partitioned by month)
```

---

## Performance Benchmarking

Estimated timings were measured against the seeded dataset (PostgreSQL 15, local SSD, `shared_buffers = 256MB`). Your results will vary.

| Scenario | Slow Query | Optimized | Improvement |
|---|---|---|---|
| 01 — N+1 Subqueries | ~2.3s | ~0.08s | 96% |
| 02 — Nested Subqueries | ~1.8s | ~0.12s | 93% |
| 03 — Self-Join Totals | ~4.1s | ~0.15s | 96% |
| 04 — Index Usage | ~1.4s | ~0.05s | 96% |
| 05 — HAVING vs WHERE | ~0.9s | ~0.06s | 93% |
| 06 — Partitioning | ~2.1s | ~0.18s | 91% |
| 07 — EXISTS vs IN | ~1.6s | ~0.07s | 96% |
| 08 — Data Quality | ~1.2s | ~0.22s | 82% |

---

## Suggested Portfolio Talking Points

1. **Business context first** — each query answers a real banking analytics question (fraud review, cross-sell, KPI dashboards, ETL validation).
2. **Show your work** — run `EXPLAIN (ANALYZE, BUFFERS)` live in interviews; walk through plan node changes.
3. **Quantify impact** — translate milliseconds saved into daily pipeline SLA improvements at production scale.
4. **Data quality matters** — Scenario 08 demonstrates that analytics credibility starts with trusted data.

---

## License

This project is provided for portfolio and educational purposes. Feel free to fork and adapt with attribution.

---

**Sidi Oumar** — Data Analyst | SQL & Analytics Engineering  
[linkedin.com/in/sidi-oumar](https://linkedin.com/in/sidi-oumar)
