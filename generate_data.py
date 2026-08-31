import sqlite3
import random
from datetime import datetime, timedelta

random.seed(42)

conn = sqlite3.connect("/home/claude/sql-project/ecommerce.db")
cur = conn.cursor()

cur.executescript("""
DROP TABLE IF EXISTS payments;
DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS customers;

CREATE TABLE customers (
    customer_id INTEGER PRIMARY KEY,
    customer_state TEXT,
    signup_date DATE
);

CREATE TABLE products (
    product_id INTEGER PRIMARY KEY,
    category TEXT,
    price REAL
);

CREATE TABLE orders (
    order_id INTEGER PRIMARY KEY,
    customer_id INTEGER,
    order_date DATE,
    delivery_days INTEGER,
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);

CREATE TABLE order_items (
    order_item_id INTEGER PRIMARY KEY,
    order_id INTEGER,
    product_id INTEGER,
    quantity INTEGER,
    FOREIGN KEY (order_id) REFERENCES orders(order_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id)
);

CREATE TABLE payments (
    payment_id INTEGER PRIMARY KEY,
    order_id INTEGER,
    payment_type TEXT,
    payment_value REAL,
    FOREIGN KEY (order_id) REFERENCES orders(order_id)
);
""")

states = ["SP", "RJ", "MG", "RS", "PR", "SC", "BA", "GO", "PE", "CE"]
categories = {
    "electronics": (80, 900),
    "home_goods": (15, 250),
    "fashion": (10, 180),
    "beauty": (8, 90),
    "sports": (20, 300),
    "books": (5, 60),
    "toys": (10, 120),
    "furniture": (60, 1200),
}
payment_types = ["credit_card", "boleto", "voucher", "debit_card"]

# --- Products ---
products = []
pid = 1
for cat, (lo, hi) in categories.items():
    for _ in range(15):
        price = round(random.uniform(lo, hi), 2)
        products.append((pid, cat, price))
        pid += 1
cur.executemany("INSERT INTO products VALUES (?,?,?)", products)

# --- Customers ---
start = datetime(2023, 1, 1)
end = datetime(2024, 12, 31)
n_customers = 4000
customers = []
for cid in range(1, n_customers + 1):
    signup = start + timedelta(days=random.randint(0, (end - start).days - 60))
    customers.append((cid, random.choice(states), signup.date().isoformat()))
cur.executemany("INSERT INTO customers VALUES (?,?,?)", customers)

# --- Orders, order_items, payments ---
# Build realistic repeat-purchase behavior: each customer has a retention
# probability that decays over time, so cohort curves look real.
orders = []
order_items = []
payments = []
order_id = 1
order_item_id = 1
payment_id = 1

for cid, state, signup in customers:
    signup_date = datetime.fromisoformat(signup)
    # base propensity to buy again varies by customer (some are one-and-done)
    retention_strength = random.betavariate(2, 5)  # skewed toward low retention
    n_possible_months = max(1, ((end - signup_date).days) // 30)
    current_date = signup_date + timedelta(days=random.randint(0, 5))
    month_offset = 0
    while current_date <= end and month_offset < n_possible_months:
        # probability of ordering this month decays with month_offset
        prob = retention_strength * (0.85 ** month_offset) if month_offset > 0 else 1.0
        if random.random() < prob:
            order_date = current_date + timedelta(days=random.randint(0, 20))
            if order_date > end:
                break
            delivery_days = max(1, int(random.gauss(9, 4)))
            orders.append((order_id, cid, order_date.date().isoformat(), delivery_days))

            # 1-3 items per order
            n_items = random.randint(1, 3)
            order_total = 0
            for _ in range(n_items):
                prod = random.choice(products)
                qty = random.randint(1, 2)
                order_items.append((order_item_id, order_id, prod[0], qty))
                order_total += prod[2] * qty
                order_item_id += 1

            payments.append((payment_id, order_id, random.choice(payment_types), round(order_total, 2)))
            payment_id += 1
            order_id += 1
        current_date += timedelta(days=30)
        month_offset += 1

cur.executemany("INSERT INTO orders VALUES (?,?,?,?)", orders)
cur.executemany("INSERT INTO order_items VALUES (?,?,?,?)", order_items)
cur.executemany("INSERT INTO payments VALUES (?,?,?,?)", payments)

conn.commit()

print(f"customers: {len(customers)}")
print(f"products: {len(products)}")
print(f"orders: {len(orders)}")
print(f"order_items: {len(order_items)}")
print(f"payments: {len(payments)}")

conn.close()
