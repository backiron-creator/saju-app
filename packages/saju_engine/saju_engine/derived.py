"""원국에서 나오는 파생값: 오행, 음양, 십성, 지장간.

표는 명리 전문가 1회 검수 대상이다(docs/engine-decisions.md).
"""

from __future__ import annotations

from .constants import BRANCHES, STEMS

ELEMENTS = ["wood", "fire", "earth", "metal", "water"]
ELEMENTS_KO = {"wood": "목", "fire": "화", "earth": "토", "metal": "금", "water": "수"}

# 천간 오행: 갑을 목, 병정 화, 무기 토, 경신 금, 임계 수. 짝수 번호가 양.
STEM_ELEMENT = [i // 2 for i in range(10)]
# 지지 오행: 자 수, 축 토, 인 목, 묘 목, 진 토, 사 화, 오 화, 미 토, 신 금, 유 금, 술 토, 해 수
BRANCH_ELEMENT = [4, 2, 0, 0, 2, 1, 1, 2, 3, 3, 2, 4]

# 지장간: (천간 번호, 일수) — 여기, 중기, 정기 순. 마지막이 정기(본기).
# 한국 만세력에서 흔히 쓰는 표. 신(申)의 여기는 무(戊)로 둔다(일부는 기(己)).
HIDDEN_STEMS: list[list[tuple[int, int]]] = [
    [(8, 10), (9, 20)],  # 자: 임 계
    [(9, 9), (7, 3), (5, 18)],  # 축: 계 신 기
    [(4, 7), (2, 7), (0, 16)],  # 인: 무 병 갑
    [(0, 10), (1, 20)],  # 묘: 갑 을
    [(1, 9), (9, 3), (4, 18)],  # 진: 을 계 무
    [(4, 7), (6, 7), (2, 16)],  # 사: 무 경 병
    [(2, 10), (5, 9), (3, 11)],  # 오: 병 기 정
    [(3, 9), (1, 3), (5, 18)],  # 미: 정 을 기
    [(4, 7), (8, 7), (6, 16)],  # 신: 무 임 경
    [(6, 10), (7, 20)],  # 유: 경 신
    [(7, 9), (3, 3), (4, 18)],  # 술: 신 정 무
    [(4, 7), (0, 7), (8, 16)],  # 해: 무 갑 임
]


def main_hidden_stem(branch: int) -> int:
    """지지의 정기(본기) 천간. 지지의 십성은 정기로 본다."""
    return HIDDEN_STEMS[branch][-1][0]


def ten_god(day_stem: int, other_stem: int) -> str:
    """일간 기준 다른 천간의 십성."""
    me, it = STEM_ELEMENT[day_stem], STEM_ELEMENT[other_stem]
    same_polarity = day_stem % 2 == other_stem % 2
    rel = (it - me) % 5  # 0 같음, 1 내가 생함, 2 내가 극함, 3 나를 극함, 4 나를 생함
    names = {
        0: ("비견", "겁재"),
        1: ("식신", "상관"),
        2: ("편재", "정재"),
        3: ("편관", "정관"),
        4: ("편인", "정인"),
    }[rel]
    return names[0] if same_polarity else names[1]


def element_counts(stems: list[int], branches: list[int]) -> dict[str, int]:
    """천간·지지 글자 수로 센 오행 개수(지장간 가중치 없음)."""
    counts = dict.fromkeys(ELEMENTS, 0)
    for s in stems:
        counts[ELEMENTS[STEM_ELEMENT[s]]] += 1
    for b in branches:
        counts[ELEMENTS[BRANCH_ELEMENT[b]]] += 1
    return counts


def describe_stem(s: int) -> dict:
    return {"stem": STEMS[s], "element": ELEMENTS[STEM_ELEMENT[s]], "yin_yang": "yang" if s % 2 == 0 else "yin"}


def hidden_stems_of(branch: int, day_stem: int) -> list[dict]:
    roles = ["여기", "중기", "정기"] if len(HIDDEN_STEMS[branch]) == 3 else ["여기", "정기"]
    return [
        {"stem": STEMS[s], "days": days, "role": role, "ten_god": ten_god(day_stem, s)}
        for (s, days), role in zip(HIDDEN_STEMS[branch], roles)
    ]


def branch_name(b: int) -> str:
    return BRANCHES[b]
