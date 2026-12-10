"""토정비결: 음력 생년월일과 보려는 해로 144괘 중 하나를 뽑는다.

작괘(널리 쓰이는 방식. 유파마다 세부가 다를 수 있어 docs/engine-decisions.md 에 적어 둠)
- 상괘 = (세는 나이 + 태세수) % 8       (0 이면 8)
- 중괘 = (그해 음력 생월의 날수 + 월건수) % 6   (0 이면 6, 날수는 큰달 30·작은달 29)
- 하괘 = (음력 생일 + 일진수) % 3        (0 이면 3)
태세수·월건수·일진수는 '태어난 때'가 아니라 '보려는 해'의 해·생월·생일 간지로 구한다.
- 태세수 = 중천수(천간) + 중천수(지지)
- 월건수 = 선천수(천간) + 선천수(지지)
- 일진수 = 선천수(천간) + 중천수(지지)
월건은 음력 달 번호로 정한다(1월 = 인월, 천간은 연간 기준 갑기년 병인월…). 시(時)는 쓰지 않는다.
윤달생은 평달로 보고, 그해 생월이 작은달인데 생일이 30일이면 29일로 본다(구현상의 처리).
풀이 문장은 옛 해설을 옮기지 않고 이 앱이 새로 쓴 것(콘텐츠 tojeong_*), 운영자 웹에서 검수·게시한다.
"""

from __future__ import annotations

from datetime import date

from saju_engine.constants import BRANCHES, STEMS
from saju_engine.lunar import LUNAR_MAX, LunarDateError, lunar_to_solar, solar_to_lunar
from saju_engine.pillars import Pillar, day_pillar, month_pillar_for, year_pillar_for

# 선천수: 갑기·자오 9, 을경·축미 8, 병신·인신 7, 정임·묘유 6, 무계·진술 5, 사해 4
SEONCHEON_STEM = [9, 8, 7, 6, 5, 9, 8, 7, 6, 5]
SEONCHEON_BRANCH = [9, 8, 7, 6, 5, 4, 9, 8, 7, 6, 5, 4]
# 중천수: 갑기 11, 을경 10, 병신 9, 정임 8, 무계 7 / 진술축미 11, 신유 10, 해자 9, 인묘 8, 사오 7
JUNGCHEON_STEM = [11, 10, 9, 8, 7, 11, 10, 9, 8, 7]
JUNGCHEON_BRANCH = [9, 11, 8, 8, 11, 7, 7, 11, 10, 10, 11, 9]

# 상괘 번호 → 팔괘(선천 팔괘 순서 1 건 … 8 곤)
TRIGRAMS = {1: ("건", "하늘"), 2: ("태", "연못"), 3: ("리", "불"), 4: ("진", "우레"),
            5: ("손", "바람"), 6: ("감", "물"), 7: ("간", "산"), 8: ("곤", "땅")}
SEASONS = [("spring", "봄", "1~3월"), ("summer", "여름", "4~6월"), ("autumn", "가을", "7~9월"),
           ("winter", "겨울", "10~12월")]
# 팔괘 오행(건태 금, 리 화, 진손 목, 감 수, 간곤 토)
TRIGRAM_EL = {1: "금", 2: "금", 3: "화", 4: "목", 5: "목", 6: "수", 7: "토", 8: "토"}
# 계절 괘(후천팔괘: 봄 진, 여름 리, 가을 태, 겨울 감)와 음력 달의 괘(달 지지의 후천팔괘 방위)
SEASON_TRIGRAM = {"spring": 4, "summer": 3, "autumn": 2, "winter": 6}
MONTH_TRIGRAM = {1: 7, 2: 4, 3: 5, 4: 5, 5: 3, 6: 8, 7: 8, 8: 2, 9: 1, 10: 1, 11: 6, 12: 7}
_GEN = {"목": "화", "화": "토", "토": "금", "금": "수", "수": "목"}
_CTRL = {"목": "토", "화": "금", "토": "수", "금": "목", "수": "화"}
# 그 달 기운이 올해 상괘에 주는 관계 → 달 점수(화면 눈금은 다른 운세와 같은 80점대)
MONTH_SCORE = {"생받음": 90, "비화": 86, "생함": 82, "극함": 79, "극받음": 74}
LOWER_ADJ = {1: 2, 2: 0, 3: -2}
FIELDS = ["재물", "직장", "애정", "건강", "가정"]
MIN_YEAR, MAX_YEAR = 1901, LUNAR_MAX[0] - 1  # 그해 음력 12월 말까지 바꿀 수 있어야 함


def relation(me: int, other: int) -> str:
    """올해 상괘(me)에서 본 다른 괘(other)의 관계: 생받음·비화·생함·극함·극받음."""
    a, b = TRIGRAM_EL[me], TRIGRAM_EL[other]
    if a == b:
        return "비화"
    if _GEN[b] == a:
        return "생받음"
    if _GEN[a] == b:
        return "생함"
    if _CTRL[a] == b:
        return "극함"
    return "극받음"


def _grade(score: int) -> str:
    from . import fortune
    return fortune.GRADE_KO[fortune._grade(score)]


def months(upper: int, lower: int) -> list[dict]:
    out = []
    for m in range(1, 13):
        rel = relation(upper, MONTH_TRIGRAM[m])
        score = MONTH_SCORE[rel] + LOWER_ADJ[lower]
        out.append({"month": m, "relation": rel, "score": score, "grade": _grade(score),
                    "open_key": f"tojeong_mopen:{m}", "key": f"tojeong_mon:{rel}:{m % 3 + 1}"})  # 이웃 달은 다른 문장
    return out


def _name(p: Pillar) -> str:
    return STEMS[p.stem] + BRANCHES[p.branch]


def lunar_birth(birth_date: date, calendar: str, is_leap: bool) -> tuple[int, int, int, bool]:
    if calendar == "lunar":
        return birth_date.year, birth_date.month, birth_date.day, is_leap
    return solar_to_lunar(birth_date)


def month_days(year: int, month: int) -> int:
    try:
        lunar_to_solar(year, month, 30)
        return 30
    except LunarDateError:
        return 29


def cast(lunar: tuple[int, int, int, bool], year: int) -> dict:
    """음력 생년월일(연, 월, 일, 윤달)과 보려는 해 → 괘와 계산 근거."""
    by, bm, bd, leap = lunar
    notes = []
    if leap:
        notes.append("윤달생이라 평달로 계산했어요.")
    age = year - by + 1
    taese = year_pillar_for(year)  # 음력 해의 간지(입춘이 아니라 음력 설 기준 해 번호)
    days = month_days(year, bm)
    day = bd
    if bd > days:
        day = days
        notes.append(f"{year}년 음력 {bm}월은 29일까지라 생일을 29일로 계산했어요.")
    wolgeon = month_pillar_for(taese.stem, (bm + 1) % 12)  # 1월 = 인(2)
    iljin = day_pillar(lunar_to_solar(year, bm, day))
    n_taese = JUNGCHEON_STEM[taese.stem] + JUNGCHEON_BRANCH[taese.branch]
    n_wolgeon = SEONCHEON_STEM[wolgeon.stem] + SEONCHEON_BRANCH[wolgeon.branch]
    n_iljin = SEONCHEON_STEM[iljin.stem] + JUNGCHEON_BRANCH[iljin.branch]
    upper = (age + n_taese) % 8 or 8
    middle = (days + n_wolgeon) % 6 or 6
    lower = (day + n_iljin) % 3 or 3
    return {
        "year": year, "age": age, "gua": f"{upper}{middle}{lower}",
        "upper": upper, "middle": middle, "lower": lower,
        "trigram": {"name": TRIGRAMS[upper][0], "image": TRIGRAMS[upper][1]},
        "basis": {
            "lunar_birth": f"{by}-{bm:02d}-{bd:02d}", "leap": leap,
            "taese": _name(taese), "taese_su": n_taese,
            "month_days": days, "wolgeon": _name(wolgeon), "wolgeon_su": n_wolgeon,
            "iljin": _name(iljin), "iljin_su": n_iljin,
        },
        "notes": notes,
        "content_keys": {
            "base": f"tojeong_base:{upper}{middle}",
            "end": f"tojeong_end:{upper}{lower}",
            "seasons": {k: f"tojeong_season:{middle}{lower}:{ko}" for k, ko, _ in SEASONS},
            "season_rel": {k: f"tojeong_srel:{ko}:{relation(upper, SEASON_TRIGRAM[k])}" for k, ko, _ in SEASONS},
            "season_tip": {k: f"tojeong_stip:{ko}" for k, ko, _ in SEASONS},
            "fields": {f: (f"tojeong_field:{f}:{upper}", f"tojeong_fmid:{middle}") for f in FIELDS},
        },
        "months": months(upper, lower),
    }
