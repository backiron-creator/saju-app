"""타로 API: 오늘의 카드(하루 한 장 고정), 세 장 뽑기(과거·현재·미래)."""

from __future__ import annotations

from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from ...db import get_db
from ...models import User
from ...schemas import TarotOut
from ...services import fortune, tarot
from ..deps import current_user

router = APIRouter(tags=["tarot"])

NOTICE = "카드 그림과 풀이는 이 앱이 새로 만든 것이에요. 타로는 생각을 정리하는 재미로 봐 주세요."


def _with_text(db: Session, c: dict, seed: str) -> dict:
    return c | {"text": fortune.pick_one(db, c["content_key"], seed)}


@router.get("/tarot/today", response_model=TarotOut)
def today(user: User = Depends(current_user), db: Session = Depends(get_db)):
    d = fortune.today_kst().isoformat()
    c = tarot.daily(str(user.id), d)
    return TarotOut(kind="today", date=d, cards=[_with_text(db, c, f"tarot|{user.id}|{d}")], notice=NOTICE,
                    disclaimer=fortune.DISCLAIMER)


@router.post("/tarot/draw", response_model=TarotOut)
def draw(user: User = Depends(current_user), db: Session = Depends(get_db)):
    d = fortune.today_kst().isoformat()
    cards = [_with_text(db, c, f"tarot|draw|{c['code']}") for c in tarot.draw_three()]
    return TarotOut(kind="three", date=d, cards=cards, notice=NOTICE, disclaimer=fortune.DISCLAIMER)
