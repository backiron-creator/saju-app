"""소원 빌기·부적 꾸미기 API. 규칙은 rules/wishes.json, 계산은 services/wishes.py.

- GET  /wishes/board: 지금 시즌, 고를 수 있는 부적·색·종류, 오늘·시즌 동안 모두가 빈 소원 수, 내 소원
- POST /wishes: 소원 빌기(유료 부적이면 포인트를 쓴다. 하루 daily_limit 개까지)
- POST /wishes/{id}/fulfilled: '이루어졌어요' 표시(다시 보내면 취소), DELETE /wishes/{id}
"""

from __future__ import annotations

import uuid
from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ...core.errors import AppError
from ...db import get_db
from ...models import Wish, User
from ...services import billing, fortune, wishes
from ..deps import current_user

router = APIRouter(tags=["wishes"])
KST = timezone(timedelta(hours=9))


class WishIn(BaseModel):
    category: str = Field(max_length=20)
    text: str = Field(max_length=200)
    design: str = Field(max_length=20)
    color: str = Field(max_length=10)


def _day_start_utc() -> datetime:
    t = fortune.today_kst()
    return datetime(t.year, t.month, t.day, tzinfo=KST).astimezone(timezone.utc)


def _out(w: Wish) -> dict:
    r = wishes.rules()
    des = next((x for x in r["designs"] if x["id"] == w.design), r["designs"][0])
    col = next((c for c in r["colors"] if c["id"] == w.color), r["colors"][0])
    cat = next((c for c in r["categories"] if c["id"] == w.category), r["categories"][-1])
    return {"id": str(w.id), "category": w.category, "category_label": cat["label"], "text": w.text,
            "design": w.design, "design_label": des["label"], "symbol": des["symbol"], "color": w.color,
            "color_hex": col["hex"], "season": w.season, "points": w.points, "blessing": wishes.blessing(w.category),
            "fulfilled": w.fulfilled_at is not None, "created_at": w.created_at.isoformat()}


def _mine(db: Session, user: User) -> list[Wish]:
    return list(db.scalars(select(Wish).where(Wish.user_id == user.id).order_by(Wish.created_at.desc()).limit(100)))


def _today_mine(db: Session, user: User) -> int:
    return db.scalar(select(func.count()).select_from(Wish).where(Wish.user_id == user.id,
                                                                  Wish.created_at >= _day_start_utc())) or 0


@router.get("/wishes/board")
def board(user: User = Depends(current_user), db: Session = Depends(get_db)):
    r = wishes.rules()
    s = wishes.season(fortune.today_kst())
    today_all = db.scalar(select(func.count()).select_from(Wish).where(Wish.created_at >= _day_start_utc())) or 0
    season_all = db.scalar(select(func.count()).select_from(Wish).where(Wish.season == s["id"])) or 0
    fulfilled_all = db.scalar(select(func.count()).select_from(Wish).where(Wish.fulfilled_at.is_not(None))) or 0
    billing.ensure_welcome(db, user)
    paid, bonus = billing.balance(db, user.id)
    mine = _mine(db, user)
    return {
        "season": s, "categories": [{"id": c["id"], "label": c["label"]} for c in r["categories"]],
        "designs": wishes.designs(s["id"]), "colors": r["colors"], "max_text": r["max_text"],
        "daily_limit": r["daily_limit"], "today_left": max(0, r["daily_limit"] - _today_mine(db, user)),
        "today_count": today_all, "season_count": season_all, "fulfilled_count": fulfilled_all,
        "balance": paid + bonus, "mine": [_out(w) for w in mine],
        "notice": "소원과 부적은 마음을 다지는 재미로 즐겨 주세요. 다른 사람에게는 내 소원 글이 보이지 않고, 몇 명이 빌었는지만 보여요.",
    }


@router.post("/wishes")
def make_wish(body: WishIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    r = wishes.rules()
    s = wishes.season(fortune.today_kst())
    cat, des, text = wishes.check(body.category, body.design, body.color, body.text, s["id"])
    if _today_mine(db, user) >= r["daily_limit"]:
        raise AppError(429, "WISH_LIMIT", f"소원은 하루에 {r['daily_limit']}개까지 빌 수 있어요. 내일 또 빌어 주세요.")
    w = Wish(id=uuid.uuid4(), user_id=user.id, category=cat["id"], text=text, design=des["id"], color=body.color,
             season=s["id"], points=des["price"])
    if des["price"] > 0:
        billing.ensure_welcome(db, user)
        billing.spend(db, user, des["price"], "wish", f"소원 부적 · {des['label']}", ref=f"wish:{w.id}")
    db.add(w)
    db.commit()
    paid, bonus = billing.balance(db, user.id)
    return _out(w) | {"balance": paid + bonus, "today_left": max(0, r["daily_limit"] - _today_mine(db, user))}


def _own_wish(db: Session, user: User, wish_id: uuid.UUID) -> Wish:
    w = db.get(Wish, wish_id)
    if w is None or w.user_id != user.id:
        raise AppError(404, "WISH_NOT_FOUND", "소원을 찾을 수 없어요.")
    return w


@router.post("/wishes/{wish_id}/fulfilled")
def toggle_fulfilled(wish_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    w = _own_wish(db, user, wish_id)
    w.fulfilled_at = None if w.fulfilled_at else datetime.now(timezone.utc)
    db.commit()
    return _out(w)


@router.delete("/wishes/{wish_id}", status_code=204)
def delete_wish(wish_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    w = _own_wish(db, user, wish_id)
    db.delete(w)
    db.commit()
