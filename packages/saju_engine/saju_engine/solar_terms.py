"""절기표 조회. 데이터: data/solar_terms.csv (tools/gen_solar_terms.py 로 생성)."""

from __future__ import annotations

import bisect
import csv
import io
from dataclasses import dataclass
from datetime import datetime, timezone
from importlib import resources

from .constants import JIE_LONGITUDES


@dataclass(frozen=True)
class SolarTerm:
    utc: datetime
    longitude: int
    name: str

    @property
    def is_jie(self) -> bool:
        """월이 바뀌는 12절(節)인지."""
        return self.longitude in JIE_LONGITUDES


def _load() -> list[SolarTerm]:
    text = resources.files("saju_engine").joinpath("data/solar_terms.csv").read_text("utf-8")
    out = []
    for r in csv.DictReader(io.StringIO(text)):
        t = datetime.strptime(r["utc"], "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=timezone.utc)
        out.append(SolarTerm(t, int(r["longitude"]), r["name"]))
    return out


TERMS = _load()
JIE = [t for t in TERMS if t.is_jie]
_JIE_TIMES = [t.utc for t in JIE]
TABLE_START = TERMS[0].utc
TABLE_END = TERMS[-1].utc


def last_jie_at_or_before(t: datetime) -> SolarTerm:
    """t 시각에 효력이 있는 절(가장 최근 절입). 절입 시각과 같으면 새 절로 본다."""
    i = bisect.bisect_right(_JIE_TIMES, t) - 1
    if i < 0 or i == len(JIE) - 1:
        raise ValueError(f"절기표 범위를 벗어났습니다: {t.isoformat()}")
    return JIE[i]


def next_jie_after(t: datetime) -> SolarTerm:
    i = bisect.bisect_right(_JIE_TIMES, t)
    if i >= len(JIE):
        raise ValueError(f"절기표 범위를 벗어났습니다: {t.isoformat()}")
    return JIE[i]


def jie_between(start: datetime, end: datetime) -> list[SolarTerm]:
    """start <= 절입 < end 인 절 목록."""
    lo = bisect.bisect_left(_JIE_TIMES, start)
    hi = bisect.bisect_left(_JIE_TIMES, end)
    return JIE[lo:hi]


def terms_in_year(year: int) -> list[SolarTerm]:
    """해당 연도(UTC 기준)에 든 24절기."""
    return [t for t in TERMS if t.utc.year == year]
