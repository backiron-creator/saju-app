"""실제 PostgreSQL 에서 마이그레이션과 주요 흐름을 확인한다.

SAJU_TEST_DATABASE_URL 이 있을 때만 돈다(CI 는 postgres:16 서비스로 실행).
주의: 그 DB 의 public 스키마를 지우고 다시 만든다. 테스트 전용 DB 를 쓸 것.
"""

import os
from pathlib import Path

import pytest
from alembic import command
from alembic.config import Config
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, inspect, text
from sqlalchemy.orm import sessionmaker

URL = os.environ.get("SAJU_TEST_DATABASE_URL")
pytestmark = pytest.mark.skipif(not URL, reason="SAJU_TEST_DATABASE_URL 없음")
ROOT = Path(__file__).resolve().parents[1]


@pytest.fixture(scope="module")
def pg():
    eng = create_engine(URL)
    with eng.begin() as c:
        c.execute(text("DROP SCHEMA public CASCADE; CREATE SCHEMA public"))
    cfg = Config(str(ROOT / "alembic.ini"))
    cfg.set_main_option("script_location", str(ROOT / "migrations"))
    cfg.set_main_option("sqlalchemy.url", URL)
    command.upgrade(cfg, "head")
    yield eng, cfg
    command.downgrade(cfg, "base")
    assert set(inspect(eng).get_table_names()) <= {"alembic_version"}
    eng.dispose()


def test_tables_and_citext(pg):
    eng, _ = pg
    names = set(inspect(eng).get_table_names())
    assert {"users", "consents", "profiles", "saju_results", "contents", "fortune_cache",
            "admin_audit_logs", "refresh_tokens", "notices", "compatibility_reports", "saved_items", "faqs", "inquiries", "ai_chats", "ai_messages"} <= names
    with eng.connect() as c:
        assert c.execute(text("select data_type from information_schema.columns "
                              "where table_name='users' and column_name='email'")).scalar() == "USER-DEFINED"


def test_api_flow_on_postgres(pg):
    eng, _ = pg
    from app import db as app_db
    from app.main import create_app

    app = create_app()
    Session = sessionmaker(eng, expire_on_commit=False)

    def _db():
        with Session() as s:
            yield s

    app.dependency_overrides[app_db.get_db] = _db
    with TestClient(app) as client:
        r = client.post("/api/v1/auth/signup", json={
            "email": "pg@example.com", "password": "password123", "birth_date": "1990-01-01",
            "consents": {"terms": True, "privacy": True}})
        assert r.status_code == 201, r.text
        dup = client.post("/api/v1/auth/signup", json={
            "email": "PG@example.com", "password": "password123", "birth_date": "1990-01-01",
            "consents": {"terms": True, "privacy": True}})
        assert dup.status_code == 409
        h = {"Authorization": f"Bearer {r.json()['access_token']}"}
        p = client.post("/api/v1/profiles", headers=h, json={
            "nickname": "나", "gender": "female", "calendar_type": "solar",
            "birth_date": "1988-07-01", "birth_time": "12:00"})
        assert p.status_code == 201, p.text
        s = client.get(f"/api/v1/profiles/{p.json()['id']}/saju", headers=h).json()
        assert s["result"]["time"]["dst"] is True
        f = client.get(f"/api/v1/profiles/{p.json()['id']}/fortunes?period=week&date=2026-12-04", headers=h)
        assert f.status_code == 200 and len(f.json()["days"]) == 7
        q = client.post("/api/v1/profiles", headers=h, json={
            "nickname": "너", "gender": "male", "calendar_type": "solar", "birth_date": "1990-05-15"})
        c = client.post("/api/v1/compatibility", headers=h, json={
            "profile_id": p.json()["id"], "partner_profile_id": q.json()["id"], "relation_type": "spouse"})
        assert c.status_code == 200, c.text
        assert client.get(f"/api/v1/compatibility/{c.json()['id']}", headers=h).json()["score"] == c.json()["score"]
        sv = client.post("/api/v1/saved", headers=h, json={"kind": "compat", "compatibility_id": c.json()["id"]})
        assert sv.status_code == 201, sv.text
        client.post("/api/v1/saved", headers=h, json={"kind": "fortune", "profile_id": q.json()["id"], "period": "month"})
        assert client.delete(f"/api/v1/profiles/{q.json()['id']}", headers=h).status_code == 204
        assert client.get("/api/v1/saved", headers=h).json() == []
        faqs = client.get("/api/v1/faqs").json()  # 0005 가 넣은 첫 FAQ
        assert len(faqs) >= 5 and faqs[0]["question"].startswith("태어난 시간을")
        iq = client.post("/api/v1/inquiries", headers=h, json={"category": "기타", "title": "t", "body": "b"})
        assert iq.status_code == 201, iq.text
        assert client.get("/api/v1/notices").status_code == 200
        # 0014: 운세 일기(프로필·날짜 하나), 소원(포인트 부적)
        pid = p.json()["id"]
        today = client.get(f"/api/v1/profiles/{pid}/diary", headers=h).json()["today"]
        for hit in ("yes", "some"):
            d = client.put(f"/api/v1/profiles/{pid}/diary/{today}", headers=h, json={"hit": hit, "memo": "메모"})
            assert d.status_code == 200, d.text
        assert client.get(f"/api/v1/profiles/{pid}/diary", headers=h).json()["stats"]["count"] == 1
        assert client.get("/api/v1/family/today", headers=h).json()["members"][0]["nickname"] == "나"
        w = client.post("/api/v1/wishes", headers=h, json={"category": "money", "text": "부자", "design": "wealth",
                                                           "color": "gold"})
        assert w.status_code == 200 and w.json()["points"] == 5, w.text
        assert client.get("/api/v1/wishes/board", headers=h).json()["today_count"] == 1
        with eng.begin() as conn:  # 운영자 회원 조회·현황(citext LIKE, 시간대 있는 날짜)
            conn.execute(text("UPDATE users SET role='admin' WHERE email='pg@example.com'"))
        users = client.get("/api/v1/admin/users?q=PG@", headers=h).json()
        assert users["total"] == 1 and users["items"][0]["profile_count"] == 1
        assert client.get(f"/api/v1/admin/users/{users['items'][0]['id']}", headers=h).json()["counts"]["inquiries_open"] == 1
        st = client.get("/api/v1/admin/stats", headers=h).json()
        assert st["users"]["new_today"] == 1 and st["signups_daily"][-1]["count"] == 1
        assert client.delete("/api/v1/me", headers=h).status_code == 204
