"""평생운세 API. 계산은 services/lifetime.py, 문장은 검수·게시된 콘텐츠(lifetime_*)."""

from __future__ import annotations

import uuid
from datetime import date

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from ...core.security import decrypt_birth
from ...db import get_db
from ...models import User
from ...schemas import LifetimeOut
from ...services import fortune, lifetime, saju
from ..deps import current_user
from .billing import guard
from .profiles import _own

router = APIRouter(tags=["lifetime"])

FIELDS = [("personality", "타고난 성향"), ("wealth", "재물"), ("love", "애정"), ("career", "직장·사업"),
          ("health", "건강")]
NOTICE = ("평생운세는 태어난 때의 여덟 글자(원국)와 10년마다 바뀌는 큰 흐름(대운)을 정해 둔 규칙으로 본 것이에요. "
          "대운 나이는 만 나이 기준이에요.")


@router.get("/profiles/{profile_id}/lifetime", response_model=LifetimeOut)
def get_lifetime(profile_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    p = _own(db, user, profile_id)
    guard(db, user, "lifetime", p)
    birth = decrypt_birth(p.birth_enc, p.id)
    natal = saju.current(db, p, birth)
    today = fortune.today_kst()
    born = date.fromisoformat(natal.result["dates"]["solar"])
    age_exact = (today - born).days / 365.2425
    lt = lifetime.compute(natal.result, age_exact)
    seed = f"{p.id}|lifetime"
    return LifetimeOut(
        profile_id=p.id,
        day_master=natal.result["day_master"]["stem"],
        sections=[{"field": f, "label": label, "content_key": lt["keys"][f],
                   "text": fortune.pick_one(db, lt["keys"][f], f"{seed}|{f}") if lt["keys"][f] else None}
                  for f, label in FIELDS],
        elements=[e | {"text": fortune.pick_one(db, e["key"], f"{seed}|{e['key']}")} for e in lt["elements"]],
        daeun=[d | {"text": fortune.pick_one(db, d["key"], f"{seed}|d{d['order']}")} for d in lt["daeun"]],
        peak=lt["peak"], age=int(age_exact), notice=NOTICE, disclaimer=fortune.DISCLAIMER,
    )
