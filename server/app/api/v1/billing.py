"""포인트 결제·유료 풀이 열기 API, 운영자 매출·환불·설정 API.

계산·규칙은 services/billing.py. 유료 풀이 API(신년 깊게·토정비결·자세한 풀이·평생운세·궁합 자세히)는
target() 으로 잠금 범위를 만들고 billing.require() 로 막는다.
"""

from __future__ import annotations

import uuid
from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, Query
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ...core.errors import AppError
from ...core.security import decrypt_birth
from ...db import get_db
from ...models import PointLedger, Profile, Purchase, Unlock, User
from ...schemas import (
    AdminPurchase, AdminPurchasePage, AdminWallet, CatalogOut, GooglePurchaseIn, GrantIn, LedgerOut, PurchaseOut,
    RefundIn, RefundQuote, TestPurchaseIn, UnlockBrief, UnlockIn, UnlockOut, WalletOut,
)
from ...services import billing, fortune
from ..deps import admin_user, current_user
from .profiles import _own

router = APIRouter(tags=["billing"])
KST = timezone(timedelta(hours=9))


def person(p: Profile) -> str:
    return billing.person_scope(p, decrypt_birth(p.birth_enc, p.id))


def target(db: Session, item: str, p: Profile, partner: Profile | None = None, year: int | None = None,
           purpose: str | None = None) -> tuple[str, str]:
    """잠금 범위(scope)와 화면·기록에 쓸 이름(label)."""
    title = billing.config(db)["items"][item]["label"]
    if item == "taeil":
        from ...services import taeil

        pr = taeil.rules()["purposes"].get(purpose or "")
        if pr is None:
            raise AppError(422, "BAD_PURPOSE", "무엇을 위한 날인지 골라 주세요.")
        return f"{person(p)}|{purpose}", f"{p.nickname} · {title}({pr['label']})"
    if item in ("newyear", "tojeong"):
        y = year or fortune.today_kst().year
        return f"{person(p)}|{y}", f"{p.nickname} · {y}년 {title}"
    if item == "compat":
        if partner is None:
            raise AppError(422, "PARTNER_REQUIRED", "궁합은 두 사람을 골라 주세요.")
        return billing.pair_scope(person(p), person(partner)), f"{p.nickname}·{partner.nickname} {title}"
    return person(p), f"{p.nickname} · {title}"


def guard(db: Session, user: User, item: str, p: Profile, partner: Profile | None = None,
          year: int | None = None, purpose: str | None = None) -> None:
    if not billing.paywall_on(db, user):
        return
    scope, label = target(db, item, p, partner, year, purpose)
    t = {"profile_id": str(p.id)}
    if partner is not None:
        t["partner_profile_id"] = str(partner.id)
    if item in ("newyear", "tojeong"):
        t["year"] = year or fortune.today_kst().year
    if purpose is not None:
        t["purpose"] = purpose
    billing.require(db, user, item, scope, label, t)


def _total(db: Session, user: User) -> int:
    paid, bonus = billing.balance(db, user.id)
    return paid + bonus


def _history(db: Session, user_id: uuid.UUID, limit: int = 50) -> list[LedgerOut]:
    rows = db.scalars(select(PointLedger).where(PointLedger.user_id == user_id)
                      .order_by(PointLedger.created_at.desc(), PointLedger.id.desc()).limit(limit))
    return [LedgerOut(kind=r.kind, points=r.paid + r.bonus, memo=r.memo, created_at=r.created_at) for r in rows]


def _unlocks(db: Session, user_id: uuid.UUID) -> list[UnlockBrief]:
    rows = db.scalars(select(Unlock).where(Unlock.user_id == user_id).order_by(Unlock.created_at.desc()))
    return [UnlockBrief(item=r.item, label=r.label, price=r.price, created_at=r.created_at) for r in rows]


# ---------- 앱 ----------

@router.get("/billing/catalog", response_model=CatalogOut)
def catalog(user: User = Depends(current_user), db: Session = Depends(get_db)):
    c = billing.config(db)
    return CatalogOut(
        products=c["products"], items=[{"item": k} | v for k, v in c["items"].items()],
        paywall=billing.paywall_on(db, user), store="google" if billing.google_key_problem() is None else "none",
        can_test=user.role == "admin", account_tag=billing.account_tag(user), bonus=c["bonus"])


@router.get("/me/wallet", response_model=WalletOut)
def wallet(user: User = Depends(current_user), db: Session = Depends(get_db)):
    billing.ensure_welcome(db, user)
    paid, bonus = billing.balance(db, user.id)
    return WalletOut(balance=paid + bonus, paid=paid, bonus=bonus, history=_history(db, user.id),
                     unlocks=_unlocks(db, user.id))


@router.post("/me/unlocks", response_model=UnlockOut)
def unlock(body: UnlockIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    billing.ensure_welcome(db, user)
    if body.item == "tarot_deep":  # 켈틱 크로스: 프로필과 상관없이 그날 하루
        d = fortune.today_kst().isoformat()
        row = billing.unlock(db, user, body.item, d, f"{d} · {billing.config(db)['items'][body.item]['label']}")
        return UnlockOut(item=row.item, label=row.label, price=row.price, balance=_total(db, user))
    if body.profile_id is None:
        raise AppError(422, "PROFILE_REQUIRED", "프로필을 골라 주세요.")
    p = _own(db, user, body.profile_id)
    partner = _own(db, user, body.partner_profile_id) if body.partner_profile_id else None
    if partner is not None and partner.id == p.id:
        raise AppError(422, "SAME_PROFILE", "서로 다른 두 프로필을 골라 주세요.")
    scope, label = target(db, body.item, p, partner, body.year, body.purpose)
    row = billing.unlock(db, user, body.item, scope, label)
    return UnlockOut(item=row.item, label=row.label, price=row.price, balance=_total(db, user))


def _purchase_out(db: Session, user: User, row: Purchase) -> PurchaseOut:
    return PurchaseOut(id=row.id, product_id=row.product_id, points=row.points, store=row.store, status=row.status,
                       balance=_total(db, user))


@router.post("/billing/google", response_model=PurchaseOut)
def google_purchase(body: GooglePurchaseIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    """앱이 구글 결제를 마치면 결제 토큰을 보낸다. 서버가 구글에 확인하고 포인트를 넣는다(같은 토큰은 한 번만)."""
    return _purchase_out(db, user, billing.verify_google(db, user, body.product_id, body.purchase_token))


@router.post("/billing/test-purchase", response_model=PurchaseOut)
def test_purchase(body: TestPurchaseIn, user: User = Depends(admin_user), db: Session = Depends(get_db)):
    """운영자 시험 충전. 돈이 오가지 않고 매출에도 잡히지 않는다."""
    row = billing.credit(db, user, "test", body.product_id, f"test-{uuid.uuid4()}", None)
    return _purchase_out(db, user, row)


# ---------- 운영자 ----------

def _admin_purchase(r: Purchase, email: str | None) -> AdminPurchase:
    return AdminPurchase(id=r.id, user_id=r.user_id, email=email, store=r.store, product_id=r.product_id,
                         order_id=r.order_id, points=r.points, price_krw=r.price_krw, status=r.status,
                         refund_reason=r.refund_reason, refunded_at=r.refunded_at, refund_krw=r.refund_krw,
                         refund_points=r.refund_points, created_at=r.created_at)


def _audit(db: Session, admin: User, action: str, target_type: str, target_id) -> None:
    from .admin import _audit as audit
    audit(db, admin, action, target_type, target_id)


@router.get("/admin/billing/summary")
def admin_summary(days: int = Query(30, ge=1, le=366), admin: User = Depends(admin_user),
                  db: Session = Depends(get_db)):
    """매출(시험 결제 제외). 날짜는 한국 날짜. 환불은 결제한 날이 아니라 환불한 날에 뺀다."""
    today = datetime.now(KST).date()
    start = datetime.combine(today - timedelta(days=days - 1), datetime.min.time(), KST)
    daily = {today - timedelta(days=i): {"count": 0, "amount": 0, "refund_count": 0, "refund_amount": 0}
             for i in range(days - 1, -1, -1)}

    def day(t: datetime):
        return (t if t.tzinfo else t.replace(tzinfo=timezone.utc)).astimezone(KST).date()

    for r in db.scalars(select(Purchase).where(Purchase.store == "google", Purchase.created_at >= start)):
        if (d := day(r.created_at)) in daily:
            daily[d]["count"] += 1
            daily[d]["amount"] += r.price_krw
    for r in db.scalars(select(Purchase).where(Purchase.store == "google", Purchase.refunded_at >= start)):
        if (d := day(r.refunded_at)) in daily:
            daily[d]["refund_count"] += 1
            daily[d]["refund_amount"] += billing.refunded_krw(r)
    rows = [{"date": d.isoformat(), **v, "net": v["amount"] - v["refund_amount"]} for d, v in daily.items()]
    month = [r for r in rows if r["date"][:7] == today.isoformat()[:7]]
    spend = dict(db.execute(select(Unlock.item, func.count()).where(Unlock.created_at >= start)
                            .group_by(Unlock.item)).all())
    all_gross = db.scalar(select(func.coalesce(func.sum(Purchase.price_krw), 0)).where(Purchase.store == "google"))
    all_refund = sum(billing.refunded_krw(r) for r in db.scalars(
        select(Purchase).where(Purchase.store == "google", Purchase.status == "refunded")))
    return {
        "today": rows[-1],
        "month": {"amount": sum(r["amount"] for r in month), "refund_amount": sum(r["refund_amount"] for r in month),
                  "net": sum(r["net"] for r in month), "count": sum(r["count"] for r in month)},
        "all_time": {"gross": int(all_gross or 0), "refunded": int(all_refund or 0),
                     "net": int((all_gross or 0) - (all_refund or 0))},
        "unlocks": {k: spend.get(k, 0) for k in billing.ITEMS},
        "daily": rows,
        "store_ready": billing.google_key_problem() is None,
        "store_problem": billing.google_key_problem(),
        "note": "구글 수수료(보통 15%, 일부 30%)와 부가세를 빼기 전 금액이에요.",
    }


@router.get("/admin/billing/purchases", response_model=AdminPurchasePage)
def admin_purchases(
    q: str | None = Query(None, description="이메일 또는 주문번호에 들어간 글자"),
    status: str | None = Query(None, description="paid | refunded"),
    store: str | None = Query(None, description="google | test"),
    page: int = Query(1, ge=1), size: int = Query(50, ge=1, le=200),
    admin: User = Depends(admin_user), db: Session = Depends(get_db),
):
    base = select(Purchase, User.email).outerjoin(User, User.id == Purchase.user_id)
    cond = []
    if q:
        like = f"%{q.strip().lower()}%"
        cond.append(User.email.like(like) | Purchase.order_id.like(f"%{q.strip()}%"))
    if status:
        cond.append(Purchase.status == status)
    if store:
        cond.append(Purchase.store == store)
    total = db.scalar(select(func.count()).select_from(base.where(*cond).subquery())) or 0
    rows = db.execute(base.where(*cond).order_by(Purchase.created_at.desc()).offset((page - 1) * size).limit(size))
    return AdminPurchasePage(items=[_admin_purchase(r, e) for r, e in rows], total=total, page=page, size=size)


@router.get("/admin/billing/purchases/{purchase_id}/refund-quote", response_model=RefundQuote)
def admin_refund_quote(purchase_id: uuid.UUID, admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    """부분 환불 제안값(환불 정책 3-2). 무료 포인트부터, 유료는 먼저 충전한 것부터 쓴 것으로 본다."""
    row = db.get(Purchase, purchase_id)
    if row is None:
        raise AppError(404, "PURCHASE_NOT_FOUND", "결제를 찾을 수 없어요.")
    krw, left = billing.refund_quote(db, row)
    return RefundQuote(price_krw=row.price_krw, points=row.points, left_points=left, refund_krw=krw)


@router.post("/admin/billing/purchases/{purchase_id}/refund", response_model=AdminPurchase)
def admin_refund(purchase_id: uuid.UUID, body: RefundIn, admin: User = Depends(admin_user),
                 db: Session = Depends(get_db)):
    """환불 표시하고 포인트를 뺀다. 실제 돈은 구글 플레이 콘솔 > 주문 관리에서 돌려준다."""
    row = db.get(Purchase, purchase_id)
    if row is None:
        raise AppError(404, "PURCHASE_NOT_FOUND", "결제를 찾을 수 없어요.")
    _audit(db, admin, "purchase.refund", "purchase", row.id)
    billing.refund(db, row, body.reason, krw=body.refund_krw, points=body.refund_points)
    u = db.get(User, row.user_id) if row.user_id else None
    return _admin_purchase(row, u.email if u else None)


@router.post("/admin/billing/sync-voided")
def admin_sync_voided(admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    """구글에서 환불·취소된 결제(최근 30일)를 가져와 포인트를 뺀다."""
    n = billing.sync_voided(db)
    _audit(db, admin, "purchase.sync_voided", "purchase", n)
    db.commit()
    return {"refunded": n}


@router.get("/admin/billing/settings")
def admin_settings(admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    return billing.config(db)


@router.put("/admin/billing/settings")
def admin_put_settings(body: dict, admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    """바꿀 칸만 보낸다. 예: {"items": {"tojeong": 40}, "bonus": {"welcome": 20}, "paywall": "on"}"""
    c = billing.save_config(db, admin, body)
    _audit(db, admin, "billing.settings", "setting", "billing")
    db.commit()
    return c


@router.get("/admin/users/{user_id}/points", response_model=AdminWallet)
def admin_user_points(user_id: uuid.UUID, admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    u = db.get(User, user_id)
    if u is None:
        raise AppError(404, "USER_NOT_FOUND", "회원을 찾을 수 없어요.")
    paid, bonus = billing.balance(db, u.id)
    rows = db.scalars(select(Purchase).where(Purchase.user_id == u.id).order_by(Purchase.created_at.desc()))
    return AdminWallet(balance=paid + bonus, paid=paid, bonus=bonus, history=_history(db, u.id, 100),
                       unlocks=_unlocks(db, u.id), purchases=[_admin_purchase(r, u.email) for r in rows])


@router.post("/admin/users/{user_id}/points", response_model=AdminWallet)
def admin_grant(user_id: uuid.UUID, body: GrantIn, admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    """보상·사과 포인트 지급(빼려면 마이너스). 공짜 포인트로 넣는다."""
    u = db.get(User, user_id)
    if u is None:
        raise AppError(404, "USER_NOT_FOUND", "회원을 찾을 수 없어요.")
    billing.add(db, u.id, "admin", bonus=body.amount, memo=body.memo)
    _audit(db, admin, "points.grant", "user", u.id)
    db.commit()
    return admin_user_points(user_id, admin, db)
