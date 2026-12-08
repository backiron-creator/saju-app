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


def test_faq_admin_and_public(client, admin, auth, engine):
    assert client.get("/api/v1/faqs").json() == []
    a = client.post("/api/v1/admin/faqs", headers=admin, json={
        "category": "계정", "question": "Q2", "answer": "A2", "sort_order": 20}).json()
    b = client.post("/api/v1/admin/faqs", headers=admin, json={
        "category": "궁합", "question": "Q1", "answer": "A1", "sort_order": 10}).json()
    hidden = client.post("/api/v1/admin/faqs", headers=admin, json={
        "category": "기타", "question": "숨김", "answer": "x", "published": False}).json()
    pub = client.get("/api/v1/faqs").json()  # 로그인 없이
    assert [f["question"] for f in pub] == ["Q1", "Q2"] and "published" not in pub[0]
    assert len(client.get("/api/v1/admin/faqs", headers=admin).json()) == 3

    client.put(f"/api/v1/admin/faqs/{hidden['id']}", headers=admin, json={"published": True, "sort_order": 0})
    assert client.get("/api/v1/faqs").json()[0]["question"] == "숨김"
    assert client.delete(f"/api/v1/admin/faqs/{a['id']}", headers=admin).status_code == 204
    assert client.put(f"/api/v1/admin/faqs/{a['id']}", headers=admin, json={"answer": "x"}).status_code == 404
    assert [f["id"] for f in client.get("/api/v1/faqs").json()] == [hidden["id"], b["id"]]

    assert client.post("/api/v1/admin/faqs", headers=auth, json={
        "category": "x", "question": "q", "answer": "a"}).status_code == 403
    with Session(engine) as s:
        actions = [x.action for x in s.scalars(select(AdminAuditLog))]
    assert actions.count("faq.create") == 3 and "faq.delete" in actions


def test_inquiry_flow(client, admin, auth, signup):
    r = client.post("/api/v1/inquiries", headers=auth, json={
        "category": "오류 신고", "title": " 운세가 안 떠요 ", "body": "오늘의 운세가 빈칸이에요."})
    assert r.status_code == 201, r.text
    q = r.json()
    assert q["status"] == "open" and q["answer"] is None and q["title"] == "운세가 안 떠요"
    client.post("/api/v1/inquiries", headers=auth, json={"category": "기타", "title": "둘째", "body": "b"})

    # 운영자: 답변 대기 목록(오래된 것부터) → 답변
    page = client.get("/api/v1/admin/inquiries?status=open", headers=admin).json()
    assert page["total"] == 2 and page["items"][0]["id"] == q["id"]
    assert page["items"][0]["user_email"] == "user@example.com"
    ans = client.put(f"/api/v1/admin/inquiries/{q['id']}/answer", headers=admin,
                     json={"answer": "확인해서 고쳤어요."})
    assert ans.status_code == 200 and ans.json()["status"] == "answered"
    assert client.get("/api/v1/admin/inquiries?status=open", headers=admin).json()["total"] == 1

    # 사용자: 내 문의에서 답변 확인
    mine = client.get("/api/v1/inquiries", headers=auth).json()
    assert [m["title"] for m in mine] == ["둘째", "운세가 안 떠요"]
    got = client.get(f"/api/v1/inquiries/{q['id']}", headers=auth).json()
    assert got["answer"] == "확인해서 고쳤어요." and got["answered_at"]

    # 남의 문의는 못 봄, 사용자 API 에는 운영자 정보가 없음
    other = {"Authorization": "Bearer " + signup(email="o@example.com").json()["access_token"]}
    assert client.get(f"/api/v1/inquiries/{q['id']}", headers=other).status_code == 404
    assert client.delete(f"/api/v1/inquiries/{q['id']}", headers=other).status_code == 404
    assert "answered_by" not in got and "user_email" not in got

    assert client.delete(f"/api/v1/inquiries/{q['id']}", headers=auth).status_code == 204
    assert len(client.get("/api/v1/inquiries", headers=auth).json()) == 1
    assert client.put(f"/api/v1/admin/inquiries/{q['id']}/answer", headers=admin,
                      json={"answer": "x"}).status_code == 404


def test_inquiry_validation_and_limit(client, auth):
    assert client.post("/api/v1/inquiries", json={"category": "기타", "title": "t", "body": "b"}).status_code == 401
    assert client.post("/api/v1/inquiries", headers=auth, json={
        "category": "없는분류", "title": "t", "body": "b"}).status_code == 422
    assert client.post("/api/v1/inquiries", headers=auth, json={
        "category": "기타", "title": "t", "body": "x" * 3001}).status_code == 422
    for _ in range(10):
        assert client.post("/api/v1/inquiries", headers=auth, json={
            "category": "기타", "title": "t", "body": "b"}).status_code == 201
    r = client.post("/api/v1/inquiries", headers=auth, json={"category": "기타", "title": "t", "body": "b"})
    assert r.status_code == 429 and r.json()["error"]["code"] == "INQUIRY_LIMIT"
