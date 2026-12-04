"""한국 표준시 이력과 시각 변환.

출생지의 벽시계 시각(그때 한국에서 쓰던 시간) → UTC → 평균태양시 순서로 바꾼다.
데이터는 data/kr_timezone.json (IANA tzdata Asia/Seoul 기준).
"""

from __future__ import annotations

import bisect
import json
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from importlib import resources


@dataclass(frozen=True)
class Period:
    start_utc: datetime | None  # None = 아주 먼 과거
    utc_offset: timedelta
    dst: bool
    abbr: str


def _load_periods() -> list[Period]:
    raw = json.loads(
        resources.files("saju_engine").joinpath("data/kr_timezone.json").read_text("utf-8")
    )
    b = raw["before_first"]
    periods = [Period(None, timedelta(seconds=b["utc_offset"]), b["dst"], b["abbr"])]
    for p in raw["periods"]:
        start = datetime.strptime(p["from_utc"], "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=timezone.utc)
        periods.append(Period(start, timedelta(seconds=p["utc_offset"]), p["dst"], p["abbr"]))
    return periods


PERIODS = _load_periods()
_STARTS = [p.start_utc for p in PERIODS[1:]]


def period_at_utc(t: datetime) -> Period:
    """UTC 시각 t 에 한국에서 쓰던 시간대."""
    return PERIODS[bisect.bisect_right(_STARTS, t)]


@dataclass(frozen=True)
class LocalConversion:
    utc: datetime
    period: Period
    status: str  # "ok" | "ambiguous"(같은 벽시계 시각이 두 번) | "nonexistent"(건너뛴 시각)


def local_to_utc(local: datetime) -> LocalConversion:
    """벽시계 시각(시간대 정보 없음)을 UTC 로 바꾼다.

    서머타임 시작처럼 시계를 앞으로 돌린 구간의 시각은 실제로 없던 시각이라
    직전 시간대로 계산하고 status="nonexistent" 로 알린다.
    시계를 뒤로 돌려 같은 시각이 두 번 있었던 경우는 앞의 것을 쓰고
    status="ambiguous" 로 알린다.
    """
    if local.tzinfo is not None:
        raise ValueError("local 은 시간대 없는 벽시계 시각이어야 합니다")
    candidates = []
    for p in {p.utc_offset for p in PERIODS}:
        u = (local - p).replace(tzinfo=timezone.utc)
        actual = period_at_utc(u)
        if actual.utc_offset == p:
            candidates.append((u, actual))
    candidates.sort(key=lambda c: c[0])
    if len(candidates) == 1:
        return LocalConversion(candidates[0][0], candidates[0][1], "ok")
    if candidates:
        return LocalConversion(candidates[0][0], candidates[0][1], "ambiguous")
    # 건너뛴 시각: 전환 직전 시간대의 오프셋을 적용
    rough = (local - timedelta(hours=9)).replace(tzinfo=timezone.utc)
    before = period_at_utc(rough - timedelta(hours=3))
    u = (local - before.utc_offset).replace(tzinfo=timezone.utc)
    return LocalConversion(u, period_at_utc(u), "nonexistent")


def mean_solar_time(utc: datetime, longitude: float) -> datetime:
    """UTC 를 경도 longitude(동경 +) 지점의 지방평균시(시간대 정보 없음)로 바꾼다.

    경도 15° = 1시간. 균시차(진태양시와의 차이, 최대 약 ±16분)는 넣지 않는다.
    """
    return (utc + timedelta(hours=longitude / 15.0)).replace(tzinfo=None)


def standard_time(utc: datetime) -> datetime:
    """서머타임을 뺀 그때의 표준시(시간대 정보 없음)."""
    p = period_at_utc(utc)
    off = p.utc_offset - (timedelta(hours=1) if p.dst else timedelta(0))
    return (utc + off).replace(tzinfo=None)
