import pytest
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import AdminAuditLog, User


@pytest.fixture
def admin(client, signup, engine):
    tokens = signup(email="admin@example.com").json()
    with Session(engine) as s:
        s.scalar(select(User).where(User.email == "admin@example.com")).role = "admin"
        s.commit()
    return {"Authorization": f"Bearer {tokens['access_token']}"}


def test_non_admin_is_forbidden(client, auth):
    r = client.get("/api/v1/admin/contents", headers=auth)
    assert r.status_code == 403 and r.json()["error"]["code"] == "FORBIDDEN"
    assert client.post("/api/v1/admin/notices", headers=auth, json={"title": "t", "body": "b"}).status_code == 403


def test_content_lifecycle(client, admin, engine):
    r = client.post("/api/v1/admin/contents", headers=admin,
                    json={"category": "fortune", "key": "daily:식신:재물:상:1", "body": "초안"})
    assert r.status_code == 201 and r.json()["status"] == "draft"
    cid = r.json()["id"]
    dup = client.post("/api/v1/admin/contents", headers=admin,
                      json={"category": "fortune", "key": "daily:식신:재물:상:1", "body": "또"})
    assert dup.status_code == 409
    assert client.put(f"/api/v1/admin/contents/{cid}", headers=admin, json={"status": "reviewed"}).json()["status"] == "reviewed"
    pub = client.put(f"/api/v1/admin/contents/{cid}", headers=admin, json={"status": "published"}).json()
    assert pub["status"] == "published" and pub["version"] == 1
    # published 문장을 고치면 새 버전(draft), 기존 버전은 그대로 나감
    v2 = client.put(f"/api/v1/admin/contents/{cid}", headers=admin, json={"body": "고친 문장"}).json()
    assert v2["version"] == 2 and v2["status"] == "draft" and v2["id"] != cid
    page = client.get("/api/v1/admin/contents?category=fortune&q=식신", headers=admin).json()
    assert page["total"] == 2 and [i["version"] for i in page["items"]] == [2, 1]
    assert client.get("/api/v1/admin/contents?status=published", headers=admin).json()["total"] == 1
    assert client.put("/api/v1/admin/contents/999", headers=admin, json={"status": "draft"}).status_code == 404
    with Session(engine) as s:
        actions = [a.action for a in s.scalars(select(AdminAuditLog).order_by(AdminAuditLog.id))]
    assert actions == ["content.create", "content.update:reviewed", "content.update:published", "content.new_version"]


def test_notices(client, admin):
    client.post("/api/v1/admin/notices", headers=admin, json={"title": "첫 공지", "body": "내용"})
    client.post("/api/v1/admin/notices", headers=admin, json={"title": "고정", "body": "내용", "pinned": True})
    client.post("/api/v1/admin/notices", headers=admin, json={"title": "숨김", "body": "내용", "published": False})
    titles = [n["title"] for n in client.get("/api/v1/notices").json()]  # 로그인 없이 볼 수 있음
    assert titles == ["고정", "첫 공지"]
