"""오늘의 운세 알림(오전·오후): 휴대폰 등록·해제, 알림 설정."""

from __future__ import annotations

from fastapi import APIRouter, Depends, Response
from sqlalchemy import delete, select
from sqlalchemy.orm import Session

from ...db import get_db
from ...models import DeviceToken, User
from ...schemas import DeviceIn, NotificationSettings
from ..deps import current_user

router = APIRouter(tags=["push"])


@router.post("/me/devices", status_code=204)
def register_device(body: DeviceIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    """같은 휴대폰에 다른 계정으로 로그인하면 토큰 주인을 새 계정으로 바꾼다."""
    row = db.scalar(select(DeviceToken).where(DeviceToken.token == body.token))
    if row is None:
        db.add(DeviceToken(user_id=user.id, token=body.token, platform=body.platform))
    else:
        row.user_id, row.platform = user.id, body.platform
    db.commit()
    return Response(status_code=204)


@router.post("/me/devices/remove", status_code=204)
def remove_device(body: DeviceIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    """로그아웃할 때 부른다. (토큰이 길고 경로에 넣기 불편해 본문으로 받는다)"""
    db.execute(delete(DeviceToken).where(DeviceToken.user_id == user.id, DeviceToken.token == body.token))
    db.commit()
    return Response(status_code=204)


@router.get("/me/notifications", response_model=NotificationSettings)
def get_settings(user: User = Depends(current_user)):
    return _out(user)


def _out(user: User) -> NotificationSettings:
    return NotificationSettings(morning_push=user.morning_push, push_hour=user.push_hour,
                                afternoon_push=user.afternoon_push, afternoon_hour=user.afternoon_hour)


@router.put("/me/notifications", response_model=NotificationSettings)
def put_settings(body: NotificationSettings, user: User = Depends(current_user), db: Session = Depends(get_db)):
    user.morning_push, user.push_hour = body.morning_push, body.push_hour
    if body.afternoon_push is not None:
        user.afternoon_push = body.afternoon_push
    if body.afternoon_hour is not None:
        user.afternoon_hour = body.afternoon_hour
    db.commit()
    return _out(user)
