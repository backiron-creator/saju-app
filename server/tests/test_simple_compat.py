"""가볍게 보는 궁합(services/simple_compat.py, /simple-compat)."""

import csv
from pathlib import Path

from sqlalchemy.orm import sessionmaker

from app.models import Content
from app.services import simple_compat as sc

CSV = Path(__file__).resolve().parents[1] / "content" / "simple_compat_drafts.csv"


def test_categories():
    # 쥐(0)·용(4)·원숭이(8) 삼합, 쥐·소 육합, 쥐·말 충, 쥐·양 원진
    assert sc.tti_category(0, 4) == "삼합" and sc.tti_category(0, 1) == "육합"
    assert sc.tti_category(0, 6) == "충" and sc.tti_category(0, 7) == "원진" and sc.tti_category(3, 3) == "같은띠"
    assert sc.star_category(0, 4) == "같은원소" and sc.star_category(0, 2) == "어울림"  # 양·사자, 양·쌍둥이
    assert sc.star_category(0, 3) == "긴장" and sc.star_category(0, 1) == "보통"


def test_every_pair_has_text_and_good_scores():
    with CSV.open(encoding="utf-8") as f:
        have = {r["key"].rsplit(":", 1)[0] for r in csv.DictReader(f)}
    scores = []
    for kind, names in sc.KINDS.items():
        for a in range(len(names)):
            for b in range(len(names)):
                r = sc.compute(kind, a, b)
                assert r["key"] in have, r["key"]
                assert r == {**sc.compute(kind, b, a), "a": a, "b": b, "label": r["label"]}  # 순서 바꿔도 같은 점수
                scores.append(r["score"])
    assert 80 <= sum(scores) / len(scores) <= 90 and min(scores) >= 70


def test_api(client, engine):
    with sessionmaker(engine)() as s:
        s.add(Content(category="fortune", key="simple_compat:tti:삼합:1", body="삼합 풀이", status="published", version=1))
        s.commit()
    j = client.get("/api/v1/simple-compat", params={"kind": "tti", "a": 0, "b": 4}).json()
    assert j["category"] == "삼합" and j["text"] == "삼합 풀이" and j["label"] == "쥐띠 · 용띠"
    assert client.get("/api/v1/simple-compat", params={"kind": "blood", "a": 0, "b": 9}).status_code == 422
    assert client.get("/api/v1/simple-compat/options").json()["blood"] == ["A", "B", "O", "AB"]
