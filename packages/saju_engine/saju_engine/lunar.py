"""음력 → 양력 변환.

한국천문연구원 음양력 자료 기반의 korean-lunar-calendar 라이브러리를 쓴다.
이 라이브러리는 음력 2050-11-18(= 양력 2050-12-31)까지만 지원하므로
그 이후 음력 날짜는 받지 않는다.
"""

from __future__ import annotations

from datetime import date

from korean_lunar_calendar import KoreanLunarCalendar

LUNAR_MIN = (1900, 1, 1)
LUNAR_MAX = (2050, 11, 18)


class LunarDateError(ValueError):
    pass


def lunar_to_solar(year: int, month: int, day: int, is_leap_month: bool = False) -> date:
    if not (LUNAR_MIN <= (year, month, day) <= LUNAR_MAX):
        raise LunarDateError(
            f"음력 날짜는 {LUNAR_MIN[0]}-{LUNAR_MIN[1]:02d}-{LUNAR_MIN[2]:02d} ~ "
            f"{LUNAR_MAX[0]}-{LUNAR_MAX[1]:02d}-{LUNAR_MAX[2]:02d} 사이만 입력할 수 있습니다"
        )
    cal = KoreanLunarCalendar()
    if not cal.setLunarDate(year, month, day, is_leap_month):
        leap = "윤" if is_leap_month else ""
        raise LunarDateError(f"없는 음력 날짜입니다: {year}년 {leap}{month}월 {day}일")
    return date.fromisoformat(cal.SolarIsoFormat())


def solar_to_lunar(d: date) -> tuple[int, int, int, bool]:
    cal = KoreanLunarCalendar()
    if not cal.setSolarDate(d.year, d.month, d.day):
        raise LunarDateError(f"음력으로 바꿀 수 없는 날짜입니다: {d.isoformat()}")
    return cal.lunarYear, cal.lunarMonth, cal.lunarDay, bool(cal.isIntercalation)
