from datetime import datetime, timezone

import pytest

from saju_engine import BirthInput, calculate
from saju_engine.daeun import direction, start_age
from saju_engine.derived import HIDDEN_STEMS, element_counts, main_hidden_stem, ten_god

# 일간 갑(0) 기준 십성: 갑 을 병 정 무 기 경 신 임 계
GAP_ROW = ["비견", "겁재", "식신", "상관", "편재", "정재", "편관", "정관", "편인", "정인"]


def test_ten_gods_for_gap_day_master():
    assert [ten_god(0, s) for s in range(10)] == GAP_ROW


def test_ten_gods_for_yin_day_master():
    # 일간 을(1): 을 비견, 갑 겁재, 정 식신, 병 상관, 기 편재, 무 정재, 신 편관, 경 정관, 계 편인, 임 정인
    expected = {1: "비견", 0: "겁재", 3: "식신", 2: "상관", 5: "편재", 4: "정재", 7: "편관", 6: "정관", 9: "편인", 8: "정인"}
    assert {s: ten_god(1, s) for s in range(10)} == expected


def test_each_day_master_sees_each_ten_god_once():
    for d in range(10):
        assert sorted(ten_god(d, s) for s in range(10)) == sorted(GAP_ROW)


def test_hidden_stems_table():
    for b, rows in enumerate(HIDDEN_STEMS):
        assert sum(days for _, days in rows) == 30, b
    # 정기: 자 계, 축 기, 인 갑, 묘 을, 진 무, 사 병, 오 정, 미 기, 신 경, 유 신, 술 무, 해 임
    assert [main_hidden_stem(b) for b in range(12)] == [9, 5, 0, 1, 4, 2, 3, 5, 6, 7, 4, 8]


def test_element_counts():
    # 경오 신사 경진 계미
    assert element_counts([6, 7, 6, 9], [6, 5, 4, 7]) == {"wood": 0, "fire": 2, "earth": 2, "metal": 3, "water": 1}


@pytest.mark.parametrize(
    "year_stem, gender, expected",
    [(0, "male", "forward"), (1, "female", "forward"), (1, "male", "backward"), (0, "female", "backward")],
)
def test_daeun_direction(year_stem, gender, expected):
    assert direction(year_stem, gender) == expected


@pytest.mark.parametrize(
    "days, age",
    [(0.5, 1), (3.0, 1), (4.9, 1), (5.0, 2), (21.7, 7), (22.0, 7), (23.0, 8), (29.9, 10)],
)
def test_daeun_start_age_rounding(days, age):
    assert start_age(days)[0] == age


def test_full_result_1990():
    r = calculate(BirthInput(1990, 5, 15, 14, 30, gender="male"))
    assert r["calc_version"] == "0.2.0"
    assert r["day_master"] == {"stem": "경", "element": "metal", "yin_yang": "yang"}
    assert r["elements"] == {"wood": 0, "fire": 2, "earth": 2, "metal": 3, "water": 1}
    assert r["ten_gods"] == {
        "year_stem": "비견", "year_branch": "정관",
        "month_stem": "겁재", "month_branch": "편관",
        "day_stem": "일간", "day_branch": "편인",
        "hour_stem": "상관", "hour_branch": "정인",
    }
    assert [h["stem"] for h in r["hidden_stems"]["day"]] == ["을", "계", "무"]
    d = r["daeun"]
    # 경오년 남자 → 순행. 다음 절(망종 1990-06-06)까지 약 21.7일 → 7
    assert d["direction"] == "forward" and d["start_age"] == 7
    assert d["reference_term"]["name"] == "망종"
    assert [x["ganzhi"] for x in d["list"][:3]] == ["임오", "계미", "갑신"]
    assert [x["age"] for x in d["list"][:3]] == [7, 17, 27]


def test_backward_daeun_for_female_yang_year():
    d = calculate(BirthInput(1990, 5, 15, 14, 30, gender="female"))["daeun"]
    assert d["direction"] == "backward" and d["reference_term"]["name"] == "입하"
    assert d["list"][0]["ganzhi"] == "경진"


def test_hour_unknown_leaves_hour_out():
    r = calculate(BirthInput(1990, 5, 15, gender="male"))
    assert sum(r["elements"].values()) == 6
    assert "hour_stem" not in r["ten_gods"] and "hour" not in r["hidden_stems"]
    assert r["daeun"]["start_age"] >= 1


def test_no_gender_no_daeun():
    assert calculate(BirthInput(1990, 5, 15, 14, 30))["daeun"] is None
