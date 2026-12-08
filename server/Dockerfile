# API 서버 이미지. 저장소 맨 위 폴더에서 빌드한다(엔진 패키지를 함께 넣어야 해서).
#   docker build -f server/Dockerfile -t saju-api .
FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 PIP_NO_CACHE_DIR=1
WORKDIR /srv

COPY packages/saju_engine /tmp/saju_engine
COPY server/pyproject.toml /srv/pyproject.toml
COPY server/app /srv/app
COPY server/migrations /srv/migrations
COPY server/alembic.ini /srv/alembic.ini
COPY server/content /srv/content

RUN pip install /tmp/saju_engine /srv && rm -rf /tmp/saju_engine \
    && useradd --create-home --uid 10001 app
USER app

EXPOSE 8000
# 켤 때마다 DB 를 최신 구조로 맞춘 뒤 서버를 띄운다. PORT 는 호스팅 업체가 정해 주면 그 값을 쓴다.
CMD ["sh", "-c", "alembic upgrade head && exec uvicorn app.main:app --host 0.0.0.0 --port ${PORT:-8000} --proxy-headers --forwarded-allow-ips='*'"]
