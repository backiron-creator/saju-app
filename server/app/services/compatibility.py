"""궁합 = 두 원국을 정한 규칙으로 비교한 점수 + 근거 항목 (설계서 COMP-01).

AI 없이 결정론적으로 계산한다. 같은 두 사람·같은 관계 유형·같은 규칙 버전이면 결과가 같다.

비교하는 것 (규칙과 문장은 rules/compatibility_rules.json, 명리 전문가 검수 전 초안):
1. 일간끼리: 천간합 > 상생 > 비화(같은 오행) > 상극
2. 일지(배우자 자리)끼리, 연지(띠)끼리: 육합·삼합(두 글자)·충·형·파·해
3. 오행 분포: 한쪽에 없는 오행을 다른 쪽이 2개 이상 가지면 보완, 둘 다 없으면 주의
항목 점수 × 관계 유형 가중치를 기본점에 더해 0~100 으로 자른다.
시간은 쓰지 않으므로 '시간 모름'이어도 결과가 같다. 단 오행 개수는 시주가 빠진 6글자 기준이 된다.
"""

from __future__ import annotations

import json
from functools import lru_cache
from pathlib import Path

from saju_engine.constants import BRANCHES, STEMS
from saju_engine.derived import ELEMENTS, STEM_ELEMENT
from saju_engine.relations import relations

ELEMENT_KO = {"wood": "목(나무)", "fire": "화(불)", "earth": "토(흙)", "metal": "금(쇠)", "water": "수(물)"}
ANIMALS = ["쥐", "소", "호랑이", "토끼", "용", "뱀", "말", "양", "원숭이", "닭", "개", "돼지"]
# 삼합 무리: 신자진(수), 해묘미(목), 인오술(화), 사유축(금). 두 글자만 같은 무리여도 반합으로 본다.
TRINES = [{8, 0, 4}, {11, 3, 7}, {2, 6, 10}, {5, 9, 1}]
GRADE_KO = {"high": "상", "mid": "중", "low": "하"}


@lru_cache
def rules() -> dict:
    return json.loads((Path(__file__).resolve().parents[1] / "rules" / "compatibility_rules.json").read_text("utf-8"))


def relation_label(relation_type: str) -> str:
    return rules()["relation_types"][relation_type]


def _branch_relations(a: int, b: int) -> list[str]:
    out = [r for r in relations(a, b) if r in rules()["points"]["branch"]]
    if a != b and any(a in t and b in t for t in TRINES):
        out.append("삼합")
    return out


def _person(nickname: str, result: dict) -> dict:
    p = result["pillars"]
    year_b = BRANCHES.index(p["year"]["branch"])
    return {
        "nickname": nickname,
        "day_stem": p["day"]["stem"],
        "day_element": ELEMENTS[STEM_ELEMENT[STEMS.index(p["day"]["stem"])]],
        "day_branch": p["day"]["branch"],
        "year_branch": p["year"]["branch"],
        "animal": ANIMALS[year_b],
        "elements": result["elements"],
        "hour_unknown": result["input"]["hour_unknown"],
    }


def _day_stem_item(a: dict, b: dict) -> dict:
    r = rules()
    t = r["texts"]["day_stem"]
    sa, sb = STEMS.index(a["day_stem"]), STEMS.index(b["day_stem"])
    ea, eb = STEM_ELEMENT[sa], STEM_ELEMENT[sb]
    d = (eb - ea) % 5
    if abs(sa - sb) == 5:
        kind, fmt = "합", {"sa": a["day_stem"], "sb": b["day_stem"]}
    elif d == 0:
        kind, fmt = "비화", {"e": ELEMENT_KO[ELEMENTS[ea]]}
    elif d in (1, 4):
        giver, taker = (a, b) if d == 1 else (b, a)
        kind, fmt = "상생", {"giver": giver["nickname"], "taker": taker["nickname"],
                            "eg": ELEMENT_KO[giver["day_element"]], "et": ELEMENT_KO[taker["day_element"]]}
    else:
        strong, weak = (a, b) if d == 2 else (b, a)
        kind, fmt = "상극", {"strong": strong["nickname"], "weak": weak["nickname"],
                            "es": ELEMENT_KO[strong["day_element"]], "ew": ELEMENT_KO[weak["day_element"]]}
    title, body = t[kind]
    fmt |= {"a": a["nickname"], "b": b["nickname"]}
    return {"code": f"day_stem:{kind}", "category": "일간", "base_points": r["points"]["day_stem"][kind],
            "weight_key": "day_stem", "title": title.format(**fmt), "text": body.format(**fmt)}


def _branch_items(a: dict, b: dict, where: str) -> list[dict]:
    r = rules()
    ba, bb = a[where], b[where]
    where_long, where_short = r["texts"]["where"][where]
    show = (lambda x: f"{ANIMALS[BRANCHES.index(x)]}띠") if where == "year_branch" else (lambda x: x)
    items = []
    for rel in _branch_relations(BRANCHES.index(ba), BRANCHES.index(bb)):
        title, body = r["texts"]["branch"][rel]
        fmt = {"a": a["nickname"], "b": b["nickname"], "ba": show(ba), "bb": show(bb),
               "where": where_long, "where_short": where_short}
        items.append({"code": f"{where}:{rel}", "category": "일지" if where == "day_branch" else "띠",
                      "base_points": r["points"]["branch"][rel], "weight_key": where,
                      "title": title.format(**fmt), "text": body.format(**fmt)})
    return items


def _element_items(a: dict, b: dict) -> list[dict]:
    r = rules()
    pts = r["points"]
    items, fill_total = [], 0
    for e in ELEMENTS:
        na, nb = a["elements"][e], b["elements"][e]
        for lack, rich, n_lack, n_rich in ((a, b, na, nb), (b, a, nb, na)):
            if n_lack == 0 and n_rich >= 2 and fill_total + pts["element_fill"] <= pts["element_fill_max"]:
                fill_total += pts["element_fill"]
                title, body = r["texts"]["element_fill"]
                fmt = {"a": lack["nickname"], "b": rich["nickname"], "e": ELEMENT_KO[e]}
                items.append({"code": f"elements:fill:{e}", "category": "오행", "base_points": pts["element_fill"],
                              "weight_key": "elements", "title": title.format(**fmt), "text": body.format(**fmt)})
        if na == 0 and nb == 0:
            title, body = r["texts"]["element_both_missing"]
            fmt = {"e": ELEMENT_KO[e]}
            items.append({"code": f"elements:both_missing:{e}", "category": "오행",
                          "base_points": pts["element_both_missing"], "weight_key": "elements",
                          "title": title.format(**fmt), "text": body.format(**fmt)})
    return items


def _grade(score: int) -> str:
    g = rules()["grade"]
    return "high" if score >= g["high"] else "low" if score < g["low"] else "mid"


def _notes(a: dict, b: dict, ra: dict, rb: dict) -> list[str]:
    notes = []
    for p, res in ((a, ra), (b, rb)):
        amb = res.get("ambiguity")
        if amb and "year" in amb.get("fields", []):
            notes.append(f"{p['nickname']}님은 태어난 시간을 모르고 입춘 날에 태어나 띠가 달라질 수 있어요. "
                         "띠 항목은 정오 기준으로 봤어요.")
        if p["hour_unknown"]:
            notes.append(f"{p['nickname']}님은 태어난 시간을 몰라 오행은 시주를 뺀 6글자로 셌어요.")
    return notes


def compute(nick_a: str, result_a: dict, nick_b: str, result_b: dict, relation_type: str) -> dict:
    """두 원국 결과(엔진 JSON)와 관계 유형으로 궁합을 낸다. DB 를 쓰지 않는 순수 계산."""
    r = rules()
    if relation_type not in r["relation_types"]:
        raise ValueError(f"모르는 관계 유형: {relation_type}")
    a, b = _person(nick_a, result_a), _person(nick_b, result_b)
    w = r["type_weight"][relation_type]
    items = [_day_stem_item(a, b), *_branch_items(a, b, "day_branch"), *_branch_items(a, b, "year_branch"),
             *_element_items(a, b)]
    for it in items:
        it["points"] = round(it.pop("base_points") * w[it.pop("weight_key")], 1)
        it["effect"] = "good" if it["points"] > 0 else "caution"
    raw = r["base"] + sum(it["points"] for it in items)
    d = r["display"]  # 평균 80점대로 눈금만 바꿈(순서는 그대로)
    score = int(max(d["min"], min(d["max"], round(d["center"] + (raw - d["raw_mid"]) * d["scale"]))))
    grade = GRADE_KO[_grade(score)]
    return {
        "rules_version": r["version"],
        "relation_type": relation_type,
        "relation_label": r["relation_types"][relation_type],
        "score": score,
        "grade": grade,
        "summary": r["texts"]["summary"][grade],
        "people": [a, b],
        "items": items,
        "notes": _notes(a, b, result_a, result_b),
        "basis": r["texts"]["basis"],
    }
