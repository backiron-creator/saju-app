import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// 휴대폰 알림(아침 운세). Firebase 설정값은 빌드할 때 --dart-define 으로 넣는다.
/// 공개 저장소라 google-services.json 은 커밋하지 않고, GitHub 비밀값 GOOGLE_SERVICES_JSON 에서
/// android-apk.yml 이 값을 꺼내 넘긴다. 값이 없으면 알림 기능만 꺼진 채로 앱이 돈다.
class FirebaseConfig {
  static const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');

  static bool get present => apiKey.isNotEmpty && appId.isNotEmpty && senderId.isNotEmpty && projectId.isNotEmpty;
}

/// 앱을 켜 둔 채로 받은 알림. 안드로이드는 이때 알림창에 띄우지 않으므로 앱 안 배너로 보여 준다.
class ForegroundPush {
  const ForegroundPush(this.title, this.body, this.route);
  final String title, body;
  final String? route;
}

abstract class PushService {
  /// 이 앱(빌드)에서 알림을 쓸 수 있는지. Firebase 설정이 없거나 안드로이드가 아니면 false.
  Future<bool> available();

  /// 알림 권한을 묻는다(안드로이드 13 이상). 허락하면 true.
  Future<bool> requestPermission();

  /// 이 휴대폰의 등록 토큰. 서버가 이 토큰으로 알림을 보낸다.
  Future<String?> token();

  Stream<String> get onTokenRefresh;

  /// 사용자가 알림을 눌러 앱을 열면 이동할 화면 경로(예: /fortune).
  Stream<String> get onOpenRoute;

  /// 앱이 꺼진 상태에서 알림을 눌러 켜졌을 때의 경로.
  Future<String?> initialRoute();

  /// 앱이 화면에 떠 있을 때 받은 알림.
  Stream<ForegroundPush> get onForeground;
}

class FirebasePushService implements PushService {
  Future<bool>? _ready;

  Future<bool> _init() => _ready ??= () async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android || !FirebaseConfig.present) return false;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: const FirebaseOptions(
            apiKey: FirebaseConfig.apiKey,
            appId: FirebaseConfig.appId,
            messagingSenderId: FirebaseConfig.senderId,
            projectId: FirebaseConfig.projectId,
          ),
        );
      }
      return true;
    } catch (e) {
      debugPrint('Firebase 시작 실패: $e');
      return false;
    }
  }();

  @override
  Future<bool> available() => _init();

  @override
  Future<bool> requestPermission() async {
    if (!await _init()) return false;
    final s = await FirebaseMessaging.instance.requestPermission();
    return s.authorizationStatus == AuthorizationStatus.authorized ||
        s.authorizationStatus == AuthorizationStatus.provisional;
  }

  @override
  Future<String?> token() async {
    if (!await _init()) return null;
    try {
      // 새 방식(register·onRegistered, 설치 ID)도 있지만 서버가 쓰는 등록 토큰 방식이 함께 지원되고 검증돼 있어 이것을 쓴다.
      // ignore: deprecated_member_use
      return await FirebaseMessaging.instance.getToken();
    } catch (e) {
      debugPrint('알림 토큰 받기 실패: $e');
      return null;
    }
  }

  @override
  Stream<String> get onTokenRefresh => Stream.fromFuture(_init())
      // ignore: deprecated_member_use
      .asyncExpand((ok) => ok ? FirebaseMessaging.instance.onTokenRefresh : const Stream<String>.empty());

  @override
  Stream<String> get onOpenRoute => Stream.fromFuture(_init()).asyncExpand(
    (ok) => ok
        ? FirebaseMessaging.onMessageOpenedApp.map(_route).where((r) => r != null).cast<String>()
        : const Stream<String>.empty(),
  );

  @override
  Stream<ForegroundPush> get onForeground => Stream.fromFuture(_init()).asyncExpand(
    (ok) => ok
        ? FirebaseMessaging.onMessage
            .where((m) => m.notification != null)
            .map((m) => ForegroundPush(m.notification!.title ?? '', m.notification!.body ?? '', _route(m)))
        : const Stream<ForegroundPush>.empty(),
  );

  @override
  Future<String?> initialRoute() async {
    if (!await _init()) return null;
    final m = await FirebaseMessaging.instance.getInitialMessage();
    return m == null ? null : _route(m);
  }

  static String? _route(RemoteMessage m) {
    final r = m.data['route'];
    return r is String && r.startsWith('/') ? r : null;
  }
}
