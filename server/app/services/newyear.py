"""신년운세 깊게 보기: 그해 세운과 내 원국의 합·충, 12신살·12운성·귀인, 학업·계약 점수, 달마다 분야별 점수와 풀이.

DB 를 쓰지 않는 순수 계산이고 문장은 콘텐츠 키(newyear_*)로 돌려준다. 점수는 운세와 같은 규칙(fortune.py)을 쓴다.
흔히 쓰는 간법을 옮긴 초안이라 명리 전문가 검토 대상이다(docs/engine-decisions.md).

- 합·충: 세운 천간과 원국 천간의 천간합(갑기·을경·병신·정임·무계)·천간충(갑경·을신·병임·정계),
  세운 지지와 원국 지지의 육합·충·형·파·해(엔진 relations).
- 12신살: 원국 연지의 삼합 무리 기준(지살 = 무리의 첫 글자, 겁살부터 열두 자리). 그해 지지·그달 지지에 붙인다.
- 12운성: 일간 기준으로 그해 지지의 자리(양간은 순행, 음간은 역행).
- 귀인: 그해·그달 지지가 일간의 천을귀인·문창귀인 자리이면 표시.
- 학업·계약 점수: 직장 점수 절반 + (50 + 십성별 가산점) 절반.
- 요약(summary): 분야(총운 빼고) 가운데 점수가 가장 높은 것·낮은 것, 가장 좋은 달·쉬어 갈 달, 올해의 조언
  (ny_best:<분야>, ny_caution:<분야>, ny_advice:<십성>:<총운 등급>). 2026-12-18 점신 기능 범위 참고.
- 달: 신년운세 달별 흐름과 같은 달(양력 1~12월, 그달 15일 월건), 분야 점수 = 월운 70% + 세운 30%.
"""

from __future__ import annotations

from datetime import date

from saju_engine.constants import BRANCHES, STEMS
from saju_engine.pillars import Pillar, year_pillar_for

from . import fortune
from .reading import CHEONEUL, SAMHAP_GROUP

STEM_HAP = {frozenset(p) for p in [(0, 5), (1, 6), (2, 7), (3, 8), (4, 9)]}
STEM_CHUNG = {frozenset(p) for p in [(0, 6), (1, 7), (2, 8), (3, 9)]}
PILLAR_MEANING = {"year": "연주(집안·윗사람)", "month": "월주(사회·일터)", "day": "일주(나·가까운 사람)",
                  "hour": "시주(자녀·앞날)"}
SAL12 = ["겁살", "재살", "천살", "지살", "연살", "월살", "망신살", "장성살", "반안살", "역마살", "육해살", "화개살"]
JISAL = [2, 8, 5, 11]  # 삼합 무리(0 인오술, 1 신자진, 2 사유축, 3 해묘미)의 지살
STAGE12 = ["장생", "목욕", "관대", "건록", "제왕", "쇠", "병", "사", "묘", "절", "태", "양"]
JANGSAENG = {0: 11, 2: 2, 4: 2, 6: 5, 8: 8, 1: 6, 3: 9, 5: 9, 7: 0, 9: 3}
MUNCHANG = {0: 5, 1: 6, 2: 8, 3: 9, 4: 8, 5: 9, 6: 11, 7: 0, 8: 2, 9: 3}
STUDY_BONUS = {"정인": 20, "편인": 14, "정관": 10, "식신": 8, "상관": 4, "편관": 2, "비견": 0, "정재": -2,
               "겁재": -4, "편재": -6}
MONTH_FIELDS = {"wealth": "재물", "career": "직장", "love": "애정", "health": "건강"}
YEAR_FIELDS = {"total": "총운", **MONTH_FIELDS}
# 달의 관계 문장은 하나만: 이 순서로 먼저 있는 것
MONTH_REL_ORDER = ["육합", "삼합", "충", "형", "파", "해", "원진"]


def sal12(base_branch: int, b: int) -> str:
    gyeop = (JISAL[SAMHAP_GROUP[base_branch]] - 3) % 12
    return SAL12[(b - gyeop) % 12]


def stage12(day_stem: int, b: int) -> str:
    start = JANGSAENG[day_stem]
    step = (b - start) % 12 if day_stem % 2 == 0 else (start - b) % 12
    return STAGE12[step]


def guin(day_stem: int, b: int) -> list[str]:
    return [n for n, ok in (("천을귀인", b in CHEONEUL[day_stem]), ("문창귀인", MUNCHANG[day_stem] == b)) if ok]


def _grade(score: int) -> str:
    return fortune.GRADE_KO[fortune._grade(score)]


def compute(result: dict, year: int) -> dict:
    pil = result["pillars"]
    ds = STEMS.index(pil["day"]["stem"])
    yb = BRANCHES.index(pil["year"]["branch"])
    yp = year_pillar_for(year)
    f = fortune.compute(result, "year", date(year, 7, 1))

    rels = []
    for k in ("year", "month", "day", "hour"):
        p = pil.get(k)
        if not p:
            continue
        s = STEMS.index(p["stem"])
        pair = frozenset((yp.stem, s))
        for name, table in (("천간합", STEM_HAP), ("천간충", STEM_CHUNG)):
            if pair in table:
                rels.append({"relation": name, "with": k, "with_ko": PILLAR_MEANING[k],
                             "chars": f"{STEMS[yp.stem]}·{p['stem']}", "key": f"newyear_rel:{name}"})
    for i in f.get("interactions") or []:
        rels.append({"relation": i["relation"], "with": i["with"], "with_ko": PILLAR_MEANING[i["with"]],
                     "chars": f"{BRANCHES[yp.branch]}·{i['branch']}", "key": f"newyear_rel:{i['relation']}"})

    merged: dict[str, dict] = {}
    for r in rels:  # 같은 관계는 한 번만, 자리를 모아서
        m = merged.setdefault(r["relation"], {"relation": r["relation"], "with": [], "with_ko": [], "chars": [],
                                              "key": r["key"]})
        m["with"].append(r["with"])
        m["with_ko"].append(r["with_ko"])
        m["chars"].append(r["chars"])
    order = ["천간합", "육합", "천간충", "충", "형", "파", "해"]
    rels = sorted(merged.values(), key=lambda r: order.index(r["relation"]))

    sal = sal12(yb, yp.branch)
    st = stage12(ds, yp.branch)

    day_stem, natal = fortune._natal(result)
    year_part = fortune._score_one(yp, day_stem, natal)
    career = year_part["scores"]["career"]  # 계산값(화면 점수로 바꾸기 전)
    study = fortune.display(0.5 * career + 0.5 * (50 + STUDY_BONUS[f["ten_god"]]))
    first_rel = rels[0]["relation"] if rels else None

    def field_item(label: str, score: int, base_key: str) -> dict:
        g = _grade(score)
        return {"label": label, "score": score, "grade": g, "head_key": f"ny_head:{label}:{g}",
                "key": base_key.format(g=g), "rel_key": f"ny_frel:{label}:{first_rel}" if first_rel else None,
                "tip_key": f"ny_ftip:{label}:{g}"}

    tg = f["ten_god"]
    study_item = field_item("학업·계약", study, f"ny_study:{tg}:{{g}}")
    year_fields = [field_item(label, f["scores"][fk], f"yearly:{tg}:{label}:{{g}}") for fk, label in YEAR_FIELDS.items()]
    year_fields.append(study_item)
    months = []
    for m in f["months"]:
        mp = fortune._month_pillar(date(year, m["month"], 1))
        part = fortune._score_one(mp, day_stem, natal)
        fields = {}
        for fk, label in MONTH_FIELDS.items():
            v = fortune.MONTH_WEIGHT * part["scores"][fk] + (1 - fortune.MONTH_WEIGHT) * year_part["scores"][fk]
            v = fortune.display(v)
            fields[fk] = {"label": label, "score": v, "grade": _grade(v)}
        ms = sal12(yb, mp.branch)
        for fk, label in MONTH_FIELDS.items():
            g = fields[fk]["grade"]
            fields[fk]["key"] = f"ny_mfield:{label}:{part['ten_god']}:{g}"
            fields[fk]["tip_key"] = f"ny_mtip:{label}:{ms}"
        months.append({"month": m["month"], "ganzhi": m["ganzhi"], "ten_god": m["ten_god"], "total": m["total"],
                       "grade": m["grade"], "relations": m["relations"], "content_key": m["content_key"],
                       "sal12": ms, "sal12_key": f"newyear_sal12:{ms}",
                       "guin": [{"name": g, "key": f"newyear_guin:{g}"} for g in guin(ds, mp.branch)],
                       "rel_key": next((f"ny_mrel:{r}" for r in MONTH_REL_ORDER if r in m["relations"]), None),
                       "fields": list(fields.values())})
    rest = [x for x in year_fields if x["label"] != "총운"]
    best = max(rest, key=lambda x: x["score"])
    low = min(rest, key=lambda x: x["score"])
    best_m = max(months, key=lambda m: m["total"])
    low_m = min(months, key=lambda m: m["total"])
    summary = {
        "best": {"label": best["label"], "score": best["score"], "month": best_m["month"],
                 "month_total": best_m["total"], "key": f"ny_best:{best['label']}"},
        "caution": {"label": low["label"], "score": low["score"], "month": low_m["month"],
                    "month_total": low_m["total"], "key": f"ny_caution:{low['label']}"},
        "advice": {"key": f"ny_advice:{tg}:{_grade(f['scores']['total'])}"},
    }
    return {
        "year": year, "ganzhi": yp.name, "ten_god": f["ten_god"], "total": f["scores"]["total"],
        "summary": summary,
        "relations": rels, "relations_none_key": None if rels else "newyear_rel:없음",
        "sal12": {"name": sal, "key": f"newyear_sal12:{sal}"},
        "stage12": {"name": st, "key": f"newyear_stage12:{st}"},
        "guin": [{"name": g, "key": f"newyear_guin:{g}"} for g in guin(ds, yp.branch)],
        "study": study_item,
        "fields": year_fields,
        "months": months,
    }
