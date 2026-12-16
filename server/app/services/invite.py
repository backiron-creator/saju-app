"""친구 초대 포인트.

- 회원마다 초대 코드가 하나 있다(헷갈리는 글자 0·O·1·I 는 빼고 6자리).
- 새로 가입한 사람이 가입 뒤 invite_days(기본 7일) 안에 친구 코드를 한 번 넣으면
  초대한 사람 invite_inviter(기본 20P), 초대받은 사람 invite_invitee(기본 10P)를 무료 포인트로 받는다.
- 초대한 사람의 보상은 한 달(한국 시각)에 invite_monthly_cap 명까지. 넘으면 초대받은 사람만 받는다.
- 값은 운영자 웹 > 결제 설정 > 공짜 포인트에서 바꾼다.
"""
from __future__ import annotations

import secrets
from datetime import datetime, timedelta, timezone

from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from ..core.errors import AppError
from ..models import InviteCode, Referral, User
from . import billing

ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
KST = timezone(timedelta(hours=9))


def code_of(db: Session, user: User) -> str:
    row = db.get(InviteCode, user.id)
    if row is not None:
        return row.code
    for _ in range(10):
        code = "".join(secrets.choice(ALPHABET) for _ in range(6))
        try:
            with db.begin_nested():
                db.add(InviteCode(user_id=user.id, code=code))
            db.commit()
            return code
        except IntegrityError:
            continue  # 드물게 겹치면 다시
    raise AppError(500, "INVITE_CODE_FAILED", "초대 코드를 만들지 못했어요. 잠시 후 다시 시도해 주세요.")


def _aware(d: datetime) -> datetime:
    return d if d.tzinfo else d.replace(tzinfo=timezone.utc)  # SQLite 는 시간대를 잃는다


def redeem_deadline(db: Session, user: User) -> datetime | None:
    """아직 코드를 넣을 수 있으면 마감 시각, 이미 넣었거나 지났으면 None."""
    if db.get(Referral, user.id) is not None:
        return None
    days = billing.config(db)["bonus"]["invite_days"]
    deadline = _aware(user.created_at) + timedelta(days=days)
    return deadline if datetime.now(timezone.utc) <= deadline else None


def summary(db: Session, user: User) -> dict:
    b = billing.config(db)["bonus"]
    count, earned = db.execute(select(func.count(), func.coalesce(func.sum(Referral.inviter_points), 0))
                               .where(Referral.inviter_id == user.id)).one()
    mine = db.get(Referral, user.id)
    deadline = redeem_deadline(db, user)
    return {
        "code": code_of(db, user),
        "inviter_points": b["invite_inviter"],
        "invitee_points": b["invite_invitee"],
        "monthly_cap": b["invite_monthly_cap"],
        "days": b["invite_days"],
        "invited_count": int(count),
        "earned_points": int(earned),
        "redeemed": mine is not None,
        "can_redeem": deadline is not None,
        "redeem_until": deadline,
    }


def redeem(db: Session, user: User, code: str) -> dict:
    b = billing.config(db)["bonus"]
    code = code.strip().upper().replace(" ", "")
    if db.get(Referral, user.id) is not None:
        raise AppError(409, "INVITE_ALREADY_USED", "초대 코드는 한 번만 넣을 수 있어요.")
    if redeem_deadline(db, user) is None:
        raise AppError(403, "INVITE_EXPIRED", f"초대 코드는 가입하고 {b['invite_days']}일 안에만 넣을 수 있어요.")
    row = db.scalar(select(InviteCode).where(InviteCode.code == code))
    if row is None:
        raise AppError(404, "INVITE_NOT_FOUND", "없는 초대 코드예요. 다시 확인해 주세요.")
    if row.user_id == user.id:
        raise AppError(422, "INVITE_SELF", "내 초대 코드는 넣을 수 없어요.")
    inviter = db.get(User, row.user_id)
    if inviter is None or inviter.status != "active":
        raise AppError(404, "INVITE_NOT_FOUND", "없는 초대 코드예요. 다시 확인해 주세요.")
    # 내가 초대한 사람의 코드를 거꾸로 넣어 서로 받기는 막는다
    if db.get(Referral, inviter.id) is not None and db.get(Referral, inviter.id).inviter_id == user.id:
        raise AppError(422, "INVITE_SELF", "내가 초대한 친구의 코드는 넣을 수 없어요.")

    month_start = datetime.now(KST).replace(day=1, hour=0, minute=0, second=0, microsecond=0).astimezone(timezone.utc)
    this_month = db.scalar(select(func.count()).select_from(Referral).where(
        Referral.inviter_id == inviter.id, Referral.inviter_points > 0, Referral.created_at >= month_start))
    give_inviter = b["invite_inviter"] if this_month < b["invite_monthly_cap"] else 0
    give_invitee = b["invite_invitee"]
    try:
        with db.begin_nested():
            db.add(Referral(invitee_id=user.id, inviter_id=inviter.id,
                            inviter_points=give_inviter, invitee_points=give_invitee))
    except IntegrityError:
        raise AppError(409, "INVITE_ALREADY_USED", "초대 코드는 한 번만 넣을 수 있어요.")
    if give_invitee:
        billing.add(db, user.id, "invite", bonus=give_invitee, memo="친구 초대 코드 입력", ref=code)
    if give_inviter:
        billing.add(db, inviter.id, "invite", bonus=give_inviter, memo="친구 초대 성공", ref=str(user.id))
    db.commit()
    return {"added_points": give_invitee,
            "message": f"초대 코드를 넣었어요. {give_invitee}포인트를 드렸어요." if give_invitee else "초대 코드를 넣었어요."}
