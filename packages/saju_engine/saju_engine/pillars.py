"""사주 네 기둥(연·월·일·시주) 계산 규칙."""

from __future__ import annotations

from dataclasses import dataclass
from datetime import date, datetime, timedelta

from .constants import BRANCHES, IPCHUN_LONGITUDE, STEMS, ganzhi_index
from .solar_terms import SolarTerm, last_jie_at_or_before

JDN_OFFSET = 1721425  # date.toordinal() + JDN_OFFSET = 율리우스 일수(JDN, 정오 기준)


@dataclass(frozen=True)
class Pillar:
    stem: int  # 0=갑 … 9=계
    branch: int  # 0=자 … 11=해

    @property
    def index60(self) -> int:
        return ganzhi_index(self.stem, self.branch)

    @property
    def name(self) -> str:
        return STEMS[self.stem] + BRANCHES[self.branch]

    def to_dict(self) -> dict:
        return {"stem": STEMS[self.stem], "branch": BRANCHES[self.branch], "ganzhi": self.name}

    @classmethod
    def from_index60(cls, i: int) -> "Pillar":
        return cls(i % 10, i % 12)


def jdn(d: date) -> int:
    return d.toordinal() + JDN_OFFSET


def day_pillar(d: date) -> Pillar:
    """일주: (JDN − 11) mod 60, 0 = 갑자. 2000-01-01 = 무오일."""
    return Pillar.from_index60((jdn(d) - 11) % 60)


def saju_year_of_jie(jie: SolarTerm) -> int:
    """절이 속한 사주 연도. 입춘(인월)~대설(자월)은 그해, 소한(축월)은 전년도."""
    return jie.utc.year - 1 if jie.longitude == 285 else jie.utc.year


def month_branch_of_jie(jie: SolarTerm) -> int:
    return ((jie.longitude - IPCHUN_LONGITUDE) // 30 + 2) % 12


def year_pillar_for(saju_year: int) -> Pillar:
    return Pillar.from_index60((saju_year - 4) % 60)


def month_pillar_for(year_stem: int, month_branch: int) -> Pillar:
    """월간: 갑기년 병인월, 을경년 무인월, 병신년 경인월, 정임년 임인월, 무계년 갑인월 시작."""
    first = (year_stem % 5) * 2 + 2  # 인월의 천간
    return Pillar((first + (month_branch - 2) % 12) % 10, month_branch)


def year_month_at(utc: datetime) -> tuple[Pillar, Pillar, SolarTerm]:
    """UTC 시각의 연주·월주. 절입 시각(UTC)과 직접 비교하므로 시간대 보정이 필요 없다."""
    jie = last_jie_at_or_before(utc)
    y = year_pillar_for(saju_year_of_jie(jie))
    m = month_pillar_for(y.stem, month_branch_of_jie(jie))
    return y, m, jie


def hour_branch(t: datetime) -> int:
    """23:00~00:59 자시, 01:00~02:59 축시 … (2시간 단위)."""
    return ((t.hour * 60 + t.minute + 60) // 120) % 12


def hour_pillar_for(day_stem: int, branch: int) -> Pillar:
    """시간: 갑기일 갑자시, 을경일 병자시, 병신일 무자시, 정임일 경자시, 무계일 임자시 시작."""
    return Pillar(((day_stem % 5) * 2 + branch) % 10, branch)


def day_and_hour(basis: datetime, split_zi: bool) -> tuple[Pillar, Pillar, date]:
    """기준 시각(평균태양시 또는 표준시)으로 일주·시주를 정한다.

    split_zi=False (기본): 23시 이후 출생은 다음 날 일주를 쓴다(야자시·조자시 구분 안 함).
    split_zi=True: 23시대(야자시)는 그날 일주를 유지하고, 시간은 다음 날 일간 기준으로 잡는다.
    """
    d = basis.date()
    late = basis.hour >= 23
    if late and not split_zi:
        d = d + timedelta(days=1)
    dp = day_pillar(d)
    hb = hour_branch(basis)
    stem_day = day_pillar(d + timedelta(days=1)) if (late and split_zi) else dp
    return dp, hour_pillar_for(stem_day.stem, hb), d
