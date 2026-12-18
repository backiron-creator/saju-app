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
    labels = ["총운", "재물", "직장", "애정", "건강", "학업·계약"]
    rels = ("천간합", "천간충", "육합", "충", "형", "파", "해")
    mf = list(newyear.MONTH_FIELDS.values())
    tgs = ["비견", "겁재", "식신", "상관", "편재", "정재", "편관", "정관", "편인", "정인"]
    want = ({f"newyear_rel:{k}" for k in rels + ("없음",)}
            | {f"newyear_sal12:{k}" for k in newyear.SAL12} | {f"newyear_stage12:{k}" for k in newyear.STAGE12}
            | {"newyear_guin:천을귀인", "newyear_guin:문창귀인"}
            | {f"ny_head:{f}:{g}" for f in labels for g in "상중하"}
            | {f"ny_ftip:{f}:{g}:{i}" for f in labels for g in "상중하" for i in (1, 2)}
            | {f"ny_frel:{f}:{r}" for f in labels for r in rels}
            | {f"ny_study:{tg}:{g}" for tg in tgs for g in "상중하"}
            | {f"ny_mfield:{f}:{tg}:{g}:{i}" for f in mf for tg in tgs for g in "상중하" for i in (1, 2)}
            | {f"ny_mtip:{f}:{s}" for f in mf for s in newyear.SAL12}
            | {f"ny_mrel:{r}" for r in newyear.MONTH_REL_ORDER})
    assert keys == want and len(_rows()) == len(want)
    from tests.test_fortune_drafts import BANNED
    bodies = [r["body"] for r in _rows()]
    assert len(set(bodies)) == len(bodies), "같은 문장이 두 번 들어감"
    for r in _rows():
        end = "요" if r["key"].startswith("ny_head:") else "요."  # 머리말은 마침표 없음
        assert r["category"] == "fortune" and r["body"].endswith(end) and len(r["body"]) <= 300, r["key"]
        assert not any(w in r["body"] for w in BANNED + ("투자하",)), r["key"]


def test_every_computed_key_has_text():
    """여러 사람·여러 해로 계산해서 나오는 문장 키가 모두 CSV(깊게 보기 + 신년운세)에 있는지."""
    import random
    from tests.test_fortune_drafts import NEWYEAR_CSV, rows
    have = {r["key"] for r in _rows()} | {r["key"] for r in rows(NEWYEAR_CSV)} | {r["key"] for r in rows(SUMMARY_CSV)}
    base = {k.rsplit(":", 1)[0] for k in have if k.rsplit(":", 1)[-1].isdigit()} | have
    random.seed(7)
    seen = set()

    def walk(v):
        if isinstance(v, dict):
            for k, val in v.items():
                if k.endswith("key") and isinstance(val, str):
                    seen.add(val)
                elif isinstance(val, (dict, list)):
                    walk(val)
        elif isinstance(v, list):
            for i in v:
                walk(i)
    for _ in range(40):
        r = calculate(BirthInput(random.randint(1950, 2005), random.randint(1, 12), random.randint(1, 28),
                                 random.randint(0, 23), 0, gender="male"))
        for y in (2026, 2027, 2028):
            walk(newyear.compute(r, y))
    missing = {k for k in seen if k not in base}
    assert not missing, sorted(missing)[:10]


SUMMARY_CSV = CSV.with_name("newyear_summary_drafts.csv")  # 요약: 가장 좋은 것·주의할 것·올해의 조언(2026-12-18)


def test_summary_csv_and_shape():
    from tests.test_fortune_drafts import BANNED, rows
    rs = rows(SUMMARY_CSV)
    labels = ["재물", "직장", "애정", "건강", "학업·계약"]
    tgs = ["비견", "겁재", "식신", "상관", "편재", "정재", "편관", "정관", "편인", "정인"]
    want = ({f"ny_best:{f}:{i}" for f in labels for i in (1, 2, 3)} | {f"ny_caution:{f}:{i}" for f in labels for i in (1, 2, 3)}
            | {f"ny_advice:{tg}:{g}:{i}" for tg in tgs for g in "상중하" for i in (1, 2)})
    assert {r["key"] for r in rs} == want and len(rs) == len(want) == 90
    assert len({r["body"] for r in rs}) == 90
    for r in rs:
        assert r["body"].endswith("요.") and 100 <= len(r["body"]) <= 400, r["key"]
        assert not any(w in r["body"] for w in BANNED + ("투자하",)), r["key"]
    y = newyear.compute(calculate(BirthInput(1966, 11, 5, 12, 0, gender="male")), 2027)
    sm = y["summary"]
    scores = {f["label"]: f["score"] for f in y["fields"] if f["label"] != "총운"}
    assert sm["best"]["score"] == max(scores.values()) and sm["caution"]["score"] == min(scores.values())
    assert sm["best"]["key"] == f"ny_best:{sm['best']['label']}" and sm["advice"]["key"].startswith("ny_advice:정인:")
    assert sm["best"]["month_total"] == max(m["total"] for m in y["months"])


def test_year_fields_shape():
    r = newyear.compute(calculate(BirthInput(1966, 11, 5, 12, 0, gender="male")), 2027)
    assert [f["label"] for f in r["fields"]] == ["총운", "재물", "직장", "애정", "건강", "학업·계약"]
    total = r["fields"][0]
    assert total["key"] == f"yearly:정인:총운:{total['grade']}" and total["rel_key"] == "ny_frel:총운:육합"
    assert r["fields"][-1] is r["study"] and r["study"]["key"].startswith("ny_study:정인:")
    m = r["months"][0]
    assert m["fields"][0]["key"].startswith(f"ny_mfield:재물:{m['ten_god']}:") and m["fields"][0]["tip_key"] == "ny_mtip:재물:천살"
    assert 60 <= r["total"] <= 99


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
