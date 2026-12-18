"""타고난 운명·액운 방지 API. 계산은 services/destiny.py, 문장은 검수·게시된 콘텐츠(destiny_*)."""

from __future__ import annotations

import uuid

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from ...core.security import decrypt_birth
from ...db import get_db
from ...models import User
from ...services import destiny, fortune, saju
from ..deps import current_user
from .profiles import _own
from .reading import attach

router = APIRouter(tags=["destiny"])
NOTICE = ("태어난 계절은 절기로 본 태어난 달, 탄생석은 양력 생월, 전생 이야기와 타고난 복은 일간, "
          "살풀이는 사주에 있는 신살로 골랐어요. 재미와 참고로 봐 주세요.")


@router.get("/profiles/{profile_id}/destiny")
def get_destiny(profile_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    p = _own(db, user, profile_id)
    natal = saju.current(db, p, decrypt_birth(p.birth_enc, p.id))
    r = destiny.compute(natal.result, str(p.id), fortune.today_kst())
    attach(db, r, f"{p.id}|destiny")
    return {"profile_id": str(p.id), **r, "notice": NOTICE, "disclaimer": fortune.DISCLAIMER}
