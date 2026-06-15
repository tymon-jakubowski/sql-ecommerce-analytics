# Dashboard w Power BI

Warstwa SQL (widoki z `sql/04_views.sql`) jest tak przygotowana, żeby Power BI
podpiąć w kilka minut. Power BI Desktop działa na Windows — poniżej cały przepis.

## 1. Połączenie z danymi

**Wariant A — bezpośrednio do PostgreSQL (zalecany):**
`Home → Get Data → PostgreSQL database` → serwer `localhost`, baza `ecommerce`.
Zaimportuj widoki: `vw_sales_fact`, `vw_monthly_kpi`, `vw_category_performance`, `vw_rfm`
oraz tabele wymiarów `customers`, `products`, `categories`.

**Wariant B — bez serwera, z gotowych eksportów (najszybszy):**
`Get Data → Text/CSV` i wczytaj pliki z katalogu `powerbi/exports/`:
`sales_fact.csv` (tabela faktów), `monthly_kpi.csv`, `category_performance.csv`, `rfm.csv`.
Miary revenue/cost/margin są już policzone — wystarczy zbudować wizualizacje.

## 2. Model (schemat gwiazdy)

Tabela faktów: **vw_sales_fact**. Wymiary połączone relacją 1:* :
- `categories[category_id]` → `vw_sales_fact[category_id]`
- `products[product_id]` → `vw_sales_fact[product_id]`
- `customers[customer_id]` → `vw_sales_fact[customer_id]`
- `Date[date]` → `vw_sales_fact[order_date]`

Dodaj tabelę kalendarza (potrzebna do time intelligence):
```DAX
Date =
ADDCOLUMNS(
    CALENDAR(DATE(2023,1,1), DATE(2024,12,31)),
    "Year",      YEAR([Date]),
    "Month",     FORMAT([Date], "yyyy-MM"),
    "MonthName", FORMAT([Date], "MMM yyyy"),
    "Quarter",   "Q" & FORMAT([Date], "Q")
)
```
Oznacz ją: `Table tools → Mark as date table`.

## 3. Miary (DAX)

```DAX
Total Revenue   = SUM(vw_sales_fact[line_revenue])
Total Cost      = SUM(vw_sales_fact[line_cost])
Gross Margin    = [Total Revenue] - [Total Cost]
Margin %        = DIVIDE([Gross Margin], [Total Revenue])
Total Orders    = DISTINCTCOUNT(vw_sales_fact[order_id])
Total Customers = DISTINCTCOUNT(vw_sales_fact[customer_id])
Avg Order Value = DIVIDE([Total Revenue], [Total Orders])

Revenue MoM % =
VAR prev = CALCULATE([Total Revenue], DATEADD('Date'[Date], -1, MONTH))
RETURN DIVIDE([Total Revenue] - prev, prev)

Return Rate % =
VAR returned = DISTINCTCOUNT(returns[order_id])
RETURN DIVIDE(returned, [Total Orders])
```

## 4. Proponowane strony raportu

1. **Executive Overview** — karty KPI (Total Revenue, Orders, AOV, Margin %),
   wykres liniowy przychodu w czasie z linią MoM %, mapa sprzedaży wg kraju.
2. **Products & Categories** — TOP 10 produktów (bar chart), przychód vs marża %
   wg kategorii, treemap udziału kategorii.
3. **Customers** — krzywa retencji kohort (matryca: kohorta × miesiąc),
   rozkład segmentów RFM (z `vw_rfm`), nowi vs powracający w czasie.
4. **Returns** — wskaźnik zwrotów wg kategorii, najczęstsze powody zwrotów,
   wartość refundacji w czasie.

Po złożeniu zapisz zrzut ekranu jako `docs/dashboard.png` i podlinkuj go w README —
miniatura dashboardu robi największe wrażenie w portfolio.
