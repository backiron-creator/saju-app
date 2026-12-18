"""가볍게 보는 궁합(2026-12-18, 점신 기능 범위 참고): 띠·별자리·혈액형 두 개만 고르면 바로 보는 재미용 궁합.

- 띠: 두 띠(지지)가 삼합·육합·같은 띠·충·원진·그 밖(보통) 가운데 어디인지
- 별자리: 원소(불 양·사자·사수, 흙 황소·처녀·염소, 바람 쌍둥이·천칭·물병, 물 게·전갈·물고기)가
  같음 / 불-바람·흙-물(어울림) / 불-흙·바람-물(보통) / 불-물·흙-바람(긴장)
- 혈액형: 두 혈액형 짝(과학적 근거 없음, 재미용)
점수는 갈래 기본점 + 두 값으로 정한 -2~+2. 화면 점수는 다른 궁합처럼 기분 좋게 70점대 위로.
"""

from __future__ import annotations

import hashlib

from .reading import ANIMALS, SAMHAP_GROUP, SIX_HARMONY, WONJIN
from .zodiac import SIGNS

TTI_BASE = {"삼합": 95, "육합": 93, "같은띠": 88, "보통": 83, "원진": 75, "충": 73}
STAR_BASE = {"같은원소": 93, "어울림": 91, "보통": 82, "긴장": 75}
BLOOD = ["A", "B", "O", "AB"]
BLOOD_BASE = {"A-A": 86, "A-B": 78, "A-O": 92, "A-AB": 88, "B-B": 84, "B-O": 91, "AB-B": 89, "O-O": 85,
              "AB-O": 83, "AB-AB": 87}
ELEMENT_KO = ["불", "흙", "바람", "물"]
NOTICE = {"tti": "띠(태어난 해의 지지)끼리의 삼합·육합·충·원진으로 본 재미용 궁합이에요. 자세한 궁합은 사주 궁합에서 볼 수 있어요.",
          "star": "별자리의 네 원소(불·흙·바람·물)가 서로 어떻게 어울리는지로 본 재미용 궁합이에요.",
          "blood": "혈액형 궁합은 과학적 근거가 없는 재미용이에요. 가볍게 즐겨 주세요."}
KINDS = {"tti": ANIMALS, "star": [s[1] for s in SIGNS], "blood": BLOOD}


def _jitter(kind: str, a: int, b: int) -> int:
    lo, hi = sorted((a, b))
    return hashlib.sha256(f"{kind}|{lo}|{hi}".encode()).digest()[0] % 5 - 2


def _grade(score: int) -> str:
    return "상" if score >= 88 else "하" if score < 78 else "중"


def tti_category(a: int, b: int) -> str:
    if a == b:
        return "같은띠"
    if SAMHAP_GROUP[a] == SAMHAP_GROUP[b]:
        return "삼합"
    if frozenset((a, b)) in SIX_HARMONY:
        return "육합"
    if (a - b) % 12 == 6:
        return "충"
    if frozenset((a, b)) in WONJIN:
        return "원진"
    return "보통"


def star_category(a: int, b: int) -> str:
    ea, eb = a % 4, b % 4
    if ea == eb:
        return "같은원소"
    pair = {ea, eb}
    if pair in ({0, 2}, {1, 3}):
        return "어울림"
    if pair in ({0, 1}, {2, 3}):
        return "보통"
    return "긴장"


def compute(kind: str, a: int, b: int) -> dict:
    names = KINDS[kind]
    if not (0 <= a < len(names) and 0 <= b < len(names)):
        raise ValueError("고를 수 있는 값이 아니에요.")
    if kind == "tti":
        cat = tti_category(a, b)
        base, key = TTI_BASE[cat], f"simple_compat:tti:{cat}"
        label = f"{names[a]}띠 · {names[b]}띠"
    elif kind == "star":
        cat = star_category(a, b)
        base, key = STAR_BASE[cat], f"simple_compat:star:{cat}"
        label = f"{names[a]} · {names[b]}"
        cat = {"같은원소": f"같은 {ELEMENT_KO[a % 4]}의 별", "어울림": "서로 살려 주는 원소", "보통": "다른 리듬의 원소",
               "긴장": "성질이 다른 원소"}[cat]
    else:
        pair = "-".join(sorted((names[a], names[b])))
        cat, base, key = pair, BLOOD_BASE[pair], f"simple_compat:blood:{pair}"
        label = f"{names[a]}형 · {names[b]}형"
    score = max(60, min(99, base + _jitter(kind, a, b)))
    return {"kind": kind, "a": a, "b": b, "label": label, "category": cat, "score": score, "grade": _grade(score),
            "key": key, "notice": NOTICE[kind]}
