# 사주 앱 (Flutter)

1차 내부 알파용 모바일 앱. 계산은 하지 않고 서버(`server/`)가 준 결과만 보여 준다.

- Flutter 3.50 · Riverpod 3 · go_router · dio
- 하단 탭 5개(홈·사주·운세·궁합·마이), 계획서의 1차 화면 12개 + 궁합

## 화면

| 구분 | 화면 | 파일 |
|---|---|---|
| 시작 | 스플래시 → 온보딩 3장 → 가입/로그인 | `lib/features/start/` |
| 시작 | 첫 프로필 입력(양/음력, 윤달, 날짜 휠, 시간 "모름") | `lib/features/profile/` |
| 홈 | 프로필 전환 칩, 오늘의 운세 카드, 분야 바로가기 4개, AI "곧 출시" | `lib/features/home/` |
| 사주 | 원국(4주 8자·오행 색+한자·한글), 오행 분포, 일간 설명 | `lib/features/saju/` |
| 사주 | 십성·지장간 상세 + 용어 설명 시트, 대운(가로 스크롤, 지금 대운 강조) | 〃 |
| 운세 | 오늘·주간·월간·신년 탭, 날짜 이동, 같은 카드 재사용. 신년운세는 한 해 주제와 1~12월 흐름(홈 바로가기) | `lib/features/fortune/` |
| 띠·별자리 | 홈 바로가기 → 12띠·12별자리, 내 것(사주의 연지·양력 생일)을 맨 위에 강조, 날짜 이동 | `lib/features/zodiac/` |
| 타로 | 홈 바로가기 → 오늘의 카드(하루 고정)·세 장 뽑기, 눌러서 뒤집기, 카드 그림은 앱이 그림 | `lib/features/tarot/` |
| 꿈해몽 | 홈 바로가기 → 키워드 검색, 분류(동물·사람·자연·물건·행동·장소), 눌러서 풀이 펼치기 | `lib/features/dream/` |
| 공유 | 운세·궁합·오늘의 타로 → 공유 버튼 → 그림 미리 보기 → 이미지(PNG)로 보내기(share_plus). 생년월일은 그림에 넣지 않음 | `lib/features/share/` |
| 토정비결 | 홈 바로가기 → 괘·한 해 풀이·계절별 흐름, 해 바꾸기, 괘를 뽑은 방법 | `lib/features/tojeong/` |
| 궁합 | 나·상대·관계(연인·부부·가족·친구·사업) 고르기, 상대 바로 추가, 최근 본 궁합 | `lib/features/compat/` |
| 궁합 | 결과: 점수·등급·요약, 두 사람 일간·띠, 잘 맞는 점·맞춰 갈 점, 산출 기준, 삭제 | 〃 |
| 고객센터 | 마이 > 고객센터: 자주 묻는 질문(분류별 펼침), 1:1 문의 남기기·목록·답변 보기·삭제 | `lib/features/my/support_screens.dart` |
| 마이 | 프로필 관리(최대 10), 설정(약관·로그아웃·탈퇴), 공지·문의 | `lib/features/my/` |

### 정해 둔 동작

- **시간 모름 + 절입일**: 서버 결과의 `ambiguity` 가 있으면 사주 화면 맨 위에 "월주가 두 가지예요" 카드를 띄우고
  절입 전·후 후보를 나란히 보여 준다. 표는 정오 기준 값(엔진 기본값)이며, 월주 칸에 `*` 표시.
- **음력 입력**: 2050년 11월 18일까지만(엔진의 음력 자료 한계). 화면에서 먼저 막고 서버도 거절한다.
- **운세 문장이 없을 때**(`text: null`): 점수·등급은 그대로 보이고, 문장 자리에 등급별 임시 한 줄
  ("무난한 흐름이에요. 자세한 풀이는 준비 중이에요.")을 보여 준다. 검수 문장이 들어오면 앱 수정 없이 바뀐다.
- **토큰**: 기기 보안 저장소에 둔다. access 가 만료되면 refresh 로 한 번 바꿔 다시 보내고,
  여러 요청이 동시에 만료돼도 refresh 는 한 번만 한다(서버는 이미 쓴 refresh 를 탈취로 보고 모두 끊기 때문).

## 실행

```bash
# 1) API 서버 (PostgreSQL 없이 화면 개발만 할 때)
cd server && pip install -e ../packages/saju_engine -e ".[dev]"
python ../apps/mobile/tool/dev_api.py /tmp/saju-dev.db

# 2) 앱
cd apps/mobile
flutter pub get
flutter run                                                          # iOS 시뮬레이터·웹: localhost
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1   # 안드로이드 에뮬레이터
```

`--dart-define` 으로 바꿀 수 있는 값: `API_BASE_URL`, `SUPPORT_EMAIL`(문의 메일, 아직 없음).

서버 주소는 앱 안에서도 바꿀 수 있다(로그인 화면 아래 또는 마이 → 설정 → 서버 주소, 기기에 저장). 주소를 바꾸면 이전 서버의 로그인은 지운다.

### 실제 휴대폰(안드로이드)

`.github/workflows/android-apk.yml` 이 release APK 를 만든다(PR·main 은 Artifacts, 직접 실행하면 Releases 의 `android-alpha` 에도).
서명은 아직 debug 키, 같은 와이파이의 http 서버에 붙도록 `usesCleartextTraffic` 을 켜 두었다(출시 전 끄기).
따라 하기 안내: [docs/phone-test.md](../../docs/phone-test.md)

## 검사

```bash
flutter analyze
flutter test                                                        # 서버 없이(fixture 사용)
LIVE_API=http://127.0.0.1:8000/api/v1 flutter test test/live_api_test.dart   # 실제 서버와 계약 확인
```

`test/fixtures/*.json` 은 실제 서버에서 받은 응답이다. 서버 응답 형식이 바뀌면 다시 받아 둔다.

## 아직 정하지 않은 것(가정)

- 앱 이름·아이콘: 임시로 "사주". 2차 디자인에서 정한다.
- 약관·개인정보 처리방침 본문: 자리만 있음(법무 검토 중).
- 로그아웃: 서버에 로그아웃 API 가 없어 기기 토큰만 지운다. refresh 토큰은 30일 뒤 만료.
- 일간 한 줄 설명·십성 뜻풀이(`lib/core/ganji.dart`): 초안. 명리 전문가 검토 필요.
- 오행 색: 계획서대로 목 초록·화 빨강·토 노랑·금 흰색·수 남색. 색만으로 구분하지 않게 한자·한글을 함께 쓴다.
