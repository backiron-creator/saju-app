from datetime import datetime, timedelta, timezone

import pytest
from sqlalchemy import select
from sqlalchemy.orm import Session

from app import cli
from app.models import Profile, Purchase, User
from app.services import legal


@pytest.fixture
def admin(client, signup, engine):
    tokens = signup(email="admin@example.com").json()
    with Session(engine) as s:
        s.scalar(select(User).where(User.email == "admin@example.com")).role = "admin"
        s.commit()
    return {"Authorization": f"Bearer {tokens['access_token']}"}


def test_every_doc_renders_without_leftover_blanks(client):
    idx = client.get("/api/v1/legal").json()
    kinds = [d["kind"] for d in idx["docs"]]
    assert {"terms", "privacy", "refund", "ai_transfer", "delete_account"} <= set(kinds)
    assert idx["business"]["app_name"] == "갓생사주"
    for k in kinds:
        d = client.get(f"/api/v1/legal/{k}").json()
        assert d["title"] and "{{" not in d["body"]
    assert client.get("/api/v1/legal/terms").json()["version"] == "2026-12"
    assert "(준비 중)" in client.get("/api/v1/legal/business").json()["body"]
    assert client.get("/api/v1/legal/nope").status_code == 404


def test_web_pages_for_play_store(client):
    r = client.get("/legal/privacy")
    assert r.status_code == 200 and r.headers["content-type"].startswith("text/html")
    assert "<h1>갓생사주 개인정보 처리방침</h1>" in r.text and "<table>" in r.text and "Anthropic" in r.text
    r = client.get("/legal/delete-account")
    assert r.status_code == 200 and "회원 탈퇴" in r.text
    assert client.get("/legal/whatever").status_code == 404


def test_html_is_escaped():
    out = legal.to_html("# 제목 <b>\n\n- 하나\n- **둘**\n\n문단 <script>")
    assert "&lt;script&gt;" in out and "<li><b>둘</b></li>" in out and "<h1>제목 &lt;b&gt;</h1>" in out


def test_admin_fills_business_info(client, admin, auth):
    r = client.get("/api/v1/admin/legal/business", headers=admin).json()
    assert "상호(회사 이름)" in r["missing"]
    r = client.put("/api/v1/admin/legal/business", headers=admin,
                   json={"company": "주식회사 시험", "email": "help@example.com", "app_name": "사주온"}).json()
    assert r["values"]["company"] == "주식회사 시험" and "상호(회사 이름)" not in r["missing"]
    body = client.get("/api/v1/legal/terms").json()["body"]
    assert body.startswith("# 사주온 이용약관") and "주식회사 시험" in body and "help@example.com" in body
    assert client.put("/api/v1/admin/legal/business", headers=admin, json={"hack": "x"}).status_code == 422
    assert client.put("/api/v1/admin/legal/business", headers=auth, json={"company": "x"}).status_code == 403


def test_purge_withdrawn_keeps_payment_record(client, auth, engine, monkeypatch):
    client.post("/api/v1/profiles", headers=auth, json={
        "nickname": "나", "relation": "self", "gender": "female", "calendar_type": "solar",
        "birth_date": "1990-05-15", "birth_time": "08:30"})
    with Session(engine) as s:
        u = s.scalars(select(User)).one()
        s.add(Purchase(user_id=u.id, store="google", product_id="points_30", purchase_token="t1",
                       points=30, price_krw=3300))
        s.commit()
    assert client.delete("/api/v1/me", headers=auth).status_code == 204

    def fake_db():
        with Session(engine) as s:
            yield s
    monkeypatch.setattr(cli, "get_db", fake_db)
    cli.purge_withdrawn()
    with Session(engine) as s:
        assert s.scalars(select(User)).all() != []  # 30일이 안 지났으면 남는다
        s.scalars(select(User)).one().withdrawn_at = datetime.now(timezone.utc) - timedelta(days=31)
        s.commit()
    cli.purge_withdrawn()
    with Session(engine) as s:
        assert s.scalars(select(User)).all() == [] and s.scalars(select(Profile)).all() == []
        assert s.scalars(select(Purchase)).one().user_id is None
