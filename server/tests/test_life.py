"""바이오리듬·고민 구슬·취업운(services/life.py)."""

from datetime import date, datetime

from app.services import life, missions
from saju_engine import BirthInput, calculate

A = "/api/v1"
BASE = {"nickname": "나", "gender": "male", "calendar_type": "solar",
        "birth_date": "1990-05-15", "birth_time": "14:30", "relation": "self"}


def test_biorhythm_cycles():
    b = life.biorhythm(date(1990, 5, 15), date(1990, 5, 15))
    assert [t["value"] for t in b["today"]] == [0, 0, 0]  # 태어난 날은 모두 0
    b = life.biorhythm(date(2000, 1, 1), date(2000, 1, 1) + (date(2000, 1, 7) - date(2000, 1, 1)))
    phys = b["today"][0]
    assert phys["value"] == round(100 * __import__("math").sin(2 * __import__("math").pi * 6 / 23))
    assert phys["state"] == "높음" and len(b["series"]) == 31
    assert all(-100 <= s["physical"] <= 100 for s in b["series"])


def test_worry_ball_same_minute_same_answer():
    t = datetime(2026, 12, 18, 9, 30, tzinfo=missions.KST)
    a = life.worry_ball("이직할까요?", t)
    assert a["answer"] in life.WORRY_ANSWERS and life.worry_ball(" 이직할까요? ", t)["answer"] == a["answer"]


def test_career_known_case():
    c = life.career(calculate(BirthInput(1990, 5, 15, 14, 30, gender="male")), 2027)
    assert [a["name"] for a in c["abilities"]] == ["추진력", "표현력", "현실 감각", "책임감", "학습력"]
    assert all(60 <= a["score"] <= 99 for a in c["abilities"])
    assert c["year"]["ten_god"] == "정관" and c["year"]["text"]  # 2027 정미년, 경금 일간 → 정화 정관
    assert len(c["jobs"]["examples"]) == 6


def test_life_api(client, auth):
    pid = client.post(f"{A}/profiles", json=BASE, headers=auth).json()["id"]
    r = client.get(f"{A}/profiles/{pid}/biorhythm?date=2026-12-18", headers=auth).json()
    assert r["days_lived"] == (date(2026, 12, 18) - date(1990, 5, 15)).days and r["headline"]
    assert client.get(f"{A}/profiles/{pid}/career?year=2027", headers=auth).json()["year"]["year"] == 2027
    assert client.get(f"{A}/worry-ball?q=괜찮을까").json()["answer"]
    assert client.get(f"{A}/worry-ball?q=").status_code == 422
