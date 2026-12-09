import 'dart:convert';
import 'dart:io';

import 'package:saju_app/core/api.dart';
import 'package:saju_app/core/push.dart';
import 'package:saju_app/core/token_store.dart';
import 'package:saju_app/models/models.dart';
import 'package:saju_app/models/newyear.dart';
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

  @override
  Future<void> registerDevice(String token) async => calls.add('device+:$token');

  @override
  Future<void> removeDevice(String token) async => calls.add('device-:$token');

  @override
  Future<NotificationSettings> notificationSettings() async => _notif;

  @override
  Future<NotificationSettings> putNotificationSettings(NotificationSettings s) async {
    calls.add('notif:${s.morningPush}:${s.pushHour}');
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
    return DreamResult(items, all.categories, all.disclaimer);
  }

  final attendanceDays = <String>[];

  Map<String, dynamic> _attendance(String? message) => {
        'month': '2026-12',
        'days': attendanceDays,
        'today': '2026-12-09',
        'checked_today': attendanceDays.contains('2026-12-09'),
        'streak': attendanceDays.contains('2026-12-09') ? 3 : 2,
        'best_streak': 5,
        'total': attendanceDays.length,
        'message': message,
      };

  @override
  Future<Attendance> attendance({String? month}) async {
    calls.add('attendance:${month ?? ''}');
    return Attendance.fromJson(_attendance(null));
  }

  @override
  Future<Attendance> checkIn() async {
    calls.add('check_in');
    attendanceDays.add('2026-12-09');
    return Attendance.fromJson(_attendance('출석 완료! 3일 연속이에요.'));
  }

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
  Future<Lifetime> lifetime(String profileId) async {
    calls.add('lifetime:$profileId');
    return Lifetime.fromJson(fixture('lifetime'));
  }

  @override
  Future<TarotResult> tarotToday() async {
    calls.add('tarot_today');
    return TarotResult.fromJson(fixture('tarot_today'));
  }

  @override
  Future<TarotResult> tarotDraw() async {
    calls.add('tarot_draw');
    return TarotResult.fromJson(fixture('tarot_three'));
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
}
