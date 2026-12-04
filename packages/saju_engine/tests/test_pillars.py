from datetime import date, datetime, timedelta, timezone

from saju_engine.pillars import (
    Pillar,
    day_and_hour,
    day_pillar,
    hour_branch,
    hour_pillar_for,
    month_pillar_for,
    year_month_at,
)
from saju_engine.solar_terms import JIE


def test_day_pillar_reference_2000_01_01_is_muo():
    assert day_pillar(date(2000, 1, 1)).name == "무오"


def test_day_pillar_advances_one_step_per_day():
    d = date(1900, 1, 1)
    prev = day_pillar(d).index60
    while d < date(2100, 12, 31):
        d += timedelta(days=1)
        cur = day_pillar(d).index60
        assert cur == (prev + 1) % 60
        prev = cur


def test_month_pillar_changes_only_at_jie():
    for j in JIE[1:-1]:
        y0, m0, _ = year_month_at(j.utc - timedelta(seconds=1))
        y1, m1, _ = year_month_at(j.utc)
        assert m1.index60 == (m0.index60 + 1) % 60  # 월주는 절입에서 한 칸
        if j.longitude == 315:  # 입춘에서만 연주가 바뀜
            assert y1.index60 == (y0.index60 + 1) % 60
            assert m1.branch == 2  # 인월
        else:
            assert y1 == y0
        mid = j.utc + timedelta(days=7)
        assert year_month_at(mid)[1] == m1


def test_month_stem_rule():
    # 갑기년 병인월, 을경년 무인월, 병신년 경인월, 정임년 임인월, 무계년 갑인월
    for year_stem, first in ((0, "병인"), (1, "무인"), (2, "경인"), (3, "임인"), (4, "갑인"), (5, "병인")):
        assert month_pillar_for(year_stem, 2).name == first
    assert month_pillar_for(6, 5).name == "신사"  # 경년 사월


def test_hour_stem_rule_and_branches():
    for day_stem, first in ((0, "갑자"), (1, "병자"), (2, "무자"), (3, "경자"), (4, "임자")):
        assert hour_pillar_for(day_stem, 0).name == first
    t = lambda h, m: datetime(2000, 1, 1, h, m)  # noqa: E731
    assert [hour_branch(t(h, m)) for h, m in ((23, 0), (0, 59), (1, 0), (12, 59), (13, 0), (22, 59))] == [
        0, 0, 1, 6, 7, 11,
    ]


def test_ipchun_boundary_2024():
    ipchun = next(j for j in JIE if j.longitude == 315 and j.utc.year == 2024)
    y, m, _ = year_month_at(ipchun.utc - timedelta(minutes=1))
    assert (y.name, m.name) == ("계묘", "을축")
    y, m, _ = year_month_at(ipchun.utc + timedelta(minutes=1))
    assert (y.name, m.name) == ("갑진", "병인")


def test_late_night_rule():
    late = datetime(2000, 1, 1, 23, 30)
    # 기본: 23시대는 다음 날 일주
    d, h, used = day_and_hour(late, split_zi=False)
    assert used == date(2000, 1, 2) and d.name == "기미" and h.name == "갑자"
    # 야자시 구분: 일주는 그날(무오), 시간은 다음 날(기) 기준 → 갑자
    d, h, used = day_and_hour(late, split_zi=True)
    assert used == date(2000, 1, 1) and d.name == "무오" and h.name == "갑자"
    # 00:30 은 두 방식 모두 그날
    for split in (False, True):
        d, h, _ = day_and_hour(datetime(2000, 1, 1, 0, 30), split)
        assert d.name == "무오" and h.name == "임자"


def test_pillar_name_roundtrip():
    for i in range(60):
        assert Pillar.from_index60(i).index60 == i
