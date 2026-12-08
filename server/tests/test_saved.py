from sqlalchemy.orm import Session

from app.models import Content
from app.services import fortune
from saju_engine import BirthInput, calculate
from datetime import date

BASE = {"nickname": "나", "gender": "male", "calendar_type": "solar",
        "birth_date": "1990-05-15", "birth_time": "14:30"}


def _profile(client, auth, **kw):
    r = client.post("/api/v1/profiles", headers=auth, json={**BASE, **kw})
    assert r.status_code == 201, r.text
    return r.json()["id"]


def test_save_fortune_keeps_snapshot(client, auth, engine):
    pid = _profile(client, auth)
    r = client.post("/api/v1/saved", headers=auth, json={
        "kind": "fortune", "profile_id": pid, "period": "week", "fortune_date": "2026-12-04"})
    assert r.status_code == 201, r.text
    saved = r.json()
    assert saved["title"] == "나 · 주간 운세" and saved["subtitle"] == "2026년 49주차"
    assert len(saved["snapshot"]["days"]) == 7 and saved["snapshot"]["nickname"] == "나"

    # 나중에 문장이 생겨도 저장한 결과는 그대로
    f = fortune.compute(calculate(BirthInput(1990, 5, 15, 14, 30, gender="male")), "week", date(2026, 12, 4))
    with Session(engine) as s:
        s.add(Content(category="fortune", key=f["content_keys"]["total"], body="새 문장", status="published"))
        s.commit()
    live = client.get(f"/api/v1/profiles/{pid}/fortunes?period=week&date=2026-12-04", headers=auth).json()
    assert live["sections"][0]["text"] == "새 문장"
    again = client.get(f"/api/v1/saved/{saved['id']}", headers=auth).json()
    assert again["snapshot"] == saved["snapshot"]

    lst = client.get("/api/v1/saved", headers=auth).json()
    assert [x["id"] for x in lst] == [saved["id"]] and "snapshot" not in lst[0]


def test_save_today_default_label(client, auth):
    pid = _profile(client, auth)
    r = client.post("/api/v1/saved", headers=auth, json={"kind": "fortune", "profile_id": pid, "period": "day"})
    t = fortune.today_kst()
    assert r.json()["subtitle"] == f"{t.year}년 {t.month}월 {t.day}일"


def test_save_compat_and_delete(client, auth):
    a = _profile(client, auth, nickname="민수")
    b = _profile(client, auth, nickname="지은", gender="female", birth_date="1992-01-10", birth_time="09:00")
    cid = client.post("/api/v1/compatibility", headers=auth, json={
        "profile_id": a, "partner_profile_id": b, "relation_type": "lover"}).json()["id"]
    r = client.post("/api/v1/saved", headers=auth, json={"kind": "compat", "compatibility_id": cid})
    assert r.status_code == 201, r.text
    s = r.json()
    assert s["title"] == "민수 · 지은 궁합" and s["subtitle"] == "연인 · 86점 상"
    assert s["snapshot"]["score"] == 86 and s["snapshot"]["items"]

    # 궁합 결과를 지워도 저장본은 남음
    client.delete(f"/api/v1/compatibility/{cid}", headers=auth)
    assert client.get(f"/api/v1/saved/{s['id']}", headers=auth).status_code == 200

    assert client.delete(f"/api/v1/saved/{s['id']}", headers=auth).status_code == 204
    assert client.get(f"/api/v1/saved/{s['id']}", headers=auth).status_code == 404


def test_profile_delete_removes_saved(client, auth):
    a = _profile(client, auth, nickname="가")
    b = _profile(client, auth, nickname="나", birth_date="1992-01-10")
    client.post("/api/v1/saved", headers=auth, json={"kind": "fortune", "profile_id": a, "period": "year"})
    cid = client.post("/api/v1/compatibility", headers=auth, json={
        "profile_id": a, "partner_profile_id": b, "relation_type": "friend"}).json()["id"]
    client.post("/api/v1/saved", headers=auth, json={"kind": "compat", "compatibility_id": cid})
    client.post("/api/v1/saved", headers=auth, json={"kind": "fortune", "profile_id": b, "period": "day"})
    assert len(client.get("/api/v1/saved", headers=auth).json()) == 3
    client.delete(f"/api/v1/profiles/{b}", headers=auth)  # b 가 들어간 궁합·운세 저장본이 지워짐
    left = client.get("/api/v1/saved", headers=auth).json()
    assert [x["title"] for x in left] == ["가 · 연간 운세"]


def test_errors_and_ownership(client, auth, signup):
    pid = _profile(client, auth)
    bad = client.post("/api/v1/saved", headers=auth, json={"kind": "fortune", "profile_id": pid})
    assert bad.status_code == 422 and bad.json()["error"]["code"] == "INVALID_SAVE"
    assert client.post("/api/v1/saved", headers=auth, json={"kind": "compat"}).status_code == 422
    sid = client.post("/api/v1/saved", headers=auth, json={
        "kind": "fortune", "profile_id": pid, "period": "day"}).json()["id"]
    other = {"Authorization": "Bearer " + signup(email="o@example.com").json()["access_token"]}
    assert client.get(f"/api/v1/saved/{sid}", headers=other).status_code == 404
    assert client.delete(f"/api/v1/saved/{sid}", headers=other).status_code == 404
    assert client.post("/api/v1/saved", headers=other, json={
        "kind": "fortune", "profile_id": pid, "period": "day"}).status_code == 404


def test_limit(client, auth, monkeypatch):
    from app.core import config
    monkeypatch.setattr(config.get_settings(), "max_saved", 2)
    pid = _profile(client, auth)
    for _ in range(2):
        assert client.post("/api/v1/saved", headers=auth, json={
            "kind": "fortune", "profile_id": pid, "period": "day"}).status_code == 201
    r = client.post("/api/v1/saved", headers=auth, json={"kind": "fortune", "profile_id": pid, "period": "day"})
    assert r.status_code == 409 and r.json()["error"]["code"] == "SAVED_LIMIT"
