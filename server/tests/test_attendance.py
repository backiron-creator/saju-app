from datetime import date

from app.api.v1 import attendance
from app.services import ounwan


def _off(monkeypatch):
    base = ounwan.defaults()
    monkeypatch.setattr(ounwan, "defaults", lambda: {**base, "enabled": False})


def test_check_in_streak_and_calendar(client, auth, monkeypatch):
    _off(monkeypatch)
    day = {"d": date(2026, 12, 29)}
    monkeypatch.setattr(attendance, "today_kst", lambda: day["d"])

    r = client.get("/api/v1/me/attendance", headers=auth).json()
    assert r.pop("ounwan")["active"] is False
    assert r == {"month": "2026-12", "days": [], "today": "2026-12-29", "checked_today": False, "streak": 0,
                 "best_streak": 0, "total": 0, "message": None, "points": 0}
    r = client.post("/api/v1/me/attendance", headers=auth).json()
    assert r["checked_today"] and r["streak"] == 1 and r["message"].startswith("출석 완료")
    assert client.post("/api/v1/me/attendance", headers=auth).json()["message"].startswith("오늘은 이미")

    for d in (30, 31):
        day["d"] = date(2026, 12, d)
        r = client.post("/api/v1/me/attendance", headers=auth).json()
    assert r["streak"] == 3 and r["message"].startswith("사흘 연속")
    day["d"] = date(2027, 1, 1)
    r = client.get("/api/v1/me/attendance", headers=auth).json()
    assert r["streak"] == 3 and not r["checked_today"] and r["days"] == []  # 아직 안 찍었어도 어제까지 이어짐
    r = client.get("/api/v1/me/attendance?month=2026-12", headers=auth).json()
    assert r["days"] == ["2026-12-29", "2026-12-30", "2026-12-31"]

    day["d"] = date(2027, 1, 3)  # 하루 건너뜀 → 끊김
    r = client.post("/api/v1/me/attendance", headers=auth).json()
    assert r["streak"] == 1 and r["best_streak"] == 3 and r["total"] == 4
    assert client.get("/api/v1/me/attendance?month=2027-13", headers=auth).status_code == 422
    assert client.get("/api/v1/me/attendance").status_code == 401


def test_milestone_math():
    c = {"milestones": [{"days": 3, "points": 3}, {"days": 7, "points": 7}], "repeat": True}
    assert ounwan.milestone_for(c, 3)["points"] == 3 and ounwan.milestone_for(c, 4) is None
    assert ounwan.milestone_for(c, 10)["points"] == 3 and ounwan.milestone_for(c, 14)["points"] == 7  # 다시 돌기
    assert ounwan.next_milestone(c, 0) == {"days": 3, "points": 3, "left": 3}
    assert ounwan.next_milestone(c, 3) == {"days": 7, "points": 7, "left": 4}
    assert ounwan.next_milestone(c, 7) == {"days": 10, "points": 3, "left": 3}
    c["repeat"] = False
    assert ounwan.milestone_for(c, 10) is None and ounwan.next_milestone(c, 7) is None


def test_ounwan_fortune_stamp_rewards(client, auth, signup, engine, monkeypatch):
    from sqlalchemy import select
    from sqlalchemy.orm import Session

    from app.models import User

    tokens = signup(email="admin@example.com").json()
    with Session(engine) as s:
        s.scalar(select(User).where(User.email == "admin@example.com")).role = "admin"
        s.commit()
    admin = {"Authorization": f"Bearer {tokens['access_token']}"}
    A = "/api/v1"
    r = client.put(f"{A}/admin/ounwan", headers=admin, json={
        "milestones": [{"days": 3, "points": 5}, {"days": 2, "points": 2}], "month_goal_days": 4,
        "month_goal_points": 10, "title": "오운완 챌린지"}).json()
    assert r["active"] and [m["days"] for m in r["settings"]["milestones"]] == [2, 3]  # 일수 순으로 정렬
    for bad in ({"milestones": [{"days": 0, "points": 1}]}, {"start": "2027-02-01", "end": "2027-01-01"},
                {"milestones": [{"days": 2, "points": 1}, {"days": 2, "points": 3}]}, {"title": ""}):
        assert client.put(f"{A}/admin/ounwan", headers=admin, json=bad).status_code == 422
    assert client.put(f"{A}/admin/ounwan", headers=auth, json={"enabled": False}).status_code == 403

    day = {"d": date(2027, 1, 1)}
    monkeypatch.setattr(attendance, "today_kst", lambda: day["d"])
    g = client.get(f"{A}/me/attendance", headers=auth).json()["ounwan"]
    assert g["active"] and g["next"] == {"days": 2, "points": 2, "left": 2} and g["today_via"] is None

    r = client.post(f"{A}/me/attendance", headers=auth, json={"via": "fortune"}).json()
    assert r["message"].startswith("오운완!") and r["points"] == 1 and r["ounwan"]["today_via"] == "fortune"
    day["d"] = date(2027, 1, 2)
    r = client.post(f"{A}/me/attendance", headers=auth, json={"via": "fortune"}).json()
    assert r["points"] == 1 + 2 and r["ounwan"]["next"] == {"days": 3, "points": 5, "left": 1}
    day["d"] = date(2027, 1, 3)
    r = client.post(f"{A}/me/attendance", headers=auth).json()  # 예전 앱(버튼)도 그대로 받는다
    assert r["points"] == 1 + 5 and r["ounwan"]["today_via"] == "button"
    day["d"] = date(2027, 1, 4)
    r = client.post(f"{A}/me/attendance", headers=auth, json={"via": "fortune"}).json()
    # 연속 4일 = 다시 돌아 1일째(보상 없음), 이달 4일 목표 달성 10P
    assert r["points"] == 1 + 10 and r["ounwan"]["month_goal_done"]
    assert [x["points"] for x in r["ounwan"]["rewards"]] == [1, 10]
    day["d"] = date(2027, 1, 6)
    r = client.post(f"{A}/me/attendance", headers=auth, json={"via": "fortune"}).json()
    assert r["streak"] == 1 and r["points"] == 1  # 이달 목표 보상은 한 번만
    assert client.post(f"{A}/me/attendance", headers=auth, json={"via": "x"}).status_code == 422

    st = client.get(f"{A}/admin/ounwan?days=7", headers=admin).json()
    assert len(st["daily"]) == 7 and st["daily"][-1] == {"date": "2027-01-06", "total": 1, "fortune": 1}
    assert {"date": "2027-01-03", "total": 1, "fortune": 0} in st["daily"]
    w = client.get(f"{A}/me/wallet", headers=auth).json()
    assert w["balance"] == 30 + 5 + 2 + 5 + 10

    # 기간이 끝나면 이벤트 보상 없이 예전 규칙
    client.put(f"{A}/admin/ounwan", headers=admin, json={"end": "2027-01-06"})
    day["d"] = date(2027, 1, 7)
    r = client.post(f"{A}/me/attendance", headers=auth).json()
    assert not r["ounwan"]["active"] and r["message"].startswith("출석 완료")
