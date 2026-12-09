"""오늘의 행운: 원국 오행에 오늘 일진(천간·지지)을 더했을 때 가장 모자란 오행을 '오늘 채우면 좋은 기운'으로 본다.
그 오행에 전해 오는 색·숫자(하도 수)·방위에서 고르고, 물건은 우리가 정한 목록에서 고른다.
같은 날 같은 프로필이면 늘 같은 결과(sha256 시드). 참고·재미용이다.
"""

from __future__ import annotations

import hashlib
from datetime import date

from saju_engine.derived import ELEMENTS, ELEMENTS_KO, STEM_ELEMENT
from saju_engine.pillars import day_pillar

# 지지의 오행(본기): 자수 축토 인목 묘목 진토 사화 오화 미토 신금 유금 술토 해수
BRANCH_ELEMENT = [4, 2, 0, 0, 2, 1, 1, 2, 3, 3, 2, 4]

TABLE = {
    "wood": {"colors": ["초록", "연두", "청록"], "numbers": [3, 8], "direction": "동쪽",
             "items": ["작은 화분", "나무 젓가락", "초록 손수건", "허브차", "종이 노트"]},
    "fire": {"colors": ["빨강", "주황", "분홍"], "numbers": [2, 7], "direction": "남쪽",
             "items": ["향초", "붉은 펜", "따뜻한 차", "햇빛 산책", "선글라스"]},
    "earth": {"colors": ["노랑", "베이지", "갈색"], "numbers": [5, 10], "direction": "가운데(가까운 곳)",
              "items": ["도자기 컵", "고구마 간식", "가죽 지갑", "쿠션", "흙 냄새 나는 산책길"]},
    "metal": {"colors": ["흰색", "은색", "금색"], "numbers": [4, 9], "direction": "서쪽",
              "items": ["은 반지", "금속 열쇠고리", "흰 셔츠", "동전", "손목시계"]},
    "water": {"colors": ["검정", "남색", "파랑"], "numbers": [1, 6], "direction": "북쪽",
              "items": ["물 한 병", "파란 볼펜", "우산", "어항 사진", "검은 머그컵"]},
}


def _pick(h: bytes, i: int, seq: list):
    return seq[h[i] % len(seq)]


def compute(result: dict, d: date, seed: str) -> dict:
    counts = dict(result["elements"])
    p = day_pillar(d)
    counts[ELEMENTS[STEM_ELEMENT[p.stem]]] += 1
    counts[ELEMENTS[BRANCH_ELEMENT[p.branch]]] += 1
    h = hashlib.sha256(f"{seed}|lucky|{d.isoformat()}".encode()).digest()
    low = min(counts.values())
    weakest = [e for e in ELEMENTS if counts[e] == low]
    el = _pick(h, 0, weakest)
    t = TABLE[el]
    return {
        "element": el,
        "element_ko": ELEMENTS_KO[el],
        "color": _pick(h, 1, t["colors"]),
        "number": _pick(h, 2, t["numbers"]),
        "direction": t["direction"],
        "item": _pick(h, 3, t["items"]),
        "reason": f"오늘 일진({p.name})까지 더하면 {ELEMENTS_KO[el]}({_hanja(el)}) 기운이 가장 적어서, 이 기운을 채우는 것들을 골랐어요.",
    }


def _hanja(el: str) -> str:
    return {"wood": "木", "fire": "火", "earth": "土", "metal": "金", "water": "水"}[el]
