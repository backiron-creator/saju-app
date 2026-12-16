# 아이폰판(App Store) 준비 사항

아이폰판은 지금 코드(Flutter)를 그대로 쓰지만, 애플 쪽 계정과 몇 가지 추가 작업이 있어야 해요.
**맥(Mac)은 없어도 돼요.** GitHub 의 맥 빌드 서버(macOS runner)로 만들고 TestFlight 에 올릴 수 있어요.

## chule 님이 준비할 것

1. **Apple Developer Program 가입** — 연 99달러(원화 금액은 가입 화면에 표시), https://developer.apple.com/kr/programs/enroll/
   - 개인으로 가입: Apple 계정 2단계 인증만 있으면 돼요. 스토어에 판매자 이름이 개인 이름으로 나와요.
   - 회사(사업자)로 가입: **D-U-N-S 번호**가 필요해요(무료, 발급에 며칠~2주). 판매자 이름이 회사 이름으로 나와요.
     사업자등록을 할 예정이면 회사로 가입하는 걸 추천해요.
2. 가입이 끝나면 **App Store Connect → 사용자 및 액세스 → 통합 → App Store Connect API → 키 생성**(역할 "App Manager")
   - 받은 `.p8` 파일, 키 ID, 발급자 ID(Issuer ID)를 GitHub 비밀값으로 넣으면 제가 자동 빌드·업로드를 붙여요.
3. **유료 앱 계약·세금·은행 정보**(App Store Connect → 비즈니스) — 인앱 결제(포인트)를 팔려면 꼭 필요해요.
4. 아이폰 한 대(시험용, TestFlight 앱 설치).

## 제가 할 개발 작업 (계정이 생기면)

| 작업 | 이유 |
|---|---|
| 번들 ID `app.saju.sajuApp` 등록, 앱 아이콘·이름 반영(아이콘은 이미 만들어 둠) | 스토어 등록 |
| GitHub Actions 맥 빌드 + TestFlight 자동 업로드 | 맥 없이 빌드 |
| **Apple로 로그인** 추가 | 앱스토어 심사 지침 4.8: 카카오·구글 로그인을 넣으면 개인정보를 덜 받는 로그인(Apple로 로그인 등)도 함께 있어야 해요 |
| 카카오 로그인 iOS 설정(번들 ID 등록, URL 스킴) | 카카오 로그인 |
| 알림: Apple 푸시 키(APNs .p8)를 Firebase 에 등록, iOS Firebase 설정 | 아침 운세 알림 |
| 포인트 결제: App Store 상품 등록(안드로이드와 같은 4개), 서버에 애플 결제 확인(App Store Server API) 추가 | 인앱 결제 |
| 개인정보 "영양 성분표"(App Privacy) 답변, 심사용 시험 계정 | 심사 |

## 순서 추천

안드로이드를 먼저 플레이스토어에 내고(지금 진행 중), 반응을 본 뒤 아이폰판을 시작하는 걸 추천해요.
아이폰판 개발은 계정 준비 뒤 1~2주(심사 포함) 정도로 봐요.
