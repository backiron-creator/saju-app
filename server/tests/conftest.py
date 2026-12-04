import os

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, event
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

os.environ.setdefault("SAJU_ENV", "dev")

from app import db as app_db  # noqa: E402
from app.main import create_app  # noqa: E402
from app.models import Base  # noqa: E402


@pytest.fixture
def engine():
    """테스트마다 새 메모리 SQLite. PostgreSQL 검사는 test_migration.py."""
    eng = create_engine("sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool)

    @event.listens_for(eng, "connect")
    def _fk(conn, _):
        conn.execute("PRAGMA foreign_keys=ON")

    Base.metadata.create_all(eng)
    yield eng
    eng.dispose()


@pytest.fixture
def client(engine):
    app = create_app()
    Session = sessionmaker(engine, expire_on_commit=False)

    def _db():
        with Session() as s:
            yield s

    app.dependency_overrides[app_db.get_db] = _db
    with TestClient(app) as c:
        yield c


@pytest.fixture
def signup(client):
    def _signup(email="user@example.com", password="password123", birth_date="1990-05-15", **consents):
        c = {"terms": True, "privacy": True, **consents}
        return client.post("/api/v1/auth/signup", json={
            "email": email, "password": password, "birth_date": birth_date, "consents": c})
    return _signup


@pytest.fixture
def auth(signup):
    tokens = signup().json()
    return {"Authorization": f"Bearer {tokens['access_token']}"}
