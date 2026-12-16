"""소원 빌기·부적 꾸미기. 규칙은 rules/wishes.json.

시즌: 위에서부터 날짜가 맞는 첫 시즌(설날·정월대보름·추석은 음력 날짜 기준, 수능·새해는 양력 구간, 나머지는 오늘의 소원).
부적: 무료 부적과 포인트 부적(billing.spend, kind=wish). 시즌 부적은 그 시즌에만 고를 수 있다.
"""

from __future__ import annotations

import json
from datetime import date, timedelta
from functools import lru_cache
from pathlib import Path

from saju_engine.lunar import LunarDateError, lunar_to_solar

from ..core.errors import AppError


@lru_cache
def rules() -> dict:
    return json.loads((Path(__file__).resolve().parent.parent / "rules" / "wishes.json").read_text("utf-8"))


def _in_solar(d: date, start: str, end: str) -> bool:
    md = d.strftime("%m-%d")
    return start <= md <= end if start <= end else md >= start or md <= end


def _in_lunar(d: date, rule: dict) -> bool:
    for y in (d.year - 1, d.year, d.year + 1):
        try:
            center = lunar_to_solar(y, rule["month"], rule["day"])
        except LunarDateError:
            continue
        if center - timedelta(days=rule["before"]) <= d <= center + timedelta(days=rule["after"]):
            return True
    return False


def season(d: date) -> dict:
    for s in rules()["seasons"]:
        if ("lunar" in s and _in_lunar(d, s["lunar"])) or ("solar" in s and _in_solar(d, **s["solar"])):
            return {k: s[k] for k in ("id", "title", "banner", "category")}
    return {"id": "daily", "title": "오늘의 소원", "banner": "", "category": "etc"}


def designs(season_id: str) -> list[dict]:
    """지금 고를 수 있는 부적. 시즌 부적은 시즌이 맞을 때만, 맨 앞에."""
    out = []
    for x in rules()["designs"]:
        if "season" in x and season_id not in x["season"]:
            continue
        out.append({k: x[k] for k in ("id", "label", "symbol", "price", "desc")} | {"seasonal": "season" in x})
    return sorted(out, key=lambda d: not d["seasonal"])  # 시즌 한정 부적을 맨 앞에


def check(category: str, design: str, color: str, text: str, season_id: str) -> tuple[dict, dict, str]:
    r = rules()
    cat = next((c for c in r["categories"] if c["id"] == category), None)
    if cat is None:
        raise AppError(422, "BAD_CATEGORY", "소원 종류를 골라 주세요.")
    des = next((x for x in designs(season_id) if x["id"] == design), None)
    if des is None:
        raise AppError(422, "BAD_DESIGN", "지금 고를 수 없는 부적이에요. 다른 부적을 골라 주세요.")
    if color not in {c["id"] for c in r["colors"]}:
        raise AppError(422, "BAD_COLOR", "부적 색을 골라 주세요.")
    text = " ".join(text.split())
    if not text:
        raise AppError(422, "EMPTY_WISH", "소원을 한 줄 적어 주세요.")
    if len(text) > r["max_text"]:
        raise AppError(422, "WISH_TOO_LONG", f"소원은 {r['max_text']}자까지 적을 수 있어요.")
    return cat, des, text


def blessing(category: str) -> str:
    return next((c["blessing"] for c in rules()["categories"] if c["id"] == category), rules()["categories"][-1]["blessing"])
