"""Shared database helpers: connection settings come from .env, never from code."""
from __future__ import annotations

import os
from pathlib import Path

from dotenv import load_dotenv
from sqlalchemy import Engine, create_engine, text
from sqlalchemy.exc import OperationalError
from sqlalchemy.engine import URL

ROOT = Path(__file__).resolve().parents[1]
load_dotenv(ROOT / ".env")


def _require(name: str) -> str:
    value = os.getenv(name)
    if not value:
        raise SystemExit(f"Missing {name}. Copy .env.example to .env and fill it in.")
    return value


def get_engine() -> Engine:
    url = URL.create(
        "postgresql+psycopg",
        username=_require("POSTGRES_USER"),
        password=_require("POSTGRES_PASSWORD"),
        host=os.getenv("POSTGRES_HOST", "localhost"),
        port=int(os.getenv("POSTGRES_PORT", "5433")),
        database=_require("POSTGRES_DB"),
    )
    engine = create_engine(url, future=True)
    try:
        with engine.connect() as conn:
            conn.execute(text("SELECT 1"))
    except OperationalError as exc:
        reason = str(exc.orig).splitlines()[0] if exc.orig else str(exc)
        raise SystemExit(
            f"Cannot reach PostgreSQL at {url.host}:{url.port} ({reason}).\n"
            "Start it with:  docker compose up -d   and check POSTGRES_PORT / POSTGRES_PASSWORD in .env."
        ) from None
    return engine


def raw_data_dir() -> Path:
    path = Path(os.getenv("RAW_DATA_DIR", "data/raw"))
    return path if path.is_absolute() else ROOT / path
