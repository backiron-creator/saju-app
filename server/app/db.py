from __future__ import annotations

from collections.abc import Iterator

from sqlalchemy import create_engine
from sqlalchemy.orm import Session, sessionmaker

from .core.config import get_settings

_engine = None
_SessionLocal: sessionmaker | None = None


def configure(url: str | None = None, **kw) -> None:
    global _engine, _SessionLocal
    _engine = create_engine(url or get_settings().database_url, pool_pre_ping=True, **kw)
    _SessionLocal = sessionmaker(_engine, expire_on_commit=False)


def get_engine():
    if _engine is None:
        configure()
    return _engine


def get_db() -> Iterator[Session]:
    if _SessionLocal is None:
        configure()
    with _SessionLocal() as s:
        yield s
