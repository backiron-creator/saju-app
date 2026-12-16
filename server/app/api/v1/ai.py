"""AI 사주 상담 API(앱)와 운영자 설정·사용량 API. 계산·프롬프트는 services/ai.py."""

from __future__ import annotations

import uuid
from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, Query
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from ...core.config import get_settings
from ...core.errors import AppError
from ...core.security import decrypt_birth
from ...db import get_db
from ...models import AiChat, AiMessage, User
from ...schemas import AiAskIn, AiAskOut, AiChatBrief, AiChatOut, AiMessageOut, AiSettingsIn, AiStatusOut
from ...services import ai, billing, saju
from ..deps import admin_user, current_user
from .profiles import _own

router = APIRouter(tags=["ai"])
KST = timezone(timedelta(hours=9))
REFUSED_TEXT = ("이 질문에는 제가 답을 드리기 어려워요. 쓰신 포인트는 그대로 돌려드렸어요. "
                "사주와 운의 흐름에 대해 조금 다르게 물어봐 주시면 정성껏 풀어 드릴게요.")


def _balance(db: Session, user: User) -> int:
    paid, bonus = billing.balance(db, user.id)
    return paid + bonus


def _msg(m: AiMessage) -> AiMessageOut:
    return AiMessageOut(id=m.id, role=m.role, content=m.content, status=m.status, points=m.points,
                        created_at=m.created_at)


def _open(db: Session, user: User) -> None:
    if not ai.can_use(db, user):
        raise AppError(403, "AI_CLOSED", "AI 사주 상담은 아직 준비 중이에요.")


def _chat(db: Session, user: User, chat_id: uuid.UUID) -> AiChat:
    c = db.get(AiChat, chat_id)
    if c is None or c.user_id != user.id:
        raise AppError(404, "NOT_FOUND", "대화를 찾을 수 없어요.")
    return c


@router.get("/ai/status", response_model=AiStatusOut)
def status(user: User = Depends(current_user), db: Session = Depends(get_db)):
    c = ai.config(db)
    billing.ensure_welcome(db, user)
    return AiStatusOut(available=ai.can_use(db, user), ready=ai.key_ready(), mode=c["mode"],
                       testing=c["mode"] in ("admin", "beta"), price=c["price"], free_left=ai.free_left(db, user, c),
                       daily_limit=c["daily_limit"], used_today=ai.used_today(db, user),
                       consent=ai.consented(db, user), balance=_balance(db, user), suggestions=c["suggestions"])


@router.post("/ai/consent", status_code=204)
def consent(user: User = Depends(current_user), db: Session = Depends(get_db)):
    """AI 상담을 위한 개인정보 국외 이전 동의(가입 때 안 했으면 처음 상담할 때)."""
    ai.agree(db, user)


@router.get("/ai/chats", response_model=list[AiChatBrief])
def chats(profile_id: uuid.UUID | None = None, user: User = Depends(current_user), db: Session = Depends(get_db)):
    _open(db, user)
    q = select(AiChat).where(AiChat.user_id == user.id)
    if profile_id:
        q = q.where(AiChat.profile_id == profile_id)
    return [AiChatBrief(id=c.id, profile_id=c.profile_id, title=c.title, created_at=c.created_at,
                        updated_at=c.updated_at) for c in db.scalars(q.order_by(AiChat.updated_at.desc()).limit(50))]


@router.get("/ai/chats/{chat_id}", response_model=AiChatOut)
def chat(chat_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    _open(db, user)
    c = _chat(db, user, chat_id)
    msgs = db.scalars(select(AiMessage).where(AiMessage.chat_id == c.id).order_by(AiMessage.id))
    return AiChatOut(id=c.id, profile_id=c.profile_id, title=c.title, created_at=c.created_at,
                     updated_at=c.updated_at, messages=[_msg(m) for m in msgs])


@router.delete("/ai/chats/{chat_id}", status_code=204)
def delete_chat(chat_id: uuid.UUID, user: User = Depends(current_user), db: Session = Depends(get_db)):
    db.delete(_chat(db, user, chat_id))
    db.commit()


def _history(db: Session, chat: AiChat) -> list[dict]:
    """앞선 문답(답을 받은 것만) 최근 몇 번."""
    rows = list(db.scalars(select(AiMessage).where(AiMessage.chat_id == chat.id).order_by(AiMessage.id.desc())
                           .limit(ai.HISTORY_TURNS * 2)))[::-1]
    out: list[dict] = []
    for q, a in zip(rows, rows[1:]):
        if q.role == "user" and a.role == "assistant" and a.status == "ok":
            out += [{"role": "user", "content": q.content}, {"role": "assistant", "content": a.content}]
    return out


@router.post("/ai/ask", response_model=AiAskOut)
def ask(body: AiAskIn, user: User = Depends(current_user), db: Session = Depends(get_db)):
    """질문 하나 → 답 하나. 포인트를 먼저 쓰고, AI 가 답하지 못하면 그대로 돌려준다."""
    question = body.question.strip()
    if not question:
        raise AppError(422, "EMPTY_QUESTION", "궁금한 것을 적어 주세요.")
    _open(db, user)
    if not ai.key_ready():
        raise AppError(503, "AI_NOT_READY", "AI 상담을 준비하고 있어요. 잠시 후 다시 찾아 주세요.")
    if not ai.consented(db, user):
        raise AppError(403, "AI_CONSENT_REQUIRED", "AI 상담을 쓰려면 개인정보 국외 이전에 동의해 주세요.")
    p = _own(db, user, body.profile_id)
    chat = _chat(db, user, body.chat_id) if body.chat_id else None
    if chat is not None and chat.profile_id != p.id:
        raise AppError(422, "PROFILE_MISMATCH", "이 대화는 다른 사람의 사주로 나눈 대화예요.")
    cfg = ai.config(db)
    used = ai.used_today(db, user)
    if cfg["daily_limit"] and used >= cfg["daily_limit"]:
        raise AppError(429, "AI_DAILY_LIMIT", f"오늘은 질문을 {cfg['daily_limit']}번 모두 하셨어요. 내일 다시 찾아 주세요.")
    if cfg["total_daily_limit"] and user.role != "admin" and ai.total_today(db) >= cfg["total_daily_limit"]:
        raise AppError(429, "AI_BUSY", "오늘은 상담을 찾아 주신 분이 많아 준비한 상담이 모두 마감됐어요. "
                                       "내일 다시 찾아 주시면 정성껏 풀어 드릴게요.")

    natal = saju.current(db, p, decrypt_birth(p.birth_enc, p.id))
    context = ai.build_context(db, p, natal.result)
    history = _history(db, chat) if chat else []

    billing.ensure_welcome(db, user)
    free = ai.free_left(db, user, cfg) > 0
    price = 0 if free else cfg["price"]
    spent = billing.spend(db, user, price, "ai", f"AI 사주 상담 · {p.nickname}"[:200], ref="ai")
    try:
        ans = ai.ask(context, history, question)
    except ai.AiUnavailable:
        billing.give_back(db, spent, "AI 상담 답을 받지 못해 돌려드림")
        raise AppError(503, "AI_UNAVAILABLE", "AI 선생님이 잠시 답하기 어려워요. 포인트는 돌려드렸어요. 조금 뒤 다시 물어봐 주세요.")

    if chat is None:
        chat = AiChat(user_id=user.id, profile_id=p.id, title=question[:60])
        db.add(chat)
        db.flush()
    else:
        chat.updated_at = datetime.now(timezone.utc)
    refused = ans.status != "ok"
    if refused:
        billing.give_back(db, spent, "AI 상담 답을 드리지 못해 돌려드림")
    points = 0 if refused or spent is None else -(spent.paid + spent.bonus)
    qm = AiMessage(chat_id=chat.id, user_id=user.id, role="user", content=question)
    db.add(qm)
    db.flush()
    am = AiMessage(chat_id=chat.id, user_id=user.id, role="assistant", content=REFUSED_TEXT if refused else ans.text,
                   status=ans.status, points=points, model=ans.model, input_tokens=ans.input_tokens,
                   output_tokens=ans.output_tokens, cache_read_tokens=ans.cache_read_tokens,
                   cache_write_tokens=ans.cache_write_tokens)
    db.add(am)
    db.commit()
    return AiAskOut(chat_id=chat.id, question=_msg(qm), answer=_msg(am), balance=_balance(db, user),
                    used_today=used + 1, free_left=ai.free_left(db, user, cfg))


# ---------- 운영자 ----------

def _settings_out(db: Session) -> dict:
    c = ai.config(db)
    return {"mode": c["mode"], "price": c["price"], "daily_limit": c["daily_limit"],
            "free_questions": c["free_questions"], "total_daily_limit": c["total_daily_limit"],
            "testers": c["testers"], "total_today": ai.total_today(db), "ready": ai.key_ready(),
            "model": get_settings().ai_model}


@router.get("/admin/ai/settings")
def admin_settings(admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    return _settings_out(db)


@router.put("/admin/ai/settings")
def admin_save_settings(body: AiSettingsIn, admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    ai.save_config(db, admin, body.model_dump(exclude_none=True))
    from .admin import _audit
    _audit(db, admin, "ai.settings", "app_setting", "ai")
    db.commit()
    return _settings_out(db)


@router.get("/admin/ai/usage")
def admin_usage(days: int = Query(30, ge=1, le=366), admin: User = Depends(admin_user),
                db: Session = Depends(get_db)):
    """날마다 질문 수·답한 사람 수·쓴 포인트·토큰·대략 비용(달러). 대화 내용은 보여 주지 않는다."""
    today = datetime.now(KST).date()
    start = datetime.combine(today - timedelta(days=days - 1), datetime.min.time(), KST)
    daily = {today - timedelta(days=i): {"questions": 0, "refused": 0, "users": set(), "points": 0, "tokens": 0,
                                         "cost_usd": 0.0} for i in range(days - 1, -1, -1)}
    rows = db.scalars(select(AiMessage).where(AiMessage.role == "assistant", AiMessage.created_at >= start))
    for m in rows:
        t = m.created_at if m.created_at.tzinfo else m.created_at.replace(tzinfo=timezone.utc)
        d = daily.get(t.astimezone(KST).date())
        if d is None:
            continue
        d["questions"] += 1
        d["refused"] += m.status != "ok"
        d["users"].add(m.user_id)
        d["points"] += m.points
        d["tokens"] += m.input_tokens + m.output_tokens + m.cache_read_tokens + m.cache_write_tokens
        d["cost_usd"] += ai.cost_usd(m)
    out = [{"date": k.isoformat(), **v, "users": len(v["users"]), "cost_usd": round(v["cost_usd"], 4)}
           for k, v in daily.items()]
    chats_total = db.scalar(select(func.count(AiChat.id))) or 0
    return {"days": out, "total": {"questions": sum(d["questions"] for d in out),
                                   "points": sum(d["points"] for d in out),
                                   "cost_usd": round(sum(d["cost_usd"] for d in out), 2),
                                   "chats": chats_total},
            **_settings_out(db)}
