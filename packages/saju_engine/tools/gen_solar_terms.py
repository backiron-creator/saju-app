"""24절기 절입 시각표를 만든다.

태양의 겉보기 황경(그날의 춘분점·황도 기준)이 15°의 배수가 되는 순간을
JPL 천체력(기본 DE440s)으로 찾아 UTC 초 단위로 기록한다.

사용법:
    pip install skyfield   # 천체력 파일 de440s.bsp(약 32MB)는 JPL에서 따로 받는다
    python tools/gen_solar_terms.py --ephemeris /path/to/de440s.bsp \
        --start 1899 --end 2101 --out saju_engine/data/solar_terms.csv

엔진은 이 스크립트를 실행하지 않는다. 결과 CSV만 패키지에 넣어 쓴다.
표를 다시 만들면 saju_engine/versions.py 의 DATA_VERSION 을 올린다.
"""

from __future__ import annotations

import argparse
import csv
import math
from datetime import timedelta, timezone

from skyfield.api import load
from skyfield.framelib import ecliptic_frame
from skyfield.searchlib import find_discrete

# 황경 0° = 춘분부터 15°씩
TERM_NAMES = [
    "춘분", "청명", "곡우", "입하", "소만", "망종",
    "하지", "소서", "대서", "입추", "처서", "백로",
    "추분", "한로", "상강", "입동", "소설", "대설",
    "동지", "소한", "대한", "입춘", "우수", "경칩",
]


def build(ephemeris_path: str, start_year: int, end_year: int):
    ts = load.timescale(builtin=True)
    eph = load(ephemeris_path)
    earth, sun = eph["earth"], eph["sun"]

    def term_index(t):
        lon = earth.at(t).observe(sun).apparent().frame_latlon(ecliptic_frame)[1].degrees
        return (lon // 15).astype(int) % 24

    term_index.step_days = 5  # 절기 간격은 약 15일

    t0 = ts.utc(start_year, 1, 1)
    t1 = ts.utc(end_year + 1, 1, 1)
    times, idx = find_discrete(t0, t1, term_index, epsilon=1.0 / 86400 / 10)
    rows = []
    for t, i in zip(times, idx):
        dt = t.utc_datetime().astimezone(timezone.utc)
        # 0.1초 단위에서 반올림해 초 단위로 기록
        sec = dt.second + dt.microsecond / 1e6
        dt = dt.replace(second=0, microsecond=0) + timedelta(seconds=math.floor(sec + 0.5))
        rows.append((dt.strftime("%Y-%m-%dT%H:%M:%SZ"), int(i) * 15, TERM_NAMES[int(i)]))
    return rows


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--ephemeris", required=True)
    p.add_argument("--start", type=int, default=1899)
    p.add_argument("--end", type=int, default=2101)
    p.add_argument("--out", required=True)
    a = p.parse_args()
    rows = build(a.ephemeris, a.start, a.end)
    with open(a.out, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(["utc", "longitude", "name"])
        w.writerows(rows)
    print(f"{len(rows)} rows -> {a.out}")


if __name__ == "__main__":
    main()
