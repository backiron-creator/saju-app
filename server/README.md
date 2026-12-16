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

컨테이너로 한 번에(휴대폰 시험용, PostgreSQL 포함): `docker compose -f infra/docker-compose.server.yml up -d --build`.
이미지는 `server/Dockerfile`(저장소 맨 위에서 빌드), 켤 때 `alembic upgrade head` 후 `PORT`(기본 8000)로 뜬다.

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
| DELETE | /profiles/{id} | 삭제(결과·캐시·궁합·보관함 저장본 함께) |
| GET | /profiles/{id}/saju | 사주 결과 전체 |
| GET | /profiles/{id}/fortunes?period=day\|week\|month\|year&date=YYYY-MM-DD | 운세(점수·등급·검수 문장) |
| GET | /dreams?q=&category= | 꿈해몽 검색(로그인 없이). q 는 낱말이나 문장("앞산에 불이 난 꿈"), 응답 words=알아본 꿈, items[].match=direct/related/text. 게시된 콘텐츠 분류 dream, 키 `dream:<분류>:<키워드>` |
| GET | /tarot/today | 오늘의 타로 카드 한 장(사용자·날짜로 고정) |
| POST | /tarot/draw | 타로 세 장(과거·현재·미래), 매번 새로 섞음. 역방향 30% |
| GET | /zodiac?date=YYYY-MM-DD | 띠·별자리 운세 12칸씩(로그인 없이). 띠는 일진과 띠의 합·충, 별자리는 달이 있는 자리와의 각도 |
| GET | /zodiac/weekly?date= | 이번 주(월~일) 12띠·12별자리 순위(로그인 없이). 날마다 등급(좋음 3·보통 2·조심 1)을 더함. 말은 `app/rules/zodiac_weekly.json` |
| GET | /family/today | 내가 등록한 사람들의 오늘 운세를 총운 순서로(1등 안내·응원 한마디·카톡 공유 글) |
| GET·PUT·DELETE | /profiles/{id}/diary, /profiles/{id}/diary/{날짜} | 운세 일기: "오늘 운세 맞았나요?"(yes·some·no)·기분·메모, 달별 적중률·연속 기록. 지난 30일까지 |
| GET | /profiles/{id}/taeil?purpose=&start=&days= | 중요한 날 고르기(이사·계약·면접·데이트·결혼·개업·여행). 좋은 날 5개·피할 날 3개·날짜별 점수. 유료 항목 taeil(사람·목적마다). 규칙 `app/rules/taeil.json` |
| GET·POST·DELETE | /wishes/board, /wishes, /wishes/{id}/fulfilled, /wishes/{id} | 소원 빌기·부적 꾸미기. 시즌(설날·대보름·추석·수능·새해) 한정 부적, 유료 부적은 포인트(kind=wish), 하루 3개. 규칙 `app/rules/wishes.json` |
| GET | /profiles/{id}/tojeong?year=YYYY | 토정비결: 144괘 중 하나, 계산 근거, 한 해 풀이·계절별 흐름(검수 문장). 작괘법은 docs/engine-decisions.md |
| POST | /compatibility | 두 프로필 궁합(관계 유형: lover·spouse·family·friend·business). 같은 조합이면 다시 계산해 같은 결과 한 줄 |
| GET | /compatibility | 내가 본 궁합 목록(최근 순) |
| GET | /compatibility/{id} | 궁합 결과(지금 프로필·규칙으로 다시 계산) |
| DELETE | /compatibility/{id} | 궁합 결과 삭제 |
| POST | /saved | 보관함에 저장. 운세 `{kind:"fortune", profile_id, period, fortune_date}` 또는 궁합 `{kind:"compat", compatibility_id}`. 저장 당시 결과를 그대로 보관(최대 200개) |
| GET | /saved | 보관함 목록(최근 순, 제목·부제만) |
| GET | /saved/{id} | 저장한 결과(snapshot: 운세·궁합 응답과 같은 모양) |
| DELETE | /saved/{id} | 보관함에서 삭제 |
| GET | /faqs | 자주 묻는 질문 (로그인 불필요, 공개 중인 것만) |
| POST | /inquiries | 1:1 문의 남기기(분류·제목·내용, 하루 10건) |
| GET | /inquiries | 내 문의 목록(답변 포함) |
| GET | /inquiries/{id} | 내 문의 하나 |
| DELETE | /inquiries/{id} | 내 문의 지우기 |
| GET | /notices | 공지 목록 (로그인 불필요) |
| GET | /admin/me | 운영자 계정 확인 (운영자) |
| GET | /admin/fortune-rules | 운세 문장 키 재료: 분야·십성·등급·기간 (운영자) |
| GET | /admin/contents | 콘텐츠 목록·검색 (운영자) |
| GET | /admin/contents/{id} | 콘텐츠 하나 (운영자) |
| POST | /admin/contents | 콘텐츠 초안 등록 (운영자) |
| PUT | /admin/contents/{id} | 문장 수정·검수 상태 변경 (운영자) |
| POST | /admin/contents/publish-all | 분류+검색어에 맞는 초안·검수 완료 문장을 한꺼번에 게시, 작업 기록 `content.publish_all:<건수>` (운영자) |
| GET | /admin/notices | 숨긴 것까지 공지 전체 (운영자) |
| POST | /admin/notices | 공지 등록 (운영자) |
| PUT | /admin/notices/{id} | 공지 수정·숨기기·고정 (운영자) |
| DELETE | /admin/notices/{id} | 공지 삭제 (운영자) |
| GET | /admin/audit-logs | 운영자 작업 기록 (운영자) |
| GET·POST | /admin/faqs | FAQ 전체(숨김 포함)·등록 (운영자) |
| PUT·DELETE | /admin/faqs/{id} | FAQ 수정·숨기기·순서·삭제 (운영자) |
| GET | /admin/inquiries?status=open\|answered | 문의 목록(답변 대기는 오래된 것부터, 가입 이메일 포함) (운영자) |
| PUT | /admin/inquiries/{id}/answer | 문의 답변 달기·고치기 (운영자) |
| GET | /admin/users?q=&status= | 회원 목록(이메일 검색, 프로필 수) (운영자) |
| GET | /admin/users/{id} | 회원 상세: 프로필(생년월일 없이)·동의·이용 수. 열 때마다 작업 기록 `user.view` (운영자) |
| GET | /admin/stats | 첫 화면 현황: 회원·최근 14일 가입(한국 날짜)·궁합·보관함·답변 대기 문의 (운영자) |

운영자 웹은 `apps/admin` ([README](../apps/admin/README.md)). 운영 이미지(`server/Dockerfile`)는 운영자 웹을 정적 파일로 만들어
`/srv/admin-web` 에 넣고, API 서버가 같은 주소의 `/admin/` 으로 내보낸다(`SAJU_ADMIN_DIR`, 없으면 꺼짐).

## 운세

`app/services/fortune.py` 와 가중치 표 `app/rules/fortune_weights.json`(초안, 전문가와 조정).

- 기간 간지: 오늘 = 일진, 주간 = 월~일 7일 일진 평균, 월간 = 그달 15일 정오의 월주(월건), 연간 = 그해 연주(세운)
- 분야별 점수 = 50 + 십성 가중치 + (원국 지지와의 육합·충·형·파·해 가중치 × 궁위 배수), 0~100
- 등급: 65 이상 상, 45 미만 하, 나머지 중
- 콘텐츠 키: `daily:식신:재물:상`, `monthly:…`, `yearly:…`, 주간은 `weekly:재물:상`. 변형은 키 뒤에 `:1`, `:2` …
- 같은 키 변형이 여럿이면 hash(프로필 + 기간 + 분야)로 고름 → 다시 열어도 같음
- 월간·연간 전용 문장이 없으면 같은 십성·분야·등급의 daily 문장을 씀. 문장이 아예 없으면 `text: null`
- 연간(앱의 '신년운세')은 `theme`(그해 세운 십성의 한 해 주제, `yearly_theme:<십성>`)과 `months`(양력 1~12월, 그달 15일 월건 기준.
  점수 = 월운 70% + 세운 총운 30%, 문장 키 `yearly_month:<십성>:<등급>`)를 함께 준다. 다른 기간은 둘 다 null
- `fortune_cache` 에 점수를 저장하고, 원국이나 가중치 버전이 바뀌면 다시 계산

## 운영 도구

```bash
python -m app.cli make-admin admin@example.com        # 가입한 계정을 운영자로
python -m app.cli import-contents contents.csv        # category,key,body CSV 를 draft 로 넣기
```

운세 문장 초안은 `content/fortune_drafts.csv` 에 있다(오늘의 운세 십성 10 × 분야 5 × 등급 3 × 3개 = 450개, 주간 분야 5 × 등급 3 × 3개 = 45개).
토정비결 풀이 초안은 `content/tojeong_drafts.csv`(144개), 띠·별자리 초안은 `content/zodiac_drafts.csv`(72개), 타로 초안은 `content/tarot_drafts.csv`(78장 × 정·역 = 156개), MBTI × 사주 × 타로 초안은 `content/mbti_drafts.csv`(84개, 키 mbti_*, 규칙 `app/rules/mbti.json`), 꿈해몽 초안은 `content/dream_drafts.csv`(6분류 275개, 분류 dream). 원고는 `content/dream_src/`(분류별 .txt + 검색용 비슷한 말 사전 words.txt), 고친 뒤 `python content/dream_src/build.py` 로 CSV 와 `app/rules/dream_words.json` 을 다시 만든다.
운영자 웹 '운세 문장'에서 분류를 '꿈해몽(dream)'으로 바꾸면 꿈풀이를 검수·게시하거나 새로 추가할 수 있다(키 dream:<분류>:<키워드>). 신년운세 초안은 `content/newyear_drafts.csv`(한 해 주제 10 + 연간 십성 10 × 분야 5 × 등급 3 = 150 + 달별 십성 10 × 등급 3 = 30, 모두 190개).
`python -m app.cli import-contents content/fortune_drafts.csv` 로 넣으면 모두 draft 로 들어가고, 이미 있는 키는 건너뛴다.
운영자 웹에서 검수 → 게시해야 앱에 나온다. 월간·연간은 전용 문장이 없으면 같은 칸의 daily 문장을 쓰므로, daily 문장에는 '오늘'처럼 기간을 가리키는 말을 쓰지 않는다.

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
