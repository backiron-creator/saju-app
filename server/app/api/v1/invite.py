"""친구 초대: 내 코드 보기, 친구 코드 넣기."""
from __future__ import annotations

from datetime import datetime

from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

from ...db import get_db
from ...models import User
from ...services import invite
from ..deps import current_user

router = APIRouter(tags=["invite"])


class InviteOut(BaseModel):
    code: str
    inviter_points: int  # 친구가 내 코드를 넣으면 내가 받는 포인트
    invitee_points: int  # 친구가 받는 포인트
    monthly_cap: int
    days: int  # 가입 뒤 며칠 안에 코드를 넣을 수 있나
    invited_count: int
    earned_points: int
    redeemed: bool  # 내가 친구 코드를 이미 넣었나
    can_redeem: bool
    redeem_until: datetime | None


class RedeemIn(BaseModel):
    code: str = Field(min_length=4, max_length=20)


class RedeemOut(BaseModel):
    added_points: int
    message: str


@router.get("/me/invite", response_model=InviteOut)
def my_invite(user: User = Depends(current_user), db: Session = Depends(get_db)):
    return invite.summary(db, user)


@router.post("/me/invite/redeem", response_model=RedeemOut)
def redeem(body: RedeemIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    return invite.redeem(db, user, body.code)
