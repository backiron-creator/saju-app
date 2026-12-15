"""운세 알림 문구.

점수를 먼저 보여 주면 내용을 안 읽게 되므로
  제목: 날씨·계절·하루에 빗댄 짧은 말(app/rules/push_messages.json)
  본문: 오늘의 운세 문장(오후엔 가장 좋은 분야 문장) → 맨 아래 줄에 점수
순서로 만든다. 같은 사람이라도 날마다·오전/오후마다 다른 첫 줄이 나온다.
"""

from __future__ import annotations

import hashlib
import json
from datetime import date
from functools import lru_cache
from pathlib import Path

GRADE_KEY = {"상": "high", "중": "mid", "하": "low"}
Slot = str  # "morning" | "afternoon"


@lru_cache
def rules() -> dict:
    return json.loads((Path(__file__).resolve().parents[1] / "rules" / "push_messages.json").read_text("utf-8"))


def _pick(items: list[str], seed: str) -> str:
    h = int.from_bytes(hashlib.sha256(seed.encode()).digest()[:4], "big")
    return items[h % len(items)]


def lead_line(slot: Slot, grade: str, d: date, seed: str, name: str) -> str:
    r = rules()
    g = GRADE_KEY.get(grade, "mid")
    pool = list(r[slot][g])
    md = f"{d.month:02d}-{d.day:02d}"
    for s in r.get("season", []):
        if s["from"] <= md <= s["to"] and s.get(slot):
            pool += [s[slot]] * 2  # 계절 인사는 조금 더 자주
    w = r.get("weekday", {}).get(str(d.weekday()), {})
    if w.get(slot):
        pool += [w[slot]] * 2
    return _pick(pool, f"{seed}|{d.isoformat()}|{slot}").replace("{name}", name)


def compose(slot: Slot, nickname: str, sections: list, d: date, seed: str) -> tuple[str, str]:
    """sections: 오늘 운세의 분야별 결과(field, label, score, grade, text). (제목, 본문)을 돌려준다."""
    total = next(s for s in sections if s.field == "total")
    fallback = rules()["fallback"]
    if slot == "afternoon":
        others = [s for s in sections if s.field != "total"]
        best = max(others, key=lambda s: s.score) if others else total
        text = best.text or fallback[GRADE_KEY.get(best.grade, "mid")]
        if best is not total:
            text = f"오후엔 {best.label}운이 가장 밝아요. {text}"
        score = f"오늘 총운 {total.score}점 · {best.label} {best.score}점"
    else:
        text = total.text or fallback[GRADE_KEY.get(total.grade, "mid")]
        score = f"오늘 총운 {total.score}점"
    title = lead_line(slot, total.grade, d, seed, nickname)
    return title, f"{text}\n\n{score}"
