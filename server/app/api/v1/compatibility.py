from __future__ import annotations

import uuid

from fastapi import APIRouter, Depends, Response
from sqlalchemy import select
from sqlalchemy.orm import Session

from ...core.errors import AppError
from ...core.security import decrypt_birth
from ...db import get_db
from ...models import CompatibilityReport, Profile, User
from ...schemas import CompatibilityBrief, CompatibilityIn, CompatibilityOut
from ...services import billing, compatibility, fortune, saju
from ..deps import current_user
from .billing import person
from .profiles import _own

router = APIRouter(tags=["compatibility"])


def _natal(db: Session, p: Profile) -> dict:
    return saju.current(db, p, decrypt_birth(p.birth_enc, p.id)).result


def refresh(db: Session, row: CompatibilityReport, a: Profile, b: Profile) -> None:
    """지금 프로필(별칭·생년월일시)과 지금 규칙으로 다시 계산해, 바뀌었으면 저장한다."""
    r = compatibility.compute(a.nickname, _natal(db, a), b.nickname, _natal(db, b), row.relation_type)
    if row.result != r:
        row.result, row.score = r, r["score"]


def lock_for(db: Session, user: User, row: CompatibilityReport) -> dict | None:
    """궁합 자세히 보기가 잠겨 있으면 잠금 정보, 아니면 None. 점수·요약은 무료로 보여 준다."""
    if not billing.paywall_on(db, user):
        return None
    a, b = db.get(Profile, row.profile_id), db.get(Profile, row.partner_profile_id)
    scope = billing.pair_scope(person(a), person(b))
    if billing.is_unlocked(db, user, "compat", scope):
        return None
    label = f"{a.nickname}·{b.nickname} {billing.config(db)['items']['compat']['label']}"
    return billing.lock_info(db, user, "compat", label,
                             {"profile_id": str(a.id), "partner_profile_id": str(b.id)})


def out(row: CompatibilityReport, lock: dict | None = None) -> CompatibilityOut:
    r = row.result
    return CompatibilityOut(
        id=row.id, profile_id=row.profile_id, partner_profile_id=row.partner_profile_id,
        relation_type=row.relation_type, relation_label=r["relation_label"], score=row.score, grade=r["grade"],
        summary=r["summary"], people=r["people"], items=[] if lock else r["items"], notes=[] if lock else r["notes"],
        basis=r["basis"], disclaimer=fortune.DISCLAIMER, rules_version=r["rules_version"], updated_at=row.updated_at,
        lock=lock,
    )


def own_report(db: Session, user: User, report_id: uuid.UUID) -> CompatibilityReport:
    row = db.get(CompatibilityReport, report_id)
    if row is None or row.user_id != user.id:
        raise AppError(404, "COMPATIBILITY_NOT_FOUND", "궁합 결과를 찾을 수 없어요.")
    return row


@router.post("/compatibility", response_model=CompatibilityOut)
def create_compatibility(body: CompatibilityIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    """두 프로필의 궁합. 같은 두 사람·같은 관계 유형이면 기존 결과를 다시 계산해 돌려준다."""
    if body.profile_id == body.partner_profile_id:
        raise AppError(422, "SAME_PROFILE", "서로 다른 두 프로필을 골라 주세요.")
    a, b = _own(db, user, body.profile_id), _own(db, user, body.partner_profile_id)
    row = db.scalar(select(CompatibilityReport).where(
        CompatibilityReport.profile_id == a.id, CompatibilityReport.partner_profile_id == b.id,
        CompatibilityReport.relation_type == body.relation_type))
    if row is None:
        row = CompatibilityReport(user_id=user.id, profile_id=a.id, partner_profile_id=b.id,
                                  relation_type=body.relation_type, score=0, result={})
        db.add(row)
    refresh(db, row, a, b)
    db.commit()
    return out(row, lock_for(db, user, row))


@router.get("/compatibility", response_model=list[CompatibilityBrief])
def list_compatibility(user: User = Depends(current_user), db: Session = Depends(get_db)):
    """최근에 본 궁합 목록(최근 순)."""
    rows = db.scalars(select(CompatibilityReport).where(CompatibilityReport.user_id == user.id)
                      .order_by(CompatibilityReport.updated_at.desc())).all()
    names = {p.id: p.nickname for p in db.scalars(select(Profile).where(Profile.user_id == user.id))}
    return [CompatibilityBrief(
        id=r.id, profile_id=r.profile_id, partner_profile_id=r.partner_profile_id,
        nicknames=[names.get(r.profile_id, ""), names.get(r.partner_profile_id, "")],
        relation_type=r.relation_type, relation_label=compatibility.relation_label(r.relation_type),
        score=r.score, grade=r.result["grade"], updated_at=r.updated_at) for r in rows]


@router.get("/compatibility/{report_id}", response_model=CompatibilityOut)
def get_compatibility(report_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    row = own_report(db, user, report_id)
    refresh(db, row, db.get(Profile, row.profile_id), db.get(Profile, row.partner_profile_id))
    db.commit()
    return out(row, lock_for(db, user, row))


@router.delete("/compatibility/{report_id}", status_code=204)
def delete_compatibility(report_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    db.delete(own_report(db, user, report_id))
    db.commit()
    return Response(status_code=204)
