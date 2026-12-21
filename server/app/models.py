"""DB 모델 (SQLAlchemy 2.x).

PostgreSQL 전용 타입(CITEXT, JSONB, BYTEA, gen_random_uuid)은 마이그레이션에서 쓰고,
모델은 테스트용 SQLite 에서도 돌도록 일반 타입 + PostgreSQL 변형으로 둔다.
"""

from __future__ import annotations

import uuid
from datetime import date, datetime, timezone

from sqlalchemy import (
    JSON, BigInteger, Boolean, Date, DateTime, ForeignKey, Integer, LargeBinary, String, Text,
    UniqueConstraint, Uuid,
)
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, relationship

JSONType = JSON().with_variant(JSONB(), "postgresql")
BigId = BigInteger().with_variant(Integer(), "sqlite")  # SQLite 는 INTEGER PK 만 자동 증가


def now() -> datetime:
    return datetime.now(timezone.utc)


class Base(DeclarativeBase):
    pass


class User(Base):
    __tablename__ = "users"
    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    email: Mapped[str] = mapped_column(String(320), unique=True)  # 앱에서 소문자로 저장, DB 는 CITEXT
    password_hash: Mapped[str] = mapped_column(Text)
    status: Mapped[str] = mapped_column(String(20), default="active")  # active | withdrawn
    role: Mapped[str] = mapped_column(String(20), default="user")  # user | admin
    withdrawn_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)
    # 아침 운세 알림 (0006). 기본은 꺼짐, 켜면 한국 시각 push_hour 시에 보낸다.
    morning_push: Mapped[bool] = mapped_column(Boolean, default=False)
    push_hour: Mapped[int] = mapped_column(Integer, default=8)
    morning_sent_on: Mapped[date | None] = mapped_column(Date)  # 같은 날 두 번 보내지 않도록
    # 오후 운세 알림 (0013). 켜면 한국 시각 afternoon_hour 시에 한 번 더 보낸다.
    afternoon_push: Mapped[bool] = mapped_column(Boolean, default=False)
    afternoon_hour: Mapped[int] = mapped_column(Integer, default=15)
    afternoon_sent_on: Mapped[date | None] = mapped_column(Date)

    profiles: Mapped[list[Profile]] = relationship(back_populates="user", cascade="all, delete-orphan",
                                                   passive_deletes=True)


class Consent(Base):
    __tablename__ = "consents"
    id: Mapped[int] = mapped_column(BigId, primary_key=True, autoincrement=True)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    kind: Mapped[str] = mapped_column(String(30))  # terms | privacy | marketing | ai_transfer
    version: Mapped[str] = mapped_column(String(30))
    agreed_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)


class SocialAccount(Base):
    """카카오·구글 간편 로그인 연결(0010). 한 사람(provider, subject)은 회원 한 명에만 붙는다.
    탈퇴하면 연결을 지워서, 같은 카카오·구글 계정으로 새로 가입할 수 있다."""
    __tablename__ = "social_accounts"
    __table_args__ = (UniqueConstraint("provider", "subject"),)
    id: Mapped[int] = mapped_column(BigId, primary_key=True, autoincrement=True)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    provider: Mapped[str] = mapped_column(String(20))  # kakao | google
    subject: Mapped[str] = mapped_column(String(255))  # 카카오 회원번호, 구글 sub
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)


class InviteCode(Base):
    """친구 초대 코드(0011). 회원마다 하나, 처음 초대 화면을 열 때 만든다."""
    __tablename__ = "invite_codes"
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    code: Mapped[str] = mapped_column(String(12), unique=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)


class Referral(Base):
    """누가 누구를 초대했나(0011). 초대받은 사람은 한 번만 코드를 넣을 수 있다."""
    __tablename__ = "referrals"
    invitee_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    inviter_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    inviter_points: Mapped[int] = mapped_column(Integer, default=0)  # 월 한도를 넘으면 0
    invitee_points: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)


class RefreshToken(Base):
    """refresh 토큰 회전·재사용 감지용. (계획서 7개 테이블에 추가)"""
    __tablename__ = "refresh_tokens"
    jti: Mapped[str] = mapped_column(String(64), primary_key=True)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    revoked_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)


class Profile(Base):
    __tablename__ = "profiles"
    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    nickname: Mapped[str] = mapped_column(String(40))
    relation: Mapped[str] = mapped_column(String(20), default="self")  # self | family | friend | partner
    gender: Mapped[str] = mapped_column(String(10))  # male | female
    calendar_type: Mapped[str] = mapped_column(String(10))  # solar | lunar
    is_leap_month: Mapped[bool] = mapped_column(Boolean, default=False)
    birth_enc: Mapped[bytes] = mapped_column(LargeBinary)  # {"date": "...", "time": "HH:MM"|null} 암호화
    hour_unknown: Mapped[bool] = mapped_column(Boolean, default=False)
    timezone: Mapped[str] = mapped_column(String(40), default="Asia/Seoul")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now, onupdate=now)

    user: Mapped[User] = relationship(back_populates="profiles")
    results: Mapped[list[SajuResult]] = relationship(cascade="all, delete-orphan", passive_deletes=True,
                                                     order_by="SajuResult.created_at")


class SajuResult(Base):
    __tablename__ = "saju_results"
    __table_args__ = (UniqueConstraint("profile_id", "calc_version", "input_hash"),)
    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    profile_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("profiles.id", ondelete="CASCADE"), index=True)
    calc_version: Mapped[str] = mapped_column(String(20))
    data_version: Mapped[str] = mapped_column(String(20))
    input_hash: Mapped[str] = mapped_column(String(64))
    result: Mapped[dict] = mapped_column(JSONType)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)


class Content(Base):
    __tablename__ = "contents"
    __table_args__ = (UniqueConstraint("category", "key", "version"),)
    id: Mapped[int] = mapped_column(BigId, primary_key=True, autoincrement=True)
    category: Mapped[str] = mapped_column(String(40))
    key: Mapped[str] = mapped_column(String(200))
    body: Mapped[str] = mapped_column(Text)
    status: Mapped[str] = mapped_column(String(20), default="draft")  # draft | reviewed | published
    version: Mapped[int] = mapped_column(Integer, default=1)
    updated_by: Mapped[uuid.UUID | None] = mapped_column(Uuid)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now, onupdate=now)


class FortuneCache(Base):
    __tablename__ = "fortune_cache"
    profile_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("profiles.id", ondelete="CASCADE"), primary_key=True)
    period: Mapped[str] = mapped_column(String(10), primary_key=True)  # day | week | month | year
    period_key: Mapped[str] = mapped_column(String(20), primary_key=True)
    result: Mapped[dict] = mapped_column(JSONType)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)


class AdminAuditLog(Base):
    __tablename__ = "admin_audit_logs"
    id: Mapped[int] = mapped_column(BigId, primary_key=True, autoincrement=True)
    admin_id: Mapped[uuid.UUID] = mapped_column(Uuid)
    action: Mapped[str] = mapped_column(String(60))
    target_type: Mapped[str] = mapped_column(String(40))
    target_id: Mapped[str] = mapped_column(String(80))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)


class Notice(Base):
    """공지. (계획서 7개 테이블에 없어 0002 에서 추가)"""
    __tablename__ = "notices"
    id: Mapped[int] = mapped_column(BigId, primary_key=True, autoincrement=True)
    title: Mapped[str] = mapped_column(String(200))
    body: Mapped[str] = mapped_column(Text)
    pinned: Mapped[bool] = mapped_column(Boolean, default=False)
    published: Mapped[bool] = mapped_column(Boolean, default=True)
    created_by: Mapped[uuid.UUID | None] = mapped_column(Uuid)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)


class CompatibilityReport(Base):
    """궁합 결과. 같은 두 프로필·같은 관계 유형이면 한 줄을 다시 계산해 덮어쓴다. (0003)"""
    __tablename__ = "compatibility_reports"
    __table_args__ = (UniqueConstraint("profile_id", "partner_profile_id", "relation_type"),)
    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    profile_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("profiles.id", ondelete="CASCADE"))
    partner_profile_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("profiles.id", ondelete="CASCADE"), index=True)
    relation_type: Mapped[str] = mapped_column(String(20))  # lover | spouse | family | friend | business
    score: Mapped[int] = mapped_column(Integer)
    result: Mapped[dict] = mapped_column(JSONType)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now, onupdate=now)


class SavedItem(Base):
    """보관함: 사용자가 저장한 운세·궁합 결과. 저장 당시 화면에 보인 결과를 그대로 보관한다. (0004)

    프로필을 지우면 그 프로필이 들어간 저장 결과도 함께 지운다(출생정보에서 나온 결과라서).
    """
    __tablename__ = "saved_items"
    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    kind: Mapped[str] = mapped_column(String(20))  # fortune | compat
    profile_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("profiles.id", ondelete="CASCADE"), index=True)
    partner_profile_id: Mapped[uuid.UUID | None] = mapped_column(
        ForeignKey("profiles.id", ondelete="CASCADE"), index=True)
    title: Mapped[str] = mapped_column(String(200))
    subtitle: Mapped[str] = mapped_column(String(200))
    snapshot: Mapped[dict] = mapped_column(JSONType)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)


class Faq(Base):
    """자주 묻는 질문. 운영자 웹에서 관리한다. (0005)"""
    __tablename__ = "faqs"
    id: Mapped[int] = mapped_column(BigId, primary_key=True, autoincrement=True)
    category: Mapped[str] = mapped_column(String(40))
    question: Mapped[str] = mapped_column(String(300))
    answer: Mapped[str] = mapped_column(Text)
    sort_order: Mapped[int] = mapped_column(Integer, default=0)
    published: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now, onupdate=now)


class Inquiry(Base):
    """1:1 문의. 사용자가 남기고 운영자가 답한다. 탈퇴 계정이 지워지면 함께 지운다. (0005)"""
    __tablename__ = "inquiries"
    id: Mapped[int] = mapped_column(BigId, primary_key=True, autoincrement=True)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    category: Mapped[str] = mapped_column(String(40))
    title: Mapped[str] = mapped_column(String(200))
    body: Mapped[str] = mapped_column(Text)
    status: Mapped[str] = mapped_column(String(20), default="open")  # open | answered
    answer: Mapped[str | None] = mapped_column(Text)
    answered_by: Mapped[uuid.UUID | None] = mapped_column(Uuid)
    answered_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)


class DeviceToken(Base):
    """알림을 받을 휴대폰(FCM 등록 토큰). 로그아웃·탈퇴·만료 때 지운다. (0006)"""
    __tablename__ = "device_tokens"
    id: Mapped[int] = mapped_column(BigId, primary_key=True, autoincrement=True)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    token: Mapped[str] = mapped_column(String(512), unique=True)
    platform: Mapped[str] = mapped_column(String(20), default="android")  # android | ios
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now, onupdate=now)


class Attendance(Base):
    """출석 도장. 한국 날짜로 하루 한 번. (0007)"""
    __tablename__ = "attendance"
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    day: Mapped[date] = mapped_column(Date, primary_key=True)
    via: Mapped[str] = mapped_column(String(10), default="button")  # fortune(오늘의 운세 보고) | button (0012)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)


class AppSetting(Base):
    """운영자 웹에서 바꾸는 설정(키 하나에 JSON 하나). 지금은 billing(가격·공짜 포인트·유료 잠금). (0008)"""
    __tablename__ = "app_settings"
    key: Mapped[str] = mapped_column(String(40), primary_key=True)
    value: Mapped[dict] = mapped_column(JSONType)
    updated_by: Mapped[uuid.UUID | None] = mapped_column(Uuid)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now, onupdate=now)


class Purchase(Base):
    """포인트 결제 한 건. 구글 결제 토큰은 한 번만 쓸 수 있다(같은 결제로 두 번 받지 않게). (0008)

    store: google(진짜 결제) | test(운영자 시험 결제, 돈이 오가지 않음, 매출에서 뺀다)
    status: paid | refunded
    """
    __tablename__ = "purchases"
    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID | None] = mapped_column(ForeignKey("users.id", ondelete="SET NULL"), index=True)
    store: Mapped[str] = mapped_column(String(20))
    product_id: Mapped[str] = mapped_column(String(60))
    purchase_token: Mapped[str] = mapped_column(String(600), unique=True)
    order_id: Mapped[str | None] = mapped_column(String(100))
    points: Mapped[int] = mapped_column(Integer)
    price_krw: Mapped[int] = mapped_column(Integer)
    status: Mapped[str] = mapped_column(String(20), default="paid")
    refunded_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    refund_reason: Mapped[str | None] = mapped_column(String(200))
    # 부분 환불(0015): 돌려준 금액과 회수한 포인트. 비어 있으면 전액 환불(price_krw, points).
    refund_krw: Mapped[int | None] = mapped_column(Integer)
    refund_points: Mapped[int | None] = mapped_column(Integer)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now, index=True)


class PointLedger(Base):
    """포인트가 들고 난 기록. 잔액은 합계로 구한다. 결제로 산 포인트(paid)와 공짜 포인트(bonus)를 나눠 적는다.

    kind: purchase | welcome | attendance | streak | ounwan | mission | invite | spend | wish | refund | admin
    """
    __tablename__ = "point_ledger"
    id: Mapped[int] = mapped_column(BigId, primary_key=True, autoincrement=True)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    kind: Mapped[str] = mapped_column(String(20))
    paid: Mapped[int] = mapped_column(Integer, default=0)
    bonus: Mapped[int] = mapped_column(Integer, default=0)
    memo: Mapped[str] = mapped_column(String(200), default="")
    ref: Mapped[str | None] = mapped_column(String(120))  # 결제 id, 열어 본 항목 등
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)


class Unlock(Base):
    """포인트로 연 유료 풀이. scope 는 생년월일시로 만든 비밀 해시(+해). 프로필을 지웠다 같은 정보로 다시 만들어도
    그대로 열려 있고, 생년월일을 바꿔 다른 사람을 보면 다시 열어야 한다. (0008)"""
    __tablename__ = "unlocks"
    __table_args__ = (UniqueConstraint("user_id", "item", "scope"),)
    id: Mapped[int] = mapped_column(BigId, primary_key=True, autoincrement=True)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    item: Mapped[str] = mapped_column(String(20))  # newyear | tojeong | reading | lifetime | compat
    scope: Mapped[str] = mapped_column(String(160))
    label: Mapped[str] = mapped_column(String(200))  # "홍길동 · 2027 신년운세 깊게 보기"
    price: Mapped[int] = mapped_column(Integer)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)


class AiChat(Base):
    """AI 사주 상담 대화 하나(프로필 한 사람에 대해 묻고 답한 묶음). (0009)"""
    __tablename__ = "ai_chats"
    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    profile_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("profiles.id", ondelete="CASCADE"), index=True)
    title: Mapped[str] = mapped_column(String(100))  # 첫 질문 앞부분
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now, onupdate=now)


class AiMessage(Base):
    """상담 말 한 마디. role: user(질문) | assistant(답). 답에는 쓴 포인트·모델·토큰을 함께 적는다(운영자 사용량·비용).

    status: ok | refused(AI 가 답하지 않음, 포인트 돌려줌)
    """
    __tablename__ = "ai_messages"
    id: Mapped[int] = mapped_column(BigId, primary_key=True, autoincrement=True)
    chat_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("ai_chats.id", ondelete="CASCADE"), index=True)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    role: Mapped[str] = mapped_column(String(20))
    content: Mapped[str] = mapped_column(Text)
    status: Mapped[str] = mapped_column(String(20), default="ok")
    points: Mapped[int] = mapped_column(Integer, default=0)
    model: Mapped[str | None] = mapped_column(String(60))
    input_tokens: Mapped[int] = mapped_column(Integer, default=0)
    output_tokens: Mapped[int] = mapped_column(Integer, default=0)
    cache_read_tokens: Mapped[int] = mapped_column(Integer, default=0)
    cache_write_tokens: Mapped[int] = mapped_column(Integer, default=0)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now, index=True)


class FortuneDiary(Base):
    """운세 일기: 하루가 끝나고 '오늘 운세 맞았나요?'에 답한 기록. 프로필·날짜마다 하나. (0014)

    hit: yes(잘 맞았어요) | some(조금 맞았어요) | no(안 맞았어요). score 는 그날 총운 점수(그때 화면 그대로).
    """
    __tablename__ = "fortune_diary"
    __table_args__ = (UniqueConstraint("profile_id", "day"),)
    id: Mapped[int] = mapped_column(BigId, primary_key=True, autoincrement=True)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    profile_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("profiles.id", ondelete="CASCADE"))
    day: Mapped[date] = mapped_column(Date)
    hit: Mapped[str] = mapped_column(String(10))
    mood: Mapped[str | None] = mapped_column(String(10))  # good | soso | bad (그날 내 기분, 고르지 않아도 됨)
    memo: Mapped[str] = mapped_column(String(300), default="")
    score: Mapped[int] = mapped_column(Integer)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now, onupdate=now)


class Wish(Base):
    """소원 빌기: 소원 한 줄과 꾸민 부적. 유료 부적이면 쓴 포인트를 적는다. (0014)"""
    __tablename__ = "wishes"
    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    user_id: Mapped[uuid.UUID] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    category: Mapped[str] = mapped_column(String(20))
    text: Mapped[str] = mapped_column(String(100))
    design: Mapped[str] = mapped_column(String(20))
    color: Mapped[str] = mapped_column(String(10))
    season: Mapped[str] = mapped_column(String(20))  # 빌 때의 시즌 이벤트(newyear | suneung | ... | daily)
    points: Mapped[int] = mapped_column(Integer, default=0)
    fulfilled_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now, index=True)
