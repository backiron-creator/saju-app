"""MBTI × 사주 × 타로 함께 보기 API. 계산은 services/mbti.py, 문장은 검수·게시된 콘텐츠(mbti_*)."""

from __future__ import annotations

import uuid

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from ...core.errors import AppError
from ...core.security import decrypt_birth
from ...db import get_db
from ...models import User
from ...schemas import MbtiOut
from ...services import fortune, mbti, saju
from ..deps import current_user
from .profiles import _own

router = APIRouter(tags=["mbti"])

NOTICE = ("사주로 본 MBTI 는 여덟 글자의 십성·오행·음양을 이 앱이 정한 규칙으로 네 갈래에 나눠 본 것이에요. "
          "MBTI 와 사주, 타로를 잇는 정해진 이론은 없어서, 나를 돌아보는 재미로 봐 주세요.")


@router.get("/profiles/{profile_id}/mbti", response_model=MbtiOut)
def get_mbti(profile_id: uuid.UUID, type: str | None = Query(default=None, description="내 MBTI(예: INFP). 없으면 사주로 본 MBTI"),
             user: User = Depends(current_user), db: Session = Depends(get_db)):
    try:
        t = mbti.normalize(type)
    except ValueError:
        raise AppError(422, "INVALID_MBTI", "MBTI 는 INFP 처럼 네 글자로 골라 주세요.")
    p = _own(db, user, profile_id)
    natal = saju.current(db, p, decrypt_birth(p.birth_enc, p.id))
    d = fortune.today_kst().isoformat()
    r = mbti.compute(natal.result, t, mbti.today_card(str(user.id), d))
    seed = f"{p.id}|mbti"

    def text(k: str) -> str | None:
        return fortune.pick_one(db, k, f"{seed}|{k}")

    r["type_text"] = text(r["type_key"])
    for x in r["axes"]:
        x["text"] = text(x["key"])
    r["day_master"]["text"] = text(r["day_master"]["key"])
    r["tarot"]["text"] = fortune.pick_one(db, r["tarot"]["content_key"], f"tarot|{user.id}|{d}")
    r["tarot"]["advice"] = text(r["tarot"]["advice_key"])
    r["summary"] = text(r["summary_key"])
    return MbtiOut(profile_id=p.id, date=d, **r, notice=NOTICE, disclaimer=fortune.DISCLAIMER)
