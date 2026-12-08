"""고객지원: 자주 묻는 질문(누구나), 1:1 문의(로그인한 사용자). 설계서 '고객지원'."""

from __future__ import annotations

from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, Response
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ...core.errors import AppError
from ...db import get_db
from ...models import Faq, Inquiry, User
from ...schemas import FaqOut, InquiryIn, InquiryOut
from ..deps import current_user

router = APIRouter(tags=["support"])

DAILY_INQUIRY_LIMIT = 10  # 하루(24시간)에 남길 수 있는 문의 수


def inquiry_out(i: Inquiry) -> dict:
    return dict(id=i.id, category=i.category, title=i.title, body=i.body, status=i.status, answer=i.answer,
                answered_at=i.answered_at, created_at=i.created_at)


@router.get("/faqs", response_model=list[FaqOut])
def list_faqs(db: Session = Depends(get_db)):
    """공개 중인 FAQ (로그인 불필요). 정렬 번호 → 등록 순."""
    rows = db.scalars(select(Faq).where(Faq.published.is_(True)).order_by(Faq.sort_order, Faq.id))
    return [FaqOut(id=f.id, category=f.category, question=f.question, answer=f.answer) for f in rows]


@router.post("/inquiries", response_model=InquiryOut, status_code=201)
def create_inquiry(body: InquiryIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    since = datetime.now(timezone.utc) - timedelta(days=1)
    recent = db.scalar(select(func.count()).select_from(Inquiry)
                       .where(Inquiry.user_id == user.id, Inquiry.created_at >= since))
    if recent >= DAILY_INQUIRY_LIMIT:
        raise AppError(429, "INQUIRY_LIMIT", "문의는 하루에 10건까지 남길 수 있어요. 내일 다시 남겨 주세요.")
    i = Inquiry(user_id=user.id, category=body.category, title=body.title.strip(), body=body.body.strip())
    db.add(i)
    db.commit()
    return InquiryOut(**inquiry_out(i))


@router.get("/inquiries", response_model=list[InquiryOut])
def list_inquiries(user: User = Depends(current_user), db: Session = Depends(get_db)):
    rows = db.scalars(select(Inquiry).where(Inquiry.user_id == user.id)
                      .order_by(Inquiry.created_at.desc(), Inquiry.id.desc()))
    return [InquiryOut(**inquiry_out(i)) for i in rows]


def _own(db: Session, user: User, inquiry_id: int) -> Inquiry:
    i = db.get(Inquiry, inquiry_id)
    if i is None or i.user_id != user.id:
        raise AppError(404, "INQUIRY_NOT_FOUND", "문의를 찾을 수 없어요.")
    return i


@router.get("/inquiries/{inquiry_id}", response_model=InquiryOut)
def get_inquiry(inquiry_id: int, user: User = Depends(current_user), db: Session = Depends(get_db)):
    return InquiryOut(**inquiry_out(_own(db, user, inquiry_id)))


@router.delete("/inquiries/{inquiry_id}", status_code=204)
def delete_inquiry(inquiry_id: int, user: User = Depends(current_user), db: Session = Depends(get_db)):
    db.delete(_own(db, user, inquiry_id))
    db.commit()
    return Response(status_code=204)
