from datetime import date

import pytest

from saju_engine.lunar import LunarDateError, lunar_to_solar, solar_to_lunar


@pytest.mark.parametrize(
    "lunar, solar",
    [
        ((2000, 1, 1, False), date(2000, 2, 5)),
        ((2024, 1, 1, False), date(2024, 2, 10)),  # 설날
        ((2025, 8, 15, False), date(2025, 10, 6)),  # 추석
        ((2023, 2, 1, True), date(2023, 3, 22)),  # 윤2월 1일
        ((1900, 1, 1, False), date(1900, 1, 31)),
        ((2050, 11, 18, False), date(2050, 12, 31)),  # 라이브러리 지원 끝
    ],
)
def test_lunar_to_solar(lunar, solar):
    assert lunar_to_solar(*lunar) == solar
    assert solar_to_lunar(solar) == (lunar[0], lunar[1], lunar[2], lunar[3])


def test_beyond_supported_range_is_rejected():
    with pytest.raises(LunarDateError, match="2050-11-18"):
        lunar_to_solar(2050, 11, 19)
    with pytest.raises(LunarDateError):
        lunar_to_solar(2070, 1, 1)


def test_nonexistent_leap_month_is_rejected():
    with pytest.raises(LunarDateError, match="없는 음력"):
        lunar_to_solar(2024, 2, 1, True)  # 2024년에는 윤2월이 없음
