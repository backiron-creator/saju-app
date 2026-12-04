from __future__ import annotations

import uuid
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, Response
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ...core.config import get_settings
from ...core.errors import AppError
from ...core.security import decrypt_birth, encrypt_birth
from ...db import get_db
from ...models import Profile, User
from ...schemas import ProfileIn, ProfileOut, ProfilePatch, SajuOut
from ...services import saju
from ..deps import current_user

router = APIRouter(tags=["profiles"])

BIRTH_FIELDS = {  # 바뀌면 사주를 다시 계산하는 항목
    "calendar_type", "is_leap_month", "birth_date", "birth_time", "gender",
}


def _out(p: Profile, birth: dict, result: dict | None) -> ProfileOut:
    return ProfileOut(
        id=p.id, nickname=p.nickname, relation=p.relation, gender=p.gender,
        calendar_type=p.calendar_type, is_leap_month=p.is_leap_month,
        birth_date=birth["date"], birth_time=birth.get("time"), hour_unknown=p.hour_unknown,
        timezone=p.timezone, created_at=p.created_at, updated_at=p.updated_at,
        pillars=result["pillars"] if result else None,
    )


def _own(db: Session, user: User, profile_id: uuid.UUID) -> Profile:
    p = db.get(Profile, profile_id)
    if p is None or p.user_id != user.id:
        raise AppError(404, "PROFILE_NOT_FOUND", "프로필을 찾을 수 없어요.")
    return p


@router.get("/profiles", response_model=list[ProfileOut])
def list_profiles(user: User = Depends(current_user), db: Session = Depends(get_db)):
    rows = db.scalars(select(Profile).where(Profile.user_id == user.id).order_by(Profile.created_at)).all()
    out = []
    for p in rows:
        birth = decrypt_birth(p.birth_enc, p.id)
        out.append(_out(p, birth, saju.current(db, p, birth).result))
    return out


@router.post("/profiles", response_model=ProfileOut, status_code=201)
def create_profile(body: ProfileIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    s = get_settings()
    count = db.scalar(select(func.count()).select_from(Profile).where(Profile.user_id == user.id))
    if count >= s.max_profiles:
        raise AppError(409, "PROFILE_LIMIT", f"프로필은 최대 {s.max_profiles}개까지 등록할 수 있어요.")
    birth = {"date": body.birth_date, "time": body.birth_time}
    p = Profile(id=uuid.uuid4(), user_id=user.id, nickname=body.nickname, relation=body.relation,
                gender=body.gender, calendar_type=body.calendar_type, is_leap_month=body.is_leap_month,
                hour_unknown=body.birth_time is None, timezone="Asia/Seoul", birth_enc=b"")
    result, h = saju.compute(p, birth)  # 계산이 안 되는 입력이면 저장 전에 거절
    p.birth_enc = encrypt_birth(birth, p.id)
    db.add(p)
    db.flush()
    saju.store(db, p, result, h)
    db.commit()
    return _out(p, birth, result)


@router.patch("/profiles/{profile_id}", response_model=ProfileOut)
def update_profile(profile_id: uuid.UUID, body: ProfilePatch, user: User = Depends(current_user),
                   db: Session = Depends(get_db)):
    p = _own(db, user, profile_id)
    birth = decrypt_birth(p.birth_enc, p.id)
    changes = body.model_dump(exclude_unset=True)
    for k in ("nickname", "relation", "gender", "calendar_type", "is_leap_month"):
        if k in changes and changes[k] is not None:
            setattr(p, k, changes[k])
    if "birth_date" in changes and changes["birth_date"] is not None:
        birth["date"] = changes["birth_date"]
    if "birth_time" in changes:  # null 을 보내면 '시간 모름'
        birth["time"] = changes["birth_time"]
    p.hour_unknown = birth.get("time") is None
    result, h = saju.compute(p, birth)  # 계산이 안 되는 입력이면 저장 전에 거절
    if BIRTH_FIELDS & changes.keys():
        p.birth_enc = encrypt_birth(birth, p.id)
    saju.store(db, p, result, h)
    p.updated_at = datetime.now(timezone.utc)
    db.commit()
    return _out(p, birth, result)


@router.delete("/profiles/{profile_id}", status_code=204)
def delete_profile(profile_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    db.delete(_own(db, user, profile_id))
    db.commit()
    return Response(status_code=204)


@router.get("/profiles/{profile_id}/saju", response_model=SajuOut)
def get_saju(profile_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    p = _own(db, user, profile_id)
    r = saju.current(db, p, decrypt_birth(p.birth_enc, p.id))
    # 해석 문장(검수 콘텐츠)은 운세·콘텐츠 작업 때 붙인다
    return SajuOut(profile_id=p.id, calc_version=r.calc_version, data_version=r.data_version,
                   created_at=r.created_at, result=r.result)
