"""프로필 ↔ 만세력 엔진 연결."""

from __future__ import annotations

from saju_engine import CALC_VERSION, DATA_VERSION, BirthInput, InputError, Options, calculate
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..core.errors import AppError
from ..core.security import input_hash
from ..models import Profile, SajuResult

# 엔진 옵션: 명리 전문가 결정 전까지 엔진 기본값(docs/engine-decisions.md)
ENGINE_OPTIONS = Options()


def engine_input(p: Profile, birth: dict) -> BirthInput:
    y, m, d = (int(x) for x in birth["date"].split("-"))
    hh = mm = None
    if birth.get("time"):
        hh, mm = (int(x) for x in birth["time"].split(":"))
    return BirthInput(y, m, d, hh, mm, p.calendar_type, p.is_leap_month, p.gender)


def compute(p: Profile, birth: dict) -> tuple[dict, str]:
    try:
        result = calculate(engine_input(p, birth), ENGINE_OPTIONS)
    except InputError as e:
        raise AppError(422, "INVALID_BIRTH", str(e))
    h = input_hash({
        "birth": birth, "calendar": p.calendar_type, "leap": p.is_leap_month, "gender": p.gender,
        "tz": p.timezone, "options": result["options"], "data_version": DATA_VERSION,
    })
    return result, h


def store(db: Session, p: Profile, result: dict, h: str) -> SajuResult:
    """같은 입력·같은 계산 버전이면 이미 있는 행을 쓰고, 아니면 새 행을 쌓는다(덮어쓰지 않음)."""
    row = db.scalar(select(SajuResult).where(SajuResult.profile_id == p.id,
                                             SajuResult.calc_version == CALC_VERSION,
                                             SajuResult.input_hash == h))
    if row is None:
        row = SajuResult(profile_id=p.id, calc_version=CALC_VERSION, data_version=DATA_VERSION,
                         input_hash=h, result=result)
        db.add(row)
    return row


def current(db: Session, p: Profile, birth: dict) -> SajuResult:
    """지금 프로필 입력·지금 엔진 버전에 맞는 결과. 없으면(엔진 버전이 올라간 경우 등) 계산해 쌓는다."""
    result, h = compute(p, birth)
    row = store(db, p, result, h)
    if row in db.new:
        db.commit()
    return row
