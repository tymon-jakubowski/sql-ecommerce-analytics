-- =====================================================================
-- 04_views.sql  |  Warstwa semantyczna pod Power BI
-- Widoki = gotowe, czyste zrodla danych, do ktorych podpina sie Power BI.
-- Uruchom:  psql -d ecommerce -f sql/04_views.sql
-- =====================================================================

-- Tabela faktow na poziomie pozycji zamowienia (tylko zamowienia zrealizowane).
-- To glowne zrodlo dla modelu w Power BI (schemat gwiazdy).
CREATE OR REPLACE VIEW vw_sales_fact AS
SELECT oi.order_item_id,
       o.order_id,
       o.order_date,
       date_trunc('month', o.order_date)::date AS order_month,
       o.channel,
       o.customer_id,
       cu.country  AS customer_country,
       p.product_id,
       p.product_name,
       c.category_id,
       c.category_name,
       oi.quantity,
       oi.unit_price,
       oi.discount,
       ROUND(oi.quantity*oi.unit_price*(1-oi.discount),2)                  AS line_revenue,
       ROUND(oi.quantity*p.unit_cost,2)                                    AS line_cost,
       ROUND(oi.quantity*(oi.unit_price*(1-oi.discount) - p.unit_cost),2)  AS line_margin
FROM order_items oi
JOIN orders o     ON o.order_id = oi.order_id AND o.status = 'completed'
JOIN products p   ON p.product_id = oi.product_id
JOIN categories c ON c.category_id = p.category_id
JOIN customers cu ON cu.customer_id = o.customer_id;

-- KPI miesieczne
CREATE OR REPLACE VIEW vw_monthly_kpi AS
SELECT order_month,
       ROUND(SUM(line_revenue),2)              AS revenue,
       ROUND(SUM(line_margin),2)               AS margin,
       COUNT(DISTINCT order_id)                AS orders,
       COUNT(DISTINCT customer_id)             AS customers,
       ROUND(SUM(line_revenue)/NULLIF(COUNT(DISTINCT order_id),0),2) AS avg_order_value
FROM vw_sales_fact
GROUP BY order_month;

-- Wyniki wg kategorii (przychod, marza, wskaznik zwrotow)
CREATE OR REPLACE VIEW vw_category_performance AS
WITH rev AS (
    SELECT category_name,
           SUM(line_revenue) AS revenue,
           SUM(line_margin)  AS margin,
           COUNT(DISTINCT order_id) AS completed_orders
    FROM vw_sales_fact
    GROUP BY category_name
),
ret AS (
    SELECT c.category_name, COUNT(DISTINCT r.order_id) AS returned_orders
    FROM returns r
    JOIN order_items oi ON oi.order_id = r.order_id
    JOIN products p     ON p.product_id = oi.product_id
    JOIN categories c   ON c.category_id = p.category_id
    GROUP BY c.category_name
)
SELECT rev.category_name,
       ROUND(rev.revenue,2) AS revenue,
       ROUND(rev.margin,2)  AS margin,
       ROUND(100*rev.margin/NULLIF(rev.revenue,0),1) AS margin_pct,
       rev.completed_orders,
       COALESCE(ret.returned_orders,0) AS returned_orders,
       ROUND(100.0*COALESCE(ret.returned_orders,0)/NULLIF(rev.completed_orders,0),1) AS return_rate_pct
FROM rev
LEFT JOIN ret ON ret.category_name = rev.category_name
ORDER BY revenue DESC;

-- Segmentacja RFM jako widok (gotowa do Power BI / dalszych analiz)
CREATE OR REPLACE VIEW vw_rfm AS
WITH base AS (
    SELECT o.customer_id,
           MAX(o.order_date) AS last_order,
           COUNT(DISTINCT o.order_id) AS frequency,
           SUM(oi.quantity*oi.unit_price*(1-oi.discount)) AS monetary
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
           ROUND(b.monetary,2) AS monetary,
           NTILE(5) OVER (ORDER BY (r.snapshot - b.last_order) DESC) AS r_score,
           NTILE(5) OVER (ORDER BY b.frequency)                      AS f_score,
           NTILE(5) OVER (ORDER BY b.monetary)                       AS m_score
    FROM base b CROSS JOIN ref r
)
SELECT customer_id, recency_days, frequency, monetary, r_score, f_score, m_score,
       CASE WHEN r_score >= 4 AND f_score >= 4 THEN 'Champions'
            WHEN f_score >= 4                   THEN 'Loyal'
            WHEN r_score >= 4                   THEN 'Recent'
            WHEN r_score <= 2 AND f_score <= 2  THEN 'At risk'
            ELSE 'Regular' END AS segment
FROM scored;
