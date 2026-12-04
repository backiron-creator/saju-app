from sqlalchemy import select
from sqlalchemy.orm import Session

from app.models import Profile, SajuResult

BASE = {"nickname": "나", "gender": "male", "calendar_type": "solar",
        "birth_date": "1990-05-15", "birth_time": "14:30"}


def test_create_computes_saju(client, auth, engine):
    r = client.post("/api/v1/profiles", json=BASE, headers=auth)
    assert r.status_code == 201, r.text
    p = r.json()
    assert p["birth_date"] == "1990-05-15" and p["hour_unknown"] is False
    assert [p["pillars"][k]["ganzhi"] for k in ("year", "month", "day", "hour")] == ["경오", "신사", "경진", "계미"]
    s = client.get(f"/api/v1/profiles/{p['id']}/saju", headers=auth).json()
    assert s["calc_version"] and s["result"]["daeun"]["start_age"] == 7
    with Session(engine) as db:
        row = db.scalar(select(Profile))
        assert b"1990" not in row.birth_enc  # 생년월일은 암호화되어 저장
        assert len(db.scalar(select(SajuResult)).input_hash) == 64


def test_lunar_and_unknown_time(client, auth):
    r = client.post("/api/v1/profiles", headers=auth, json={
        **BASE, "calendar_type": "lunar", "is_leap_month": True, "birth_date": "2023-02-10", "birth_time": None})
    assert r.status_code == 201
    assert r.json()["hour_unknown"] is True and r.json()["pillars"]["hour"] is None


def test_invalid_birth_is_rejected_before_saving(client, auth):
    for bad in ({"birth_date": "2060-01-01", "calendar_type": "lunar"},
                {"birth_date": "2023-02-30"},
                {"birth_date": "2024-02-01", "calendar_type": "lunar", "is_leap_month": True}):
        r = client.post("/api/v1/profiles", headers=auth, json={**BASE, **bad})
        assert r.status_code == 422 and r.json()["error"]["code"] == "INVALID_BIRTH", bad
    r = client.post("/api/v1/profiles", headers=auth, json={**BASE, "birth_time": "25:00"})
    assert r.status_code == 422 and "1990" not in r.text  # 입력값을 되돌려 보내지 않음
    assert client.get("/api/v1/profiles", headers=auth).json() == []


def test_profile_limit(client, auth):
    for i in range(10):
        assert client.post("/api/v1/profiles", headers=auth, json={**BASE, "nickname": f"p{i}"}).status_code == 201
    r = client.post("/api/v1/profiles", headers=auth, json=BASE)
    assert r.status_code == 409 and r.json()["error"]["message"] == "프로필은 최대 10개까지 등록할 수 있어요."


def test_update_recomputes_and_keeps_history(client, auth, engine):
    pid = client.post("/api/v1/profiles", json=BASE, headers=auth).json()["id"]
    r = client.patch(f"/api/v1/profiles/{pid}", headers=auth, json={"nickname": "새 이름"})
    assert r.json()["nickname"] == "새 이름"
    r = client.patch(f"/api/v1/profiles/{pid}", headers=auth, json={"birth_time": None})
    assert r.json()["hour_unknown"] is True and r.json()["pillars"]["hour"] is None
    with Session(engine) as db:
        assert len(db.scalars(select(SajuResult)).all()) == 2  # 덮어쓰지 않고 쌓음
    # 처음 입력으로 되돌리면 이미 있는 결과를 다시 씀
    client.patch(f"/api/v1/profiles/{pid}", headers=auth, json={"birth_time": "14:30"})
    with Session(engine) as db:
        assert len(db.scalars(select(SajuResult)).all()) == 2
    assert client.get(f"/api/v1/profiles/{pid}/saju", headers=auth).json()["result"]["pillars"]["hour"]


def test_delete_cascades(client, auth, engine):
    pid = client.post("/api/v1/profiles", json=BASE, headers=auth).json()["id"]
    assert client.delete(f"/api/v1/profiles/{pid}", headers=auth).status_code == 204
    with Session(engine) as db:
        assert db.scalars(select(SajuResult)).all() == []
    assert client.get(f"/api/v1/profiles/{pid}/saju", headers=auth).status_code == 404


def test_cannot_touch_other_users_profile(client, auth, signup):
    pid = client.post("/api/v1/profiles", json=BASE, headers=auth).json()["id"]
    other = signup(email="other@example.com").json()
    h2 = {"Authorization": f"Bearer {other['access_token']}"}
    assert client.get(f"/api/v1/profiles/{pid}/saju", headers=h2).status_code == 404
    assert client.patch(f"/api/v1/profiles/{pid}", headers=h2, json={"nickname": "x"}).status_code == 404
    assert client.delete(f"/api/v1/profiles/{pid}", headers=h2).status_code == 404
    assert client.get("/api/v1/profiles", headers=h2).json() == []
