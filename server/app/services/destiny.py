"""타고난 운명·액운 방지(2026-12-18, 점신 기능 범위 참고): 태어난 계절, 탄생석, 전생 이야기, 타고난 복(천을귀인),
살풀이(원국 신살을 좋은 쪽으로 쓰는 법), 이번 주 행운의 숫자. 재미·참고용이다.

- 계절: 태어난 달의 지지(절기 기준 월지)
- 탄생석: 양력 생월(널리 쓰이는 탄생석 표)
- 전생·복: 일간
- 살풀이: reading.shinsal 에서 천을귀인(좋은 신살)을 뺀 것
- 행운의 숫자: 프로필 + 그 주(ISO 주)로 1~45 가운데 6개. 같은 주에는 늘 같다.
"""

from __future__ import annotations

import hashlib
from datetime import date

from saju_engine.constants import BRANCHES, STEMS

from .reading import ANIMALS, CHEONEUL, shinsal

SEASON_KO = {"인": "이른 봄", "묘": "한봄", "진": "늦봄", "사": "초여름", "오": "한여름", "미": "늦여름",
             "신": "초가을", "유": "한가을", "술": "늦가을", "해": "초겨울", "자": "한겨울", "축": "늦겨울"}
STONE_NAME = {1: "가넷", 2: "자수정", 3: "아쿠아마린", 4: "다이아몬드", 5: "에메랄드", 6: "진주", 7: "루비", 8: "페리도트",
              9: "사파이어", 10: "오팔", 11: "토파즈", 12: "터키석"}
NUMBERS_NOTE = "재미로 뽑은 숫자예요. 복권이나 내기의 결과와는 관계가 없어요."


def lucky_numbers(seed: str, d: date) -> dict:
    y, w, _ = d.isocalendar()
    h = hashlib.sha256(f"{seed}|numbers|{y}-W{w:02d}".encode()).digest()
    pool, picked, i = list(range(1, 46)), [], 0
    while len(picked) < 6:
        picked.append(pool.pop(int.from_bytes(h[i:i + 2], "big") % len(pool)))
        i += 2
    return {"week": f"{y}-W{w:02d}", "numbers": sorted(picked), "note": NUMBERS_NOTE}


def compute(result: dict, seed: str, today: date) -> dict:
    p = result["pillars"]
    mb = p["month"]["branch"]
    month = int(result["dates"]["solar"][5:7])
    ds = p["day"]["stem"]
    guin = [ANIMALS[b] for b in CHEONEUL[STEMS.index(ds)]]
    sals = [s for s in shinsal(result)[0] if s["name"] != "천을귀인"]
    return {
        "season": {"branch": mb, "name": SEASON_KO[mb], "key": f"destiny_season:{mb}"},
        "stone": {"month": month, "name": STONE_NAME[month], "key": f"destiny_stone:{month}"},
        "past": {"key": f"destiny_past:{ds}"},
        "bok": {"guin": guin, "key": f"destiny_bok:{ds}"},
        "salpuri": [{"name": s["name"], "where": s["where"], "key": f"destiny_salpuri:{s['name']}"} for s in sals],
        "numbers": lucky_numbers(seed, today),
        "day_branch_animal": ANIMALS[BRANCHES.index(p["day"]["branch"])],
    }
