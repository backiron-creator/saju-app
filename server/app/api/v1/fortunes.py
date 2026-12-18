from __future__ import annotations

import uuid
from datetime import date as Date
from typing import Literal

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from ...core.security import decrypt_birth
from ...db import get_db
from ...models import FortuneCache, Profile, User
from ...schemas import FortuneOut
from ...services import fortune, lucky, recommend, saju
from ...services.textutil import josa
from ..deps import admin_user, current_user
from .profiles import _own

router = APIRouter(tags=["fortunes"])


@router.get("/profiles/{profile_id}/fortunes", response_model=FortuneOut)
def get_fortune(
    profile_id: uuid.UUID,
    period: Literal["day", "week", "month", "year"] = "day",
    date: Date | None = Query(default=None, description="기준 날짜(한국 날짜). 없으면 오늘"),
    user: User = Depends(current_user),
    db: Session = Depends(get_db),
):
    p = _own(db, user, profile_id)
    return build(db, p, period, date or fortune.today_kst())


def build(db: Session, p: Profile, period: str, d: Date) -> FortuneOut:
    """프로필 하나의 기간 운세(캐시 사용). 보관함 저장에서도 쓴다."""
    natal = saju.current(db, p, decrypt_birth(p.birth_enc, p.id))
    key = fortune.period_key(period, d)
    cached = db.get(FortuneCache, (p.id, period, key))
    # 프로필(원국)·엔진 버전·가중치가 바뀌었으면 캐시를 다시 만든다
    stamp = {"saju_hash": natal.input_hash, "calc_version": natal.calc_version,
             "weights_version": fortune.weights()["version"], "format": fortune.RESULT_FORMAT}
    if cached is None or cached.result.get("_stamp") != stamp:
        f = fortune.compute(natal.result, period, d)
        f["_stamp"] = stamp
        if cached is None:
            db.add(FortuneCache(profile_id=p.id, period=period, period_key=key, result=f))
        else:
            cached.result = f
        db.commit()
    else:
        f = cached.result
    luck = lucky.compute(natal.result, d, str(p.id)) if period == "day" else None
    if luck:
        luck["tip"] = f"오늘은 {luck['color']} 옷이나 소품을 하나 걸쳐 보세요. 행운템은 {josa(luck['item'], '이에요/예요')}."
        luck["shop"] = recommend.lucky_shop(db, luck)
    return FortuneOut(
        profile_id=p.id, period=period, period_key=key, ganzhi=f.get("ganzhi"), ten_god=f["ten_god"],
        interactions=f.get("interactions"), days=f.get("days"),
        sections=fortune.pick_texts(db, str(p.id), f), disclaimer=fortune.DISCLAIMER,
        weights_version=f["weights_version"], **fortune.year_extras(db, str(p.id), f), **fortune.day_extras(db, str(p.id), f),
        lucky=luck, rest=recommend.compute(db, f, luck, str(p.id)) if luck else None,
    )


# ---------- 운영자: 추천·제휴 링크 ----------

@router.get("/admin/partners")
def admin_partners(admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    """오늘의 쉼표 추천 링크 설정과 기본값(제휴 전 네이버 검색)."""
    return {"settings": recommend.partners(db), "defaults": recommend.rules()["partners"],
            "placeholders": sorted(recommend.PLACEHOLDERS)}


@router.put("/admin/partners")
def admin_put_partners(body: dict, admin: User = Depends(admin_user), db: Session = Depends(get_db)):
    """바꿀 칸만. 예: {"enabled": true, "links": {"flight": {"url": "https://...{iata}", "label": "항공권 보기", "sponsored": true}}}"""
    from .admin import _audit

    recommend.save_partners(db, admin, body)
    _audit(db, admin, "partners.settings", "setting", "partners")
    db.commit()
    return admin_partners(admin, db)
