"""사주 자세한 풀이: 원국 하나로 기본 풀이·오행·신강약·용신·격국·십성·신살·인생 흐름·대운·세운을 낸다.

DB 를 쓰지 않는 순수 계산이고, 문장은 콘텐츠 키(saju_*)로만 돌려준다(api 가 검수·게시 문장을 붙임).
판정 규칙은 흔히 쓰는 간법을 단순하게 옮긴 초안이라 명리 전문가 검토 대상이다(docs/engine-decisions.md).

- 신강·신약: 월지 3 · 일지 2 · 연지·시지 1.5(지장간은 맡는 날수 비율로 나눔) + 천간 1 + 일간 자신 1.5 로
  나를 돕는 힘(비겁·인성)의 비율을 낸다. 68% 이상 극신강, 55.5% 이상 신강, 44.5% 초과 중화, 32% 초과 신약, 나머지 극신약.
- 용신: 억부. 강하면 비겁이 많을 때 관성→식상→재성, 인성이 많을 때 재성→식상→관성 순으로 원국에 있는 것,
  약하면 가장 센 무리(관성·재성·식상)에 맞춰 인성·비겁. 희신=용신을 생하는 오행, 기신=용신을 극하는 오행,
  구신=기신을 생하는 오행, 한신=용신이 생하는 오행. 조후는 여름생(사오미월) 수, 겨울생(해자축월) 화를 참고로 붙인다.
- 격국: 월지가 건록이면 건록격, 양인이면 양인격, 아니면 월지 지장간 중 천간에 드러난 것(정기 먼저), 없으면 정기.
- 신살: 천을귀인·도화·역마·화개(연지·일지 기준 삼합)·양인·괴강·백호·공망(일주 순중).
- 자리별 풀이: 연간·연지·월간·월지·일지·시간·시지 × 그 글자의 십성(saju_pos:*). 지지는 정기 십성.
- 인생 흐름(근묘화실): 연주=초년, 월주=청년, 일주=중년, 시주=말년. 지지 십성 무리로 문장, 천간 무리가 다르면 한 줄 더.
- 대운·세운: 천간 십성 문장 + 일지와의 합·충·원진·삼합, 도화·역마·화개 + 용신운/기신운 표시.
  쉬운 설명은 나이대(20세 전 성장기, 62세부터 노년, 그 사이 어른) × 천간 십성(saju_easy:*).
  세운마다 절기 달 12개(인월부터) 월운: 월건 천간 십성 문장(saju_month:*) + 일지 관계.
"""

from __future__ import annotations

from saju_engine.constants import BRANCHES, STEMS, ganzhi_index
from saju_engine.derived import BRANCH_ELEMENT, ELEMENTS, ELEMENTS_KO, HIDDEN_STEMS, STEM_ELEMENT, main_hidden_stem, ten_god

GROUPS = {"비견": "비겁", "겁재": "비겁", "식신": "식상", "상관": "식상", "편재": "재성", "정재": "재성",
          "편관": "관성", "정관": "관성", "편인": "인성", "정인": "인성"}
GROUP_ORDER = ["비겁", "식상", "재성", "관성", "인성"]
GROUP_INFO = {
    "비겁": ("비겁(比劫)", "나 자신·주체성·동료"),
    "식상": ("식상(食傷)", "표현력·재능·활동"),
    "재성": ("재성(財星)", "재물·현실 감각·성취"),
    "관성": ("관성(官星)", "명예·책임·조직"),
    "인성": ("인성(印星)", "배움·생각·문서"),
}
EL_KO = [ELEMENTS_KO[e] for e in ELEMENTS]  # 목 화 토 금 수
EL_HANJA = ["木", "火", "土", "金", "水"]
# 용신 오행으로 가까이하면 좋은 것(전해 오는 색·하도 수·방위)
EL_GAEUN = [
    {"direction": "동쪽", "color": "초록·청색", "number": "3, 8"},
    {"direction": "남쪽", "color": "빨강·분홍", "number": "2, 7"},
    {"direction": "가운데", "color": "노랑·갈색", "number": "5, 10"},
    {"direction": "서쪽", "color": "흰색·은색", "number": "4, 9"},
    {"direction": "북쪽", "color": "검정·남색", "number": "1, 6"},
]

PILLAR_KO = {"year": "연주", "month": "월주", "day": "일주", "hour": "시주"}
# 삼합 무리: 0 인오술, 1 신자진, 2 사유축, 3 해묘미
SAMHAP_GROUP = [1, 2, 0, 3, 1, 2, 0, 3, 1, 2, 0, 3]
DOHWA = [3, 9, 6, 0]
YEOKMA = [8, 2, 11, 5]
HWAGAE = [10, 4, 1, 7]
CHEONEUL = {0: (1, 7), 4: (1, 7), 6: (1, 7), 1: (0, 8), 5: (0, 8), 2: (11, 9), 3: (11, 9), 7: (6, 2), 8: (5, 3),
            9: (5, 3)}
YANGIN = {0: 3, 2: 6, 4: 6, 6: 9, 8: 0}
GEONROK = {0: 2, 1: 3, 2: 5, 3: 6, 4: 5, 5: 6, 6: 8, 7: 9, 8: 11, 9: 0}
GOEGANG = {(4, 10), (6, 4), (6, 10), (8, 4), (8, 10)}
BAEKHO = {(0, 4), (1, 7), (2, 10), (3, 1), (4, 4), (8, 10), (9, 1)}
SAL_ORDER = ["천을귀인", "도화살", "역마살", "화개살", "양인살", "괴강살", "백호살", "공망"]
SIX_HARMONY = {frozenset(p) for p in [(0, 1), (2, 11), (3, 10), (4, 9), (5, 8), (6, 7)]}
WONJIN = {frozenset(p) for p in [(0, 7), (1, 6), (2, 9), (3, 8), (4, 11), (5, 10)]}
GYEOK_BY_TG = {"정관": "정관격", "편관": "편관격", "정재": "정재격", "편재": "편재격", "정인": "정인격",
               "편인": "편인격", "식신": "식신격", "상관": "상관격"}
STAGES = [("초년", "초년운", "태어나서 스무 살 무렵까지", "year"),
          ("청년", "청년운", "스무 살부터 마흔 무렵까지", "month"),
          ("중년", "중년운", "마흔부터 예순 무렵까지", "day"),
          ("말년", "말년운", "예순 이후", "hour")]


def _cat(d: int, o: int) -> str:
    """일간 오행 d 에 대해 오행 o 가 어떤 무리인지."""
    return {0: "비겁", 1: "식상", 2: "재성", 3: "관성", 4: "인성"}[(o - d) % 5]


def _cat_el(d: int, cat: str) -> int:
    return (d + {"비겁": 0, "식상": 1, "재성": 2, "관성": 3, "인성": 4}[cat]) % 5


def _idx(result: dict) -> dict[str, tuple[int, int]]:
    return {k: (STEMS.index(v["stem"]), BRANCHES.index(v["branch"])) for k, v in result["pillars"].items() if v}


def strength(result: dict) -> dict:
    p = _idx(result)
    ds = p["day"][0]
    d = STEM_ELEMENT[ds]
    w = dict.fromkeys(GROUP_ORDER, 0.0)

    def branch(b: int, weight: float) -> None:
        total = sum(days for _, days in HIDDEN_STEMS[b])
        for s, days in HIDDEN_STEMS[b]:
            w[_cat(d, STEM_ELEMENT[s])] += weight * days / total

    for k, weight in (("month", 3.0), ("day", 2.0), ("year", 1.5), ("hour", 1.5)):
        if k in p:
            branch(p[k][1], weight)
    for k in ("year", "month", "hour"):
        if k in p:
            w[_cat(d, STEM_ELEMENT[p[k][0]])] += 1.0
    w["비겁"] += 1.5
    support = w["비겁"] + w["인성"]
    ratio = support / sum(w.values())
    label = ("극신강" if ratio >= 0.68 else "신강" if ratio >= 0.555 else "중화" if ratio > 0.445
             else "신약" if ratio > 0.32 else "극신약")
    return {"ratio": ratio, "label": label, "weights": w, "day_element": d}


def yongshin(result: dict, st: dict) -> dict:
    w, d = st["weights"], st["day_element"]
    if st["ratio"] >= 0.5:
        if w["비겁"] >= w["인성"]:
            cat = next((c for c in ("관성", "식상", "재성") if w[c] > 0), "관성")
            why = f"나와 같은 기운(비겁)이 넉넉해 힘이 센 편이라, {cat}으로 힘을 덜어 내고 다듬어 균형을 잡는다고 봐요."
        else:
            cat = next((c for c in ("재성", "식상", "관성") if w[c] > 0), "재성")
            why = f"나를 돕는 기운(인성)이 두터워 힘이 센 편이라, {cat}으로 그 기운을 덜어 균형을 잡는다고 봐요."
    else:
        top = max(("관성", "재성", "식상"), key=lambda c: w[c])
        if top == "관성":
            cat = next((c for c in ("인성", "비겁") if w[c] > 0), "인성")
            why = f"나를 누르는 기운(관성)이 세서 힘이 약한 편이라, {cat}으로 나를 받쳐 준다고 봐요."
        elif top == "재성":
            cat = next((c for c in ("비겁", "인성") if w[c] > 0), "비겁")
            why = f"다뤄야 할 재물 기운(재성)이 많아 힘이 부치는 편이라, {cat}으로 나를 거들어 준다고 봐요."
        else:
            cat = next((c for c in ("인성", "비겁") if w[c] > 0), "인성")
            why = f"밖으로 쓰는 기운(식상)이 많아 힘이 새어 나가는 편이라, {cat}으로 기운을 채워 준다고 봐요."
    u = _cat_el(d, cat)
    gods = {"yong": u, "hee": (u + 4) % 5, "gi": (u + 3) % 5, "gu": (u + 2) % 5, "han": (u + 1) % 5}
    johu = None
    pillars = result["pillars"]
    mb = BRANCHES.index(pillars["month"]["branch"])
    if mb in (5, 6, 7) and d != 4:
        johu = {"element": 4, "text": "여름(사·오·미월)에 태어나 더운 기운이 강하니, 시원한 수(水) 기운을 함께 챙기면 좋다고 봐요."}
    elif mb in (11, 0, 1) and d != 1:
        johu = {"element": 1, "text": "겨울(해·자·축월)에 태어나 찬 기운이 강하니, 따뜻한 화(火) 기운을 함께 챙기면 좋다고 봐요."}
    return {"group": cat, "why": why, "gods": gods, "johu": johu}


def gyeokguk(result: dict) -> dict:
    p = _idx(result)
    ds, mb = p["day"][0], p["month"][1]
    if GEONROK[ds] == mb:
        return {"name": "건록격", "basis": "월지가 일간의 건록(뿌리)", "stem": STEMS[main_hidden_stem(mb)], "ten_god": "비견"}
    if YANGIN.get(ds) == mb:
        return {"name": "양인격", "basis": "월지가 일간의 양인", "stem": STEMS[main_hidden_stem(mb)], "ten_god": "겁재"}
    shown = {p[k][0] for k in ("year", "month", "hour") if k in p}
    hidden = [s for s, _ in HIDDEN_STEMS[mb]]
    for s in reversed(hidden):
        tg = ten_god(ds, s)
        if s in shown and tg in GYEOK_BY_TG:
            return {"name": GYEOK_BY_TG[tg], "basis": "월지 속 글자가 천간에 드러남", "stem": STEMS[s], "ten_god": tg}
    main = hidden[-1]
    tg = ten_god(ds, main)
    if tg in GYEOK_BY_TG:
        return {"name": GYEOK_BY_TG[tg], "basis": "월지의 정기", "stem": STEMS[main], "ten_god": tg}
    return {"name": "월겁격", "basis": "월지의 정기가 나와 같은 기운", "stem": STEMS[main], "ten_god": tg}


def shinsal(result: dict) -> tuple[list[dict], list[str]]:
    p = _idx(result)
    ds = p["day"][0]
    found: dict[str, list[str]] = {}

    def add(name: str, where: str) -> None:
        if where not in found.setdefault(name, []):
            found[name].append(where)

    order = [k for k in ("year", "month", "day", "hour") if k in p]
    for base in ("year", "day"):
        g = SAMHAP_GROUP[p[base][1]]
        for k in order:
            b = p[k][1]
            if b == DOHWA[g]:
                add("도화살", PILLAR_KO[k])
            if b == YEOKMA[g]:
                add("역마살", PILLAR_KO[k])
            if b == HWAGAE[g]:
                add("화개살", PILLAR_KO[k])
    for k in order:
        s, b = p[k]
        if b in CHEONEUL[ds]:
            add("천을귀인", PILLAR_KO[k])
        if YANGIN.get(ds) == b:
            add("양인살", PILLAR_KO[k])
        if (s, b) in GOEGANG:
            add("괴강살", PILLAR_KO[k])
        if (s, b) in BAEKHO:
            add("백호살", PILLAR_KO[k])
    xun = ganzhi_index(*p["day"]) // 10
    gong = [(xun * 10 + 10) % 12, (xun * 10 + 11) % 12]
    for k in order:
        if k != "day" and p[k][1] in gong:
            add("공망", PILLAR_KO[k])
    items = [{"name": n, "where": found[n], "key": f"saju_sal:{n}"} for n in SAL_ORDER if n in found]
    return items, [BRANCHES[b] for b in gong]


def chips(day_branch: int, b: int) -> list[dict]:
    """운의 지지가 내 일지와 맺는 관계(한 가지) + 도화·역마·화개."""
    out = []
    pair = frozenset((day_branch, b))
    if pair in SIX_HARMONY:
        out.append(("합", "good"))
    elif abs(day_branch - b) == 6:
        out.append(("충", "warn"))
    elif pair in WONJIN:
        out.append(("원진", "warn"))
    elif day_branch != b and SAMHAP_GROUP[day_branch] == SAMHAP_GROUP[b]:
        out.append(("삼합", "good"))
    g = SAMHAP_GROUP[day_branch]
    if b == DOHWA[g]:
        out.append(("도화", "info"))
    if b == YEOKMA[g]:
        out.append(("역마", "info"))
    if b == HWAGAE[g]:
        out.append(("화개", "info"))
    return [{"tag": t, "tone": tone, "key": f"saju_rel:{t}"} for t, tone in out]


def _luck(stem: int, branch: int, gods: dict) -> str | None:
    els = [STEM_ELEMENT[stem], BRANCH_ELEMENT[branch]]
    good = sum(e in (gods["yong"], gods["hee"]) for e in els)
    bad = sum(e in (gods["gi"], gods["gu"]) for e in els)
    return "good" if good > bad else "bad" if bad > good else None


def _flow(ds: int, day_branch: int, stem: int, branch: int, gods: dict) -> dict:
    stg = ten_god(ds, stem)
    btg = ten_god(ds, main_hidden_stem(branch))
    base = GROUPS[btg] if GROUPS[btg] != GROUPS[stg] else None
    return {"ganzhi": STEMS[stem] + BRANCHES[branch], "stem_ten_god": stg, "branch_ten_god": btg,
            "base_group": base, "base_desc": GROUP_INFO[base][1] if base else None,
            "luck": _luck(stem, branch, gods), "chips": chips(day_branch, branch)}


# 여덟 글자 자리(궁위)와 그 자리가 뜻하는 것. 일간은 '나' 자신이라 따로 풀이(saju_dm)한다.
POSITIONS = [
    ("year", "stem", "연간", "윗세대·첫인상"),
    ("year", "branch", "연지", "어린 시절·집안"),
    ("month", "stem", "월간", "사회에서 보이는 모습"),
    ("month", "branch", "월지", "나를 둘러싼 환경·바탕(가장 힘이 센 자리)"),
    ("day", "branch", "일지", "속마음·가까운 관계(배우자 자리)"),
    ("hour", "stem", "시간", "앞날의 계획·자녀"),
    ("hour", "branch", "시지", "나중의 터전·말년"),
]


def positions(result: dict) -> list[dict]:
    tgs = result["ten_gods"]
    out = []
    for pk, part, label, meaning in POSITIONS:
        p = result["pillars"].get(pk)
        if not p:
            out.append({"pillar": pk, "part": part, "label": label, "meaning": meaning, "char": None,
                        "ten_god": None, "key": None})
            continue
        tg = tgs[f"{pk}_{part}"]
        out.append({"pillar": pk, "part": part, "label": label, "meaning": meaning, "char": p[part],
                    "ten_god": tg, "key": f"saju_pos:{label}:{tg}"})
    return out


def life_stage(age: float) -> str:
    """쉬운 설명의 나이대: 스무 살 전 성장기, 62세부터 노년, 그 사이 어른."""
    return "성장기" if age < 20 else "노년" if age >= 62 else "어른"


def months_of(ds: int, day_branch: int, year: int, gods: dict) -> list[dict]:
    """그해 절기 달 12개(인월=양력 2월 무렵 … 축월=다음 해 1월 무렵)의 월운."""
    first = (((year - 4) % 10) % 5 * 2 + 2) % 10
    out = []
    for i in range(12):
        f = _flow(ds, day_branch, (first + i) % 10, (2 + i) % 12, gods)
        out.append({"month": i + 2 if i <= 10 else 1, "next_year": i == 11, **f,
                    "key": f"saju_month:{f['stem_ten_god']}"})
    return out


def compute(result: dict, age_now: float | None = None, this_year: int | None = None) -> dict:
    p = _idx(result)
    ds, db = p["day"]
    tgs = result["ten_gods"]

    # 오행
    counts = result["elements"]
    mx = max(counts.values())
    strong = [e for e in ELEMENTS if counts[e] == mx]
    lack = [e for e in ELEMENTS if counts[e] == 0]
    elements = {
        "counts": {ELEMENTS_KO[e]: counts[e] for e in ELEMENTS},
        "strong": [{"element_ko": ELEMENTS_KO[e], "key": f"saju_el:강함:{ELEMENTS_KO[e]}"} for e in strong],
        "lack": [{"element_ko": ELEMENTS_KO[e], "key": f"saju_el:부족:{ELEMENTS_KO[e]}"} for e in lack],
        "balanced_key": None if lack else "saju_el:고름",
    }

    # 십성 무리
    gcount = dict.fromkeys(GROUP_ORDER, 0)
    for k, v in tgs.items():
        if v in GROUPS:
            gcount[GROUPS[v]] += 1
    gmax = max(gcount.values())
    ten = {"counts": gcount,
           "strong": [{"group": g, "label": GROUP_INFO[g][0], "desc": GROUP_INFO[g][1], "key": f"saju_tg:발달:{g}"}
                      for g in GROUP_ORDER if gcount[g] == gmax and gmax > 0],
           "lack": [{"group": g, "label": GROUP_INFO[g][0], "desc": GROUP_INFO[g][1], "key": f"saju_tg:부족:{g}"}
                    for g in GROUP_ORDER if gcount[g] == 0]}
    top = ten["strong"][0]["group"] if ten["strong"] else None

    st = strength(result)
    ys = yongshin(result, st)
    gods = ys["gods"]
    u = gods["yong"]
    johu = None
    if ys["johu"]:
        je = ys["johu"]["element"]
        johu = {"element_ko": EL_KO[je], "text": ys["johu"]["text"], "agrees": je in (u, gods["hee"])}
    yong = {"element_ko": EL_KO[u], "element_hanja": EL_HANJA[u], "group": ys["group"], "why": ys["why"],
            "gods": [{"role": r, "label": lbl, "element_ko": EL_KO[gods[r]], "element_hanja": EL_HANJA[gods[r]]}
                     for r, lbl in (("yong", "용신"), ("hee", "희신"), ("gi", "기신"), ("gu", "구신"), ("han", "한신"))],
            "johu": johu, "gaeun": EL_GAEUN[u], "key": f"saju_yong:{EL_KO[u]}"}

    gk = gyeokguk(result)
    gk["key"] = f"saju_gyeok:{gk['name']}"
    sal, gong = shinsal(result)

    # 인생 흐름(근묘화실)
    stages = []
    for key, label, span, pk in STAGES:
        if pk not in p:
            stages.append({"stage": key, "label": label, "span": span, "pillar": PILLAR_KO[pk], "ganzhi": None,
                           "key": None, "extra_key": None})
            continue
        s, b = p[pk]
        bg = GROUPS[tgs[f"{pk}_branch"]]
        sg = GROUPS.get(tgs[f"{pk}_stem"]) if pk != "day" else None
        stages.append({"stage": key, "label": label, "span": span, "pillar": PILLAR_KO[pk],
                       "ganzhi": STEMS[s] + BRANCHES[b], "key": f"saju_stage:{key}:{bg}",
                       "extra_key": f"saju_stage2:{sg}" if sg and sg != bg else None})

    # 대운
    info = result.get("daeun") or {}
    start = info.get("start_age_exact", info.get("start_age"))
    daeun = []
    for i, d in enumerate(info.get("list", [])):
        f = _flow(ds, db, STEMS.index(d["stem"]), BRANCHES.index(d["branch"]), gods)
        daeun.append({"order": d["order"], "age": d["age"], **f,
                      "current": age_now is not None and start is not None
                      and start + 10 * i <= age_now < start + 10 * (i + 1),
                      "key": f"saju_daeun:{f['stem_ten_god']}",
                      "easy_key": f"saju_easy:{life_stage(d['age'] + 5)}:{f['stem_ten_god']}"})

    # 세운: 올해부터 10년
    years = []
    if this_year is not None:
        for y in range(this_year, this_year + 10):
            f = _flow(ds, db, (y - 4) % 10, (y - 4) % 12, gods)
            born = int(result["dates"]["solar"][:4])
            years.append({"year": y, **f, "key": f"saju_year:{f['stem_ten_god']}",
                          "easy_key": f"saju_easy:{life_stage(y - born)}:{f['stem_ten_god']}",
                          "months": months_of(ds, db, y, gods)})

    return {
        "hour_unknown": "hour" not in p,
        "basic": {"day_master": STEMS[ds], "element_ko": EL_KO[STEM_ELEMENT[ds]],
                  "yin_yang": "양" if ds % 2 == 0 else "음", "day_pillar": STEMS[ds] + BRANCHES[db],
                  "day_branch": BRANCHES[db], "day_branch_element_ko": EL_KO[BRANCH_ELEMENT[db]],
                  "top_group": top, "key": f"saju_dm:{STEMS[ds]}", "branch_key": f"saju_dayb:{BRANCHES[db]}"},
        "elements": elements,
        "strength": {"label": st["label"], "percent": round(st["ratio"] * 100), "key": f"saju_strength:{st['label']}"},
        "yongshin": yong,
        "gyeokguk": gk,
        "ten_gods": ten,
        "shinsal": sal,
        "gongmang": gong,
        "stages": stages,
        "positions": positions(result),
        "daeun": {"direction": info.get("direction"), "start_age": info.get("start_age"), "items": daeun},
        "years": years,
    }


def all_keys(r: dict) -> list[str]:
    """계산 결과 속 콘텐츠 키 전부(문장을 한꺼번에 붙일 때 씀)."""
    out: list[str] = []

    def walk(x):
        if isinstance(x, dict):
            for k, v in x.items():
                if k in ("key", "branch_key", "balanced_key", "extra_key", "easy_key") and isinstance(v, str):
                    out.append(v)
                else:
                    walk(v)
        elif isinstance(x, list):
            for v in x:
                walk(v)
    walk(r)
    return out
