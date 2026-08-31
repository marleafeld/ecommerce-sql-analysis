# E-Commerce Customer Retention & Sales Performance Analysis (SQL)

A SQL portfolio project analyzing customer behavior, product performance, and
retention trends for a simulated e-commerce business, using PostgreSQL/SQLite-compatible
queries: joins, aggregations, CTEs, and window functions.

## Business Questions Answered

1. How is monthly revenue trending, and what does the running/cumulative total look like?
2. Which product categories drive the most revenue?
3. How does delivery time vary by region?
4. What share of customers are repeat buyers vs. one-time buyers?
5. Which products rank highest by revenue within their own category?
6. How well does the business retain customers over time (cohort analysis)?

## Tech Stack

- **SQL**: PostgreSQL-compatible syntax (also runnable in SQLite with minor tweaks noted in `queries.sql`)
- **Techniques used**: multi-table JOINs, GROUP BY/HAVING, CTEs, window functions (`RANK() OVER`, `SUM() OVER`, `LAG()`), data quality checks

## Schema (ERD)

```
customers (customer_id PK, customer_state, signup_date)
     │
     │ 1:N
     ▼
orders (order_id PK, customer_id FK, order_date, delivery_days)
     │                              │
     │ 1:N                         │ 1:N
     ▼                              ▼
order_items (order_item_id PK,   payments (payment_id PK,
             order_id FK,                  order_id FK,
             product_id FK,                payment_type,
             quantity)                     payment_value)
     │
     │ N:1
     ▼
products (product_id PK, category, price)
```

## Files

| File | Description |
|---|---|
| `schema.sql` | Table definitions for the 5-table schema |
| `generate_data.py` | Generates a realistic synthetic dataset (4,000 customers, ~8,800 orders across 2 years, with built-in cohort decay behavior) |
| `queries.sql` | All analysis queries, organized by section (data quality → business questions → window functions → cohort analysis) |
| `ecommerce.db` | Ready-to-query SQLite database with the generated data already loaded |

## Key Findings

**Revenue growth:** Monthly revenue grew from **$56.5K in Jan 2023 to over $258K by Jan 2024**,
roughly a 4.5x increase, driven by both order volume growth (106 → 434 orders/month) and a
growing base of repeat customers.

**Category performance:** **Furniture** is the top revenue category at **$2.13M**, despite
having fewer total orders than several other categories — indicating a high average order
value per furniture purchase. **Electronics** follows at **$1.26M**. Lower-ticket categories
like books ($102K) and beauty ($142K) drive order *frequency* but not revenue share.

**Customer mix:** **64.3% of customers are repeat buyers**, and 35.7% ordered only once —
a healthy repeat-purchase rate for e-commerce, but one that reveals room for improvement
in win-back campaigns for one-time buyers.

**Retention drop-off:** Cohort analysis shows steep early churn — customers retain at
**~22% after month 1**, dropping to **~19% by month 2**, and **~13% by month 4**. This is the
single most actionable insight in the analysis: most customer loss happens in the first
60 days, which is exactly where a retention/email campaign would have the highest ROI.

**Product ranking:** Using `RANK() OVER (PARTITION BY category ORDER BY revenue DESC)`,
the top 3 products in each category were isolated to identify hero SKUs worth featuring
in marketing — see `queries.sql` Section 3.3 for the query and full results.

## How to Reproduce

```bash
# Option A: use the pre-built database directly
sqlite3 ecommerce.db < queries.sql

# Option B: regenerate the dataset from scratch
python3 generate_data.py
sqlite3 ecommerce.db < queries.sql
```

## About This Project

This dataset is synthetically generated (see `generate_data.py`) to mirror realistic
e-commerce patterns — seasonal growth, variable order sizes, and decaying customer
retention — so the analysis techniques and findings reflect what you'd actually
encounter with real transactional data.
