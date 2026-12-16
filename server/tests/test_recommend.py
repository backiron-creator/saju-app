"""오늘의 쉼표(맛집·여행·항공권·운동·독서·영화 추천)와 운영자 링크 설정."""

from datetime import date, timedelta
from urllib.parse import quote

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import User
from app.services import fortune, lucky, recommend
from saju_engine import BirthInput, calculate

A = "/api/v1"
BASE = {"nickname": "나", "gender": "male", "calendar_type": "solar",
        "birth_date": "1990-05-15", "birth_time": "14:30"}
NATAL = calculate(BirthInput(1990, 5, 15, 14, 30, gender="male"))


def test_rules_cover_every_mood_direction_and_kind():
    r = recommend.rules()
    assert set(r["mood_by_ten_god"].values()) == set(r["moods"])
    assert len(r["mood_by_ten_god"]) == 10
    els = {"wood", "fire", "earth", "metal", "water"}
    for m in r["moods"].values():
        assert {x["el"] for x in m["food"]} == els  # 어떤 행운 오행이 와도 맞는 메뉴가 있음
        for k in ("exercise", "book", "movie"):
            assert m[k] and all(x["name"] and x["q"] and x["why"] for x in m[k])
    for d in {t["direction"][:2] for t in lucky.TABLE.values()}:
        assert r["trips"][d] and r["flights"][d]
    assert set(r["partners"]) == set(recommend.KINDS)


def test_mood_rules():
    f = {"ten_god": "식신", "scores": {"total": 90, "health": 90}, "interactions": []}
    assert recommend.mood_of(f) == "bright"
    assert recommend.mood_of(f | {"scores": {"total": 70, "health": 90}}) == "blue"
    clash = f | {"scores": {"total": 77, "health": 90}, "interactions": [{"relation": "충"}]}
    assert recommend.mood_of(clash) == "tired"
    assert recommend.mood_of(clash | {"scores": {"total": 92, "health": 90}}) == "bright"
    assert recommend.mood_of(f | {"ten_god": "편인"}) == "blue"


def test_fortune_has_rest_card_same_all_day(client, auth):
    pid = client.post(f"{A}/profiles", json=BASE, headers=auth).json()["id"]
    r = client.get(f"{A}/profiles/{pid}/fortunes?period=day&date=2026-12-16", headers=auth).json()
    rest = r["rest"]
    assert rest["mood"] in recommend.rules()["moods"] and rest["headline"]
    assert [i["kind"] for i in rest["items"]] == ["food", "trip", "flight", "exercise", "book", "movie"]
    for it in rest["items"]:
        assert it["pick"] and it["why"] and it["links"]
        for link in it["links"]:
            assert link["url"].startswith("https://m.search.naver.com/") and not link["sponsored"]
    assert rest["sponsored_note"] is None
    again = client.get(f"{A}/profiles/{pid}/fortunes?period=day&date=2026-12-16", headers=auth).json()
    assert again["rest"] == rest
    # 기간 운세엔 없음
    assert client.get(f"{A}/profiles/{pid}/fortunes?period=month&date=2026-12-16", headers=auth).json()["rest"] is None


def test_moods_vary_over_days():
    moods = set()
    for i in range(60):
        d = date(2027, 1, 1) + timedelta(days=i)
        moods.add(recommend.mood_of(fortune.compute(NATAL, "day", d)))
    assert len(moods) >= 4


def _admin(client, signup, engine):
    tokens = signup(email="admin@example.com").json()
    with Session(engine) as s:
        s.scalar(select(User).where(User.email == "admin@example.com")).role = "admin"
        s.commit()
    return {"Authorization": f"Bearer {tokens['access_token']}"}


def test_admin_partner_links(client, auth, signup, engine):
    admin = _admin(client, signup, engine)
    assert client.get(f"{A}/admin/partners", headers=auth).status_code == 403
    st = client.get(f"{A}/admin/partners", headers=admin).json()
    assert st["settings"]["enabled"] and set(st["settings"]["links"]) == set(recommend.KINDS)

    for bad in ({"links": {"flight": {"url": "http://x.com/{q}"}}},
                {"links": {"flight": {"url": "https://x.com/{city}"}}},
                {"links": {"nope": {"url": "https://x.com/"}}}):
        assert client.put(f"{A}/admin/partners", headers=admin, json=bad).status_code == 422

    r = client.put(f"{A}/admin/partners", headers=admin, json={"links": {"flight": {
        "url": "https://partner.example.com/flights/SEL-{iata}?q={q}&ref=abc", "label": "최저가 항공권", "sponsored": True}}})
    assert r.status_code == 200, r.text
    assert r.json()["settings"]["links"]["flight"]["sponsored"] is True

    pid = client.post(f"{A}/profiles", json=BASE, headers=auth).json()["id"]
    rest = client.get(f"{A}/profiles/{pid}/fortunes?period=day&date=2026-12-16", headers=auth).json()["rest"]
    fl = next(i for i in rest["items"] if i["kind"] == "flight")
    link = fl["links"][0]
    iata = next(x["iata"] for v in recommend.rules()["flights"].values() for x in v if x["place"] == fl["pick"])
    assert link["url"] == (f"https://partner.example.com/flights/SEL-{iata}?q={quote(fl['pick'] + ' 항공권')}&ref=abc")
    assert link["label"] == "최저가 항공권" and link["sponsored"] and rest["sponsored_note"]

    # 빈 주소면 기본값으로, 끄면 카드 없음
    client.put(f"{A}/admin/partners", headers=admin, json={"links": {"flight": {"url": "", "sponsored": False}}})
    client.put(f"{A}/admin/partners", headers=admin, json={"enabled": False})
    assert client.get(f"{A}/profiles/{pid}/fortunes?period=day&date=2026-12-17", headers=auth).json()["rest"] is None
    st = client.get(f"{A}/admin/partners", headers=admin).json()["settings"]
    assert st["links"]["flight"]["url"].startswith("https://m.search.naver.com/")
