from datetime import date

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import Content, FortuneCache
from app.services import fortune
from saju_engine import BirthInput, calculate

BASE = {"nickname": "나", "gender": "male", "calendar_type": "solar",
        "birth_date": "1990-05-15", "birth_time": "14:30"}
NATAL = calculate(BirthInput(1990, 5, 15, 14, 30, gender="male"))


def test_period_ganzhi_and_keys():
    d = date(2026, 12, 4)
    day = fortune.compute(NATAL, "day", d)
    assert day["period_key"] == "2026-12-04" and day["ganzhi"] == "임자"
    assert day["ten_god"] == "식신"  # 일간 경 → 임 = 식신
    assert day["content_keys"]["wealth"].startswith("daily:식신:재물:")
    # 임자 일진의 자(子)는 원국 연지 오(午)와 충
    assert {"relation": "충", "with": "year", "branch": "오"} in day["interactions"]
    assert fortune.compute(NATAL, "month", d)["ganzhi"] == "경자"
    assert fortune.compute(NATAL, "year", d)["ganzhi"] == "병오"
    week = fortune.compute(NATAL, "week", d)
    assert week["period_key"] == "2026-W49" and len(week["days"]) == 7
    assert week["days"][0]["date"] == "2026-11-30"
    assert week["content_keys"]["love"].startswith("weekly:애정:")


def test_scores_are_bounded_and_deterministic():
    for p in fortune.PERIODS:
        a = fortune.compute(NATAL, p, date(2027, 3, 1))
        assert a == fortune.compute(NATAL, p, date(2027, 3, 1))
        assert all(0 <= v <= 100 for v in a["scores"].values())
        assert set(a["grades"].values()) <= {"high", "mid", "low"}


def test_weights_cover_all_ten_gods_and_relations():
    w = fortune.weights()
    assert len(w["ten_god"]) == 10 and set(w["relations"]) == {"육합", "충", "형", "파", "해"}
    for row in list(w["ten_god"].values()) + list(w["relations"].values()):
        assert set(row) == set(w["fields"])


def _add(engine, key, body, status="published", version=1):
    with Session(engine) as s:
        s.add(Content(category="fortune", key=key, body=body, status=status, version=version))
        s.commit()


def test_fortune_api_picks_published_text_and_caches(client, auth, engine):
    pid = client.post("/api/v1/profiles", json=BASE, headers=auth).json()["id"]
    f = fortune.compute(NATAL, "day", date(2026, 12, 4))
    key = f["content_keys"]["wealth"]
    _add(engine, key + ":1", "문장 A")
    _add(engine, key + ":2", "문장 B")
    _add(engine, key + ":3", "검수 전", status="draft")
    r = client.get(f"/api/v1/profiles/{pid}/fortunes?period=day&date=2026-12-04", headers=auth)
    assert r.status_code == 200, r.text
    body = r.json()
    wealth = next(s for s in body["sections"] if s["field"] == "wealth")
    assert wealth["text"] in ("문장 A", "문장 B") and wealth["label"] == "재물"
    assert next(s for s in body["sections"] if s["field"] == "love")["text"] is None  # 아직 문장 없음
    assert body["disclaimer"]
    again = client.get(f"/api/v1/profiles/{pid}/fortunes?period=day&date=2026-12-04", headers=auth).json()
    assert again == body  # 다시 열어도 같음
    with Session(engine) as s:
        assert len(s.scalars(select(FortuneCache)).all()) == 1


def test_cache_follows_profile_change(client, auth):
    pid = client.post("/api/v1/profiles", json=BASE, headers=auth).json()["id"]
    url = f"/api/v1/profiles/{pid}/fortunes?period=year&date=2026-01-10"
    before = client.get(url, headers=auth).json()
    client.patch(f"/api/v1/profiles/{pid}", headers=auth, json={"birth_date": "1985-03-02"})
    after = client.get(url, headers=auth).json()
    assert before["ganzhi"] == after["ganzhi"] == "병오"
    assert before["ten_god"] != after["ten_god"] or before["sections"] != after["sections"]


def test_month_and_year_fall_back_to_daily_text(client, auth, engine):
    pid = client.post("/api/v1/profiles", json=BASE, headers=auth).json()["id"]
    f = fortune.compute(NATAL, "year", date(2026, 6, 1))
    daily_key = "daily:" + f["content_keys"]["total"].split(":", 1)[1]
    _add(engine, daily_key, "일간 문장")
    r = client.get(f"/api/v1/profiles/{pid}/fortunes?period=year&date=2026-06-01", headers=auth).json()
    assert next(s for s in r["sections"] if s["field"] == "total")["text"] == "일간 문장"


def test_fortune_requires_own_profile(client, auth, signup):
    pid = client.post("/api/v1/profiles", json=BASE, headers=auth).json()["id"]
    other = signup(email="o@example.com").json()["access_token"]
    r = client.get(f"/api/v1/profiles/{pid}/fortunes", headers={"Authorization": f"Bearer {other}"})
    assert r.status_code == 404
    assert client.get(f"/api/v1/profiles/{pid}/fortunes?period=decade", headers=auth).status_code == 422


def test_cache_follows_engine_version(client, auth, monkeypatch):
    from app.services import saju as saju_service
    pid = client.post("/api/v1/profiles", json=BASE, headers=auth).json()["id"]
    url = f"/api/v1/profiles/{pid}/fortunes?period=day&date=2026-01-10"
    client.get(url, headers=auth)
    monkeypatch.setattr(saju_service, "CALC_VERSION", "9.9.9")
    calls = []
    real = __import__("app.services.fortune", fromlist=["compute"]).compute
    monkeypatch.setattr("app.services.fortune.compute", lambda *a, **k: calls.append(1) or real(*a, **k))
    assert client.get(url, headers=auth).status_code == 200
    assert calls, "엔진 버전이 바뀌면 운세 캐시를 다시 만들어야 해요"


def test_year_has_theme_and_twelve_months():
    y = fortune.compute(NATAL, "year", date(2027, 6, 1))
    assert y["ganzhi"] == "정미" and y["theme_key"] == f"yearly_theme:{y['ten_god']}"
    ms = y["months"]
    assert [m["month"] for m in ms] == list(range(1, 13))
    # 1월 15일은 아직 입춘 전이라 전해(병오년)의 축월, 2월부터 정미년 인월(임인)
    assert ms[0]["ganzhi"] == "신축" and ms[1]["ganzhi"] == "임인" and ms[11]["ganzhi"] == "임자"
    for m in ms:
        assert 0 <= m["total"] <= 100 and m["grade"] in ("상", "중", "하")
        assert m["content_key"] == f"yearly_month:{m['ten_god']}:{m['grade']}"
    assert "months" not in fortune.compute(NATAL, "month", date(2027, 6, 1))


def test_year_api_returns_theme_and_month_texts(client, auth, engine):
    pid = client.post("/api/v1/profiles", json=BASE, headers=auth).json()["id"]
    y = fortune.compute(NATAL, "year", date(2027, 1, 1))
    _add(engine, y["theme_key"] + ":1", "한 해 주제")
    m3 = y["months"][2]
    _add(engine, m3["content_key"] + ":1", "3월 문장")
    r = client.get(f"/api/v1/profiles/{pid}/fortunes?period=year&date=2027-01-01", headers=auth).json()
    assert r["theme"] == "한 해 주제"
    assert len(r["months"]) == 12 and r["months"][2]["text"] == "3월 문장"
    assert all(m["text"] in (None, "3월 문장") for m in r["months"])
    day = client.get(f"/api/v1/profiles/{pid}/fortunes?period=day&date=2027-01-01", headers=auth).json()
    assert day["theme"] is None and day["months"] is None


def test_old_year_cache_is_rebuilt_with_months(client, auth, engine):
    pid = client.post("/api/v1/profiles", json=BASE, headers=auth).json()["id"]
    client.get(f"/api/v1/profiles/{pid}/fortunes?period=year&date=2027-01-01", headers=auth)
    with Session(engine) as s:  # 예전 모양(months 없음, format 없음)의 캐시로 되돌려 놓기
        c = s.scalar(select(FortuneCache).where(FortuneCache.period == "year"))
        old = {k: v for k, v in c.result.items() if k not in ("months", "theme_key")}
        old["_stamp"] = {k: v for k, v in old["_stamp"].items() if k != "format"}
        c.result = old
        s.commit()
    r = client.get(f"/api/v1/profiles/{pid}/fortunes?period=year&date=2027-01-01", headers=auth).json()
    assert len(r["months"]) == 12


def test_lucky_is_stable_and_fills_weakest_element():
    from app.services import lucky
    a = lucky.compute(NATAL, date(2026, 12, 4), "p1")
    assert a == lucky.compute(NATAL, date(2026, 12, 4), "p1")
    # 원국 목0 화2 토2 금3 수1 + 임자(수·수) → 목 0 이 가장 적다
    assert a["element"] == "wood" and a["direction"] == "동쪽" and a["number"] in (3, 8)
    assert a["color"] in lucky.TABLE["wood"]["colors"] and "임자" in a["reason"]


def test_day_fortune_has_lucky_and_business_label(client, auth):
    pid = client.post("/api/v1/profiles", headers=auth, json=BASE).json()["id"]
    day = client.get(f"/api/v1/profiles/{pid}/fortunes?period=day&date=2026-12-04", headers=auth).json()
    assert day["lucky"]["element_ko"] == "목"
    career = next(s for s in day["sections"] if s["field"] == "career")
    assert career["label"] == "직장·사업" and ":직장:" in career["content_key"]
    month = client.get(f"/api/v1/profiles/{pid}/fortunes?period=month&date=2026-12-04", headers=auth).json()
    assert month["lucky"] is None


def test_day_report_has_line_acts_times_around(client, auth, engine):
    f = fortune.compute(NATAL, "day", date(2026, 12, 4))
    assert [t["slot"] for t in f["times"]] == ["morning", "afternoon", "night"]
    assert [a["offset"] for a in f["around"]] == [-2, -1, 0, 1, 2]
    assert f["around"][2]["total"] == f["scores"]["total"]
    assert "study" in f["scores"] and ":학업:" in f["content_keys"]["study"]
    assert all(60 <= t["score"] <= 99 for t in f["times"])
    _add(engine, f["line_key"] + ":1", "한줄")
    _add(engine, f"daily_act:{f['ten_god']}:push:1", "밀 것")
    _add(engine, f["times"][0]["content_key"] + ":1", "오전 문장")
    pid = client.post("/api/v1/profiles", headers=auth, json=BASE).json()["id"]
    day = client.get(f"/api/v1/profiles/{pid}/fortunes?period=day&date=2026-12-04", headers=auth).json()
    assert day["line"] == "한줄"
    assert [a["kind"] for a in day["acts"]] == ["push", "rest", "avoid"] and day["acts"][0]["text"] == "밀 것"
    assert day["times"][0]["text"] == "오전 문장" and len(day["around"]) == 5
    assert day["lucky"]["food"] and day["lucky"]["outfit"]
    month = client.get(f"/api/v1/profiles/{pid}/fortunes?period=month&date=2026-12-04", headers=auth).json()
    assert month["line"] is None and month["times"] is None
