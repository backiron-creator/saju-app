import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class Tokens {
  const Tokens(this.access, this.refresh);
  final String access;
  final String refresh;
}

/// 로그인 토큰 보관. 기기의 안전한 저장소(iOS 키체인, 안드로이드 암호화 저장소)에 둔다.
abstract class TokenStore {
  Future<Tokens?> read();
  Future<void> write(Tokens t);
  Future<void> clear();
}

class SecureTokenStore implements TokenStore {
  static const _s = FlutterSecureStorage();
  static const _a = 'access_token', _r = 'refresh_token';

  /// 저장소를 읽지 못하면(기기 키가 바뀐 경우 등) 로그인 안 된 것으로 보고 비운다.
  /// 예외가 그대로 올라가면 모든 요청이 실패하거나 첫 화면에서 멈춘다.
  @override
  Future<Tokens?> read() async {
    try {
      final a = await _s.read(key: _a), r = await _s.read(key: _r);
      return (a == null || r == null) ? null : Tokens(a, r);
    } catch (_) {
      try {
        await clear();
      } catch (_) {}
      return null;
    }
  }

  @override
  Future<void> write(Tokens t) async {
    await _s.write(key: _a, value: t.access);
    await _s.write(key: _r, value: t.refresh);
  }

  @override
  Future<void> clear() async {
    await _s.delete(key: _a);
    await _s.delete(key: _r);
  }
}

class MemoryTokenStore implements TokenStore {
  Tokens? _t;
  @override
  Future<Tokens?> read() async => _t;
  @override
  Future<void> write(Tokens t) async => _t = t;
  @override
  Future<void> clear() async => _t = null;
}
