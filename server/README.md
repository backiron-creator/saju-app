# server

FastAPI API 서버. 만세력 계산은 `packages/saju_engine` 을 그대로 불러 쓴다.

## 실행

```bash
docker compose -f infra/docker-compose.yml up -d     # PostgreSQL 16 + Redis
cd server
pip install -e ../packages/saju_engine -e ".[dev]"
cp .env.example .env                                  # 개발에서는 비워 둬도 기본값으로 돈다
alembic upgrade head
uvicorn app.main:app --reload
```

API 문서: http://localhost:8000/docs

## 지금 있는 API (`/api/v1`)

| Method | 경로 | 기능 |
|---|---|---|
| POST | /auth/signup | 가입 + 약관 동의 기록, 만 14세 미만 거절 |
| POST | /auth/login | access(30분)·refresh(30일) 발급 |
| POST | /auth/refresh | refresh 회전. 이미 쓴 refresh 가 오면 그 사용자의 토큰을 모두 끊음 |
| DELETE | /me | 탈퇴 요청(status=withdrawn, 30일 뒤 삭제 배치 예정) |
| GET | /profiles | 내 프로필 목록 + 원국 |
| POST | /profiles | 등록하면서 바로 사주 계산(최대 10개) |
| PATCH | /profiles/{id} | 수정. 생년월일시·성별이 바뀌면 다시 계산 |
| DELETE | /profiles/{id} | 삭제(결과·캐시 함께) |
| GET | /profiles/{id}/saju | 사주 결과 전체 |

운세, 공지, 운영자 API 는 다음 단계.

## 개인정보 처리

- 생년월일시는 `profiles.birth_enc` 에 AES-256-GCM 으로 암호화(프로필 id 를 AAD 로 묶음).
- `saju_results.input_hash` 는 서버 비밀키로 HMAC. 생년월일은 경우의 수가 적어 일반 해시는 역산되기 때문.
- 요청 본문은 로그에 남기지 않고, 입력 오류 응답에도 입력값을 되돌려 보내지 않는다.
- 가입 때 받는 생년월일은 14세 확인에만 쓰고 저장하지 않는다.

## 테스트

```bash
pytest -q                                              # SQLite 로 API 테스트
SAJU_TEST_DATABASE_URL=postgresql+psycopg://saju:saju@localhost:5432/saju_test pytest -q
# ↑ 실제 PostgreSQL 에서 마이그레이션·흐름까지. 이 DB 의 public 스키마를 지우므로 테스트 전용 DB 를 쓸 것
```
