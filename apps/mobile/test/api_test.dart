import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saju_app/core/api.dart';
import 'package:saju_app/core/api_error.dart';
import 'package:saju_app/core/token_store.dart';

/// 서버 흉내: access 'A2' 만 통과, refresh 'R1' 은 한 번만 쓸 수 있다.
class _FakeServer implements HttpClientAdapter {
  final log = <String>[];
  bool refreshUsed = false;

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? cancel) async {
    final auth = o.headers['Authorization'];
    log.add('${o.method} ${o.path} $auth');
    ResponseBody json(int status, Object data) => ResponseBody.fromString(jsonEncode(data), status,
        headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});
    if (o.path == '/auth/refresh') {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final rt = (o.data as Map)['refresh_token'];
      if (rt != 'R1' || refreshUsed) {
        return json(401, {'error': {'code': 'INVALID_TOKEN', 'message': '다시 로그인해 주세요.'}});
      }
      refreshUsed = true;
      return json(200, {'access_token': 'A2', 'refresh_token': 'R2', 'token_type': 'bearer', 'expires_in': 1800});
    }
    if (auth != 'Bearer A2') {
      return json(401, {'error': {'code': 'UNAUTHORIZED', 'message': '로그인이 필요해요.'}});
    }
    return json(200, []);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _FakeServer server;
  late MemoryTokenStore store;
  late Api api;
  var signedOut = 0;
  String? lastReason;

  setUp(() async {
    server = _FakeServer();
    store = MemoryTokenStore();
    await store.write(const Tokens('A1-expired', 'R1'));
    signedOut = 0;
    api = Api('http://x', store, dio: Dio()..httpClientAdapter = server, onSignedOut: (r) {
      signedOut++;
      lastReason = r;
    });
  });

  test('access 만료 → refresh 한 번 → 다시 요청', () async {
    expect(await api.profiles(), isEmpty);
    final t = await store.read();
    expect((t!.access, t.refresh), ('A2', 'R2'));
    expect(server.log.where((l) => l.contains('/auth/refresh')), hasLength(1));
  });

  test('동시에 401 이 나도 refresh 는 한 번만(이미 쓴 refresh 재사용 방지)', () async {
    await Future.wait([api.profiles(), api.profiles(), api.profiles()]);
    await api.profiles(); // 끝난 뒤 요청은 새 토큰으로 바로 통과
    expect(server.log.where((l) => l.contains('/auth/refresh')), hasLength(1));
  });

  test('refresh 도 거절되면 토큰을 지우고 로그아웃 처리', () async {
    await store.write(const Tokens('A1-expired', 'BAD'));
    await expectLater(api.profiles(), throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)));
    expect(await store.read(), isNull);
    expect(signedOut, 1);
    expect(lastReason, 'INVALID_TOKEN'); // 로그인 화면에 까닭으로 보인다
  });

  test('JSON 이 아닌 오류 응답은 상태 번호를 보여 준다', () {
    expect(ApiException.fromBody(502, '<html>Bad Gateway</html>').message, contains('(502)'));
    expect(ApiException.fromBody(500, {'error': {'code': 'INTERNAL_ERROR', 'message': 'm (요청 번호 req_1)', 'request_id': 'req_1'}}).requestId, 'req_1');
  });
}
