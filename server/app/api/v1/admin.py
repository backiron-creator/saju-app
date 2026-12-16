"""운영자 API. users.role = 'admin' 만 쓸 수 있고, 바꾸는 작업은 admin_audit_logs 에 남긴다."""

from __future__ import annotations

import uuid
from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, Query, Response
from pydantic import BaseModel, Field
from sqlalchemy import func, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from ...core.errors import AppError
from ...db import get_db
from ...models import (
    AdminAuditLog, CompatibilityReport, Consent, Content, Faq, Inquiry, Notice, Profile, SavedItem, User,
)
from ...schemas import (
    AdminMe, AdminStats, AdminUserBrief, AdminUserDetail, AdminUserPage, AdminUserProfile, AuditLogOut, AuditLogPage, ContentIn, ContentOut, ContentPage, ContentPut, FaqAdminOut, FaqIn,
    FaqPut, InquiryAdminOut, InquiryAnswerIn, InquiryPage, NoticeAdminOut, NoticeIn, NoticeOut, NoticePut,
)
from .support import inquiry_out
from ...services import fortune
from ..deps import admin_user

router = APIRouter(prefix="/admin", tags=["admin"])


def _audit(db: Session, admin: User, action: str, target_type: str, target_id) -> None:
    db.add(AdminAuditLog(admin_id=admin.id, action=action, target_type=target_type, target_id=str(target_id)))


def _out(c: Content) -> ContentOut:
    return ContentOut(id=c.id, category=c.category, key=c.key, body=c.body, status=c.status,
                      version=c.version, updated_by=c.updated_by, updated_at=c.updated_at)


@router.get("/me", response_model=AdminMe)
def me(admin: User = Depends(admin_user)):
    """운영자 웹이 로그인 직후 운영자 계정인지 확인하는 데 쓴다."""
    return AdminMe(id=admin.id, email=admin.email, role=admin.role)


@router.get("/fortune-rules")
def fortune_rules(admin: User = Depends(admin_user)):
    """운세 문장 키를 만드는 재료(분야·십성·등급·기간). 운영자 웹의 문장 현황표가 쓴다."""
    w = fortune.weights()
    return {"version": w["version"], "category": fortune.CONTENT_CATEGORY,
            "fields": list(w["fields"].values()), "ten_gods": list(w["ten_god"].keys()),
            "grades": list(fortune.GRADE_KO.values()), "periods": fortune.KEY_PREFIX}


@router.get("/contents", response_model=ContentPage)
def list_contents(
    category: str | None = None,
    status: str | None = Query(None, description="상태. 쉼표로 여러 개 (예: draft,reviewed)"),
    q: str | None = Query(None, description="키나 본문에 들어간 글자"),
    prefix: str | None = Query(None, max_length=40, description="키 앞부분(첫 ':' 앞). 예: tti → tti:쥐:상:1"),
    page: int = Query(1, ge=1),
    size: int = Query(50, ge=1, le=200),
    admin: User = Depends(admin_user),
    db: Session = Depends(get_db),
):
    cond = []
    if category:
        cond.append(Content.category == category)
    if status:
        cond.append(Content.status.in_([x for x in status.split(",") if x]))
    if prefix:
        cond.append(or_(Content.key == prefix, Content.key.startswith(f"{prefix}:", autoescape=True)))
    if q:
        like = f"%{q}%"
        cond.append(or_(Content.key.like(like), Content.body.like(like)))
    total = db.scalar(select(func.count()).select_from(Content).where(*cond))
    rows = db.scalars(select(Content).where(*cond).order_by(Content.category, Content.key, Content.version.desc())
                      .offset((page - 1) * size).limit(size))
    return ContentPage(items=[_out(c) for c in rows], total=total, page=page, size=size)


@router.get("/contents/review-summary")
def review_summary(admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    """검수 화면의 묶음 목록. 분류 + 키 앞부분(첫 ':' 앞)별로 상태별 문장 수를 센다.

    - draft·reviewed·published: 그 상태인 문장(버전) 수. 검수할 것 = draft + reviewed
    - keys: 키 수, live_keys: 게시 중인 버전이 하나라도 있어 앱에 나가는 키 수
    """
    groups: dict[tuple[str, str], dict] = {}
    for category, key, status in db.execute(select(Content.category, Content.key, Content.status)):
        prefix = key.split(":", 1)[0]
        g = groups.setdefault((category, prefix), {"draft": 0, "reviewed": 0, "published": 0,
                                                   "keys": set(), "live": set()})
        if status in ("draft", "reviewed", "published"):
            g[status] += 1
        g["keys"].add(key)
        if status == "published":
            g["live"].add(key)
    return [
        {"category": c, "prefix": p, "draft": g["draft"], "reviewed": g["reviewed"], "published": g["published"],
         "keys": len(g["keys"]), "live_keys": len(g["live"])}
        for (c, p), g in sorted(groups.items())
    ]


class BulkPublishIn(BaseModel):
    category: str = Field(min_length=1, max_length=40)
    q: str = Field(default="", max_length=100)


@router.post("/contents/publish-all")
def publish_all(body: BulkPublishIn, admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    """분류 + 검색어(키나 본문)에 맞는 초안·검수 완료 문장을 한꺼번에 게시한다.
    같은 키에 여러 버전이 있어도 앱은 게시된 것 중 가장 높은 버전을 쓰므로 그대로 올려도 된다."""
    cond = [Content.category == body.category, Content.status.in_(("draft", "reviewed"))]
    if body.q.strip():
        like = f"%{body.q.strip()}%"
        cond.append(or_(Content.key.like(like), Content.body.like(like)))
    rows = list(db.scalars(select(Content).where(*cond)))
    now = datetime.now(timezone.utc)
    for c in rows:
        c.status, c.updated_by, c.updated_at = "published", admin.id, now
    if rows:
        _audit(db, admin, f"content.publish_all:{len(rows)}", "content", f"{body.category}:{body.q.strip()}"[:64])
    db.commit()
    return {"published": len(rows)}


@router.get("/contents/{content_id}", response_model=ContentOut)
def get_content(content_id: int, admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    c = db.get(Content, content_id)
    if c is None:
        raise AppError(404, "CONTENT_NOT_FOUND", "콘텐츠를 찾을 수 없어요.")
    return _out(c)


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


def _notice_out(n: Notice) -> NoticeAdminOut:
    return NoticeAdminOut(id=n.id, title=n.title, body=n.body, pinned=n.pinned, published=n.published,
                          created_by=n.created_by, created_at=n.created_at)


@router.get("/notices", response_model=list[NoticeAdminOut])
def list_notices_admin(admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    """숨긴 공지까지 모두."""
    rows = db.scalars(select(Notice).order_by(Notice.pinned.desc(), Notice.created_at.desc(), Notice.id.desc()))
    return [_notice_out(n) for n in rows]


@router.put("/notices/{notice_id}", response_model=NoticeAdminOut)
def update_notice(notice_id: int, body: NoticePut, admin: User = Depends(admin_user),
                  db: Session = Depends(get_db)):
    n = db.get(Notice, notice_id)
    if n is None:
        raise AppError(404, "NOTICE_NOT_FOUND", "공지를 찾을 수 없어요.")
    for k, v in body.model_dump(exclude_unset=True).items():
        if v is not None:
            setattr(n, k, v)
    _audit(db, admin, "notice.update", "notice", n.id)
    db.commit()
    return _notice_out(n)


@router.delete("/notices/{notice_id}", status_code=204)
def delete_notice(notice_id: int, admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    n = db.get(Notice, notice_id)
    if n is None:
        raise AppError(404, "NOTICE_NOT_FOUND", "공지를 찾을 수 없어요.")
    db.delete(n)
    _audit(db, admin, "notice.delete", "notice", notice_id)
    db.commit()
    return Response(status_code=204)


@router.get("/audit-logs", response_model=AuditLogPage)
def list_audit_logs(
    action: str | None = Query(None, description="앞부분이 같은 기록 (예: content, notice.update)"),
    target_type: str | None = None,
    target_id: str | None = None,
    page: int = Query(1, ge=1),
    size: int = Query(50, ge=1, le=200),
    admin: User = Depends(admin_user),
    db: Session = Depends(get_db),
):
    cond = []
    if action:
        cond.append(AdminAuditLog.action.like(f"{action}%"))
    if target_type:
        cond.append(AdminAuditLog.target_type == target_type)
    if target_id:
        cond.append(AdminAuditLog.target_id == target_id)
    total = db.scalar(select(func.count()).select_from(AdminAuditLog).where(*cond))
    rows = db.execute(select(AdminAuditLog, User.email).outerjoin(User, User.id == AdminAuditLog.admin_id)
                      .where(*cond).order_by(AdminAuditLog.id.desc()).offset((page - 1) * size).limit(size))
    items = [AuditLogOut(id=a.id, admin_id=a.admin_id, admin_email=email, action=a.action,
                         target_type=a.target_type, target_id=a.target_id, created_at=a.created_at)
             for a, email in rows]
    return AuditLogPage(items=items, total=total, page=page, size=size)


@router.post("/notices", response_model=NoticeOut, status_code=201)
def create_notice(body: NoticeIn, admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    n = Notice(title=body.title, body=body.body, pinned=body.pinned, published=body.published,
               created_by=admin.id)
    db.add(n)
    db.flush()
    _audit(db, admin, "notice.create", "notice", n.id)
    db.commit()
    return NoticeOut(id=n.id, title=n.title, body=n.body, pinned=n.pinned, created_at=n.created_at)


# ---- 고객지원: FAQ ----

def _faq_out(f: Faq) -> FaqAdminOut:
    return FaqAdminOut(id=f.id, category=f.category, question=f.question, answer=f.answer,
                       sort_order=f.sort_order, published=f.published, updated_at=f.updated_at)


def _faq(db: Session, faq_id: int) -> Faq:
    f = db.get(Faq, faq_id)
    if f is None:
        raise AppError(404, "FAQ_NOT_FOUND", "FAQ를 찾을 수 없어요.")
    return f


@router.get("/faqs", response_model=list[FaqAdminOut])
def list_faqs_admin(admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    """숨긴 것까지 모두."""
    return [_faq_out(f) for f in db.scalars(select(Faq).order_by(Faq.sort_order, Faq.id))]


@router.post("/faqs", response_model=FaqAdminOut, status_code=201)
def create_faq(body: FaqIn, admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    f = Faq(**body.model_dump())
    db.add(f)
    db.flush()
    _audit(db, admin, "faq.create", "faq", f.id)
    db.commit()
    return _faq_out(f)


@router.put("/faqs/{faq_id}", response_model=FaqAdminOut)
def update_faq(faq_id: int, body: FaqPut, admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    f = _faq(db, faq_id)
    for k, v in body.model_dump(exclude_unset=True).items():
        if v is not None:
            setattr(f, k, v)
    f.updated_at = datetime.now(timezone.utc)
    _audit(db, admin, "faq.update", "faq", f.id)
    db.commit()
    return _faq_out(f)


@router.delete("/faqs/{faq_id}", status_code=204)
def delete_faq(faq_id: int, admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    db.delete(_faq(db, faq_id))
    _audit(db, admin, "faq.delete", "faq", faq_id)
    db.commit()
    return Response(status_code=204)


# ---- 고객지원: 1:1 문의 ----

def _inquiry_admin_out(i: Inquiry, u: User | None) -> InquiryAdminOut:
    return InquiryAdminOut(**inquiry_out(i), user_email=u.email if u else None,
                           user_status=u.status if u else None)


@router.get("/inquiries", response_model=InquiryPage)
def list_inquiries_admin(
    status: str | None = Query(None, description="open(답변 대기) | answered"),
    page: int = Query(1, ge=1),
    size: int = Query(50, ge=1, le=200),
    admin: User = Depends(admin_user),
    db: Session = Depends(get_db),
):
    """답변 대기 중인 것은 오래된 것부터, 그 밖에는 최근 것부터."""
    cond = [Inquiry.status == status] if status else []
    order = (Inquiry.created_at.asc(), Inquiry.id.asc()) if status == "open" else \
        (Inquiry.created_at.desc(), Inquiry.id.desc())
    total = db.scalar(select(func.count()).select_from(Inquiry).where(*cond))
    rows = db.execute(select(Inquiry, User).outerjoin(User, User.id == Inquiry.user_id).where(*cond)
                      .order_by(*order).offset((page - 1) * size).limit(size))
    return InquiryPage(items=[_inquiry_admin_out(i, u) for i, u in rows], total=total, page=page, size=size)


@router.put("/inquiries/{inquiry_id}/answer", response_model=InquiryAdminOut)
def answer_inquiry(inquiry_id: int, body: InquiryAnswerIn, admin: User = Depends(admin_user),
                   db: Session = Depends(get_db)):
    """답변 달기(이미 답했으면 고치기). 앱의 내 문의에 바로 보인다."""
    i = db.get(Inquiry, inquiry_id)
    if i is None:
        raise AppError(404, "INQUIRY_NOT_FOUND", "문의를 찾을 수 없어요.")
    i.answer, i.status = body.answer.strip(), "answered"
    i.answered_by, i.answered_at = admin.id, datetime.now(timezone.utc)
    _audit(db, admin, "inquiry.answer", "inquiry", i.id)
    db.commit()
    return _inquiry_admin_out(i, db.get(User, i.user_id))


# ---- 회원·이용 현황 (설계서 ADM-01) ----
# 운영자도 출생정보(생년월일시)는 보지 않는다. 계정 상태와 개수만 본다.

def _count(db: Session, model, *cond) -> int:
    return db.scalar(select(func.count()).select_from(model).where(*cond)) or 0


@router.get("/users", response_model=AdminUserPage)
def list_users(
    q: str | None = Query(None, description="이메일에 들어간 글자"),
    status: str | None = Query(None, description="active | withdrawn"),
    page: int = Query(1, ge=1),
    size: int = Query(50, ge=1, le=200),
    admin: User = Depends(admin_user),
    db: Session = Depends(get_db),
):
    cond = []
    if q:
        cond.append(User.email.like(f"%{q.strip().lower()}%"))
    if status:
        cond.append(User.status == status)
    total = _count(db, User, *cond)
    pc = (select(Profile.user_id, func.count().label("n")).group_by(Profile.user_id).subquery())
    rows = db.execute(select(User, func.coalesce(pc.c.n, 0)).outerjoin(pc, pc.c.user_id == User.id).where(*cond)
                      .order_by(User.created_at.desc()).offset((page - 1) * size).limit(size))
    items = [AdminUserBrief(id=u.id, email=u.email, status=u.status, role=u.role, created_at=u.created_at,
                            withdrawn_at=u.withdrawn_at, profile_count=n) for u, n in rows]
    return AdminUserPage(items=items, total=total, page=page, size=size)


@router.get("/users/{user_id}", response_model=AdminUserDetail)
def get_user(user_id: uuid.UUID, admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    u = db.get(User, user_id)
    if u is None:
        raise AppError(404, "USER_NOT_FOUND", "회원을 찾을 수 없어요.")
    profiles = db.scalars(select(Profile).where(Profile.user_id == u.id).order_by(Profile.created_at)).all()
    consents = db.scalars(select(Consent).where(Consent.user_id == u.id).order_by(Consent.agreed_at)).all()
    _audit(db, admin, "user.view", "user", u.id)  # 개인정보 열람 기록
    db.commit()
    return AdminUserDetail(
        id=u.id, email=u.email, status=u.status, role=u.role, created_at=u.created_at,
        withdrawn_at=u.withdrawn_at, profile_count=len(profiles),
        profiles=[AdminUserProfile(id=p.id, nickname=p.nickname, relation=p.relation, hour_unknown=p.hour_unknown,
                                   created_at=p.created_at) for p in profiles],
        consents=[{"kind": c.kind, "version": c.version, "agreed_at": c.agreed_at} for c in consents],
        counts={
            "compat": _count(db, CompatibilityReport, CompatibilityReport.user_id == u.id),
            "saved": _count(db, SavedItem, SavedItem.user_id == u.id),
            "inquiries": _count(db, Inquiry, Inquiry.user_id == u.id),
            "inquiries_open": _count(db, Inquiry, Inquiry.user_id == u.id, Inquiry.status == "open"),
        },
    )


@router.get("/stats", response_model=AdminStats)
def stats(admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    """운영자 웹 첫 화면의 이용 현황. 날짜는 한국 날짜 기준."""
    kst = timezone(timedelta(hours=9))
    today = datetime.now(kst).date()
    start = datetime.combine(today - timedelta(days=13), datetime.min.time(), kst)
    created = db.scalars(select(User.created_at).where(User.created_at >= start)).all()
    daily = {today - timedelta(days=i): 0 for i in range(13, -1, -1)}
    for t in created:
        if t.tzinfo is None:  # SQLite 는 시간대를 잃는다(UTC 로 저장됨)
            t = t.replace(tzinfo=timezone.utc)
        d = t.astimezone(kst).date()
        if d in daily:
            daily[d] += 1
    status_counts = dict(db.execute(select(Content.status, func.count()).group_by(Content.status)).all())
    return AdminStats(
        users={
            "active": _count(db, User, User.status == "active"),
            "withdrawn": _count(db, User, User.status == "withdrawn"),
            "admins": _count(db, User, User.role == "admin"),
            "new_today": daily[today],
            "new_7d": sum(n for d, n in daily.items() if d > today - timedelta(days=7)),
        },
        profiles=_count(db, Profile),
        compatibility=_count(db, CompatibilityReport),
        saved=_count(db, SavedItem),
        inquiries_open=_count(db, Inquiry, Inquiry.status == "open"),
        faqs_published=_count(db, Faq, Faq.published.is_(True)),
        contents={k: status_counts.get(k, 0) for k in ("draft", "reviewed", "published")},
        signups_daily=[{"date": d.isoformat(), "count": n} for d, n in daily.items()],
    )
