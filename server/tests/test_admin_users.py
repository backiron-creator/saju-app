from fastapi.testclient import TestClient
from sqlalchemy import select
from sqlalchemy.orm import Session

from app import main
from app.models import AdminAuditLog, User
from tests.test_admin import admin  # noqa: F401  (fixture)

PROFILE = {"nickname": "엄마", "relation": "family", "gender": "female", "calendar_type": "solar",
           "birth_date": "1962-03-04", "birth_time": "07:30"}


def test_users_list_detail_and_audit(client, signup, admin, engine):  # noqa: F811
    t = signup(email="kim@example.com", marketing=True).json()
    h = {"Authorization": f"Bearer {t['access_token']}"}
    assert client.post("/api/v1/profiles", headers=h, json=PROFILE).status_code == 201
    signup(email="lee@example.com")

    page = client.get("/api/v1/admin/users", headers=admin).json()
    assert page["total"] == 3
    assert [u["email"] for u in page["items"]][0] == "lee@example.com"  # 최근 가입 먼저
    kim = client.get("/api/v1/admin/users?q=KIM", headers=admin).json()
    assert kim["total"] == 1
    k = kim["items"][0]
    assert k["profile_count"] == 1
    assert client.get("/api/v1/admin/users?status=withdrawn", headers=admin).json()["total"] == 0

    d = client.get(f"/api/v1/admin/users/{k['id']}", headers=admin)
    assert d.status_code == 200
    body = d.json()
    assert [p["nickname"] for p in body["profiles"]] == ["엄마"]
    assert {c["kind"] for c in body["consents"]} == {"terms", "privacy", "marketing"}
    assert body["counts"] == {"compat": 0, "saved": 0, "inquiries": 0, "inquiries_open": 0}
    assert "birth" not in d.text  # 생년월일·시각은 운영자에게도 내보내지 않음
    with Session(engine) as s:
        log = s.scalars(select(AdminAuditLog).where(AdminAuditLog.action == "user.view")).all()
    assert len(log) == 1 and log[0].target_id == k["id"]

    assert client.get("/api/v1/admin/users/00000000-0000-0000-0000-000000000000", headers=admin).status_code == 404


def test_users_forbidden_for_non_admin(client, auth):
    assert client.get("/api/v1/admin/users", headers=auth).status_code == 403
    assert client.get("/api/v1/admin/stats", headers=auth).status_code == 403


def test_stats(client, signup, admin, engine):  # noqa: F811
    signup(email="a@example.com")
    t = signup(email="b@example.com").json()
    client.delete("/api/v1/auth/me", headers={"Authorization": f"Bearer {t['access_token']}"})
    s = client.get("/api/v1/admin/stats", headers=admin).json()
    assert s["users"]["admins"] == 1
    assert s["users"]["active"] + s["users"]["withdrawn"] == 3
    assert s["users"]["new_today"] == 3 and s["users"]["new_7d"] == 3
    assert len(s["signups_daily"]) == 14 and s["signups_daily"][-1]["count"] == 3
    assert set(s["contents"]) == {"draft", "reviewed", "published"}


def test_admin_web_is_served_when_built(tmp_path, monkeypatch):
    (tmp_path / "users").mkdir()
    (tmp_path / "index.html").write_text("<html>현황</html>", encoding="utf-8")
    (tmp_path / "users" / "index.html").write_text("<html>회원</html>", encoding="utf-8")
    monkeypatch.setattr(main, "ADMIN_DIR", tmp_path)
    with TestClient(main.create_app()) as c:
        r = c.get("/admin/")
        assert r.status_code == 200 and "현황" in r.text
        assert r.headers["x-frame-options"] == "DENY" and "noindex" in r.headers["x-robots-tag"]
        assert "회원" in c.get("/admin/users/").text
        assert c.get("/healthz").headers.get("x-frame-options") is None


def test_admin_web_absent_in_dev(tmp_path, monkeypatch):
    monkeypatch.setattr(main, "ADMIN_DIR", tmp_path)
    with TestClient(main.create_app()) as c:
        assert c.get("/admin/").status_code == 404
