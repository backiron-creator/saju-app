"""꿈해몽 문장 검색.

"어제 앞산에 불이 난 꿈"처럼 문장을 넣어도 그 안의 낱말(산, 불)을 찾아 풀이를 보여 준다.

- 꿈 항목마다 키워드 말고도 같은 뜻의 말(also)과 함께 보면 좋은 항목(related)을
  rules/dream_words.json 에 적어 둔다. 예: 불 = 화재·산불·불길·~불나 …, 함께 보기 = 연기·화산.
- 말 앞에 ~ 를 붙이면 '움직씨 줄기'로 보고 글자를 자모로 풀어 맞춘다.
  "~불나" 는 불나다·불났어·불난·불이 나서(띄어쓰기는 무시) 모두에 맞는다.
- 한 글자 낱말(산, 불, 물, 개 …)은 엉뚱한 낱말 속에서 잘못 걸리기 쉬워서
  어절 단위로 본다: 그 글자로 시작하고 뒤가 조사(이·가·을·에서 …)이거나 아무것도 없을 때,
  또는 앞산·뒷산처럼 앞에 말이 붙은 합성어일 때(동물·선물처럼 뜻이 다른 낱말은 뺀다)만 맞는다.
- 그래도 못 찾은 낱말은 조사·어미를 떼고 키워드·풀이 글에 들어 있는지 찾아 아래쪽에 보여 준다.
"""

from __future__ import annotations

import json
import re
from dataclasses import dataclass, field
from functools import lru_cache
from pathlib import Path

WORDS_PATH = Path(__file__).resolve().parents[1] / "rules" / "dream_words.json"

# 점수: 높을수록 위에
DIRECT, ALIAS, COMPOUND, CONTAINS, RELATED, TEXT = 100, 90, 75, 60, 40, 20

# 낱말 뒤에 붙는 조사·어미(긴 것부터 뗀다)
PARTICLES = sorted({
    "이", "가", "을", "를", "은", "는", "에", "의", "와", "과", "도", "만", "로", "으로", "에서", "에게", "한테",
    "께", "께서", "랑", "이랑", "하고", "처럼", "같이", "까지", "부터", "보다", "마저", "조차", "이나", "나", "이며",
    "에서는", "에서도", "에는", "에도", "으로는", "로는", "이랑은", "들", "들이", "들을", "들은", "들도", "들과",
    "꿈", "꿈을", "꿈이", "꿈은", "꿈에", "꿈에서", "속", "속에", "속에서", "위", "위에", "위로", "아래", "밑", "옆",
    "안", "안에", "안으로", "밖", "밖으로", "쪽", "쪽으로", "이야", "야", "이요", "요", "이에요", "예요", "이었어", "였어",
}, key=len, reverse=True)
# 이 조사로 시작하면 뒤에 무엇이 와도 된다(불이난 → 불 + 이 + 난, 산에서 → 산 + 에서)
OPEN_PARTICLES = ("이", "가", "을", "를", "은", "는", "에", "으로", "와", "과", "도", "한테", "에게", "랑", "처럼")
# 한 글자 낱말이 끝에 붙었지만 뜻이 다른 말(합성어로 보지 않는다)
COMPOUND_STOP = {
    "동물", "건물", "보물", "선물", "제물", "괴물", "작물", "음식물", "인물", "생물", "식물", "선물", "약물", "문물",
    "계산", "부산", "재산", "유산", "생산", "출산", "우산", "청산", "환산", "합산", "예산", "결산", "공산", "광산",
    "결혼", "이불", "후불", "선불", "지불", "환불", "반달", "배달", "전달", "도달", "발달", "수달",
    "소개", "한개", "두개", "세개", "몇개", "안개", "무지개", "베개", "덮개", "지우개", "이쑤시개", "날개",
    "시간", "공간", "인간", "중간", "순간", "기간", "주간", "야간", "민간", "방금", "지금", "요금", "세금", "현금",
    "입금", "출금", "적금", "예금", "상금", "벌금", "소금", "조금", "다금", "사금", "모금", "일금",
    "학교", "과학", "방학", "대학", "철학", "수학", "문학", "입학", "퇴학",
    "도로", "진로", "경로", "통로", "노로", "가로", "세로", "피로",
    "하늘", "오늘", "그늘", "마늘", "바늘", "다음", "마음", "처음", "웃음", "울음", "얼음", "걸음", "졸음",
    "사과", "효과", "결과", "학과", "부과", "통과", "이과", "문과", "치과", "외과", "내과",
    "어제", "그제", "언제", "문제", "숙제", "시체", "형제", "자매", "관계", "세계", "단계", "시계", "회계",
    "구름", "여름", "이름", "기름", "무릎",
    "고개", "모래", "노래", "나래",
    "녹차", "홍차", "지역", "영역", "무역", "수술", "기술", "예술", "미술", "입술", "사용", "내용", "이용", "비용",
    "미용", "무용", "주말", "연말", "월말", "결말", "거짓말", "혼잣말", "장소", "주소", "미소", "연소", "이해", "피해",
    "방해", "손해", "특별", "개별", "작별", "구별", "건강", "보강", "산책", "정책", "대책", "기관", "도서관", "박물관",
    "영화관", "미술관", "여관", "습관", "세관", "자손", "후손", "출발", "폭발", "개발", "커피", "친절", "계절", "명절",
    "거절", "지방", "사방", "약방", "책방", "서양", "모양", "가게", "처벌", "재벌", "준비", "고비", "장비", "경비",
    "선배", "후배", "택배", "수배", "자기", "얘기", "이야기", "아기", "위기", "용기", "공기", "인기", "보기",
}
STOPWORDS = {
    "어제", "오늘", "그제", "밤", "어젯밤", "새벽", "아침", "꿈", "꿈을", "꿨어", "꿨어요", "꿨는데", "꾸었어요", "꾸었다",
    "내가", "나는", "제가", "저는", "우리", "우리집", "너무", "정말", "진짜", "갑자기", "계속", "그리고", "그런데",
    "있는", "없는", "하는", "했는데", "했어요", "봤어요", "봤는데", "보았다", "나온", "나오는", "나왔어요", "어떤",
    "무슨", "뜻", "의미", "해몽", "꿈해몽", "풀이", "같은", "많은", "큰", "작은", "아주", "막", "좀", "다시",
}

_HANGUL_BASE, _JUNG, _JONG = 0xAC00, 21, 28
_CHO = "ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ"
_JUNGS = "ㅏㅐㅑㅒㅓㅔㅕㅖㅗㅘㅙㅚㅛㅜㅝㅞㅟㅠㅡㅢㅣ"
_JONGS = " ㄱㄲㄳㄴㄵㄶㄷㄹㄺㄻㄼㄽㄾㄿㅀㅁㅂㅄㅅㅆㅇㅈㅊㅋㅌㅍㅎ"


def jamo(s: str) -> str:
    out = []
    for ch in s:
        code = ord(ch) - _HANGUL_BASE
        if 0 <= code < 11172:
            cho, rest = divmod(code, _JUNG * _JONG)
            jung, jong = divmod(rest, _JONG)
            out.append(_CHO[cho] + _JUNGS[jung] + (_JONGS[jong] if jong else ""))
        else:
            out.append(ch)
    return "".join(out)


def strip_particles(word: str) -> str:
    for p in PARTICLES:
        if len(word) > len(p) and word.endswith(p):
            return strip_particles(word[: -len(p)])
    return word


def _tail_ok(rest: str) -> bool:
    return rest == "" or rest in PARTICLES or rest.startswith(OPEN_PARTICLES)


@dataclass
class Term:
    text: str  # 사람에게 보여 줄 말 (예: 산불)
    keyword: str  # 이 말이 가리키는 항목 키워드 (예: 불)
    stem: bool = False  # ~ 로 적은 움직씨 줄기
    score: int = ALIAS
    flat: str = field(init=False)
    flat_jamo: str = field(init=False)

    def __post_init__(self):
        self.flat = self.text.replace(" ", "")
        self.flat_jamo = jamo(self.flat)


@lru_cache(maxsize=1)
def load_words() -> dict[str, dict]:
    return json.loads(WORDS_PATH.read_text(encoding="utf-8"))


def _terms(keywords: list[str]) -> list[Term]:
    words = load_words()
    out = []
    for kw in keywords:
        out.append(Term(kw, kw, score=DIRECT))
        for a in words.get(kw, {}).get("also", []):
            out.append(Term(a[1:], kw, stem=True) if a.startswith("~") else Term(a, kw))
    return out


@dataclass
class Hit:
    keyword: str
    score: int
    pos: int  # 문장 속에서 나온 자리(먼저 나온 말이 위로)
    matched: str  # 문장에서 알아본 말
    kind: str  # direct | related | text


def search(query: str, keywords: list[str], bodies: dict[str, str]) -> tuple[list[Hit], list[str]]:
    """문장 query 로 keywords 중 맞는 항목을 찾는다. (맞은 항목들, 문장에서 알아본 항목 키워드들)을 돌려준다.
    Hit.matched: direct 는 문장 속 글자(앞산·불이난), related 는 함께 보는 항목, text 는 풀이에서 찾은 말."""
    q = re.sub(r"[^\w\s]", " ", query).strip()
    eojeols = [e for e in q.split() if e]
    flat = "".join(eojeols)
    flat_j = jamo(flat)
    syl_starts, j = {}, 0  # 자모 자리 → 글자 자리 (글자 첫머리만)
    for i, ch in enumerate(flat):
        syl_starts[j] = i
        j += len(jamo(ch))
    # 어절이 flat 안에서 시작하는 자리
    starts, n = [], 0
    for e in eojeols:
        starts.append(n)
        n += len(e)

    hits: dict[str, Hit] = {}
    spans: list[tuple[int, int]] = []  # 여러 글자 말이 차지한 자리 (한 글자 말이 그 안에서 또 걸리지 않게)

    def add(kw: str, score: int, pos: int, matched: str, kind: str = "direct"):
        h = hits.get(kw)
        if h is None or score > h.score or (score == h.score and pos < h.pos):
            hits[kw] = Hit(kw, score, pos, matched, kind)

    terms = _terms(keywords)
    multi = sorted([t for t in terms if len(t.flat) >= 2], key=lambda t: -len(t.flat))
    single = [t for t in terms if len(t.flat) == 1]

    for t in multi:
        if t.stem:
            i = flat_j.find(t.flat_jamo)
            while i >= 0 and i not in syl_starts:
                i = flat_j.find(t.flat_jamo, i + 1)
            if i < 0:
                continue
            pos = syl_starts[i]
            last = max(k for k in syl_starts if k <= i + len(t.flat_jamo) - 1)
            shown = flat[pos:syl_starts[last] + 1]  # 사람이 넣은 글자 그대로(불이난)
        else:
            pos = flat.find(t.flat)
            if pos < 0:
                continue
            shown = t.text
        end = pos + len(shown.replace(" ", ""))
        if any(s <= pos and end <= e and (e - s) > (end - pos) for s, e in spans):
            continue  # 더 긴 말 속에 든 말(예: 산불 속 '산불'은 이미 잡힘)
        spans.append((pos, end))
        add(t.keyword, t.score, pos, shown)

    for t in single:
        ch = t.flat
        for e, st in zip(eojeols, starts):
            idx = e.find(ch)
            while idx >= 0:
                pos = st + idx
                if not any(s <= pos < en for s, en in spans):
                    rest = e[idx + 1:]
                    if idx == 0 and _tail_ok(rest):
                        add(t.keyword, t.score, pos, ch)
                    elif idx > 0 and t.score == DIRECT and _tail_ok(rest):  # 합성어는 키워드 자체만
                        word = e[: idx + 1]
                        if word not in COMPOUND_STOP and strip_particles(e) not in COMPOUND_STOP and idx <= 2:
                            add(t.keyword, min(t.score, COMPOUND), pos, ch)
                idx = e.find(ch, idx + 1)

    found = [h.keyword for h in sorted(hits.values(), key=lambda h: h.pos)]  # 알아본 꿈 항목(문장 순서)

    # 낱말 하나만 넣었으면 그 말이 들어간 키워드도 함께(물 → 물고기)
    leftovers = []
    for e, st in zip(eojeols, starts):
        stem = strip_particles(e)
        covered = any(s <= st < en for s, en in spans) or any(h.pos >= st and h.pos < st + len(e) for h in hits.values())
        if stem in STOPWORDS or e in STOPWORDS:
            continue
        if not covered or len(eojeols) == 1:
            leftovers.append((stem, st))
    for stem, st in leftovers:
        if not stem:
            continue
        for kw in keywords:
            if kw not in hits and stem in kw.replace(" ", "") and (len(stem) >= 2 or len(eojeols) == 1):
                add(kw, CONTAINS, st, stem)
        if len(stem) >= 2 or len(eojeols) == 1:
            for kw, body in bodies.items():
                if kw not in hits and stem in body:
                    add(kw, TEXT, st, stem, "text")

    # 함께 보면 좋은 항목
    words = load_words()
    kwset = set(keywords)
    for h in list(hits.values()):
        if h.kind != "direct":
            continue
        for r in words.get(h.keyword, {}).get("related", []):
            if r in kwset and r not in hits:
                add(r, RELATED, h.pos, h.keyword, "related")  # matched = 어느 항목과 함께 보는지

    ordered = sorted(hits.values(), key=lambda h: (-h.score, h.pos, len(h.keyword), h.keyword))
    return ordered, list(dict.fromkeys(found))

