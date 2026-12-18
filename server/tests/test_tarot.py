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


TOPIC_CSV = CSV.parent / "tarot_topic_drafts.csv"


def test_card_dictionary_covers_deck():
    d = tarot.cards_dictionary()
    assert len(d) == 78
    for c in d:
        assert len(c["keywords_up"]) == 3 and len(c["keywords_rev"]) == 3 and c["symbol"].endswith("요.")
        assert -2 <= tarot.info(c["code"])["tone"] <= 2


def test_topic_drafts_cover_every_card_side_topic():
    rows = list(csv.DictReader(open(TOPIC_CSV, encoding="utf-8")))
    exp = {f"tarot_{t}:{c['code']}:{s}:1" for c in tarot.DECK for s in ("up", "rev") for t in ("love", "money", "work")}
    assert {r["key"] for r in rows} == exp and len(rows) == 468
    assert len({r["body"] for r in rows}) == 468
    for r in rows:
        assert 30 <= len(r["body"]) <= 140 and not any(w in r["body"] for w in BANNED), r["key"]
        assert r["body"].endswith("요."), r["key"]


def test_spreads_positions_and_topic_keys():
    rng = random.Random(3)
    for spread, n in (("three", 3), ("yesno", 1), ("choice", 5), ("celtic", 10)):
        cards = tarot.draw(spread, "love", rng)
        assert len(cards) == n and len({c["code"] for c in cards}) == n
        for c in cards:
            side = "rev" if c["reversed"] else "up"
            assert c["topic_key"] == f"tarot_love:{c['code']}:{side}" and c["position_desc"]
    assert all(c["topic_key"] is None for c in tarot.draw("three", "general", rng))


def test_scores_are_friendly():
    rng = random.Random(5)
    scores = [tarot.summary(tarot.draw("three", "general", rng))["score"] for _ in range(500)]
    assert min(scores) >= 74 and max(scores) <= 96
    assert 82 <= sum(scores) / len(scores) <= 90


def test_yes_no_and_summary_text():
    sun = tarot._card(tarot.DECK[19], False)
    tower_rev = tarot._card(tarot.DECK[16], True)
    assert tarot.yes_no(sun)["answer"] == "yes" and tarot.yes_no(tower_rev)["answer"] == "yes"
    assert tarot.yes_no(tarot._card(tarot.DECK[16], False))["answer"] == "not_yet"
    one = tarot.summary([sun], "love")
    assert "태양이 바로 서서" in one["text"] and "사랑" in one["text"]
    assert tarot._josa("완드 10", "이", "가") == "완드 10이" and tarot._josa("바보", "이", "가") == "바보가"


def _seed_topics(engine):
    with Session(engine) as s:
        for c in tarot.DECK:
            for side in ("up", "rev"):
                s.add(Content(category="fortune", key=f"tarot:{c['code']}:{side}:1", body=f"{c['name']} {side}",
                              status="published", version=1))
                s.add(Content(category="fortune", key=f"tarot_love:{c['code']}:{side}:1",
                              body=f"{c['name']} {side} 연애", status="published", version=1))
        s.commit()


def test_draw_api_topics_and_spreads(client, auth, engine):
    _seed_topics(engine)
    r = client.post("/api/v1/tarot/draw", headers=auth,
                    json={"spread": "choice", "topic": "love", "question": " 이직할까 "}).json()
    assert r["kind"] == "choice" and r["topic_label"] == "연애" and r["question"] == "이직할까"
    assert len(r["cards"]) == 5 and r["summary"]["score"] >= 74
    for c in r["cards"]:
        side = "rev" if c["reversed"] else "up"
        assert c["text"] == f"{c['name']} {side}"  # 기본 키가 주제 키(tarot_love:)와 섞이지 않음
        assert c["topic_text"] == f"{c['name']} {side} 연애"
    yn = client.post("/api/v1/tarot/draw", headers=auth, json={"spread": "yesno"}).json()
    assert yn["answer"]["answer"] in ("yes", "maybe", "not_yet") and yn["cards"][0]["topic_text"] is None
    old = client.post("/api/v1/tarot/draw", headers=auth).json()  # 예전 앱(본문 없음)
    assert old["kind"] == "three" and [c["position_label"] for c in old["cards"]] == ["과거", "현재", "미래"]
    sp = client.get("/api/v1/tarot/spreads", headers=auth).json()
    assert [s["code"] for s in sp["spreads"]] == ["three", "yesno", "choice", "celtic"]
    assert all(s["price"] == 0 and s["unlocked"] for s in sp["spreads"])  # 잠금 꺼짐(기본)
    d = client.get("/api/v1/tarot/cards").json()["cards"]
    assert len(d) == 78 and d[0]["text_up"] == "바보 up" and d[0]["text_rev"] == "바보 rev"


def test_celtic_is_paid_per_day_when_paywall_on(client, auth, engine):
    from app.models import AppSetting, PointLedger, User
    with Session(engine) as s:
        s.add(AppSetting(key="billing", value={"paywall": "on"}))
        s.commit()
    assert client.post("/api/v1/tarot/draw", headers=auth, json={"spread": "three"}).status_code == 200
    r = client.post("/api/v1/tarot/draw", headers=auth, json={"spread": "celtic"})
    assert r.status_code == 402
    lock = r.json()["error"]["lock"]
    assert lock["item"] == "tarot_deep" and lock["price"] == 20 and lock["target"] == {"item": "tarot_deep",
                                                                                        "date": lock["target"]["date"]}
    sp = client.get("/api/v1/tarot/spreads", headers=auth).json()["spreads"][-1]
    assert sp["price"] == 20 and not sp["unlocked"]
    u = client.post("/api/v1/me/unlocks", headers=auth, json=lock["target"])
    assert u.status_code == 200 and u.json()["balance"] == 10  # 가입 30P - 20P
    for _ in range(2):  # 그날은 몇 번이든
        assert len(client.post("/api/v1/tarot/draw", headers=auth, json={"spread": "celtic"}).json()["cards"]) == 10
    assert client.post("/api/v1/me/unlocks", headers=auth, json=lock["target"]).json()["balance"] == 10
    with Session(engine) as s:
        assert s.query(PointLedger).filter_by(kind="spend").count() == 1
        assert s.query(User).count() >= 1
    assert client.post("/api/v1/me/unlocks", headers=auth, json={"item": "reading"}).status_code == 422


def test_month_tarot_fixed_for_the_month(client, auth):
    r = client.get("/api/v1/tarot/month", headers=auth).json()
    assert r["kind"] == "month" and [c["position_label"] for c in r["cards"]] == ["이달 초", "이달 중순", "이달 말"]
    assert r["summary"]["score"] >= 74
    again = client.get("/api/v1/tarot/month", headers=auth).json()
    assert [c["code"] for c in again["cards"]] == [c["code"] for c in r["cards"]]


def test_2027_themes(client, auth):
    t = client.get("/api/v1/tarot/themes").json()
    assert t["year"] == 2027 and len(t["themes"]) == 8
    codes = {x["code"]: x for x in t["themes"]}
    r = client.post("/api/v1/tarot/draw", json={"theme": "y2027_year"}, headers=auth).json()
    assert r["kind"] == "theme:y2027_year" and len(r["cards"]) == 4
    assert r["question"] == codes["y2027_year"]["title"] and r["cards"][0]["position_label"] == "봄(1~3월)"
    r = client.post("/api/v1/tarot/draw", json={"theme": "y2027_new_love"}, headers=auth).json()
    assert r["topic"] == "love" and len(r["cards"]) == 3 and r["cards"][0]["topic_key"].startswith("tarot_love:")
    r = client.post("/api/v1/tarot/draw", json={"theme": "y2027_wish"}, headers=auth).json()
    assert r["answer"]["label"]
    assert client.post("/api/v1/tarot/draw", json={"theme": "nope"}, headers=auth).status_code == 404
    # 앱이 주제의 스프레드 코드(seasons 등)를 함께 보내도 막히지 않아야 함(4장 뽑고 멈추던 버그)
    for code, x in codes.items():
        r = client.post("/api/v1/tarot/draw", json={"theme": code, "spread": x["spread"], "topic": "general"}, headers=auth)
        assert r.status_code == 200, (code, r.text)
        assert len(r.json()["cards"]) == x["count"]
    spreads = client.get("/api/v1/tarot/spreads", headers=auth).json()["spreads"]
    assert {s["code"] for s in spreads} == {"three", "yesno", "choice", "celtic"}  # 숨은 스프레드는 목록에 없음
