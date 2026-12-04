"""앱 개발·계약 검사용 API 서버를 SQLite 로 띄운다(PostgreSQL 없이).

    cd server && pip install -e ../packages/saju_engine -e ".[dev]"
    python ../apps/mobile/tool/dev_api.py /tmp/saju-dev.db      # http://127.0.0.1:8000

운영과 다른 점: DB 가 SQLite 이고 마이그레이션 대신 create_all 을 쓴다. 화면 개발용이다.
"""
import os
import sys

os.environ.setdefault("SAJU_ENV", "dev")
os.environ["SAJU_DATABASE_URL"] = "sqlite:///" + (sys.argv[1] if len(sys.argv) > 1 else "saju-dev.db")

import uvicorn  # noqa: E402
from sqlalchemy import create_engine  # noqa: E402

from app.main import app  # noqa: E402
from app.models import Base  # noqa: E402

Base.metadata.create_all(create_engine(os.environ["SAJU_DATABASE_URL"]))
uvicorn.run(app, host="127.0.0.1", port=int(os.environ.get("PORT", "8000")), log_level="warning")
