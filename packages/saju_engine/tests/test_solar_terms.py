from collections import Counter
from datetime import datetime, timedelta, timezone

import pytest

from saju_engine.solar_terms import JIE, TERMS, terms_in_year

KST = timezone(timedelta(hours=9))


def test_table_covers_1899_to_2101_with_24_terms_each_year():
    counts = Counter(t.utc.year for t in TERMS)
    assert min(counts) == 1899 and max(counts) == 2101
    assert all(c == 24 for c in counts.values())
    assert len(JIE) == len(TERMS) // 2


def test_terms_are_ordered_and_spaced():
    for a, b in zip(TERMS, TERMS[1:]):
        assert b.longitude == (a.longitude + 15) % 360
        days = (b.utc - a.utc).total_seconds() / 86400
        assert 14.5 < days < 16.0


# 한국천문연구원이 발표한 입춘 시각(분 단위, KST)
@pytest.mark.parametrize(
    "kst",
    [
        datetime(2023, 2, 4, 11, 43, tzinfo=KST),
        datetime(2024, 2, 4, 17, 27, tzinfo=KST),
        datetime(2025, 2, 3, 23, 10, tzinfo=KST),
        datetime(2026, 2, 4, 5, 2, tzinfo=KST),
    ],
)
def test_ipchun_matches_kasi_to_the_minute(kst):
    ipchun = [t for t in terms_in_year(kst.year) if t.longitude == 315][0]
    assert abs((ipchun.utc - kst).total_seconds()) <= 60
