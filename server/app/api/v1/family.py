"""친구·가족 운세 함께 보기: 내가 등록한 사람들(프로필)의 오늘의 운세를 한 화면에 모아 순서대로 보여 준다.

운세 계산·문장은 오늘의 운세(fortunes.build)와 같다. 카톡 공유용 글(share_text)도 함께 준다.
"""

from __future__ import annotations

from datetime import date as Date

from fastapi import APIRouter, Depends, Query
from sqlalchemy import select
from sqlalchemy.orm import Session

from ...db import get_db
from ...models import Profile, User
from ...services import fortune
from ..deps import current_user
from .fortunes import build

router = APIRouter(tags=["family"])

MAX_PEOPLE = 12
RELATION_KO = {"self": "나", "family": "가족", "friend": "친구", "partner": "연인"}
NOTICE = "등록한 사람마다 오늘의 운세와 같은 규칙으로 본 점수예요. 서로 응원하는 재미로 봐 주세요."


def _short(text: str | None, n: int = 60) -> str | None:
    if not text:
        return None
    first = text.split(". ")[0].strip()
    if not first.endswith((".", "요", "다", "!")):
        first += "."
    return first if len(first) <= n else first[: n - 1] + "…"


@router.get("/family/today")
def family_today(date: Date | None = Query(default=None, description="한국 날짜. 없으면 오늘"),
                 user: User = Depends(current_user), db: Session = Depends(get_db)):
    d = date or fortune.today_kst()
    rows = db.scalars(select(Profile).where(Profile.user_id == user.id).order_by(Profile.created_at)
                      .limit(MAX_PEOPLE)).all()
    members = []
    for p in rows:
        f = build(db, p, "day", d)
        secs = {s.field: s for s in f.sections}
        total = secs["total"]
        best = max((s for s in f.sections if s.field != "total"), key=lambda s: s.score)
        members.append({
            "profile_id": str(p.id), "nickname": p.nickname, "relation": p.relation,
            "relation_ko": RELATION_KO.get(p.relation, p.relation),
            "total": total.score, "grade": total.grade, "line": _short(total.text),
            "best_field": {"field": best.field, "label": best.label, "score": best.score},
            "scores": {s.field: {"label": s.label, "score": s.score, "grade": s.grade} for s in f.sections},
            "lucky_color": (f.lucky or {}).get("color"), "lucky_item": (f.lucky or {}).get("item"),
            "ganzhi": f.ganzhi,
        })
    members.sort(key=lambda m: (-m["total"], m["nickname"]))
    for i, m in enumerate(members):
        m["rank"] = i + 1
    headline, cheer = None, None
    if len(members) >= 2:
        top = members[0]
        headline = (f"오늘은 {top['nickname']}님 운이 가장 좋아요. "
                    f"{top['best_field']['label']}운이 특히 밝은 날이니 좋은 소식을 함께 나눠 보세요.")
        low = [m for m in members if m["grade"] == "하"]
        if low:
            names = ", ".join(m["nickname"] + "님" for m in low[:3])
            cheer = f"{names}은 오늘 조금 지칠 수 있어요. 따뜻한 말 한마디 건네 보세요."
    elif members:
        headline = "함께 볼 가족·친구를 더하면 오늘 누구 운이 가장 좋은지 한눈에 볼 수 있어요."
    lines = [f"[갓생사주] {d.month}월 {d.day}일 우리 운세"]
    for m in members:
        lines.append(f"{m['rank']}. {m['nickname']} {m['total']}점 · 행운색 {m['lucky_color'] or '-'}")
    if headline and len(members) >= 2:
        lines.append(headline.split(". ")[0] + ".")
    return {"date": d.isoformat(), "members": members, "headline": headline, "cheer": cheer,
            "can_add": len(rows) < MAX_PEOPLE, "share_text": "\n".join(lines), "notice": NOTICE,
            "disclaimer": fortune.DISCLAIMER}
