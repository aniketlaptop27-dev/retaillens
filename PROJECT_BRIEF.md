# RetailLens: project brief

Read this first in every session. It is the source of truth for scope, stack and working rules.

My role: senior data analyst and pair programmer. We are building RetailLens, a retail sales analysis and Power BI dashboard, in 5 daily stages.

## Project

- **Goal:** answer real business questions for an e-commerce marketplace (revenue, customers, products, delivery, reviews) and present them in a Power BI dashboard with clear recommendations.
- **Data:** Olist Brazilian E-Commerce Public Dataset (Kaggle). The 9 CSV files go in `data/raw/`. Do not commit `data/raw/`.
- **Stack:** PostgreSQL 16 (docker-compose), Python 3.12 + pandas + SQLAlchemy for loading, SQL for analysis, Power BI Desktop with DAX, Jupyter only for profiling.
- **Plan:**
  - Day 1: load + profile
  - Day 2: clean + star schema
  - Day 3: SQL analysis
  - Day 4: Power BI build guide + measures
  - Day 5: insights, polish and docs

## Working rules

- One task at a time. Before the day ends, all scripts must run from scratch without errors.
- Commit after each working step, using Conventional Commits (`feat:`, `fix:`, `test:`, `docs:`, `chore:`).
- `README.md` stays short and accurate: what it is, the business problem, stack, how to run, screenshots, key findings.
- `BUILDLOG.md` gets one entry per day: date, what was built, one decision and why, problems hit and how they were fixed, what's next.
- Never ask the user to paste secrets into chat. Read them from `.env` (gitignored). Keep `.env.example` with fake values.
- Stop and ask the user before anything they must decide.
- End of day: run everything again from a clean database, update `README.md` and `BUILDLOG.md`, show what is done and what is not, then stop. Do not start the next day's work.

## Day 1 tasks

1. Scaffold the repo: `docker-compose.yml` (PostgreSQL), `.env.example`, `.gitignore`, `requirements.txt`, folders `sql/`, `scripts/`, `notebooks/`, `docs/`.
2. `sql/01_raw_schema.sql`: a raw schema with one table per CSV, correct types, primary keys and foreign keys where the data allows.
3. `scripts/load_raw.py`: load all 9 CSVs, print row counts per table, and be safe to run twice.
4. Data profiling (notebook or SQL): row counts, nulls per column, duplicate keys, date ranges, orders by status, orphan rows between tables. Save the summary to `docs/data_profile.md`.
5. `docs/data_dictionary.md`: every table and its important columns in plain English.
6. `README.md` (first version) and `BUILDLOG.md` (Day 1 entry).

## Decisions made so far

- **2026-12-29, delivery:** Claude builds and tests everything in its own workspace and never pushes. Day 1 ships the whole repo as a zip; Day 2 onward ships a zip of only the new or changed files (same folder layout) that the user extracts over the project folder in Cursor. No `.git` folder in any zip. Each delivery comes with run instructions and the day's commits as ready-to-paste `git add` + Conventional Commit commands, one per working step, which the user runs and pushes.
- **2026-12-29:** the repo is built in Claude's workspace and delivered as a zip; the user pushes it to GitHub. Postgres is mapped to host port **5433** by default (set `POSTGRES_PORT` in `.env`) so it cannot clash with an existing local Postgres on 5432.
- **2026-12-31, run instructions:** the user extracts each zip themselves. Run instructions start from the project folder (`cd`, `docker compose up -d`, activate the venv, run the scripts) and never include unzip, `Expand-Archive` or copy commands.
