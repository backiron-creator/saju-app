"""꿈해몽: 운영자가 검수·게시한 콘텐츠(분류 dream, 키 dream:<분류>:<키워드>)를 찾아 준다.
키워드와 풀이에 검색어가 들어 있으면 나오고, 키워드에 들어 있는 것이 먼저 나온다."""

from __future__ import annotations

from fastapi import APIRouter, Depends, Query
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ...db import get_db
from ...models import Content
from ...schemas import DreamOut

router = APIRouter(tags=["dreams"])

CATEGORY = "dream"
CATEGORIES = ["동물", "사람", "자연", "물건", "행동", "장소"]
DISCLAIMER = "꿈풀이는 전해 오는 이야기를 바탕으로 한 참고용이에요."


def _published(db: Session) -> list[Content]:
    latest = (select(Content.key, func.max(Content.version).label("v"))
              .where(Content.category == CATEGORY, Content.status == "published").group_by(Content.key).subquery())
    return list(db.scalars(select(Content).join(latest, (Content.key == latest.c.key) & (Content.version == latest.c.v))
                           .where(Content.category == CATEGORY)))


@router.get("/dreams", response_model=DreamOut)
def search(q: str | None = Query(default=None, max_length=30), category: str | None = None,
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
    term = (q or "").strip().removesuffix("꿈").strip()
    if term:
        hit_kw = [i for i in items if term in i["keyword"]]
        hit_body = [i for i in items if term not in i["keyword"] and term in i["text"]]
        items = sorted(hit_kw, key=lambda i: (len(i["keyword"]), i["keyword"])) + hit_body
    else:
        order = {c: n for n, c in enumerate(CATEGORIES)}
        items.sort(key=lambda i: (order.get(i["category"], 99), i["keyword"]))
    return DreamOut(items=items[:100], categories=CATEGORIES, disclaimer=DISCLAIMER)
