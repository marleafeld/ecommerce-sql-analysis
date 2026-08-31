-- ============================================================
-- SCHEMA: E-Commerce Customer Retention & Sales Analysis
-- ============================================================

CREATE TABLE customers (
    customer_id     INTEGER PRIMARY KEY,
    customer_state  TEXT,
    signup_date     DATE
);

CREATE TABLE products (
    product_id  INTEGER PRIMARY KEY,
    category    TEXT,
    price       REAL
);

CREATE TABLE orders (
    order_id        INTEGER PRIMARY KEY,
    customer_id     INTEGER REFERENCES customers(customer_id),
    order_date      DATE,
    delivery_days   INTEGER
);

CREATE TABLE order_items (
    order_item_id   INTEGER PRIMARY KEY,
    order_id        INTEGER REFERENCES orders(order_id),
    product_id      INTEGER REFERENCES products(product_id),
    quantity        INTEGER
);

CREATE TABLE payments (
    payment_id      INTEGER PRIMARY KEY,
    order_id        INTEGER REFERENCES orders(order_id),
    payment_type    TEXT,
    payment_value   REAL
);

-- Entity relationships:
-- customers (1) --< orders (many)
-- orders (1) --< order_items (many) >-- products (1)
-- orders (1) --< payments (many, though typically 1:1 here)
