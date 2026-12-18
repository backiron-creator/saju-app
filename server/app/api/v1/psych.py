"""심리풀이 API. 사주와 상관없는 재미용 테스트라 로그인 없이 볼 수 있다."""

from __future__ import annotations

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel

from ...services import psych

router = APIRouter(tags=["psych"])
NOTICE = "재미로 보는 심리풀이예요. 사람의 성격은 테스트 하나로 정해지지 않아요."


class Answers(BaseModel):
    answers: list[int]


def _get(test_id: str) -> dict:
    t = psych.find(test_id)
    if t is None:
        raise HTTPException(404, "없는 테스트예요.")
    return t


@router.get("/psych")
def list_tests():
    return {"tests": [psych.summary(t) for t in psych.tests()], "notice": NOTICE}


@router.get("/psych/{test_id}")
def get_test(test_id: str):
    t = _get(test_id)
    return psych.summary(t) | {"questions": [{"text": q["text"], "options": [o["text"] for o in q["options"]]}
                                             for q in t["questions"]]}


@router.post("/psych/{test_id}/result")
def post_result(test_id: str, body: Answers):
    try:
        return psych.result(_get(test_id), body.answers) | {"notice": NOTICE}
    except ValueError as e:
        raise HTTPException(422, str(e)) from e
