import '../models/billing.dart';

/// 서버 오류 응답 {"error": {"code", "message", "request_id"}} 을 담는다.
class ApiException implements Exception {
  ApiException(this.status, this.code, this.message, {this.requestId, this.lock});

  final int? status;
  final String code;
  final String message;
  final String? requestId;

  /// 402 LOCKED·NOT_ENOUGH_POINTS: 잠긴 유료 풀이의 항목·가격·잔액
  final LockInfo? lock;

  static ApiException network() =>
      ApiException(null, 'NETWORK', '서버에 연결하지 못했어요. 인터넷 연결을 확인하고 다시 시도해 주세요.');

  static ApiException fromBody(int? status, Object? body) {
    if (body is Map && body['error'] is Map) {
      final e = body['error'] as Map;
      return ApiException(status, '${e['code'] ?? 'ERROR'}',
          '${e['message'] ?? '잠시 후 다시 시도해 주세요.'}',
          requestId: e['request_id'] as String?, lock: LockInfo.tryParse(e['lock']));
    }
    // JSON 이 아닌 응답(서버 앞단의 502·504, 주소가 틀린 404 등): 상태 번호를 보여 줘야 원인을 찾을 수 있다
    return ApiException(status, 'HTTP_$status', '서버에서 응답을 받지 못했어요($status). 잠시 후 다시 시도해 주세요.');
  }

  @override
  String toString() => message;
}

/// 화면에 보여 줄 문장. 서버가 준 한국어 메시지를 그대로 쓰고, 모르는 오류는 일반 문구로.
String errorText(Object e) => e is ApiException ? e.message : '문제가 생겼어요. 잠시 후 다시 시도해 주세요.';
