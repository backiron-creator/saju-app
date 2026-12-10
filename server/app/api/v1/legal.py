"""약관·개인정보 처리방침·환불 정책 등. 누구나 볼 수 있다(가입 전 화면, 플레이 스토어 링크)."""

from __future__ import annotations

from fastapi import APIRouter, Depends
from fastapi.responses import HTMLResponse
from sqlalchemy.orm import Session

from ...db import get_db
from ...models import User
from ...services import legal
from ..deps import admin_user

router = APIRouter(tags=["legal"])
web = APIRouter(include_in_schema=False)


@router.get("/legal")
def legal_index(db: Session = Depends(get_db)):
    """문서 목록과 사업자 정보(앱 설정 화면·고객센터에서 씀)."""
    return {"docs": [{"kind": k, "title": t} for k, (t, _) in legal.DOCS.items()], "business": legal.business(db)}


@router.get("/legal/{kind}")
def legal_doc(kind: str, db: Session = Depends(get_db)):
    return legal.document(db, kind)


@router.get("/admin/legal/business")
def admin_business(admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    return {"fields": legal.FIELDS, "values": legal.business(db), "missing": legal.missing_fields(db)}


@router.put("/admin/legal/business")
def admin_put_business(body: dict, admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    from .admin import _audit

    legal.save_business(db, admin, body)
    _audit(db, admin, "legal.business", "setting", "business")
    db.commit()
    return {"fields": legal.FIELDS, "values": legal.business(db), "missing": legal.missing_fields(db)}


@web.get("/legal/{slug}", response_class=HTMLResponse)
def legal_page(slug: str, db: Session = Depends(get_db)):
    """누리집 주소. 예: /legal/privacy, /legal/delete-account (플레이 콘솔에 적는 주소)."""
    return HTMLResponse(legal.page(db, slug.replace("-", "_")), headers={"Cache-Control": "max-age=300"})
