from __future__ import annotations

import logging
import os
import secrets
import time
from pathlib import Path

from fastapi import FastAPI, Request
from fastapi.staticfiles import StaticFiles

from .api.v1 import (
    admin, ai, attendance, auth, billing, compatibility, destiny, diary, dreams, family, fortunes, invite, legal, lifetime,
    life, mbti, newyear, notices, profiles, psych, push, reading, saved, simple_compat, support, taeil, tarot, tojeong, wishes, zodiac,
)
from .core import errors

log = logging.getLogger("saju.access")


# 운영자 웹(apps/admin 을 정적 파일로 내보낸 것)을 같은 주소의 /admin 아래로 내보낸다.
# 운영 이미지(server/Dockerfile)에만 들어 있고, 개발 때는 apps/admin 을 따로 띄운다.
ADMIN_DIR = Path(os.environ.get("SAJU_ADMIN_DIR", "/srv/admin-web"))
ADMIN_HEADERS = {"X-Frame-Options": "DENY", "Referrer-Policy": "no-referrer", "X-Robots-Tag": "noindex, nofollow",
                 "Cache-Control": "no-cache"}


def _mount_admin_web(app: FastAPI) -> None:
    if not (ADMIN_DIR / "index.html").is_file():
        return
    app.mount("/admin", StaticFiles(directory=ADMIN_DIR, html=True), name="admin-web")

    @app.middleware("http")
    async def admin_headers(request: Request, call_next):
        response = await call_next(request)
        if request.url.path == "/admin" or request.url.path.startswith("/admin/"):
            response.headers.update(ADMIN_HEADERS)
        return response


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
    app.include_router(tojeong.router, prefix="/api/v1")
    app.include_router(lifetime.router, prefix="/api/v1")
    app.include_router(reading.router, prefix="/api/v1")
    app.include_router(newyear.router, prefix="/api/v1")
    app.include_router(zodiac.router, prefix="/api/v1")
    app.include_router(psych.router, prefix="/api/v1")
    app.include_router(destiny.router, prefix="/api/v1")
    app.include_router(simple_compat.router, prefix="/api/v1")
    app.include_router(life.router, prefix="/api/v1")
    app.include_router(tarot.router, prefix="/api/v1")
    app.include_router(mbti.router, prefix="/api/v1")
    app.include_router(dreams.router, prefix="/api/v1")
    app.include_router(compatibility.router, prefix="/api/v1")
    app.include_router(saved.router, prefix="/api/v1")
    app.include_router(support.router, prefix="/api/v1")
    app.include_router(notices.router, prefix="/api/v1")
    app.include_router(push.router, prefix="/api/v1")
    app.include_router(attendance.router, prefix="/api/v1")
    app.include_router(billing.router, prefix="/api/v1")
    app.include_router(invite.router, prefix="/api/v1")
    app.include_router(ai.router, prefix="/api/v1")
    app.include_router(family.router, prefix="/api/v1")
    app.include_router(diary.router, prefix="/api/v1")
    app.include_router(taeil.router, prefix="/api/v1")
    app.include_router(wishes.router, prefix="/api/v1")
    app.include_router(admin.router, prefix="/api/v1")
    app.include_router(legal.router, prefix="/api/v1")
    app.include_router(legal.web)
    _mount_admin_web(app)
    return app


app = create_app()
