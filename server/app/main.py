from __future__ import annotations

import logging
import secrets
import time

from fastapi import FastAPI, Request

from .api.v1 import admin, auth, compatibility, fortunes, notices, profiles, saved, support
from .core import errors

log = logging.getLogger("saju.access")


def create_app() -> FastAPI:
    app = FastAPI(title="saju-app API", version="0.1.0", docs_url="/docs", openapi_url="/openapi.json")
    errors.install(app)

    @app.middleware("http")
    async def request_id(request: Request, call_next):
        rid = request.headers.get("x-request-id") or "req_" + secrets.token_hex(4)
        request.state.request_id = rid
        started = time.perf_counter()
        response = await call_next(request)
        response.headers["X-Request-ID"] = rid
        # 요청 본문은 남기지 않는다(생년월일시 보호). 경로·상태·시간만 기록
        log.info("%s %s %s %.1fms rid=%s", request.method, request.url.path, response.status_code,
                 (time.perf_counter() - started) * 1000, rid)
        return response

    @app.get("/healthz", include_in_schema=False)
    def healthz():
        return {"ok": True}

    app.include_router(auth.router, prefix="/api/v1")
    app.include_router(profiles.router, prefix="/api/v1")
    app.include_router(fortunes.router, prefix="/api/v1")
    app.include_router(compatibility.router, prefix="/api/v1")
    app.include_router(saved.router, prefix="/api/v1")
    app.include_router(support.router, prefix="/api/v1")
    app.include_router(notices.router, prefix="/api/v1")
    app.include_router(admin.router, prefix="/api/v1")
    return app


app = create_app()
