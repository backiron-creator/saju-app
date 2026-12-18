"""심리풀이(services/psych.py, /psych)."""

from collections import Counter

from app.services import psych


def test_every_test_is_balanced():
    ts = psych.tests()
    assert len(ts) == 8 and len({t["id"] for t in ts}) == 8
    for t in ts:
        assert len(t["questions"]) == 6 and len(t["results"]) == 4
        c = Counter(o["type"] for q in t["questions"] for o in q["options"])
        assert c == {0: 3, 1: 3, 2: 3, 3: 3}, t["id"]
        for r in t["results"]:
            assert 120 <= len(r["body"]) <= 400 and r["tip"].endswith("요."), (t["id"], r["name"])


def test_every_type_is_reachable():
    for t in psych.tests():
        seen = set()
        for n in range(64):
            seen.add(psych.result(t, [(n >> i) & 1 for i in range(6)])["type"])
        assert seen == {0, 1, 2, 3}, t["id"]


def test_api(client):
    j = client.get("/api/v1/psych").json()
    assert [t["id"] for t in j["tests"]][0] == "routine" and j["tests"][0]["count"] == 6
    q = client.get("/api/v1/psych/routine").json()
    assert len(q["questions"]) == 6 and len(q["questions"][0]["options"]) == 2
    r = client.post("/api/v1/psych/routine/result", json={"answers": [0, 0, 0, 0, 0, 0]}).json()
    assert r["name"] == "아침형 설계자" and sum(s["percent"] for s in r["share"]) in (99, 100, 101)
    assert client.post("/api/v1/psych/routine/result", json={"answers": [0, 1]}).status_code == 422
    assert client.get("/api/v1/psych/nope").status_code == 404
