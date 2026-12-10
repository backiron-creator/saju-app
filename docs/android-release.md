# 안드로이드 출시용 빌드와 서명 키

지금까지 설치 파일(APK)은 빌드할 때마다 바뀌는 개발용 키로 서명돼서, 새 버전을 깔려면 앱을 지워야 했어요.
**출시용 고정 키(업로드 키)** 를 한 번 만들어 GitHub 비밀값에 넣으면

- 앞으로 나오는 APK 는 앱을 지우지 않고 **덮어 설치**돼요(로그인·설정 유지).
- 플레이스토어에 올리는 파일(**AAB**)도 같은 키로 서명돼 바로 올릴 수 있어요.
- 출시용 앱에는 "서버 주소 (시험용)" 화면이 나오지 않고, 늘 운영 서버(https://saju.datawings.co.kr)에 붙어요.

> 키를 넣은 뒤 처음 한 번만은 예전(개발용 키) 앱을 지우고 새로 깔아야 해요. 그 다음부터는 덮어 설치됩니다.

## 1. 키 만들기 (윈도우 PC, 5분)

1. **Docker Desktop** 을 켭니다(서버 켤 때 쓰던 그 프로그램).
2. 시작 메뉴에서 **PowerShell** 을 엽니다(관리자 아니어도 돼요).
3. 아래 한 줄을 붙여 넣고 Enter:

   ```powershell
   irm https://raw.githubusercontent.com/backiron-creator/saju-app/main/apps/mobile/tool/make-upload-key.ps1 | iex
   ```

   처음엔 Docker 가 자바 이미지를 받느라 1~2분 걸려요. 끝나면 **문서\GatsaengSaju-SigningKey** 폴더가 열려요.
   - `gatsaeng-upload.jks` : 키 파일
   - `password.txt` : 키 비밀번호
   - `ANDROID_KEYSTORE_BASE64.txt` : GitHub 에 붙여 넣을 긴 글자
4. **이 폴더를 꼭 백업하세요**(USB, 개인 클라우드 등 두 곳). 잃어버리면 플레이 콘솔에 키 재설정을 요청해야 해서 며칠 걸려요.
   절대 다른 사람에게 보내거나 저장소에 올리지 마세요.

## 2. GitHub 비밀값 넣기

저장소 **Settings → Secrets and variables → Actions → New repository secret** 에서 두 개를 만듭니다.
(바로 가기: https://github.com/backiron-creator/saju-app/settings/secrets/actions/new)

| Name | Secret 칸에 넣을 것 |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | `ANDROID_KEYSTORE_BASE64.txt` 를 메모장으로 열어 전부 복사(Ctrl+A, Ctrl+C) |
| `ANDROID_KEYSTORE_PASSWORD` | `password.txt` 의 내용 |

## 3. 빌드하기

**Actions → android-apk → Run workflow** 를 누르면(기존과 같음) 끝난 실행 아래 **Artifacts** 에 두 가지가 생겨요.

- `saju-android-apk` : 휴대폰에 바로 까는 파일(덮어 설치됨). 지금처럼 Releases 의 android-alpha 에도 올라가요.
- `saju-android-aab` : 플레이 콘솔에 올리는 파일(`gatsaeng-saju-번호.aab`).

실행 화면의 요약(Summary)에 "서명: 출시용 고정 키" 라고 나오면 제대로 된 거예요.
"개발용(debug) 키" 라고 나오면 비밀값 이름이 틀렸는지 확인하세요.
시험할 때 서버 주소 화면이 필요하면 Run workflow 에서 "서버 주소 화면 보이기" 를 켜면 돼요.

## 4. 플레이 콘솔에 올릴 때

- 앱 만들기 → 앱 이름 "갓생사주", 기본 언어 한국어(대한민국), 무료 앱(인앱 상품 있음).
- **Play 앱 서명** 은 기본값(Google 이 관리)을 그대로 두세요. 우리 키는 "업로드 키" 로 쓰여요.
- 테스트 → 내부 테스트 → 새 버전 만들기 → `.aab` 파일 올리기.
- 앱 고유 ID 는 `app.saju.saju_app` 이에요. 한 번 올리면 바꿀 수 없어요.
- 버전 번호(versionCode)는 GitHub 실행 번호라 빌드할 때마다 자동으로 올라가요. 화면에 보이는 버전은 `pubspec.yaml` 의 1.0.0.

## 개발자용 메모

- 서명 설정: `apps/mobile/android/app/build.gradle.kts`. 환경 변수 `ANDROID_KEYSTORE_PATH`/`ANDROID_KEYSTORE_PASSWORD`
  (별칭 기본 `upload`) 또는 `android/key.properties` 를 읽고, 없으면 debug 키로 서명한다.
- 서버 주소 화면: `AppConfig.showServerSetting` (`SHOW_SERVER_SETTING`, 기본은 debug 빌드만 true).
  꺼져 있으면 기기에 예전에 저장한 주소도 무시한다.
- `usesCleartextTraffic` 는 debug 매니페스트(src/debug)에만 있어 출시용은 https 만 쓴다.
