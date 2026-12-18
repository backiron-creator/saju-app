"""심리풀이: 질문 6개(보기 2개)에 답하면 가장 많이 고른 유형을 결과로 준다(rules/psych_tests.json).

같은 점수면 마지막에 고른 쪽에 가까운 유형(뒤에서부터 먼저 나온 유형)을 고른다. 사주와 상관없는 재미용 테스트다.
"""

from __future__ import annotations

import json
from collections import Counter
from functools import lru_cache
from pathlib import Path


@lru_cache
def tests() -> list[dict]:
    p = Path(__file__).resolve().parents[1] / "rules" / "psych_tests.json"
    return json.loads(p.read_text("utf-8"))["tests"]


def find(test_id: str) -> dict | None:
    return next((t for t in tests() if t["id"] == test_id), None)


def summary(t: dict) -> dict:
    return {k: t[k] for k in ("id", "title", "subtitle", "icon")} | {"count": len(t["questions"])}


def result(t: dict, answers: list[int]) -> dict:
    """answers: 질문마다 고른 보기 번호(0 또는 1)."""
    if len(answers) != len(t["questions"]) or any(a not in (0, 1) for a in answers):
        raise ValueError("질문 수만큼 0 또는 1로 답해 주세요.")
    picked = [q["options"][a]["type"] for q, a in zip(t["questions"], answers)]
    counts = Counter(picked)
    top = max(counts.values())
    winner = next(tp for tp in reversed(picked) if counts[tp] == top)
    r = t["results"][winner]
    total = len(picked)
    return {"test_id": t["id"], "title": t["title"], **r,
            "share": [{"name": t["results"][tp]["name"], "percent": round(100 * counts.get(tp, 0) / total)}
                      for tp in range(len(t["results"]))]}
