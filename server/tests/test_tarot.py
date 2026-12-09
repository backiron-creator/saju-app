import csv
import random
from pathlib import Path

from sqlalchemy.orm import Session

from app.models import Content
from app.services import tarot
from tests.test_fortune_drafts import BANNED

CSV = Path(__file__).resolve().parents[1] / "content" / "tarot_drafts.csv"


def test_deck():
    assert len(tarot.DECK) == 78 and len({c["code"] for c in tarot.DECK}) == 78
    assert sum(c["arcana"] == "major" for c in tarot.DECK) == 22
    assert tarot.DECK[0]["name"] == "바보" and tarot.DECK[-1]["name"] == "펜타클 왕"


def test_daily_is_fixed_per_user_and_day():
    a = tarot.daily("u1", "2026-12-09")
    assert a == tarot.daily("u1", "2026-12-09")
    days = {tarot.daily("u1", f"2026-12-{d:02d}")["code"] for d in range(1, 29)}
    assert len(days) > 10


def test_three_cards_are_distinct_with_positions():
    cards = tarot.draw_three(random.Random(1))
    assert [c["position_label"] for c in cards] == ["과거", "현재", "미래"]
    assert len({c["code"] for c in cards}) == 3
    for c in cards:
        assert c["content_key"] == f"tarot:{c['code']}:{'rev' if c['reversed'] else 'up'}"


def test_reversed_rate():
    rng = random.Random(7)
    rev = sum(c["reversed"] for _ in range(1000) for c in tarot.draw_three(rng))
    assert 750 < rev < 1050  # 3000장 중 약 30%


def test_drafts_cover_every_card_and_side():
    rows = list(csv.DictReader(open(CSV, encoding="utf-8")))
    exp = {f"tarot:{c['code']}:{s}:1" for c in tarot.DECK for s in ("up", "rev")}
    assert {r["key"] for r in rows} == exp and len(rows) == 156
    assert len({r["body"] for r in rows}) == 156
    for r in rows:
        assert 10 <= len(r["body"]) <= 120 and not any(w in r["body"] for w in BANNED), r["key"]


def test_api(client, auth, engine):
    with Session(engine) as s:
        for c in tarot.DECK:
            s.add(Content(category="fortune", key=f"tarot:{c['code']}:up:1", body=c["name"] + " 정", status="published",
                          version=1))
        s.commit()
    t1 = client.get("/api/v1/tarot/today", headers=auth).json()
    t2 = client.get("/api/v1/tarot/today", headers=auth).json()
    assert t1 == t2 and t1["kind"] == "today" and len(t1["cards"]) == 1
    c = t1["cards"][0]
    assert c["text"] == (None if c["reversed"] else c["name"] + " 정")
    three = client.post("/api/v1/tarot/draw", headers=auth).json()
    assert three["kind"] == "three" and len(three["cards"]) == 3
    assert "새로 만든" in three["notice"]
    assert client.get("/api/v1/tarot/today").status_code == 401
