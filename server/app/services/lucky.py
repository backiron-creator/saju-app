"""오늘의 행운: 원국 오행에 오늘 일진(천간·지지)을 더했을 때 가장 모자란 오행을 '오늘 채우면 좋은 기운'으로 본다.
그 오행에 전해 오는 색·숫자(하도 수)·방위에서 고르고, 물건·음식(오미)·코디는 우리가 정한 목록에서 고른다.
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
             "items": ["작은 화분", "나무 젓가락", "초록 손수건", "허브차", "종이 노트"],
             "foods": ["나물 비빔밥", "샐러드", "쑥떡", "녹차 한 잔", "브로콜리 볶음", "새콤한 귤"],
             "outfits": ["연두빛 니트에 베이지 바지", "초록 체크 셔츠", "청록 머플러 하나", "카키 재킷에 흰 티셔츠"],
             "money": ["이번 달 고정 지출을 한 줄로 적어 보기", "작은 금액이라도 자동 저축을 새로 걸어 보기", "배우고 싶은 일에 쓸 돈을 따로 떼어 두기", "중고로 팔 물건 하나 골라 두기"],
             "home": ["창가에 화분 하나 두기", "책상 위를 동쪽 빛이 들게 정리하기", "오래 안 연 서랍 하나 비우기", "현관에 초록 소품 하나 놓기"],
             "hobby": ["가까운 숲길 30분 걷기", "새 취미 강좌 한 편 찾아보기", "식물 사진 찍기", "아침 스트레칭"]},
    "fire": {"colors": ["빨강", "주황", "분홍"], "numbers": [2, 7], "direction": "남쪽",
             "items": ["향초", "붉은 펜", "따뜻한 차", "햇빛 산책", "선글라스"],
             "foods": ["김치찌개", "떡볶이", "구운 고기", "토마토 파스타", "쌉싸름한 커피", "딸기"],
             "outfits": ["코럴 빛 니트", "와인색 카디건", "주황 포인트 양말", "분홍 셔츠에 진청 바지"],
             "money": ["카드 명세서에서 반복 결제 하나 찾아보기", "기분 따라 산 물건 목록 적어 보기", "이번 주 모임 비용 미리 정해 두기", "선물 예산을 따로 적어 두기"],
             "home": ["거실 조명을 따뜻한 색으로 바꿔 보기", "햇볕 드는 창 닦기", "붉은 쿠션이나 담요 하나 꺼내 두기", "향초를 켜고 10분 쉬기"],
             "hobby": ["좋아하는 노래로 춤추듯 몸 풀기", "사진 한 장 꾸며서 올리기", "친구와 짧은 통화", "햇볕 산책"]},
    "earth": {"colors": ["노랑", "베이지", "갈색"], "numbers": [5, 10], "direction": "가운데(가까운 곳)",
              "items": ["도자기 컵", "고구마 간식", "가죽 지갑", "쿠션", "흙 냄새 나는 산책길"],
              "foods": ["단호박죽", "군고구마", "된장찌개", "잡곡밥", "꿀 바른 토스트", "옥수수"],
              "outfits": ["베이지 코트", "갈색 니트에 크림색 바지", "머스터드 빛 스카프", "카멜 가디건"],
             "money": ["통장을 용도별로 나눠 이름 붙이기", "한 달 생활비 평균을 계산해 보기", "비상금 칸을 따로 만들어 두기", "가계부 앱 한 주 정리하기"],
             "home": ["집 한가운데 자리를 비워 깔끔하게 하기", "냉장고 정리하기", "흙빛 러그나 매트 깔기", "오래된 영수증·서류 정리"],
             "hobby": ["텃밭이나 화분 흙 갈기", "집밥 한 끼 정성껏 차리기", "도자기·공예 영상 보기", "동네 한 바퀴 천천히 걷기"]},
    "metal": {"colors": ["흰색", "은색", "금색"], "numbers": [4, 9], "direction": "서쪽",
              "items": ["은 반지", "금속 열쇠고리", "흰 셔츠", "동전", "손목시계"],
              "foods": ["무국", "배 한 조각", "도라지차", "생선구이", "알싸한 마늘빵", "흰 쌀밥 정식"],
              "outfits": ["흰 셔츠에 회색 슬랙스", "은빛 액세서리 하나", "아이보리 니트", "그레이 코트"],
             "money": ["안 쓰는 구독 하나 정리하기", "필요한 것과 갖고 싶은 것을 두 칸으로 나눠 적기", "지출 한도를 숫자로 정해 두기", "포인트·쿠폰 기한 확인하기"],
             "home": ["금속 손잡이·수전 반짝이게 닦기", "옷장에서 안 입는 옷 세 벌 고르기", "흰 수건으로 바꿔 걸기", "책상 위 물건 개수 줄이기"],
             "hobby": ["악기나 노래 연습 10분", "정리 정돈 영상 보며 따라 하기", "가벼운 근력 운동", "글씨 또박또박 써 보기"]},
    "water": {"colors": ["검정", "남색", "파랑"], "numbers": [1, 6], "direction": "북쪽",
              "items": ["물 한 병", "파란 볼펜", "우산", "어항 사진", "검은 머그컵"],
              "foods": ["미역국", "검은콩 두유", "해물 칼국수", "블루베리", "김밥", "짭조름한 구운 김"],
              "outfits": ["남색 니트에 청바지", "검정 터틀넥", "하늘색 셔츠", "네이비 재킷"],
             "money": ["이번 달 돈 흐름을 들어온 것·나간 것으로 그려 보기", "충동구매 장바구니 하루 묵혀 두기", "저축 목표 금액을 적어 냉장고에 붙이기", "보험·통신 요금 한 번 살펴보기"],
             "home": ["침구를 깨끗이 빨아 두기", "물병·가습기 물 갈기", "북쪽 창이나 방을 환기하기", "욕실 물때 닦기"],
             "hobby": ["물가 산책이나 수영", "조용한 음악 들으며 일기 쓰기", "책 한 챕터 읽기", "따뜻한 물에 반신욕"]}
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
        "food": _pick(h, 4, t["foods"]),
        "outfit": _pick(h, 5, t["outfits"]),
        "money": _pick(h, 6, t["money"]),
        "home": _pick(h, 7, t["home"]),
        "hobby": _pick(h, 8, t["hobby"]),
        "reason": f"오늘 일진({p.name})까지 더하면 {ELEMENTS_KO[el]}({_hanja(el)}) 기운이 가장 적어서, 이 기운을 채우는 것들을 골랐어요.",
    }


def _hanja(el: str) -> str:
    return {"wood": "木", "fire": "火", "earth": "土", "metal": "金", "water": "水"}[el]


WEEKDAY_KO = ["월", "화", "수", "목", "금", "토", "일"]


def week(result: dict, start: date, seed: str) -> list[dict]:
    """일주일 행운: start 부터 7일 동안 날마다의 행운(색·숫자·방향·물건·음식·코디·돈 관리·집·취미).
    2026-12-18 점신 '행운' 탭(요일 고르기) 범위 참고. 돈 관리·집 항목은 생활 습관 팁이지 투자 조언이 아니다."""
    from datetime import timedelta

    out = []
    for i in range(7):
        d = start + timedelta(days=i)
        out.append({"date": d.isoformat(), "weekday": WEEKDAY_KO[d.weekday()], "ganzhi": day_pillar(d).name,
                    **compute(result, d, seed)})
    return out
