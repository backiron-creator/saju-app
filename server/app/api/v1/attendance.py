"""출석하기: 하루 한 번(한국 날짜) 도장을 찍고, 달력과 연속 출석을 보여 준다. 찍으면 공짜 포인트(services/billing)."""

from __future__ import annotations

from datetime import date, timedelta

from fastapi import APIRouter, Depends, Query
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from ...core.errors import AppError
from ...db import get_db
from ...models import Attendance, User
from ...schemas import AttendanceOut
from ...services import billing
from ...services.fortune import today_kst
from ..deps import current_user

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
    return AttendanceOut(
        month=f"{y}-{m:02d}", days=[d for d in all_days if d.year == y and d.month == m], today=today,
        checked_today=last_end == today, streak=streak, best_streak=max((n for _, n in runs), default=0),
        total=len(all_days), message=message,
    )


@router.get("/me/attendance", response_model=AttendanceOut)
def get_attendance(month: str | None = Query(default=None, description="YYYY-MM, 없으면 이번 달"),
                   user: User = Depends(current_user), db: Session = Depends(get_db)):
    return _status(db, user, month)


@router.post("/me/attendance", response_model=AttendanceOut)
def check_in(user: User = Depends(current_user), db: Session = Depends(get_db)):
    today = today_kst()
    if db.get(Attendance, (user.id, today)) is not None:
        return _status(db, user, None, "오늘은 이미 출석했어요. 내일 또 만나요!")
    db.add(Attendance(user_id=user.id, day=today))
    try:
        db.flush()
    except IntegrityError:  # 두 번 눌러 동시에 들어온 경우
        db.rollback()
        return _status(db, user, None, "오늘은 이미 출석했어요. 내일 또 만나요!")
    out = _status(db, user, None)
    got = billing.attendance_reward(db, user, out.streak)
    db.commit()
    default = f"출석 완료! {out.streak}일 연속이에요." if out.streak > 1 else "출석 완료! 오늘도 좋은 하루 보내세요."
    out.message = MILESTONES.get(out.streak, default) + (f" 포인트 {got}P를 드렸어요." if got else "")
    out.points = got
    return out
