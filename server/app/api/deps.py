from __future__ import annotations

import uuid

from fastapi import Depends
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from ..core.errors import AppError
from ..core.security import decode_token
from ..db import get_db
from ..models import User

_bearer = HTTPBearer(auto_error=False)


def current_user(
    cred: HTTPAuthorizationCredentials | None = Depends(_bearer),
    db: Session = Depends(get_db),
) -> User:
    data = decode_token(cred.credentials, "access") if cred else None
    if not data:
        raise AppError(401, "UNAUTHORIZED", "로그인이 필요해요.")
    user = db.get(User, uuid.UUID(data["sub"]))
    if user is None or user.status != "active":
        raise AppError(401, "UNAUTHORIZED", "로그인이 필요해요.")
    return user


def admin_user(user: User = Depends(current_user)) -> User:
    if user.role != "admin":
        raise AppError(403, "FORBIDDEN", "운영자만 쓸 수 있어요.")
    return user
