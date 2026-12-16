"""세 번째 독립 구현(寿星万年历 sxtwl)과 대조. 설치되어 있지 않으면 건너뛴다(pip install sxtwl).

- 절입 시각: 1900~2100년 모든 절(節)이 3분 안에서 같다(sxtwl 은 분 단위 정밀도의 간이 천문식).
- 일주: 1900-01-01 ~ 2100-12-31 모든 날짜가 같다.
"""

import bisect
from datetime import date, datetime, timedelta, timezone

import pytest

from saju_engine.pillars import day_pillar
from saju_engine.solar_terms import JIE

sxtwl = pytest.importorskip("sxtwl")


def _utc(jd: float) -> datetime:
    # sxtwl 의 율리우스일은 베이징 시각(UTC+8) 기준
    t = datetime(2000, 1, 1, 12) + timedelta(days=jd - 2451545.0)
    return (t - timedelta(hours=8)).replace(tzinfo=timezone.utc)


def test_solar_terms_agree_with_sxtwl():
    jt = [j.utc for j in JIE]
    worst = 0.0
    checked = 0
    for y in range(1900, 2101):
        for info in sxtwl.getJieQiByYear(y):
            t = _utc(info.jd)
            i = bisect.bisect_left(jt, t)
            d = min(abs((t - jt[k]).total_seconds()) for k in (i - 1, i) if 0 <= k < len(jt))
            if d < 86400:  # 중기(中氣)는 우리 표에 없으니 하루 넘게 떨어진 것은 건너뜀
                worst = max(worst, d)
                checked += 1
    assert checked > 2400
    assert worst < 180


def test_day_pillars_agree_with_sxtwl():
    d = date(1900, 1, 1)
    while d <= date(2100, 12, 31):
        g = sxtwl.fromSolar(d.year, d.month, d.day).getDayGZ()
        p = day_pillar(d)
        assert (p.stem, p.branch) == (g.tg, g.dz), d
        d += timedelta(days=1)
