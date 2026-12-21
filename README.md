# 갓생사주 (saju-app)

사주·오늘의 운세·토정비결·신년운세·궁합·타로·꿈해몽을 보는 모바일 앱 **갓생사주**의 모노레포입니다.
정확한 만세력 엔진 위에 서버가 풀이를 만들고, 앱은 서버 결과만 보여 줍니다.

- 운영 서버: https://saju.datawings.co.kr (API `/api/v1`, 약관 `/legal/terms`, 개인정보 `/legal/privacy`)
- 안드로이드 시험 APK: GitHub Releases `android-alpha` (앱 안에서 바로 업데이트)

## 구조

```
saju-app/
├─ apps/
│  ├─ mobile/            # 사용자 앱 (Flutter, Riverpod·go_router). 계산 없이 서버 결과만 표시
│  └─ admin/             # 운영자 웹 (Next.js): 회원·문장 검수·결제·사업자 정보·약관
├─ server/               # API 서버 (FastAPI, PostgreSQL, Alembic). 풀이 문장은 server/content/*.csv
│  └─ app/legal/         # 약관·개인정보·환불 정책 본문({{칸}}은 운영자 웹 > 사업자 정보에서 채움)
├─ packages/
│  └─ saju_engine/       # 만세력 엔진 (순수 Python): 사주 여덟 글자·절기·대운
├─ infra/                # docker-compose(개발·휴대폰 시험·운영), setup-prod.sh·update-prod.sh·backup-prod.sh
└─ docs/                 # 운영 안내서와 규칙 결정서
```

```
휴대폰 앱(Flutter) ──HTTPS──▶ API 서버(FastAPI) ──▶ PostgreSQL
                                   │  ├─ saju_engine(만세력 계산)
운영자 웹(Next.js) ──HTTPS──▶      │  ├─ 구글 플레이 결제 확인·환불 동기화
                                   │  ├─ Firebase 알림(오전·오후 운세)
                                   │  └─ Claude API(AI 사주 상담, 동의한 회원만)
```

## 배포와 업데이트

| 하는 일 | 방법 |
|---|---|
| 처음 서버 올리기 | [docs/deploy-company-server.md](docs/deploy-company-server.md) (`infra/setup-prod.sh`) |
| 코드 바꾼 뒤 서버 반영 | 서버에서 `sudo bash infra/update-prod.sh` (DB 표 바뀜은 자동 적용, 매일 백업·탈퇴 정리 cron) |
| 시험 APK 만들기 | GitHub Actions `android-apk` 실행 → Releases `android-alpha`, 안내 [docs/phone-test.md](docs/phone-test.md) |
| 플레이스토어용 AAB | [docs/android-release.md](docs/android-release.md) (서명 키, 스토어 빌드에서는 시험용 표시가 숨겨짐) |
| 아이폰 | [docs/ios-release.md](docs/ios-release.md) |

## 운영 안내서

- 결제·포인트·환불: [docs/billing.md](docs/billing.md)
- 약관·개인정보·사업자 정보: [docs/legal.md](docs/legal.md), 스토어 문구 [docs/store-listing.md](docs/store-listing.md)
- 간편 로그인(카카오·구글): [docs/social-login.md](docs/social-login.md)
- AI 사주 상담 켜기: [docs/ai-chat.md](docs/ai-chat.md)
- 오운완 출석 이벤트: [docs/ounwan.md](docs/ounwan.md), 앱 안 업데이트: [docs/in-app-update.md](docs/in-app-update.md)
- 만세력 규칙 결정: [docs/engine-decisions.md](docs/engine-decisions.md)

## 개발

```bash
# 만세력 엔진
cd packages/saju_engine && pip install -e ".[dev]" && pytest -q
python -m saju_engine 1990-05-15 14:30 M

# 서버
cd server && pip install -e ../packages/saju_engine -e ".[dev]" && pytest -q

# 앱 (Flutter 3.50.1)
cd apps/mobile && flutter test
```

자세한 실행 방법은 [server/README.md](server/README.md), [apps/mobile/README.md](apps/mobile/README.md)를 보세요.
