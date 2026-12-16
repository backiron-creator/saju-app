# 카카오·구글 간편 로그인

앱 로그인·회원가입 화면 맨 위에 **카카오로 시작하기**, **Google로 시작하기** 버튼이 생겨요.
처음 온 사람은 생년월일(만 14세 확인)과 약관 동의만 한 번 받고 바로 가입돼요. 이메일·비밀번호 가입도 그대로 있어요.

키를 넣기 전까지는 버튼이 보이지 않아요(지금 앱과 똑같이 동작). 카카오와 구글은 따로 켤 수 있어요.

> 먼저 [출시용 서명 키](android-release.md)를 넣어 두세요. 카카오·구글은 앱의 서명 키 지문으로 "우리 앱이 맞는지" 확인해서,
> 키가 바뀌면 다시 등록해야 해요.

## 서명 키 지문 확인하기

Actions → android-apk 의 최근 실행을 열면 요약(Summary)에 두 줄이 나와요.

- `이 키의 SHA-1: AB:CD:...` → 구글(Firebase)에 등록
- `카카오 키 해시: abc...=` → 카카오에 등록

플레이스토어에 올린 뒤에는 구글이 한 번 더 서명해요. **플레이 콘솔 → 테스트 및 출시 → 앱 무결성 → 앱 서명** 에 있는
"앱 서명 키 인증서"의 SHA-1 도 똑같이 등록해야 스토어에서 받은 앱에서도 로그인이 돼요.
카카오 키 해시는 SHA-1 을 다른 모양(base64)으로 바꾼 값이에요. 플레이 앱 서명 키의 SHA-1 을 알려 주시면 카카오 키 해시로 바꿔 드릴게요.

## 카카오 (15분)

1. https://developers.kakao.com 에 카카오 계정으로 로그인 → **내 애플리케이션 → 애플리케이션 추가하기**
   - 앱 이름 `갓생사주`, 회사명은 사업자 이름(없으면 개인 이름), 카테고리 "라이프스타일"
2. 만든 앱을 열고 **앱 키** 화면에서 두 가지를 적어 둡니다.
   - **네이티브 앱 키** → 앱에 넣을 값
   - 화면 위쪽의 **앱 ID**(숫자) → 서버에 넣을 값
3. **플랫폼 → Android 플랫폼 등록**
   - 패키지명: `app.saju.saju_app`
   - 키 해시: 위에서 확인한 카카오 키 해시(시험용 APK 키, 플레이 앱 서명 키 둘 다, 줄바꿈으로 여러 개)
4. **카카오 로그인 → 활성화 설정 ON**
5. (선택) **동의항목 → 카카오계정(이메일)** 을 "선택 동의"로. 이메일은 비즈 앱 전환이 필요할 수 있어요. 없어도 가입은 돼요.

## 구글 (10분, 아침 알림에 쓰는 Firebase 프로젝트 그대로)

1. https://console.firebase.google.com → 갓생사주 프로젝트 → 톱니바퀴 **프로젝트 설정 → 일반 → 내 앱(Android `app.saju.saju_app`)**
   → **디지털 지문 추가** 로 SHA-1 을 넣습니다(시험용 APK 키, 플레이 앱 서명 키 둘 다).
2. 왼쪽 **빌드 → Authentication → 시작하기 → 로그인 방법 → Google → 사용 설정 → 저장**
3. 같은 화면 Google 항목을 다시 열어 **웹 SDK 구성 → 웹 클라이언트 ID**(`....apps.googleusercontent.com`)를 복사해 둡니다 → 서버에 넣을 값
4. 프로젝트 설정에서 **google-services.json 을 다시 내려받아** GitHub 비밀값 `GOOGLE_SERVICES_JSON` 을 새 내용으로 바꿉니다.
   (새 파일에는 웹 클라이언트 ID 가 들어 있어서, 앱은 그걸 자동으로 써요.)

## 값 넣기

**앱(GitHub)**: 저장소 Settings → Secrets and variables → Actions → **Variables** 탭 → New repository variable

| Name | Value |
|---|---|
| `KAKAO_NATIVE_APP_KEY` | 카카오 네이티브 앱 키 |

(구글은 google-services.json 을 바꾸면 끝이에요. 따로 넣고 싶으면 `GOOGLE_SERVER_CLIENT_ID` 변수에 웹 클라이언트 ID)

**서버**: 회사 서버의 `infra/.env` 맨 아래에 두 줄을 더하고 `sudo bash infra/update-prod.sh`

```
SAJU_KAKAO_APP_ID=카카오 앱 ID(숫자)
SAJU_GOOGLE_CLIENT_IDS=웹 클라이언트 ID
```

그다음 Actions → android-apk → Run workflow 로 새 APK 를 만들어 설치하면 버튼이 보여요.

## 어떻게 동작하나 (개발자용)

- 앱: `lib/core/social_login.dart` 가 카카오 SDK(`kakao_flutter_sdk_user`, 카카오톡 → 실패 시 카카오 계정 웹 로그인)와
  `google_sign_in` 7(Credential Manager)로 토큰을 받아 `POST /api/v1/auth/social` 로 보낸다.
  키는 `--dart-define=KAKAO_NATIVE_APP_KEY`, `GOOGLE_SERVER_CLIENT_ID`. 카카오 리다이렉트 scheme 은 gradle `manifestPlaceholders`.
- 서버: `app/services/social.py` 가 카카오는 `access_token_info` 의 app_id 가 `SAJU_KAKAO_APP_ID` 인지,
  구글은 ID 토큰 서명(구글 공개 키)과 aud 가 `SAJU_GOOGLE_CLIENT_IDS` 인지 확인한다.
  연결은 `social_accounts`(0010). 처음이면 404 `SIGNUP_REQUIRED` → 앱이 생년월일·동의를 받아 다시 보낸다.
- 확인된 이메일이 이메일 가입 회원과 같으면 새 계정을 만들지 않고 409 `EMAIL_TAKEN`(이메일로 로그인 안내).
  이메일이 없으면 `kakao-…@social.invalid` 임시 주소로 만든다(로그인에는 안 쓰임).
- 탈퇴하면 연결을 바로 지워 같은 카카오·구글 계정으로 다시 가입할 수 있다.
