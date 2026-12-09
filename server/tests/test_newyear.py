"""신년운세 깊게 보기(services/newyear.py, GET /profiles/{id}/newyear)와 문장 초안 검사."""

import csv
from pathlib import Path

from sqlalchemy.orm import sessionmaker

from app.models import Content
from app.services import newyear
from saju_engine import BirthInput, calculate

CSV = Path(__file__).resolve().parents[1] / "content" / "newyear_deep_drafts.csv"
BASE = {"nickname": "나", "gender": "male", "calendar_type": "solar",
        "birth_date": "1966-11-05", "birth_time": "12:00", "relation": "self"}


def _rows():
    with CSV.open(encoding="utf-8") as f:
        return list(csv.DictReader(f))


def test_known_case():
    # 병오 무술 무진 무오, 2027 정미년
    r = newyear.compute(calculate(BirthInput(1966, 11, 5, 12, 0, gender="male")), 2027)
    assert r["ganzhi"] == "정미" and r["ten_god"] == "정인"
    assert r["sal12"]["name"] == "반안살"  # 연지 오(인오술) 기준 미
    assert r["stage12"]["name"] == "쇠"  # 무토: 장생 인 → 미는 쇠
    assert [g["name"] for g in r["guin"]] == ["천을귀인"]  # 무 일간 천을귀인 축·미
    rel = {x["relation"]: x["with"] for x in r["relations"]}
    assert rel == {"육합": ["year", "hour"], "형": ["month"], "파": ["month"]}
    assert r["months"][0]["sal12"] == "천살" and len(r["months"][0]["fields"]) == 4
    assert [m["month"] for m in r["months"]] == list(range(1, 13))


def test_tables():
    assert [newyear.stage12(0, b) for b in (11, 0, 3, 7)] == ["장생", "목욕", "제왕", "묘"]  # 갑
    assert [newyear.stage12(1, b) for b in (6, 5, 2)] == ["장생", "목욕", "제왕"]  # 을(역행)
    assert [newyear.sal12(0, b) for b in (5, 0, 9, 2)] == ["겁살", "장성살", "연살", "역마살"]  # 자 기준(신자진)


def test_csv_covers_every_key():
    keys = {r["key"] for r in _rows()}
    want = ({f"newyear_rel:{k}" for k in ("천간합", "천간충", "육합", "충", "형", "파", "해", "없음")}
            | {f"newyear_sal12:{k}" for k in newyear.SAL12} | {f"newyear_stage12:{k}" for k in newyear.STAGE12}
            | {"newyear_guin:천을귀인", "newyear_guin:문창귀인"}
            | {f"newyear_field:학업·계약:{g}" for g in "상중하"}
            | {f"newyear_mfield:{f}:{g}" for f in newyear.MONTH_FIELDS.values() for g in "상중하"})
    assert keys == want and len(_rows()) == 49
    from tests.test_fortune_drafts import BANNED
    for r in _rows():
        assert r["category"] == "fortune" and r["body"].endswith("요.") and len(r["body"]) <= 200, r["key"]
        assert not any(w in r["body"] for w in BANNED + ("투자",)), r["key"]


def test_api(client, auth, engine):
    pid = client.post("/api/v1/profiles", headers=auth, json=BASE).json()["id"]
    r = client.get(f"/api/v1/profiles/{pid}/newyear?year=2027", headers=auth)
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["sal12"]["text"] is None and j["study"]["label"] == "학업·계약"
    with sessionmaker(engine)() as s:
        s.add(Content(category="fortune", key="newyear_sal12:반안살", body="반안살이에요.", status="published", version=1))
        s.commit()
    j = client.get(f"/api/v1/profiles/{pid}/newyear?year=2027", headers=auth).json()
    assert j["sal12"]["text"] == "반안살이에요."
    assert client.get(f"/api/v1/profiles/{pid}/newyear?year=1800", headers=auth).status_code == 422
