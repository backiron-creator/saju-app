"""중요한 날 고르기(택일) API. 계산은 services/taeil.py, 규칙은 rules/taeil.json. 유료 항목 taeil(사람·목적마다 한 번)."""

from __future__ import annotations

import uuid
from datetime import date as Date
from datetime import timedelta

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from ...core.errors import AppError
from ...core.security import decrypt_birth
from ...db import get_db
from ...models import User
from ...services import fortune, saju, taeil
from ..deps import current_user
from .billing import guard
from .profiles import _own

router = APIRouter(tags=["taeil"])

NOTICE = ("날마다 그날의 기운(일진)이 내 사주와 어떻게 어울리는지를 오늘의 운세와 같은 규칙으로 매겨 목적에 맞게 골랐어요. "
          "이사는 손 없는 날(음력 끝자리 9·0일)을 더 좋게 봐요. 실제 일정은 상황에 맞춰 정하고, 재미와 참고로 봐 주세요.")


@router.get("/taeil/purposes")
def get_purposes():
    return {"purposes": taeil.purposes(), "notice": NOTICE}


@router.get("/profiles/{profile_id}/taeil")
def get_taeil(profile_id: uuid.UUID, purpose: str = Query(..., max_length=20),
              start: Date | None = Query(default=None, description="찾기 시작할 날. 없으면 내일"),
              days: int | None = Query(default=None, ge=7),
              user: User = Depends(current_user), db: Session = Depends(get_db)):
    r = taeil.rules()
    if purpose not in r["purposes"]:
        raise AppError(422, "BAD_PURPOSE", "무엇을 위한 날인지 골라 주세요.")
    n = min(days or r["default_days"], r["max_days"])
    today = fortune.today_kst()
    s = start or today + timedelta(days=1)
    if s < today:
        raise AppError(422, "PAST_START", "지난 날은 고를 수 없어요. 오늘 이후로 골라 주세요.")
    if s > today + timedelta(days=730):
        raise AppError(422, "TOO_FAR", "2년 안의 날만 고를 수 있어요.")
    p = _own(db, user, profile_id)
    guard(db, user, "taeil", p, purpose=purpose)
    natal = saju.current(db, p, decrypt_birth(p.birth_enc, p.id))
    out = taeil.compute(natal.result, purpose, s, n)
    return {"profile_id": str(p.id), "nickname": p.nickname, **out, "notice": NOTICE,
            "disclaimer": fortune.DISCLAIMER}
