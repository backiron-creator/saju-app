"""MBTI × 사주 × 타로 함께 보기(services/mbti.py, GET /profiles/{id}/mbti)와 문장 초안 검사."""

import csv
from pathlib import Path

from sqlalchemy.orm import sessionmaker

from app.models import Content
from app.services import mbti, tarot
from saju_engine import BirthInput, calculate
from tests.test_fortune_drafts import BANNED

CSV = Path(__file__).resolve().parents[1] / "content" / "mbti_drafts.csv"
NATAL = calculate(BirthInput(1990, 5, 15, 14, 30, gender="male"))
BASE = {"nickname": "나", "gender": "male", "calendar_type": "solar",
        "birth_date": "1990-05-15", "birth_time": "14:30", "relation": "self"}
CARD = tarot._card(tarot.DECK[19], False)  # 태양(불 → 화)


def test_known_case():
    # 경오 신사 경진 계미: 인성·관성이 많아 I, 편인·상관·편관이 많아 P, 금이 많아 T. 용신 화
    r = mbti.compute(NATAL, "INFP", CARD)
    assert r["saju_type"] == "INTP" and r["matches"] == 3
    assert [x["same"] for x in r["axes"]] == [True, True, False, True]
    assert r["axes"][2]["key"] == "mbti_axis:F:diff:1"
    assert r["temperament"] == "NF" and r["day_master"]["key"] == "mbti_el:금:NF:1"
    assert r["yong_element_ko"] == "화" and r["tarot"]["relation"] == "good"
    assert r["score"] == 78 + 3 * 3 + 6 and r["summary_key"] == "mbti_all:NF:화:1"


def test_without_mbti_uses_saju_type():
    r = mbti.compute(NATAL, None, CARD)
    assert r["type"] == "INTP" and r["matches"] is None and all(x["same"] for x in r["axes"])


def test_normalize():
    assert mbti.normalize(" enfp ") == "ENFP" and mbti.normalize(None) is None
    try:
        mbti.normalize("ABCD")
        raise AssertionError
    except ValueError:
        pass


def test_card_elements_cover_all_five():
    assert {mbti.card_element(c) for c in tarot.DECK} == {0, 1, 2, 3, 4}
    assert len(mbti.MAJOR_EL) == 22


def test_drafts_cover_every_key():
    rows = list(csv.DictReader(open(CSV, encoding="utf-8")))
    assert {r["key"] for r in rows} == set(mbti.all_keys()) and len(rows) == 84
    assert len({r["body"] for r in rows}) == 84
    for r in rows:
        assert 60 <= len(r["body"]) <= 260 and not any(w in r["body"] for w in BANNED), r["key"]


def test_api(client, auth, engine):
    pid = client.post("/api/v1/profiles", headers=auth, json=BASE).json()["id"]
    r = client.get(f"/api/v1/profiles/{pid}/mbti?type=infp", headers=auth)
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["mbti"] == "INFP" and j["saju_type"] == "INTP" and j["type_text"] is None
    with sessionmaker(engine)() as s:
        s.add(Content(category="fortune", key="mbti_type:INFP:1", body="정원사 문장", status="published", version=1))
        s.commit()
    j = client.get(f"/api/v1/profiles/{pid}/mbti?type=INFP", headers=auth).json()
    assert j["type_text"] == "정원사 문장"
    j = client.get(f"/api/v1/profiles/{pid}/mbti", headers=auth).json()
    assert j["mbti"] is None and j["type"] == "INTP"
    assert client.get(f"/api/v1/profiles/{pid}/mbti?type=XXXX", headers=auth).status_code == 422
    today = client.get("/api/v1/tarot/today", headers=auth).json()["cards"][0]
    assert today["code"] == j["tarot"]["code"]  # 오늘의 타로와 같은 카드
