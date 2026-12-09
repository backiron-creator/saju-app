"""평생운세: 원국으로 본 타고난 성향과 분야별 평생 경향, 10년 단위 큰 흐름(대운).

- 성향: 일간(10) → lifetime_dm:<일간>
- 오행: 3개 이상인 오행 → lifetime_el:많음:<목…수>, 하나도 없는 오행 → lifetime_el:없음:<목…수>
- 재물: 원국 8자 중 재성(편재·정재) 수 → lifetime_field:재물:<적음|보통|많음> (0 / 1~2 / 3+)
- 직장·사업: 관성(편관·정관) 수, 같은 구간 → lifetime_field:직장·사업:<…>
- 애정: 일지(배우자 자리)의 십성 무리 → lifetime_love:<비겁|식상|재성|관성|인성>
- 건강: 없는 오행이 있으면 그 오행, 없으면 고르다 → lifetime_health:<목…수|고름>
- 대운: 대운 간지를 오늘의 운세와 같은 규칙(십성·지지 관계 가중치)으로 점수 → lifetime_daeun:<십성>:<등급>
문장은 검수·게시된 콘텐츠에서 고른다(fortune.pick_one).
"""

from __future__ import annotations

from saju_engine.constants import BRANCHES, STEMS
from saju_engine.derived import ELEMENTS, ELEMENTS_KO
from saju_engine.pillars import Pillar

from . import fortune

GROUPS = {"비견": "비겁", "겁재": "비겁", "식신": "식상", "상관": "식상", "편재": "재성", "정재": "재성",
          "편관": "관성", "정관": "관성", "편인": "인성", "정인": "인성"}


def _level(n: int) -> str:
    return "적음" if n == 0 else "많음" if n >= 3 else "보통"


def compute(result: dict, age_now: float | None = None) -> dict:
    """age_now: 오늘의 만 나이(소수). 대운 시작 나이(start_age_exact)와 견줘 지금 대운을 표시한다."""
    tg = {k: v for k, v in result["ten_gods"].items() if v and v != "일간"}
    groups = [GROUPS[v] for v in tg.values() if v in GROUPS]
    els = result["elements"]
    missing = [e for e in ELEMENTS if els[e] == 0]
    many = [e for e in ELEMENTS if els[e] >= 3]
    spouse = GROUPS.get(tg.get("day_branch", ""), None)

    keys = {
        "personality": f"lifetime_dm:{result['day_master']['stem']}",
        "wealth": f"lifetime_field:재물:{_level(groups.count('재성'))}",
        "career": f"lifetime_field:직장·사업:{_level(groups.count('관성'))}",
        "love": f"lifetime_love:{spouse}" if spouse else None,
        "health": f"lifetime_health:{ELEMENTS_KO[missing[0]] if missing else '고름'}",
    }
    elements = ([{"kind": "many", "element": e, "element_ko": ELEMENTS_KO[e], "key": f"lifetime_el:많음:{ELEMENTS_KO[e]}"}
                 for e in many] +
                [{"kind": "few", "element": e, "element_ko": ELEMENTS_KO[e], "key": f"lifetime_el:없음:{ELEMENTS_KO[e]}"}
                 for e in missing])

    day_stem, natal = fortune._natal(result)
    daeun = []
    info = result.get("daeun") or {}
    start = info.get("start_age_exact", info.get("start_age"))
    for i, d in enumerate(info.get("list", [])):
        part = fortune._score_one(Pillar(STEMS.index(d["stem"]), BRANCHES.index(d["branch"])), day_stem, natal)
        total = max(0, min(100, round(part["scores"]["total"])))
        grade = fortune.GRADE_KO[fortune._grade(total)]
        daeun.append({"order": d["order"], "age": d["age"], "ganzhi": d["ganzhi"], "ten_god": part["ten_god"],
                      "total": total, "grade": grade,
                      "relations": sorted({i["relation"] for i in part["interactions"]}),
                      "current": age_now is not None and start is not None and start + 10 * i <= age_now < start + 10 * (i + 1),
                      "key": f"lifetime_daeun:{part['ten_god']}:{grade}"})
    best = max(daeun, key=lambda x: x["total"]) if daeun else None
    return {"keys": keys, "elements": elements, "daeun": daeun,
            "peak": {"age": best["age"], "ganzhi": best["ganzhi"]} if best else None,
            "counts": {"재성": groups.count("재성"), "관성": groups.count("관성")}, "spouse_group": spouse}
