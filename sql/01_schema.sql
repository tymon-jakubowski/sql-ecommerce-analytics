-- =====================================================================
-- 01_schema.sql  |  E-commerce Analytics  |  PostgreSQL
-- Schemat relacyjny: 6 tabel, klucze obce, indeksy.
-- Uruchom:  psql -d ecommerce -f sql/01_schema.sql
-- =====================================================================

DROP TABLE IF EXISTS returns      CASCADE;
DROP TABLE IF EXISTS order_items  CASCADE;
DROP TABLE IF EXISTS orders       CASCADE;
DROP TABLE IF EXISTS products     CASCADE;
DROP TABLE IF EXISTS customers    CASCADE;
DROP TABLE IF EXISTS categories   CASCADE;

CREATE TABLE categories (
    category_id    INTEGER PRIMARY KEY,
    category_name  TEXT NOT NULL
);

CREATE TABLE products (
    product_id    INTEGER PRIMARY KEY,
    product_name  TEXT NOT NULL,
    category_id   INTEGER NOT NULL REFERENCES categories(category_id),
    unit_price    NUMERIC(10,2) NOT NULL CHECK (unit_price >= 0),
    unit_cost     NUMERIC(10,2) NOT NULL CHECK (unit_cost  >= 0),
    is_active     BOOLEAN NOT NULL
);

CREATE TABLE customers (
    customer_id  INTEGER PRIMARY KEY,
    first_name   TEXT,
    last_name    TEXT,
    email        TEXT,
    country      TEXT,
    city         TEXT,
    signup_date  DATE NOT NULL
);

CREATE TABLE orders (
    order_id          INTEGER PRIMARY KEY,
    customer_id       INTEGER NOT NULL REFERENCES customers(customer_id),
    order_date        DATE NOT NULL,
    status            TEXT NOT NULL CHECK (status IN ('completed','cancelled')),
    channel           TEXT NOT NULL,
    shipping_country  TEXT
);

CREATE TABLE order_items (
    order_item_id  INTEGER PRIMARY KEY,
    order_id       INTEGER NOT NULL REFERENCES orders(order_id),
    product_id     INTEGER NOT NULL REFERENCES products(product_id),
    quantity       INTEGER NOT NULL CHECK (quantity > 0),
    unit_price     NUMERIC(10,2) NOT NULL,
    discount       NUMERIC(4,2)  NOT NULL DEFAULT 0 CHECK (discount BETWEEN 0 AND 1)
);

CREATE TABLE returns (
    return_id      INTEGER PRIMARY KEY,
    order_id       INTEGER NOT NULL REFERENCES orders(order_id),
    return_date    DATE NOT NULL,
    reason         TEXT,
    refund_amount  NUMERIC(10,2) CHECK (refund_amount >= 0)
);

-- Indeksy pod typowe zapytania analityczne (JOIN-y i filtrowanie po dacie)
CREATE INDEX idx_products_category    ON products(category_id);
CREATE INDEX idx_orders_customer      ON orders(customer_id);
CREATE INDEX idx_orders_date          ON orders(order_date);
CREATE INDEX idx_orders_status        ON orders(status);
CREATE INDEX idx_items_order          ON order_items(order_id);
CREATE INDEX idx_items_product        ON order_items(product_id);
CREATE INDEX idx_customers_signup     ON customers(signup_date);
CREATE INDEX idx_returns_order        ON returns(order_id);
