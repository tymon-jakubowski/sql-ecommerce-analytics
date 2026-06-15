#!/usr/bin/env bash
# =====================================================================
# setup.sh  |  Jeden skrypt: tworzy baze, schemat, laduje dane, widoki.
# Wymaga klienta PostgreSQL (psql, createdb) dzialajacego serwera PG.
# Uzycie:   ./scripts/setup.sh         (domyslna baza: ecommerce)
#           DB_NAME=sklep ./scripts/setup.sh
# =====================================================================
set -euo pipefail

DB_NAME="${DB_NAME:-ecommerce}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

PSQL=(psql -v ON_ERROR_STOP=1 -q -d "$DB_NAME")

echo ">> [1/5] Generowanie danych (jesli brak)"
if [ ! -f data/orders.csv ]; then
    python3 scripts/generate_data.py
else
    echo "   pliki CSV juz istnieja — pomijam"
fi

echo ">> [2/5] Tworzenie bazy '$DB_NAME'"
createdb "$DB_NAME" 2>/dev/null && echo "   utworzono" || echo "   baza juz istnieje — kontynuuje"

echo ">> [3/5] Schemat (tabele, klucze, indeksy)"
"${PSQL[@]}" -f sql/01_schema.sql

echo ">> [4/5] Ladowanie danych z CSV"
"${PSQL[@]}" -f sql/02_load.sql

echo ">> [5/5] Widoki (warstwa pod Power BI)"
"${PSQL[@]}" -f sql/04_views.sql

echo ""
echo "Gotowe. Baza '$DB_NAME' jest gotowa."
echo "Uruchom analizy:   psql -d $DB_NAME -f sql/03_analysis.sql"
