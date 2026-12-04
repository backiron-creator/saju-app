from datetime import date, timedelta

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import Consent, User


def test_signup_returns_tokens_and_records_consents(client, signup, engine):
    r = signup(marketing=True)
    assert r.status_code == 201
    body = r.json()
    assert body["access_token"] and body["refresh_token"] and body["expires_in"] == 1800
    with Session(engine) as s:
        user = s.scalar(select(User))
        kinds = sorted(c.kind for c in s.scalars(select(Consent)))
    assert user.email == "user@example.com" and user.password_hash.startswith("$argon2")
    assert kinds == ["marketing", "privacy", "terms"]


def test_signup_rules(signup):
    assert signup().status_code == 201
    r = signup(email="USER@example.com")
    assert r.status_code == 409 and r.json()["error"]["code"] == "EMAIL_TAKEN"
    under = (date.today() - timedelta(days=365 * 13)).isoformat()
    r = signup(email="kid@example.com", birth_date=under)
    assert r.status_code == 403 and r.json()["error"]["code"] == "UNDER_AGE"
    r = signup(email="x@example.com", privacy=False)
    assert r.json()["error"]["code"] == "CONSENT_REQUIRED"
    r = signup(email="y@example.com", password="short")
    assert r.status_code == 422 and r.json()["error"]["code"] == "VALIDATION_ERROR"


def test_error_format_has_request_id(client):
    r = client.get("/api/v1/profiles", headers={"X-Request-ID": "req_test"})
    assert r.status_code == 401
    assert r.json() == {"error": {"code": "UNAUTHORIZED", "message": "로그인이 필요해요.", "request_id": "req_test"}}


def test_login(client, signup):
    signup()
    ok = client.post("/api/v1/auth/login", json={"email": "User@Example.com", "password": "password123"})
    assert ok.status_code == 200
    bad = client.post("/api/v1/auth/login", json={"email": "user@example.com", "password": "wrong-pass"})
    none = client.post("/api/v1/auth/login", json={"email": "nobody@example.com", "password": "password123"})
    assert bad.status_code == none.status_code == 401
    assert bad.json()["error"]["code"] == none.json()["error"]["code"] == "INVALID_CREDENTIALS"


def test_refresh_rotation_and_reuse_detection(client, signup):
    first = signup().json()["refresh_token"]
    r = client.post("/api/v1/auth/refresh", json={"refresh_token": first})
    assert r.status_code == 200
    second = r.json()["refresh_token"]
    assert second != first
    # 이미 쓴 토큰을 다시 쓰면 거절하고, 그 사용자의 다른 토큰도 끊는다
    assert client.post("/api/v1/auth/refresh", json={"refresh_token": first}).status_code == 401
    assert client.post("/api/v1/auth/refresh", json={"refresh_token": second}).status_code == 401
    # access 토큰을 refresh 로 쓸 수 없음
    access = client.post("/api/v1/auth/login", json={"email": "user@example.com", "password": "password123"}).json()
    assert client.post("/api/v1/auth/refresh", json={"refresh_token": access["access_token"]}).status_code == 401


def test_withdraw(client, signup):
    tokens = signup().json()
    h = {"Authorization": f"Bearer {tokens['access_token']}"}
    assert client.delete("/api/v1/me", headers=h).status_code == 204
    assert client.get("/api/v1/profiles", headers=h).status_code == 401
    assert client.post("/api/v1/auth/refresh", json={"refresh_token": tokens["refresh_token"]}).status_code == 401
    r = client.post("/api/v1/auth/login", json={"email": "user@example.com", "password": "password123"})
    assert r.status_code == 401
