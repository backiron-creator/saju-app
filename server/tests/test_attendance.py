from datetime import date

from app.api.v1 import attendance


def test_check_in_streak_and_calendar(client, auth, monkeypatch):
    day = {"d": date(2026, 12, 29)}
    monkeypatch.setattr(attendance, "today_kst", lambda: day["d"])

    r = client.get("/api/v1/me/attendance", headers=auth).json()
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
