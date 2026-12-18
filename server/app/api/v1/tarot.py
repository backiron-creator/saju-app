"""타로 API: 오늘의 카드(하루 한 장 고정), 뽑기(스프레드·주제 고르기), 스프레드 목록, 카드 사전.

켈틱 크로스(열 장)는 유료 항목 tarot_deep: 하루 단위로 열면 그날은 몇 번이든 다시 뽑을 수 있다
(잠금 범위 = 한국 날짜). 유료 잠금이 꺼져 있으면(off) 누구나 무료.
"""

from __future__ import annotations

from fastapi import APIRouter, Body, Depends
from sqlalchemy.orm import Session

from ...core.errors import AppError
from ...db import get_db
from ...models import User
from ...schemas import TarotCardsOut, TarotDrawIn, TarotOut, TarotSpreadsOut
from ...services import billing, fortune, tarot
from ..deps import current_user

router = APIRouter(tags=["tarot"])

NOTICE = "카드 그림과 풀이는 이 앱이 새로 만든 것이에요. 타로는 생각을 정리하는 재미로 봐 주세요."
DEEP = "tarot_deep"


def _with_text(db: Session, c: dict, seed: str) -> dict:
    tk = c.get("topic_key")
    return c | {"text": fortune.pick_one(db, c["content_key"], seed),
                "topic_text": fortune.pick_one(db, tk, seed) if tk else None}


def deep_label(db: Session, day: str) -> str:
    return f"{day} · {billing.config(db)['items'][DEEP]['label']}"


@router.get("/tarot/today", response_model=TarotOut)
def today(user: User = Depends(current_user), db: Session = Depends(get_db)):
    d = fortune.today_kst().isoformat()
    c = tarot.daily(str(user.id), d)
    return TarotOut(kind="today", date=d, cards=[_with_text(db, c, f"tarot|{user.id}|{d}")], notice=NOTICE,
                    disclaimer=fortune.DISCLAIMER)


@router.get("/tarot/spreads", response_model=TarotSpreadsOut)
def spreads(user: User = Depends(current_user), db: Session = Depends(get_db)):
    """뽑기 종류와 주제. price 는 유료 잠금이 켜진 사람에게만 0보다 크고, unlocked 면 오늘은 이미 열었음."""
    d = fortune.today_kst().isoformat()
    on = billing.paywall_on(db, user)
    price = billing.config(db)["items"][DEEP]["price"]
    items = []
    for code, s in tarot.SPREADS.items():
        if s.get("hidden"):
            continue
        paid = s.get("item") == DEEP
        items.append({"code": code, "label": s["label"], "short": s["short"], "desc": s["desc"],
                      "count": len(s["positions"]), "positions": [p[1] for p in s["positions"]],
                      "price": price if paid and on else 0,
                      "unlocked": (not paid) or (not on) or billing.is_unlocked(db, user, DEEP, d)})
    return TarotSpreadsOut(spreads=items, topics=[{"code": k, "label": v} for k, v in tarot.TOPICS.items()])


@router.post("/tarot/draw", response_model=TarotOut)
def draw(body: TarotDrawIn | None = Body(default=None), user: User = Depends(current_user),
         db: Session = Depends(get_db)):
    """본문 없이 부르면 예전처럼 세 장(과거·현재·미래), 종합."""
    body = body or TarotDrawIn()
    d = fortune.today_kst().isoformat()
    theme = None
    if body.theme:
        theme = tarot.THEME_BY_CODE.get(body.theme)
        if theme is None:
            raise AppError(404, "NO_THEME", "없는 주제예요.")
        body = TarotDrawIn(spread="three", topic=theme["topic"], question=theme["title"])
        spread = theme["spread"]
    else:
        spread = body.spread
    if spread == "celtic" and billing.paywall_on(db, user):
        billing.require(db, user, DEEP, d, deep_label(db, d), {"date": d})
    cards = [_with_text(db, c, f"tarot|draw|{body.topic}|{c['code']}|{c['position']}")
             for c in tarot.draw(spread, body.topic)]
    extra = {"answer": tarot.yes_no(cards[0])} if spread == "yesno" else {}
    return TarotOut(kind=f"theme:{theme['code']}" if theme else spread, date=d, topic=body.topic,
                    topic_label=tarot.TOPICS[body.topic], spread_label=tarot.SPREADS[spread]["label"], question=(body.question or "").strip() or None,
                    cards=cards, summary=tarot.summary(cards, body.topic), notice=NOTICE,
                    disclaimer=fortune.DISCLAIMER, **extra)


@router.get("/tarot/month", response_model=TarotOut)
def month(user: User = Depends(current_user), db: Session = Depends(get_db)):
    """이달의 타로: 한 달 동안 같은 세 장(이달 초·중순·말)."""
    t = fortune.today_kst()
    m = f"{t.year}-{t.month:02d}"
    cards = [_with_text(db, c, f"tarot|month|{user.id}|{m}|{c['position']}") for c in tarot.monthly(str(user.id), m)]
    return TarotOut(kind="month", date=t.isoformat(), spread_label=f"{t.month}월의 타로", cards=cards,
                    summary=tarot.summary(cards, "general"), notice=NOTICE, disclaimer=fortune.DISCLAIMER)


@router.get("/tarot/themes")
def themes():
    """2027 주제별 타로 목록(공개). 뽑기는 POST /tarot/draw {"theme": code}."""
    return {"year": 2027, "themes": [
        t | {"count": len(tarot.SPREADS[t["spread"]]["positions"]), "spread_label": tarot.SPREADS[t["spread"]]["label"]}
        for t in tarot.THEMES]}


@router.get("/tarot/cards", response_model=TarotCardsOut)
def cards(db: Session = Depends(get_db)):
    """카드 사전: 78장의 키워드·상징과 정·역방향 기본 풀이(공개)."""
    items = []
    for c in tarot.cards_dictionary():
        code = c["code"]
        items.append(c | {"text_up": fortune.pick_one(db, f"tarot:{code}:up", f"dict|{code}"),
                          "text_rev": fortune.pick_one(db, f"tarot:{code}:rev", f"dict|{code}")})
    return TarotCardsOut(cards=items, notice=NOTICE)
