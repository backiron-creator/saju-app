"""사주 자세한 풀이(services/reading.py, GET /profiles/{id}/saju/reading)와 문장 초안 검사."""

import csv
from datetime import date, timedelta
from pathlib import Path

from sqlalchemy.orm import sessionmaker

from app.models import Content
from app.services import reading
from saju_engine import BirthInput, calculate

CSV = Path(__file__).resolve().parents[1] / "content" / "saju_reading_drafts.csv"
NATAL = calculate(BirthInput(1990, 5, 15, 14, 30, gender="male"))
BASE = {"nickname": "나", "gender": "male", "calendar_type": "solar",
        "birth_date": "1990-05-15", "birth_time": "14:30", "relation": "self"}


def _rows():
    with CSV.open(encoding="utf-8") as f:
        return list(csv.DictReader(f))


def test_known_case():
    r = reading.compute(NATAL, 36.5, 2026)
    # 경오 신사 경진 계미: 경금 일간, 사월 생
    assert r["basic"]["key"] == "saju_dm:경" and r["basic"]["branch_key"] == "saju_dayb:진"
    assert [e["element_ko"] for e in r["elements"]["strong"]] == ["금"]
    assert [e["element_ko"] for e in r["elements"]["lack"]] == ["목"]
    assert r["strength"]["label"] == "신강"
    y = r["yongshin"]
    assert y["element_ko"] == "화" and y["group"] == "관성"
    assert [g["element_ko"] for g in y["gods"]] == ["화", "목", "수", "금", "토"]
    assert y["johu"]["element_ko"] == "수" and y["johu"]["agrees"] is False  # 여름생 조후는 수
    assert r["gyeokguk"]["name"] == "편관격"  # 사월 정기 병화, 천간에 안 드러남
    assert r["ten_gods"]["counts"] == {"비겁": 2, "식상": 1, "재성": 0, "관성": 2, "인성": 2}
    assert {s["name"]: s["where"] for s in r["shinsal"]} == {
        "천을귀인": ["시주"], "화개살": ["일주"], "괴강살": ["일주"]}
    assert r["gongmang"] == ["신", "유"]  # 경진은 갑술순 → 신유 공망
    assert [s["key"] for s in r["stages"]] == ["saju_stage:초년:관성", "saju_stage:청년:관성",
                                              "saju_stage:중년:인성", "saju_stage:말년:인성"]
    d = r["daeun"]["items"]
    assert [x["order"] for x in d if x["current"]] == [3]
    assert d[3]["ganzhi"] == "을유" and [c["tag"] for c in d[3]["chips"]] == ["합", "도화"]  # 진유합, 신자진의 도화 유
    assert d[4]["luck"] == "good" and [c["tag"] for c in d[4]["chips"]] == ["충"]  # 병술: 용신 화, 진술충
    assert [x["year"] for x in r["years"]] == list(range(2026, 2036)) and r["years"][0]["ganzhi"] == "병오"
    assert [x["key"] for x in r["positions"]] == [
        "saju_pos:연간:비견", "saju_pos:연지:정관", "saju_pos:월간:겁재", "saju_pos:월지:편관",
        "saju_pos:일지:편인", "saju_pos:시간:상관", "saju_pos:시지:정인"]
    f = r["fun"]
    assert f["character"]["name"] == "결단력 있는 용" and f["character"]["day_pillar"] == "경진"
    assert f["match"]["good"] == ["원숭이띠", "닭띠", "쥐띠"] and f["match"]["bad"] == ["개띠", "돼지띠"]  # 진: 신자진·진유합 / 진술충·진해원진
    assert f["food"]["yong"]["taste"] == "쓴맛" and f["food"]["gi"]["element_ko"] == "수"
    # 쉬운 설명: 7세 대운은 성장기(가운데 12세), 67세 대운은 노년, 2026년(36세)은 어른
    assert d[0]["easy_key"] == "saju_easy:성장기:식신" and d[6]["easy_key"] == "saju_easy:노년:편인"
    assert r["years"][0]["easy_key"] == "saju_easy:어른:편관"
    # 2026 병오년 달: 인월 경인(비견) … 축월 신축(겁재, 다음 해 1월)
    m = r["years"][0]["months"]
    assert [x["month"] for x in m] == [2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 1] and m[11]["next_year"]
    assert m[0]["ganzhi"] == "경인" and m[0]["key"] == "saju_month:비견"
    assert m[11]["ganzhi"] == "신축" and m[11]["stem_ten_god"] == "겁재"


def test_hour_unknown():
    r = reading.compute(calculate(BirthInput(1990, 5, 15, gender="female")), 30, 2026)
    assert r["hour_unknown"] and r["stages"][3]["key"] is None
    assert r["positions"][5]["char"] is None and r["positions"][6]["key"] is None


def test_csv_covers_every_reachable_key():
    keys = [r["key"] for r in _rows()]
    assert len(keys) == len(set(keys)) == 234
    seen = set()
    d = date(1950, 1, 3)
    while d < date(2010, 1, 1):  # 60년을 13일 간격으로: 일간·월지·시간 조합이 고르게 섞임
        for h in (None, 1, 9, 17):
            res = calculate(BirthInput(d.year, d.month, d.day, h, 0 if h is not None else None,
                                       gender="male" if d.day % 2 else "female"))
            seen |= set(reading.all_keys(reading.compute(res, 40, 2026)))
        d += timedelta(days=13)
    assert seen <= set(keys), seen - set(keys)
    unused = set(keys) - seen
    assert all(k.startswith(("saju_gyeok:", "saju_sal:")) for k in unused), unused  # 드문 격·신살만 빠질 수 있음
    from tests.test_fortune_drafts import BANNED
    for r in _rows():
        assert r["category"] == "fortune" and r["body"].endswith("요.") and len(r["body"]) <= 200, r["key"]
        assert not any(w in r["body"] for w in BANNED + ("투자",)), r["key"]


def test_api(client, auth, engine):
    pid = client.post("/api/v1/profiles", headers=auth, json=BASE).json()["id"]
    r = client.get(f"/api/v1/profiles/{pid}/saju/reading", headers=auth)
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["basic"]["text"] is None and j["strength"]["label"] == "신강"  # 게시 전엔 문장 null
    with sessionmaker(engine)() as s:
        s.add(Content(category="fortune", key="saju_dm:경", body="단단한 쇠 같은 기운이에요.", status="published", version=1))
        s.add(Content(category="fortune", key="saju_rel:합", body="합이에요.", status="published", version=1))
        s.commit()
    j = client.get(f"/api/v1/profiles/{pid}/saju/reading", headers=auth).json()
    assert j["basic"]["text"] == "단단한 쇠 같은 기운이에요."
    assert j["daeun"]["items"][3]["chips"][0]["text"] == "합이에요."
    assert j["stages"][0]["text"] is None
    other = client.post("/api/v1/auth/signup", json={"email": "o@example.com", "password": "password123",
                                                      "birth_date": "1990-01-01",
                                                      "consents": {"terms": True, "privacy": True}}).json()
    assert client.get(f"/api/v1/profiles/{pid}/saju/reading",
                      headers={"Authorization": f"Bearer {other['access_token']}"}).status_code == 404


def test_chart_known_case():
    c = reading.compute(NATAL, 36.5, 2026)["chart"]
    t = {x["pillar"]: x for x in c["table"]}
    assert [x["pillar"] for x in c["table"]] == ["hour", "day", "month", "year"]
    assert t["day"]["stem_ten_god"] == "일간(나)" and t["day"]["branch_ten_god"] == "편인"
    assert t["hour"]["branch_ten_god"] == "정인" and t["hour"]["shinsal"] == ["천을귀인"]
    assert t["month"]["stage12"] == "장생" and t["year"]["stage12"] == "목욕"  # 경금: 사에서 장생
    assert [h["stem"] for h in t["year"]["hidden"]] == ["병", "기", "정"]
    names = [x["name"] for x in c["links"]]
    assert "사오미방합(화)" in names and "오미육합" in names
    items = {i["element_ko"]: i for i in c["elements"]["items"]}
    assert items["목"]["state"] == "부족" and items["금"]["is_me"] and items["금"]["state"] == "많음"
    assert sum(i["count"] for i in c["elements"]["items"]) == 8
    assert c["strength"]["label"] == "신강" and len(c["strength"]["bands"]) == 5
    assert [r["element_ko"] for r in c["prescription"]] == ["화", "목"]


def test_chart_links_stem_and_clash():
    from app.services import chart
    # 갑자 기축 경오 을유
    r = {"pillars": {"year": {"stem": "갑", "branch": "자"}, "month": {"stem": "기", "branch": "축"},
                     "day": {"stem": "경", "branch": "오"}, "hour": {"stem": "을", "branch": "유"}}}
    names = {x["name"] for x in chart.links(r)}
    assert {"갑기합(토)", "갑경충", "경을합(금)", "자오충", "자축육합", "자유파", "축오원진"} <= names
    assert "축유반합(금)" in names  # 사유축 가운데 왕지 유가 있어 반합


def test_calendar_month():
    from app.services import fortune
    days = fortune.calendar(NATAL, 2026, 12)
    assert len(days) == 31 and days[0]["date"] == "2026-12-01"
    assert all(60 <= d["score"] <= 99 and d["grade"] in ("상", "중", "하") for d in days)
    assert days[17]["date"] == "2026-12-18" and days[17]["lunar"]


def test_calendar_api(client, auth):
    pid = client.post("/api/v1/profiles", json=BASE, headers=auth).json()["id"]
    r = client.get(f"/api/v1/profiles/{pid}/calendar?year=2027&month=2", headers=auth)
    assert r.status_code == 200 and len(r.json()["days"]) == 28
    assert client.get(f"/api/v1/profiles/{pid}/calendar?year=2027&month=13", headers=auth).status_code == 422


def test_lucky_week_api(client, auth):
    pid = client.post("/api/v1/profiles", json=BASE, headers=auth).json()["id"]
    r = client.get(f"/api/v1/profiles/{pid}/lucky-week?start=2026-12-18", headers=auth).json()
    assert [d["weekday"] for d in r["days"]] == ["금", "토", "일", "월", "화", "수", "목"]
    d0 = r["days"][0]
    assert d0["date"] == "2026-12-18" and all(d0[k] for k in ("color", "food", "outfit", "money", "home", "hobby"))
    again = client.get(f"/api/v1/profiles/{pid}/lucky-week?start=2026-12-18", headers=auth).json()
    assert again["days"] == r["days"]  # 같은 날은 늘 같은 결과
