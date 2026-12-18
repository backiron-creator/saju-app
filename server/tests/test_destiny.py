"""타고난 운명·액운 방지(services/destiny.py, GET /profiles/{id}/destiny)와 문장 초안."""

import csv
import random
from datetime import date
from pathlib import Path

from sqlalchemy.orm import sessionmaker

from app.models import Content
from app.services import destiny
from saju_engine import BirthInput, calculate

CSV = Path(__file__).resolve().parents[1] / "content" / "destiny_drafts.csv"
BASE = {"nickname": "나", "gender": "male", "calendar_type": "solar", "birth_date": "1990-05-15", "birth_time": "14:30"}


def test_compute_known_case():
    r = destiny.compute(calculate(BirthInput(1990, 5, 15, 14, 30, gender="male")), "p1", date(2026, 12, 18))
    assert r["season"]["key"] == "destiny_season:사" and r["stone"]["name"] == "에메랄드"
    assert r["past"]["key"] == "destiny_past:경" and r["bok"]["guin"] == ["소", "양"]
    n = r["numbers"]["numbers"]
    assert len(set(n)) == 6 and n == sorted(n) and all(1 <= x <= 45 for x in n)
    assert r["numbers"] == destiny.compute(calculate(BirthInput(1990, 5, 15, 14, 30, gender="male")), "p1",
                                           date(2026, 12, 20))["numbers"]  # 같은 주


def test_every_key_has_text():
    with CSV.open(encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    have = {r["key"].rsplit(":", 1)[0] for r in rows}
    assert len(rows) == 61 and len({r["body"] for r in rows}) == 61
    random.seed(3)
    for _ in range(80):
        res = calculate(BirthInput(random.randint(1950, 2005), random.randint(1, 12), random.randint(1, 28),
                                   random.randint(0, 23), 0, gender="female"))
        r = destiny.compute(res, "x", date(2026, 12, 18))
        keys = [r["season"]["key"], r["stone"]["key"], r["past"]["key"], r["bok"]["key"]] + [s["key"] for s in r["salpuri"]]
        assert set(keys) <= have, set(keys) - have


def test_api(client, auth, engine):
    pid = client.post("/api/v1/profiles", headers=auth, json=BASE).json()["id"]
    with sessionmaker(engine)() as s:
        s.add(Content(category="fortune", key="destiny_stone:5:1", body="에메랄드 풀이", status="published", version=1))
        s.commit()
    j = client.get(f"/api/v1/profiles/{pid}/destiny", headers=auth).json()
    assert j["stone"]["text"] == "에메랄드 풀이" and j["season"]["text"] is None and len(j["numbers"]["numbers"]) == 6
