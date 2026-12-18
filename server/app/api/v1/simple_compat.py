"""가볍게 보는 궁합(띠·별자리·혈액형) API. 사주 없이 두 값만 고르면 되니 로그인 없이 볼 수 있다."""

from __future__ import annotations

from typing import Literal

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session

from ...db import get_db
from ...services import fortune, simple_compat

router = APIRouter(tags=["simple-compat"])


@router.get("/simple-compat/options")
def options():
    return {k: v for k, v in simple_compat.KINDS.items()}


@router.get("/simple-compat")
def get_simple_compat(kind: Literal["tti", "star", "blood"], a: int = Query(ge=0), b: int = Query(ge=0),
                      db: Session = Depends(get_db)):
    try:
        r = simple_compat.compute(kind, a, b)
    except ValueError as e:
        raise HTTPException(422, str(e)) from e
    lo, hi = sorted((a, b))
    r["text"] = fortune.pick_one(db, r["key"], f"simple|{kind}|{lo}|{hi}")
    return r
