import pytest

from app.services import compatibility
from saju_engine import BirthInput, calculate

MINSU = calculate(BirthInput(1990, 5, 15, 14, 30, gender="male"))   # 경오년 경진일
JIEUN = calculate(BirthInput(1992, 1, 10, 9, 0, gender="female"))   # 신미년 을유일
BASE = {"nickname": "나", "gender": "male", "calendar_type": "solar",
        "birth_date": "1990-05-15", "birth_time": "14:30"}


def codes(r):
    return [it["code"] for it in r["items"]]


def test_rules_known_pair():
    r = compatibility.compute("민수", MINSU, "지은", JIEUN, "lover")
    # 경·을 천간합, 진·유 육합, 오·미 육합, 지은에게 없는 화를 민수가 2개
    assert codes(r) == ["day_stem:합", "day_branch:육합", "year_branch:육합", "elements:fill:fire"]
    assert r["items"][1]["points"] == 13.0  # 육합 10 × 연인 일지 1.3
    assert r["score"] == 98 and r["grade"] == "상"  # 계산값 86 → 화면 82 + (86 - 55) x 0.5
    assert "민수님(말띠)과 지은님(양띠)" in r["items"][2]["text"]
    assert all(it["effect"] == "good" for it in r["items"])


def test_symmetric_score_and_relation_weights():
    ab = compatibility.compute("민수", MINSU, "지은", JIEUN, "spouse")
    ba = compatibility.compute("지은", JIEUN, "민수", MINSU, "spouse")
    assert ab["score"] == ba["score"]
    assert ab["score"] != compatibility.compute("민수", MINSU, "지은", JIEUN, "business")["score"]


def test_clash_is_caution():
    # 1990-05-21 은 병술일: 경(금)이 병(화)에게 눌림(상극), 진·술 충
    other = calculate(BirthInput(1990, 5, 21, 12, 0, gender="female"))
    assert other["pillars"]["day"]["ganzhi"] == "병술"
    r = compatibility.compute("민수", MINSU, "수아", other, "friend")
    by = {it["code"]: it for it in r["items"]}
    assert by["day_stem:상극"]["effect"] == "caution"
    assert "수아님의 화(불) 기운이 민수님의 금(쇠) 기운" in by["day_stem:상극"]["text"]
    assert by["day_branch:충"]["points"] == -6.0  # 충 -10 × 친구 일지 0.6
    assert 0 <= r["score"] <= 100


def test_hour_unknown_note():
    other = calculate(BirthInput(1992, 1, 10, None, None, gender="female"))
    r = compatibility.compute("민수", MINSU, "지은", other, "family")
    assert any("6글자" in n for n in r["notes"])


def test_unknown_relation():
    with pytest.raises(ValueError):
        compatibility.compute("a", MINSU, "b", JIEUN, "enemy")


def _profile(client, auth, **kw):
    res = client.post("/api/v1/profiles", headers=auth, json={**BASE, **kw})
    assert res.status_code == 201, res.text
    return res.json()["id"]


def test_api_flow(client, auth, signup):
    me = _profile(client, auth, nickname="민수")
    her = _profile(client, auth, nickname="지은", relation="partner", gender="female",
                   birth_date="1992-01-10", birth_time="09:00")
    res = client.post("/api/v1/compatibility", headers=auth,
                      json={"profile_id": me, "partner_profile_id": her, "relation_type": "lover"})
    assert res.status_code == 200, res.text
    body = res.json()
    assert body["score"] == 98 and body["relation_label"] == "연인" and body["disclaimer"]
    rid = body["id"]

    # 다시 보면 같은 결과 한 줄
    again = client.post("/api/v1/compatibility", headers=auth,
                        json={"profile_id": me, "partner_profile_id": her, "relation_type": "lover"}).json()
    assert again["id"] == rid
    lst = client.get("/api/v1/compatibility", headers=auth).json()
    assert len(lst) == 1 and lst[0]["nicknames"] == ["민수", "지은"] and lst[0]["grade"] == "상"

    # 별칭을 바꾸면 다시 볼 때 문장에 반영
    client.patch(f"/api/v1/profiles/{her}", headers=auth, json={"nickname": "지은이"})
    assert "지은이님" in client.get(f"/api/v1/compatibility/{rid}", headers=auth).json()["items"][0]["text"]

    # 같은 프로필끼리, 남의 프로필, 남의 결과는 안 됨
    same = client.post("/api/v1/compatibility", headers=auth,
                       json={"profile_id": me, "partner_profile_id": me, "relation_type": "lover"})
    assert same.status_code == 422 and same.json()["error"]["code"] == "SAME_PROFILE"
    other = {"Authorization": "Bearer " + signup(email="other@example.com").json()["access_token"]}
    assert client.get(f"/api/v1/compatibility/{rid}", headers=other).status_code == 404
    theirs = _profile(client, other, nickname="남")
    assert client.post("/api/v1/compatibility", headers=auth, json={
        "profile_id": me, "partner_profile_id": theirs, "relation_type": "lover"}).status_code == 404

    # 프로필을 지우면 궁합 결과도 지워짐
    assert client.delete(f"/api/v1/profiles/{her}", headers=auth).status_code == 204
    assert client.get("/api/v1/compatibility", headers=auth).json() == []


def test_delete(client, auth):
    a = _profile(client, auth, nickname="가")
    b = _profile(client, auth, nickname="나", birth_date="1992-01-10")
    rid = client.post("/api/v1/compatibility", headers=auth,
                      json={"profile_id": a, "partner_profile_id": b, "relation_type": "friend"}).json()["id"]
    assert client.delete(f"/api/v1/compatibility/{rid}", headers=auth).status_code == 204
    assert client.get(f"/api/v1/compatibility/{rid}", headers=auth).status_code == 404
