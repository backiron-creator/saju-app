"""중요한 날 고르기(택일). 규칙은 rules/taeil.json.

1. 기간(시작일부터 N일) 안의 날마다 일진을 오늘의 운세와 같은 규칙(fortune._score_one)으로 매긴다.
2. 목적에 맞는 분야 점수를 비율대로 섞고(fields), 이사는 손 없는 날, 데이트·여행·결혼은 주말에 덤을 준다.
3. 화면 점수(fortune.display)로 바꿔 좋은 날 순서대로, 피하면 좋은 날(점수 낮은 날, 충)도 함께 낸다.
DB 를 쓰지 않는 순수 계산이다.
"""

from __future__ import annotations

import json
from datetime import date, timedelta
from functools import lru_cache
from pathlib import Path

from saju_engine.constants import BRANCHES
from saju_engine.lunar import LunarDateError, solar_to_lunar
from saju_engine.pillars import day_pillar

from . import fortune

WEEKDAY_KO = "월화수목금토일"


@lru_cache
def rules() -> dict:
    return json.loads((Path(__file__).resolve().parent.parent / "rules" / "taeil.json").read_text("utf-8"))


def purposes() -> list[dict]:
    return [{"id": k, "label": v["label"], "icon": v["icon"]} for k, v in rules()["purposes"].items()]


def _lunar(d: date) -> tuple[str, bool]:
    try:
        _, m, day, leap = solar_to_lunar(d)
    except LunarDateError:
        return "", False
    return f"음력 {'윤' if leap else ''}{m}.{day}", day % 10 in (9, 0)


def compute(result: dict, purpose: str, start: date, days: int) -> dict:
    r = rules()
    pr = r["purposes"][purpose]
    day_stem, natal = fortune._natal(result)
    wsum = sum(pr["fields"].values())
    out = []
    for i in range(days):
        d = start + timedelta(days=i)
        p = day_pillar(d)
        s = fortune._score_one(p, day_stem, natal)
        raw = sum(s["scores"][f] * w for f, w in pr["fields"].items()) / wsum
        lunar, son = _lunar(d)
        weekend = d.weekday() >= 5
        good, bad = [], []
        if pr["son"] and son:
            raw += r["bonus_son"]
            good.append("손 없는 날")
        if pr["weekend"] and weekend:
            raw += r["bonus_weekend"]
            good.append("주말이라 여유 있게")
        rels = s["interactions"]
        for x in rels:
            if x["relation"] == "육합" and x["with"] in ("day", "year"):
                good.append(f"{'내 일주(날 기둥)' if x['with'] == 'day' else '내 띠'}와 육합")
        clash = [x for x in rels if x["relation"] == "충" and x["with"] in ("day", "year")]
        for x in clash:
            bad.append(f"{'내 일주(날 기둥)' if x['with'] == 'day' else '내 띠'}와 충")
        score = fortune.display(raw)
        out.append({
            "date": d.isoformat(), "weekday": WEEKDAY_KO[d.weekday()], "lunar": lunar, "son": son,
            "ganzhi": p.name, "branch": BRANCHES[p.branch], "ten_god": s["ten_god"], "score": score,
            "grade": fortune.GRADE_KO[fortune._grade(score)], "good": good, "bad": bad,
            "note": r["ten_god_note"][s["ten_god"]],
        })
    ranked = sorted(out, key=lambda x: (bool(x["bad"]), -x["score"], x["date"]))
    best = [x for x in ranked if not x["bad"]][: r["best_count"]] or ranked[: r["best_count"]]
    avoid = sorted(out, key=lambda x: (not x["bad"], x["score"], x["date"]))[: r["avoid_count"]]
    for i, x in enumerate(best):
        x["rank"] = i + 1
    return {
        "purpose": purpose, "label": pr["label"], "start": start.isoformat(),
        "end": (start + timedelta(days=days - 1)).isoformat(), "days": out,
        "best": [_why(x, pr["label"]) for x in best], "avoid": [_why(x, pr["label"], bad=True) for x in avoid],
        "tip": pr["tip"],
    }


def _why(x: dict, label: str, bad: bool = False) -> dict:
    if bad:
        reason = (f"{', '.join(x['bad'])}이 있어 부딪히기 쉬운 날이에요." if x["bad"]
                  else f"{label}에는 기운이 조금 약한 날이에요.")
    else:
        extra = f" {' · '.join(x['good'])}까지 겹쳐요." if x["good"] else ""
        reason = f"{x['ganzhi']}일은 나에게 {x['ten_god']}, {x['note']}.{extra}"
    return x | {"reason": reason}
