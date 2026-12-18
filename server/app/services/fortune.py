"""운세 = 규칙으로 고른 콘텐츠 키 + 검수된 문장 (계획서 '운세 생성 방식').

1. 기간의 간지: 오늘 = 일진, 월간 = 월건, 연간 = 세운, 주간 = 7일 일진의 평균
2. 그 천간이 내 일간에 대해 어떤 십성인지, 그 지지가 원국 지지와 육합·충·형·파·해인지
3. 분야별 점수 = 기본점 + 십성 가중치 + 관계 가중치 × 궁위 배수 (가중치는 rules/fortune_weights.json)
4. 점수 구간(상·중·하) + 십성 + 분야로 콘텐츠 키를 만들고 published 문장을 고름
5. 같은 키에 문장이 여럿이면 hash(profile_id + 기간 + 분야)로 하나를 고름 → 다시 열어도 같음

연간(신년운세)은 여기에 더해 그해 세운 십성으로 '한 해 주제'(yearly_theme:<십성>)를 붙이고,
1~12월 각 달의 월건으로 달별 흐름(yearly_month:<십성>:<등급>)을 낸다. 달 점수는
그달 월운 70% + 그해 세운 30% (세운이 한 해 바탕이 되므로).

오늘의 운세(day)는 한 장 보고서로 더 붙인다(2026-12-18, 점신 기능 범위 참고):
- 한줄 운세 daily_line:<십성>:<총운 등급>
- 오늘 밀 것·쉴 것·피할 것 daily_act:<십성>:push|rest|avoid
- 시간대(오전·오후·밤): 그날 일간으로 낸 시주(사·신·해시)를 일진 60% + 시주 40%로 섞은 점수,
  문장 daily_time:<시주 십성>:<등급>
- 그제~모레 5일 총운(around)
"""

from __future__ import annotations

import hashlib
import json
from datetime import date, datetime, time, timedelta, timezone
from functools import lru_cache
from pathlib import Path

from saju_engine.constants import BRANCHES, STEMS
from saju_engine.derived import ten_god
from saju_engine.pillars import Pillar, day_pillar, hour_pillar_for, year_month_at, year_pillar_for
from saju_engine.relations import relations
from saju_engine.timezone_kr import local_to_utc
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ..models import Content

PERIODS = ("day", "week", "month", "year")
KEY_PREFIX = {"day": "daily", "week": "weekly", "month": "monthly", "year": "yearly"}
GRADE_KO = {"high": "상", "mid": "중", "low": "하"}
CONTENT_CATEGORY = "fortune"
# 계산 결과 모양이 바뀌면 올린다(캐시를 다시 만듦). 2: 연간에 theme·months 추가, 3: 화면 점수(display),
# 4: 오늘의 운세 보고서(line·acts·times·around)
RESULT_FORMAT = 4
MONTH_WEIGHT = 0.7
HOUR_WEIGHT = 0.4
# 시간대: (키, 이름, 시간, 대표 시지 번호) 사시 9~11시, 신시 15~17시, 해시 21~23시
TIME_SLOTS = (("morning", "오전", "6~12시", 5), ("afternoon", "오후", "12~18시", 8), ("night", "밤", "18~24시", 11))
ACTS = (("push", "오늘 밀어 볼 것"), ("rest", "오늘 쉬어 갈 것"), ("avoid", "오늘 피할 것"))
# 화면에 보이는 분야 이름. 문장 키(daily:..:직장:..)는 그대로 두고 이름만 넓힌다.
LABELS = {"career": "직장·사업"}
DISCLAIMER = "운세는 참고용이며 전문 상담을 대신하지 않습니다."


@lru_cache
def weights() -> dict:
    return json.loads((Path(__file__).resolve().parents[1] / "rules" / "fortune_weights.json").read_text("utf-8"))


def period_key(period: str, d: date) -> str:
    if period == "day":
        return d.isoformat()
    if period == "week":
        y, w, _ = d.isocalendar()
        return f"{y}-W{w:02d}"
    if period == "month":
        return f"{d.year}-{d.month:02d}"
    return str(d.year)


def _month_pillar(d: date) -> Pillar:
    """월건: 그달 15일 정오(한국 시각)에 효력이 있는 월주. 절기 월과 달력 월이 어긋나므로 가운데 날로 본다."""
    utc = local_to_utc(datetime.combine(date(d.year, d.month, 15), time(12))).utc
    return year_month_at(utc)[1]


def _natal(result: dict) -> tuple[int, dict[str, int]]:
    ds = STEMS.index(result["pillars"]["day"]["stem"])
    branches = {k: BRANCHES.index(v["branch"]) for k, v in result["pillars"].items() if v}
    return ds, branches


def _score_one(p: Pillar, day_stem: int, natal_branches: dict[str, int]) -> dict:
    w = weights()
    tg = ten_god(day_stem, p.stem)
    scores = {f: float(w["base"] + w["ten_god"][tg][f]) for f in w["fields"]}
    found = []
    for pos, nb in natal_branches.items():
        for rel in relations(p.branch, nb):
            found.append({"relation": rel, "with": pos, "branch": BRANCHES[nb]})
            for f in w["fields"]:
                scores[f] += w["relations"][rel][f] * w["position"][pos]
    return {"ganzhi": p.name, "ten_god": tg, "interactions": found, "scores": scores}


def display(raw: float) -> int:
    """계산값을 화면 점수로(평균 80점대). 순서는 그대로 두고 눈금만 바꾼다."""
    c = weights()["display"]
    return int(max(c["min"], min(c["max"], round(c["center"] + (raw - c["raw_mid"]) * c["scale"]))))


def _grade(score: int) -> str:
    g = weights()["grade"]
    return "high" if score >= g["high"] else "low" if score < g["low"] else "mid"


def _content_key(period: str, tg: str, field_ko: str, grade_ko: str) -> str:
    if period == "week":
        return f"weekly:{field_ko}:{grade_ko}"
    return f"{KEY_PREFIX[period]}:{tg}:{field_ko}:{grade_ko}"


def compute(result: dict, period: str, d: date) -> dict:
    """원국 결과(엔진 JSON)와 날짜로 운세 점수를 낸다. DB 를 쓰지 않는 순수 계산."""
    day_stem, natal = _natal(result)
    if period == "day":
        parts = [_score_one(day_pillar(d), day_stem, natal)]
    elif period == "week":
        monday = d - timedelta(days=d.weekday())
        parts = [_score_one(day_pillar(monday + timedelta(days=i)), day_stem, natal) for i in range(7)]
    elif period == "month":
        parts = [_score_one(_month_pillar(d), day_stem, natal)]
    else:
        parts = [_score_one(year_pillar_for(d.year), day_stem, natal)]

    fields = weights()["fields"]
    scores = {f: display(sum(p["scores"][f] for p in parts) / len(parts)) for f in fields}
    # 주간은 7일의 천간이 모두 달라 대표 십성이 없다. 키는 분야·구간만 쓰고(weekly:재물:상),
    # 십성 칸에는 총운이 가장 좋은 날의 십성을 참고로 넣는다.
    main_tg = parts[0]["ten_god"] if len(parts) == 1 else max(parts, key=lambda p: p["scores"]["total"])["ten_god"]
    out = {
        "period": period,
        "period_key": period_key(period, d),
        "weights_version": weights()["version"],
        "ten_god": main_tg,
        "scores": scores,
        "grades": {f: _grade(v) for f, v in scores.items()},
        "content_keys": {f: _content_key(period, main_tg, fields[f], GRADE_KO[_grade(scores[f])]) for f in fields},
    }
    if period == "week":
        monday = d - timedelta(days=d.weekday())
        out["days"] = [{"date": (monday + timedelta(days=i)).isoformat(), "ganzhi": p["ganzhi"],
                        "ten_god": p["ten_god"], "total": display(p["scores"]["total"])}
                       for i, p in enumerate(parts)]
    else:
        out["ganzhi"] = parts[0]["ganzhi"]
        out["interactions"] = parts[0]["interactions"]
    if period == "day":
        _day_report(out, d, day_stem, natal, parts[0])
    if period == "year":
        out["theme_key"] = f"yearly_theme:{main_tg}"
        out["months"] = _months(d.year, day_stem, natal, parts[0]["scores"]["total"])
    return out


def _day_report(out: dict, d: date, day_stem: int, natal: dict[str, int], day_part: dict) -> None:
    tg = day_part["ten_god"]
    out["line_key"] = f"daily_line:{tg}:{GRADE_KO[out['grades']['total']]}"
    out["acts"] = [{"kind": k, "label": label, "content_key": f"daily_act:{tg}:{k}"} for k, label in ACTS]
    stem = day_pillar(d).stem
    times = []
    for key, label, hours, branch in TIME_SLOTS:
        hp = _score_one(hour_pillar_for(stem, branch), day_stem, natal)
        raw = (1 - HOUR_WEIGHT) * day_part["scores"]["total"] + HOUR_WEIGHT * hp["scores"]["total"]
        score = display(raw)
        grade = GRADE_KO[_grade(score)]
        times.append({"slot": key, "label": label, "hours": hours, "ganzhi": hp["ganzhi"], "ten_god": hp["ten_god"],
                      "score": score, "grade": grade, "content_key": f"daily_time:{hp['ten_god']}:{grade}"})
    out["times"] = times
    out["around"] = []
    for i in range(-2, 3):
        dd = d + timedelta(days=i)
        part = day_part if i == 0 else _score_one(day_pillar(dd), day_stem, natal)
        out["around"].append({"date": dd.isoformat(), "offset": i, "ganzhi": part["ganzhi"],
                              "total": display(part["scores"]["total"])})


def _months(year: int, day_stem: int, natal: dict[str, int], year_total: float) -> list[dict]:
    """양력 1~12월 각 달의 월건(그달 15일 기준)으로 본 달별 흐름."""
    months = []
    for m in range(1, 13):
        part = _score_one(_month_pillar(date(year, m, 1)), day_stem, natal)
        total = display(MONTH_WEIGHT * part["scores"]["total"] + (1 - MONTH_WEIGHT) * year_total)
        grade = GRADE_KO[_grade(total)]
        months.append({"month": m, "ganzhi": part["ganzhi"], "ten_god": part["ten_god"], "total": total,
                       "grade": grade, "relations": sorted({i["relation"] for i in part["interactions"]}),
                       "content_key": f"yearly_month:{part['ten_god']}:{grade}"})
    return months


def _published_variants(db: Session, prefix: str) -> list[Content]:
    """prefix 그 자체이거나 prefix:<번호> 인 키 중 published 인 최신 버전들."""
    latest = (select(Content.key, func.max(Content.version).label("v"))
              .where(Content.category == CONTENT_CATEGORY, Content.status == "published",
                     (Content.key == prefix) | Content.key.like(prefix + ":%"))
              .group_by(Content.key).subquery())
    return list(db.scalars(select(Content).join(latest, (Content.key == latest.c.key) &
                                                (Content.version == latest.c.v))
                           .where(Content.category == CONTENT_CATEGORY).order_by(Content.key)))


def pick_one(db: Session, key: str, seed: str) -> str | None:
    """키에 맞는 published 문장 하나. 여럿이면 seed 로 늘 같은 것을 고른다."""
    variants = _published_variants(db, key)
    if not variants:
        return None
    h = hashlib.sha256(seed.encode()).digest()
    return variants[int.from_bytes(h[:4], "big") % len(variants)].body


def year_extras(db: Session, profile_id: str, f: dict) -> dict:
    """신년운세의 한 해 주제 문장과 달별 문장."""
    if f["period"] != "year" or "months" not in f:
        return {}
    seed = f"{profile_id}|year|{f['period_key']}"
    return {
        "theme": pick_one(db, f["theme_key"], seed + "|theme"),
        "months": [m | {"text": pick_one(db, m["content_key"], f"{seed}|m{m['month']}")} for m in f["months"]],
    }


def day_extras(db: Session, profile_id: str, f: dict) -> dict:
    """오늘의 운세 보고서 문장(한줄·밀 것/쉴 것/피할 것·시간대)과 그제~모레 점수."""
    if f["period"] != "day" or "times" not in f:
        return {}
    seed = f"{profile_id}|day|{f['period_key']}"
    return {
        "line": pick_one(db, f["line_key"], seed + "|line"),
        "acts": [a | {"text": pick_one(db, a["content_key"], f"{seed}|{a['kind']}")} for a in f["acts"]],
        "times": [t | {"text": pick_one(db, t["content_key"], f"{seed}|{t['slot']}")} for t in f["times"]],
        "around": f["around"],
    }


def pick_texts(db: Session, profile_id: str, f: dict) -> list[dict]:
    """분야별 문장 고르기. 기간 전용 문장이 없으면 오늘의 운세(daily) 문장을 빌려 쓴다."""
    fields = weights()["fields"]
    sections = []
    for field, label in fields.items():
        key = f["content_keys"][field]
        variants = _published_variants(db, key)
        if not variants and f["period"] in ("month", "year"):
            variants = _published_variants(db, "daily:" + key.split(":", 1)[1])
        text = None
        if variants:
            h = hashlib.sha256(f"{profile_id}|{f['period']}|{f['period_key']}|{field}".encode()).digest()
            text = variants[int.from_bytes(h[:4], "big") % len(variants)].body
        sections.append({"field": field, "label": LABELS.get(field, label), "score": f["scores"][field],
                         "grade": GRADE_KO[f["grades"][field]], "content_key": key, "text": text})
    return sections


def today_kst() -> date:
    return (datetime.now(timezone.utc) + timedelta(hours=9)).date()


def calendar(result: dict, year: int, month: int) -> list[dict]:
    """일진 달력: 그달 날마다 일진(그날의 간지)·음력·그날 총운 점수와 등급. 2026-12-18 점신 만세력 달력 범위 참고."""
    from saju_engine.lunar import solar_to_lunar

    day_stem, natal = _natal(result)
    d = date(year, month, 1)
    out = []
    while d.month == month:
        part = _score_one(day_pillar(d), day_stem, natal)
        score = display(part["scores"]["total"])
        ly, lm, ld, leap = solar_to_lunar(d)
        out.append({"date": d.isoformat(), "weekday": d.weekday(), "ganzhi": part["ganzhi"], "ten_god": part["ten_god"],
                    "score": score, "grade": GRADE_KO[_grade(score)],
                    "lunar": f"{'윤' if leap else ''}{lm}.{ld}"})
        d += timedelta(days=1)
    return out
