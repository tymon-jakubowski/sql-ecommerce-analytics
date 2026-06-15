-- =====================================================================
-- 03_analysis.sql  |  12 zapytan analitycznych
-- Kazde zapytanie odpowiada na konkretne pytanie biznesowe.
-- Technika: JOIN-y, CTE (WITH), funkcje okna (LAG, SUM OVER, RANK,
--           ROW_NUMBER, NTILE), agregacje, anti-join, logika dat.
-- Uruchom:  psql -d ecommerce -f sql/03_analysis.sql
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. Przychod i liczba zamowien w ujeciu miesiecznym
--    Pytanie: jak rozklada sie sprzedaz w czasie?
-- ---------------------------------------------------------------------
SELECT date_trunc('month', o.order_date)::date          AS month,
       COUNT(DISTINCT o.order_id)                        AS orders,
       ROUND(SUM(oi.quantity*oi.unit_price*(1-oi.discount)),2) AS revenue
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.status = 'completed'
GROUP BY 1
ORDER BY 1;


-- ---------------------------------------------------------------------
-- 2. Dynamika przychodu miesiac do miesiaca (MoM growth %)
--    Technika: CTE + funkcja okna LAG()
-- ---------------------------------------------------------------------
WITH m AS (
    SELECT date_trunc('month', o.order_date)::date AS month,
           SUM(oi.quantity*oi.unit_price*(1-oi.discount)) AS revenue
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.status = 'completed'
    GROUP BY 1
)
SELECT month,
       ROUND(revenue,2)                                   AS revenue,
       ROUND(LAG(revenue) OVER (ORDER BY month),2)         AS prev_month,
       ROUND(100*(revenue - LAG(revenue) OVER (ORDER BY month))
             / NULLIF(LAG(revenue) OVER (ORDER BY month),0),1) AS mom_growth_pct
FROM m
ORDER BY month;


-- ---------------------------------------------------------------------
-- 3. Skumulowany przychod narastajaco (running total)
--    Technika: SUM() OVER (ORDER BY ...)
-- ---------------------------------------------------------------------
WITH m AS (
    SELECT date_trunc('month', o.order_date)::date AS month,
           SUM(oi.quantity*oi.unit_price*(1-oi.discount)) AS revenue
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.status = 'completed'
    GROUP BY 1
)
SELECT month,
       ROUND(revenue,2) AS revenue,
       ROUND(SUM(revenue) OVER (ORDER BY month
             ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW),2) AS cumulative_revenue
FROM m
ORDER BY month;


-- ---------------------------------------------------------------------
-- 4. TOP 10 produktow wg przychodu (z rankingiem)
--    Technika: wielokrotny JOIN + RANK()
-- ---------------------------------------------------------------------
SELECT p.product_name,
       c.category_name,
       SUM(oi.quantity)                                   AS units_sold,
       ROUND(SUM(oi.quantity*oi.unit_price*(1-oi.discount)),2) AS revenue,
       RANK() OVER (ORDER BY SUM(oi.quantity*oi.unit_price*(1-oi.discount)) DESC) AS revenue_rank
FROM order_items oi
JOIN orders o     ON o.order_id = oi.order_id AND o.status = 'completed'
JOIN products p   ON p.product_id = oi.product_id
JOIN categories c ON c.category_id = p.category_id
GROUP BY p.product_name, c.category_name
ORDER BY revenue DESC
LIMIT 10;


-- ---------------------------------------------------------------------
-- 5. Przychod i marza brutto wg kategorii
--    Pytanie: ktore kategorie zarabiaja, a ktore tylko generuja obrot?
-- ---------------------------------------------------------------------
SELECT c.category_name,
       ROUND(SUM(oi.quantity*oi.unit_price*(1-oi.discount)),2) AS revenue,
       ROUND(SUM(oi.quantity*(oi.unit_price*(1-oi.discount) - p.unit_cost)),2) AS gross_margin,
       ROUND(100*SUM(oi.quantity*(oi.unit_price*(1-oi.discount) - p.unit_cost))
             / NULLIF(SUM(oi.quantity*oi.unit_price*(1-oi.discount)),0),1) AS margin_pct
FROM order_items oi
JOIN orders o     ON o.order_id = oi.order_id AND o.status = 'completed'
JOIN products p   ON p.product_id = oi.product_id
JOIN categories c ON c.category_id = p.category_id
GROUP BY c.category_name
ORDER BY revenue DESC;


-- ---------------------------------------------------------------------
-- 6. Srednia wartosc zamowienia (AOV) wg kanalu sprzedazy
--    Technika: CTE agregujacy do poziomu zamowienia, potem AVG
-- ---------------------------------------------------------------------
WITH order_value AS (
    SELECT o.order_id, o.channel,
           SUM(oi.quantity*oi.unit_price*(1-oi.discount)) AS order_total
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.status = 'completed'
    GROUP BY o.order_id, o.channel
)
SELECT channel,
       COUNT(*)                       AS orders,
       ROUND(AVG(order_total),2)      AS avg_order_value,
       ROUND(SUM(order_total),2)      AS revenue
FROM order_value
GROUP BY channel
ORDER BY revenue DESC;


-- ---------------------------------------------------------------------
-- 7. Przychod od klientow nowych vs powracajacych (miesiecznie)
--    Technika: wykrycie pierwszego zamowienia (MIN) + CASE
-- ---------------------------------------------------------------------
WITH first_order AS (
    SELECT customer_id, MIN(order_date) AS first_date
    FROM orders WHERE status = 'completed'
    GROUP BY customer_id
)
SELECT date_trunc('month', o.order_date)::date AS month,
       CASE WHEN o.order_date = f.first_date THEN 'new' ELSE 'returning' END AS customer_type,
       ROUND(SUM(oi.quantity*oi.unit_price*(1-oi.discount)),2) AS revenue
FROM orders o
JOIN first_order f  ON f.customer_id = o.customer_id
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.status = 'completed'
GROUP BY 1, 2
ORDER BY 1, 2;


-- ---------------------------------------------------------------------
-- 8. Analiza kohortowa: retencja klientow wg miesiaca pierwszego zakupu
--    Technika: CTE + roznica miesiecy + COUNT(DISTINCT) + % kohorty
--    To najbardziej "biznesowe" zapytanie w projekcie.
-- ---------------------------------------------------------------------
WITH cohort AS (
    SELECT customer_id,
           date_trunc('month', MIN(order_date))::date AS cohort_month
    FROM orders WHERE status = 'completed'
    GROUP BY customer_id
),
activity AS (
    SELECT c.cohort_month,
           (EXTRACT(YEAR FROM o.order_date)*12 + EXTRACT(MONTH FROM o.order_date))
         - (EXTRACT(YEAR FROM c.cohort_month)*12 + EXTRACT(MONTH FROM c.cohort_month)) AS month_index,
           o.customer_id
    FROM orders o
    JOIN cohort c ON c.customer_id = o.customer_id
    WHERE o.status = 'completed'
),
cohort_size AS (
    SELECT cohort_month, COUNT(*) AS size FROM cohort GROUP BY cohort_month
)
SELECT a.cohort_month,
       a.month_index,
       COUNT(DISTINCT a.customer_id) AS active_customers,
       s.size                        AS cohort_size,
       ROUND(100.0*COUNT(DISTINCT a.customer_id)/s.size,1) AS retention_pct
FROM activity a
JOIN cohort_size s ON s.cohort_month = a.cohort_month
GROUP BY a.cohort_month, a.month_index, s.size
ORDER BY a.cohort_month, a.month_index;


-- ---------------------------------------------------------------------
-- 9. Segmentacja klientow RFM (Recency / Frequency / Monetary)
--    Technika: funkcja okna NTILE(5) na trzech wymiarach + CASE
-- ---------------------------------------------------------------------
WITH base AS (
    SELECT o.customer_id,
           MAX(o.order_date)                                AS last_order,
           COUNT(DISTINCT o.order_id)                       AS frequency,
           SUM(oi.quantity*oi.unit_price*(1-oi.discount))   AS monetary
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.status = 'completed'
    GROUP BY o.customer_id
),
ref AS (SELECT MAX(order_date) AS snapshot FROM orders),
scored AS (
    SELECT b.customer_id,
           (r.snapshot - b.last_order) AS recency_days,
           b.frequency,
           ROUND(b.monetary,2)         AS monetary,
           NTILE(5) OVER (ORDER BY (r.snapshot - b.last_order) DESC) AS r_score,
           NTILE(5) OVER (ORDER BY b.frequency)                      AS f_score,
           NTILE(5) OVER (ORDER BY b.monetary)                       AS m_score
    FROM base b CROSS JOIN ref r
)
SELECT customer_id, recency_days, frequency, monetary,
       r_score, f_score, m_score,
       CASE WHEN r_score >= 4 AND f_score >= 4 THEN 'Champions'
            WHEN f_score >= 4                   THEN 'Loyal'
            WHEN r_score >= 4                   THEN 'Recent'
            WHEN r_score <= 2 AND f_score <= 2  THEN 'At risk'
            ELSE 'Regular' END AS segment
FROM scored
ORDER BY monetary DESC
LIMIT 20;


-- ---------------------------------------------------------------------
-- 10. Wartosc klienta (LTV) + zasada Pareto (80/20)
--     Technika: SUM() OVER narastajaco / SUM() OVER () + ROW_NUMBER()
-- ---------------------------------------------------------------------
WITH ltv AS (
    SELECT o.customer_id,
           SUM(oi.quantity*oi.unit_price*(1-oi.discount)) AS lifetime_value
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.status = 'completed'
    GROUP BY o.customer_id
)
SELECT customer_id,
       ROUND(lifetime_value,2) AS lifetime_value,
       ROW_NUMBER() OVER (ORDER BY lifetime_value DESC) AS customer_rank,
       ROUND(100.0*SUM(lifetime_value) OVER (ORDER BY lifetime_value DESC
             ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
             / SUM(lifetime_value) OVER (),1) AS cumulative_pct_of_revenue
FROM ltv
ORDER BY lifetime_value DESC
LIMIT 20;


-- ---------------------------------------------------------------------
-- 11. Wskaznik zwrotow wg kategorii
--     Pytanie: ktore kategorie generuja najwiecej zwrotow?
-- ---------------------------------------------------------------------
WITH completed AS (
    SELECT DISTINCT o.order_id, p.category_id
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    JOIN products p     ON p.product_id = oi.product_id
    WHERE o.status = 'completed'
),
returned AS (SELECT DISTINCT order_id FROM returns)
SELECT c.category_name,
       COUNT(DISTINCT cp.order_id) AS completed_orders,
       COUNT(DISTINCT r.order_id)  AS returned_orders,
       ROUND(100.0*COUNT(DISTINCT r.order_id)
             / NULLIF(COUNT(DISTINCT cp.order_id),0),1) AS return_rate_pct
FROM completed cp
JOIN categories c ON c.category_id = cp.category_id
LEFT JOIN returned r ON r.order_id = cp.order_id
GROUP BY c.category_name
ORDER BY return_rate_pct DESC;


-- ---------------------------------------------------------------------
-- 12. Produkty, ktore nigdy sie nie sprzedaly ("martwy" asortyment)
--     Technika: anti-join (LEFT JOIN ... WHERE klucz IS NULL)
--     Powiazane z analiza rotacji / brakow magazynowych.
-- ---------------------------------------------------------------------
SELECT p.product_id, p.product_name, c.category_name, p.is_active
FROM products p
JOIN categories c       ON c.category_id = p.category_id
LEFT JOIN order_items oi ON oi.product_id = p.product_id
WHERE oi.order_item_id IS NULL
ORDER BY c.category_name, p.product_name;
