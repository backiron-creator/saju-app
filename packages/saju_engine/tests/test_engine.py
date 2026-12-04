import json

import pytest

from saju_engine import BirthInput, InputError, Options, calculate
from saju_engine.__main__ import main


def names(r):
    return {k: (v["ganzhi"] if v else None) for k, v in r["pillars"].items()}


def test_basic_case():
    r = calculate(BirthInput(1990, 5, 15, 14, 30, gender="male"))
    assert names(r) == {"year": "경오", "month": "신사", "day": "경진", "hour": "계미"}
    assert r["time"]["utc"] == "1990-05-15T05:30:00Z"
    assert r["time"]["basis_time"] == "1990-05-15T13:58:00"
    assert r["ambiguity"] is None
    json.dumps(r, ensure_ascii=False)  # JSON 으로 직렬화 가능


def test_mean_solar_time_moves_hour_boundary():
    # 13:15 KST = 평균태양시 12:43 → 오시 / 표준시 기준이면 미시
    assert calculate(BirthInput(1990, 5, 15, 13, 15))["pillars"]["hour"]["branch"] == "오"
    r = calculate(BirthInput(1990, 5, 15, 13, 15), Options(hour_basis="standard"))
    assert r["pillars"]["hour"]["branch"] == "미"


def test_midnight_boundary_with_mean_solar_time():
    # 00:20 KST 는 평균태양시로 전날 23:48 → 기본 규칙(23시 이후 다음 날)에선 같은 날 일주
    r = calculate(BirthInput(2000, 1, 1, 0, 20))
    assert names(r)["day"] == "무오" and names(r)["hour"] == "임자"
    # 23:20 KST 는 평균태양시 22:48 → 아직 해시, 그날 일주
    r = calculate(BirthInput(2000, 1, 1, 23, 20))
    assert names(r)["day"] == "무오" and r["pillars"]["hour"]["branch"] == "해"


def test_1950s_plus_0830_period():
    r = calculate(BirthInput(1956, 1, 1, 12, 0))
    assert r["time"]["utc_offset"] == "+08:30"
    assert r["time"]["basis_time"] == "1956-01-01T11:58:00"


def test_dst_period_is_removed():
    r = calculate(BirthInput(1988, 7, 1, 12, 0))
    assert r["time"]["dst"] is True and r["time"]["utc"] == "1988-07-01T02:00:00Z"
    assert r["time"]["basis_time"] == "1988-07-01T10:28:00"


def test_pre_1908_local_mean_time():
    r = calculate(BirthInput(1905, 3, 1, 12, 0))
    assert r["time"]["zone"] == "LMT" and r["time"]["utc_offset"] == "+08:27:52"


def test_lunar_input():
    r = calculate(BirthInput(2023, 2, 1, 10, 0, calendar="lunar", is_leap_month=True))
    assert r["dates"]["solar"] == "2023-03-22"
    with pytest.raises(InputError, match="2050-11-18"):
        calculate(BirthInput(2060, 1, 1, calendar="lunar"))


def test_solar_input_until_2100_has_no_lunar_date_after_2050():
    r = calculate(BirthInput(2100, 12, 31, 12, 0))
    assert r["dates"]["lunar"] is None and r["pillars"]["day"]


def test_hour_unknown_on_ipchun_day_is_flagged():
    r = calculate(BirthInput(2024, 2, 4))
    assert r["pillars"]["hour"] is None
    a = r["ambiguity"]
    assert a["code"] == "HOUR_UNKNOWN_ON_SOLAR_TERM_DAY"
    assert set(a["fields"]) == {"year", "month"}
    assert a["before"]["year"]["ganzhi"] == "계묘" and a["after"]["year"]["ganzhi"] == "갑진"
    # 잠정값은 정오 기준: 2024 입춘은 17:27 이므로 정오는 아직 계묘년 을축월
    assert names(r)["year"] == "계묘" and names(r)["month"] == "을축"

def test_hour_unknown_ordinary_day_is_not_flagged():
    r = calculate(BirthInput(2024, 2, 10))
    assert r["ambiguity"] is None


def test_near_solar_term_note():
    r = calculate(BirthInput(2024, 2, 4, 17, 25))
    assert any(n["code"] == "NEAR_SOLAR_TERM" for n in r["notes"])


@pytest.mark.parametrize(
    "b",
    [
        BirthInput(1899, 12, 31, 12, 0),
        BirthInput(2101, 1, 1, 12, 0),
        BirthInput(2023, 2, 30, 12, 0),
        BirthInput(2023, 2, 1, 24, 0),
        BirthInput(2023, 2, 1, 12, None),
        BirthInput(2023, 2, 1, 12, 0, is_leap_month=True),
    ],
)
def test_invalid_inputs(b):
    with pytest.raises(InputError):
        calculate(b)


def test_cli(capsys):
    assert main(["1990-05-15", "14:30", "M"]) == 0
    out = capsys.readouterr().out
    assert "계   경   신   경" in out
    assert main(["2024-02-04", "-", "--json"]) == 0
    assert json.loads(capsys.readouterr().out)["ambiguity"]["fields"]
