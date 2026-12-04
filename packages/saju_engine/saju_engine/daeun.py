"""대운: 방향, 대운수(시작 나이), 10년 단위 기둥."""

from __future__ import annotations

import math
from datetime import datetime, timedelta

from .derived import ten_god
from .pillars import Pillar
from .solar_terms import last_jie_at_or_before, next_jie_after

SECONDS_PER_DAY = 86400
COUNT = 10


def direction(year_stem: int, gender: str) -> str:
    """양남·음녀는 순행(forward), 음남·양녀는 역행(backward)."""
    yang = year_stem % 2 == 0
    return "forward" if yang == (gender == "male") else "backward"


def start_age(elapsed_days: float) -> tuple[int, float]:
    """3일 = 1년. 나머지가 2일 이상이면 올린다(계획서 추천안). 최소 1.

    돌려주는 값: (대운수, 3으로 나눈 정확한 값)
    """
    exact = elapsed_days / 3
    whole = math.floor(exact)
    remainder_days = elapsed_days - whole * 3
    age = whole + (1 if remainder_days >= 2 else 0)
    return max(age, 1), exact


def calculate_daeun(birth_utc: datetime, month: Pillar, year_stem: int, day_stem: int, gender: str) -> dict:
    d = direction(year_stem, gender)
    term = next_jie_after(birth_utc) if d == "forward" else last_jie_at_or_before(birth_utc)
    elapsed = abs((term.utc - birth_utc).total_seconds()) / SECONDS_PER_DAY
    age, exact = start_age(elapsed)
    # 실제 1일 = 대운 4개월(120일)로 환산한 시작 시점
    start_at = birth_utc + timedelta(days=elapsed * 120)
    step = 1 if d == "forward" else -1
    items = []
    for n in range(1, COUNT + 1):
        p = Pillar.from_index60((month.index60 + step * n) % 60)
        items.append({
            "order": n,
            "age": age + 10 * (n - 1),
            "stem": p.to_dict()["stem"],
            "branch": p.to_dict()["branch"],
            "ganzhi": p.name,
            "stem_ten_god": ten_god(day_stem, p.stem),
        })
    return {
        "direction": d,
        "start_age": age,
        "start_age_exact": round(exact, 3),
        "start_utc": start_at.strftime("%Y-%m-%dT%H:%M:%SZ"),
        "reference_term": {"name": term.name, "utc": term.utc.strftime("%Y-%m-%dT%H:%M:%SZ")},
        "list": items,
    }
