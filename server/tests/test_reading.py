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
