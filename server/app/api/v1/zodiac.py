"""띠·별자리 운세 API. 날짜만 같으면 누구에게나 같은 결과라 로그인 없이 볼 수 있다."""

from __future__ import annotations

from datetime import date as Date

from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from ...db import get_db
from ...schemas import ZodiacOut
from ...services import fortune, zodiac

router = APIRouter(tags=["zodiac"])

NOTICE = ("띠 운세는 오늘 일진과 내 띠의 합·충으로, 별자리 운세는 오늘 달이 있는 별자리와 "
          "내 별자리의 각도로 정해요. 모든 사람에게 같은 띠·별자리는 같은 결과예요.")


@router.get("/zodiac", response_model=ZodiacOut)
def get_zodiac(date: Date | None = Query(default=None, description="한국 날짜. 없으면 오늘"),
               db: Session = Depends(get_db)):
    d = date or fortune.today_kst()
    t = zodiac.today(d)
    seed = f"zodiac|{t['date']}"
    for item in t["tti"] + t["stars"]:
        item["text"] = fortune.pick_one(db, item["content_key"], f"{seed}|{item['content_key']}")
    return ZodiacOut(**t, notice=NOTICE, disclaimer=fortune.DISCLAIMER)
