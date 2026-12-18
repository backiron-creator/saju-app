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
    assert client.get(f"/api/v1/admin/contents/{cid}", headers=admin).json()["body"] == "초안"
    assert client.get("/api/v1/admin/contents/999", headers=admin).status_code == 404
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


def test_admin_me_and_rules(client, admin, auth):
    assert client.get("/api/v1/admin/me", headers=admin).json()["role"] == "admin"
    assert client.get("/api/v1/admin/me", headers=auth).status_code == 403
    rules = client.get("/api/v1/admin/fortune-rules", headers=admin).json()
    assert rules["fields"] == ["총운", "재물", "애정", "직장", "건강", "학업"]
    assert len(rules["ten_gods"]) == 10 and rules["grades"] == ["상", "중", "하"]


def test_notice_edit_delete_and_audit_log(client, admin, auth):
    nid = client.post("/api/v1/admin/notices", headers=admin, json={"title": "점검", "body": "내용"}).json()["id"]
    client.post("/api/v1/admin/notices", headers=admin, json={"title": "숨김", "body": "x", "published": False})
    assert [n["title"] for n in client.get("/api/v1/admin/notices", headers=admin).json()] == ["숨김", "점검"]
    r = client.put(f"/api/v1/admin/notices/{nid}", headers=admin, json={"published": False, "title": "점검 끝"})
    assert r.json()["published"] is False and r.json()["title"] == "점검 끝" and r.json()["body"] == "내용"
    assert client.get("/api/v1/notices").json() == []
    assert client.delete(f"/api/v1/admin/notices/{nid}", headers=admin).status_code == 204
    assert client.delete(f"/api/v1/admin/notices/{nid}", headers=admin).status_code == 404
    assert client.put("/api/v1/admin/notices/999", headers=admin, json={"pinned": True}).status_code == 404

    logs = client.get("/api/v1/admin/audit-logs", headers=admin).json()
    assert logs["total"] == 4
    assert [i["action"] for i in logs["items"]] == ["notice.delete", "notice.update", "notice.create", "notice.create"]
    assert logs["items"][0]["admin_email"] == "admin@example.com"
    assert client.get("/api/v1/admin/audit-logs?action=notice.update", headers=admin).json()["total"] == 1
    assert client.get(f"/api/v1/admin/audit-logs?target_id={nid}", headers=admin).json()["total"] == 3
    assert client.get("/api/v1/admin/audit-logs", headers=auth).status_code == 403


def test_publish_all_matching_drafts(client, admin, engine):
    from app.models import Content
    with Session(engine) as s:
        s.add_all([
            Content(category="fortune", key="tti:쥐:상:1", body="a", status="draft", version=1),
            Content(category="fortune", key="tti:소:상:1", body="b", status="reviewed", version=1),
            Content(category="fortune", key="star:aries:상:1", body="c", status="draft", version=1),
            Content(category="dream", key="dream:동물:돼지", body="d", status="draft", version=1),
        ])
        s.commit()
    r = client.post("/api/v1/admin/contents/publish-all", headers=admin, json={"category": "fortune", "q": "tti:"})
    assert r.status_code == 200 and r.json() == {"published": 2}
    assert client.get("/api/v1/admin/contents?status=published", headers=admin).json()["total"] == 2
    assert client.post("/api/v1/admin/contents/publish-all", headers=admin,
                       json={"category": "dream"}).json() == {"published": 1}
    with Session(engine) as s:
        acts = [a.action for a in s.scalars(select(AdminAuditLog))]
    assert "content.publish_all:2" in acts and "content.publish_all:1" in acts


def test_publish_all_needs_admin(client, auth):
    assert client.post("/api/v1/admin/contents/publish-all", headers=auth, json={"category": "fortune"}).status_code == 403


def test_review_summary_and_prefix_filter(client, admin, auth, engine):
    from app.models import Content
    with Session(engine) as s:
        s.add_all([
            Content(category="fortune", key="saju_stage:초년:비겁", body="a", status="draft", version=1),
            Content(category="fortune", key="saju_stage2:비겁", body="b", status="reviewed", version=1),
            Content(category="fortune", key="tti:쥐:상:1", body="c", status="published", version=1),
            Content(category="fortune", key="tti:쥐:상:1", body="c2", status="draft", version=2),
            Content(category="fortune", key="tti:소:상:1", body="d", status="draft", version=1),
            Content(category="dream", key="dream:동물:돼지", body="e", status="draft", version=1),
        ])
        s.commit()
    r = client.get("/api/v1/admin/contents/review-summary", headers=admin)
    assert r.status_code == 200
    by = {(g["category"], g["prefix"]): g for g in r.json()}
    assert set(by) == {("fortune", "saju_stage"), ("fortune", "saju_stage2"), ("fortune", "tti"), ("dream", "dream")}
    assert by[("fortune", "tti")] == {"category": "fortune", "prefix": "tti", "draft": 2, "reviewed": 0,
                                      "published": 1, "keys": 2, "live_keys": 1}
    # 앞부분이 정확히 같은 키만 (saju_stage 가 saju_stage2 를 끌어오지 않는다)
    r = client.get("/api/v1/admin/contents?category=fortune&prefix=saju_stage", headers=admin).json()
    assert [c["key"] for c in r["items"]] == ["saju_stage:초년:비겁"]
    # 상태 여러 개
    r = client.get("/api/v1/admin/contents?prefix=tti&status=draft,reviewed", headers=admin).json()
    assert r["total"] == 2 and {c["status"] for c in r["items"]} == {"draft"}
    assert client.get("/api/v1/admin/contents/review-summary", headers=auth).status_code == 403


def test_publish_draft_with_edit_in_one_step(client, admin, engine):
    """검수 화면은 고친 글과 게시를 한 번에 보낸다."""
    from app.models import Content
    with Session(engine) as s:
        c = Content(category="fortune", key="tti:쥐:중:1", body="원래", status="draft", version=1)
        s.add(c)
        s.commit()
        cid = c.id
    r = client.put(f"/api/v1/admin/contents/{cid}", headers=admin, json={"body": "고친 글", "status": "published"})
    assert r.json()["status"] == "published" and r.json()["body"] == "고친 글" and r.json()["version"] == 1
