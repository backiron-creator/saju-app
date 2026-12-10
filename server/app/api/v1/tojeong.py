"""토정비결 API. 괘 계산은 services/tojeong.py, 풀이 문장은 검수·게시된 콘텐츠(tojeong_*)."""

from __future__ import annotations

import uuid
from datetime import date

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from ...core.errors import AppError
from ...core.security import decrypt_birth
from ...db import get_db
from ...models import User
from ...schemas import TojeongOut
from ...services import fortune, tojeong
from ..deps import current_user
from .billing import guard
from .profiles import _own

router = APIRouter(tags=["tojeong"])

NOTICE = ("토정비결 작괘법(나이·태세수, 생월 날수·월건수, 생일·일진수)으로 144괘 중 하나를 뽑았어요. "
          "풀이는 옛 해설을 옮긴 것이 아니라 이 앱이 새로 쓴 것이고, 계산 방식은 유파마다 조금씩 다를 수 있어요.")


def _join(*parts: str | None) -> str | None:
    got = [p for p in parts if p]
    return " ".join(got) if got else None


def _month(db: Session, m: dict, seed: str) -> dict:
    """음력 달 하나: 점수와 풀이(달 여는 말 + 올해 괘와 그 달 기운의 관계)."""
    s = f"{seed}|m{m['month']}"
    return {"month": m["month"], "score": m["score"], "grade": m["grade"], "relation": m["relation"],
            "text": _join(fortune.pick_one(db, m["open_key"], s), fortune.pick_one(db, m["key"], s))}


@router.get("/profiles/{profile_id}/tojeong", response_model=TojeongOut)
def get_tojeong(
    profile_id: uuid.UUID,
    year: int | None = Query(default=None, description="보려는 해. 없으면 올해(한국 날짜)"),
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    p = _own(db, user, profile_id)
    y = year or fortune.today_kst().year
    if not (tojeong.MIN_YEAR <= y <= tojeong.MAX_YEAR):
        raise AppError(422, "YEAR_OUT_OF_RANGE", f"{tojeong.MIN_YEAR}년부터 {tojeong.MAX_YEAR}년까지 볼 수 있어요.")
    guard(db, user, "tojeong", p, year=y)
    birth = decrypt_birth(p.birth_enc, p.id)
    lunar = tojeong.lunar_birth(date.fromisoformat(birth["date"]), p.calendar_type, p.is_leap_month)
    if y < lunar[0]:
        raise AppError(422, "YEAR_BEFORE_BIRTH", "태어난 해부터 볼 수 있어요.")
    g = tojeong.cast(lunar, y)
    seed = f"{p.id}|tojeong|{y}"
    keys = g["content_keys"]
    return TojeongOut(
        profile_id=p.id, **{k: g[k] for k in ("year", "age", "gua", "upper", "middle", "lower", "trigram", "basis",
                                              "notes")},
        summary=[fortune.pick_one(db, keys["base"], seed + "|base"), fortune.pick_one(db, keys["end"], seed + "|end")],
        seasons=[{"season": k, "label": ko, "months": months,
                  "text": fortune.pick_one(db, keys["seasons"][k], f"{seed}|{k}"),
                  "rel_text": fortune.pick_one(db, keys["season_rel"][k], f"{seed}|{k}|rel"),
                  "tip_text": fortune.pick_one(db, keys["season_tip"][k], f"{seed}|{k}|tip"),
                  "month_list": [_month(db, m, seed) for m in g["months"][i * 3:i * 3 + 3]]}
                 for i, (k, ko, months) in enumerate(tojeong.SEASONS)],
        fields=[{"field": f, "text": _join(fortune.pick_one(db, a, f"{seed}|{f}"), fortune.pick_one(db, b, f"{seed}|{f}|mid"))}
                for f, (a, b) in keys["fields"].items()],
        notice=NOTICE, disclaimer=fortune.DISCLAIMER,
    )
