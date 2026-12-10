"""보관함: 운세·궁합 결과를 저장하고 다시 본다 (설계서 '보관함').

저장할 때 서버가 결과를 직접 만들어 그때 모습(snapshot)을 그대로 보관한다.
그래서 나중에 운세 문장이나 규칙이 바뀌어도 저장한 결과는 그대로 보인다.
"""

from __future__ import annotations

import uuid

from fastapi import APIRouter, Depends, Response
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ...core.config import get_settings
from ...core.errors import AppError
from ...db import get_db
from ...models import Profile, SavedItem, User
from ...schemas import SavedBrief, SavedIn, SavedOut
from ...services import fortune
from ..deps import current_user
from . import compatibility as compat_api
from . import fortunes as fortune_api
from .profiles import _own

router = APIRouter(tags=["saved"])

PERIOD_TITLE = {"day": "오늘의 운세", "week": "주간 운세", "month": "월간 운세", "year": "연간 운세"}


def _period_label(period: str, key: str) -> str:
    if period == "day":
        y, m, d = key.split("-")
        return f"{y}년 {int(m)}월 {int(d)}일"
    if period == "week":
        y, w = key.split("-W")
        return f"{y}년 {int(w)}주차"
    if period == "month":
        y, m = key.split("-")
        return f"{y}년 {int(m)}월"
    return f"{key}년"


def _brief(row: SavedItem) -> SavedBrief:
    return SavedBrief(id=row.id, kind=row.kind, title=row.title, subtitle=row.subtitle, created_at=row.created_at)


def _own_saved(db: Session, user: User, saved_id: uuid.UUID) -> SavedItem:
    row = db.get(SavedItem, saved_id)
    if row is None or row.user_id != user.id:
        raise AppError(404, "SAVED_NOT_FOUND", "저장한 결과를 찾을 수 없어요.")
    return row


@router.post("/saved", response_model=SavedOut, status_code=201)
def save(body: SavedIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    count = db.scalar(select(func.count()).select_from(SavedItem).where(SavedItem.user_id == user.id))
    limit = get_settings().max_saved
    if count >= limit:
        raise AppError(409, "SAVED_LIMIT", f"보관함에는 {limit}개까지 저장할 수 있어요. 오래된 것을 지운 뒤 저장해 주세요.")

    if body.kind == "fortune":
        if body.profile_id is None or body.period is None:
            raise AppError(422, "INVALID_SAVE", "운세를 저장하려면 프로필과 기간이 필요해요.")
        p = _own(db, user, body.profile_id)
        f = fortune_api.build(db, p, body.period, body.fortune_date or fortune.today_kst())
        row = SavedItem(user_id=user.id, kind="fortune", profile_id=p.id,
                        title=f"{p.nickname} · {PERIOD_TITLE[f.period]}",
                        subtitle=_period_label(f.period, f.period_key),
                        snapshot=f.model_dump(mode="json") | {"nickname": p.nickname})
    else:
        if body.compatibility_id is None:
            raise AppError(422, "INVALID_SAVE", "궁합을 저장하려면 궁합 결과가 필요해요.")
        rep = compat_api.own_report(db, user, body.compatibility_id)
        a, b = db.get(Profile, rep.profile_id), db.get(Profile, rep.partner_profile_id)
        compat_api.refresh(db, rep, a, b)
        c = compat_api.out(rep, compat_api.lock_for(db, user, rep))  # 잠긴 자세한 항목은 보관하지 않는다
        row = SavedItem(user_id=user.id, kind="compat", profile_id=a.id, partner_profile_id=b.id,
                        title=f"{a.nickname} · {b.nickname} 궁합",
                        subtitle=f"{c.relation_label} · {c.score}점 {c.grade}",
                        snapshot=c.model_dump(mode="json"))
    db.add(row)
    db.commit()
    return SavedOut(**_brief(row).model_dump(), snapshot=row.snapshot)


@router.get("/saved", response_model=list[SavedBrief])
def list_saved(user: User = Depends(current_user), db: Session = Depends(get_db)):
    rows = db.scalars(select(SavedItem).where(SavedItem.user_id == user.id)
                      .order_by(SavedItem.created_at.desc())).all()
    return [_brief(r) for r in rows]


@router.get("/saved/{saved_id}", response_model=SavedOut)
def get_saved(saved_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    row = _own_saved(db, user, saved_id)
    return SavedOut(**_brief(row).model_dump(), snapshot=row.snapshot)


@router.delete("/saved/{saved_id}", status_code=204)
def delete_saved(saved_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    db.delete(_own_saved(db, user, saved_id))
    db.commit()
    return Response(status_code=204)
