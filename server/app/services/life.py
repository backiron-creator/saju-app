"""라이프·마음쉼터·성향분석 묶음: 바이오리듬, 고민 구슬, 취업운·능력 평가.

2026-12-18 점신 메뉴(라이프·마음쉼터·성향분석)의 범위를 참고(문장은 새로 씀). 모두 재미·참고용.

- 바이오리듬: 태어난 날(양력)부터 지난 날수로 신체 23일·감성 28일·지성 33일 사인 곡선. 값 -100~100.
  상태: 30 이상 높음, -30 이하 낮음, 그 사이 보통. 0 을 지나는 날(어제와 부호가 바뀐 날)은 '바뀌는 날'.
- 고민 구슬: 고민 글과 그 순간(분)으로 정해지는 한마디. 같은 분에 같은 고민이면 같은 답.
- 취업운·능력 평가: 원국 십성 무리 개수로 다섯 능력 점수(60~99), 가장 센 무리로 어울리는 일,
  올해 세운 천간 십성으로 올해의 취업·이직 흐름, 점수는 신년운세 직장 점수(fortune year career).
"""

from __future__ import annotations

import hashlib
import math
from datetime import date, datetime, timedelta

from saju_engine.constants import STEMS
from saju_engine.derived import ten_god

from . import fortune
from .reading import GROUPS

CYCLES = [("physical", "신체", 23), ("emotional", "감성", 28), ("intellectual", "지성", 33)]
BIO_TEXT = {
    ("physical", "높음"): "몸이 가볍고 힘이 잘 나는 때예요. 미뤄 둔 운동이나 바깥 일을 해 보기 좋아요.",
    ("physical", "보통"): "몸 상태가 무난해요. 평소 하던 만큼 움직이고 잘 쉬면 충분해요.",
    ("physical", "낮음"): "몸이 쉽게 지칠 수 있어요. 무리한 일정은 줄이고 잠을 넉넉히 챙겨 주세요.",
    ("emotional", "높음"): "마음이 밝고 너그러워지는 때예요. 사람을 만나고 마음을 표현하기 좋아요.",
    ("emotional", "보통"): "마음이 잔잔해요. 작은 일에도 고마움을 느끼며 하루를 보내 보세요.",
    ("emotional", "낮음"): "마음이 예민해지기 쉬워요. 좋아하는 음악이나 산책으로 기분을 돌봐 주세요.",
    ("intellectual", "높음"): "생각이 또렷하고 집중이 잘 돼요. 공부·계획·중요한 판단을 해 보기 좋아요.",
    ("intellectual", "보통"): "생각의 흐름이 무난해요. 해 오던 일을 차근차근 이어 가면 좋아요.",
    ("intellectual", "낮음"): "깜빡하기 쉬운 때예요. 메모를 자주 하고 큰 결정은 하루 미뤄 봐도 좋아요.",
}
BIO_TURN = "리듬이 바뀌는 날이라 컨디션이 오락가락할 수 있어요. 오늘은 평소보다 한 박자 쉬어 가요."


def _bio(days: int, period: int) -> int:
    return round(100 * math.sin(2 * math.pi * days / period))


def _state(v: int) -> str:
    return "높음" if v >= 30 else "낮음" if v <= -30 else "보통"


def biorhythm(birth: date, d: date, span: int = 15) -> dict:
    n = (d - birth).days
    today = []
    for k, label, period in CYCLES:
        v, prev = _bio(n, period), _bio(n - 1, period)
        turn = (v >= 0) != (prev >= 0)
        st = _state(v)
        today.append({"kind": k, "label": label, "period": period, "value": v, "state": st, "turning": turn,
                      "text": BIO_TURN if turn else BIO_TEXT[(k, st)]})
    series = []
    for i in range(-span, span + 1):
        dd = d + timedelta(days=i)
        series.append({"date": dd.isoformat(), "offset": i,
                       **{k: _bio(n + i, period) for k, _, period in CYCLES}})
    avg = round(sum(t["value"] for t in today) / 3)
    head = ("세 리듬이 모두 위에 있어 기운이 넉넉한 날이에요." if all(t["value"] > 0 for t in today) else
            "세 리듬이 모두 아래에 있어요. 오늘은 나를 아끼는 날로 보내 보세요." if all(t["value"] < 0 for t in today) else
            f"{max(today, key=lambda t: t['value'])['label']} 리듬이 가장 좋고, "
            f"{min(today, key=lambda t: t['value'])['label']} 리듬은 조금 쉬어 가는 날이에요.")
    return {"date": d.isoformat(), "days_lived": n, "today": today, "average": avg, "headline": head,
            "series": series}


WORRY_ANSWERS = [
    "조금만 더 기다려 보세요. 답은 생각보다 가까이 와 있어요.",
    "지금 마음이 끌리는 쪽이 정답에 가까워요.",
    "한 번 더 물어보고 결정해도 늦지 않아요.",
    "혼자 끌어안지 말고 믿는 사람에게 털어놓아 보세요.",
    "작게 먼저 시작해 보세요. 움직이면 길이 보여요.",
    "오늘은 쉬고, 내일 아침에 다시 생각해 보세요.",
    "걱정의 절반은 일어나지 않아요. 할 수 있는 것 하나만 해 보세요.",
    "그 일은 당신 덕분에 잘 풀릴 거예요.",
    "욕심을 조금 내려놓으면 더 좋은 것이 들어와요.",
    "지금은 말보다 행동이 힘이 되는 때예요.",
    "서두르지 않아도 괜찮아요. 당신의 속도가 맞아요.",
    "답을 정해 두었다면 이제 믿고 가 보세요.",
    "주변을 둘러보세요. 도와줄 사람이 이미 곁에 있어요.",
    "새로운 방법을 하나 시도해 볼 때예요.",
    "지난 경험에서 실마리를 찾을 수 있어요.",
    "마음이 편한 쪽을 고르면 후회가 적어요.",
    "지금 잠깐 멈추는 것도 앞으로 가는 방법이에요.",
    "생각을 종이에 적어 보세요. 생각보다 단순해져요.",
    "좋은 소식이 곧 들려올 거예요.",
    "오늘 한 걸음이면 충분해요.",
    "상대의 입장에서 한 번만 바라봐 주세요.",
    "결과보다 과정에서 얻는 게 더 클 거예요.",
    "그 고민은 당신이 성장하고 있다는 뜻이에요.",
    "조금 돌아가도 결국 원하는 곳에 닿아요.",
    "용기를 내도 좋은 때예요.",
    "지금은 지켜보는 쪽이 더 현명해요.",
    "마음을 비우면 길이 보이기 시작해요.",
    "작은 행운이 그 일을 도와줄 거예요.",
    "기대를 조금 낮추면 기쁨이 커져요.",
    "당신이 이미 알고 있는 답을 믿어 보세요.",
    "따뜻한 차 한 잔 마시고 다시 생각해 봐요.",
    "포기하지 않는다면 반드시 방법이 생겨요.",
]


def worry_ball(q: str, now: datetime) -> dict:
    h = hashlib.sha256(f"{q.strip()}|{now:%Y%m%d%H%M}".encode()).digest()
    i = int.from_bytes(h[:2], "big") % len(WORRY_ANSWERS)
    return {"question": q.strip(), "answer": WORRY_ANSWERS[i],
            "notice": "고민 구슬은 마음을 가볍게 하는 한마디예요. 중요한 결정은 충분히 생각하고 내려 주세요."}


ABILITIES = [
    ("비겁", "추진력", "스스로 일을 밀고 나가는 힘"),
    ("식상", "표현력", "생각을 말·글·결과물로 보여 주는 힘"),
    ("재성", "현실 감각", "돈과 일의 흐름을 읽고 챙기는 힘"),
    ("관성", "책임감", "규칙을 지키고 조직에서 믿음을 얻는 힘"),
    ("인성", "학습력", "배우고 정리해 내 것으로 만드는 힘"),
]
JOBS = {
    "비겁": ("혼자 이끄는 일", ["창업·자영업", "운동·코칭", "영업 현장", "프리랜서"],
            "스스로 정하고 움직일 수 있는 일에서 힘이 나요. 내 이름을 걸고 하는 일이 잘 맞아요."),
    "식상": ("만들고 표현하는 일", ["기획·마케팅", "디자인·콘텐츠", "요리·서비스", "강의·방송"],
            "생각을 결과물로 보여 줄 때 빛나요. 아이디어를 내고 사람들 앞에 서는 일이 잘 맞아요."),
    "재성": ("돈과 사람을 다루는 일", ["재무·회계", "유통·무역", "영업 관리", "부동산·중개"],
            "현실 감각이 좋아 숫자와 거래가 있는 일에서 성과가 나요. 결과가 눈에 보이는 일이 잘 맞아요."),
    "관성": ("조직과 규칙 속의 일", ["공무원·공공기관", "대기업 관리직", "법·행정", "보안·군경"],
            "책임감이 강해 체계가 있는 곳에서 인정받아요. 맡은 자리를 지키며 올라가는 일이 잘 맞아요."),
    "인성": ("배우고 가르치는 일", ["연구·개발", "교육·상담", "의료·돌봄", "출판·문서"],
            "깊이 공부하고 정리하는 힘이 좋아요. 전문 지식을 쌓아 가는 일이 잘 맞아요."),
}
YEAR_CAREER = {
    "비견": "함께 일할 동료가 늘어나는 해예요. 혼자보다 팀으로 움직일 때 기회가 와요.",
    "겁재": "경쟁이 생기기 쉬운 해예요. 준비를 단단히 하면 오히려 실력을 보여 줄 기회가 돼요.",
    "식신": "재능을 펼치기 좋은 해예요. 포트폴리오나 결과물로 나를 보여 주면 길이 열려요.",
    "상관": "틀을 바꾸고 싶은 마음이 커지는 해예요. 이직·전환을 생각한다면 차분히 알아보기 좋아요.",
    "편재": "움직이는 만큼 기회가 오는 해예요. 넓게 지원하고 사람을 많이 만나 보세요.",
    "정재": "꾸준함이 결실을 맺는 해예요. 안정된 자리를 찾거나 지금 자리를 다지기 좋아요.",
    "편관": "도전과 시험이 많은 해예요. 부담이 되더라도 버티면 한 단계 올라가요.",
    "정관": "자리와 직함이 생기기 좋은 해예요. 취업·승진 소식을 기대해 볼 만해요.",
    "편인": "새 분야를 배우기 좋은 해예요. 자격증이나 공부가 다음 기회를 열어 줘요.",
    "정인": "도와주는 사람과 문서 운이 좋은 해예요. 추천·면접에서 좋은 인상을 남기기 쉬워요.",
}


def career(result: dict, year: int) -> dict:
    tgs = result["ten_gods"]
    counts = dict.fromkeys(GROUPS.values(), 0)
    for v in tgs.values():
        if v in GROUPS:
            counts[GROUPS[v]] += 1
    total = max(1, sum(counts.values()))
    abilities = []
    for g, name, desc in ABILITIES:
        score = min(99, 66 + round(counts[g] / total * 70))
        abilities.append({"group": g, "name": name, "desc": desc, "score": score, "count": counts[g]})
    top = max(ABILITIES, key=lambda a: (counts[a[0]], -ABILITIES.index(a)))[0]
    second = sorted((a for a in ABILITIES if a[0] != top), key=lambda a: -counts[a[0]])[0][0]
    ds = STEMS.index(result["pillars"]["day"]["stem"])
    ytg = ten_god(ds, (year - 4) % 10)
    yf = fortune.compute(result, "year", date(year, 1, 1))
    score = yf["scores"]["career"]
    jt, jobs, jtext = JOBS[top]
    return {
        "abilities": abilities,
        "best": next(a for a in abilities if a["group"] == top),
        "jobs": {"title": jt, "examples": jobs + JOBS[second][1][:2], "text": jtext},
        "year": {"year": year, "ten_god": ytg, "score": score, "grade": fortune.GRADE_KO[fortune._grade(score)],
                 "text": YEAR_CAREER[ytg]},
        "notice": "타고난 십성의 많고 적음으로 본 성향이에요. 실제 능력과 진로는 노력과 경험으로 얼마든지 달라져요.",
    }
