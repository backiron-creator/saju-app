"""비밀번호 해시, JWT, 출생일시 암호화, input_hash."""

from __future__ import annotations

import base64
import hashlib
import hmac
import json
import os
import uuid
from datetime import datetime, timedelta, timezone

import jwt
from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerifyMismatchError
from cryptography.hazmat.primitives.ciphers.aead import AESGCM

from .config import get_settings

_ph = PasswordHasher()


def hash_password(pw: str) -> str:
    return _ph.hash(pw)


def verify_password(hashed: str, pw: str) -> bool:
    try:
        return _ph.verify(hashed, pw)
    except (VerifyMismatchError, InvalidHashError):
        return False


# 존재하지 않는 계정으로 로그인할 때도 같은 시간이 걸리게 하기 위한 더미 해시
DUMMY_HASH = _ph.hash("dummy-password-for-timing")


def _now() -> datetime:
    return datetime.now(timezone.utc)


def make_access_token(user_id: uuid.UUID) -> str:
    s = get_settings()
    now = _now()
    return jwt.encode(
        {"sub": str(user_id), "type": "access", "iat": now, "exp": now + timedelta(minutes=s.access_token_minutes)},
        s.jwt_secret, algorithm="HS256",
    )


def make_refresh_token(user_id: uuid.UUID) -> tuple[str, str, datetime]:
    """(토큰, jti, 만료시각)"""
    s = get_settings()
    now = _now()
    jti = uuid.uuid4().hex
    exp = now + timedelta(days=s.refresh_token_days)
    token = jwt.encode({"sub": str(user_id), "type": "refresh", "jti": jti, "iat": now, "exp": exp},
                       s.jwt_secret, algorithm="HS256")
    return token, jti, exp


def decode_token(token: str, expected_type: str) -> dict | None:
    try:
        data = jwt.decode(token, get_settings().jwt_secret, algorithms=["HS256"])
    except jwt.PyJWTError:
        return None
    return data if data.get("type") == expected_type else None


def _aes() -> AESGCM:
    key = base64.b64decode(get_settings().birth_enc_key)
    if len(key) != 32:
        raise ValueError("SAJU_BIRTH_ENC_KEY 는 base64 로 인코딩한 32바이트여야 합니다")
    return AESGCM(key)


def encrypt_birth(data: dict, profile_id: uuid.UUID) -> bytes:
    """AES-256-GCM. 다른 프로필 행으로 옮겨 붙이지 못하게 profile_id 를 AAD 로 묶는다."""
    nonce = os.urandom(12)
    plain = json.dumps(data, sort_keys=True, ensure_ascii=False).encode()
    return b"\x01" + nonce + _aes().encrypt(nonce, plain, profile_id.bytes)


def decrypt_birth(blob: bytes, profile_id: uuid.UUID) -> dict:
    if blob[:1] != b"\x01":
        raise ValueError("알 수 없는 암호문 버전")
    nonce, ct = blob[1:13], blob[13:]
    return json.loads(_aes().decrypt(nonce, ct, profile_id.bytes))


def input_hash(payload: dict) -> str:
    """같은 입력이면 같은 값. 생년월일 경우의 수가 적어 일반 해시는 역산되므로 서버 비밀키로 HMAC 한다."""
    msg = json.dumps(payload, sort_keys=True, ensure_ascii=False).encode()
    return hmac.new(get_settings().input_hash_key.encode(), msg, hashlib.sha256).hexdigest()
