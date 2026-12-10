import csv
from datetime import date
from pathlib import Path

from sqlalchemy.orm import Session

from app.models import Content
from app.services import tojeong
from tests.test_fortune_drafts import BANNED

CSV = Path(__file__).resolve().parents[1] / "content" / "tojeong_drafts.csv"
BASE = {"nickname": "나", "gender": "male", "calendar_type": "lunar",
        "birth_date": "1990-04-21", "birth_time": "14:30"}


def test_number_tables():
    # 갑자: 태세수(중천+중천) 20, 월건수(선천+선천) 18, 일진수(선천+중천) 18 — 조견표와 같음
    assert tojeong.JUNGCHEON_STEM[0] + tojeong.JUNGCHEON_BRANCH[0] == 20
    assert tojeong.SEONCHEON_STEM[0] + tojeong.SEONCHEON_BRANCH[0] == 18
    assert tojeong.SEONCHEON_STEM[0] + tojeong.JUNGCHEON_BRANCH[0] == 18


def test_cast_2027():
    g = tojeong.cast((1990, 4, 21, False), 2027)
    b = g["basis"]
    assert g["age"] == 38 and b["taese"] == "정미" and b["taese_su"] == 19  # 정 8 + 미 11
    assert b["wolgeon"] == "을사" and b["wolgeon_su"] == 12  # 정년 4월 = 을사, 을 8 + 사 4
    assert b["month_days"] in (29, 30)
    assert g["upper"] == (38 + 19) % 8 or 8
    assert g["middle"] == ((b["month_days"] + 12) % 6 or 6)
    assert g["lower"] == ((21 + b["iljin_su"]) % 3 or 3)
    assert g["gua"] == f"{g['upper']}{g['middle']}{g['lower']}"


def test_every_gua_in_range_and_notes():
    seen = set()
    for target in range(2025, 2031):  # 중괘는 그해 달 크기·월건으로 정해져 한 해에 모두 나오지는 않는다
        for y, m, d in ((y, m, d) for y in range(1960, 1968) for m in range(1, 13) for d in (1, 2, 3)):
            g = tojeong.cast((y, m, d, False), target)
            assert 1 <= g["upper"] <= 8 and 1 <= g["middle"] <= 6 and 1 <= g["lower"] <= 3
            seen.add(g["gua"])
    assert len(seen) == 144  # 여러 해에 걸쳐 144괘가 모두 나온다
    small = next(m for m in range(1, 13) if tojeong.month_days(2027, m) == 29)
    g = tojeong.cast((1980, small, 30, True), 2027)
    assert len(g["notes"]) == 2  # 윤달생, 작은달 30일생


def test_solar_birth_is_converted_to_lunar():
    assert tojeong.lunar_birth(date(1990, 5, 15), "solar", False) == (1990, 4, 21, False)


def test_drafts_cover_every_key():
    rows = list(csv.DictReader(open(CSV, encoding="utf-8")))
    keys = {r["key"] for r in rows}
    exp = {f"tojeong_base:{u}{m}:1" for u in range(1, 9) for m in range(1, 7)}
    exp |= {f"tojeong_end:{u}{l}:1" for u in range(1, 9) for l in range(1, 4)}
    exp |= {f"tojeong_season:{m}{l}:{s}:1" for m in range(1, 7) for l in range(1, 4) for s in ("봄", "여름", "가을", "겨울")}
    assert keys == exp and len(rows) == 144
    assert len({r["body"] for r in rows}) == 144
    for r in rows:
        assert 40 <= len(r["body"]) <= 300 and not any(w in r["body"] for w in BANNED), r["key"]


def test_api(client, auth, engine):
    pid = client.post("/api/v1/profiles", json=BASE, headers=auth).json()["id"]
    g = tojeong.cast((1990, 4, 21, False), 2027)
    with Session(engine) as s:
        s.add(Content(category="fortune", key=g["content_keys"]["base"] + ":1", body="바탕", status="published", version=1))
        s.add(Content(category="fortune", key=g["content_keys"]["seasons"]["spring"] + ":1", body="봄", status="published",
                      version=1))
        s.commit()
    r = client.get(f"/api/v1/profiles/{pid}/tojeong?year=2027", headers=auth)
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["gua"] == g["gua"] and j["age"] == 38 and j["summary"] == ["바탕", None]
    assert [s["label"] for s in j["seasons"]] == ["봄", "여름", "가을", "겨울"] and j["seasons"][0]["text"] == "봄"
    assert "새로 쓴" in j["notice"]
    assert [len(x["month_list"]) for x in j["seasons"]] == [3, 3, 3, 3]
    assert [m["month"] for x in j["seasons"] for m in x["month_list"]] == list(range(1, 13))
    assert [f["field"] for f in j["fields"]] == ["재물", "직장", "애정", "건강", "가정"]
    assert client.get(f"/api/v1/profiles/{pid}/tojeong?year=1980", headers=auth).json()["error"]["code"] == "YEAR_BEFORE_BIRTH"
    assert client.get(f"/api/v1/profiles/{pid}/tojeong?year=2060", headers=auth).status_code == 422
    assert client.get(f"/api/v1/profiles/{pid}/tojeong", headers=auth).status_code == 200


def test_other_users_profile_is_hidden(client, auth, signup):
    pid = client.post("/api/v1/profiles", json=BASE, headers=auth).json()["id"]
    other = signup(email="o@example.com").json()["access_token"]
    r = client.get(f"/api/v1/profiles/{pid}/tojeong", headers={"Authorization": f"Bearer {other}"})
    assert r.status_code == 404


MORE = CSV.with_name("tojeong_more_drafts.csv")


def test_relation_and_months():
    assert tojeong.relation(3, 3) == "비화"  # 리·리 화
    assert tojeong.relation(3, 4) == "생받음"  # 진(목)이 리(화)를 생함
    assert tojeong.relation(3, 7) == "생함"  # 화 → 토
    assert tojeong.relation(3, 1) == "극함"  # 화가 금을 누름
    assert tojeong.relation(3, 6) == "극받음"  # 수가 화를 누름
    ms = tojeong.months(3, 1)
    assert [m["month"] for m in ms] == list(range(1, 13))
    assert ms[4]["relation"] == "비화" and ms[4]["score"] == 88 and ms[4]["grade"] == "상"  # 5월 리
    assert all(70 <= m["score"] <= 92 for u in range(1, 9) for lo in (1, 2, 3) for m in tojeong.months(u, lo))


def test_more_drafts_cover_every_key():
    with MORE.open(encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    keys = {r["key"] for r in rows}
    rels = ["생받음", "비화", "생함", "극함", "극받음"]
    seasons = [ko for _, ko, _ in tojeong.SEASONS]
    want = ({f"tojeong_srel:{s}:{r}" for s in seasons for r in rels} | {f"tojeong_stip:{s}:{i}" for s in seasons for i in (1, 2, 3)}
            | {f"tojeong_mopen:{m}" for m in range(1, 13)} | {f"tojeong_mon:{r}:{i}" for r in rels for i in (1, 2, 3)}
            | {f"tojeong_field:{f}:{u}" for f in tojeong.FIELDS for u in range(1, 9)} | {f"tojeong_fmid:{m}" for m in range(1, 7)})
    assert keys == want and len(rows) == len(want)
    assert len({r["body"] for r in rows}) == len(rows)
    for r in rows:
        assert r["category"] == "fortune" and r["body"].endswith("요.") and 20 <= len(r["body"]) <= 300, r["key"]
        assert not any(w in r["body"] for w in BANNED), r["key"]
