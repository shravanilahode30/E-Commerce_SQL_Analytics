# E-Commerce Order Management & Analytics (PostgreSQL)

A fully relational e-commerce database built from scratch in PostgreSQL, covering schema design, indexing, advanced querying, views, stored functions, triggers, and transaction control. Built to demonstrate end-to-end SQL Developer skills, not just querying an existing dataset.

## Overview

This project models a realistic e-commerce order management system: customers, products, categories, orders, order line items, and payments. It includes 500 customers, 117 products, 2,000 orders, and 6,000+ order line items — generated with Python/Faker to simulate realistic volume and relationships rather than a handful of toy rows.

## Schema Design

![ER Diagram](er_diagram.png)

**6 tables, 3rd normal form:**
- `customers` — customer profile and signup data
- `categories` — product category lookup
- `products` — catalog, price, and stock level
- `orders` — one row per purchase event
- `order_items` — line items per order (many-to-many bridge between orders and products)
- `payments` — one payment record per order

**Design decisions worth noting:**
- `order_items.unit_price_at_purchase` is stored separately from `products.unit_price` — prices change over time, and a real system must preserve what was actually paid historically, not just reference the current catalog price.
- Two custom `ENUM` types (`order_status`, `payment_method_type`) enforce valid values at the database level rather than relying on application-layer validation.
- All foreign keys, `CHECK` constraints (e.g., `quantity > 0`, `unit_price >= 0`), and `NOT NULL`/`UNIQUE` constraints are enforced by the schema itself.

## Indexing & Query Performance

Six indexes were added on foreign key columns and `orders.order_date`, since Postgres does **not** auto-index foreign keys (only primary keys and unique constraints get automatic indexes).

```sql
CREATE INDEX idx_orders_customer_id ON orders(customer_id);
-- + 5 more (see schema.sql)
```

Verified with `EXPLAIN ANALYZE` that the query planner uses the new index (Bitmap Index Scan) rather than a full sequential scan when filtering by customer:

```
Bitmap Heap Scan on orders (actual time=1.023..1.034 rows=4 loops=1)
  -> Bitmap Index Scan on idx_orders_customer_id (actual time=0.496..0.497 rows=4 loops=1)
       Index Cond: (customer_id = 250)
Execution Time: 1.557 ms
```

## Advanced Queries (`queries/analysis_queries.sql`)

Seven queries answering real business questions, using window functions, CTEs, correlated subqueries, and multi-table joins:

1. **Top 10 customers by lifetime spend** — `RANK() OVER (...)`
2. **Running revenue total over time** — nested `SUM() OVER (ORDER BY ...)`
3. **Best-selling product per category** — CTE + `ROW_NUMBER() OVER (PARTITION BY ...)`
4. **Customers at churn risk (60+ days inactive)** — `HAVING` with date interval
5. **Above-average spenders** — correlated subquery against a derived average
6. **Month-over-month revenue growth** — CTE + `LAG()` for period-over-period comparison
7. **Revenue by payment method** — grouped aggregation

## Views

Three views package common reporting logic into reusable, queryable objects:
- `customer_order_summary` — per-customer order count, total spend, last order date
- `monthly_revenue_summary` — monthly order count, revenue, average order value
- `product_performance` — units sold and revenue per product, joined with current stock

## Stored Functions

- `calculate_customer_ltv(customer_id)` — returns a customer's total lifetime spend
- `customer_tier(customer_id)` — classifies a customer as Gold/Silver/Bronze/No Purchases based on lifetime value; internally calls `calculate_customer_ltv()`, demonstrating function composition

## Trigger

`trg_reduce_stock` fires automatically after every `order_items` insert, reducing `products.stock_quantity` by the ordered quantity. The trigger function includes a guard clause that raises an exception if requested quantity exceeds available stock, preventing negative inventory — a defensive check added after initially building a simpler version without it.

## Transactions

Demonstrated `BEGIN` / `COMMIT` for a successful multi-step order placement, and `BEGIN` / `ROLLBACK` for a deliberately failed one (inserting an order item referencing a non-existent product). Confirmed via query that the rolled-back transaction left **no trace** in the `orders` table — proving partial failures don't produce orphaned records.

## Real Issues Encountered & Fixed

Two genuine bugs came up during the build, both documented here rather than glossed over:

1. **VARCHAR overflow on import** — the `customers.country` column (`VARCHAR(50)`) rejected a legitimately long country name ("British Indian Ocean Territory (Chagos Archipelago)") during CSV import. Fixed with `ALTER TABLE customers ALTER COLUMN country TYPE VARCHAR(100)`.
2. **Sequence desync after bulk import** — CSV imports inserted explicit primary key values without advancing PostgreSQL's `SERIAL` sequence counters, causing duplicate key errors on later manual inserts. Fixed by resyncing each sequence with `SELECT setval(...)` against the actual `MAX(id)` in each table.

## Tech Stack

- **Database:** PostgreSQL 18
- **Tooling:** pgAdmin 4
- **Data generation:** Python (pandas, Faker)

## Project Structure

```
├── schema.sql              # Full DDL: tables, indexes, views, functions, triggers
├── er_diagram.png
├── data/                    # Seed CSVs (500 customers, 2000 orders, etc.)
└── queries/
    └── analysis_queries.sql # 7 business-question queries
```

## Run Locally

```bash
createdb ecommerce_db
psql -d ecommerce_db -f schema.sql
# then import each CSV in data/ via psql \copy or pgAdmin's Import/Export tool,
# in this order: categories, customers, products, orders, order_items, payments
```

## Author

**Shravani Lahode**
[GitHub](https://github.com/shravanilahode30)
