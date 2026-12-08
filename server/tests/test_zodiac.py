import csv
from datetime import date, datetime, timezone
from pathlib import Path

from sqlalchemy.orm import Session

from app.models import Content
from app.services import zodiac
from tests.test_fortune_drafts import BANNED

CSV = Path(__file__).resolve().parents[1] / "content" / "zodiac_drafts.csv"


def test_moon_longitude_matches_meeus_example():
    # Meeus 47.a: 1992-04-12 0h TD → 133.162655°
    assert abs(zodiac.moon_longitude(datetime(1992, 4, 12, 0, tzinfo=timezone.utc)) - 133.1627) < 0.5


def test_sign_of_birthday():
    assert zodiac.SIGNS[zodiac.sign_of(date(1990, 5, 15))][1] == "황소자리"
    assert zodiac.SIGNS[zodiac.sign_of(date(1990, 1, 5))][1] == "염소자리"
    assert zodiac.SIGNS[zodiac.sign_of(date(1990, 12, 25))][1] == "염소자리"
    assert zodiac.SIGNS[zodiac.sign_of(date(1990, 3, 20))][1] == "물고기자리"
    assert zodiac.SIGNS[zodiac.sign_of(date(1990, 3, 21))][1] == "양자리"


def test_tti_grades():
    # 정사일: 사-신 육합(+형·파) → 보통, 사-유·사-축 삼합 → 좋음, 사-해 충 → 조심
    t = zodiac.today(date(2026, 12, 9))
    assert t["day_ganzhi"] == "정사"
    g = {x["animal"]: x["grade"] for x in t["tti"]}
    assert g["원숭이"] == "중" and g["닭"] == "상" and g["소"] == "상" and g["돼지"] == "하" and g["호랑이"] == "하"


def test_star_grades_follow_moon_sign():
    t = zodiac.today(date(2026, 12, 9))
    same = next(s for s in t["stars"] if s["name"] == t["moon_sign"])
    assert same["grade"] == "상"
    assert len(t["stars"]) == 12 and {s["grade"] for s in t["stars"]} <= {"상", "중", "하"}


def test_drafts_cover_every_key():
    rows = list(csv.DictReader(open(CSV, encoding="utf-8")))
    exp = {f"tti:{a}:{g}:1" for a in zodiac.ANIMALS for g in "상중하"}
    exp |= {f"star:{s[0]}:{g}:1" for s in zodiac.SIGNS for g in "상중하"}
    assert {r["key"] for r in rows} == exp and len(rows) == 72
    assert len({r["body"] for r in rows}) == 72
    for r in rows:
        assert 10 <= len(r["body"]) <= 120 and not any(w in r["body"] for w in BANNED), r["key"]


def test_api_is_public_and_uses_published_text(client, engine):
    t = zodiac.today(date(2026, 12, 9))
    with Session(engine) as s:
        s.add(Content(category="fortune", key=t["tti"][0]["content_key"] + ":1", body="쥐 문장", status="published",
                      version=1))
        s.commit()
    r = client.get("/api/v1/zodiac?date=2026-12-09")
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["tti"][0]["text"] == "쥐 문장" and j["tti"][1]["text"] is None
    assert len(j["stars"]) == 12 and j["moon_sign"] == t["moon_sign"]
    assert client.get("/api/v1/zodiac").status_code == 200
