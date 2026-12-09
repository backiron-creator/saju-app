"""타로: 78장(메이저 22 + 마이너 56). 카드 그림은 앱이 그리는 우리만의 디자인이고, 풀이는 새로 쓴 문장
(콘텐츠 tarot:<코드>:up|rev)을 운영자 웹에서 검수·게시해 쓴다.

- 오늘의 카드: 사용자·날짜로 정해지는 한 장(하루 동안 다시 열어도 같음)
- 세 장 뽑기: 매번 새로 섞어 과거·현재·미래 세 자리에 한 장씩
역방향 확률은 REVERSED_RATE.
"""

from __future__ import annotations

import hashlib
import random

REVERSED_RATE = 0.3

MAJOR = ["바보", "마법사", "여사제", "여황제", "황제", "교황", "연인", "전차", "힘", "은둔자", "운명의 수레바퀴",
         "정의", "매달린 사람", "죽음", "절제", "악마", "탑", "별", "달", "태양", "심판", "세계"]
SUITS = {"wands": "완드", "cups": "컵", "swords": "소드", "pentacles": "펜타클"}
RANKS = ["에이스", "2", "3", "4", "5", "6", "7", "8", "9", "10", "시종", "기사", "여왕", "왕"]


def _deck() -> list[dict]:
    cards = [{"code": f"major{i:02d}", "name": name, "arcana": "major", "suit": None, "number": i}
             for i, name in enumerate(MAJOR)]
    for suit, ko in SUITS.items():
        for i, rank in enumerate(RANKS, 1):
            cards.append({"code": f"{suit}{i:02d}", "name": f"{ko} {rank}", "arcana": "minor", "suit": suit,
                          "number": i})
    return cards


DECK = _deck()
SPREAD_THREE = [("past", "과거"), ("present", "현재"), ("future", "미래")]


def _card(c: dict, reversed_: bool) -> dict:
    side = "rev" if reversed_ else "up"
    return c | {"reversed": reversed_, "content_key": f"tarot:{c['code']}:{side}"}


def daily(user_id: str, day: str) -> dict:
    rng = random.Random(hashlib.sha256(f"tarot|{user_id}|{day}".encode()).digest())
    return _card(rng.choice(DECK), rng.random() < REVERSED_RATE)


def draw_three(rng: random.Random | None = None) -> list[dict]:
    rng = rng or random.SystemRandom()
    picks = rng.sample(DECK, 3)
    return [_card(c, rng.random() < REVERSED_RATE) | {"position": pos, "position_label": label}
            for c, (pos, label) in zip(picks, SPREAD_THREE)]
