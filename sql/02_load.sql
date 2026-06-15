-- =====================================================================
-- 02_load.sql  |  Ladowanie danych z plikow CSV (psql \copy)
-- Sciezki sa wzgledne do katalogu glownego repo — uruchamiaj z poziomu repo:
--   psql -d ecommerce -f sql/02_load.sql
-- Kolejnosc wynika z zaleznosci kluczy obcych.
-- =====================================================================

\copy categories  FROM 'data/categories.csv'  WITH (FORMAT csv, HEADER true);
\copy products    FROM 'data/products.csv'    WITH (FORMAT csv, HEADER true);
\copy customers   FROM 'data/customers.csv'   WITH (FORMAT csv, HEADER true);
\copy orders      FROM 'data/orders.csv'      WITH (FORMAT csv, HEADER true);
\copy order_items FROM 'data/order_items.csv' WITH (FORMAT csv, HEADER true);
\copy returns     FROM 'data/returns.csv'     WITH (FORMAT csv, HEADER true);

-- Szybka kontrola zaladowania
SELECT 'categories'  AS tabela, COUNT(*) FROM categories
UNION ALL SELECT 'products',    COUNT(*) FROM products
UNION ALL SELECT 'customers',   COUNT(*) FROM customers
UNION ALL SELECT 'orders',      COUNT(*) FROM orders
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items
UNION ALL SELECT 'returns',     COUNT(*) FROM returns;
