# E-commerce Sales Analytics (SQL + Power BI)

Projekt analityczny na PostgreSQL: schemat sklepu internetowego, dane, zestaw
zapytań SQL i widoki, na których stawiam dashboard w Power BI. Dane są
wygenerowane sztucznie (`scripts/generate_data.py`, seed 42), więc repo da się
odtworzyć od zera i nie ma w nim żadnych prawdziwych danych osobowych.

## Dane i schemat

Sześć tabel: klienci składają zamówienia, zamówienia mają pozycje, pozycje
wskazują na produkty należące do kategorii, a część zamówień kończy się zwrotem.

```mermaid
erDiagram
    categories  ||--o{ products    : ""
    products    ||--o{ order_items : ""
    customers   ||--o{ orders      : ""
    orders      ||--o{ order_items : ""
    orders      ||--o{ returns     : ""

    products    { int product_id PK
                  numeric unit_price
                  numeric unit_cost }
    orders      { int order_id PK
                  date order_date
                  text status }
    order_items { int order_item_id PK
                  int quantity
                  numeric discount }
    returns     { int return_id PK
                  numeric refund_amount }
```

Po wczytaniu: 10 kategorii, 300 produktów, 2000 klientów, 3175 zamówień,
5087 pozycji, 182 zwroty (dane z lat 2023-2024).

## Struktura

```
sql/
  01_schema.sql      tabele, klucze obce, indeksy
  02_load.sql        wczytanie CSV
  03_analysis.sql    12 zapytań analitycznych
  04_views.sql       widoki pod Power BI
scripts/
  generate_data.py   generator danych (seed 42)
  setup.sh           baza + schemat + dane + widoki za jednym razem
data/                pliki CSV
powerbi/
  README_powerbi.md  model, miary DAX, układ stron
  exports/           gotowe CSV z widoków do wczytania w Power BI
```

## Uruchomienie

Potrzebny PostgreSQL i Python 3.

```bash
git clone https://github.com/tymon-jakubowski/sql-ecommerce-analytics.git
cd sql-ecommerce-analytics
./scripts/setup.sh
psql -d ecommerce -f sql/03_analysis.sql
```

Można też przez `make all` i `make analyze`. Bez stawiania Postgresa zapytania
przejdą również w DuckDB (wystarczy wczytać CSV z `data/`).

## Zapytania

Plik `sql/03_analysis.sql` ma 12 zapytań, każde z komentarzem opisującym pytanie
biznesowe. Między innymi:

- przychód miesięczny i dynamika miesiąc do miesiąca (`LAG`)
- skumulowany przychód narastająco (`SUM() OVER`)
- ranking produktów (`RANK`) i marża brutto wg kategorii
- nowi kontra powracający klienci
- analiza kohortowa i retencja
- segmentacja RFM (`NTILE`) oraz wartość klienta (LTV, krzywa Pareto)
- wskaźnik zwrotów wg kategorii
- produkty bez sprzedaży (anti-join)

Dla orientacji, co z tych danych wychodzi: przychód około 1,62 mln z 3011
zrealizowanych zamówień, marża 24,9%, zwroty 6%. Najwięcej zarabia kategoria
Sports & Outdoor, a 48 z 300 produktów nie sprzedało się ani razu.

## Power BI

Widoki z `sql/04_views.sql` to gotowe źródła danych. Power BI można podpiąć
wprost do bazy albo wczytać gotowe CSV z `powerbi/exports/` (`sales_fact.csv` to
tabela faktów). Model gwiazdy, miary DAX i proponowany układ stron opisałem w
`powerbi/README_powerbi.md`.

Licencja: MIT.
