import time
from types import SimpleNamespace

import jwt
import pytest
from cryptography.hazmat.primitives.asymmetric import rsa
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.errors import AppError
from app.models import Consent, SocialAccount, User
from app.services import social

URL = "/api/v1/auth/social"
AGREE = {"birth_date": "1995-08-15", "consents": {"terms": True, "privacy": True, "marketing": True}}


@pytest.fixture
def fake(monkeypatch):
    """토큰 문자열 'kakao:<번호>:<이메일>' 을 그대로 믿는 가짜 확인기."""
    def _verify(provider, token):
        _, sub, email = token.split(":")
        return social.SocialIdentity(provider, sub, email or None)
    monkeypatch.setattr(social, "verify", _verify)


def test_first_time_needs_consent_then_signs_up(client, engine, fake):
    r = client.post(URL, json={"provider": "kakao", "token": "kakao:1001:"})
    assert r.status_code == 404 and r.json()["error"]["code"] == "SIGNUP_REQUIRED"
    assert r.json()["error"]["provider"] == "kakao"

    r = client.post(URL, json={"provider": "kakao", "token": "kakao:1001:", **AGREE})
    assert r.status_code == 201 and r.json()["access_token"]
    with Session(engine) as s:
        user = s.scalar(select(User))
        assert user.email.startswith("kakao-") and user.email.endswith("@social.invalid")
        assert s.scalar(select(SocialAccount)).subject == "1001"
        assert sorted(c.kind for c in s.scalars(select(Consent))) == ["marketing", "privacy", "terms"]

    # 다음부터는 동의 없이 바로 로그인, 같은 회원
    r = client.post(URL, json={"provider": "kakao", "token": "kakao:1001:"})
    assert r.status_code == 200
    with Session(engine) as s:
        assert s.query(User).count() == 1
    me = client.get("/api/v1/profiles", headers={"Authorization": f"Bearer {r.json()['access_token']}"})
    assert me.status_code == 200


def test_signup_rules_apply(client, fake):
    r = client.post(URL, json={"provider": "google", "token": "google:g1:", "birth_date": "2020-01-01",
                               "consents": {"terms": True, "privacy": True}})
    assert r.json()["error"]["code"] == "UNDER_AGE"
    r = client.post(URL, json={"provider": "google", "token": "google:g1:", "birth_date": "1990-01-01",
                               "consents": {"terms": True, "privacy": False}})
    assert r.json()["error"]["code"] == "CONSENT_REQUIRED"
    r = client.post(URL, json={"provider": "naver", "token": "naver:1:x"})
    assert r.status_code == 422


def test_verified_email_is_kept_but_not_taken_from_email_member(client, engine, signup, fake):
    r = client.post(URL, json={"provider": "google", "token": "google:g2:Me@Gmail.com", **AGREE})
    assert r.status_code == 201
    with Session(engine) as s:
        assert s.scalar(select(User)).email == "me@gmail.com"
    # 이메일로 이미 가입한 사람의 이메일과 같으면 새로 만들지 않고 이메일 로그인을 안내
    assert signup(email="taken@example.com").status_code == 201
    r = client.post(URL, json={"provider": "kakao", "token": "kakao:777:taken@example.com", **AGREE})
    assert r.status_code == 409 and r.json()["error"]["code"] == "EMAIL_TAKEN"


def test_withdraw_unlinks_so_can_join_again(client, engine, fake):
    r = client.post(URL, json={"provider": "kakao", "token": "kakao:55555:", **AGREE})
    h = {"Authorization": f"Bearer {r.json()['access_token']}"}
    assert client.delete("/api/v1/me", headers=h).status_code == 204
    r = client.post(URL, json={"provider": "kakao", "token": "kakao:55555:"})
    assert r.json()["error"]["code"] == "SIGNUP_REQUIRED"
    assert client.post(URL, json={"provider": "kakao", "token": "kakao:55555:", **AGREE}).status_code == 201
    with Session(engine) as s:
        assert s.query(User).count() == 2 and s.query(SocialAccount).count() == 1


def test_not_configured(client, monkeypatch):
    monkeypatch.setattr(get_settings(), "kakao_app_id", "")
    r = client.post(URL, json={"provider": "kakao", "token": "x" * 20})
    assert r.status_code == 503 and r.json()["error"]["code"] == "SOCIAL_NOT_CONFIGURED"


def test_verify_kakao_checks_app_id(monkeypatch):
    monkeypatch.setattr(get_settings(), "kakao_app_id", "123")
    answers = {
        "https://kapi.kakao.com/v1/user/access_token_info": {"id": 9, "app_id": 123},
        "https://kapi.kakao.com/v2/user/me": {"id": 9, "kakao_account": {
            "email": "a@kakao.com", "is_email_valid": True, "is_email_verified": True}},
    }
    monkeypatch.setattr(social, "_get_json", lambda url, token: answers[url])
    assert social.verify_kakao("tok") == social.SocialIdentity("kakao", "9", "a@kakao.com")
    answers["https://kapi.kakao.com/v2/user/me"]["kakao_account"]["is_email_verified"] = False
    assert social.verify_kakao("tok").email is None
    answers["https://kapi.kakao.com/v1/user/access_token_info"]["app_id"] = 999  # 다른 앱의 토큰
    with pytest.raises(AppError) as e:
        social.verify_kakao("tok")
    assert e.value.code == "SOCIAL_TOKEN_INVALID"


def test_verify_google_checks_signature_and_audience(monkeypatch):
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    monkeypatch.setattr(get_settings(), "google_client_ids", "web-client.apps.googleusercontent.com")
    monkeypatch.setattr(social, "_google_keys",
                        lambda: SimpleNamespace(get_signing_key_from_jwt=lambda t: SimpleNamespace(key=key.public_key())))
    now = int(time.time())

    def token(**over):
        claims = {"iss": "https://accounts.google.com", "aud": "web-client.apps.googleusercontent.com",
                  "sub": "g-42", "email": "b@gmail.com", "email_verified": True, "iat": now, "exp": now + 600}
        return jwt.encode({**claims, **over}, key, algorithm="RS256")

    assert social.verify_google(token()) == social.SocialIdentity("google", "g-42", "b@gmail.com")
    assert social.verify_google(token(email_verified=False)).email is None
    for bad in (token(aud="other-app"), token(iss="evil.com"), token(exp=now - 3600)):
        with pytest.raises(AppError):
            social.verify_google(bad)
    other = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    with pytest.raises(AppError):
        social.verify_google(jwt.encode({"sub": "x", "aud": "web-client.apps.googleusercontent.com",
                                         "iss": "accounts.google.com", "iat": now, "exp": now + 60}, other,
                                        algorithm="RS256"))
