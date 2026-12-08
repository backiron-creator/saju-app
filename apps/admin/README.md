# 운영자 웹 (Next.js)

1차 계획서의 운영자 웹: 로그인, 현황, 회원 조회, 운세 문장 등록·검수·게시, 문장 현황표, 공지 관리, 자주 묻는 질문 관리, 1:1 문의 답변, 작업 기록 조회.

## 실행

API 서버(`server/`)를 먼저 띄운 뒤:

```bash
cd apps/admin
npm install
cp .env.example .env.local      # SAJU_API_URL (기본 http://localhost:8000)
npm run dev                      # http://localhost:3001
```

로그인은 앱과 같은 계정으로 한다. 운영자 권한은 서버에서 준다:

```bash
cd server && python -m app.cli make-admin admin@example.com
```

## 운영 서버

따로 띄우지 않는다. `server/Dockerfile` 이 `ADMIN_EXPORT=1 npm run build` 로 정적 파일(`out/`)을 만들어 API 이미지에 넣고,
API 서버가 `https://<서버 주소>/admin/` 으로 내보낸다. 같은 주소라 `/api/...` 가 그대로 API 로 간다.
그래서 `infra/update-prod.sh` 한 번이면 API 와 운영자 웹이 함께 새것이 된다.

## 구조

- 브라우저는 `/api/...` 로 부르고 Next 가 `SAJU_API_URL` 로 넘긴다(`next.config.ts`). API 서버에 CORS 를 열 필요가 없다.
- 토큰은 sessionStorage 에 둔다(탭을 닫으면 로그아웃). access 가 만료되면 refresh 로 한 번 다시 받는다.
- 화면은 모두 클라이언트 컴포넌트. 권한 검사는 서버(`users.role = 'admin'`)가 한다.

| 화면 | 쓰는 API |
|---|---|
| 로그인 | POST /auth/login, GET /admin/me |
| 현황(첫 화면) | GET /admin/stats |
| 회원 | GET /admin/users, GET /admin/users/{id} (생년월일은 보이지 않음, 상세를 열면 작업 기록에 남음) |
| 운세 문장 | GET/POST /admin/contents, GET/PUT /admin/contents/{id}, GET /admin/fortune-rules |
| 문장 현황표 | GET /admin/fortune-rules, GET /admin/contents (전부) |
| 공지 | GET/POST /admin/notices, PUT/DELETE /admin/notices/{id} |
| 자주 묻는 질문 | GET/POST /admin/faqs, PUT/DELETE /admin/faqs/{id} |
| 1:1 문의 | GET /admin/inquiries, PUT /admin/inquiries/{id}/answer |
| 작업 기록 | GET /admin/audit-logs |

## 검수 흐름

초안 → 검수 완료 → 게시. 화면에서는 단계를 건너뛰지 못하게 했다(여러 건 한꺼번에 바꿀 때도 단계가 맞는 것만 바꾼다).
게시 중인 문장을 고치면 서버가 새 버전(초안)을 만들고, 새 버전이 게시될 때까지 기존 버전이 앱에 나간다.
