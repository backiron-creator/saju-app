"""유료화: 포인트 잔액, 유료 풀이 열기, 결제 확인(구글 플레이), 환불.

- 포인트는 point_ledger 에 들고 난 것을 쌓고 합계로 잔액을 구한다. 결제로 산 포인트(paid)와 공짜 포인트(bonus)를
  나눠 두고, 쓸 때는 공짜 포인트부터 쓴다(환불 때 산 포인트만 되돌리기 쉽게).
- 가격·공짜 포인트·유료 잠금(paywall)은 rules/billing.json 이 기본값이고, 운영자 웹에서 바꾼 값(app_settings.billing)이 이긴다.
- paywall: off(모두 무료, 지금 기본) | admin(운영자 계정만 잠금이 보여 시험) | on(모두 잠금)
- 구글 결제 확인: 서비스 계정 키(infra/google-play-key.json)로 Google Play Developer API 를 부른다.
  키가 없으면 구글 결제는 받지 않고, 운영자만 시험 결제(store=test, 돈이 오가지 않음)를 쓸 수 있다.
"""

from __future__ import annotations

import copy
import json
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from datetime import datetime, timezone
from functools import lru_cache
from pathlib import Path

import jwt
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from ..core.config import get_settings
from ..core.errors import AppError
from ..core.security import input_hash
from ..models import AppSetting, PointLedger, Profile, Purchase, Unlock, User

RULES = Path(__file__).resolve().parent.parent / "rules" / "billing.json"
ITEMS = ("newyear", "tojeong", "reading", "lifetime", "compat", "taeil", "tarot_deep")
PAYWALL = ("off", "admin", "on")


@lru_cache
def defaults() -> dict:
    return json.loads(RULES.read_text(encoding="utf-8"))


def config(db: Session) -> dict:
    """지금 쓰는 가격표. 운영자가 바꾼 값(products 의 points·price_krw, items 의 price, bonus, paywall)을 덮어쓴다."""
    c = copy.deepcopy(defaults())
    c.pop("_doc", None)
    row = db.get(AppSetting, "billing")
    o = row.value if row else {}
    for p in c["products"]:
        p.update({k: v for k, v in (o.get("products", {}).get(p["id"]) or {}).items() if k in ("points", "price_krw")})
    for k, it in c["items"].items():
        if (o.get("items") or {}).get(k) is not None:
            it["price"] = o["items"][k]
    c["bonus"].update({k: v for k, v in (o.get("bonus") or {}).items() if k in c["bonus"]})
    if o.get("paywall") in PAYWALL:
        c["paywall"] = o["paywall"]
    return c


def save_config(db: Session, admin: User, body: dict) -> dict:
    """운영자 웹의 결제 설정 저장. 정해진 칸만 받고, 숫자는 0 이상인지 본다."""
    cur = config(db)
    o: dict = {"products": {}, "items": {}, "bonus": {}}
    ids = {p["id"] for p in cur["products"]}
    for pid, v in (body.get("products") or {}).items():
        if pid not in ids:
            raise AppError(422, "UNKNOWN_PRODUCT", f"없는 상품이에요: {pid}")
        o["products"][pid] = {k: _count(v[k], k) for k in ("points", "price_krw") if k in v}
    for k, v in (body.get("items") or {}).items():
        if k not in ITEMS:
            raise AppError(422, "UNKNOWN_ITEM", f"없는 항목이에요: {k}")
        o["items"][k] = _count(v, k)
    for k, v in (body.get("bonus") or {}).items():
        if k not in cur["bonus"]:
            raise AppError(422, "UNKNOWN_BONUS", f"없는 칸이에요: {k}")
        o["bonus"][k] = _count(v, k)
    if body.get("paywall") is not None:
        if body["paywall"] not in PAYWALL:
            raise AppError(422, "BAD_PAYWALL", "유료 잠금은 off, admin, on 중 하나예요.")
        o["paywall"] = body["paywall"]
    row = db.get(AppSetting, "billing")
    if row is None:
        db.add(AppSetting(key="billing", value=o, updated_by=admin.id))
    else:
        merged = copy.deepcopy(row.value)
        for k in ("products", "items", "bonus"):
            merged.setdefault(k, {})
            for kk, vv in o[k].items():
                merged[k][kk] = (merged[k].get(kk) or {}) | vv if isinstance(vv, dict) else vv
        if "paywall" in o:
            merged["paywall"] = o["paywall"]
        row.value, row.updated_by = merged, admin.id
    db.flush()
    return config(db)


def _count(v, name: str) -> int:
    if not isinstance(v, int) or isinstance(v, bool) or v < 0 or v > 10_000_000:
        raise AppError(422, "BAD_NUMBER", f"{name} 은 0 이상의 정수여야 해요.")
    return v


def paywall_on(db: Session, user: User) -> bool:
    mode = config(db)["paywall"]
    return mode == "on" or (mode == "admin" and user.role == "admin")


# ---------- 잔액 ----------

def balance(db: Session, user_id: uuid.UUID) -> tuple[int, int]:
    paid, bonus = db.execute(select(func.coalesce(func.sum(PointLedger.paid), 0),
                                    func.coalesce(func.sum(PointLedger.bonus), 0))
                             .where(PointLedger.user_id == user_id)).one()
    return int(paid), int(bonus)


def add(db: Session, user_id: uuid.UUID, kind: str, *, paid: int = 0, bonus: int = 0, memo: str = "",
        ref: str | None = None) -> PointLedger:
    row = PointLedger(user_id=user_id, kind=kind, paid=paid, bonus=bonus, memo=memo, ref=ref)
    db.add(row)
    return row


def ensure_welcome(db: Session, user: User) -> None:
    """가입 축하 포인트. 이미 가입한 사람도 처음 지갑을 열 때 한 번 받는다."""
    n = config(db)["bonus"]["welcome"]
    if n <= 0:
        return
    if db.scalar(select(PointLedger.id).where(PointLedger.user_id == user.id, PointLedger.kind == "welcome")
                 .limit(1)) is None:
        add(db, user.id, "welcome", bonus=n, memo="가입 축하 포인트")
        db.commit()


def attendance_reward(db: Session, user: User, streak: int, streak_rule: bool = True) -> int:
    """출석 보상. 하루 1P, 연속 N일마다 더(오운완 이벤트 중이면 streak_rule=False, 이벤트 보상표가 대신). 받은 포인트 수."""
    b = config(db)["bonus"]
    got = 0
    if b["attendance"] > 0:
        add(db, user.id, "attendance", bonus=b["attendance"], memo="출석 포인트")
        got += b["attendance"]
    if streak_rule and b["streak_every"] > 0 and b["streak_bonus"] > 0 and streak > 0 and streak % b["streak_every"] == 0:
        add(db, user.id, "streak", bonus=b["streak_bonus"], memo=f"{streak}일 연속 출석 포인트")
        got += b["streak_bonus"]
    return got


# ---------- 유료 풀이 열기 ----------

def person_scope(p: Profile, birth: dict) -> str:
    """생년월일시·양음력·성별로 만든 비밀 해시. 같은 사람이면 같은 값(서버 비밀키로 HMAC 이라 역산 불가)."""
    return input_hash({"unlock": birth, "calendar": p.calendar_type, "leap": p.is_leap_month,
                       "gender": p.gender})[:40]


def pair_scope(a: str, b: str) -> str:
    return "|".join(sorted((a, b)))


def is_unlocked(db: Session, user: User, item: str, scope: str) -> bool:
    return db.scalar(select(Unlock.id).where(Unlock.user_id == user.id, Unlock.item == item,
                                             Unlock.scope == scope)) is not None


def lock_info(db: Session, user: User, item: str, label: str, target: dict | None = None) -> dict:
    """앱이 잠금 카드를 그리고, 그대로 POST /me/unlocks 에 돌려보낼 값(target: profile_id·partner_profile_id·year)."""
    c = config(db)
    it = c["items"][item]
    paid, bonus = balance(db, user.id)
    return {"item": item, "title": it["label"], "label": label, "price": it["price"], "per": it["per"],
            "balance": paid + bonus, "target": {"item": item, **(target or {})}}


def require(db: Session, user: User, item: str, scope: str, label: str, target: dict | None = None) -> None:
    """잠겨 있으면 402 LOCKED(항목·가격·잔액을 함께). 잠금이 꺼져 있거나 이미 열었으면 그냥 지나간다."""
    if not paywall_on(db, user) or is_unlocked(db, user, item, scope):
        return
    ensure_welcome(db, user)
    info = lock_info(db, user, item, label, target)
    raise AppError(402, "LOCKED", f"{info['title']}는 {info['price']}포인트로 열 수 있어요.", extra={"lock": info})


def unlock(db: Session, user: User, item: str, scope: str, label: str) -> Unlock:
    """포인트를 써서 연다. 이미 열었으면 그대로 돌려준다(두 번 빼지 않음)."""
    # 같은 사람의 동시 요청이 둘 다 잔액 확인을 통과하지 않도록 사용자 줄을 잠근다(PostgreSQL)
    db.execute(select(User.id).where(User.id == user.id).with_for_update())
    row = db.scalar(select(Unlock).where(Unlock.user_id == user.id, Unlock.item == item, Unlock.scope == scope))
    if row is not None:
        return row
    price = config(db)["items"][item]["price"]
    paid, bonus = balance(db, user.id)
    if paid + bonus < price:
        info = lock_info(db, user, item, label)
        raise AppError(402, "NOT_ENOUGH_POINTS",
                       f"포인트가 {price - paid - bonus}P 모자라요. 충전하고 다시 열어 주세요.", extra={"lock": info})
    use_bonus = min(max(bonus, 0), price)
    row = Unlock(user_id=user.id, item=item, scope=scope, label=label[:200], price=price)
    db.add(row)
    try:
        db.flush()
    except IntegrityError:  # 동시에 두 번 눌린 경우
        db.rollback()
        return db.scalar(select(Unlock).where(Unlock.user_id == user.id, Unlock.item == item, Unlock.scope == scope))
    if price:
        add(db, user.id, "spend", paid=-(price - use_bonus), bonus=-use_bonus, memo=label[:200], ref=f"unlock:{row.id}")
    db.commit()
    return row


def spend(db: Session, user: User, price: int, kind: str, memo: str, ref: str | None = None) -> PointLedger | None:
    """쓰고 마는 포인트(예: AI 상담 질문 하나). 공짜 포인트부터 쓴다. 모자라면 402 NOT_ENOUGH_POINTS.
    돌려줄 때는 give_back(돌려받은 기록 줄)을 쓴다."""
    if price <= 0:
        return None
    db.execute(select(User.id).where(User.id == user.id).with_for_update())
    paid, bonus = balance(db, user.id)
    if paid + bonus < price:
        raise AppError(402, "NOT_ENOUGH_POINTS", f"포인트가 {price - paid - bonus}P 모자라요. 충전하고 다시 물어봐 주세요.",
                       extra={"need": price, "balance": paid + bonus})
    use_bonus = min(max(bonus, 0), price)
    row = add(db, user.id, kind, paid=-(price - use_bonus), bonus=-use_bonus, memo=memo[:200], ref=ref)
    db.commit()
    return row


def give_back(db: Session, row: PointLedger | None, memo: str) -> None:
    """spend 로 쓴 포인트를 그대로(산 포인트·공짜 포인트 나눠서) 돌려준다."""
    if row is None:
        return
    add(db, row.user_id, "ai_refund", paid=-row.paid, bonus=-row.bonus, memo=memo[:200], ref=row.ref)
    db.commit()


# ---------- 결제 ----------

def product(db: Session, product_id: str) -> dict:
    for p in config(db)["products"]:
        if p["id"] == product_id:
            return p
    raise AppError(422, "UNKNOWN_PRODUCT", "없는 상품이에요.")


def credit(db: Session, user: User, store: str, product_id: str, token: str, order_id: str | None) -> Purchase:
    """결제 한 건을 기록하고 포인트를 넣는다. 같은 결제 토큰이면 다시 넣지 않는다."""
    prod = product(db, product_id)
    old = db.scalar(select(Purchase).where(Purchase.purchase_token == token))
    if old is not None:
        if old.user_id != user.id:
            raise AppError(409, "PURCHASE_USED", "이미 다른 계정에서 쓴 결제예요. 고객센터로 문의해 주세요.")
        return old
    row = Purchase(user_id=user.id, store=store, product_id=product_id, purchase_token=token, order_id=order_id,
                   points=prod["points"], price_krw=prod["price_krw"] if store == "google" else 0)
    db.add(row)
    try:
        db.flush()
    except IntegrityError:
        db.rollback()
        return credit(db, user, store, product_id, token, order_id)
    add(db, user.id, "purchase", paid=prod["points"], memo=f"{prod['label']} 충전" + (" (시험)" if store == "test" else ""),
        ref=f"purchase:{row.id}")
    db.commit()
    return row


def refund_quote(db: Session, row: Purchase) -> tuple[int, int]:
    """환불 정책 3-2 에 따른 (돌려줄 금액, 회수할 포인트) 제안값.

    무료 포인트부터 쓰고, 유료 포인트는 먼저 충전한 것부터 쓴 것으로 본다. 그래서 이 결제의 남은 포인트는
    "지금 유료 잔액 - 이 결제보다 나중에 충전해 아직 환불하지 않은 포인트"(0 ~ 이 결제 포인트 사이)다.
    금액 = 결제 금액 × 남은 포인트 / 받은 포인트 (원 단위 아래 버림).
    """
    if row.user_id is None or row.points <= 0:
        return row.price_krw, row.points
    paid, _ = balance(db, row.user_id)
    later = db.scalar(select(func.coalesce(func.sum(Purchase.points), 0)).where(
        Purchase.user_id == row.user_id, Purchase.status == "paid", Purchase.id != row.id,
        Purchase.created_at > row.created_at)) or 0
    left = max(0, min(row.points, paid - int(later)))
    return row.price_krw * left // row.points, left


def refund(db: Session, row: Purchase, reason: str, *, krw: int | None = None, points: int | None = None) -> Purchase:
    """환불 표시하고 포인트를 뺀다. 돈은 구글 콘솔에서 돌려준다.

    krw·points 를 주지 않으면 전액(구글이 환불·취소한 결제 등). 부분 환불은 refund_quote 값을 운영자가 확인해 넘긴다.
    전액 환불인데 이미 쓴 포인트가 있으면 잔액이 마이너스가 될 수 있다.
    """
    if row.status == "refunded":
        return row
    krw = row.price_krw if krw is None else max(0, min(krw, row.price_krw))
    points = row.points if points is None else max(0, min(points, row.points))
    row.status, row.refunded_at, row.refund_reason = "refunded", datetime.now(timezone.utc), reason[:200]
    row.refund_krw, row.refund_points = krw, points
    if row.user_id is not None and points:
        add(db, row.user_id, "refund", paid=-points, memo=f"환불: {reason}"[:200], ref=f"purchase:{row.id}")
    db.commit()
    return row


def refunded_krw(row: Purchase) -> int:
    """실제로 돌려준 금액(예전 기록은 전액)."""
    return row.price_krw if row.refund_krw is None else row.refund_krw


# ---------- 구글 플레이 ----------

SCOPE = "https://www.googleapis.com/auth/androidpublisher"
API = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications"


def google_key_problem(path: str | None = None) -> str | None:
    p = Path(path or get_settings().google_play_key_path)
    try:
        if not p.exists() or p.is_dir() or p.stat().st_size == 0:
            return "구글 플레이 키 파일이 없어요(infra/google-play-key.json)."
        key = json.loads(p.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return "구글 플레이 키 파일을 읽지 못했어요(올바른 JSON 인지 확인)."
    if key.get("type") != "service_account" or not key.get("private_key"):
        return "서비스 계정 키가 아니에요(\"type\": \"service_account\" 가 있는 파일이어야 해요)."
    return None


class GooglePlay:
    def __init__(self, key: dict, package: str):
        self.key, self.package = key, package
        self._token: str | None = None
        self._exp = 0.0

    def _access_token(self) -> str:
        if self._token and time.time() < self._exp - 60:
            return self._token
        now = int(time.time())
        aud = self.key.get("token_uri", "https://oauth2.googleapis.com/token")
        assertion = jwt.encode({"iss": self.key["client_email"], "scope": SCOPE, "aud": aud, "iat": now,
                                "exp": now + 3600}, self.key["private_key"], algorithm="RS256")
        body = urllib.parse.urlencode({"grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
                                       "assertion": assertion}).encode()
        req = urllib.request.Request(aud, data=body, headers={"Content-Type": "application/x-www-form-urlencoded"})
        with urllib.request.urlopen(req, timeout=15) as r:
            data = json.load(r)
        self._token, self._exp = data["access_token"], now + int(data.get("expires_in", 3600))
        return self._token

    def _call(self, method: str, path: str, query: dict | None = None) -> dict:
        url = f"{API}/{self.package}/{path}" + (f"?{urllib.parse.urlencode(query)}" if query else "")
        req = urllib.request.Request(url, method=method, data=b"" if method == "POST" else None,
                                     headers={"Authorization": f"Bearer {self._access_token()}"})
        with urllib.request.urlopen(req, timeout=15) as r:
            raw = r.read()
        return json.loads(raw) if raw else {}

    def get_product(self, product_id: str, token: str) -> dict:
        q = urllib.parse.quote
        return self._call("GET", f"purchases/products/{q(product_id, safe='')}/tokens/{q(token, safe='')}")

    def acknowledge(self, product_id: str, token: str) -> None:
        q = urllib.parse.quote
        self._call("POST", f"purchases/products/{q(product_id, safe='')}/tokens/{q(token, safe='')}:acknowledge")

    def voided(self, start_ms: int) -> list[dict]:
        out, page = [], None
        while True:
            q = {"startTime": start_ms, "maxResults": 1000} | ({"token": page} if page else {})
            data = self._call("GET", "purchases/voidedpurchases", q)
            out += data.get("voidedPurchases", [])
            page = (data.get("tokenPagination") or {}).get("nextPageToken")
            if not page:
                return out


def google() -> GooglePlay | None:
    s = get_settings()
    if google_key_problem() is not None:
        return None
    return GooglePlay(json.loads(Path(s.google_play_key_path).read_text(encoding="utf-8")), s.android_package)


def account_tag(user: User) -> str:
    """앱이 결제 때 구글에 넘기는 계정 표시(obfuscatedAccountId). 이메일 대신 계정 번호의 해시."""
    return input_hash({"play_account": str(user.id)})[:64]


def verify_google(db: Session, user: User, product_id: str, token: str, play: GooglePlay | None = None) -> Purchase:
    product(db, product_id)
    old = db.scalar(select(Purchase).where(Purchase.purchase_token == token))
    if old is not None and old.user_id == user.id:
        return old  # 앱이 다시 보내도(재시작 뒤 미완료 결제 등) 한 번만
    play = play or google()
    if play is None:
        raise AppError(503, "STORE_NOT_READY", "아직 결제를 받을 준비가 안 됐어요. 잠시 후 다시 시도해 주세요.")
    try:
        g = play.get_product(product_id, token)
    except urllib.error.HTTPError as e:
        if e.code in (400, 404, 410):
            raise AppError(422, "PURCHASE_INVALID", "확인되지 않는 결제예요.") from e
        raise AppError(502, "STORE_ERROR", "구글 결제 확인이 잠시 안 돼요. 잠시 후 앱을 다시 열면 자동으로 다시 확인해요.") from e
    except OSError as e:
        raise AppError(502, "STORE_ERROR", "구글 결제 확인이 잠시 안 돼요. 잠시 후 앱을 다시 열면 자동으로 다시 확인해요.") from e
    if g.get("purchaseState") != 0:
        raise AppError(409, "PURCHASE_NOT_DONE", "결제가 아직 끝나지 않았거나 취소된 결제예요.")
    tag = g.get("obfuscatedExternalAccountId")
    if tag and tag != account_tag(user):
        raise AppError(409, "PURCHASE_USED", "다른 계정에서 한 결제예요. 고객센터로 문의해 주세요.")
    store = "test" if g.get("purchaseType") == 0 else "google"  # 0 = 라이선스 테스터의 시험 결제(돈 안 나감)
    row = credit(db, user, store, product_id, token, g.get("orderId"))
    if g.get("acknowledgementState") == 0:
        try:
            play.acknowledge(product_id, token)  # 앱도 소비(consume)하지만, 앱이 꺼져도 3일 뒤 자동 환불되지 않게
        except OSError:
            pass
    return row


def sync_voided(db: Session, days: int = 30, play: GooglePlay | None = None) -> int:
    """구글에서 환불·취소된 결제를 가져와 환불 처리한다. 처리한 건수."""
    play = play or google()
    if play is None:
        raise AppError(503, "STORE_NOT_READY", "구글 플레이 키가 없어 환불 내역을 가져올 수 없어요.")
    start = int((time.time() - days * 86400) * 1000)
    n = 0
    for v in play.voided(start):
        row = db.scalar(select(Purchase).where(Purchase.purchase_token == v.get("purchaseToken")))
        if row is not None and row.status != "refunded":
            refund(db, row, "구글 환불·취소")
            n += 1
    return n
