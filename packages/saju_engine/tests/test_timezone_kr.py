import random
from datetime import datetime, timedelta, timezone

import pytest

from saju_engine.timezone_kr import PERIODS, local_to_utc, mean_solar_time, period_at_utc, standard_time

UTC = timezone.utc


def u(*a):
    return datetime(*a, tzinfo=UTC)


@pytest.fixture(scope="module")
def seoul():
    zoneinfo = pytest.importorskip("zoneinfo")
    try:
        return zoneinfo.ZoneInfo("Asia/Seoul")
    except zoneinfo.ZoneInfoNotFoundError:
        pytest.skip("시스템에 tzdata 가 없음")


def test_matches_iana_around_every_transition(seoul):
    for p in PERIODS[1:]:
        for delta in (-1, 0, 1, 3600):
            t = p.start_utc + timedelta(seconds=delta)
            assert period_at_utc(t).utc_offset == t.astimezone(seoul).utcoffset(), t


def test_matches_iana_random_instants(seoul):
    rnd = random.Random(7)
    base = u(1900, 1, 1)
    for _ in range(20000):
        t = base + timedelta(seconds=rnd.randrange(int(140 * 365.25 * 86400)))
        assert period_at_utc(t).utc_offset == t.astimezone(seoul).utcoffset(), t


@pytest.mark.parametrize(
    "local, utc_expected, abbr",
    [
        # 1908-04-01 이전: 서울 지방평균시 +8:27:52
        (datetime(1907, 6, 1, 12, 0), u(1907, 6, 1, 3, 32, 8), "LMT"),
        # 1908-04 ~ 1911: +8:30
        (datetime(1910, 6, 1, 12, 0), u(1910, 6, 1, 3, 30), "KST"),
        # 1912 ~ 1954-03-20: +9
        (datetime(1930, 6, 1, 12, 0), u(1930, 6, 1, 3, 0), "JST"),
        # 1954-03-21 ~ 1961-08-09: +8:30
        (datetime(1956, 1, 1, 12, 0), u(1956, 1, 1, 3, 30), "KST"),
        # 1957 서머타임: +9:30
        (datetime(1957, 6, 1, 12, 0), u(1957, 6, 1, 2, 30), "KDT"),
        # 1988 올림픽 서머타임: +10
        (datetime(1988, 7, 1, 12, 0), u(1988, 7, 1, 2, 0), "KDT"),
        (datetime(1990, 5, 15, 14, 30), u(1990, 5, 15, 5, 30), "KST"),
    ],
)
def test_local_to_utc(local, utc_expected, abbr):
    c = local_to_utc(local)
    assert c.utc == utc_expected
    assert c.period.abbr == abbr
    assert c.status == "ok"


def test_skipped_and_repeated_wall_times():
    # 1988-05-08 02:00 -> 03:00 으로 건너뜀
    gap = local_to_utc(datetime(1988, 5, 8, 2, 30))
    assert gap.status == "nonexistent"
    assert gap.utc == u(1988, 5, 7, 17, 30)  # +9 로 계산
    # 1988-10-09 03:00 -> 02:00 으로 되돌림: 02:30 이 두 번
    rep = local_to_utc(datetime(1988, 10, 9, 2, 30))
    assert rep.status == "ambiguous"
    assert rep.utc == u(1988, 10, 8, 16, 30)  # 앞쪽(서머타임 중) 시각
    # 1954-03-21 00:00(+9) -> 1954-03-20 23:30(+8:30): 23:30~23:59 가 두 번
    assert local_to_utc(datetime(1954, 3, 20, 23, 45)).status == "ambiguous"


def test_mean_solar_time_127e():
    # 동경 127° = UTC+8:28
    assert mean_solar_time(u(2000, 1, 1, 0, 0), 127.0) == datetime(2000, 1, 1, 8, 28)
    # +9 시기: 표준시보다 32분 늦음 / +8:30 시기: 2분 늦음
    for local, minus in ((datetime(1990, 5, 15, 14, 30), 32), (datetime(1956, 1, 1, 12, 0), 2)):
        assert mean_solar_time(local_to_utc(local).utc, 127.0) == local - timedelta(minutes=minus)


def test_standard_time_removes_dst():
    utc = local_to_utc(datetime(1988, 7, 1, 12, 0)).utc
    assert standard_time(utc) == datetime(1988, 7, 1, 11, 0)
