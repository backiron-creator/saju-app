"""카카오·구글 간편 로그인 토큰 확인.

앱이 카카오·구글에서 받은 토큰을 서버로 보내면, 서버가 직접 카카오·구글에 물어서 진짜인지,
우리 앱에서 받은 것인지 확인한 뒤 회원 번호(subject)와 이메일을 꺼낸다.
- 카카오: 앱이 받은 access token 으로 kapi.kakao.com 에 묻는다(토큰의 앱 ID 가 우리 앱인지 확인).
- 구글: 앱이 받은 ID token(JWT)을 구글 공개 키로 서명 확인하고, aud 가 우리 웹 클라이언트 ID 인지 본다.
"""
from __future__ import annotations

import json
import urllib.error
import urllib.request
from dataclasses import dataclass
from functools import lru_cache

import jwt

from ..core.config import get_settings
from ..core.errors import AppError

PROVIDERS = ("kakao", "google")
GOOGLE_CERTS = "https://www.googleapis.com/oauth2/v3/certs"
GOOGLE_ISSUERS = ("accounts.google.com", "https://accounts.google.com")


@dataclass
class SocialIdentity:
    provider: str
    subject: str
    email: str | None  # 확인된(verified) 이메일만. 없거나 확인 안 됐으면 None


def _invalid() -> AppError:
    return AppError(401, "SOCIAL_TOKEN_INVALID", "로그인 정보를 확인하지 못했어요. 다시 시도해 주세요.")


def _not_ready(name: str) -> AppError:
    return AppError(503, "SOCIAL_NOT_CONFIGURED", f"{name} 로그인은 준비 중이에요. 이메일로 가입해 주세요.")


def _get_json(url: str, token: str) -> dict:
    req = urllib.request.Request(url, headers={"Authorization": f"Bearer {token}"})
    try:
        with urllib.request.urlopen(req, timeout=10) as r:
            return json.loads(r.read())
    except urllib.error.HTTPError as e:
        if e.code in (400, 401):
            raise _invalid() from e
        raise AppError(502, "SOCIAL_UNAVAILABLE", "잠시 뒤에 다시 시도해 주세요.") from e
    except (urllib.error.URLError, TimeoutError) as e:
        raise AppError(502, "SOCIAL_UNAVAILABLE", "잠시 뒤에 다시 시도해 주세요.") from e


def verify_kakao(access_token: str) -> SocialIdentity:
    app_id = get_settings().kakao_app_id.strip()
    if not app_id:
        raise _not_ready("카카오")
    info = _get_json("https://kapi.kakao.com/v1/user/access_token_info", access_token)
    if str(info.get("app_id")) != app_id:
        raise _invalid()  # 다른 앱에서 받은 토큰
    me = _get_json("https://kapi.kakao.com/v2/user/me", access_token)
    if str(me.get("id")) != str(info.get("id")):
        raise _invalid()
    acc = me.get("kakao_account") or {}
    email = acc.get("email") if acc.get("is_email_valid") and acc.get("is_email_verified") else None
    return SocialIdentity("kakao", str(me["id"]), email)


@lru_cache
def _google_keys() -> jwt.PyJWKClient:
    return jwt.PyJWKClient(GOOGLE_CERTS, cache_keys=True, lifespan=3600)


def verify_google(id_token: str) -> SocialIdentity:
    audiences = [x.strip() for x in get_settings().google_client_ids.split(",") if x.strip()]
    if not audiences:
        raise _not_ready("구글")
    try:
        key = _google_keys().get_signing_key_from_jwt(id_token)
        data = jwt.decode(id_token, key.key, algorithms=["RS256"], audience=audiences,
                          options={"require": ["exp", "iat", "sub", "aud", "iss"]}, leeway=60)
    except jwt.PyJWKClientConnectionError as e:
        raise AppError(502, "SOCIAL_UNAVAILABLE", "잠시 뒤에 다시 시도해 주세요.") from e
    except jwt.PyJWTError as e:
        raise _invalid() from e
    if data.get("iss") not in GOOGLE_ISSUERS:
        raise _invalid()
    email = data.get("email") if data.get("email_verified") in (True, "true") else None
    return SocialIdentity("google", str(data["sub"]), email)


def verify(provider: str, token: str) -> SocialIdentity:
    if provider == "kakao":
        return verify_kakao(token)
    if provider == "google":
        return verify_google(token)
    raise AppError(422, "VALIDATION_ERROR", "지원하지 않는 로그인 방식이에요.")
