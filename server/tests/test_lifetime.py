import csv
from pathlib import Path

from sqlalchemy.orm import sessionmaker

from app.models import Content
from app.services import lifetime
from saju_engine import BirthInput, calculate
from saju_engine.constants import STEMS

CSV = Path(__file__).resolve().parents[1] / "content" / "lifetime_drafts.csv"
NATAL = calculate(BirthInput(1990, 5, 15, 14, 30, gender="male"))
BASE = {"nickname": "나", "gender": "male", "calendar_type": "solar",
        "birth_date": "1990-05-15", "birth_time": "14:30", "relation": "self"}
TEN = ["비견", "겁재", "식신", "상관", "편재", "정재", "편관", "정관", "편인", "정인"]
EL = ["목", "화", "토", "금", "수"]


def _rows():
    with CSV.open(encoding="utf-8") as f:
        return list(csv.DictReader(f))


def test_compute_known_case():
    lt = lifetime.compute(NATAL, 36.5)
    # 경금 일간, 금 3 · 목 0, 재성 0 · 관성 2(정관·편관), 일지 편인
    assert lt["keys"] == {"personality": "lifetime_dm:경", "wealth": "lifetime_field:재물:적음",
                          "career": "lifetime_field:직장·사업:보통", "love": "lifetime_love:인성",
                          "health": "lifetime_health:목"}
    assert [e["key"] for e in lt["elements"]] == ["lifetime_el:많음:금", "lifetime_el:없음:목"]
    assert len(lt["daeun"]) == 10 and lt["daeun"][0]["ganzhi"] == "임오"
    # 대운 시작 7.24세 → 36.5세는 세 번째(27.24~37.24)
    assert [d["order"] for d in lt["daeun"] if d["current"]] == [3]
    assert lt["peak"] == {"age": 37, "ganzhi": "을유"}


def test_csv_covers_every_key():
    keys = {r["key"] for r in _rows()}
    want = ({f"lifetime_dm:{s}" for s in STEMS}
            | {f"lifetime_el:{k}:{e}" for k in ("많음", "없음") for e in EL}
            | {f"lifetime_field:{f}:{lv}" for f in ("재물", "직장·사업") for lv in ("적음", "보통", "많음")}
            | {f"lifetime_love:{g}" for g in ("비겁", "식상", "재성", "관성", "인성")}
            | {f"lifetime_health:{e}" for e in EL + ["고름"]}
            | {f"lifetime_daeun:{t}:{g}" for t in TEN for g in "상중하"})
    assert want == keys
    from tests.test_fortune_drafts import BANNED
    for r in _rows():
        assert r["category"] == "fortune" and r["body"].endswith("요.") and 60 <= len(r["body"]) <= 300, r["key"]  # 2026-12-10 길고 부드럽게
        assert not any(w in r["body"] for w in BANNED), r["key"]


def test_api(client, auth, engine):
    pid = client.post("/api/v1/profiles", headers=auth, json=BASE).json()["id"]
    r = client.get(f"/api/v1/profiles/{pid}/lifetime", headers=auth).json()
    assert r["day_master"] == "경" and [s["field"] for s in r["sections"]] == [
        "personality", "wealth", "love", "career", "health"]
    assert all(s["text"] is None for s in r["sections"])  # 게시 전
    assert sum(d["current"] for d in r["daeun"]) == 1
    with sessionmaker(engine)() as s:
        s.add(Content(category="fortune", key="lifetime_dm:경", body="단단한 사람이에요.", status="published", version=1))
        s.commit()
    r = client.get(f"/api/v1/profiles/{pid}/lifetime", headers=auth).json()
    assert r["sections"][0]["text"] == "단단한 사람이에요."
    other = client.post("/api/v1/auth/signup", json={"email": "o@example.com", "password": "password123",
                                                      "birth_date": "1990-01-01",
                                                      "consents": {"terms": True, "privacy": True}}).json()
    assert client.get(f"/api/v1/profiles/{pid}/lifetime",
                      headers={"Authorization": f"Bearer {other['access_token']}"}).status_code == 404
