"""라이프·마음쉼터·성향분석: 바이오리듬, 고민 구슬, 취업운·능력 평가. 계산은 services/life.py."""

from __future__ import annotations

import uuid
from datetime import date as Date

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from ...core.security import decrypt_birth
from ...db import get_db
from ...models import User
from ...services import fortune, life, missions, saju
from ..deps import current_user
from .profiles import _own

router = APIRouter(tags=["life"])


@router.get("/profiles/{profile_id}/biorhythm")
def get_biorhythm(profile_id: uuid.UUID, date: Date | None = Query(default=None),
                  user: User = Depends(current_user), db: Session = Depends(get_db)):
    p = _own(db, user, profile_id)
    natal = saju.current(db, p, decrypt_birth(p.birth_enc, p.id))
    birth = Date.fromisoformat(natal.result["dates"]["solar"])
    return {**life.biorhythm(birth, date or fortune.today_kst()),
            "notice": "바이오리듬은 태어난 날부터의 날수로 그린 주기예요. 재미와 참고로 봐 주세요."}


@router.get("/worry-ball")
def get_worry_ball(q: str = Query(min_length=1, max_length=200)):
    return life.worry_ball(q, missions.now_kst())


@router.get("/profiles/{profile_id}/career")
def get_career(profile_id: uuid.UUID, year: int | None = Query(default=None, ge=1901, le=2099),
               user: User = Depends(current_user), db: Session = Depends(get_db)):
    p = _own(db, user, profile_id)
    natal = saju.current(db, p, decrypt_birth(p.birth_enc, p.id))
    return {"profile_id": str(p.id), **life.career(natal.result, year or fortune.today_kst().year),
            "disclaimer": fortune.DISCLAIMER}
