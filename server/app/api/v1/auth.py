from __future__ import annotations

from datetime import date, datetime, timezone

from fastapi import APIRouter, Depends, Response
from sqlalchemy import delete, select, update
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from ...core.config import get_settings
from ...core.errors import AppError
from ...core.security import (
    DUMMY_HASH, decode_token, hash_password, make_access_token, make_refresh_token, verify_password,
)
from ...db import get_db
from ...models import Consent, DeviceToken, RefreshToken, User
from ...schemas import LoginIn, RefreshIn, SignupIn, TokensOut
from ..deps import current_user

router = APIRouter(tags=["auth"])


def _age(birth: date, today: date) -> int:
    return today.year - birth.year - ((today.month, today.day) < (birth.month, birth.day))


def _issue(db: Session, user: User) -> TokensOut:
    token, jti, exp = make_refresh_token(user.id)
    db.add(RefreshToken(jti=jti, user_id=user.id, expires_at=exp))
    db.commit()
    return TokensOut(access_token=make_access_token(user.id), refresh_token=token,
                     expires_in=get_settings().access_token_minutes * 60)


@router.post("/auth/signup", response_model=TokensOut, status_code=201)
def signup(body: SignupIn, db: Session = Depends(get_db)):
    s = get_settings()
    today = datetime.now(timezone.utc).date()
    if body.birth_date > today:
        raise AppError(422, "VALIDATION_ERROR", "생년월일을 확인해 주세요.")
    if _age(body.birth_date, today) < s.min_signup_age:
        raise AppError(403, "UNDER_AGE", f"만 {s.min_signup_age}세 미만은 가입할 수 없어요.")
    if not (body.consents.terms and body.consents.privacy):
        raise AppError(422, "CONSENT_REQUIRED", "이용약관과 개인정보 처리방침에 동의해 주세요.")
    user = User(email=body.email.lower(), password_hash=hash_password(body.password))
    db.add(user)
    try:
        db.flush()
    except IntegrityError:
        db.rollback()
        raise AppError(409, "EMAIL_TAKEN", "이미 가입된 이메일이에요.")
    versions = {"terms": s.terms_version, "privacy": s.privacy_version,
                "marketing": s.marketing_version, "ai_transfer": s.ai_transfer_version}
    for kind, agreed in body.consents.model_dump().items():
        if agreed:
            db.add(Consent(user_id=user.id, kind=kind, version=versions[kind]))
    return _issue(db, user)


@router.post("/auth/login", response_model=TokensOut)
def login(body: LoginIn, db: Session = Depends(get_db)):
    user = db.scalar(select(User).where(User.email == body.email.lower()))
    ok = verify_password(user.password_hash if user else DUMMY_HASH, body.password)
    if not user or not ok or user.status != "active":
        raise AppError(401, "INVALID_CREDENTIALS", "이메일 또는 비밀번호가 맞지 않아요.")
    return _issue(db, user)


@router.post("/auth/refresh", response_model=TokensOut)
def refresh(body: RefreshIn, db: Session = Depends(get_db)):
    data = decode_token(body.refresh_token, "refresh")
    invalid = AppError(401, "INVALID_TOKEN", "다시 로그인해 주세요.")
    if not data:
        raise invalid
    row = db.get(RefreshToken, data["jti"])
    if row is None:
        raise invalid
    now = datetime.now(timezone.utc)
    if row.revoked_at is not None:
        # 이미 쓴 refresh 토큰이 다시 왔다 = 탈취 의심. 그 사용자의 토큰을 모두 끊는다
        db.execute(update(RefreshToken).where(RefreshToken.user_id == row.user_id,
                                              RefreshToken.revoked_at.is_(None)).values(revoked_at=now))
        db.commit()
        raise invalid
    user = db.get(User, row.user_id)
    if user is None or user.status != "active":
        raise invalid
    row.revoked_at = now
    return _issue(db, user)


@router.delete("/me", status_code=204)
def withdraw(user: User = Depends(current_user), db: Session = Depends(get_db)):
    """탈퇴 요청. 30일 뒤 배치가 사용자·프로필·결과를 지운다(보존 기간은 결정 사항)."""
    now = datetime.now(timezone.utc)
    user.status = "withdrawn"
    user.withdrawn_at = now
    db.execute(update(RefreshToken).where(RefreshToken.user_id == user.id,
                                          RefreshToken.revoked_at.is_(None)).values(revoked_at=now))
    db.execute(delete(DeviceToken).where(DeviceToken.user_id == user.id))  # 탈퇴하면 알림도 멈춘다
    db.commit()
    return Response(status_code=204)

