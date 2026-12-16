import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart' as kakao;

import 'config.dart';

/// 간편 로그인 방식. 서버 /auth/social 의 provider 값과 같다.
enum SocialProvider { kakao, google }

/// 처음 간편 로그인한 사람이 약관 동의·생년월일을 넣는 동안 들고 있는 값
class SocialPending {
  const SocialPending(this.provider, this.token);
  final SocialProvider provider;
  final String token;
}

/// 카카오·구글 SDK 로 토큰을 받는다. 사용자가 취소하면 null.
/// 키(빌드할 때 --dart-define)가 없으면 그 버튼을 숨긴다. 따라 하는 법: docs/social-login.md
class SocialAuth {
  bool get kakaoEnabled => AppConfig.kakaoNativeAppKey.isNotEmpty;
  bool get googleEnabled => !kIsWeb && AppConfig.googleServerClientId.isNotEmpty;
  bool get anyEnabled => kakaoEnabled || googleEnabled;

  bool _googleReady = false;

  /// 앱 시작 때 한 번(main). 키가 없으면 아무것도 안 한다.
  static void init() {
    if (AppConfig.kakaoNativeAppKey.isNotEmpty) kakao.KakaoSdk.init(nativeAppKey: AppConfig.kakaoNativeAppKey);
  }

  Future<String?> token(SocialProvider p) => p == SocialProvider.kakao ? _kakao() : _google();

  /// 카카오톡이 깔려 있으면 카카오톡으로, 아니면(또는 실패하면) 카카오 계정 웹 로그인으로.
  Future<String?> _kakao() async {
    try {
      if (await kakao.isKakaoTalkInstalled()) {
        try {
          return (await kakao.UserApi.instance.loginWithKakaoTalk()).accessToken;
        } on PlatformException catch (e) {
          if (e.code == 'CANCELED') return null; // 사용자가 취소
        }
      }
      return (await kakao.UserApi.instance.loginWithKakaoAccount()).accessToken;
    } on PlatformException catch (e) {
      if (e.code == 'CANCELED') return null;
      rethrow;
    } on kakao.KakaoAuthException catch (e) {
      if (e.error == kakao.AuthErrorCause.accessDenied) return null;
      rethrow;
    }
  }

  Future<String?> _google() async {
    final g = GoogleSignIn.instance;
    if (!_googleReady) {
      await g.initialize(serverClientId: AppConfig.googleServerClientId);
      _googleReady = true;
    }
    try {
      final account = await g.authenticate();
      return account.authentication.idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  /// 로그아웃할 때 SDK 쪽 로그인도 지워, 다음에 다른 계정을 고를 수 있게 한다.
  Future<void> signOut() async {
    try {
      if (kakaoEnabled) await kakao.UserApi.instance.logout();
    } catch (_) {}
    try {
      if (googleEnabled && _googleReady) await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }
}

final socialAuthProvider = Provider<SocialAuth>((ref) => SocialAuth());
