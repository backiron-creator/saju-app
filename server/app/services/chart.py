"""만세력 깊게 보기: 원국 표의 줄(십성·지장간·12운성·12신살·신살), 네 기둥 사이 관계 선, 오행 비율과 상태,
신강·신약 다섯 구간, 부족한 기운 채우기(오행 처방).

DB 를 쓰지 않는 순수 계산이고, 설명 문장은 짧은 용어 설명이라 코드 표로 둔다(검수 문장 아님).
2026-12-18 점신 만세력 화면의 정보 범위를 참고(문장·디자인은 따로 씀). 명리 전문가 검토 대상.

- 12운성: 일간 기준 각 지지(양간 순행, 음간 역행). 12신살: 연지 삼합 기준.
- 관계: 천간 합(갑기 토, 을경 금, 병신 수, 정임 목, 무계 화)·충(갑경·을신·병임·정계),
  지지 육합·충·형·파·해·원진(엔진 relations + 원진 표), 삼합(세 글자 다 있으면 삼합, 왕지 포함 두 글자면 반합),
  방합(세 글자 다 있을 때).
- 오행 비율: 여덟 글자(시간 모르면 여섯 글자) 개수 비율. 상태: 0개 부족, 1개 조금 적음, 2개 알맞음,
  3개 이상 많음(여섯 글자면 3개 이상 많음 그대로).
- 신강·신약 구간 경계는 reading.strength 와 같음(32 / 44.5 / 55.5 / 68).
- 처방: 용신 오행 하나와 0개인 오행을 채울 것으로, 색·음식·장소·습관·방향·숫자를 낸다.
"""

from __future__ import annotations

from itertools import combinations

from saju_engine.constants import BRANCHES, STEMS
from saju_engine.derived import BRANCH_ELEMENT, HIDDEN_STEMS, STEM_ELEMENT, ten_god
from saju_engine.relations import relations

from .reading import EL_HANJA, EL_KO, GROUPS, PILLAR_KO, SAMHAP_GROUP

ORDER = ("hour", "day", "month", "year")  # 표는 오른쪽에서 왼쪽으로 읽는 관례대로 시·일·월·연
STAGE12 = ["장생", "목욕", "관대", "건록", "제왕", "쇠", "병", "사", "묘", "절", "태", "양"]
JANGSAENG = {0: 11, 2: 2, 4: 2, 6: 5, 8: 8, 1: 6, 3: 9, 5: 9, 7: 0, 9: 3}
SAL12 = ["겁살", "재살", "천살", "지살", "연살", "월살", "망신살", "장성살", "반안살", "역마살", "육해살", "화개살"]
JISAL = [2, 8, 5, 11]
STAGE12_DESC = {
    "장생": "새로 태어나 자라기 시작하는 힘", "목욕": "처음 세상을 겪으며 멋과 호기심이 많은 때",
    "관대": "옷을 갖춰 입고 나서는 자신감", "건록": "제 몫을 해내는 안정된 힘",
    "제왕": "가장 기운이 센 한창때", "쇠": "힘을 아끼며 노련해지는 때", "병": "속도를 줄이고 마음이 깊어지는 때",
    "사": "멈춰서 생각을 정리하는 때", "묘": "거둬서 갈무리해 두는 때", "절": "끊고 새로 시작할 준비",
    "태": "새 계획이 싹트는 때", "양": "조용히 길러지며 힘을 모으는 때",
}

STEM_HAP = {frozenset(p): el for p, el in [((0, 5), 2), ((1, 6), 3), ((2, 7), 4), ((3, 8), 0), ((4, 9), 1)]}
STEM_CHUNG = {frozenset(p) for p in [(0, 6), (1, 7), (2, 8), (3, 9)]}
WONJIN = {frozenset(p) for p in [(0, 7), (1, 6), (2, 9), (3, 8), (4, 11), (5, 10)]}
SAMHAP = [((8, 0, 4), 4), ((2, 6, 10), 1), ((5, 9, 1), 3), ((11, 3, 7), 0)]  # (생지, 왕지, 고지), 오행
BANGHAP = [((2, 3, 4), 0), ((5, 6, 7), 1), ((8, 9, 10), 3), ((11, 0, 1), 4)]
REL_INFO = {
    "천간합": ("good", "두 천간이 손을 잡아 마음이 잘 맞고 일이 부드럽게 이어지는 사이예요."),
    "천간충": ("warn", "두 천간이 서로 다른 쪽을 보고 있어 생각이 부딪히기 쉬운 사이예요. 부딪힘이 자극이 되기도 해요."),
    "육합": ("good", "두 지지가 짝을 이뤄 서로 끌어 주는 사이예요. 사람·일의 인연이 잘 붙어요."),
    "삼합": ("good", "세 지지가 한 기운으로 뭉쳐 큰 힘을 내요. 그 오행의 장점이 크게 드러나요."),
    "반합": ("good", "삼합의 두 글자가 만나 같은 기운으로 기울어요. 삼합보다는 가볍게 힘을 보태요."),
    "방합": ("good", "같은 계절의 세 지지가 모여 그 계절 기운이 아주 강해져요."),
    "충": ("warn", "마주 보는 두 지지가 부딪혀 변화와 움직임이 생겨요. 이사·이직 같은 변화로 풀리기도 해요."),
    "형": ("warn", "서로 날을 세우기 쉬운 사이라 말과 규칙을 조심하면 좋아요. 다듬어지며 단단해지는 힘도 돼요."),
    "파": ("warn", "다 된 일에 금이 가기 쉬운 사이라 마무리를 한 번 더 살피면 좋아요."),
    "해": ("warn", "가까운 사이에서 서운함이 쌓이기 쉬워요. 마음을 미리 말로 나누면 가벼워져요."),
    "원진": ("warn", "괜히 미운 마음이 들기 쉬운 사이예요. 거리를 조금 두면 오히려 편해져요."),
}

GEN = "목은 화를, 화는 토를, 토는 금을, 금은 수를, 수는 목을 살려요(상생)."
CTRL = "목은 토를, 토는 수를, 수는 화를, 화는 금을, 금은 목을 눌러요(상극)."
STATE_DESC = {"부족": "없어서 채워 주면 좋아요", "조금 적음": "조금 모자라요", "알맞음": "알맞게 있어요",
              "많음": "넉넉해서 넘치지 않게 조절하면 좋아요"}

BANDS = [("극신약", 0, 32), ("신약", 32, 44.5), ("중화", 44.5, 55.5), ("신강", 55.5, 68), ("극신강", 68, 100)]
BAND_DESC = {
    "극신약": "주변 기운이 훨씬 세서 혼자보다 함께할 때 힘이 나요. 나를 돕는 사람과 배움을 가까이하면 좋아요.",
    "신약": "나를 누르는 기운이 조금 더 많아 섬세하고 맞춰 주는 힘이 좋아요. 쉬는 시간과 내 편을 챙기면 좋아요.",
    "중화": "나와 주변 기운이 고르게 맞서 균형이 좋은 편이에요. 어느 쪽으로도 크게 치우치지 않아요.",
    "신강": "내 기운이 넉넉해 밀고 나가는 힘이 좋아요. 힘을 나눠 쓰고 다른 사람 말도 들어 주면 더 빛나요.",
    "극신강": "내 기운이 아주 세서 주관과 추진력이 뚜렷해요. 힘을 써서 풀어 줄 일과 쉼을 함께 두면 좋아요.",
}

# 오행을 채우는 방법(전해 오는 오행 배속을 생활에 맞게 옮긴 것)
RX = [
    {"color": "초록·연두", "food": "푸른 잎채소, 새싹, 신맛 과일", "place": "숲길·공원·화분 가까이",
     "habit": "아침 산책, 새 일을 계획하고 기록하기", "direction": "동쪽", "number": "3, 8", "season": "봄"},
    {"color": "빨강·주황", "food": "토마토, 고추, 쓴맛 나는 차", "place": "햇볕 드는 곳, 밝은 카페",
     "habit": "햇볕 쬐기, 사람을 만나고 표현하기", "direction": "남쪽", "number": "2, 7", "season": "여름"},
    {"color": "노랑·베이지", "food": "고구마, 단호박, 잡곡", "place": "흙 밟는 곳, 집 안 정리된 자리",
     "habit": "규칙적인 식사, 약속 지키기, 정리 정돈", "direction": "가운데(집 중심)", "number": "5, 10", "season": "환절기"},
    {"color": "흰색·은색", "food": "무, 배, 매운맛 나는 양념", "place": "정돈된 사무실, 바위산",
     "habit": "할 일 줄이기, 결단하고 마무리하기", "direction": "서쪽", "number": "4, 9", "season": "가을"},
    {"color": "검정·남색", "food": "검은콩, 미역·김, 물 넉넉히", "place": "물가·바닷가·조용한 서재",
     "habit": "충분히 자기, 혼자 생각하는 시간", "direction": "북쪽", "number": "1, 6", "season": "겨울"},
]


def stage12(day_stem: int, b: int) -> str:
    start = JANGSAENG[day_stem]
    step = (b - start) % 12 if day_stem % 2 == 0 else (start - b) % 12
    return STAGE12[step]


def sal12(year_branch: int, b: int) -> str:
    gyeop = (JISAL[SAMHAP_GROUP[year_branch]] - 3) % 12
    return SAL12[(b - gyeop) % 12]


def _idx(result: dict) -> dict[str, tuple[int, int]]:
    return {k: (STEMS.index(v["stem"]), BRANCHES.index(v["branch"])) for k, v in result["pillars"].items() if v}


def table(result: dict, shinsal: list[dict]) -> list[dict]:
    p = _idx(result)
    ds, yb = p["day"][0], p["year"][1]
    out = []
    for k in ORDER:
        if k not in p:
            out.append({"pillar": k, "label": PILLAR_KO[k], "empty": True})
            continue
        s, b = p[k]
        st = stage12(ds, b)
        out.append({
            "pillar": k, "label": PILLAR_KO[k], "empty": False,
            "stem": STEMS[s], "branch": BRANCHES[b],
            "stem_element": EL_KO[STEM_ELEMENT[s]], "branch_element": EL_KO[BRANCH_ELEMENT[b]],
            "stem_ten_god": "일간(나)" if k == "day" else ten_god(ds, s),
            "branch_ten_god": ten_god(ds, HIDDEN_STEMS[b][-1][0]),
            "hidden": [{"stem": STEMS[h], "ten_god": ten_god(ds, h)} for h, _ in HIDDEN_STEMS[b]],
            "stage12": st, "stage12_desc": STAGE12_DESC[st], "sal12": sal12(yb, b),
            "shinsal": [x["name"] for x in shinsal if PILLAR_KO[k] in x["where"]],
        })
    return out


def _rel(kind: str, part: str, pillars: list[str], chars: str, extra: str | None = None) -> dict:
    tone, desc = REL_INFO[kind]
    return {"kind": kind, "part": part, "pillars": pillars, "pillars_ko": [PILLAR_KO[x] for x in pillars],
            "name": chars + (kind if kind not in ("천간합", "천간충") else kind[-1]) + (f"({extra})" if extra else ""),
            "tone": tone, "desc": desc}


def links(result: dict) -> list[dict]:
    p = _idx(result)
    keys = [k for k in ("year", "month", "day", "hour") if k in p]
    out = []
    for a, b in combinations(keys, 2):
        sa, sb = p[a][0], p[b][0]
        pair = frozenset((sa, sb))
        if pair in STEM_HAP:
            out.append(_rel("천간합", "stem", [a, b], STEMS[sa] + STEMS[sb], EL_KO[STEM_HAP[pair]]))
        if pair in STEM_CHUNG:
            out.append(_rel("천간충", "stem", [a, b], STEMS[sa] + STEMS[sb]))
    triples_used: set[int] = set()
    present = {k: p[k][1] for k in keys}
    vals = set(present.values())
    for i, (grp, el) in enumerate(SAMHAP):
        if set(grp) <= vals:
            ps = [k for k in keys if present[k] in grp]
            out.append(_rel("삼합", "branch", ps, "".join(BRANCHES[x] for x in grp), EL_KO[el]))
            triples_used.add(i)
    for grp, el in BANGHAP:
        if set(grp) <= vals:
            ps = [k for k in keys if present[k] in grp]
            out.append(_rel("방합", "branch", ps, "".join(BRANCHES[x] for x in grp), EL_KO[el]))
    for a, b in combinations(keys, 2):
        ba, bb = present[a], present[b]
        for r in relations(ba, bb):
            out.append(_rel(r, "branch", [a, b], BRANCHES[ba] + BRANCHES[bb]))
        if frozenset((ba, bb)) in WONJIN:
            out.append(_rel("원진", "branch", [a, b], BRANCHES[ba] + BRANCHES[bb]))
        if ba != bb:
            for i, (grp, el) in enumerate(SAMHAP):
                if i not in triples_used and ba in grp and bb in grp and grp[1] in (ba, bb):
                    out.append(_rel("반합", "branch", [a, b], BRANCHES[ba] + BRANCHES[bb], EL_KO[el]))
    return out


def element_state(n: int) -> str:
    return "부족" if n == 0 else "조금 적음" if n == 1 else "알맞음" if n == 2 else "많음"


def elements(result: dict) -> dict:
    p = _idx(result)
    ds_el = STEM_ELEMENT[p["day"][0]]
    counts = [0] * 5
    for s, b in p.values():
        counts[STEM_ELEMENT[s]] += 1
        counts[BRANCH_ELEMENT[b]] += 1
    total = sum(counts)
    group_of = {0: "비겁", 1: "식상", 2: "재성", 3: "관성", 4: "인성"}
    items = []
    for e in range(5):
        st = element_state(counts[e])
        items.append({"element_ko": EL_KO[e], "element_hanja": EL_HANJA[e], "count": counts[e],
                      "percent": round(counts[e] * 100 / total), "state": st, "state_desc": STATE_DESC[st],
                      "group": group_of[(e - ds_el) % 5], "is_me": e == ds_el})
    # 십성 열 가지 개수(일간 빼고 천간·지지 정기)
    tg10: dict[str, int] = dict.fromkeys(["비견", "겁재", "식신", "상관", "편재", "정재", "편관", "정관", "편인", "정인"], 0)
    for k, (s, b) in p.items():
        if k != "day":
            tg10[ten_god(p["day"][0], s)] += 1
        tg10[ten_god(p["day"][0], HIDDEN_STEMS[b][-1][0])] += 1
    n = sum(tg10.values())
    ten = [{"name": t, "group": GROUPS[t], "count": c, "percent": round(c * 100 / n)} for t, c in tg10.items()]
    return {"items": items, "total": total, "generate": GEN, "control": CTRL, "ten_gods": ten}


def strength_band(label: str, percent: int) -> dict:
    return {"label": label, "percent": percent, "desc": BAND_DESC[label],
            "bands": [{"label": lb, "from": lo, "to": hi} for lb, lo, hi in BANDS]}


def prescription(items: list[dict], yong_ko: str) -> list[dict]:
    want = [yong_ko] + [i["element_ko"] for i in items if i["state"] == "부족" and i["element_ko"] != yong_ko]
    out = []
    for el in want[:3]:
        e = EL_KO.index(el)
        why = ("사주의 균형을 잡아 주는 기운(용신)이에요." if el == yong_ko else "사주에 하나도 없는 기운이라 생활에서 채워 주면 좋아요.")
        out.append({"element_ko": el, "element_hanja": EL_HANJA[e], "why": why, **RX[e]})
    return out


def compute(result: dict, shinsal: list[dict], strength_label: str, strength_percent: int, yong_ko: str) -> dict:
    el = elements(result)
    return {"table": table(result, shinsal), "links": links(result), "elements": el,
            "strength": strength_band(strength_label, strength_percent), "prescription": prescription(el["items"], yong_ko)}
