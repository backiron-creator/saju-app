from __future__ import annotations

import re
import uuid
from datetime import date, datetime
from typing import Literal

from pydantic import BaseModel, EmailStr, Field, field_validator

TIME_RE = re.compile(r"^([01]\d|2[0-3]):[0-5]\d$")


class Consents(BaseModel):
    terms: bool
    privacy: bool
    marketing: bool = False
    ai_transfer: bool = False


class SignupIn(BaseModel):
    email: EmailStr
    password: str = Field(min_length=8, max_length=128)
    birth_date: date  # 만 14세 미만 가입 제한 확인용. 저장하지 않는다
    consents: Consents


class SocialIn(BaseModel):
    """간편 로그인. 처음이면 birth_date·consents 없이 보내 SIGNUP_REQUIRED 를 받고, 동의를 받아 다시 보낸다."""
    provider: Literal["kakao", "google"]
    token: str = Field(min_length=10, max_length=8192)  # 카카오 access token, 구글 ID token
    birth_date: date | None = None  # 처음 가입할 때만. 만 14세 확인용, 저장하지 않는다
    consents: Consents | None = None


class LoginIn(BaseModel):
    email: EmailStr
    password: str = Field(max_length=128)


class RefreshIn(BaseModel):
    refresh_token: str


class TokensOut(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    expires_in: int


Relation = Literal["self", "family", "friend", "partner"]
Gender = Literal["male", "female"]
Calendar = Literal["solar", "lunar"]


def _check_time(v: str | None) -> str | None:
    if v is not None and not TIME_RE.match(v):
        raise ValueError("HH:MM 형식이어야 합니다")
    return v


class ProfileIn(BaseModel):
    nickname: str = Field(min_length=1, max_length=40)
    relation: Relation = "self"
    gender: Gender
    calendar_type: Calendar
    is_leap_month: bool = False
    birth_date: str = Field(pattern=r"^\d{4}-\d{2}-\d{2}$")  # 음력이면 음력 날짜
    birth_time: str | None = None  # HH:MM, 모르면 null

    @field_validator("birth_time")
    @classmethod
    def _time(cls, v: str | None) -> str | None:
        return _check_time(v)


class ProfilePatch(BaseModel):
    nickname: str | None = Field(default=None, min_length=1, max_length=40)
    relation: Relation | None = None
    gender: Gender | None = None
    calendar_type: Calendar | None = None
    is_leap_month: bool | None = None
    birth_date: str | None = Field(default=None, pattern=r"^\d{4}-\d{2}-\d{2}$")
    birth_time: str | None = None

    @field_validator("birth_time")
    @classmethod
    def _time(cls, v: str | None) -> str | None:
        return _check_time(v)


class ProfileOut(BaseModel):
    id: uuid.UUID
    nickname: str
    relation: str
    gender: str
    calendar_type: str
    is_leap_month: bool
    birth_date: str
    birth_time: str | None
    hour_unknown: bool
    timezone: str
    created_at: datetime
    updated_at: datetime
    pillars: dict | None = None


class SajuOut(BaseModel):
    profile_id: uuid.UUID
    calc_version: str
    data_version: str
    created_at: datetime
    result: dict


class FortuneSection(BaseModel):
    field: str
    label: str
    score: int
    grade: str
    content_key: str
    text: str | None  # 검수된 문장이 아직 없으면 null


class FortuneOut(BaseModel):
    profile_id: uuid.UUID
    period: str
    period_key: str
    ganzhi: str | None = None
    ten_god: str
    interactions: list[dict] | None = None
    days: list[dict] | None = None
    sections: list[FortuneSection]
    disclaimer: str
    weights_version: str
    # 연간(신년운세)만: 한 해 주제 문장, 1~12월 {month, ganzhi, ten_god, total, grade, relations, content_key, text}
    theme: str | None = None
    months: list[dict] | None = None
    # 오늘의 운세만: 행운의 색·숫자·방향·물건 {element, element_ko, color, number, direction, item, reason, tip,
    #   food, outfit, shop: [{kind, label, url, sponsored}] 행운템 쇼핑 링크(운영자 웹 추천·제휴 링크의 shop)}
    lucky: dict | None = None
    # 오늘의 운세만: 오늘의 쉼표(기분에 맞춘 맛집·여행·항공권·운동·독서·영화 추천과 링크). services/recommend.py
    rest: dict | None = None
    # 오늘의 운세만(보고서): 한줄 운세, 밀 것·쉴 것·피할 것 [{kind, label, content_key, text}],
    #   시간대 [{slot, label, hours, ganzhi, ten_god, score, grade, content_key, text}], 그제~모레 [{date, offset, ganzhi, total}]
    line: str | None = None
    acts: list[dict] | None = None
    times: list[dict] | None = None
    around: list[dict] | None = None


class LifetimeOut(BaseModel):
    profile_id: uuid.UUID
    day_master: str  # 일간 한 글자
    sections: list[dict]  # {field, label, content_key, text} 성향·재물·애정·직장·사업·건강
    elements: list[dict]  # {kind: many|few, element, element_ko, key, text} 많거나 없는 오행
    daeun: list[dict]  # {order, age, ganzhi, ten_god, total, grade, relations, current, key, text}
    peak: dict | None  # 점수가 가장 높은 대운 {age, ganzhi}
    age: int  # 오늘 만 나이
    notice: str
    disclaimer: str


class ReadingOut(BaseModel):
    """사주 자세한 풀이. 문장 자리(text·branch_text·balanced_text·extra_text)는 게시 전이면 null."""
    profile_id: uuid.UUID
    hour_unknown: bool
    basic: dict  # 일간·일주
    elements: dict  # counts, strong[], lack[], balanced_text
    strength: dict  # label(극신강~극신약), percent(나를 돕는 힘 %)
    yongshin: dict  # element_ko, group, why, gods[], johu, gaeun{direction,color,number}
    gyeokguk: dict  # name, basis, stem, ten_god
    ten_gods: dict  # counts{비겁..}, strong[], lack[]
    shinsal: list[dict]  # {name, where[], text}
    gongmang: list[str]
    stages: list[dict]  # 초년·청년·중년·말년
    fun: dict | None = None  # 일주 캐릭터, 잘 맞는 띠·조심할 띠, 음식
    positions: list[dict] = []  # 일간 뺀 일곱 자리 {label, meaning, char, ten_god, text}
    daeun: dict  # direction, start_age, items[{order, age, ganzhi, stem_ten_god, ..., luck, chips, current, text}]
    years: list[dict]  # 올해부터 10년 세운
    chart: dict | None = None  # 만세력 깊게: table(줄)·links(관계 선)·elements(비율·상태·십성)·strength(구간)·prescription
    notice: str
    disclaimer: str


class NewYearOut(BaseModel):
    """신년운세 깊게 보기. 문장 자리(text 등)는 게시 전이면 null."""
    profile_id: uuid.UUID
    year: int
    ganzhi: str
    ten_god: str
    total: int
    # 요약 {best: {label, score, month, month_total, text}, caution: {같은 모양}, advice: {text}}
    summary: dict | None = None
    relations: list[dict]  # {relation, with, with_ko, chars, text} 세운과 원국의 합·충
    relations_none_key: str | None = None
    relations_none_text: str | None = None
    sal12: dict  # {name, text}
    stage12: dict  # {name, text}
    guin: list[dict]  # {name, text}
    study: dict  # 학업·계약 {label, score, grade, head_text, text, rel_text, tip_text}
    fields: list[dict] = []  # 분야별 총평(총운·재물·직장·애정·건강·학업·계약), study 와 같은 모양
    months: list[dict]  # {month, ganzhi, ten_god, total, grade, text, rel_text, sal12, sal12_text, guin[], fields[{.., text, tip_text}]}
    notice: str
    disclaimer: str


class DreamOut(BaseModel):
    items: list[dict]  # {keyword, category, text, (검색이면) match: direct|related|text, matched: 알아본 말}
    categories: list[str]
    disclaimer: str
    words: list[str] = []  # 검색 문장에서 알아본 낱말(예: 산, 불)


class TarotOut(BaseModel):
    kind: str  # today | three | yesno | choice | celtic
    date: str
    topic: str = "general"  # general | love | money | work
    topic_label: str = "종합"
    spread_label: str | None = None
    question: str | None = None
    # {code, name, arcana, suit, number, reversed, content_key, text, topic_text, keywords[], symbol, score,
    #  (뽑기면) position, position_label, position_desc}
    cards: list[dict]
    summary: dict | None = None  # {score, grade, text}
    answer: dict | None = None  # 예/아니오: {answer: yes|maybe|not_yet, label, text}
    notice: str
    disclaimer: str


class TarotDrawIn(BaseModel):
    spread: Literal["three", "yesno", "choice", "celtic", "seasons"] = "three"
    topic: Literal["general", "love", "money", "work"] = "general"
    question: str | None = Field(default=None, max_length=200)
    theme: str | None = None  # 주제 타로 코드(GET /tarot/themes). 주면 spread·topic·question 은 주제 것으로


class TarotSpreadsOut(BaseModel):
    spreads: list[dict]  # {code, label, short, desc, count, positions[], price, unlocked}
    topics: list[dict]  # {code, label}


class TarotCardsOut(BaseModel):
    cards: list[dict]  # {code, name, arcana, suit, number, keywords_up[], keywords_rev[], symbol, text_up, text_rev}
    notice: str


class ZodiacOut(BaseModel):
    date: str
    day_ganzhi: str
    moon_sign: str  # 오늘 낮 12시 달이 있는 별자리
    tti: list[dict]  # 12띠 {branch, animal, grade, relations, content_key, text}
    stars: list[dict]  # 12별자리 {sign, name, from, grade, content_key, text}
    notice: str
    disclaimer: str


class MbtiOut(BaseModel):
    profile_id: uuid.UUID
    date: str
    mbti: str | None  # 고른 MBTI. 없으면 사주로 본 MBTI 로 풀이
    type: str
    nickname: str
    type_key: str
    type_text: str | None
    saju_type: str
    saju_nickname: str
    matches: int | None  # 사주로 본 MBTI 와 같은 축 수(MBTI 를 안 골랐으면 null)
    axes: list[dict]  # {axis,label,saju_letter,saju_pct,my_letter,same,key,text,...}
    temperament: str  # NT·NF·SJ·SP
    day_master: dict  # {stem, element_ko, key, text}
    yong_element_ko: str
    tarot: dict  # 오늘의 카드 + {element_ko, relation good|mid|care, text, advice}
    score: int
    summary_key: str
    summary: str | None
    notice: str
    disclaimer: str


class TojeongOut(BaseModel):
    profile_id: uuid.UUID
    year: int
    age: int  # 세는 나이
    gua: str  # 상·중·하 세 자리, 예: "342"
    upper: int
    middle: int
    lower: int
    trigram: dict  # 상괘의 팔괘 {name, image}
    basis: dict  # 계산 근거(음력 생일, 태세·월건·일진과 그 수, 생월 날수)
    notes: list[str]  # 윤달생·작은달 30일생 처리 안내
    summary: list[str | None]  # [한 해 바탕, 한 해 마무리] 게시 전이면 null
    seasons: list[dict]  # {season, label, months, text, rel_text, tip_text, month_list[{month, score, grade, relation, text}]}
    fields: list[dict] = []  # 분야별 {field, text}: 재물·직장·애정·건강·가정
    notice: str
    disclaimer: str


class NoticeOut(BaseModel):
    id: int
    title: str
    body: str
    pinned: bool
    created_at: datetime


class NoticeIn(BaseModel):
    title: str = Field(min_length=1, max_length=200)
    body: str = Field(min_length=1, max_length=20000)
    pinned: bool = False
    published: bool = True


class NoticePut(BaseModel):
    title: str | None = Field(default=None, min_length=1, max_length=200)
    body: str | None = Field(default=None, min_length=1, max_length=20000)
    pinned: bool | None = None
    published: bool | None = None


class NoticeAdminOut(NoticeOut):
    published: bool
    created_by: uuid.UUID | None


class AdminMe(BaseModel):
    id: uuid.UUID
    email: str
    role: str


class AuditLogOut(BaseModel):
    id: int
    admin_id: uuid.UUID
    admin_email: str | None  # 운영자 계정이 지워졌으면 null
    action: str
    target_type: str
    target_id: str
    created_at: datetime


class AuditLogPage(BaseModel):
    items: list[AuditLogOut]
    total: int
    page: int
    size: int


ContentStatus = Literal["draft", "reviewed", "published"]


class ContentIn(BaseModel):
    category: str = Field(min_length=1, max_length=40)
    key: str = Field(min_length=1, max_length=200)
    body: str = Field(min_length=1, max_length=20000)


class ContentPut(BaseModel):
    body: str | None = Field(default=None, min_length=1, max_length=20000)
    status: ContentStatus | None = None


class ContentOut(BaseModel):
    id: int
    category: str
    key: str
    body: str
    status: str
    version: int
    updated_by: uuid.UUID | None
    updated_at: datetime


class ContentPage(BaseModel):
    items: list[ContentOut]
    total: int
    page: int
    size: int


CompatRelation = Literal["lover", "spouse", "family", "friend", "business"]


class CompatibilityIn(BaseModel):
    profile_id: uuid.UUID
    partner_profile_id: uuid.UUID
    relation_type: CompatRelation


class CompatibilityItem(BaseModel):
    code: str
    category: str  # 일간 | 일지 | 띠 | 오행
    effect: Literal["good", "caution"]
    points: float
    title: str
    text: str


class CompatibilityOut(BaseModel):
    id: uuid.UUID
    profile_id: uuid.UUID
    partner_profile_id: uuid.UUID
    relation_type: str
    relation_label: str
    score: int
    grade: str  # 상 | 중 | 하
    summary: str
    people: list[dict]
    items: list[CompatibilityItem]
    notes: list[str]
    basis: str
    disclaimer: str
    rules_version: str
    updated_at: datetime
    lock: dict | None = None  # 유료 잠금이면 자세한 항목(items·notes)을 비우고 항목·가격을 여기에


class CompatibilityBrief(BaseModel):
    id: uuid.UUID
    profile_id: uuid.UUID
    partner_profile_id: uuid.UUID
    nicknames: list[str]
    relation_type: str
    relation_label: str
    score: int
    grade: str
    updated_at: datetime


class SavedIn(BaseModel):
    """운세 저장: kind=fortune + profile_id + period + fortune_date. 궁합 저장: kind=compat + compatibility_id."""
    kind: Literal["fortune", "compat"]
    profile_id: uuid.UUID | None = None
    period: Literal["day", "week", "month", "year"] | None = None
    fortune_date: date | None = None  # 한국 날짜. 없으면 오늘
    compatibility_id: uuid.UUID | None = None


class SavedBrief(BaseModel):
    id: uuid.UUID
    kind: str
    title: str
    subtitle: str
    created_at: datetime


class SavedOut(SavedBrief):
    snapshot: dict  # fortune: FortuneOut, compat: CompatibilityOut 와 같은 모양


SupportCategory = Literal["계정", "사주·운세", "궁합", "보관함", "오류 신고", "기타"]


class FaqOut(BaseModel):
    id: int
    category: str
    question: str
    answer: str


class FaqAdminOut(FaqOut):
    sort_order: int
    published: bool
    updated_at: datetime


class FaqIn(BaseModel):
    category: str = Field(min_length=1, max_length=40)
    question: str = Field(min_length=1, max_length=300)
    answer: str = Field(min_length=1, max_length=5000)
    sort_order: int = 0
    published: bool = True


class FaqPut(BaseModel):
    category: str | None = Field(default=None, min_length=1, max_length=40)
    question: str | None = Field(default=None, min_length=1, max_length=300)
    answer: str | None = Field(default=None, min_length=1, max_length=5000)
    sort_order: int | None = None
    published: bool | None = None


class InquiryIn(BaseModel):
    category: SupportCategory
    title: str = Field(min_length=1, max_length=200)
    body: str = Field(min_length=1, max_length=3000)


class InquiryOut(BaseModel):
    id: int
    category: str
    title: str
    body: str
    status: str  # open | answered
    answer: str | None
    answered_at: datetime | None
    created_at: datetime


class InquiryAdminOut(InquiryOut):
    user_email: str | None
    user_status: str | None


class InquiryPage(BaseModel):
    items: list[InquiryAdminOut]
    total: int
    page: int
    size: int


class InquiryAnswerIn(BaseModel):
    answer: str = Field(min_length=1, max_length=5000)


class AdminUserBrief(BaseModel):
    id: uuid.UUID
    email: str
    status: str
    role: str
    created_at: datetime
    withdrawn_at: datetime | None
    profile_count: int


class AdminUserPage(BaseModel):
    items: list[AdminUserBrief]
    total: int
    page: int
    size: int


class AdminUserProfile(BaseModel):
    """운영자에게는 생년월일시를 보여 주지 않는다(최소 열람). 별칭·관계·등록일만."""
    id: uuid.UUID
    nickname: str
    relation: str
    hour_unknown: bool
    created_at: datetime


class AdminUserDetail(AdminUserBrief):
    profiles: list[AdminUserProfile]
    consents: list[dict]  # [{kind, version, agreed_at}]
    counts: dict[str, int]  # compat, saved, inquiries, inquiries_open


class AdminStats(BaseModel):
    users: dict[str, int]  # active, withdrawn, admins, new_today, new_7d
    profiles: int
    compatibility: int
    saved: int
    inquiries_open: int
    faqs_published: int
    contents: dict[str, int]  # draft, reviewed, published
    signups_daily: list[dict]  # [{date, count}] 최근 14일(한국 날짜)


class DeviceIn(BaseModel):
    token: str = Field(min_length=20, max_length=512)
    platform: Literal["android", "ios"] = "android"


class NotificationSettings(BaseModel):
    morning_push: bool
    push_hour: int = Field(ge=0, le=23)  # 오전 알림 시각
    # 오후 알림. 예전 앱은 이 두 값을 안 보내므로 None 이면 바꾸지 않는다.
    afternoon_push: bool | None = None
    afternoon_hour: int | None = Field(default=None, ge=12, le=23)


class AttendanceIn(BaseModel):
    via: Literal["fortune", "button"] = "button"  # fortune: 오늘의 운세를 보고 찍힘(오운완)


class OunwanMilestone(BaseModel):
    days: int
    points: int


class OunwanNext(BaseModel):
    days: int  # 그때의 연속 일수
    points: int
    left: int  # 앞으로 며칠 더


class OunwanReward(BaseModel):
    label: str
    points: int


class OunwanOut(BaseModel):
    """오운완(오늘의 운세 완료) 이벤트 현황. active=False 면 앱은 예전 출석 화면처럼 보여 준다."""
    active: bool
    title: str
    start: date | None = None
    end: date | None = None
    milestones: list[OunwanMilestone]
    repeat: bool
    next: OunwanNext | None = None
    month_days: int  # 이번 달 도장 수
    month_goal_days: int
    month_goal_points: int
    month_goal_done: bool
    today_via: str | None = None  # 오늘 도장: fortune | button | None
    rewards: list[OunwanReward] = []  # 방금 찍은 도장으로 받은 보상(하루 출석 포인트 포함)


class AttendanceOut(BaseModel):
    month: str  # YYYY-MM
    days: list[date]  # 그달 도장 찍은 날
    today: date
    checked_today: bool
    streak: int  # 오늘(아직이면 어제)까지 이어진 연속 출석
    best_streak: int
    total: int
    message: str | None = None  # 방금 도장을 찍었을 때 한마디
    points: int = 0  # 이번에 받은 출석 포인트
    ounwan: OunwanOut | None = None


# ---------- 유료화(포인트) ----------

class PointProduct(BaseModel):
    id: str
    points: int
    price_krw: int
    label: str
    badge: str | None = None


class PaidItem(BaseModel):
    item: str
    label: str
    price: int
    per: str


class CatalogOut(BaseModel):
    products: list[PointProduct]
    items: list[PaidItem]
    paywall: bool  # 이 계정에 유료 잠금이 걸리는지
    store: Literal["google", "none"]  # google: 구글 결제 받음, none: 아직 준비 안 됨
    can_test: bool  # 운영자: 돈 안 드는 시험 충전 가능
    account_tag: str  # 구글 결제 때 obfuscatedAccountId 로 넘길 값
    bonus: dict


class LedgerOut(BaseModel):
    kind: str
    points: int
    memo: str
    created_at: datetime


class UnlockBrief(BaseModel):
    item: str
    label: str
    price: int
    created_at: datetime


class WalletOut(BaseModel):
    balance: int
    paid: int
    bonus: int
    history: list[LedgerOut]
    unlocks: list[UnlockBrief]


class UnlockIn(BaseModel):
    item: Literal["newyear", "tojeong", "reading", "lifetime", "compat", "taeil", "tarot_deep"]
    profile_id: uuid.UUID | None = None  # tarot_deep(켈틱 크로스, 하루 단위)만 없어도 됨
    partner_profile_id: uuid.UUID | None = None
    year: int | None = Field(default=None, ge=1901, le=2099)
    purpose: str | None = Field(default=None, max_length=20)  # 택일(taeil)만: move | contract | ...


class UnlockOut(BaseModel):
    item: str
    label: str
    price: int
    balance: int


class GooglePurchaseIn(BaseModel):
    product_id: str = Field(max_length=60)
    purchase_token: str = Field(min_length=10, max_length=600)


class TestPurchaseIn(BaseModel):
    product_id: str = Field(max_length=60)


class PurchaseOut(BaseModel):
    id: uuid.UUID
    product_id: str
    points: int
    store: str
    status: str
    balance: int


class AdminPurchase(BaseModel):
    id: uuid.UUID
    user_id: uuid.UUID | None
    email: str | None
    store: str
    product_id: str
    order_id: str | None
    points: int
    price_krw: int
    status: str
    refund_reason: str | None
    refunded_at: datetime | None
    refund_krw: int | None = None  # 돌려준 금액(부분 환불이면 결제 금액보다 적음)
    refund_points: int | None = None  # 회수한 포인트
    created_at: datetime


class RefundQuote(BaseModel):
    """환불 정책 3-2 에 따른 제안값: 결제 금액 × 남은 유료 포인트 / 받은 포인트"""
    price_krw: int
    points: int
    left_points: int
    refund_krw: int


class AdminPurchasePage(BaseModel):
    items: list[AdminPurchase]
    total: int
    page: int
    size: int


class RefundIn(BaseModel):
    reason: str = Field(default="운영자 환불", max_length=200)
    # 비우면 전액. 부분 환불은 GET .../refund-quote 값을 확인해 넣는다.
    refund_krw: int | None = Field(default=None, ge=0)
    refund_points: int | None = Field(default=None, ge=0)


class GrantIn(BaseModel):
    amount: int = Field(ge=-100000, le=100000)
    memo: str = Field(min_length=1, max_length=200)


class AdminWallet(BaseModel):
    balance: int
    paid: int
    bonus: int
    history: list[LedgerOut]
    unlocks: list[UnlockBrief]
    purchases: list[AdminPurchase]


# ---------- AI 사주 상담 ----------

class AiStatusOut(BaseModel):
    available: bool  # 이 계정에 상담 메뉴를 보여 줄지(공개 범위)
    ready: bool  # 서버에 AI 키가 있어 실제로 답할 수 있는지
    mode: str  # off | admin | beta | on
    testing: bool  # 아직 모두에게 공개 전(운영자·시험 회원만)
    price: int  # 질문 하나에 드는 포인트
    free_left: int  # 포인트 없이 물을 수 있는 남은 질문 수(첫 질문 무료)
    daily_limit: int
    used_today: int
    consent: bool  # 개인정보 국외 이전(AI 상담) 동의 여부
    balance: int
    suggestions: list[str]


class AiAskIn(BaseModel):
    profile_id: uuid.UUID
    chat_id: uuid.UUID | None = None  # 없으면 새 대화
    question: str = Field(min_length=1, max_length=500)


class AiMessageOut(BaseModel):
    id: int
    role: str
    content: str
    status: str
    points: int
    created_at: datetime


class AiAskOut(BaseModel):
    chat_id: uuid.UUID
    question: AiMessageOut
    answer: AiMessageOut
    balance: int
    used_today: int
    free_left: int = 0


class AiChatBrief(BaseModel):
    id: uuid.UUID
    profile_id: uuid.UUID
    title: str
    created_at: datetime
    updated_at: datetime


class AiChatOut(AiChatBrief):
    messages: list[AiMessageOut]


class AiSettingsIn(BaseModel):
    mode: Literal["off", "admin", "beta", "on"] | None = None
    price: int | None = Field(default=None, ge=0, le=10000)
    daily_limit: int | None = Field(default=None, ge=0, le=1000)
    free_questions: int | None = Field(default=None, ge=0, le=100)
    total_daily_limit: int | None = Field(default=None, ge=0, le=100000)
    testers: list[str] | None = None
