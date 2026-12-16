"""꿈해몽: 운영자가 검수·게시한 콘텐츠(분류 dream, 키 dream:<분류>:<키워드>)를 찾아 준다.
검색어는 낱말 하나도, "어제 앞산에 불이 난 꿈" 같은 문장도 된다(services/dream_search.py)."""

from __future__ import annotations

from fastapi import APIRouter, Depends, Query
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ...db import get_db
from ...models import Content
from ...schemas import DreamOut
from ...services.dream_search import search as sentence_search

router = APIRouter(tags=["dreams"])

CATEGORY = "dream"
CATEGORIES = ["동물", "사람", "자연", "물건", "행동", "장소"]
DISCLAIMER = "꿈풀이는 전해 오는 이야기를 바탕으로 한 참고용이에요."
LIMIT = 100


def _published(db: Session) -> list[Content]:
    latest = (select(Content.key, func.max(Content.version).label("v"))
              .where(Content.category == CATEGORY, Content.status == "published").group_by(Content.key).subquery())
    return list(db.scalars(select(Content).join(latest, (Content.key == latest.c.key) & (Content.version == latest.c.v))
                           .where(Content.category == CATEGORY)))


@router.get("/dreams", response_model=DreamOut)
def search(q: str | None = Query(default=None, max_length=100), category: str | None = None,
           db: Session = Depends(get_db)):
    items = []
    for c in _published(db):
        parts = c.key.split(":", 2)
        if len(parts) != 3:
            continue
        _, cat, kw = parts
        items.append({"keyword": kw, "category": cat, "text": c.body})
    if category:
        items = [i for i in items if i["category"] == category]
    term = (q or "").strip()
    if not term:
        order = {c: n for n, c in enumerate(CATEGORIES)}
        items.sort(key=lambda i: (order.get(i["category"], 99), i["keyword"]))
        return DreamOut(items=items[:LIMIT], categories=CATEGORIES, disclaimer=DISCLAIMER)

    by_kw = {i["keyword"]: i for i in items}
    hits, words = sentence_search(term, list(by_kw), {k: i["text"] for k, i in by_kw.items()})
    out = []
    for h in hits[:LIMIT]:
        it = dict(by_kw[h.keyword])
        it["match"] = h.kind  # direct(문장 속 낱말) | related(함께 보면 좋은 꿈) | text(풀이에 그 말이 나옴)
        it["matched"] = h.matched
        out.append(it)
    return DreamOut(items=out, categories=CATEGORIES, disclaimer=DISCLAIMER, words=words)
