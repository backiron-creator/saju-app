"""운영자 API. users.role = 'admin' 만 쓸 수 있고, 바꾸는 작업은 admin_audit_logs 에 남긴다."""

from __future__ import annotations

from datetime import datetime, timezone

from fastapi import APIRouter, Depends, Query
from sqlalchemy import func, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from ...core.errors import AppError
from ...db import get_db
from ...models import AdminAuditLog, Content, Notice, User
from ...schemas import ContentIn, ContentOut, ContentPage, ContentPut, NoticeIn, NoticeOut
from ..deps import admin_user

router = APIRouter(prefix="/admin", tags=["admin"])


def _audit(db: Session, admin: User, action: str, target_type: str, target_id) -> None:
    db.add(AdminAuditLog(admin_id=admin.id, action=action, target_type=target_type, target_id=str(target_id)))


def _out(c: Content) -> ContentOut:
    return ContentOut(id=c.id, category=c.category, key=c.key, body=c.body, status=c.status,
                      version=c.version, updated_by=c.updated_by, updated_at=c.updated_at)


@router.get("/contents", response_model=ContentPage)
def list_contents(
    category: str | None = None,
    status: str | None = None,
    q: str | None = Query(None, description="키나 본문에 들어간 글자"),
    page: int = Query(1, ge=1),
    size: int = Query(50, ge=1, le=200),
    admin: User = Depends(admin_user),
    db: Session = Depends(get_db),
):
    cond = []
    if category:
        cond.append(Content.category == category)
    if status:
        cond.append(Content.status == status)
    if q:
        like = f"%{q}%"
        cond.append(or_(Content.key.like(like), Content.body.like(like)))
    total = db.scalar(select(func.count()).select_from(Content).where(*cond))
    rows = db.scalars(select(Content).where(*cond).order_by(Content.category, Content.key, Content.version.desc())
                      .offset((page - 1) * size).limit(size))
    return ContentPage(items=[_out(c) for c in rows], total=total, page=page, size=size)


@router.post("/contents", response_model=ContentOut, status_code=201)
def create_content(body: ContentIn, admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    """새 키의 문장(초안)을 만든다. 같은 키가 있으면 PUT 으로 고친다."""
    c = Content(category=body.category, key=body.key, body=body.body, status="draft", version=1,
                updated_by=admin.id)
    db.add(c)
    try:
        db.flush()
    except IntegrityError:
        db.rollback()
        raise AppError(409, "CONTENT_EXISTS", "같은 키의 문장이 이미 있어요. 수정해 주세요.")
    _audit(db, admin, "content.create", "content", c.id)
    db.commit()
    return _out(c)


@router.put("/contents/{content_id}", response_model=ContentOut)
def update_content(content_id: int, body: ContentPut, admin: User = Depends(admin_user),
                   db: Session = Depends(get_db)):
    """문장 수정·검수 상태 변경.

    이미 published 인 문장의 본문을 고치면 새 버전(draft)을 만들고, 기존 버전은 새 버전이
    published 될 때까지 그대로 앱에 나간다.
    """
    c = db.get(Content, content_id)
    if c is None:
        raise AppError(404, "CONTENT_NOT_FOUND", "콘텐츠를 찾을 수 없어요.")
    now = datetime.now(timezone.utc)
    if body.body is not None and body.body != c.body and c.status == "published":
        latest = db.scalar(select(func.max(Content.version)).where(Content.category == c.category,
                                                                    Content.key == c.key))
        c = Content(category=c.category, key=c.key, body=body.body, status=body.status or "draft",
                    version=latest + 1, updated_by=admin.id, updated_at=now)
        db.add(c)
        db.flush()
        _audit(db, admin, "content.new_version", "content", c.id)
    else:
        if body.body is not None:
            c.body = body.body
        if body.status is not None:
            c.status = body.status
        c.updated_by, c.updated_at = admin.id, now
        _audit(db, admin, f"content.update:{c.status}", "content", c.id)
    db.commit()
    return _out(c)


@router.post("/notices", response_model=NoticeOut, status_code=201)
def create_notice(body: NoticeIn, admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    n = Notice(title=body.title, body=body.body, pinned=body.pinned, published=body.published,
               created_by=admin.id)
    db.add(n)
    db.flush()
    _audit(db, admin, "notice.create", "notice", n.id)
    db.commit()
    return NoticeOut(id=n.id, title=n.title, body=n.body, pinned=n.pinned, created_at=n.created_at)
