"""지지 사이의 관계: 육합·충·형·파·해.

학파마다 범위가 조금씩 다르다. 여기서는 흔히 쓰는 표를 쓰고 전문가 검수 대상으로 둔다.
지지 번호: 0=자 1=축 2=인 3=묘 4=진 5=사 6=오 7=미 8=신 9=유 10=술 11=해
"""

from __future__ import annotations

from .constants import BRANCHES


def _pairs(*names: str) -> set[frozenset[int]]:
    return {frozenset(BRANCHES.index(ch) for ch in n) for n in names}


# 육합: 자축 인해 묘술 진유 사신 오미
SIX_HARMONY = _pairs("자축", "인해", "묘술", "진유", "사신", "오미")
# 충: 여섯 칸 떨어진 지지
CLASH = {frozenset((b, b + 6)) for b in range(6)}
# 형: 인사신 삼형, 축술미 삼형, 자묘 상형 (두 지지 사이에서 보는 경우만)
PUNISHMENT = _pairs("인사", "사신", "신인", "축술", "술미", "미축", "자묘")
# 자형: 같은 글자끼리 진진 오오 유유 해해
SELF_PUNISHMENT = {BRANCHES.index(ch) for ch in "진오유해"}
# 파: 자유 축진 인해 묘오 사신 술미
DESTRUCTION = _pairs("자유", "축진", "인해", "묘오", "사신", "술미")
# 해: 자미 축오 인사 묘진 신해 유술
HARM = _pairs("자미", "축오", "인사", "묘진", "신해", "유술")

NAMES = ("육합", "충", "형", "파", "해")


def relations(a: int, b: int) -> list[str]:
    """두 지지 사이에 성립하는 관계 이름들(한 쌍에 여럿일 수 있음, 예: 사신 = 육합·형·파)."""
    pair = frozenset((a, b))
    out = []
    if pair in SIX_HARMONY:
        out.append("육합")
    if pair in CLASH:
        out.append("충")
    if pair in PUNISHMENT or (a == b and a in SELF_PUNISHMENT):
        out.append("형")
    if pair in DESTRUCTION:
        out.append("파")
    if pair in HARM:
        out.append("해")
    return out
