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
from saju_engine.constants import BRANCHES, STEMS
from saju_engine.daeun import calculate_daeun
from saju_engine.derived import main_hidden_stem, ten_god
from saju_engine.pillars import day_pillar, hour_branch, hour_pillar_for, year_month_at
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


SHI = {"比肩": "비견", "劫财": "겁재", "食神": "식신", "伤官": "상관", "偏财": "편재",
       "正财": "정재", "七杀": "편관", "正官": "정관", "偏印": "편인", "正印": "정인"}


def test_ten_gods_and_daeun_agree_with_lunar_python():
    rnd = random.Random(42)
    jt = [j.utc for j in JIE]
    base = datetime(1901, 1, 1, tzinfo=timezone.utc)
    checked = 0
    while checked < 1000:
        t = base + timedelta(seconds=rnd.randrange(int(198 * 365.25 * 86400)))
        i = bisect.bisect_left(jt, t)
        if min(abs((t - jt[k]).total_seconds()) for k in (i - 1, i)) < 120:
            continue
        cst = (t + timedelta(hours=8)).replace(tzinfo=None)
        if cst.hour == 23:
            continue
        ec = lunar_python.Solar.fromYmdHms(
            cst.year, cst.month, cst.day, cst.hour, cst.minute, cst.second
        ).getLunar().getEightChar()
        y, m, _ = year_month_at(t)
        d = day_pillar(cst.date())
        h = hour_pillar_for(d.stem, hour_branch(cst))
        mine = [ten_god(d.stem, p.stem) for p in (y, m, h)]
        mine += [ten_god(d.stem, main_hidden_stem(p.branch)) for p in (y, m, d, h)]
        theirs = [SHI[x] for x in (ec.getYearShiShenGan(), ec.getMonthShiShenGan(), ec.getTimeShiShenGan())]
        theirs += [SHI[f()[0]] for f in (ec.getYearShiShenZhi, ec.getMonthShiShenZhi,
                                          ec.getDayShiShenZhi, ec.getTimeShiShenZhi)]
        assert mine == theirs, t

        gender = rnd.choice(["male", "female"])
        yun = ec.getYun(1 if gender == "male" else 0, 1)
        dd = calculate_daeun(t, m, y.stem, d.stem, gender)
        assert (dd["direction"] == "forward") == bool(yun.isForward()), t
        theirs_list = [x.getGanZhi() for x in yun.getDaYun(11)][1:11]
        mine_list = [SH[STEMS.index(x["stem"])] + BH[BRANCHES.index(x["branch"])] for x in dd["list"]]
        assert mine_list == theirs_list, t
        # 대운 시작까지의 정확한 햇수: lunar_python 은 시 단위로 계산하므로 0.05년 이내
        their_exact = yun.getStartYear() + yun.getStartMonth() / 12 + yun.getStartDay() / 360
        assert abs(their_exact - dd["start_age_exact"]) < 0.05, t
        checked += 1
