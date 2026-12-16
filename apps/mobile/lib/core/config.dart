import 'package:flutter/foundation.dart' show kReleaseMode;

/// 앱 설정. 빌드할 때 --dart-define 으로 바꾼다.
///
///   flutter run --dart-define=API_BASE_URL=https://staging.example.com/api/v1
class AppConfig {
  /// 기본값은 내 컴퓨터에서 띄운 개발 서버.
  /// 안드로이드 에뮬레이터에서는 http://10.0.2.2:8000/api/v1 을 넘겨야 한다.
  static const apiBaseUrl =
      String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:8000/api/v1');

  /// "서버 주소 (시험용)" 화면을 보일지. 개발(debug) 빌드에서는 보이고, 출시용(release) 빌드에서는 숨긴다.
  /// 출시용으로 만들면서도 시험하려면 --dart-define=SHOW_SERVER_SETTING=true 를 넘긴다.
  /// 숨겼을 때는 예전에 기기에 저장한 주소도 쓰지 않고 늘 빌드할 때 넣은 주소(apiBaseUrl)로 붙는다.
  static const showServerSetting = bool.fromEnvironment('SHOW_SERVER_SETTING', defaultValue: !kReleaseMode);

  /// 카카오 로그인: 카카오 개발자 > 내 애플리케이션 > 앱 키의 "네이티브 앱 키". 비우면 카카오 버튼을 숨긴다.
  static const kakaoNativeAppKey = String.fromEnvironment('KAKAO_NATIVE_APP_KEY');

  /// 구글 로그인: 구글 클라우드(Firebase) 프로젝트의 "웹 애플리케이션" OAuth 클라이언트 ID. 비우면 구글 버튼을 숨긴다.
  /// 서버의 SAJU_GOOGLE_CLIENT_IDS 와 같은 값이어야 한다.
  static const googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

  /// 설치용 APK 를 만든 순번(GitHub Actions 실행 번호). 어느 APK 가 깔렸는지 설정 화면에서 확인한다.
  static const appBuild = String.fromEnvironment('APP_BUILD', defaultValue: '개발');

  /// 앱 안에서 바로 업데이트하기(lib/core/app_update.dart). 설치용 APK 를 만들 때만 켠다(SELF_UPDATE=true).
  /// 플레이스토어용(AAB)은 끈다: 스토어 앱은 스스로 업데이트하면 안 된다(구글 정책).
  static const selfUpdate = bool.fromEnvironment('SELF_UPDATE');

  /// 최신 버전 정보(version.json) 주소. GitHub Actions 가 Releases 의 android-alpha 에 올린다.
  static const updateManifestUrl = String.fromEnvironment('UPDATE_MANIFEST_URL');

  /// 앱 이름. 바꿀 때는 AndroidManifest.xml 의 android:label, ios Info.plist 의 CFBundleDisplayName 도 같이.
  /// 약관 본문의 앱 이름은 운영자 웹 > 사업자 정보·약관에서 바꾼다.
  static const appName = '갓생사주';

  /// 문의 메일 주소. 비워 두면 운영자 웹 > 사업자 정보의 고객센터 이메일을 쓴다.
  static const supportEmail = String.fromEnvironment('SUPPORT_EMAIL');

  /// 서버와 같은 값(server/app/core/config.py). 화면에서 먼저 막고, 최종 판단은 서버가 한다.
  static const minSignupAge = 14;
  static const maxProfiles = 10;
}
