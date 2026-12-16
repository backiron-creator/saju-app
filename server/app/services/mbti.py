"""MBTI × 사주 × 타로 함께 보기.

DB 를 쓰지 않는 순수 계산이고, 문장은 콘텐츠 키(mbti_*)로만 돌려준다(api 가 검수·게시 문장을 붙임).
이 앱이 정한 재미용 규칙이다(MBTI 와 사주 사이에 정해진 이론이 있는 것은 아님).

- 사주로 본 MBTI: rules/mbti.json 가중치로 축마다 십성 무리·십성·오행 개수·음양을 더해 큰 쪽 글자를 고른다.
- 내 MBTI 와 견주기: 같은 축은 "타고난 그대로"(same), 다른 축은 "살면서 길러진 모습"(diff) 문장.
- 기질 무리: NT·NF·SJ·SP(MBTI 를 넷으로 나눌 때 흔히 쓰는 묶음). 일간 오행 × 기질 문장.
- 오늘의 타로: /tarot/today 와 같은 카드. 카드 기운(오행)이 용신·희신이면 good, 기신이면 care, 나머지 mid.
  카드 기운: 완드=화(불), 컵=수(물), 소드=금(쇠·바람), 펜타클=토(땅).
  메이저는 전해 오는 원소(불·물·흙·바람)로 보고, 바람은 메이저에서 목(바람이 나무를 키움)으로 둔다.
- 점수: base + 일치한 축 × per_match + 카드 보너스(80점대가 평균이 되게).
"""

from __future__ import annotations

import json
from functools import lru_cache
from pathlib import Path

from saju_engine.constants import BRANCHES, STEMS
from saju_engine.derived import ELEMENTS, ELEMENTS_KO

from . import reading, tarot

RULES = Path(__file__).resolve().parents[1] / "rules" / "mbti.json"
AXES = ["EI", "SN", "TF", "JP"]
AXIS_LABEL = {"EI": "에너지 방향", "SN": "알아차리는 방식", "TF": "판단하는 기준", "JP": "생활하는 방식"}
LETTER_KO = {"E": "외향", "I": "내향", "S": "감각", "N": "직관", "T": "사고", "F": "감정", "J": "계획", "P": "유연"}
TYPES = [a + b + c + d for a in "EI" for b in "SN" for c in "TF" for d in "JP"]
# 이 앱이 붙인 별명
NICKNAMES = {
    "ISTJ": "믿음직한 기록가", "ISFJ": "다정한 지킴이", "INFJ": "조용한 등불", "INTJ": "멀리 보는 설계자",
    "ISTP": "손끝의 해결사", "ISFP": "느린 걸음 예술가", "INFP": "마음속 정원사", "INTP": "호기심 연구가",
    "ESTP": "현장의 승부사", "ESFP": "분위기 메이커", "ENFP": "반짝이는 탐험가", "ENTP": "아이디어 발명가",
    "ESTJ": "든든한 반장", "ESFJ": "모두의 살림꾼", "ENFJ": "따뜻한 길잡이", "ENTJ": "앞장서는 지휘관",
}
EL_KO = [ELEMENTS_KO[e] for e in ELEMENTS]  # 목 화 토 금 수
SUIT_EL = {"wands": 1, "cups": 4, "swords": 3, "pentacles": 2}
# 메이저 0~21: 바람→목(0), 불→화(1), 흙→토(2), 물→수(4)
MAJOR_EL = [0, 0, 4, 2, 1, 2, 0, 4, 1, 2, 1, 0, 4, 4, 1, 2, 1, 0, 4, 1, 1, 2]


@lru_cache
def rules() -> dict:
    return json.loads(RULES.read_text(encoding="utf-8"))


def temperament(t: str) -> str:
    return t[1] + (t[2] if t[1] == "N" else t[3])  # NT·NF·SJ·SP


def normalize(t: str | None) -> str | None:
    if not t:
        return None
    t = t.strip().upper()
    if t not in TYPES:
        raise ValueError(t)
    return t


def card_element(c: dict) -> int:
    return MAJOR_EL[c["number"]] if c["arcana"] == "major" else SUIT_EL[c["suit"]]


def _side_score(spec: dict, groups: dict, gods: dict, els: dict, yang: int) -> float:
    s = sum(w * groups.get(g, 0) for g, w in spec.get("groups", {}).items())
    s += sum(w * gods.get(g, 0) for g, w in spec.get("gods", {}).items())
    s += sum(w * els.get(e, 0) for e, w in spec.get("elements", {}).items())
    s += spec.get("yang", 0) * max(yang, 0) + spec.get("yin", 0) * max(-yang, 0)
    return s


def saju_axes(result: dict) -> list[dict]:
    """사주로 본 MBTI 네 축. pct 는 고른 글자 쪽 비율(50~100)."""
    gods: dict[str, int] = {}
    groups: dict[str, int] = {}
    for k, v in result["ten_gods"].items():
        if v in reading.GROUPS:
            gods[v] = gods.get(v, 0) + 1
            groups[reading.GROUPS[v]] = groups.get(reading.GROUPS[v], 0) + 1
    els = {ELEMENTS_KO[e]: n for e, n in result["elements"].items()}
    yang = 0
    for p in result["pillars"].values():
        if p:
            yang += 1 if STEMS.index(p["stem"]) % 2 == 0 else -1
            yang += 1 if BRANCHES.index(p["branch"]) % 2 == 0 else -1
    out = []
    for ax in AXES:
        a, b = ax
        sa = _side_score(rules()["axes"][ax][a], groups, gods, els, yang)
        sb = _side_score(rules()["axes"][ax][b], groups, gods, els, yang)
        pick = a if sa >= sb else b
        tot = sa + sb
        pct = 50 if tot == 0 else round(100 * max(sa, sb) / tot)
        out.append({"axis": ax, "label": AXIS_LABEL[ax], "saju_letter": pick, "saju_pct": pct,
                    "scores": {a: round(sa, 2), b: round(sb, 2)}})
    return out


def compute(result: dict, mbti: str | None, card: dict) -> dict:
    axes = saju_axes(result)
    saju_type = "".join(x["saju_letter"] for x in axes)
    known = mbti is not None
    mine = mbti or saju_type
    matches = 0
    for x, letter in zip(axes, mine):
        same = x["saju_letter"] == letter
        matches += same
        x |= {"my_letter": letter, "my_letter_ko": LETTER_KO[letter], "saju_letter_ko": LETTER_KO[x["saju_letter"]],
              "same": same, "key": f"mbti_axis:{letter}:{'same' if same else 'diff'}:1"}

    st = reading.strength(result)
    gods = reading.yongshin(result, st)["gods"]
    day_el = EL_KO[st["day_element"]]
    temp = temperament(mine)

    ce = card_element(card)
    rel = "good" if ce in (gods["yong"], gods["hee"]) else "care" if ce == gods["gi"] else "mid"
    sc = rules()["score"]
    score = sc["base"] + sc["per_match"] * (matches if known else 4) + sc["card"][rel]

    return {
        "mbti": mbti,
        "type": mine,
        "nickname": NICKNAMES[mine],
        "type_key": f"mbti_type:{mine}:1",
        "saju_type": saju_type,
        "saju_nickname": NICKNAMES[saju_type],
        "matches": matches if known else None,
        "axes": axes,
        "temperament": temp,
        "day_master": {"stem": result["pillars"]["day"]["stem"], "element_ko": day_el,
                       "key": f"mbti_el:{day_el}:{temp}:1"},
        "yong_element_ko": EL_KO[gods["yong"]],
        "tarot": card | {"element_ko": EL_KO[ce], "relation": rel, "advice_key": f"mbti_tarot:{temp}:{rel}:1"},
        "score": score,
        "summary_key": f"mbti_all:{temp}:{EL_KO[gods['yong']]}:1",
    }


def all_keys() -> list[str]:
    keys = [f"mbti_type:{t}:1" for t in TYPES]
    keys += [f"mbti_axis:{c}:{s}:1" for c in LETTER_KO for s in ("same", "diff")]
    temps = ["NT", "NF", "SJ", "SP"]
    keys += [f"mbti_el:{e}:{t}:1" for e in EL_KO for t in temps]
    keys += [f"mbti_tarot:{t}:{r}:1" for t in temps for r in ("good", "mid", "care")]
    keys += [f"mbti_all:{t}:{e}:1" for t in temps for e in EL_KO]
    return keys


def today_card(user_id: str, day: str) -> dict:
    """/tarot/today 와 같은 카드."""
    return tarot.daily(user_id, day)
