"""명령줄 실행: python -m saju_engine 1990-05-15 14:30 M

시간을 모르면 시각 자리에 '-' 를 쓴다.  예) python -m saju_engine 1990-05-15 - F
음력이면 --lunar, 윤달이면 --leap 를 붙인다.
"""

from __future__ import annotations

import argparse
import json
import sys

from .engine import BirthInput, InputError, Options, calculate


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(prog="saju_engine", description="만세력 계산")
    p.add_argument("date", help="YYYY-MM-DD")
    p.add_argument("time", nargs="?", default="-", help="HH:MM, 모르면 -")
    p.add_argument("gender", nargs="?", choices=["M", "F"], help="M 또는 F")
    p.add_argument("--lunar", action="store_true", help="음력 날짜")
    p.add_argument("--leap", action="store_true", help="윤달")
    p.add_argument("--basis", choices=["mean_solar", "standard"], default="mean_solar")
    p.add_argument("--longitude", type=float, default=127.0)
    p.add_argument("--split-zi", action="store_true", help="야자시·조자시 구분")
    p.add_argument("--json", action="store_true", help="JSON 전체 출력")
    a = p.parse_args(argv)

    try:
        y, m, d = (int(x) for x in a.date.split("-"))
        hh = mm = None
        if a.time != "-":
            hh, mm = (int(x) for x in a.time.split(":"))
    except ValueError:
        p.error("날짜는 YYYY-MM-DD, 시각은 HH:MM 형식입니다")
    gender = {"M": "male", "F": "female"}.get(a.gender)
    try:
        r = calculate(
            BirthInput(y, m, d, hh, mm, "lunar" if a.lunar else "solar", a.leap, gender),
            Options(a.basis, a.longitude, a.split_zi),
        )
    except InputError as e:
        print(f"입력 오류: {e}", file=sys.stderr)
        return 2
    if a.json:
        print(json.dumps(r, ensure_ascii=False, indent=2))
        return 0
    pl = r["pillars"]
    cols = [("시", pl["hour"]), ("일", pl["day"]), ("월", pl["month"]), ("연", pl["year"])]
    print("      " + "   ".join(c for c, _ in cols))
    print("천간  " + "   ".join(v["stem"] if v else "?" for _, v in cols))
    print("지지  " + "   ".join(v["branch"] if v else "?" for _, v in cols))
    print(f"양력 {r['dates']['solar']}", end="")
    if r["time"]:
        t = r["time"]
        print(f"  {t['local']} ({t['zone']} {t['utc_offset']})  기준시각 {t['basis_time']}")
    else:
        print("  (시간 모름)")
    if r["ambiguity"]:
        print("주의:", r["ambiguity"]["message"])
    for n in r["notes"]:
        print("참고:", n["message"])
    return 0


if __name__ == "__main__":
    sys.exit(main())
