import 'dart:async';

import 'package:dio/dio.dart';
import 'package:intl/intl.dart';

import '../models/ai.dart';
import '../models/chart.dart';
import '../models/destiny.dart';
import '../models/engage.dart';
import '../models/life.dart';
import '../models/mbti.dart';
import '../models/missions.dart';
import '../models/models.dart';
import '../models/newyear.dart';
import '../models/psych.dart';
import '../models/reading.dart';
import 'api_error.dart';
import 'token_store.dart';

/// 서버 API(/api/v1) 호출. access 토큰이 만료되면(401) refresh 로 한 번 바꿔 다시 보낸다.
class Api {
  Api(this.baseUrl, this.tokens, {Dio? dio, this.onSignedOut})
      : _dio = dio ?? Dio(BaseOptions(baseUrl: baseUrl, connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 20))) {
    _dio.options.baseUrl = baseUrl;
    _dio.interceptors.add(InterceptorsWrapper(onRequest: (o, h) async {
      if (o.extra['auth'] != false) {
        final t = await tokens.read();
        if (t != null) o.headers['Authorization'] = 'Bearer ${t.access}';
      }
      h.next(o);
    }));
  }

  final String baseUrl;
  final TokenStore tokens;
  final Dio _dio;

  /// refresh 도 실패해 다시 로그인해야 할 때 불린다. 서버가 거절한 까닭(오류 코드)을 넘긴다.
  final void Function(String reason)? onSignedOut;

  Completer<bool>? _refreshing;

  Future<dynamic> _call(String method, String path,
      {Object? data, Map<String, dynamic>? query, bool auth = true, bool retried = false, Duration? timeout}) async {
    try {
      final r = await _dio.request<dynamic>(path,
          data: data,
          queryParameters: query,
          options: Options(method: method, extra: {'auth': auth}, receiveTimeout: timeout));
      return r.data;
    } on DioException catch (e) {
      final res = e.response;
      if (res == null) throw ApiException.network();
      if (res.statusCode == 401 && auth && !retried && await _refreshIfStale(e.requestOptions)) {
        return _call(method, path, data: data, query: query, auth: auth, retried: true, timeout: timeout);
      }
      throw ApiException.fromBody(res.statusCode, res.data);
    }
  }

  /// 그새 다른 요청이 이미 토큰을 바꿨으면 refresh 없이 새 토큰으로 다시 보낸다.
  Future<bool> _refreshIfStale(RequestOptions sent) async {
    final now = await tokens.read();
    if (now != null && sent.headers['Authorization'] != 'Bearer ${now.access}' && _refreshing == null) {
      return true;
    }
    return _refresh();
  }

  /// 동시에 여러 요청이 401 을 받아도 refresh 는 한 번만 한다(서버는 이미 쓴 refresh 를 탈취로 본다).
  Future<bool> _refresh() async {
    if (_refreshing != null) return _refreshing!.future;
    final c = _refreshing = Completer<bool>();
    try {
      final t = await tokens.read();
      if (t == null) {
        c.complete(false);
      } else {
        final r = await _dio.post<dynamic>('/auth/refresh',
            data: {'refresh_token': t.refresh}, options: Options(extra: {'auth': false}));
        await _save(r.data);
        c.complete(true);
      }
    } on DioException catch (e) {
      if (e.response != null) {
        await tokens.clear();
        onSignedOut?.call(ApiException.fromBody(e.response!.statusCode, e.response!.data).code);
      }
      c.complete(false);
    } finally {
      _refreshing = null;
    }
    return c.future;
  }

  Future<void> _save(Object? body) async {
    final j = (body as Map).cast<String, dynamic>();
    await tokens.write(Tokens(j['access_token'] as String, j['refresh_token'] as String));
  }

  // ---- 계정 ----

  Future<void> signup({
    required String email,
    required String password,
    required DateTime birthDate,
    required bool terms,
    required bool privacy,
    required bool marketing,
    required bool aiTransfer,
  }) async {
    final body = await _call('POST', '/auth/signup', auth: false, data: {
      'email': email,
      'password': password,
      'birth_date': ymd(birthDate),
      'consents': {'terms': terms, 'privacy': privacy, 'marketing': marketing, 'ai_transfer': aiTransfer},
    });
    await _save(body);
  }

  /// 카카오·구글 간편 로그인. 처음이면 서버가 SIGNUP_REQUIRED 로 답하고,
  /// 앱은 약관 동의·생년월일을 받아 [birthDate]·consents 와 함께 다시 부른다.
  Future<void> socialLogin(
    String provider,
    String token, {
    DateTime? birthDate,
    bool terms = false,
    bool privacy = false,
    bool marketing = false,
    bool aiTransfer = false,
  }) async {
    await _save(await _call('POST', '/auth/social', auth: false, data: {
      'provider': provider,
      'token': token,
      if (birthDate != null) ...{
        'birth_date': ymd(birthDate),
        'consents': {'terms': terms, 'privacy': privacy, 'marketing': marketing, 'ai_transfer': aiTransfer},
      },
    }));
  }

  Future<void> login(String email, String password) async {
    await _save(await _call('POST', '/auth/login', auth: false, data: {'email': email, 'password': password}));
  }

  Future<void> withdraw() async {
    await _call('DELETE', '/me');
    await tokens.clear();
  }

  // ---- 출석하기 ----

  Future<Attendance> attendance({String? month}) async => Attendance.fromJson(
      ((await _call('GET', '/me/attendance', query: {'month': ?month})) as Map).cast());

  /// 도장 찍기. fromFortune: 오늘의 운세를 보고 찍힘(오운완)
  Future<Attendance> checkIn({bool fromFortune = false}) async => Attendance.fromJson(
      ((await _call('POST', '/me/attendance', data: {'via': fromFortune ? 'fortune' : 'button'})) as Map).cast());

  // ---- 포인트·유료 풀이 ----

  Future<Catalog> catalog() async => Catalog.fromJson(((await _call('GET', '/billing/catalog')) as Map).cast());

  Future<InviteInfo> invite() async => InviteInfo.fromJson(((await _call('GET', '/me/invite')) as Map).cast());

  /// 친구 초대 코드 넣기. 서버가 준 안내 문장을 돌려준다.
  Future<String> redeemInvite(String code) async =>
      ((await _call('POST', '/me/invite/redeem', data: {'code': code})) as Map)['message'] as String;

  Future<Wallet> wallet() async => Wallet.fromJson(((await _call('GET', '/me/wallet')) as Map).cast());

  /// 잠긴 풀이를 포인트로 연다. 남은 포인트를 돌려준다.
  Future<int> unlock(LockInfo lock) async =>
      ((((await _call('POST', '/me/unlocks', data: lock.target)) as Map)['balance']) as num).toInt();

  Future<PurchaseResult> googlePurchase(String productId, String token) async => PurchaseResult.fromJson(
      ((await _call('POST', '/billing/google', data: {'product_id': productId, 'purchase_token': token})) as Map)
          .cast());

  /// 운영자 시험 충전(돈이 오가지 않음)
  Future<PurchaseResult> testPurchase(String productId) async => PurchaseResult.fromJson(
      ((await _call('POST', '/billing/test-purchase', data: {'product_id': productId})) as Map).cast());

  // ---- AI 사주 상담 ----

  Future<AiStatus> aiStatus() async => AiStatus.fromJson(((await _call('GET', '/ai/status')) as Map).cast());

  Future<void> aiConsent() => _call('POST', '/ai/consent');

  Future<List<AiChatBrief>> aiChats({String? profileId}) async =>
      ((await _call('GET', '/ai/chats', query: {'profile_id': ?profileId})) as List)
          .map((e) => AiChatBrief.fromJson((e as Map).cast()))
          .toList();

  Future<AiChat> aiChat(String id) async => AiChat.fromJson(((await _call('GET', '/ai/chats/$id')) as Map).cast());

  Future<void> deleteAiChat(String id) => _call('DELETE', '/ai/chats/$id');

  /// AI 가 사주를 살펴보고 답하느라 오래 걸릴 수 있어 기다리는 시간을 넉넉히 둔다.
  Future<AiAskResult> aiAsk({required String profileId, String? chatId, required String question}) async =>
      AiAskResult.fromJson(((await _call('POST', '/ai/ask',
              data: {'profile_id': profileId, 'chat_id': ?chatId, 'question': question},
              timeout: const Duration(minutes: 3))) as Map)
          .cast());

  // ---- 아침 운세 알림 ----

  Future<void> registerDevice(String token) =>
      _call('POST', '/me/devices', data: {'token': token, 'platform': 'android'});
  Future<void> removeDevice(String token) => _call('POST', '/me/devices/remove', data: {'token': token});

  Future<NotificationSettings> notificationSettings() async =>
      NotificationSettings.fromJson(((await _call('GET', '/me/notifications')) as Map).cast());

  Future<NotificationSettings> putNotificationSettings(NotificationSettings s) async =>
      NotificationSettings.fromJson(((await _call('PUT', '/me/notifications', data: s.toJson())) as Map).cast());

  // ---- 프로필·사주 ----

  Future<List<Profile>> profiles() async =>
      ((await _call('GET', '/profiles')) as List).map((e) => Profile.fromJson((e as Map).cast())).toList();

  Future<Profile> createProfile(ProfileInput p) async =>
      Profile.fromJson(((await _call('POST', '/profiles', data: p.toJson())) as Map).cast());

  Future<Profile> updateProfile(String id, ProfileInput p) async =>
      Profile.fromJson(((await _call('PATCH', '/profiles/$id', data: p.toJson())) as Map).cast());

  Future<void> deleteProfile(String id) => _call('DELETE', '/profiles/$id');

  Future<SajuResult> saju(String profileId) async =>
      SajuResult.fromJson(((await _call('GET', '/profiles/$profileId/saju')) as Map).cast());

  Future<Fortune> fortune(String profileId, Period period, DateTime date) async =>
      Fortune.fromJson(((await _call('GET', '/profiles/$profileId/fortunes',
              query: {'period': period.name, 'date': ymd(date)})) as Map)
          .cast());

  Future<Tojeong> tojeong(String profileId, int year) async => Tojeong.fromJson(
      ((await _call('GET', '/profiles/$profileId/tojeong', query: {'year': '$year'})) as Map).cast());

  Future<NewYearDeep> newyear(String profileId, int year) async => NewYearDeep.fromJson(
      ((await _call('GET', '/profiles/$profileId/newyear', query: {'year': '$year'})) as Map).cast());

  Future<SajuCalendar> calendar(String profileId, int year, int month) async => SajuCalendar.fromJson(
      ((await _call('GET', '/profiles/$profileId/calendar', query: {'year': '$year', 'month': '$month'})) as Map)
          .cast());

  Future<Biorhythm> biorhythm(String profileId) async =>
      Biorhythm.fromJson(((await _call('GET', '/profiles/$profileId/biorhythm')) as Map).cast());

  Future<CareerReading> career(String profileId) async =>
      CareerReading.fromJson(((await _call('GET', '/profiles/$profileId/career')) as Map).cast());

  Future<Map<String, dynamic>> worryBall(String q) async =>
      ((await _call('GET', '/worry-ball', auth: false, query: {'q': q})) as Map).cast();

  Future<Missions> missions() async => Missions.fromJson(((await _call('GET', '/me/missions')) as Map).cast());

  Future<Missions> doMission(String slot) async =>
      Missions.fromJson(((await _call('POST', '/me/missions/$slot')) as Map).cast());

  Future<LuckyWeek> luckyWeek(String profileId) async =>
      LuckyWeek.fromJson(((await _call('GET', '/profiles/$profileId/lucky-week')) as Map).cast());

  Future<SajuReading> reading(String profileId) async =>
      SajuReading.fromJson(((await _call('GET', '/profiles/$profileId/saju/reading')) as Map).cast());

  Future<Map<String, dynamic>> simpleCompat(String kind, int a, int b) async =>
      ((await _call('GET', '/simple-compat', auth: false, query: {'kind': kind, 'a': '$a', 'b': '$b'})) as Map).cast();

  Future<Destiny> destiny(String profileId) async =>
      Destiny.fromJson(((await _call('GET', '/profiles/$profileId/destiny')) as Map).cast());

  Future<Lifetime> lifetime(String profileId) async =>
      Lifetime.fromJson(((await _call('GET', '/profiles/$profileId/lifetime')) as Map).cast());

  /// MBTI × 사주 × 타로. type 이 null 이면 사주로 본 MBTI 로 풀이
  Future<MbtiReading> mbti(String profileId, String? type) async => MbtiReading.fromJson(((await _call(
          'GET', '/profiles/$profileId/mbti',
          query: {'type': ?type})) as Map)
      .cast());

  // ---- 앱 활성화: 가족 함께 보기·운세 일기·좋은 날·이번 주 순위·소원 ----

  Future<FamilyToday> familyToday() async =>
      FamilyToday.fromJson(((await _call('GET', '/family/today')) as Map).cast());

  Future<Diary> diary(String profileId, String? month) async => Diary.fromJson(
      ((await _call('GET', '/profiles/$profileId/diary', query: {'month': ?month})) as Map).cast());

  Future<void> putDiary(String profileId, DateTime day, {required String hit, String? mood, String memo = ''}) =>
      _call('PUT', '/profiles/$profileId/diary/${ymd(day)}', data: {'hit': hit, 'mood': mood, 'memo': memo});

  Future<void> deleteDiary(String profileId, DateTime day) => _call('DELETE', '/profiles/$profileId/diary/${ymd(day)}');

  Future<Taeil> taeil(String profileId, String purpose, {DateTime? start, int? days}) async => Taeil.fromJson(
      ((await _call('GET', '/profiles/$profileId/taeil', query: {
        'purpose': purpose,
        if (start != null) 'start': ymd(start),
        if (days != null) 'days': '$days',
      })) as Map)
          .cast());

  Future<ZodiacWeekly> zodiacWeekly(DateTime date) async =>
      ZodiacWeekly.fromJson(((await _call('GET', '/zodiac/weekly', query: {'date': ymd(date)})) as Map).cast());

  Future<WishBoard> wishBoard() async => WishBoard.fromJson(((await _call('GET', '/wishes/board')) as Map).cast());

  Future<Wish> makeWish({required String category, required String text, required String design, required String color}) async =>
      Wish.fromJson(((await _call('POST', '/wishes',
              data: {'category': category, 'text': text, 'design': design, 'color': color})) as Map)
          .cast());

  Future<Wish> toggleWishFulfilled(String id) async =>
      Wish.fromJson(((await _call('POST', '/wishes/$id/fulfilled')) as Map).cast());

  Future<void> deleteWish(String id) => _call('DELETE', '/wishes/$id');

  Future<List<PsychTestInfo>> psychTests() async =>
      [for (final t in ((await _call('GET', '/psych', auth: false)) as Map)['tests'] as List)
        PsychTestInfo.fromJson((t as Map).cast())];

  Future<PsychTest> psychTest(String id) async =>
      PsychTest.fromJson(((await _call('GET', '/psych/$id', auth: false)) as Map).cast());

  Future<PsychResult> psychResult(String id, List<int> answers) async => PsychResult.fromJson(
      ((await _call('POST', '/psych/$id/result', auth: false, data: {'answers': answers})) as Map).cast());

  Future<Zodiac> zodiac(DateTime date) async =>
      Zodiac.fromJson(((await _call('GET', '/zodiac', query: {'date': ymd(date)})) as Map).cast());

  Future<TarotResult> tarotToday() async =>
      TarotResult.fromJson(((await _call('GET', '/tarot/today')) as Map).cast());

  /// 뽑기: spread three|yesno|choice|celtic, topic general|love|money|work. 켈틱 크로스는 잠겨 있으면 402 LOCKED.
  Future<TarotResult> tarotDraw({String spread = 'three', String topic = 'general', String? question, String? theme}) async =>
      TarotResult.fromJson(((await _call('POST', '/tarot/draw', data: {
        'spread': spread,
        'topic': topic,
        if (question != null && question.isNotEmpty) 'question': question,
        'theme': ?theme,
      }))
          as Map)
          .cast());

  /// 이달의 타로: 한 달 동안 같은 세 장
  Future<TarotResult> tarotMonth() async => TarotResult.fromJson(((await _call('GET', '/tarot/month')) as Map).cast());

  /// 2027 주제별 타로 목록
  Future<List<TarotTheme>> tarotThemes() async => ((((await _call('GET', '/tarot/themes', auth: false)) as Map)['themes'])
          as List)
      .map((e) => TarotTheme.fromJson((e as Map).cast()))
      .toList();

  Future<TarotSpreads> tarotSpreads() async =>
      TarotSpreads.fromJson(((await _call('GET', '/tarot/spreads')) as Map).cast());

  Future<List<TarotDictEntry>> tarotCards() async =>
      ((((await _call('GET', '/tarot/cards', auth: false)) as Map)['cards']) as List)
          .map((e) => TarotDictEntry.fromJson((e as Map).cast()))
          .toList();

  Future<DreamResult> dreams({String? q, String? category}) async => DreamResult.fromJson(((await _call('GET', '/dreams',
          query: {if (q != null && q.isNotEmpty) 'q': q, 'category': ?category})) as Map)
      .cast());

  // ---- 궁합 ----

  Future<Compatibility> createCompatibility(String profileId, String partnerId, String relationType) async =>
      Compatibility.fromJson(((await _call('POST', '/compatibility', data: {
        'profile_id': profileId,
        'partner_profile_id': partnerId,
        'relation_type': relationType,
      })) as Map)
          .cast());

  Future<List<CompatBrief>> compatibilityList() async => ((await _call('GET', '/compatibility')) as List)
      .map((e) => CompatBrief.fromJson((e as Map).cast()))
      .toList();

  Future<Compatibility> compatibility(String id) async =>
      Compatibility.fromJson(((await _call('GET', '/compatibility/$id')) as Map).cast());

  Future<void> deleteCompatibility(String id) => _call('DELETE', '/compatibility/$id');

  // ---- 보관함 ----

  Future<SavedBrief> saveFortune(String profileId, Period period, DateTime date) async =>
      SavedBrief.fromJson(((await _call('POST', '/saved', data: {
        'kind': 'fortune',
        'profile_id': profileId,
        'period': period.name,
        'fortune_date': ymd(date),
      })) as Map)
          .cast());

  Future<SavedBrief> saveCompatibility(String compatibilityId) async => SavedBrief.fromJson(
      ((await _call('POST', '/saved', data: {'kind': 'compat', 'compatibility_id': compatibilityId})) as Map).cast());

  Future<List<SavedBrief>> savedList() async => ((await _call('GET', '/saved')) as List)
      .map((e) => SavedBrief.fromJson((e as Map).cast()))
      .toList();

  Future<SavedItem> saved(String id) async =>
      SavedItem.fromJson(((await _call('GET', '/saved/$id')) as Map).cast());

  Future<void> deleteSaved(String id) => _call('DELETE', '/saved/$id');

  // ---- 약관·사업자 정보 (로그인 없이) ----

  Future<LegalDoc> legalDoc(String kind) async =>
      LegalDoc.fromJson(((await _call('GET', '/legal/$kind', auth: false)) as Map).cast());

  Future<Map<String, String>> businessInfo() async {
    final j = ((await _call('GET', '/legal', auth: false)) as Map).cast<String, dynamic>();
    return (j['business'] as Map).map((k, v) => MapEntry(k as String, (v ?? '') as String));
  }

  // ---- 고객지원 ----

  Future<List<Faq>> faqs() async => ((await _call('GET', '/faqs', auth: false)) as List)
      .map((e) => Faq.fromJson((e as Map).cast()))
      .toList();

  Future<Inquiry> createInquiry(String category, String title, String body) async => Inquiry.fromJson(
      ((await _call('POST', '/inquiries', data: {'category': category, 'title': title, 'body': body})) as Map)
          .cast());

  Future<List<Inquiry>> inquiries() async => ((await _call('GET', '/inquiries')) as List)
      .map((e) => Inquiry.fromJson((e as Map).cast()))
      .toList();

  Future<Inquiry> inquiry(int id) async =>
      Inquiry.fromJson(((await _call('GET', '/inquiries/$id')) as Map).cast());

  Future<void> deleteInquiry(int id) => _call('DELETE', '/inquiries/$id');

  Future<List<Notice>> notices() async => ((await _call('GET', '/notices', auth: false)) as List)
      .map((e) => Notice.fromJson((e as Map).cast()))
      .toList();
}

String ymd(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
