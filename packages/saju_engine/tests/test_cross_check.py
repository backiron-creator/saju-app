"""독립 구현(lunar_python, 중국 6tail)과 연·월·일주 대조.

lunar_python 은 자체 천문 계산으로 절기를 구하므로 우리 절기표·간지 규칙을
교차 검증하는 용도다. 설치되어 있지 않으면 건너뛴다.
"""

import bisect
import random
from datetime import datetime, timedelta, timezone

import pytest

from saju_engine.constants import BRANCHES_HANJA as BH
from saju_engine.constants import STEMS_HANJA as SH
from saju_engine.pillars import day_pillar, year_month_at
from saju_engine.solar_terms import JIE

lunar_python = pytest.importorskip("lunar_python")


def test_random_instants_agree_with_lunar_python():
    rnd = random.Random(20261204)
    jt = [j.utc for j in JIE]
    base = datetime(1901, 1, 1, tzinfo=timezone.utc)
    checked = 0
    while checked < 3000:
        t = base + timedelta(seconds=rnd.randrange(int(199 * 365.25 * 86400)))
        i = bisect.bisect_left(jt, t)
        if min(abs((t - jt[k]).total_seconds()) for k in (i - 1, i)) < 120:
            continue  # 두 계산의 초 단위 오차가 갈릴 수 있는 절입 직전후는 제외
        cst = (t + timedelta(hours=8)).replace(tzinfo=None)  # lunar_python 은 UTC+8 기준
        if cst.hour == 23:
            continue  # 23시 처리 규칙 차이는 비교에서 제외
        ec = lunar_python.Solar.fromYmdHms(
            cst.year, cst.month, cst.day, cst.hour, cst.minute, cst.second
        ).getLunar().getEightChar()
        y, m, _ = year_month_at(t)
        d = day_pillar(cst.date())
        mine = [SH[p.stem] + BH[p.branch] for p in (y, m, d)]
        assert mine == [ec.getYear(), ec.getMonth(), ec.getDay()], t
        checked += 1
