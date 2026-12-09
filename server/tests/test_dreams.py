import csv
from pathlib import Path

from sqlalchemy.orm import Session

from app.api.v1.dreams import CATEGORIES
from app.models import Content
from tests.test_fortune_drafts import BANNED

CSV = Path(__file__).resolve().parents[1] / "content" / "dream_drafts.csv"


def _rows():
    return list(csv.DictReader(open(CSV, encoding="utf-8")))


def test_drafts():
    rows = _rows()
    assert len(rows) >= 100 and len({r["key"] for r in rows}) == len(rows)
    for r in rows:
        assert r["category"] == "dream"
        _, cat, kw = r["key"].split(":", 2)
        assert cat in CATEGORIES and kw
        assert 10 <= len(r["body"]) <= 150 and not any(w in r["body"] for w in BANNED), r["key"]


def test_search(client, engine):
    with Session(engine) as s:
        for r in _rows():
            s.add(Content(category="dream", key=r["key"], body=r["body"], status="published", version=1))
        s.add(Content(category="dream", key="dream:동물:검수전", body="아직 초안인 풀이예요.", status="draft", version=1))
        s.commit()
    all_ = client.get("/api/v1/dreams").json()
    assert len(all_["items"]) == 100 and all_["categories"] == CATEGORIES
    assert all(i["keyword"] != "검수전" for i in all_["items"])
    pig = client.get("/api/v1/dreams", params={"q": "돼지꿈"}).json()["items"]
    assert pig[0]["keyword"] == "돼지"
    water = client.get("/api/v1/dreams", params={"q": "물"}).json()["items"]
    assert water[0]["keyword"] == "물" and {"물고기", "홍수"} <= {i["keyword"] for i in water}  # 홍수는 풀이에 "물이"
    animals = client.get("/api/v1/dreams", params={"category": "동물"}).json()["items"]
    assert animals and all(i["category"] == "동물" for i in animals)
    assert client.get("/api/v1/dreams", params={"q": "없는말"}).json()["items"] == []
