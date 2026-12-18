"""출석하기: 하루 한 번(한국 날짜) 도장을 찍고, 달력과 연속 출석을 보여 준다. 찍으면 공짜 포인트(services/billing).

오운완 이벤트(services/ounwan)가 켜져 있으면 앱이 오늘의 운세를 볼 때 via=fortune 으로 찍고, 연속 보상표를 쓴다.
"""

from __future__ import annotations

from datetime import date, timedelta

from fastapi import APIRouter, Depends, Query
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from ...core.errors import AppError
from ...db import get_db
from ...models import Attendance, PointLedger, User
from ...schemas import AttendanceIn, AttendanceOut, OunwanOut, OunwanReward
from ...services import billing, missions, ounwan
from ...services.fortune import today_kst
from ..deps import admin_user, current_user

router = APIRouter(tags=["attendance"])

MILESTONES = {3: "사흘 연속! 좋은 습관이 생기고 있어요.", 7: "일주일 연속 출석이에요. 대단해요!",
              14: "2주 연속! 꾸준함이 가장 큰 운이에요.", 30: "한 달 연속 출석! 정말 꾸준하시네요.",
              100: "100일 연속 출석이에요. 축하드려요!"}


def _runs(days: list[date]) -> list[tuple[date, int]]:
    """정렬된 날짜들 → (끝난 날, 길이) 연속 구간들"""
    runs: list[tuple[date, int]] = []
    for d in days:
        if runs and runs[-1][0] == d - timedelta(days=1):
            runs[-1] = (d, runs[-1][1] + 1)
        else:
            runs.append((d, 1))
    return runs


def _ounwan(db: Session, user: User, c: dict, today: date, streak: int, checked: bool, month_days: int) -> OunwanOut:
    via = db.scalar(select(Attendance.via).where(Attendance.user_id == user.id, Attendance.day == today))
    goal = c["month_goal_days"]
    return OunwanOut(
        active=ounwan.active(c, today), title=c["title"], start=c["start"], end=c["end"],
        milestones=c["milestones"], repeat=c["repeat"],
        # 오늘 아직이면 streak 은 어제까지라 left 에 오늘이 들어간다
        next=ounwan.next_milestone(c, streak),
        month_days=month_days, month_goal_days=goal, month_goal_points=c["month_goal_points"],
        month_goal_done=goal > 0 and month_days >= goal, today_via=via,
    )


def _status(db: Session, user: User, month: str | None, message: str | None = None) -> AttendanceOut:
    today = today_kst()
    if month is None:
        y, m = today.year, today.month
    else:
        try:
            y, m = (int(x) for x in month.split("-"))
            date(y, m, 1)
        except ValueError as e:
            raise AppError(422, "BAD_MONTH", "month 는 YYYY-MM 형식이어야 해요.") from e
    all_days = list(db.scalars(select(Attendance.day).where(Attendance.user_id == user.id).order_by(Attendance.day)))
    runs = _runs(all_days)
    last_end, last_len = runs[-1] if runs else (None, 0)
    streak = last_len if last_end in (today, today - timedelta(days=1)) else 0
    checked = last_end == today
    month_days = sum(1 for d in all_days if d.year == today.year and d.month == today.month)
    return AttendanceOut(
        month=f"{y}-{m:02d}", days=[d for d in all_days if d.year == y and d.month == m], today=today,
        checked_today=checked, streak=streak, best_streak=max((n for _, n in runs), default=0),
        total=len(all_days), message=message,
        ounwan=_ounwan(db, user, ounwan.config(db), today, streak, checked, month_days),
    )


@router.get("/me/attendance", response_model=AttendanceOut)
def get_attendance(month: str | None = Query(default=None, description="YYYY-MM, 없으면 이번 달"),
                   user: User = Depends(current_user), db: Session = Depends(get_db)):
    return _status(db, user, month)


@router.post("/me/attendance", response_model=AttendanceOut)
def check_in(body: AttendanceIn | None = None, user: User = Depends(current_user), db: Session = Depends(get_db)):
    """도장 찍기. 본문이 없으면 via=button(예전 앱). 오운완 앱은 오늘의 운세를 볼 때 {"via": "fortune"}."""
    via = (body or AttendanceIn()).via
    today = today_kst()
    if db.get(Attendance, (user.id, today)) is not None:
        return _status(db, user, None, "오늘은 이미 출석했어요. 내일 또 만나요!")
    db.add(Attendance(user_id=user.id, day=today, via=via))
    try:
        db.flush()
    except IntegrityError:  # 두 번 눌러 동시에 들어온 경우
        db.rollback()
        return _status(db, user, None, "오늘은 이미 출석했어요. 내일 또 만나요!")
    out = _status(db, user, None)
    c = ounwan.config(db)
    on = ounwan.active(c, today)
    daily = billing.attendance_reward(db, user, out.streak, streak_rule=not on)
    rewards = [OunwanReward(label="출석 포인트" if on else "출석·연속 포인트", points=daily)] if daily else []
    if on:
        rewards += [OunwanReward(label=t, points=p)
                    for t, p in ounwan.reward(db, user, c, out.streak, today, out.ounwan.month_days)]
    db.commit()
    got = sum(r.points for r in rewards)
    if on:
        head = f"오운완! {out.streak}일 연속 도장이에요." if out.streak > 1 else "오운완! 오늘의 운세 확인 도장을 찍었어요."
        out.message = head + (f" 포인트 {got}P를 드렸어요." if got else "")
    else:
        default = f"출석 완료! {out.streak}일 연속이에요." if out.streak > 1 else "출석 완료! 오늘도 좋은 하루 보내세요."
        out.message = MILESTONES.get(out.streak, default) + (f" 포인트 {got}P를 드렸어요." if got else "")
    out.points = got
    out.ounwan.rewards = rewards
    return out


# ---------- 하루 세 번 운세 미션 ----------

@router.get("/me/missions")
def get_missions(user: User = Depends(current_user), db: Session = Depends(get_db)):
    """오늘 오전·오후·밤 미션 현황(state: done·open·later·missed)."""
    return missions.status(db, user)


@router.post("/me/missions/{slot}")
def do_mission(slot: str, user: User = Depends(current_user), db: Session = Depends(get_db)):
    """지금 시간대 미션 완료(운세를 다 본 뒤 앱이 보냄). 같은 시간대는 한 번만 포인트."""
    return missions.complete(db, user, slot)


# ---------- 운영자: 오운완 이벤트 ----------

@router.get("/admin/ounwan")
def admin_ounwan(days: int = Query(14, ge=1, le=90), admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    """설정과 최근 날짜별 도장 수(오늘의 운세로 찍은 것 따로), 이번 달 이벤트 포인트."""
    today = today_kst()
    start = today - timedelta(days=days - 1)
    rows = db.execute(select(Attendance.day, Attendance.via, func.count()).where(Attendance.day >= start)
                      .group_by(Attendance.day, Attendance.via)).all()
    daily = {start + timedelta(days=i): {"total": 0, "fortune": 0} for i in range(days)}
    for d, via, n in rows:
        daily[d]["total"] += n
        if via == "fortune":
            daily[d]["fortune"] += n
    month_start = today.replace(day=1)
    pts = db.execute(select(PointLedger.kind, func.coalesce(func.sum(PointLedger.bonus), 0), func.count())
                     .where(PointLedger.kind.in_(("attendance", "streak", "ounwan", "mission")),
                            PointLedger.created_at >= month_start).group_by(PointLedger.kind)).all()
    c = ounwan.config(db)
    return {
        "settings": {**c, "missions": missions.config(db)}, "active": ounwan.active(c, today), "today": today.isoformat(),
        "daily": [{"date": d.isoformat(), **v} for d, v in daily.items()],
        "month_points": {k: {"points": int(p), "count": n} for k, p, n in pts},
    }


@router.put("/admin/ounwan")
def admin_put_ounwan(body: dict, admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    """바꿀 칸만 보낸다. 예: {"enabled": true, "milestones": [{"days": 3, "points": 3}], "month_goal_days": 20}"""
    ounwan.save_config(db, admin, body)
    from .admin import _audit
    _audit(db, admin, "ounwan.settings", "setting", "ounwan")
    db.commit()
    return admin_ounwan(14, admin, db)
