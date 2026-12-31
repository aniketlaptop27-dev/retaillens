# Shortcuts for Mac/Linux. On Windows, run the python commands directly.
# `make all` rebuilds everything from the raw CSVs in data/raw/.

PYTHON ?= python

.PHONY: all db load build checks analysis

all: ## Rebuild everything: load, profile, build, checks, analysis
	$(PYTHON) scripts/run_all.py

db: ## Start PostgreSQL in Docker
	docker compose up -d

load: ## Reload the raw CSVs only
	$(PYTHON) scripts/load_raw.py --recreate

build: ## Rebuild the analytics star schema only
	$(PYTHON) scripts/build_analytics.py

checks: ## Run the data quality checks only
	$(PYTHON) scripts/run_checks.py

analysis: ## Rerun the analysis queries into outputs/
	$(PYTHON) scripts/run_analysis.py
