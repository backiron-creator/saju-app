"""신년운세 깊게 보기 API. 계산은 services/newyear.py, 문장은 검수·게시된 콘텐츠(newyear_*·yearly_month)."""

from __future__ import annotations

import uuid

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from ...core.security import decrypt_birth
from ...db import get_db
from ...models import User
from ...schemas import NewYearOut
from ...services import fortune, newyear, saju
from ..deps import current_user
from .billing import guard
from .profiles import _own
from .reading import attach

router = APIRouter(tags=["newyear"])

NOTICE = ("올해 기운(세운)과 내 사주의 합·충, 12신살·12운성·귀인을 흔히 쓰는 간법으로 정해 둔 규칙에 따라 본 것이에요. "
          "점수는 다른 운세와 같은 규칙이고, 달은 그달 15일 무렵의 기운으로 봐요.")


@router.get("/profiles/{profile_id}/newyear", response_model=NewYearOut)
def get_newyear(profile_id: uuid.UUID, year: int | None = Query(default=None, ge=1901, le=2099),
                user: User = Depends(current_user), db: Session = Depends(get_db)):
    p = _own(db, user, profile_id)
    guard(db, user, "newyear", p, year=year)
    natal = saju.current(db, p, decrypt_birth(p.birth_enc, p.id))
    y = year or fortune.today_kst().year
    r = newyear.compute(natal.result, y)
    seed = f"{p.id}|newyear|{y}"
    months = r.pop("months")
    attach(db, r, seed)
    for m in months:
        attach(db, m, f"{seed}|m{m['month']}")  # 달마다 다른 씨앗: 같은 키라도 달마다 다른 문장
        m["text"] = fortune.pick_one(db, m["content_key"], f"{p.id}|year|{y}|m{m['month']}")
        m["sal12_text"] = fortune.pick_one(db, m["sal12_key"], f"{seed}|m{m['month']}|sal")
    r["months"] = months
    if r["relations_none_key"]:
        r["relations_none_text"] = fortune.pick_one(db, r["relations_none_key"], seed)
    return NewYearOut(profile_id=p.id, **r, notice=NOTICE, disclaimer=fortune.DISCLAIMER)
