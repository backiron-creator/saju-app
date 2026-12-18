"""하루 세 번 운세 미션: 오전(07~12시)·오후(12~18시)·밤(18~24시) 시간대마다 운세를 한 번 보면 포인트.

- 2026-12-18 점신 '혜택' 화면의 시간대 미션 범위를 참고(이름·문구는 따로 씀).
- 앱이 오늘의 운세를 다 불러오면 지금 시간대로 POST /me/missions/{slot} 을 보낸다. 지금 시간대만 받을 수 있다.
- 따로 표를 두지 않고 포인트 장부(kind=mission, ref=mission:<날짜>:<시간대>)로 한 번만 주게 막는다.
- 기본값은 rules/ounwan.json 의 missions, 운영자 웹(오운완 설정)에서 바꾼 값(app_settings.ounwan.missions)이 이긴다.
"""

from __future__ import annotations

from datetime import date, datetime, timedelta, timezone

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..core.errors import AppError
from ..models import AppSetting, PointLedger, User

KST = timezone(timedelta(hours=9))
SLOTS = [("morning", "오전 운세", 7, 12), ("afternoon", "오후 운세", 12, 18), ("night", "밤 운세", 18, 24)]
DEFAULT = {"enabled": True, "points": 1, "all_bonus": 2}


def config(db: Session) -> dict:
    from .ounwan import defaults

    c = dict(DEFAULT)
    c.update(defaults().get("missions") or {})
    row = db.get(AppSetting, "ounwan")
    if row and isinstance(row.value.get("missions"), dict):
        c.update({k: v for k, v in row.value["missions"].items() if k in DEFAULT})
    return c


def now_kst() -> datetime:
    return datetime.now(KST)


def slot_at(t: datetime) -> str | None:
    return next((k for k, _, a, b in SLOTS if a <= t.hour < b), None)


def _ref(day: date, slot: str) -> str:
    return f"mission:{day.isoformat()}:{slot}"


def status(db: Session, user: User, t: datetime | None = None) -> dict:
    t = t or now_kst()
    day = t.date()
    c = config(db)
    refs = set(db.scalars(select(PointLedger.ref).where(PointLedger.user_id == user.id,
                                                        PointLedger.ref.like(f"mission:{day.isoformat()}:%"))))
    cur = slot_at(t)
    slots = []
    for k, label, a, b in SLOTS:
        done = _ref(day, k) in refs
        state = "done" if done else "open" if k == cur else "later" if a > t.hour else "missed"
        slots.append({"slot": k, "label": label, "hours": f"{a:02d}:00 ~ {b - 1:02d}:59", "state": state,
                      "points": c["points"]})
    n = sum(s["state"] == "done" for s in slots)
    return {"date": day.isoformat(), "enabled": bool(c["enabled"]), "current": cur, "slots": slots, "done": n,
            "all_bonus": c["all_bonus"], "all_bonus_got": f"mission:{day.isoformat()}:all" in refs}


def complete(db: Session, user: User, slot: str, t: datetime | None = None) -> dict:
    """지금 시간대 미션 완료. 이미 했으면 그대로 현황만. 돌려주는 값에 got(받은 포인트)·message."""
    from . import billing

    t = t or now_kst()
    c = config(db)
    if slot not in {k for k, *_ in SLOTS}:
        raise AppError(404, "NO_MISSION", "없는 미션이에요.")
    if not c["enabled"]:
        raise AppError(409, "MISSION_OFF", "지금은 시간대 미션을 쉬고 있어요.")
    if slot_at(t) != slot:
        raise AppError(409, "MISSION_NOT_NOW", "지금은 이 시간대 미션을 할 수 없어요.")
    day = t.date()
    got = 0
    label = next(lb for k, lb, *_ in SLOTS if k == slot)
    if db.scalar(select(PointLedger.id).where(PointLedger.user_id == user.id, PointLedger.ref == _ref(day, slot))
                 .limit(1)) is None:
        billing.add(db, user.id, "mission", bonus=c["points"], memo=f"{label} 미션", ref=_ref(day, slot))
        got += c["points"]
        db.flush()
        s = status(db, user, t)
        if s["done"] == len(SLOTS) and c["all_bonus"] > 0 and not s["all_bonus_got"]:
            billing.add(db, user.id, "mission", bonus=c["all_bonus"], memo="하루 세 번 운세 모두 완료",
                        ref=f"mission:{day.isoformat()}:all")
            got += c["all_bonus"]
    db.commit()
    s = status(db, user, t)
    if got:
        msg = f"{label} 미션 완료! {got}P를 드렸어요."
        if s["done"] == len(SLOTS):
            msg = f"오늘 세 번 모두 봤어요! {got}P를 드렸어요."
    else:
        msg = f"{label} 미션은 이미 했어요."
    return {**s, "got": got, "message": msg}
