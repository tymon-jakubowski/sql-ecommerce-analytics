DB_NAME ?= ecommerce
PSQL = psql -v ON_ERROR_STOP=1 -d $(DB_NAME)

.PHONY: all data db schema load views analyze clean help

help:
	@echo "make all      - dane + schemat + load + widoki"
	@echo "make data     - wygeneruj pliki CSV"
	@echo "make analyze  - uruchom 12 zapytan analitycznych"
	@echo "make clean    - usun baze $(DB_NAME)"

data:
	python3 scripts/generate_data.py

db:
	createdb $(DB_NAME) || true

schema: db
	$(PSQL) -f sql/01_schema.sql

load:
	$(PSQL) -f sql/02_load.sql

views:
	$(PSQL) -f sql/04_views.sql

analyze:
	psql -d $(DB_NAME) -f sql/03_analysis.sql

all: data schema load views
	@echo "Gotowe. Uruchom: make analyze"

clean:
	dropdb $(DB_NAME) || true
