from __future__ import annotations

import secrets
import uuid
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
from ...models import Consent, DeviceToken, RefreshToken, SocialAccount, User
from ...schemas import Consents, LoginIn, RefreshIn, SignupIn, SocialIn, TokensOut
from ...services import social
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


def _check_signup(birth_date: date, consents: Consents) -> None:
    s = get_settings()
    today = datetime.now(timezone.utc).date()
    if birth_date > today:
        raise AppError(422, "VALIDATION_ERROR", "생년월일을 확인해 주세요.")
    if _age(birth_date, today) < s.min_signup_age:
        raise AppError(403, "UNDER_AGE", f"만 {s.min_signup_age}세 미만은 가입할 수 없어요.")
    if not (consents.terms and consents.privacy):
        raise AppError(422, "CONSENT_REQUIRED", "이용약관과 개인정보 처리방침에 동의해 주세요.")


def _record_consents(db: Session, user: User, consents: Consents) -> None:
    s = get_settings()
    versions = {"terms": s.terms_version, "privacy": s.privacy_version,
                "marketing": s.marketing_version, "ai_transfer": s.ai_transfer_version}
    for kind, agreed in consents.model_dump().items():
        if agreed:
            db.add(Consent(user_id=user.id, kind=kind, version=versions[kind]))


@router.post("/auth/signup", response_model=TokensOut, status_code=201)
def signup(body: SignupIn, db: Session = Depends(get_db)):
    _check_signup(body.birth_date, body.consents)
    user = User(email=body.email.lower(), password_hash=hash_password(body.password))
    db.add(user)
    try:
        db.flush()
    except IntegrityError:
        db.rollback()
        raise AppError(409, "EMAIL_TAKEN", "이미 가입된 이메일이에요.")
    _record_consents(db, user, body.consents)
    return _issue(db, user)


@router.post("/auth/social", response_model=TokensOut)
def social_login(body: SocialIn, response: Response, db: Session = Depends(get_db)):
    """카카오·구글 간편 로그인. 이미 연결된 회원이면 바로 로그인(200), 처음이면 가입(201).

    처음인데 생년월일·약관 동의가 없으면 404 SIGNUP_REQUIRED 를 돌려준다. 앱은 동의 화면을 보여 준 뒤
    같은 토큰과 함께 birth_date·consents 를 다시 보낸다."""
    ident = social.verify(body.provider, body.token)
    link = db.scalar(select(SocialAccount).where(SocialAccount.provider == ident.provider,
                                                 SocialAccount.subject == ident.subject))
    if link is not None:
        user = db.get(User, link.user_id)
        if user is None or user.status != "active":
            raise AppError(401, "INVALID_CREDENTIALS", "로그인할 수 없는 계정이에요.")
        return _issue(db, user)

    if body.birth_date is None or body.consents is None:
        raise AppError(404, "SIGNUP_REQUIRED", "처음 오셨네요. 약관 동의와 생년월일만 확인할게요.",
                       extra={"provider": ident.provider})
    _check_signup(body.birth_date, body.consents)
    email = ident.email.lower() if ident.email else None
    if email:
        taken = db.scalar(select(User).where(User.email == email))
        if taken is not None and taken.status == "active":
            raise AppError(409, "EMAIL_TAKEN", "이 이메일로 이미 가입된 계정이 있어요. 이메일과 비밀번호로 로그인해 주세요.")
        if taken is not None:
            email = None  # 탈퇴 처리 중인 옛 계정이 이메일을 쥐고 있으면 임시 주소로 가입한다
    # 이메일을 주지 않는 카카오 계정 등: 겹치지 않는 임시 주소(로그인에는 쓰지 않음). 비밀번호는 아무도 모르는 값
    user = User(email=email or f"{ident.provider}-{uuid.uuid4().hex[:16]}@social.invalid",
                password_hash=hash_password(secrets.token_urlsafe(32)))
    db.add(user)
    try:
        db.flush()
        db.add(SocialAccount(user_id=user.id, provider=ident.provider, subject=ident.subject))
        db.flush()
    except IntegrityError:
        db.rollback()
        raise AppError(409, "EMAIL_TAKEN", "이미 가입된 계정이에요. 다시 로그인해 주세요.")
    _record_consents(db, user, body.consents)
    response.status_code = 201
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
    # 간편 로그인 연결을 끊어, 같은 카카오·구글 계정으로 다시 가입할 수 있게 한다
    db.execute(delete(SocialAccount).where(SocialAccount.user_id == user.id))
    db.commit()
    return Response(status_code=204)

