import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:saju_app/core/api.dart';
import 'package:saju_app/core/api_error.dart';
import 'package:saju_app/core/purchase.dart';
import 'package:saju_app/core/push.dart';
import 'package:saju_app/core/token_store.dart';
import 'package:saju_app/models/ai.dart';
import 'package:saju_app/models/destiny.dart';
import 'package:saju_app/models/engage.dart';
import 'package:saju_app/models/mbti.dart';
import 'package:saju_app/models/models.dart';
import 'package:saju_app/models/newyear.dart';
import 'package:saju_app/models/psych.dart';
import 'package:saju_app/models/chart.dart';
import 'package:saju_app/models/life.dart';
import 'package:saju_app/models/missions.dart';
import 'package:saju_app/models/reading.dart';

/// 실제 서버(SQLite 개발 모드)에서 받아 둔 응답. 서버 계약이 바뀌면 다시 받는다.
Map<String, dynamic> fixture(String name) =>
    (jsonDecode(File('test/fixtures/$name.json').readAsStringSync()) as Map).cast<String, dynamic>();

List<dynamic> fixtureList(String name) => jsonDecode(File('test/fixtures/$name.json').readAsStringSync()) as List;

/// 서버 없이 화면을 돌리는 가짜 API. 응답은 fixture 를 그대로 쓴다.
class FakeApi extends Api {
  FakeApi({List<Profile>? profiles})
      : _profiles = profiles ??
            fixtureList('profiles').map((e) => Profile.fromJson((e as Map).cast())).toList(),
        super('http://fake', MemoryTokenStore());

  List<Profile> _profiles;
  final calls = <String>[];
  NotificationSettings _notif = const NotificationSettings(morningPush: false, pushHour: 8);

  bool inviteRedeemed = false;

  @override
  Future<InviteInfo> invite() async => InviteInfo(
      code: 'MOON42',
      inviterPoints: 20,
      inviteePoints: 10,
      monthlyCap: 10,
      days: 7,
      invitedCount: 2,
      earnedPoints: 40,
      redeemed: inviteRedeemed,
      canRedeem: !inviteRedeemed,
      redeemUntil: DateTime(2026, 12, 17));

  @override
  Future<String> redeemInvite(String code) async {
    calls.add('redeem:$code');
    if (code != 'STAR77') throw ApiException(404, 'INVITE_NOT_FOUND', '없는 초대 코드예요. 다시 확인해 주세요.');
    inviteRedeemed = true;
    return '초대 코드를 넣었어요. 10포인트를 드렸어요.';
  }

  /// 간편 로그인: 처음엔 SIGNUP_REQUIRED, 생년월일·동의가 오면 가입
  @override
  Future<void> socialLogin(String provider, String token,
      {DateTime? birthDate, bool terms = false, bool privacy = false, bool marketing = false, bool aiTransfer = false}) async {
    calls.add('social:$provider:$token:${birthDate == null ? '-' : ymd(birthDate)}:$terms$privacy');
    if (birthDate == null) throw ApiException(404, 'SIGNUP_REQUIRED', '처음 오셨네요.');
  }

  @override
  Future<void> registerDevice(String token) async => calls.add('device+:$token');

  @override
  Future<void> removeDevice(String token) async => calls.add('device-:$token');

  @override
  Future<NotificationSettings> notificationSettings() async => _notif;

  @override
  Future<NotificationSettings> putNotificationSettings(NotificationSettings s) async {
    calls.add('notif:${s.morningPush}:${s.pushHour}:${s.afternoonPush}:${s.afternoonHour}');
    return _notif = s;
  }

  @override
  Future<List<Profile>> profiles() async {
    calls.add('profiles');
    return _profiles;
  }

  @override
  Future<Profile> createProfile(ProfileInput p) async {
    calls.add('create:${jsonEncode(p.toJson())}');
    final created = Profile.fromJson(fixture('profile_create'));
    _profiles = [..._profiles, created];
    return created;
  }

  @override
  Future<DreamResult> dreams({String? q, String? category}) async {
    calls.add('dreams:${q ?? ''}:${category ?? ''}');
    final all = DreamResult.fromJson(fixture('dreams'));
    final items = all.items
        .where((d) => (q == null || q.isEmpty || d.keyword.contains(q)) && (category == null || d.category == category))
        .toList();
    return DreamResult(items, all.categories, all.disclaimer,
        words: q == null || q.isEmpty ? const [] : [for (final d in items) d.keyword]);
  }

  final attendanceDays = <String>[];
  bool ounwanOn = false; // 오운완 이벤트

  Map<String, dynamic> _attendance(String? message, {int points = 0}) => {
        'month': '2026-12',
        'days': attendanceDays,
        'today': '2026-12-09',
        'checked_today': attendanceDays.contains('2026-12-09'),
        'streak': attendanceDays.contains('2026-12-09') ? 3 : 2,
        'best_streak': 5,
        'total': attendanceDays.length,
        'message': message,
        'points': points,
        'ounwan': {
          'active': ounwanOn,
          'title': '오운완 챌린지',
          'start': null,
          'end': null,
          'milestones': [
            {'days': 3, 'points': 3},
            {'days': 7, 'points': 7},
          ],
          'repeat': true,
          'next': attendanceDays.contains('2026-12-09')
              ? {'days': 7, 'points': 7, 'left': 4}
              : {'days': 3, 'points': 3, 'left': 1},
          'month_days': attendanceDays.length,
          'month_goal_days': 20,
          'month_goal_points': 20,
          'month_goal_done': false,
          'today_via': attendanceDays.contains('2026-12-09') ? 'fortune' : null,
          'rewards': [],
        },
      };

  @override
  Future<Attendance> attendance({String? month}) async {
    calls.add('attendance:${month ?? ''}');
    return Attendance.fromJson(_attendance(null));
  }

  final missionDone = <String>{};
  Map<String, dynamic> _missions({int got = 0, String? message}) => {
        'enabled': true,
        'current': 'morning',
        'slots': [
          for (final (k, l, h) in [('morning', '오전 운세', '07:00 ~ 11:59'), ('afternoon', '오후 운세', '12:00 ~ 17:59'), ('night', '밤 운세', '18:00 ~ 23:59')])
            {'slot': k, 'label': l, 'hours': h, 'points': 1,
             'state': missionDone.contains(k) ? 'done' : k == 'morning' ? 'open' : 'later'},
        ],
        'done': missionDone.length,
        'all_bonus': 2,
        'all_bonus_got': false,
        'got': got,
        'message': message,
      };

  @override
  Future<Biorhythm> biorhythm(String profileId) async {
    calls.add('biorhythm');
    return Biorhythm.fromJson(fixture('biorhythm'));
  }

  @override
  Future<CareerReading> career(String profileId) async {
    calls.add('career');
    return CareerReading.fromJson(fixture('career'));
  }

  @override
  Future<Map<String, dynamic>> worryBall(String q) async {
    calls.add('worry:$q');
    return {'question': q, 'answer': '지금 마음이 끌리는 쪽이 정답에 가까워요.', 'notice': '고민 구슬은 마음을 가볍게 하는 한마디예요.'};
  }

  @override
  Future<Missions> missions() async {
    calls.add('missions');
    return Missions.fromJson(_missions());
  }

  @override
  Future<Missions> doMission(String slot) async {
    calls.add('mission:$slot');
    missionDone.add(slot);
    return Missions.fromJson(_missions(got: 1, message: '오전 운세 미션 완료! 1P를 드렸어요.'));
  }

  @override
  Future<Attendance> checkIn({bool fromFortune = false}) async {
    calls.add(fromFortune ? 'check_in:fortune' : 'check_in');
    attendanceDays.add('2026-12-09');
    return Attendance.fromJson(ounwanOn
        ? _attendance('오운완! 3일 연속 도장이에요. 포인트 4P를 드렸어요.', points: 4)
        : _attendance('출석 완료! 3일 연속이에요.'));
  }

  // ---- 앱 활성화 ----

  @override
  Future<FamilyToday> familyToday() async {
    calls.add('family');
    return FamilyToday.fromJson(fixture('family'));
  }

  Map<String, dynamic>? diaryToday;

  @override
  Future<Diary> diary(String profileId, String? month) async {
    calls.add('diary:${month ?? '-'}');
    final j = fixture('diary');
    if (diaryToday != null) {
      j['today_entry'] = diaryToday;
      j['entries'] = [diaryToday, ...(j['entries'] as List)];
    }
    return Diary.fromJson(j);
  }

  @override
  Future<void> putDiary(String profileId, DateTime day, {required String hit, String? mood, String memo = ''}) async {
    calls.add('diary+:${ymd(day)}:$hit:${mood ?? '-'}:$memo');
    const ko = {'yes': '잘 맞았어요', 'some': '조금 맞았어요', 'no': '안 맞았어요'};
    diaryToday = {'day': ymd(day), 'hit': hit, 'hit_ko': ko[hit], 'mood': mood, 'memo': memo, 'score': 85};
  }

  @override
  Future<void> deleteDiary(String profileId, DateTime day) async => calls.add('diary-:${ymd(day)}');

  @override
  Future<Taeil> taeil(String profileId, String purpose, {DateTime? start, int? days}) async {
    calls.add('taeil:$purpose');
    final j = fixture('taeil');
    if (purpose == 'interview') {
      throw ApiException(402, 'LOCKED', '중요한 날 고르기는 20포인트로 열 수 있어요.', lock: LockInfo.tryParse({
        'item': 'taeil', 'title': '중요한 날 고르기', 'label': '달님 · 중요한 날 고르기(면접·시험)', 'price': 20,
        'per': '사람마다, 목적마다 한 번', 'balance': 30,
        'target': {'item': 'taeil', 'profile_id': profileId, 'purpose': purpose},
      }));
    }
    return Taeil.fromJson(j..['purpose'] = purpose);
  }

  @override
  Future<Map<String, dynamic>> simpleCompat(String kind, int a, int b) async {
    calls.add('simple:$kind:$a:$b');
    return {'kind': kind, 'a': a, 'b': b, 'label': '쥐띠 · 용띠', 'category': '삼합', 'score': 96, 'grade': '상',
      'text': '같은 목표를 향해 손발이 척척 맞는 짝이에요.', 'notice': '재미용 궁합이에요.'};
  }

  @override
  Future<SajuCalendar> calendar(String profileId, int year, int month) async {
    calls.add('calendar:$year-$month');
    return SajuCalendar.fromJson(fixture('calendar'));
  }

  @override
  Future<LuckyWeek> luckyWeek(String profileId) async {
    calls.add('lucky_week');
    return LuckyWeek.fromJson(fixture('lucky_week'));
  }

  @override
  Future<Destiny> destiny(String profileId) async {
    calls.add('destiny');
    return Destiny.fromJson(fixture('destiny'));
  }

  @override
  Future<List<PsychTestInfo>> psychTests() async {
    calls.add('psych');
    return [for (final t in fixture('psych_list')['tests'] as List) PsychTestInfo.fromJson((t as Map).cast())];
  }

  @override
  Future<PsychTest> psychTest(String id) async {
    calls.add('psych:$id');
    return PsychTest.fromJson(fixture('psych_routine'));
  }

  @override
  Future<PsychResult> psychResult(String id, List<int> answers) async {
    calls.add('psych:$id:${answers.join()}');
    return PsychResult.fromJson(fixture('psych_result'));
  }

  @override
  Future<ZodiacWeekly> zodiacWeekly(DateTime date) async {
    calls.add('weekly:${ymd(date)}');
    return ZodiacWeekly.fromJson(fixture('zodiac_weekly'));
  }

  final wishes = <Map<String, dynamic>>[];

  @override
  Future<WishBoard> wishBoard() async {
    calls.add('wishes');
    final j = fixture('wish_board');
    j['mine'] = [...wishes, ...(j['mine'] as List)];
    j['today_left'] = (j['today_left'] as int) - wishes.length;
    return WishBoard.fromJson(j);
  }

  @override
  Future<Wish> makeWish({required String category, required String text, required String design, required String color}) async {
    calls.add('wish+:$category:$text:$design:$color');
    final w = (fixture('wish_board')['mine'] as List).first as Map<String, dynamic>;
    final j = {...w, 'id': 'w${wishes.length + 2}', 'category': category, 'text': text, 'design': design, 'color': color};
    wishes.insert(0, j);
    return Wish.fromJson(j);
  }

  @override
  Future<Wish> toggleWishFulfilled(String id) async {
    calls.add('wish!:$id');
    return Wish.fromJson((fixture('wish_board')['mine'] as List).first as Map<String, dynamic>);
  }

  @override
  Future<void> deleteWish(String id) async => calls.add('wish-:$id');

  @override
  Future<NewYearDeep> newyear(String profileId, int year) async {
    calls.add('newyear:$year');
    return NewYearDeep.fromJson(fixture('newyear'));
  }

  @override
  Future<SajuReading> reading(String profileId) async {
    calls.add('reading:$profileId');
    return SajuReading.fromJson(fixture('reading'));
  }

  @override
  Future<MbtiReading> mbti(String profileId, String? type) async {
    calls.add('mbti:$profileId:${type ?? '-'}');
    final j = fixture('mbti');
    if (type == null) j['mbti'] = null;
    return MbtiReading.fromJson(j);
  }

  @override
  Future<Lifetime> lifetime(String profileId) async {
    calls.add('lifetime:$profileId');
    if (lifetimeLocked) {
      throw ApiException(402, 'LOCKED', '평생운세는 50포인트로 열 수 있어요.',
          lock: LockInfo(
              item: 'lifetime', title: '평생운세', label: '나 · 평생운세', price: 50, per: '사람마다 한 번',
              balance: points, target: {'item': 'lifetime', 'profile_id': profileId}));
    }
    return Lifetime.fromJson(fixture('lifetime'));
  }

  // ---- 포인트 ----
  bool lifetimeLocked = false;
  int points = 30;
  bool canTest = false;

  // ---- AI 사주 상담 ----
  bool aiOpen = false;
  bool aiConsented = false;
  int aiUsed = 0;

  @override
  Future<AiStatus> aiStatus() async => AiStatus.fromJson({
        'available': aiOpen, 'ready': aiOpen, 'mode': 'admin', 'price': 10, 'daily_limit': 20,
        'used_today': aiUsed, 'consent': aiConsented, 'balance': points,
        'suggestions': ['올해 제 운의 흐름을 쉽게 풀어 주세요', '지금 대운은 어떤 시기인가요?'],
      });

  @override
  Future<void> aiConsent() async {
    calls.add('ai-consent');
    aiConsented = true;
  }

  @override
  Future<List<AiChatBrief>> aiChats({String? profileId}) async => [];

  @override
  Future<AiAskResult> aiAsk({required String profileId, String? chatId, required String question}) async {
    calls.add('ai-ask:$profileId:${chatId ?? 'new'}:$question');
    points -= 10;
    aiUsed++;
    return AiAskResult.fromJson({
      'chat_id': 'chat-1',
      'question': {'id': aiUsed * 2 - 1, 'role': 'user', 'content': question, 'status': 'ok', 'points': 0},
      'answer': {'id': aiUsed * 2, 'role': 'assistant', 'content': '올해는 정재 운이 들어와 차곡차곡 모으기 좋은 해예요.',
        'status': 'ok', 'points': 10},
      'balance': points, 'used_today': aiUsed,
    });
  }

  @override
  Future<Catalog> catalog() async => Catalog.fromJson({
        'products': [
          {'id': 'points_30', 'points': 30, 'price_krw': 3300, 'label': '30 포인트'},
          {'id': 'points_220', 'points': 220, 'price_krw': 19800, 'label': '220 포인트', 'badge': '10% 더'},
        ],
        'items': [
          {'item': 'lifetime', 'label': '평생운세', 'price': 50, 'per': '사람마다 한 번'},
        ],
        'paywall': lifetimeLocked,
        'store': 'none',
        'can_test': canTest,
        'account_tag': 'tag',
        'bonus': {'welcome': 30, 'attendance': 1, 'streak_every': 7, 'streak_bonus': 5},
      });

  @override
  Future<Wallet> wallet() async => Wallet.fromJson({
        'balance': points, 'paid': points - 30, 'bonus': 30,
        'history': [
          {'kind': 'welcome', 'points': 30, 'memo': '가입 축하 포인트', 'created_at': '2026-12-10T01:00:00Z'},
        ],
        'unlocks': <Object>[],
      });

  @override
  Future<int> unlock(LockInfo lock) async {
    calls.add('unlock:${lock.target['item']}');
    if (points < lock.price) throw ApiException(402, 'NOT_ENOUGH_POINTS', '포인트가 모자라요.');
    points -= lock.price;
    lifetimeLocked = false;
    if (lock.item == 'tarot_deep') tarotDeepLocked = false;
    return points;
  }

  @override
  Future<PurchaseResult> testPurchase(String productId) async {
    calls.add('test_purchase:$productId');
    final n = int.parse(productId.split('_').last);
    points += n;
    return PurchaseResult(n, points, 'test');
  }

  @override
  Future<TarotResult> tarotToday() async {
    calls.add('tarot_today');
    return TarotResult.fromJson(fixture('tarot_today'));
  }

  /// 켈틱 크로스를 잠가 두려면 true(포인트로 열면 풀림)
  bool tarotDeepLocked = false;

  @override
  Future<TarotResult> tarotDraw({String spread = 'three', String topic = 'general', String? question, String? theme}) async {
    calls.add('tarot_draw:$spread:$topic${question == null ? '' : ':$question'}${theme == null ? '' : ':theme=$theme'}');
    if (theme != null) return TarotResult.fromJson(fixture('tarot_seasons'));
    if (spread == 'celtic' && tarotDeepLocked) {
      throw ApiException(402, 'LOCKED', '켈틱 크로스 타로는 20포인트로 열 수 있어요.',
          lock: LockInfo.tryParse({
            'item': 'tarot_deep', 'title': '켈틱 크로스 타로', 'label': '2026-12-10 · 켈틱 크로스 타로', 'price': 20,
            'per': '하루 동안', 'balance': 30, 'target': {'item': 'tarot_deep', 'date': '2026-12-10'},
          }));
    }
    return TarotResult.fromJson(fixture('tarot_$spread'));
  }

  @override
  Future<TarotResult> tarotMonth() async {
    calls.add('tarot_month');
    return TarotResult.fromJson(fixture('tarot_month'));
  }

  @override
  Future<List<TarotTheme>> tarotThemes() async {
    calls.add('tarot_themes');
    return [for (final t in fixture('tarot_themes')['themes'] as List) TarotTheme.fromJson((t as Map).cast())];
  }

  @override
  Future<TarotSpreads> tarotSpreads() async {
    calls.add('tarot_spreads');
    final j = fixture('tarot_spreads');
    if (tarotDeepLocked) {
      (j['spreads'] as List).last
        ..['price'] = 20
        ..['unlocked'] = false;
    }
    return TarotSpreads.fromJson(j);
  }

  @override
  Future<List<TarotDictEntry>> tarotCards() async {
    calls.add('tarot_cards');
    return (fixture('tarot_cards')['cards'] as List).map((e) => TarotDictEntry.fromJson((e as Map).cast())).toList();
  }

  @override
  Future<Zodiac> zodiac(DateTime date) async {
    calls.add('zodiac:${ymd(date)}');
    return Zodiac.fromJson(fixture('zodiac'));
  }

  @override
  Future<Tojeong> tojeong(String profileId, int year) async {
    calls.add('tojeong:$profileId:$year');
    return Tojeong.fromJson(fixture('tojeong'));
  }

  @override
  Future<SajuResult> saju(String profileId) async {
    calls.add('saju:$profileId');
    final ambiguousId = fixture('saju_ambiguous')['profile_id'];
    return SajuResult.fromJson(fixture(profileId == ambiguousId ? 'saju_ambiguous' : 'saju_known_time'));
  }

  @override
  Future<Fortune> fortune(String profileId, Period period, DateTime date) async {
    calls.add('fortune:${period.name}:${ymd(date)}');
    return Fortune.fromJson(fixture('fortune_${period.name}'));
  }

  @override
  Future<Compatibility> createCompatibility(String profileId, String partnerId, String relationType) async {
    calls.add('compat:$profileId:$partnerId:$relationType');
    _compatSeen = true;
    return Compatibility.fromJson(fixture('compat_result'));
  }

  bool _compatSeen = false;

  @override
  Future<List<CompatBrief>> compatibilityList() async => _compatSeen
      ? fixtureList('compat_list').map((e) => CompatBrief.fromJson((e as Map).cast())).toList()
      : const [];

  @override
  Future<Compatibility> compatibility(String id) async => Compatibility.fromJson(fixture('compat_result'));

  @override
  Future<void> deleteCompatibility(String id) async {
    calls.add('compat_delete:$id');
    _compatSeen = false;
  }

  // 보관함: fixture 두 개(주간 운세, 궁합)로 시작. 저장하면 호출만 기록한다.
  final _saved = <String>{'5a1e0c55-0f01-4d0e-9b5f-2f6a3e0b7c11', '5a1e0c55-0f01-4d0e-9b5f-2f6a3e0b7c22'};

  @override
  Future<SavedBrief> saveFortune(String profileId, Period period, DateTime date) async {
    calls.add('save_fortune:$profileId:${period.name}:${ymd(date)}');
    return SavedBrief.fromJson(fixture('saved_fortune'));
  }

  @override
  Future<SavedBrief> saveCompatibility(String compatibilityId) async {
    calls.add('save_compat:$compatibilityId');
    return SavedBrief.fromJson(fixture('saved_compat'));
  }

  @override
  Future<List<SavedBrief>> savedList() async => fixtureList('saved_list')
      .map((e) => SavedBrief.fromJson((e as Map).cast()))
      .where((s) => _saved.contains(s.id))
      .toList();

  @override
  Future<SavedItem> saved(String id) async =>
      SavedItem.fromJson(fixture(id.endsWith('11') ? 'saved_fortune' : 'saved_compat'));

  @override
  Future<void> deleteSaved(String id) async {
    calls.add('saved_delete:$id');
    _saved.remove(id);
  }

  // 고객지원: fixture 의 FAQ 5개, 문의 2개(답변 1개)
  List<Inquiry> _inquiries =
      fixtureList('inquiries').map((e) => Inquiry.fromJson((e as Map).cast())).toList();

  @override
  Future<List<Faq>> faqs() async => fixtureList('faqs').map((e) => Faq.fromJson((e as Map).cast())).toList();

  @override
  Future<Inquiry> createInquiry(String category, String title, String body) async {
    calls.add('inquiry:$category:$title:$body');
    final i = Inquiry(99, category, title, body, null, null, DateTime(2026, 12, 8));
    _inquiries = [i, ..._inquiries];
    return i;
  }

  @override
  Future<List<Inquiry>> inquiries() async => _inquiries;

  @override
  Future<Inquiry> inquiry(int id) async => _inquiries.firstWhere((i) => i.id == id);

  @override
  Future<void> deleteInquiry(int id) async {
    calls.add('inquiry_delete:$id');
    _inquiries = _inquiries.where((i) => i.id != id).toList();
  }

  @override
  Future<List<Notice>> notices() async => const [];
}


/// 구글 결제 가짜. 테스트에서는 결제창을 띄우지 않는다.
class FakePurchase implements PurchaseService {
  @override
  Future<bool> available() async => false;
  @override
  Stream<List<StorePurchase>> get updates => const Stream.empty();
  @override
  Future<Map<String, String>> prices(Set<String> productIds) async => const {};
  @override
  Future<bool> buy(String productId, String accountTag) async => false;
  @override
  Future<void> restore(String accountTag) async {}
  @override
  Future<void> finish(StorePurchase p) async {}
}

/// 알림 가짜. Firebase 없이 토큰과 권한 응답만 흉내 낸다.
class FakePush implements PushService {
  FakePush({this.isAvailable = true, this.allow = true});
  final bool isAvailable;
  final bool allow;
  int permissionAsks = 0;

  @override
  Future<bool> available() async => isAvailable;
  @override
  Future<bool> requestPermission() async {
    permissionAsks++;
    return allow;
  }
  @override
  Future<String?> token() async => isAvailable ? 'tok-1' : null;
  @override
  Stream<String> get onTokenRefresh => const Stream.empty();
  @override
  Stream<String> get onOpenRoute => const Stream.empty();
  @override
  Future<String?> initialRoute() async => null;

  final foreground = StreamController<ForegroundPush>.broadcast();
  @override
  Stream<ForegroundPush> get onForeground => foreground.stream;
}
