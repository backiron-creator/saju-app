"""타로: 78장(메이저 22 + 마이너 56). 카드 그림은 앱이 그리는 우리만의 디자인이고, 풀이는 새로 쓴 문장을
운영자 웹에서 검수·게시해 쓴다.

- 오늘의 카드: 사용자·날짜로 정해지는 한 장(하루 동안 다시 열어도 같음)
- 뽑기(스프레드): 세 장(과거·현재·미래), 예/아니오 한 장, 두 갈래 선택 다섯 장, 켈틱 크로스 열 장(유료 tarot_deep)
- 주제: 종합·연애·재물·직장. 카드 풀이 = 기본 문장(tarot:<코드>:up|rev) + 주제 문장(tarot_<주제>:<코드>:up|rev)
  + 자리 설명. 주제 문장 키를 tarot_love: 처럼 따로 둔 것은 기본 키의 "키:번호" 찾기에 섞이지 않게 하려고.
- 카드 사전(키워드·상징·기운)은 rules/tarot_cards.json. 기운(tone, -2~2)으로 점수와 예/아니오를 정한다.
- 점수는 기분 좋게: 한 장 76~92점, 펼친 카드 전체는 대체로 80점대.
역방향 확률은 REVERSED_RATE.
"""

from __future__ import annotations

import hashlib
import json
import random
from collections import Counter
from functools import lru_cache
from pathlib import Path

REVERSED_RATE = 0.3

MAJOR = ["바보", "마법사", "여사제", "여황제", "황제", "교황", "연인", "전차", "힘", "은둔자", "운명의 수레바퀴",
         "정의", "매달린 사람", "죽음", "절제", "악마", "탑", "별", "달", "태양", "심판", "세계"]
SUITS = {"wands": "완드", "cups": "컵", "swords": "소드", "pentacles": "펜타클"}
RANKS = ["에이스", "2", "3", "4", "5", "6", "7", "8", "9", "10", "시종", "기사", "여왕", "왕"]
SUIT_INFO = {
    "wands": ("불", "열정과 행동"), "cups": ("물", "감정과 관계"),
    "swords": ("바람", "생각과 판단"), "pentacles": ("흙", "재물과 현실"),
}

TOPICS = {"general": "종합", "love": "연애", "money": "재물", "work": "직장·학업"}

# 스프레드: 자리(코드, 이름, 이 자리가 뜻하는 것)
SPREADS: dict[str, dict] = {
    "three": {
        "label": "세 장 · 과거 현재 미래", "short": "세 장",
        "desc": "지나온 흐름, 지금 모습, 다가올 일을 한 장씩 차근차근 짚어 봐요.",
        "positions": [("past", "과거", "지나온 흐름을 보여 주는 자리예요."),
                      ("present", "현재", "지금 내 모습과 놓인 상황을 보여 주는 자리예요."),
                      ("future", "미래", "이대로 흘러갈 때 다가올 일을 보여 주는 자리예요.")],
    },
    "yesno": {
        "label": "예 / 아니오 한 장", "short": "예/아니오",
        "desc": "궁금한 것 하나를 떠올리고 한 장으로 가볍게 답을 들어 봐요.",
        "positions": [("answer", "답", "떠올린 질문에 카드가 건네는 답이에요.")],
    },
    "choice": {
        "label": "두 갈래 선택 · 다섯 장", "short": "두 갈래 선택",
        "desc": "A와 B 사이에서 고민될 때, 각각을 골랐을 때의 과정과 결과, 그리고 조언을 봐요.",
        "positions": [("a_path", "A · 과정", "A를 골랐을 때 겪게 될 과정이에요."),
                      ("a_result", "A · 결과", "A를 골랐을 때 닿게 될 결과예요."),
                      ("b_path", "B · 과정", "B를 골랐을 때 겪게 될 과정이에요."),
                      ("b_result", "B · 결과", "B를 골랐을 때 닿게 될 결과예요."),
                      ("advice", "조언", "어느 쪽을 고르든 마음에 담아 두면 좋은 조언이에요.")],
    },
    "celtic": {
        "label": "켈틱 크로스 · 열 장", "short": "켈틱 크로스", "item": "tarot_deep",
        "desc": "열 장으로 지금 상황, 가로막는 것, 속마음, 주변, 바람과 결과까지 깊게 풀어 봐요.",
        "positions": [("situation", "지금 상황", "지금 고민의 한가운데를 보여 주는 자리예요."),
                      ("challenge", "가로막는 것", "지금 넘어야 할 고비나 엇갈리는 힘을 보여 주는 자리예요."),
                      ("root", "마음 깊은 곳", "겉으로 드러나지 않은 속마음과 바탕을 보여 주는 자리예요."),
                      ("past", "지나온 일", "얼마 전 지나온 일, 이제 멀어져 가는 흐름이에요."),
                      ("goal", "바라는 모습", "내가 의식하고 바라는 모습, 닿고 싶은 곳이에요."),
                      ("near", "가까운 앞날", "곧 다가올 흐름을 보여 주는 자리예요."),
                      ("self", "나의 태도", "이 일을 대하는 나의 태도와 마음가짐이에요."),
                      ("env", "주변 환경", "주변 사람과 환경이 나에게 주는 영향이에요."),
                      ("hope", "바람과 걱정", "내가 바라는 것과 걱정하는 것이 함께 담긴 자리예요."),
                      ("outcome", "결과", "지금 흐름이 이어질 때 닿게 될 결과예요.")],
    },
}

# 목록에는 안 보이고 이달의 타로·주제 타로가 쓰는 스프레드
SPREADS["month"] = {
    "label": "이달의 타로 · 세 장", "short": "이달의 타로", "hidden": True,
    "desc": "이번 달 초·중순·말의 흐름을 한 장씩 봐요.",
    "positions": [("early", "이달 초", "달이 시작될 무렵의 분위기와 먼저 챙길 일이에요."),
                  ("mid", "이달 중순", "한가운데에서 만나게 될 흐름이에요."),
                  ("late", "이달 말", "달을 마무리하며 거두게 될 것이에요.")],
}
SPREADS["seasons"] = {
    "label": "사계절 · 네 장", "short": "사계절", "hidden": True,
    "desc": "한 해를 봄·여름·가을·겨울로 나눠 한 장씩 봐요.",
    "positions": [("spring", "봄(1~3월)", "한 해를 여는 때의 흐름이에요."),
                  ("summer", "여름(4~6월)", "힘이 붙고 바빠지는 때의 흐름이에요."),
                  ("autumn", "가을(7~9월)", "거두고 정리하는 때의 흐름이에요."),
                  ("winter", "겨울(10~12월)", "한 해를 마무리하며 다음을 준비하는 때예요.")],
}

# 2027 주제별 타로: 2026-12-18 점신 '테마별 타로' 범위를 참고해 주제와 문구를 새로 정함.
THEMES = [
    {"code": "y2027_year", "title": "2027년, 내 한 해는 어떻게 흘러갈까?", "tags": ["#한해흐름", "#사계절"],
     "spread": "seasons", "topic": "general"},
    {"code": "y2027_new_love", "title": "2027년, 새 인연은 언제쯤 다가올까? (혼자일 때)", "tags": ["#새인연", "#설렘"],
     "spread": "three", "topic": "love"},
    {"code": "y2027_couple", "title": "2027년, 우리 둘의 사랑은 어떻게 자랄까? (함께일 때)", "tags": ["#커플", "#관계"],
     "spread": "three", "topic": "love"},
    {"code": "y2027_money", "title": "2027년, 돈이 모이는 길은 어디에 있을까?", "tags": ["#재물", "#기회"],
     "spread": "three", "topic": "money"},
    {"code": "y2027_work", "title": "2027년, 일과 공부에서 한 단계 올라설까?", "tags": ["#직장", "#합격"],
     "spread": "three", "topic": "work"},
    {"code": "y2027_move", "title": "2027년, 이직·이사 같은 큰 변화를 해도 될까?", "tags": ["#변화", "#결정"],
     "spread": "yesno", "topic": "work"},
    {"code": "y2027_care", "title": "2027년, 내 몸과 마음이 보내는 신호는?", "tags": ["#건강", "#쉼"],
     "spread": "three", "topic": "general"},
    {"code": "y2027_wish", "title": "2027년, 꼭 이루고 싶은 소원 하나 이뤄질까?", "tags": ["#소원", "#응원"],
     "spread": "yesno", "topic": "general"},
]
THEME_BY_CODE = {t["code"]: t for t in THEMES}


@lru_cache
def _meta() -> dict:
    p = Path(__file__).resolve().parent.parent / "rules" / "tarot_cards.json"
    return json.loads(p.read_text(encoding="utf-8"))["cards"]


def _deck() -> list[dict]:
    cards = [{"code": f"major{i:02d}", "name": name, "arcana": "major", "suit": None, "number": i}
             for i, name in enumerate(MAJOR)]
    for suit, ko in SUITS.items():
        for i, rank in enumerate(RANKS, 1):
            cards.append({"code": f"{suit}{i:02d}", "name": f"{ko} {rank}", "arcana": "minor", "suit": suit,
                          "number": i})
    return cards


DECK = _deck()
SPREAD_THREE = [(c, label) for c, label, _ in SPREADS["three"]["positions"]]


def info(code: str) -> dict:
    """사전 정보: keywords_up·keywords_rev·symbol·tone"""
    return _meta()[code]


def card_score(code: str, reversed_: bool) -> int:
    t = info(code)["tone"]
    return 80 - 2 * t if reversed_ else 84 + 4 * t


def _card(c: dict, reversed_: bool) -> dict:
    side = "rev" if reversed_ else "up"
    m = info(c["code"])
    return c | {"reversed": reversed_, "content_key": f"tarot:{c['code']}:{side}",
                "keywords": m["keywords_rev" if reversed_ else "keywords_up"], "symbol": m["symbol"],
                "score": card_score(c["code"], reversed_)}


def topic_key(code: str, reversed_: bool, topic: str) -> str | None:
    return None if topic == "general" else f"tarot_{topic}:{code}:{'rev' if reversed_ else 'up'}"


def daily(user_id: str, day: str) -> dict:
    rng = random.Random(hashlib.sha256(f"tarot|{user_id}|{day}".encode()).digest())
    return _card(rng.choice(DECK), rng.random() < REVERSED_RATE)


def draw(spread: str = "three", topic: str = "general", rng: random.Random | None = None) -> list[dict]:
    rng = rng or random.SystemRandom()
    pos = SPREADS[spread]["positions"]
    picks = rng.sample(DECK, len(pos))
    out = []
    for c, (code, label, desc) in zip(picks, pos):
        card = _card(c, rng.random() < REVERSED_RATE)
        out.append(card | {"position": code, "position_label": label, "position_desc": desc,
                           "topic_key": topic_key(c["code"], card["reversed"], topic)})
    return out


def monthly(user_id: str, month: str) -> list[dict]:
    """이달의 타로: 사용자·달로 정해지는 세 장(한 달 동안 다시 열어도 같음)."""
    rng = random.Random(hashlib.sha256(f"tarot|month|{user_id}|{month}".encode()).digest())
    return draw("month", "general", rng)


def draw_three(rng: random.Random | None = None) -> list[dict]:
    return draw("three", "general", rng)


# ---------- 예/아니오 ----------

def yes_no(card: dict) -> dict:
    """바로 선 밝은 카드·거꾸로 선 어두운 카드(풀려 감)는 '예', 그 사이는 '조금 기다려요'."""
    t = info(card["code"])["tone"]
    v = t if not card["reversed"] else (1 if t <= -1 else (-1 if t >= 2 else 0))
    if v >= 1:
        return {"answer": "yes", "label": "예",
                "text": "카드는 밝게 고개를 끄덕이고 있어요. 마음먹은 쪽으로 한 걸음 내디뎌 봐도 좋아요."}
    if v == 0:
        return {"answer": "maybe", "label": "조금 기다려요",
                "text": "아직 답이 무르익는 중이에요. 조금만 더 지켜보고 준비하면 좋은 쪽으로 기울 거예요."}
    return {"answer": "not_yet", "label": "지금은 아니에요",
            "text": "지금 당장보다는 때를 조금 늦추라는 신호예요. 준비를 더 하면 더 좋은 기회가 와요."}


# ---------- 전체 흐름 ----------

def _josa(word: str, with_final: str, without: str) -> str:
    ch = word[-1]
    if "가" <= ch <= "힣":
        return word + (with_final if (ord(ch) - 0xAC00) % 28 else without)
    return word + (with_final if ch in "0136789" else without)  # 숫자 끝(예: 컵 10)


_COUNT = ["", "한", "두", "세", "네", "다섯", "여섯", "일곱", "여덟", "아홉", "열"]


def _n(k: int) -> str:
    """세는 말: 3 → '세 장'"""
    return f"{_COUNT[k]} 장" if 0 < k < len(_COUNT) else f"{k}장"


def _grade(score: int) -> str:
    return "아주 좋음" if score >= 88 else "좋음" if score >= 82 else "무난함"


def summary(cards: list[dict], topic: str = "general") -> dict:
    """펼친 카드 전체를 한데 묶은 흐름 풀이와 점수(기분 좋게, 대체로 80점대)."""
    n = len(cards)
    up = sum(not c["reversed"] for c in cards)
    majors = sum(c["arcana"] == "major" for c in cards)
    score = max(74, min(96, round(sum(c["score"] for c in cards) / n) + 2))
    parts = []
    if n == 1:
        c = cards[0]
        parts.append(f"한 장의 카드 {_josa(c['name'], '이', '가')} {'바로 서서' if not c['reversed'] else '거꾸로 서서'} "
                     f"'{c['keywords'][0]}'의 기운을 전하고 있어요.")
    else:
        if up == n:
            parts.append(f"{_n(n)} 모두 바로 섰어요. 흐름이 막힘없이 순하게 이어지는 좋은 배치예요.")
        elif up * 2 >= n:
            parts.append(f"{_n(n)} 중 {_n(up)}이 바로 섰어요. 큰 흐름은 밝고, 거꾸로 선 카드는 조금만 신경 쓰면 "
                         "되는 부분을 알려 줘요.")
        else:
            parts.append(f"{_n(n)} 중 {_n(n - up)}이 거꾸로 섰어요. 지금은 속도를 늦추고 안을 다지는 때라는 뜻이라, "
                         "오히려 차분히 준비하면 다음 흐름이 훨씬 밝아져요.")
        if majors * 2 > n:
            parts.append(f"메이저 카드가 {_n(majors)}이나 나왔어요. 지금 고민이 삶의 큰 흐름과 닿아 있는 중요한 때라는 뜻이에요.")
        elif majors:
            parts.append(f"메이저 카드가 {_n(majors)} 섞여 있어요. "
                         f"{'그 카드가' if majors == 1 else '그 카드들이'} 이번 흐름의 중심을 잡아 줘요.")
        suits = Counter(c["suit"] for c in cards if c["suit"])
        if suits:
            s, k = suits.most_common(1)[0]
            if k >= 2:
                el, theme = SUIT_INFO[s]
                parts.append(f"{SUITS[s]} 카드가 {_n(k)}으로 가장 많아요. {el}의 기운, 곧 {_josa(theme, '이', '가')} 이번 이야기의 열쇠예요.")
    best = max(cards, key=lambda c: c["score"])
    parts.append(f"가장 힘이 되어 주는 카드는 {_josa(best['name'], '이에요', '예요')}. "
                 f"'{', '.join(best['keywords'][:2])}'의 기운을 믿고 나아가 보세요.")
    parts.append({
        "general": "카드는 정해진 미래가 아니라 지금 마음을 비추는 거울이에요. 좋은 기운은 크게 받고, 조심할 점은 가볍게 챙겨 주세요.",
        "love": "사랑은 두 사람이 함께 만들어 가는 것이라, 카드가 알려 준 마음을 작은 표현 하나로 옮겨 보면 흐름이 더 따뜻해져요.",
        "money": "재물은 서두르기보다 꾸준함이 지켜 줘요. 카드가 짚어 준 부분만 챙겨도 마음이 한결 넉넉해질 거예요.",
        "work": "일은 한 걸음씩 쌓이는 것이라, 카드가 알려 준 강점을 살리면 노력이 제대로 빛을 볼 거예요.",
    }[topic])
    return {"score": score, "grade": _grade(score), "text": " ".join(parts)}


def cards_dictionary() -> list[dict]:
    return [c | {k: v for k, v in info(c["code"]).items() if k != "tone"} for c in DECK]
