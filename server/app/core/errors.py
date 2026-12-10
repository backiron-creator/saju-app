"""오류 응답 형식: {"error": {"code", "message", "request_id"}}"""

from __future__ import annotations

import logging

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException


log = logging.getLogger("saju.error")


class AppError(Exception):
    def __init__(self, status: int, code: str, message: str, extra: dict | None = None):
        self.status, self.code, self.message = status, code, message
        self.extra = extra  # 앱이 화면을 그리는 데 필요한 값(예: 유료 잠금의 항목·가격). error 안에 함께 넣는다


def _body(request: Request, code: str, message: str) -> dict:
    return {"error": {"code": code, "message": message,
                      "request_id": getattr(request.state, "request_id", None)}}


def install(app: FastAPI) -> None:
    @app.exception_handler(AppError)
    async def _app_error(request: Request, exc: AppError):
        body = _body(request, exc.code, exc.message)
        if exc.extra:
            body["error"].update(exc.extra)
        return JSONResponse(body, status_code=exc.status)

    @app.exception_handler(RequestValidationError)
    async def _validation(request: Request, exc: RequestValidationError):
        # 입력값(생년월일 등)이 응답·로그에 다시 나가지 않도록 위치만 알려 준다
        fields = sorted({".".join(str(p) for p in e["loc"][1:]) for e in exc.errors()})
        return JSONResponse(
            _body(request, "VALIDATION_ERROR", "입력값을 확인해 주세요: " + ", ".join(fields)),
            status_code=422,
        )

    @app.exception_handler(StarletteHTTPException)
    async def _http(request: Request, exc: StarletteHTTPException):
        code = {401: "UNAUTHORIZED", 403: "FORBIDDEN", 404: "NOT_FOUND", 405: "METHOD_NOT_ALLOWED"}.get(
            exc.status_code, "HTTP_ERROR")
        return JSONResponse(_body(request, code, str(exc.detail)), status_code=exc.status_code)

    @app.exception_handler(Exception)
    async def _unexpected(request: Request, exc: Exception):
        # 예상 못 한 오류: 서버 기록에 요청 번호와 함께 자세히 남기고, 앱에는 요청 번호만 알려 준다
        rid = getattr(request.state, "request_id", None)
        log.exception("unhandled error %s %s rid=%s", request.method, request.url.path, rid)
        msg = "서버에 문제가 생겼어요. 잠시 후 다시 시도해 주세요." + (f" (요청 번호 {rid})" if rid else "")
        return JSONResponse(_body(request, "INTERNAL_ERROR", msg), status_code=500,
                            headers={"X-Request-ID": rid} if rid else None)
