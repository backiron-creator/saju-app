"""운세 일기·적중 체크: 하루가 끝나면 '오늘 운세 맞았나요?'에 답하고 한 줄 남긴다. 쌓이면 달별 적중률과 기록이 된다.

- 답: yes(잘 맞았어요) | some(조금 맞았어요) | no(안 맞았어요). 그날 내 기분(good|soso|bad)과 메모(300자)는 고르지 않아도 된다.
- 오늘과 지난 30일 안의 날만 적을 수 있다(미래는 안 됨). 같은 날을 다시 보내면 고친다.
- 적중률 = (잘 맞았어요 + 조금 맞았어요 × 0.5) ÷ 적은 날 수.
"""

from __future__ import annotations

import uuid
from datetime import date, timedelta
from typing import Literal

from fastapi import APIRouter, Depends, Query
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.orm import Session

from ...core.errors import AppError
from ...db import get_db
from ...models import FortuneDiary, User
from ...services import fortune
from ..deps import current_user
from .fortunes import build
from .profiles import _own

router = APIRouter(tags=["diary"])

BACK_DAYS = 30
HIT_KO = {"yes": "잘 맞았어요", "some": "조금 맞았어요", "no": "안 맞았어요"}


class DiaryIn(BaseModel):
    hit: Literal["yes", "some", "no"]
    mood: Literal["good", "soso", "bad"] | None = None
    memo: str = Field(default="", max_length=300)


def _out(r: FortuneDiary) -> dict:
    return {"day": r.day.isoformat(), "hit": r.hit, "hit_ko": HIT_KO[r.hit], "mood": r.mood, "memo": r.memo,
            "score": r.score}


def _stats(rows: list[FortuneDiary]) -> dict:
    n = len(rows)
    c = {k: sum(1 for r in rows if r.hit == k) for k in HIT_KO}
    rate = round((c["yes"] + 0.5 * c["some"]) * 100 / n) if n else None
    if rate is None:
        comment = "하루가 끝나면 오늘 운세가 맞았는지 남겨 보세요. 쌓이면 나만의 운세 기록이 돼요."
    elif rate >= 70:
        comment = "운세와 하루가 꽤 잘 맞아떨어지고 있어요. 좋은 날은 마음껏 누려 보세요."
    elif rate >= 40:
        comment = "맞는 날도, 아닌 날도 있었어요. 운세는 참고로 두고 내 하루를 만들어 가요."
    else:
        comment = "운세보다 내 힘으로 하루를 만들어 가고 있어요. 그게 가장 좋은 운이에요."
    return {"count": n, **c, "hit_rate": rate, "comment": comment}


def _streak(db: Session, profile_id: uuid.UUID, today: date) -> int:
    days = set(db.scalars(select(FortuneDiary.day).where(FortuneDiary.profile_id == profile_id,
                                                         FortuneDiary.day > today - timedelta(days=400))))
    d = today if today in days else today - timedelta(days=1)
    n = 0
    while d in days:
        n += 1
        d -= timedelta(days=1)
    return n


@router.get("/profiles/{profile_id}/diary")
def get_diary(profile_id: uuid.UUID, month: str | None = Query(default=None, pattern=r"^\d{4}-\d{2}$"),
              user: User = Depends(current_user), db: Session = Depends(get_db)):
    p = _own(db, user, profile_id)
    today = fortune.today_kst()
    y, m = (int(x) for x in month.split("-")) if month else (today.year, today.month)
    if not 1 <= m <= 12:
        raise AppError(422, "BAD_MONTH", "달은 2026-12 처럼 보내 주세요.")
    start = date(y, m, 1)
    end = date(y + (m == 12), m % 12 + 1, 1)
    rows = list(db.scalars(select(FortuneDiary).where(FortuneDiary.profile_id == p.id, FortuneDiary.day >= start,
                                                      FortuneDiary.day < end).order_by(FortuneDiary.day.desc())))
    all_rows = list(db.scalars(select(FortuneDiary).where(FortuneDiary.profile_id == p.id)))
    today_row = next((r for r in all_rows if r.day == today), None)
    return {"profile_id": str(p.id), "month": f"{y}-{m:02d}", "today": today.isoformat(),
            "today_entry": _out(today_row) if today_row else None,
            "entries": [_out(r) for r in rows], "stats": _stats(rows), "all_stats": _stats(all_rows),
            "streak": _streak(db, p.id, today), "back_days": BACK_DAYS}


@router.put("/profiles/{profile_id}/diary/{day}")
def put_diary(profile_id: uuid.UUID, day: date, body: DiaryIn,
              user: User = Depends(current_user), db: Session = Depends(get_db)):
    p = _own(db, user, profile_id)
    today = fortune.today_kst()
    if day > today:
        raise AppError(422, "FUTURE_DAY", "아직 오지 않은 날은 적을 수 없어요.")
    if day < today - timedelta(days=BACK_DAYS):
        raise AppError(422, "TOO_OLD", f"운세 일기는 지난 {BACK_DAYS}일 안의 날만 적을 수 있어요.")
    row = db.scalar(select(FortuneDiary).where(FortuneDiary.profile_id == p.id, FortuneDiary.day == day))
    if row is None:
        score = build(db, p, "day", day).sections[0].score  # 총운
        row = FortuneDiary(user_id=user.id, profile_id=p.id, day=day, score=score, hit=body.hit)
        db.add(row)
    row.hit, row.mood, row.memo = body.hit, body.mood, body.memo.strip()
    db.commit()
    return _out(row) | {"streak": _streak(db, p.id, today)}


@router.delete("/profiles/{profile_id}/diary/{day}", status_code=204)
def delete_diary(profile_id: uuid.UUID, day: date, user: User = Depends(current_user),
                 db: Session = Depends(get_db)):
    p = _own(db, user, profile_id)
    row = db.scalar(select(FortuneDiary).where(FortuneDiary.profile_id == p.id, FortuneDiary.day == day))
    if row is not None:
        db.delete(row)
        db.commit()
