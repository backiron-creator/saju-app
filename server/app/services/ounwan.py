"""오운완(오늘의 운세 완료) 출석 이벤트.

- 오늘의 운세를 보면 앱이 POST /me/attendance {"via": "fortune"} 로 도장을 찍는다(하루 한 번, 한국 날짜).
- 하루 출석 포인트는 결제 설정(billing bonus.attendance) 그대로. 이벤트가 켜져 있으면 결제 설정의
  '연속 N일마다' 보너스 대신 여기 연속 보상표(milestones)와 이달 목표 보상을 준다.
- repeat 이 켜져 있으면 마지막 단계(예: 30일)를 넘긴 뒤 표를 처음부터 다시 돈다(31일째 = 1일째, 33일째 = 3일째 보상).
- 기본값은 rules/ounwan.json, 운영자 웹에서 바꾼 값(app_settings.ounwan)이 이긴다.
"""

from __future__ import annotations

import copy
import json
from datetime import date
from functools import lru_cache
from pathlib import Path

from sqlalchemy import select
from sqlalchemy.orm import Session

from ..core.errors import AppError
from ..models import AppSetting, PointLedger, User

RULES = Path(__file__).resolve().parent.parent / "rules" / "ounwan.json"
KEYS = ("enabled", "title", "start", "end", "milestones", "repeat", "month_goal_days", "month_goal_points")


@lru_cache
def defaults() -> dict:
    d = json.loads(RULES.read_text(encoding="utf-8"))
    d.pop("_doc", None)
    d.pop("missions", None)  # 시간대 미션 설정은 services/missions 가 따로 읽는다
    return d


def config(db: Session) -> dict:
    c = copy.deepcopy(defaults())
    row = db.get(AppSetting, "ounwan")
    if row:
        c.update({k: v for k, v in row.value.items() if k in KEYS})
    return c


def _int(v, name: str, lo: int = 0, hi: int = 100_000) -> int:
    if not isinstance(v, int) or isinstance(v, bool) or v < lo or v > hi:
        raise AppError(422, "BAD_NUMBER", f"{name} 은 {lo}~{hi} 사이의 정수여야 해요.")
    return v


def _day(v, name: str) -> str | None:
    if v in (None, ""):
        return None
    try:
        return date.fromisoformat(v).isoformat()
    except (TypeError, ValueError) as e:
        raise AppError(422, "BAD_DATE", f"{name} 은 YYYY-MM-DD 형식이어야 해요.") from e


def save_config(db: Session, admin: User, body: dict) -> dict:
    """운영자 웹 저장. 보낸 칸만 바꾼다."""
    o = dict(row.value) if (row := db.get(AppSetting, "ounwan")) else {}
    if "enabled" in body:
        o["enabled"] = bool(body["enabled"])
    if "repeat" in body:
        o["repeat"] = bool(body["repeat"])
    if "title" in body:
        t = str(body["title"] or "").strip()
        if not 1 <= len(t) <= 30:
            raise AppError(422, "BAD_TITLE", "이벤트 이름은 1~30자로 적어 주세요.")
        o["title"] = t
    for k, name in (("start", "시작일"), ("end", "종료일")):
        if k in body:
            o[k] = _day(body[k], name)
    s, e = o.get("start", defaults()["start"]), o.get("end", defaults()["end"])
    if s and e and s > e:
        raise AppError(422, "BAD_PERIOD", "종료일이 시작일보다 빨라요.")
    if "milestones" in body:
        ms = body["milestones"]
        if not isinstance(ms, list) or len(ms) > 20:
            raise AppError(422, "BAD_MILESTONES", "연속 보상은 20단계까지 넣을 수 있어요.")
        out = sorted(({"days": _int(m.get("days"), "연속 일수", 1, 1000), "points": _int(m.get("points"), "포인트")}
                      for m in ms if isinstance(m, dict)), key=lambda m: m["days"])
        if len({m["days"] for m in out}) != len(out):
            raise AppError(422, "DUP_MILESTONE", "같은 연속 일수가 두 번 들어 있어요.")
        o["milestones"] = out
    if "month_goal_days" in body:
        o["month_goal_days"] = _int(body["month_goal_days"], "이달 목표 일수", 0, 31)
    if "month_goal_points" in body:
        o["month_goal_points"] = _int(body["month_goal_points"], "이달 목표 포인트")
    if "missions" in body:
        m = body["missions"] if isinstance(body["missions"], dict) else {}
        cur = dict(o.get("missions") or {})
        if "enabled" in m:
            cur["enabled"] = bool(m["enabled"])
        for k, name in (("points", "미션 포인트"), ("all_bonus", "모두 완료 덤")):
            if k in m:
                cur[k] = _int(m[k], name, 0, 100)
        o["missions"] = cur
    if row is None:
        db.add(AppSetting(key="ounwan", value=o, updated_by=admin.id))
    else:
        row.value, row.updated_by = o, admin.id
    db.flush()
    return config(db)


def active(c: dict, today: date) -> bool:
    """켜져 있고 기간 안이면 True(기간이 비어 있으면 늘)."""
    return bool(c["enabled"]) and (not c["start"] or c["start"] <= today.isoformat()) and \
        (not c["end"] or today.isoformat() <= c["end"])


def _cycle(c: dict) -> int:
    return max((m["days"] for m in c["milestones"]), default=0)


def milestone_for(c: dict, streak: int) -> dict | None:
    """연속 streak 일째에 받을 단계(없으면 None)."""
    last = _cycle(c)
    if streak <= 0 or last == 0:
        return None
    pos = streak if streak <= last or not c["repeat"] else (streak - 1) % last + 1
    return next((m for m in c["milestones"] if m["days"] == pos), None)


def next_milestone(c: dict, streak: int) -> dict | None:
    """streak 일까지 이어졌을 때 다음 보상: {days(그때의 연속 일수), points, left}"""
    last = _cycle(c)
    if last == 0:
        return None
    base = 0 if streak < last or not c["repeat"] else streak // last * last
    for b in (base, base + last) if c["repeat"] else (base,):
        for m in c["milestones"]:
            if b + m["days"] > streak:
                return {"days": b + m["days"], "points": m["points"], "left": b + m["days"] - streak}
    return None


def reward(db: Session, user: User, c: dict, streak: int, today: date, month_days: int) -> list[tuple[str, int]]:
    """방금 찍은 도장에 대한 이벤트 보상을 장부에 넣고 [(설명, 포인트)] 를 돌려준다."""
    from . import billing

    got: list[tuple[str, int]] = []
    m = milestone_for(c, streak)
    if m and m["points"] > 0:
        memo = f"오운완 {streak}일 연속 보상"
        billing.add(db, user.id, "ounwan", bonus=m["points"], memo=memo, ref=f"ounwan-streak:{today.isoformat()}")
        got.append((memo, m["points"]))
    goal, pts = c["month_goal_days"], c["month_goal_points"]
    if goal > 0 and pts > 0 and month_days >= goal:
        ref = f"ounwan-month:{today.isoformat()[:7]}"
        if db.scalar(select(PointLedger.id).where(PointLedger.user_id == user.id, PointLedger.ref == ref)
                     .limit(1)) is None:
            memo = f"오운완 {today.month}월 {goal}일 달성 보상"
            billing.add(db, user.id, "ounwan", bonus=pts, memo=memo, ref=ref)
            got.append((memo, pts))
    return got
