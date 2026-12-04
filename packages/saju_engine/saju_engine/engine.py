"""만세력 계산 진입점."""

from __future__ import annotations

from dataclasses import dataclass, field
from datetime import date, datetime, time, timedelta, timezone

from .daeun import calculate_daeun
from .derived import describe_stem, element_counts, hidden_stems_of, main_hidden_stem, ten_god
from .lunar import lunar_to_solar, solar_to_lunar
from .pillars import Pillar, day_and_hour, day_pillar, year_month_at
from .solar_terms import jie_between, last_jie_at_or_before, next_jie_after
from .timezone_kr import local_to_utc, mean_solar_time, standard_time
from .versions import CALC_VERSION, DATA_VERSION

SOLAR_MIN = date(1900, 1, 1)
SOLAR_MAX = date(2100, 12, 31)
NEAR_TERM_MINUTES = 10


class InputError(ValueError):
    pass


@dataclass(frozen=True)
class BirthInput:
    year: int
    month: int
    day: int
    hour: int | None = None  # None = 시간 모름
    minute: int | None = None
    calendar: str = "solar"  # solar | lunar
    is_leap_month: bool = False
    gender: str | None = None  # male | female (대운 계산 때 사용 예정)

    @property
    def hour_unknown(self) -> bool:
        return self.hour is None


@dataclass(frozen=True)
class Options:
    # 시주·일주 경계를 무엇으로 잡을지. 명리 전문가 결정 전까지 가설.
    #   mean_solar: 경도 기준 평균태양시 (계획서 추천안)
    #   standard:   그때의 표준시(서머타임은 뺌)
    hour_basis: str = "mean_solar"
    longitude: float = 127.0  # 동경. 1차는 서울 고정
    split_zi: bool = False  # 야자시·조자시 구분 여부


def _validate(b: BirthInput, o: Options) -> date:
    if b.gender not in (None, "male", "female"):
        raise InputError("gender 는 male 또는 female 이어야 합니다")
    if b.calendar not in ("solar", "lunar"):
        raise InputError("calendar 는 solar 또는 lunar 여야 합니다")
    if o.hour_basis not in ("mean_solar", "standard"):
        raise InputError("hour_basis 는 mean_solar 또는 standard 여야 합니다")
    if (b.hour is None) != (b.minute is None):
        raise InputError("시와 분은 함께 입력하거나 함께 비워야 합니다")
    if b.hour is not None and not (0 <= b.hour <= 23 and 0 <= b.minute <= 59):
        raise InputError("시각이 올바르지 않습니다")
    if b.calendar == "lunar":
        try:
            solar = lunar_to_solar(b.year, b.month, b.day, b.is_leap_month)
        except ValueError as e:
            raise InputError(str(e)) from e
    else:
        if b.is_leap_month:
            raise InputError("윤달은 음력 입력에만 쓸 수 있습니다")
        try:
            solar = date(b.year, b.month, b.day)
        except ValueError as e:
            raise InputError(f"없는 날짜입니다: {e}") from e
    if not (SOLAR_MIN <= solar <= SOLAR_MAX):
        raise InputError("1900-01-01 ~ 2100-12-31 사이 출생만 계산할 수 있습니다")
    return solar


def _iso_utc(t: datetime) -> str:
    return t.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def _term_dict(t) -> dict:
    return {"name": t.name, "longitude": t.longitude, "utc": _iso_utc(t.utc)}


def _fmt_offset(td: timedelta) -> str:
    s = int(td.total_seconds())
    sign = "+" if s >= 0 else "-"
    s = abs(s)
    return f"{sign}{s // 3600:02d}:{s % 3600 // 60:02d}" + (f":{s % 60:02d}" if s % 60 else "")


def _derive(y: Pillar, m: Pillar, d: Pillar, h: Pillar | None, utc: datetime, gender: str | None) -> dict:
    """오행·십성·지장간·대운. 시간 모름이면 시주는 빠지고, 대운은 정오 기준이다."""
    named = [("year", y), ("month", m), ("day", d), ("hour", h)]
    present = [(k, p) for k, p in named if p is not None]
    ten_gods = {}
    for k, p in present:
        ten_gods[f"{k}_stem"] = "일간" if k == "day" else ten_god(d.stem, p.stem)
        ten_gods[f"{k}_branch"] = ten_god(d.stem, main_hidden_stem(p.branch))
    return {
        "day_master": describe_stem(d.stem),
        "elements": element_counts([p.stem for _, p in present], [p.branch for _, p in present]),
        "ten_gods": ten_gods,
        "hidden_stems": {k: hidden_stems_of(p.branch, d.stem) for k, p in present},
        "daeun": None if gender is None else calculate_daeun(utc, m, y.stem, d.stem, gender),
    }


def calculate(birth: BirthInput, options: Options | None = None) -> dict:
    o = options or Options()
    solar = _validate(birth, o)
    notes: list[dict] = []
    ambiguity = None

    result: dict = {
        "calc_version": CALC_VERSION,
        "data_version": DATA_VERSION,
        "options": {"hour_basis": o.hour_basis, "longitude": o.longitude, "split_zi": o.split_zi},
        "input": {
            "calendar": birth.calendar,
            "date": f"{birth.year:04d}-{birth.month:02d}-{birth.day:02d}",
            "is_leap_month": birth.is_leap_month,
            "time": None if birth.hour_unknown else f"{birth.hour:02d}:{birth.minute:02d}",
            "hour_unknown": birth.hour_unknown,
            "gender": birth.gender,
        },
    }
    ly, lm, ld, leap = solar_to_lunar(solar) if solar <= date(2050, 12, 31) else (None,) * 4
    result["dates"] = {
        "solar": solar.isoformat(),
        "lunar": None if ly is None else {"year": ly, "month": lm, "day": ld, "is_leap_month": leap},
    }

    if not birth.hour_unknown:
        local = datetime.combine(solar, time(birth.hour, birth.minute))
        conv = local_to_utc(local)
        if conv.status != "ok":
            notes.append({
                "code": "LOCAL_TIME_" + conv.status.upper(),
                "message": "서머타임·표준시 변경으로 시계가 바뀐 시각입니다. 앞쪽 시각으로 계산했습니다."
                if conv.status == "ambiguous"
                else "서머타임 시작으로 시계에 없던 시각입니다. 바뀌기 전 시간대로 계산했습니다.",
            })
        utc = conv.utc
        basis = mean_solar_time(utc, o.longitude) if o.hour_basis == "mean_solar" else standard_time(utc)
        y, m, jie = year_month_at(utc)
        d, h, day_date = day_and_hour(basis, o.split_zi)
        result["time"] = {
            "local": local.isoformat(timespec="minutes"),
            "utc_offset": _fmt_offset(conv.period.utc_offset),
            "zone": conv.period.abbr,
            "dst": conv.period.dst,
            "utc": _iso_utc(utc),
            "basis": o.hour_basis,
            "basis_time": basis.isoformat(timespec="seconds"),
            "day_pillar_date": day_date.isoformat(),
        }
        result["pillars"] = {k: p.to_dict() for k, p in
                             (("year", y), ("month", m), ("day", d), ("hour", h))}
        prev_j, next_j = jie, next_jie_after(utc)
        for t in (prev_j, next_j):
            gap = abs((utc - t.utc).total_seconds()) / 60
            if gap < NEAR_TERM_MINUTES:
                notes.append({
                    "code": "NEAR_SOLAR_TERM",
                    "message": f"{t.name} 절입 시각과 {gap:.0f}분 차이입니다. 출생 시각이 조금만 달라도 월주"
                               + ("·연주" if t.longitude == 315 else "") + "가 바뀝니다.",
                    "term": _term_dict(t),
                })
        result["solar_term"] = {"current": _term_dict(prev_j), "next": _term_dict(next_j)}
        result.update(_derive(y, m, d, h, utc, birth.gender))
    else:
        # 시간 모름: 일주는 날짜로, 연·월주는 그날 정오 기준(잠정)으로 정하고
        # 그날 안에 절입이 있으면 두 후보를 모두 돌려준다.
        start = local_to_utc(datetime.combine(solar, time(0, 0))).utc
        end = local_to_utc(datetime.combine(solar + timedelta(days=1), time(0, 0))).utc
        noon = local_to_utc(datetime.combine(solar, time(12, 0))).utc
        y, m, jie = year_month_at(noon)
        d = day_pillar(solar)
        result["time"] = None
        result["pillars"] = {"year": y.to_dict(), "month": m.to_dict(), "day": d.to_dict(), "hour": None}
        result["solar_term"] = {"current": _term_dict(jie), "next": _term_dict(next_jie_after(noon))}
        result.update(_derive(y, m, d, None, noon, birth.gender))
        changes = jie_between(start + timedelta(seconds=1), end)
        if changes:
            t = changes[0]
            before_y, before_m, _ = year_month_at(t.utc - timedelta(seconds=1))
            after_y, after_m, _ = year_month_at(t.utc)
            fields = ["month"] + (["year"] if before_y != after_y else [])
            ambiguity = {
                "code": "HOUR_UNKNOWN_ON_SOLAR_TERM_DAY",
                "fields": fields,
                "term": _term_dict(t),
                "before": {"year": before_y.to_dict(), "month": before_m.to_dict()},
                "after": {"year": after_y.to_dict(), "month": after_m.to_dict()},
                "chosen": "noon",
                "message": f"이날 {t.name} 절입이 있어 태어난 시간을 모르면 "
                           + ("연주·월주" if len(fields) == 2 else "월주")
                           + "가 두 가지입니다. 잠정으로 정오 기준 값을 표시합니다.",
            }
    result["ambiguity"] = ambiguity
    result["notes"] = notes
    return result
