"""하루 세 번 운세 미션(services/missions.py, /me/missions)."""

from datetime import datetime

from app.services import missions

A = "/api/v1"


def _at(monkeypatch, h: int, d: int = 18):
    monkeypatch.setattr(missions, "now_kst", lambda: datetime(2026, 12, d, h, 30, tzinfo=missions.KST))


def _balance(client, auth) -> int:
    return client.get(f"{A}/me/wallet", headers=auth).json()["balance"]


def test_three_slots_and_all_bonus(client, auth, monkeypatch):
    start = _balance(client, auth)
    _at(monkeypatch, 9)
    r = client.get(f"{A}/me/missions", headers=auth).json()
    assert r["current"] == "morning" and [s["state"] for s in r["slots"]] == ["open", "later", "later"]
    assert r["slots"][0]["hours"] == "07:00 ~ 11:59"
    r = client.post(f"{A}/me/missions/morning", headers=auth).json()
    assert r["got"] == 1 and r["slots"][0]["state"] == "done" and "미션 완료" in r["message"]
    again = client.post(f"{A}/me/missions/morning", headers=auth).json()
    assert again["got"] == 0 and "이미" in again["message"]
    # 지금 시간대가 아니면 못 받음
    assert client.post(f"{A}/me/missions/night", headers=auth).status_code == 409
    assert client.post(f"{A}/me/missions/dawn", headers=auth).status_code == 404
    _at(monkeypatch, 13)
    assert client.post(f"{A}/me/missions/afternoon", headers=auth).json()["got"] == 1
    _at(monkeypatch, 23)
    r = client.post(f"{A}/me/missions/night", headers=auth).json()
    assert r["got"] == 1 + 2 and r["done"] == 3 and r["all_bonus_got"] and "세 번 모두" in r["message"]
    assert _balance(client, auth) == start + 5
    # 다음 날은 새로
    _at(monkeypatch, 8, d=19)
    r = client.get(f"{A}/me/missions", headers=auth).json()
    assert r["done"] == 0 and r["date"] == "2026-12-19"


def test_missed_slot_and_night_hours(client, auth, monkeypatch):
    _at(monkeypatch, 3)  # 새벽은 미션 없음
    r = client.get(f"{A}/me/missions", headers=auth).json()
    assert r["current"] is None and all(s["state"] == "later" for s in r["slots"])
    _at(monkeypatch, 19)
    r = client.get(f"{A}/me/missions", headers=auth).json()
    assert [s["state"] for s in r["slots"]] == ["missed", "missed", "open"]


def test_missions_need_login(client):
    assert client.get(f"{A}/me/missions").status_code == 401
