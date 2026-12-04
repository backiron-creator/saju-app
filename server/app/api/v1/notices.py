from __future__ import annotations

from fastapi import APIRouter, Depends, Query
from sqlalchemy import select
from sqlalchemy.orm import Session

from ...db import get_db
from ...models import Notice
from ...schemas import NoticeOut

router = APIRouter(tags=["notices"])


@router.get("/notices", response_model=list[NoticeOut])
def list_notices(limit: int = Query(20, ge=1, le=100), db: Session = Depends(get_db)):
    rows = db.scalars(select(Notice).where(Notice.published.is_(True))
                      .order_by(Notice.pinned.desc(), Notice.created_at.desc(), Notice.id.desc()).limit(limit))
    return [NoticeOut(id=n.id, title=n.title, body=n.body, pinned=n.pinned, created_at=n.created_at) for n in rows]
