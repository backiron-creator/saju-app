"""앱 활성화 기능: 행운템 쇼핑 링크, 가족 함께 보기, 운세 일기, 택일, 이번 주 순위, 소원·부적."""

from datetime import date, timedelta

import pytest
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import User
from app.services import fortune, taeil, wishes, zodiac
from app.services.textutil import josa

A = "/api/v1"
ME = {"nickname": "나", "gender": "male", "calendar_type": "solar", "birth_date": "1990-05-15", "birth_time": "14:30"}
MOM = {"nickname": "엄마", "relation": "family", "gender": "female", "calendar_type": "solar",
       "birth_date": "1962-03-02", "birth_time": None}
FRIEND = {"nickname": "민수", "relation": "friend", "gender": "male", "calendar_type": "solar",
          "birth_date": "1991-11-20", "birth_time": "07:10"}
DAY = date(2026, 12, 16)


@pytest.fixture
def today(monkeypatch):
    d = {"d": DAY}
    monkeypatch.setattr(fortune, "today_kst", lambda: d["d"])
    return d


@pytest.fixture
def admin(client, signup, engine):
    tokens = signup(email="admin@example.com").json()
    with Session(engine) as s:
        s.scalar(select(User).where(User.email == "admin@example.com")).role = "admin"
        s.commit()
    return {"Authorization": f"Bearer {tokens['access_token']}"}


def profile(client, auth, body=ME):
    r = client.post(f"{A}/profiles", json=body, headers=auth)
    assert r.status_code == 201, r.text
    return r.json()["id"]


def test_josa():
    assert josa("화분", "이에요/예요") == "화분이에요"
    assert josa("우산", "을/를") == "우산을"
    assert josa("향초", "이에요/예요") == "향초예요"


# ---------- 1. 행운템 ----------

def test_lucky_has_tip_and_shop_links(client, auth):
    pid = profile(client, auth)
    luck = client.get(f"{A}/profiles/{pid}/fortunes?period=day&date=2026-12-16", headers=auth).json()["lucky"]
    assert luck["tip"].startswith(f"오늘은 {luck['color']}")
    assert luck["shop"] and all(s["kind"] == "shop" and s["url"].startswith("https://") for s in luck["shop"])
    assert luck["shop"][-1]["label"] == f"{luck['color']} 소품 보기"


def test_lucky_shop_follows_partner_settings(client, auth, admin):
    pid = profile(client, auth)
    r = client.put(f"{A}/admin/partners", headers=admin,
                   json={"links": {"shop": {"url": "https://shop.example.com/s?k={q}", "sponsored": True}}})
    assert r.status_code == 200, r.text
    luck = client.get(f"{A}/profiles/{pid}/fortunes?period=day&date=2026-12-16", headers=auth).json()["lucky"]
    assert all(s["url"].startswith("https://shop.example.com/s?k=") and s["sponsored"] for s in luck["shop"])
    client.put(f"{A}/admin/partners", headers=admin, json={"enabled": False})
    luck = client.get(f"{A}/profiles/{pid}/fortunes?period=day&date=2026-12-17", headers=auth).json()["lucky"]
    assert luck["shop"] == []


# ---------- 2. 가족 함께 보기 ----------

def test_family_today_ranks_everyone(client, auth, today):
    profile(client, auth)
    r = client.get(f"{A}/family/today", headers=auth).json()
    assert len(r["members"]) == 1 and r["headline"].startswith("함께 볼")
    profile(client, auth, MOM)
    profile(client, auth, FRIEND)
    r = client.get(f"{A}/family/today", headers=auth).json()
    m = r["members"]
    assert [x["rank"] for x in m] == [1, 2, 3]
    assert m[0]["total"] >= m[1]["total"] >= m[2]["total"]
    assert {x["nickname"] for x in m} == {"나", "엄마", "민수"}
    assert r["headline"].startswith(f"오늘은 {m[0]['nickname']}님 운이 가장 좋아요")
    assert "1. " in r["share_text"] and m[0]["nickname"] in r["share_text"]
    assert all(x["lucky_color"] and x["best_field"]["label"] for x in m)
    assert {x["relation_ko"] for x in m} == {"나", "가족", "친구"}
    assert set(m[0]["scores"]) == {"total", "wealth", "love", "health", "career", "study"}
    assert m[0]["scores"]["total"]["score"] == m[0]["total"]


def test_family_needs_login(client):
    assert client.get(f"{A}/family/today").status_code == 401


# ---------- 3. 운세 일기 ----------

def test_diary_write_edit_stats_streak(client, auth, today):
    pid = profile(client, auth)
    r = client.get(f"{A}/profiles/{pid}/diary", headers=auth).json()
    assert r["entries"] == [] and r["stats"]["hit_rate"] is None and r["today_entry"] is None
    put = lambda d, **b: client.put(f"{A}/profiles/{pid}/diary/{d}", headers=auth, json=b)
    assert put("2026-12-16", hit="yes", mood="good", memo=" 좋은 소식! ").json()["streak"] == 1
    assert put("2026-12-15", hit="some").json()["streak"] == 2
    assert put("2026-12-14", hit="no").status_code == 200
    w = put("2026-12-16", hit="no", memo="다시 보니 아니었어")  # 같은 날은 고친다
    assert w.json()["hit"] == "no" and w.json()["memo"] == "다시 보니 아니었어"
    r = client.get(f"{A}/profiles/{pid}/diary?month=2026-12", headers=auth).json()
    assert [e["day"] for e in r["entries"]] == ["2026-12-16", "2026-12-15", "2026-12-14"]
    assert r["stats"] | {} == r["stats"] and r["stats"]["count"] == 3 and r["stats"]["hit_rate"] == 17
    assert r["streak"] == 3 and r["today_entry"]["hit_ko"] == "안 맞았어요"
    assert all(60 <= e["score"] <= 99 for e in r["entries"])
    assert put("2026-12-17", hit="yes").json()["error"]["code"] == "FUTURE_DAY"
    assert put("2026-11-01", hit="yes").json()["error"]["code"] == "TOO_OLD"
    assert put("2026-12-16", hit="maybe").status_code == 422
    assert client.delete(f"{A}/profiles/{pid}/diary/2026-12-16", headers=auth).status_code == 204
    r = client.get(f"{A}/profiles/{pid}/diary", headers=auth).json()
    assert r["stats"]["count"] == 2 and r["streak"] == 2 and r["today_entry"] is None


def test_diary_is_private(client, auth, signup, today):
    pid = profile(client, auth)
    other = {"Authorization": "Bearer " + signup(email="b@example.com").json()["access_token"]}
    assert client.get(f"{A}/profiles/{pid}/diary", headers=other).status_code == 404
    assert client.put(f"{A}/profiles/{pid}/diary/2026-12-16", headers=other, json={"hit": "yes"}).status_code == 404


# ---------- 4. 택일 ----------

def test_taeil_rules_cover_every_ten_god():
    r = taeil.rules()
    assert set(r["ten_god_note"]) == set(fortune.weights()["ten_god"])
    for p in r["purposes"].values():
        assert set(p["fields"]) <= set(fortune.weights()["fields"]) and p["tip"]


def test_taeil_move_prefers_son_eopneun(client, auth, today):
    pid = profile(client, auth)
    r = client.get(f"{A}/profiles/{pid}/taeil?purpose=move", headers=auth)
    assert r.status_code == 200, r.text
    r = r.json()
    assert r["start"] == "2026-12-17" and len(r["days"]) == taeil.rules()["default_days"]
    assert len(r["best"]) == 5 and [b["rank"] for b in r["best"]] == [1, 2, 3, 4, 5]
    scores = [b["score"] for b in r["best"]]
    assert scores == sorted(scores, reverse=True)
    assert all(not b["bad"] and b["reason"] for b in r["best"])
    assert len(r["avoid"]) == 3 and all(a["reason"] for a in r["avoid"])
    son = [d for d in r["days"] if d["son"]]
    assert son and all("손 없는 날" in d["good"] for d in son)
    assert any(d["lunar"].startswith("음력 ") for d in r["days"])


def test_taeil_bad_inputs_and_paywall(client, auth, admin, today):
    pid = profile(client, auth)
    assert client.get(f"{A}/profiles/{pid}/taeil?purpose=war", headers=auth).json()["error"]["code"] == "BAD_PURPOSE"
    assert client.get(f"{A}/profiles/{pid}/taeil?purpose=date&start=2026-12-01", headers=auth).json()["error"]["code"] == "PAST_START"
    r = client.get(f"{A}/profiles/{pid}/taeil?purpose=date&start=2026-12-20&days=500", headers=auth).json()
    assert len(r["days"]) == taeil.rules()["max_days"] and r["days"][0]["date"] == "2026-12-20"
    assert [p["id"] for p in client.get(f"{A}/taeil/purposes").json()["purposes"]][0] == "move"
    client.put(f"{A}/admin/billing/settings", headers=admin, json={"paywall": "on"})
    r = client.get(f"{A}/profiles/{pid}/taeil?purpose=interview", headers=auth)
    assert r.status_code == 402
    lock = r.json()["error"]["lock"]
    assert lock["price"] == 20 and lock["target"] == {"item": "taeil", "profile_id": pid, "purpose": "interview"}
    u = client.post(f"{A}/me/unlocks", headers=auth, json=lock["target"])
    assert u.status_code == 200, u.text
    assert client.get(f"{A}/profiles/{pid}/taeil?purpose=interview", headers=auth).status_code == 200
    assert client.get(f"{A}/profiles/{pid}/taeil?purpose=date", headers=auth).status_code == 402  # 목적마다


# ---------- 5. 이번 주 순위 ----------

def test_weekly_ranking():
    w = zodiac.weekly(DAY)
    assert w["start"] == "2026-12-14" and w["end"] == "2026-12-20" and w["week"] == "2026-W51"
    for key in ("tti", "stars"):
        e = w[key]
        assert [x["rank"] for x in e] == list(range(1, 13)) and len({x["name"] for x in e}) == 12
        pts = [x["points"] for x in e]
        assert pts == sorted(pts, reverse=True) and all(7 <= p <= 21 for p in pts)
        assert all(60 <= x["score"] <= 99 and x["line"] and len(x["grades"]) == 7 for x in e)
        assert {x["tier"] for x in e[:3]} == {"top"} and {x["tier"] for x in e[-3:]} == {"low"}
        for tier in ("top", "mid", "low"):  # 같은 구간 안에서 말이 겹치지 않음
            ls = [x["line"] for x in e if x["tier"] == tier]
            assert len(set(ls)) == len(ls)
    assert zodiac.weekly(DAY + timedelta(days=3)) == w  # 같은 주는 같은 결과


def test_weekly_api_public(client):
    r = client.get(f"{A}/zodiac/weekly?date=2026-12-16")
    assert r.status_code == 200 and r.json()["tti"][0]["rank"] == 1 and r.json()["notice"]


# ---------- 6. 소원·부적 ----------

def test_seasons():
    assert wishes.season(date(2026, 12, 16))["id"] == "newyear"
    assert wishes.season(date(2027, 2, 6))["id"] == "seollal"  # 2027 설날(음력 1.1)
    assert wishes.season(date(2027, 2, 20))["id"] == "daeboreum"  # 2027 정월대보름 = 2.20
    assert wishes.season(date(2026, 9, 25))["id"] == "chuseok"  # 2026 추석 = 9.25
    assert wishes.season(date(2026, 11, 10))["id"] == "suneung"
    assert wishes.season(date(2026, 7, 1))["id"] == "daily"
    ids = [d["id"] for d in wishes.designs("newyear")]
    assert "newyear" in ids and "moon" not in ids and "exam" not in ids


def test_wish_flow_points_limit_fulfill(client, auth, admin, today):
    b = client.get(f"{A}/wishes/board", headers=auth).json()
    assert b["season"]["id"] == "newyear" and b["today_left"] == 3 and b["mine"] == []
    start = b["balance"]
    w = client.post(f"{A}/wishes", headers=auth, json={"category": "money", "text": "  올해는 꼭 \n내 집 마련 ",
                                                       "design": "newyear", "color": "gold"})
    assert w.status_code == 200, w.text
    w = w.json()
    assert w["text"] == "올해는 꼭 내 집 마련" and w["symbol"] == "春" and w["points"] == 0 and w["blessing"]
    w2 = client.post(f"{A}/wishes", headers=auth, json={"category": "love", "text": "좋은 사람", "design": "love",
                                                        "color": "pink"}).json()
    assert w2["points"] == 5 and w2["balance"] == start - 5 and w2["today_left"] == 1
    bad = client.post(f"{A}/wishes", headers=auth, json={"category": "love", "text": "x", "design": "moon",
                                                         "color": "pink"})
    assert bad.json()["error"]["code"] == "BAD_DESIGN"
    assert client.post(f"{A}/wishes", headers=auth, json={"category": "love", "text": " ", "design": "basic",
                                                          "color": "pink"}).json()["error"]["code"] == "EMPTY_WISH"
    client.post(f"{A}/wishes", headers=auth, json={"category": "etc", "text": "셋째", "design": "basic", "color": "red"})
    r = client.post(f"{A}/wishes", headers=auth, json={"category": "etc", "text": "넷째", "design": "basic", "color": "red"})
    assert r.status_code == 429 and r.json()["error"]["code"] == "WISH_LIMIT"
    f = client.post(f"{A}/wishes/{w['id']}/fulfilled", headers=auth).json()
    assert f["fulfilled"] is True
    b = client.get(f"{A}/wishes/board", headers=auth).json()
    assert b["today_count"] == 3 and b["season_count"] == 3 and b["fulfilled_count"] == 1 and len(b["mine"]) == 3
    wallet = client.get(f"{A}/me/wallet", headers=auth).json()
    assert any(h["memo"] == "소원 부적 · 인연 부적" and h["points"] == -5 for h in wallet["history"])
    # 다른 사람은 내 소원을 볼 수도 지울 수도 없다
    assert client.delete(f"{A}/wishes/{w['id']}", headers=admin).status_code == 404
    assert client.delete(f"{A}/wishes/{w['id']}", headers=auth).status_code == 204


def test_wish_not_enough_points(client, auth, admin, engine, today):
    client.get(f"{A}/me/wallet", headers=auth)  # 가입 축하 포인트
    from app.models import PointLedger
    with Session(engine) as s:
        u = s.scalar(select(User).where(User.email == "user@example.com"))
        s.add(PointLedger(user_id=u.id, kind="admin", bonus=-1000, memo="시험"))
        s.commit()
    r = client.post(f"{A}/wishes", headers=auth, json={"category": "etc", "text": "용", "design": "dragon",
                                                       "color": "navy"})
    assert r.status_code == 402 and r.json()["error"]["code"] == "NOT_ENOUGH_POINTS"
    assert client.get(f"{A}/wishes/board", headers=auth).json()["mine"] == []
