"""띠 운세와 별자리 운세 (오늘 하루, 모두에게 같은 12칸씩).

띠: 오늘 일진의 지지가 내 띠(연지)와 어떤 관계인지로 등급을 정한다.
    육합·삼합이면 좋음(상), 충·형·파·해면 조심(하, 단 육합·삼합이 함께 있으면 보통), 나머지는 보통(중).
별자리: 오늘 낮 12시(한국 시각) 달이 있는 별자리가 내 별자리(태어난 날 해의 별자리)와 몇 칸 떨어졌는지(각도)로 정한다.
    같은 자리·120°(4칸)·60°(2칸)은 상, 90°(3칸)·180°(6칸)은 하, 30°·150°는 중.
    달 위치는 Meeus 『Astronomical Algorithms』 47장 주요 항만 쓴 근사식(오차 1° 안팎).
문장은 콘텐츠 tti:<띠>:<등급>, star:<별자리>:<등급> 를 운영자 웹에서 검수·게시해 쓴다.
"""

from __future__ import annotations

import math
from datetime import date, datetime, timedelta, timezone

from saju_engine.pillars import day_pillar
from saju_engine.relations import relations

ANIMALS = ["쥐", "소", "호랑이", "토끼", "용", "뱀", "말", "양", "원숭이", "닭", "개", "돼지"]
TRINES = [{8, 0, 4}, {11, 3, 7}, {2, 6, 10}, {5, 9, 1}]
BRANCH_KO = "자축인묘진사오미신유술해"

# 별자리: 황경 0°(양자리)부터 30°씩. dates 는 태어난 날로 정할 때 쓰는 흔한 구간(시작 월·일)
SIGNS = [
    ("aries", "양자리", (3, 21)), ("taurus", "황소자리", (4, 20)), ("gemini", "쌍둥이자리", (5, 21)),
    ("cancer", "게자리", (6, 22)), ("leo", "사자자리", (7, 23)), ("virgo", "처녀자리", (8, 23)),
    ("libra", "천칭자리", (9, 24)), ("scorpio", "전갈자리", (10, 23)), ("sagittarius", "사수자리", (11, 23)),
    ("capricorn", "염소자리", (12, 22)), ("aquarius", "물병자리", (1, 20)), ("pisces", "물고기자리", (2, 19)),
]
ASPECT_GRADE = {0: "상", 1: "중", 2: "상", 3: "하", 4: "상", 5: "중", 6: "하"}


def sign_of(birth: date) -> int:
    """양력 생일 → 별자리 번호(0 = 양자리)."""
    md = (birth.month, birth.day)
    best = None
    for i, (_, _, start) in enumerate(SIGNS):
        if md >= start and (best is None or start > SIGNS[best][2]):
            best = i
    return best if best is not None else 9  # 1월 1~19일은 염소자리


def moon_longitude(t: datetime) -> float:
    """달의 황경(도, 0~360). t 는 시간대가 있는 시각."""
    jd = t.timestamp() / 86400 + 2440587.5
    T = (jd - 2451545.0) / 36525
    Lp = 218.3164477 + 481267.88123421 * T
    D = math.radians(297.8501921 + 445267.1114034 * T)
    M = math.radians(357.5291092 + 35999.0502909 * T)
    Mp = math.radians(134.9633964 + 477198.8675055 * T)
    F = math.radians(93.2720950 + 483202.0175233 * T)
    lon = (Lp + 6.288774 * math.sin(Mp) + 1.274027 * math.sin(2 * D - Mp) + 0.658314 * math.sin(2 * D)
           + 0.213618 * math.sin(2 * Mp) - 0.185116 * math.sin(M) - 0.114332 * math.sin(2 * F)
           + 0.058793 * math.sin(2 * D - 2 * Mp) + 0.057066 * math.sin(2 * D - M - Mp)
           + 0.053322 * math.sin(2 * D + Mp) + 0.045758 * math.sin(2 * D - M))
    return lon % 360


def moon_sign(d: date) -> int:
    noon_kst = datetime(d.year, d.month, d.day, 12, tzinfo=timezone(timedelta(hours=9)))
    return int(moon_longitude(noon_kst) // 30)


def tti_grade(today_branch: int, mine: int) -> tuple[str, list[str]]:
    rels = relations(today_branch, mine)
    if today_branch != mine and any(today_branch in t and mine in t for t in TRINES):
        rels.append("삼합")
    good = {"육합", "삼합"} & set(rels)
    bad = {"충", "형", "파", "해"} & set(rels)
    if "충" in bad:
        return "하", rels
    if good and bad:
        return "중", rels
    if good:
        return "상", rels
    if bad:
        return "하", rels
    return "중", rels


def today(d: date) -> dict:
    dp = day_pillar(d)
    ms = moon_sign(d)
    tti = []
    for b, animal in enumerate(ANIMALS):
        g, rels = tti_grade(dp.branch, b)
        tti.append({"branch": BRANCH_KO[b], "animal": animal, "grade": g, "relations": rels,
                    "content_key": f"tti:{animal}:{g}"})
    stars = []
    for i, (code, name, start) in enumerate(SIGNS):
        dist = (ms - i) % 12
        g = ASPECT_GRADE[min(dist, 12 - dist)]
        stars.append({"sign": code, "name": name, "from": f"{start[0]}/{start[1]}", "grade": g,
                      "content_key": f"star:{code}:{g}"})
    return {"date": d.isoformat(), "day_ganzhi": "갑을병정무기경신임계"[dp.stem] + BRANCH_KO[dp.branch],
            "moon_sign": SIGNS[ms][1], "tti": tti, "stars": stars}


# ---------- 이번 주 순위 ----------

GRADE_POINT = {"상": 3, "중": 2, "하": 1}
WEEKDAY_KO = "월화수목금토일"


def _weekly_rules() -> dict:
    import json
    from pathlib import Path

    return json.loads((Path(__file__).resolve().parent.parent / "rules" / "zodiac_weekly.json").read_text("utf-8"))


def _rank(entries: list[dict], week: str, kind: str, lines: dict) -> list[dict]:
    import hashlib

    def tie(e: dict) -> int:
        return int.from_bytes(hashlib.sha256(f"{week}|{kind}|{e['name']}".encode()).digest()[:4], "big")

    entries.sort(key=lambda e: (-e["points"], -e["good_days"], tie(e)))
    # 같은 구간 안에서는 말이 겹치지 않게: 주마다 정한 시작점부터 차례로
    base = int.from_bytes(hashlib.sha256(f"{week}|{kind}|lines".encode()).digest()[:4], "big")
    for i, e in enumerate(entries):
        e["rank"] = i + 1
        e["score"] = round(60 + (e["points"] - 7) * 39 / 14)
        tier, first = ("top", 0) if i < 3 else ("mid", 3) if i < 9 else ("low", 9)
        e["tier"] = tier
        e["line"] = lines[tier][(base + i - first) % len(lines[tier])]
    return entries


def weekly(d: date) -> dict:
    """d 가 든 주(월~일)의 12띠·12별자리 순위."""
    monday = d - timedelta(days=d.weekday())
    y, w, _ = monday.isocalendar()
    week = f"{y}-W{w:02d}"
    days = [today(monday + timedelta(days=i)) for i in range(7)]
    lines = _weekly_rules()["tiers"]

    def collect(key: str, name_of) -> list[dict]:
        out = []
        for idx in range(12):
            grades = [day[key][idx]["grade"] for day in days]
            best = next((i for i, g in enumerate(grades) if g == "상"), None)
            if best is None:
                best = next((i for i, g in enumerate(grades) if g == "중"), 0)
            item = days[0][key][idx]
            out.append({**name_of(item), "points": sum(GRADE_POINT[g] for g in grades),
                        "good_days": grades.count("상"), "grades": grades,
                        "best_day": (monday + timedelta(days=best)).isoformat(),
                        "best_weekday": WEEKDAY_KO[best]})
        return out

    tti = _rank(collect("tti", lambda t: {"name": t["animal"], "animal": t["animal"], "branch": t["branch"]}),
                week, "tti", lines)
    stars = _rank(collect("stars", lambda s: {"name": s["name"], "sign": s["sign"], "from": s["from"]}),
                  week, "star", lines)
    return {"week": week, "start": monday.isoformat(), "end": (monday + timedelta(days=6)).isoformat(),
            "tti": tti, "stars": stars}
