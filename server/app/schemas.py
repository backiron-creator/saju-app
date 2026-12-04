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
