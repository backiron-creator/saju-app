import csv
from pathlib import Path

from sqlalchemy.orm import Session

from app.api.v1.dreams import CATEGORIES
from app.services.dream_search import load_words
from app.models import Content
from tests.test_fortune_drafts import BANNED

CSV = Path(__file__).resolve().parents[1] / "content" / "dream_drafts.csv"


def _rows():
    return list(csv.DictReader(open(CSV, encoding="utf-8")))


def test_drafts():
    rows = _rows()
    assert len(rows) >= 250 and len({r["key"] for r in rows}) == len(rows)
    for r in rows:
        assert r["category"] == "dream"
        _, cat, kw = r["key"].split(":", 2)
        assert cat in CATEGORIES and kw
        assert 100 <= len(r["body"]) <= 700 and not any(w in r["body"] for w in BANNED), r["key"]
    # 검색 사전은 모든 항목을 덮고, 함께 보기는 있는 항목만 가리킨다
    words = load_words()
    kws = {r["key"].split(":", 2)[2] for r in rows}
    assert set(words) == kws
    assert all(set(w["related"]) <= kws for w in words.values())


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
    assert water[0]["keyword"] == "물" and {"물고기", "홍수"} <= {i["keyword"] for i in water}  # 홍수는 함께 보기
    animals = client.get("/api/v1/dreams", params={"category": "동물"}).json()["items"]
    assert animals and all(i["category"] == "동물" for i in animals)
    assert client.get("/api/v1/dreams", params={"q": "외계인"}).json()["items"] == []


def _search(client, q):
    return client.get("/api/v1/dreams", params={"q": q}).json()


def test_sentence_search(client, engine):
    """문장을 넣어도 그 안의 낱말(조사·어미를 떼고)과 같은 뜻의 말로 찾는다."""
    with Session(engine) as s:
        for r in _rows():
            s.add(Content(category="dream", key=r["key"], body=r["body"], status="published", version=1))
        s.commit()
    for q in ("어제 앞산에 불이난 꿈", "어제 앞산에 불이 난 꿈", "앞산에 불났어요"):
        res = _search(client, q)
        assert res["words"] == ["산", "불"], q
        top = [i["keyword"] for i in res["items"][:2]]
        assert set(top) == {"산", "불"}, q
        assert res["items"][0]["match"] == "direct"
        assert "연기" in [i["keyword"] for i in res["items"] if i["match"] == "related"]  # 불과 함께 보기
    assert _search(client, "산불 꿈")["words"] == ["불"]  # 산불 → 불
    assert _search(client, "화재가 난 꿈")["words"] == ["불"]
    assert _search(client, "이가 빠졌어요")["words"] == ["이가 빠지는"]
    assert _search(client, "하늘을 날았어요")["words"] == ["하늘을 나는"]
    assert _search(client, "전남친이랑 헤어지는 꿈")["words"] == ["옛 애인", "이별하는"]
    assert _search(client, "뱀한테 물렸어요")["words"] == ["뱀"]
    assert _search(client, "고양이가 집에 들어왔어")["words"] == ["고양이", "집"]
    # 한 글자 낱말이 엉뚱한 낱말 속에서 걸리지 않는다
    assert "말" not in _search(client, "친구가 말했다")["words"]
    assert "물" not in _search(client, "동물원에 갔어")["words"]
    assert "해" not in _search(client, "피해를 봤어")["words"]
    assert _search(client, "외계인")["items"] == []
