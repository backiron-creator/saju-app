"""사주 자세한 풀이 API. 계산은 services/reading.py, 문장은 검수·게시된 콘텐츠(saju_*)."""

from __future__ import annotations

import uuid
from datetime import date

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from ...core.security import decrypt_birth
from ...db import get_db
from ...models import User
from ...schemas import ReadingOut
from ...services import fortune, lucky, reading, saju
from ..deps import current_user
from .billing import guard
from .profiles import _own

router = APIRouter(tags=["reading"])

TEXT_FIELDS = {"key": "text", "branch_key": "branch_text", "balanced_key": "balanced_text", "extra_key": "extra_text",
               "easy_key": "easy_text", "head_key": "head_text", "rel_key": "rel_text", "tip_key": "tip_text"}
NOTICE = ("자세한 풀이는 태어난 때의 여덟 글자를 흔히 쓰는 간법(억부 용신, 월지 격국, 대표 신살)으로 정해 둔 규칙에 따라 본 것이에요. "
          "유파에 따라 판단이 다를 수 있어요.")


def attach(db: Session, x, seed: str):
    """키가 있는 자리마다 검수·게시된 문장을 붙인다(없으면 null). 같은 키는 한 번만 찾는다."""
    cache: dict[str, str | None] = {}

    def text(k: str | None) -> str | None:
        if k is None:
            return None
        if k not in cache:
            cache[k] = fortune.pick_one(db, k, f"{seed}|{k}")
        return cache[k]

    def walk(v):
        if isinstance(v, dict):
            for k, t in TEXT_FIELDS.items():
                if k in v:
                    v[t] = text(v[k])
            for val in v.values():
                if isinstance(val, (dict, list)):
                    walk(val)
        elif isinstance(v, list):
            for i in v:
                walk(i)
    walk(x)
    return x


@router.get("/profiles/{profile_id}/saju/reading", response_model=ReadingOut)
def get_reading(profile_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    p = _own(db, user, profile_id)
    guard(db, user, "reading", p)
    natal = saju.current(db, p, decrypt_birth(p.birth_enc, p.id))
    today = fortune.today_kst()
    born = date.fromisoformat(natal.result["dates"]["solar"])
    r = reading.compute(natal.result, (today - born).days / 365.2425, today.year)
    attach(db, r, f"{p.id}|reading")
    return ReadingOut(profile_id=p.id, **r, notice=NOTICE, disclaimer=fortune.DISCLAIMER)


@router.get("/profiles/{profile_id}/calendar")
def get_calendar(profile_id: uuid.UUID, year: int = Query(ge=1901, le=2099), month: int = Query(ge=1, le=12),
                 user: User = Depends(current_user), db: Session = Depends(get_db)):
    """일진 달력: 그달 날마다 간지·음력·총운 점수. 무료."""
    p = _own(db, user, profile_id)
    natal = saju.current(db, p, decrypt_birth(p.birth_enc, p.id))
    return {"year": year, "month": month, "today": fortune.today_kst().isoformat(),
            "days": fortune.calendar(natal.result, year, month),
            "notice": "날짜를 누르면 그날의 운세를 자세히 볼 수 있어요. 점수는 그날 총운이에요."}


@router.get("/profiles/{profile_id}/lucky-week")
def get_lucky_week(profile_id: uuid.UUID, start: date | None = Query(default=None, description="첫날. 없으면 오늘"),
                   user: User = Depends(current_user), db: Session = Depends(get_db)):
    """이레치 행운 보고서: 오늘부터 7일, 요일마다 행운의 색·음식·코디·돈 관리·집·취미. 무료."""
    p = _own(db, user, profile_id)
    natal = saju.current(db, p, decrypt_birth(p.birth_enc, p.id))
    d = start or fortune.today_kst()
    return {"start": d.isoformat(), "days": lucky.week(natal.result, d, str(p.id)),
            "notice": "그날 사주에 가장 모자란 기운을 채우는 것들로 골랐어요. 돈 관리·집 항목은 생활 습관 팁이에요."}
