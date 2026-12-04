"""기준 케이스 표(tests/golden/cases.csv)를 만들거나 갱신한다.

- 입력(케이스 목록)은 이 파일의 boundary_cases() / general_cases() 에서 정한다.
- engine_* 열은 현재 엔진 결과로 다시 채운다(회귀 검사용 스냅샷).
- lp_check 열은 독립 구현 lunar_python 과 연·월·일주를 대조한 참고값이다(설치되어 있을 때).
- ref_a_* / ref_b_* / status / diff_reason 열은 사람이 채우는 칸이라 기존 파일 값을 그대로 둔다.

사용법:  python tools/build_golden.py
"""

from __future__ import annotations

import csv
import random
import sys
from datetime import date, datetime, timedelta, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from saju_engine import BirthInput, calculate  # noqa: E402
from saju_engine.lunar import solar_to_lunar  # noqa: E402
from saju_engine.solar_terms import JIE, TERMS  # noqa: E402

OUT = ROOT / "tests" / "golden" / "cases.csv"
KST = timezone(timedelta(hours=9))

INPUT_COLS = ["id", "category", "note", "calendar", "date", "time", "leap", "gender"]
ENGINE_COLS = ["engine_pillars", "engine_daeun", "lp_check"]
HUMAN_COLS = [
    "ref_a_source", "ref_a_pillars", "ref_a_daeun",
    "ref_b_source", "ref_b_pillars", "ref_b_daeun",
    "status", "diff_reason",
]
COLUMNS = INPUT_COLS + ENGINE_COLS + HUMAN_COLS


def wall_time_of(utc: datetime) -> datetime:
    """UTC 를 그때 한국 벽시계 시각으로."""
    from saju_engine.timezone_kr import period_at_utc

    return (utc + period_at_utc(utc).utc_offset).replace(tzinfo=None)


def term(name: str, year: int):
    return next(t for t in TERMS if t.name == name and t.utc.astimezone(KST).year == year)


def case(cat, note, d, t=None, cal="solar", leap=False, gender="male"):
    return {"category": cat, "note": note, "calendar": cal, "date": d, "time": t or "",
            "leap": "Y" if leap else "", "gender": gender}


def around_term(cat, name, year, gender="male"):
    w = wall_time_of(term(name, year).utc)
    out = []
    for delta, label in ((-10, "10분 전"), (10, "10분 후")):
        x = w + timedelta(minutes=delta)
        out.append(case(cat, f"{year} {name}({w:%m-%d %H:%M}) {label}", x.strftime("%Y-%m-%d"),
                        x.strftime("%H:%M"), gender=gender))
    return out


def boundary_cases() -> list[dict]:
    c: list[dict] = []
    # 1. 입춘 ±10분: 연주·월주가 함께 바뀜
    for i, y in enumerate((1950, 1972, 1985, 1999, 2000, 2024)):
        c += around_term("입춘", "입춘", y, "male" if i % 2 == 0 else "female")
    # 2. 다른 절 ±10분: 월주만 바뀜
    for i, (n, y) in enumerate((("경칩", 2001), ("망종", 1977), ("소서", 1962), ("한로", 1993),
                                ("대설", 2010), ("소한", 2015))):
        c += around_term("절입", n, y, "female" if i % 2 == 0 else "male")
    # 3. 밤 11시~새벽 경계 (127° 평균태양시 = KST − 32분)
    for d in ("1983-07-21", "1996-11-02", "2011-03-15"):
        for t in ("23:00", "23:30", "00:00", "00:30"):
            c.append(case("자시", f"{t} 출생", d, t))
    for t, note in (("23:31", "평균태양시 22:59 (해시)"), ("23:33", "평균태양시 23:01 (자시, 다음 날 일주)"),
                    ("01:31", "평균태양시 00:59 (자시)"), ("01:33", "평균태양시 01:01 (축시)")):
        c.append(case("자시", note, "1996-11-02" if t < "12" else "1996-11-01", t))
    # 4. 음력 윤달
    for y, m, d in ((2023, 2, 10), (2020, 4, 15), (2017, 5, 1), (1984, 10, 20), (1966, 3, 3)):
        c.append(case("윤달", f"음력 {y} 윤{m}월 {d}일", f"{y:04d}-{m:02d}-{d:02d}", "10:00", "lunar", True,
                      "female"))
    for y, m, d in ((2023, 2, 10), (2020, 4, 15)):
        c.append(case("윤달", f"음력 {y} 평달 {m}월 {d}일 (윤달과 비교)", f"{y:04d}-{m:02d}-{d:02d}", "10:00",
                      "lunar", False, "female"))
    # 5. 2월 29일
    for y in (1960, 1988, 2000, 2024):
        c.append(case("2월29일", "윤년 2월 29일", f"{y}-02-29", "15:00"))
    # 6. UTC+8:30 시기
    c.append(case("표준시", "1910 (+8:30)", "1910-06-15", "12:00"))
    c.append(case("표준시", "1956 (+8:30)", "1956-01-10", "08:00", gender="female"))
    c.append(case("표준시", "1958 서머타임 (+9:30)", "1958-07-20", "18:00"))
    c.append(case("표준시", "1961-08-09 +8:30 마지막 날 밤", "1961-08-09", "23:50", gender="female"))
    c.append(case("표준시", "1961-08-10 +9 첫날", "1961-08-10", "01:00"))
    c.append(case("표준시", "1905 지방평균시 (+8:27:52)", "1905-04-01", "12:00"))
    # 7. 서머타임
    c.append(case("서머타임", "1948 서머타임", "1948-08-15", "12:00"))
    c.append(case("서머타임", "1949 서머타임", "1949-06-01", "06:00", gender="female"))
    c.append(case("서머타임", "1987 서머타임", "1987-07-01", "00:10"))
    c.append(case("서머타임", "1988-05-08 02:30 (시계에 없던 시각)", "1988-05-08", "02:30", gender="female"))
    c.append(case("서머타임", "1988-10-09 02:30 (두 번 있던 시각)", "1988-10-09", "02:30"))
    # 8. 시간 모름 + 절입일
    c.append(case("시간모름", "입춘 당일, 시간 모름", "2024-02-04"))
    c.append(case("시간모름", "경칩 당일, 시간 모름", "2001-03-05", gender="female"))
    # 9. 범위 끝
    c.append(case("범위", "음력 입력 마지막 날", "2050-11-18", "12:00", "lunar"))
    c.append(case("범위", "양력 범위 첫날", "1900-01-01", "12:00", gender="female"))
    return c


def general_cases(n: int) -> list[dict]:
    rnd = random.Random(20261204)
    jt = [j.utc for j in JIE]
    out = []
    while len(out) < n:
        d = date(1930, 1, 1) + timedelta(days=rnd.randrange((date(2015, 12, 31) - date(1930, 1, 1)).days))
        gender = "male" if len(out) % 2 == 0 else "female"
        kind = len(out) % 10  # 10건 중 7건 양력·시각, 2건 음력, 1건 시간 모름
        hh, mm = rnd.randrange(24), rnd.randrange(60)
        r = calculate(BirthInput(d.year, d.month, d.day, hh, mm))
        u = datetime.strptime(r["time"]["utc"], "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=timezone.utc)
        if min(abs((u - t).total_seconds()) for t in jt) < 3 * 3600:
            continue  # 절입 3시간 이내는 경계 케이스에서 따로 다룸
        if kind in (7, 8):
            ly, lm, ld, leap = solar_to_lunar(d)
            out.append(case("일반", "음력 입력", f"{ly:04d}-{lm:02d}-{ld:02d}", f"{hh:02d}:{mm:02d}", "lunar",
                            leap, gender))
        elif kind == 9:
            if calculate(BirthInput(d.year, d.month, d.day))["ambiguity"]:
                continue
            out.append(case("일반", "시간 모름", d.isoformat(), None, gender=gender))
        else:
            out.append(case("일반", "", d.isoformat(), f"{hh:02d}:{mm:02d}", gender=gender))
    return out


def to_input(row: dict) -> BirthInput:
    y, m, d = (int(x) for x in row["date"].split("-"))
    hh = mm = None
    if row["time"]:
        hh, mm = (int(x) for x in row["time"].split(":"))
    return BirthInput(y, m, d, hh, mm, row["calendar"], row["leap"] == "Y", row["gender"] or None)


def pillars_text(r: dict) -> str:
    p = r["pillars"]
    return " ".join(p[k]["ganzhi"] if p[k] else "??" for k in ("year", "month", "day", "hour"))


def daeun_text(r: dict) -> str:
    d = r["daeun"]
    if not d:
        return ""
    return f"{d['start_age']}{'순' if d['direction'] == 'forward' else '역'}"


def lp_check(row: dict, r: dict) -> str:
    """lunar_python 과 연·월주(출생 순간 기준)와 일주(엔진이 쓴 날짜 기준) 대조."""
    try:
        from lunar_python import Solar
    except ImportError:
        return ""
    from saju_engine.constants import BRANCHES, BRANCHES_HANJA, STEMS, STEMS_HANJA

    def hanja(x):
        return STEMS_HANJA[STEMS.index(x["stem"])] + BRANCHES_HANJA[BRANCHES.index(x["branch"])]

    if r["time"]:
        u = datetime.strptime(r["time"]["utc"], "%Y-%m-%dT%H:%M:%SZ")
        day_date = date.fromisoformat(r["time"]["day_pillar_date"])
    else:
        u = datetime.strptime(r["solar_term"]["current"]["utc"], "%Y-%m-%dT%H:%M:%SZ")  # 자리 채움
        day_date = date.fromisoformat(r["dates"]["solar"])
    bad = []
    if r["time"] and not r["ambiguity"]:
        cst = u + timedelta(hours=8)
        ec = Solar.fromYmdHms(cst.year, cst.month, cst.day, cst.hour, cst.minute, cst.second).getLunar().getEightChar()
        if ec.getYear() != hanja(r["pillars"]["year"]):
            bad.append("연")
        if ec.getMonth() != hanja(r["pillars"]["month"]):
            bad.append("월")
    ecd = Solar.fromYmdHms(day_date.year, day_date.month, day_date.day, 12, 0, 0).getLunar().getEightChar()
    if ecd.getDay() != hanja(r["pillars"]["day"]):
        bad.append("일")
    return "일치" if not bad else "불일치:" + ",".join(bad)


def main() -> None:
    existing = {}
    if OUT.exists():
        with OUT.open(encoding="utf-8") as f:
            existing = {r["id"]: r for r in csv.DictReader(f)}
    rows = []
    b = boundary_cases()
    g = general_cases(200 - len(b))
    for i, c in enumerate(b, 1):
        c["id"] = f"B{i:03d}"
    for i, c in enumerate(g, 1):
        c["id"] = f"G{i:03d}"
    for c in b + g:
        r = calculate(to_input(c))
        c["engine_pillars"] = pillars_text(r)
        c["engine_daeun"] = daeun_text(r)
        c["lp_check"] = lp_check(c, r)
        old = existing.get(c["id"], {})
        for k in HUMAN_COLS:
            c[k] = old.get(k, "")
        rows.append(c)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with OUT.open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=COLUMNS, lineterminator="\n")
        w.writeheader()
        w.writerows({k: row[k] for k in COLUMNS} for row in rows)
    print(f"{len(rows)} cases ({len(b)} boundary) -> {OUT}")


if __name__ == "__main__":
    main()
