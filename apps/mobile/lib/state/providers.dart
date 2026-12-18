import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api.dart';
import '../core/config.dart';
import '../core/push.dart';
import '../core/social_login.dart';
import '../core/token_store.dart';
import '../models/ai.dart';
import '../models/engage.dart';
import '../models/mbti.dart';
import '../models/missions.dart';
import '../models/models.dart';
import '../models/newyear.dart';
import '../models/reading.dart';
import 'billing.dart';

export 'billing.dart';

/// 테스트에서는 MemoryTokenStore 로 바꿔 끼운다.
final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

/// 서버 주소. 기본은 빌드할 때 넣은 값(AppConfig.apiBaseUrl)이고,
/// 앱의 "서버 주소" 화면에서 바꾸면 기기에 저장해 다음 실행에도 쓴다(알파 시험용).
class ApiBaseUrlController extends Notifier<String> {
  static const _key = 'api_base_url';

  @override
  String build() {
    // 출시용 앱은 서버 주소 화면이 없으니, 예전 시험판에서 저장한 주소가 남아 있어도 쓰지 않는다
    if (!AppConfig.showServerSetting) return AppConfig.apiBaseUrl;
    return ref.read(sharedPrefsProvider).getString(_key) ?? AppConfig.apiBaseUrl;
  }

  /// 빈 값이면 기본 주소로 되돌린다. 주소가 바뀌면 이전 서버의 로그인은 지운다.
  Future<void> set(String url) async {
    final next = normalizeApiBaseUrl(url);
    final prefs = ref.read(sharedPrefsProvider);
    if (next.isEmpty || next == AppConfig.apiBaseUrl) {
      await prefs.remove(_key);
    } else {
      await prefs.setString(_key, next);
    }
    final value = next.isEmpty ? AppConfig.apiBaseUrl : next;
    if (value == state) return;
    state = value;
    await ref.read(authProvider.notifier).logout();
  }
}

/// "192.168.0.5:8000" 처럼 줄여 써도 http://…/api/v1 로 채운다.
String normalizeApiBaseUrl(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return '';
  if (!s.contains('://')) s = 'http://$s';
  while (s.endsWith('/')) {
    s = s.substring(0, s.length - 1);
  }
  if (!s.endsWith('/api/v1')) s = '$s/api/v1';
  return s;
}

final apiBaseUrlProvider = NotifierProvider<ApiBaseUrlController, String>(ApiBaseUrlController.new);

final apiProvider = Provider<Api>((ref) => Api(
      ref.watch(apiBaseUrlProvider),
      ref.watch(tokenStoreProvider),
      onSignedOut: (reason) => ref.read(authProvider.notifier).markSignedOut(reason: reason),
    ));

enum AuthStatus { unknown, signedOut, signedIn }

class AuthController extends Notifier<AuthStatus> {
  @override
  AuthStatus build() {
    _load();
    return AuthStatus.unknown;
  }

  Future<void> _load() async {
    final t = await ref.read(tokenStoreProvider).read();
    state = t == null ? AuthStatus.signedOut : AuthStatus.signedIn;
    if (t != null) {
      unawaited(ref.read(pushControllerProvider).syncDevice());
      unawaited(ref.read(billingControllerProvider).start()); // 못 끝낸 결제가 있으면 포인트 받기
    }
  }

  Future<void> login(String email, String password) async {
    await ref.read(apiProvider).login(email, password);
    ref.read(signOutNoticeProvider.notifier).set(null);
    _reset();
    state = AuthStatus.signedIn;
    unawaited(ref.read(pushControllerProvider).syncDevice());
    unawaited(ref.read(billingControllerProvider).start());
  }

  Future<void> signup({
    required String email,
    required String password,
    required DateTime birthDate,
    required bool terms,
    required bool privacy,
    required bool marketing,
    required bool aiTransfer,
  }) async {
    await ref.read(apiProvider).signup(
        email: email,
        password: password,
        birthDate: birthDate,
        terms: terms,
        privacy: privacy,
        marketing: marketing,
        aiTransfer: aiTransfer);
    _reset();
    state = AuthStatus.signedIn;
    unawaited(ref.read(pushControllerProvider).syncDevice());
    unawaited(ref.read(billingControllerProvider).start());
  }

  /// 간편 로그인. 처음인 사람이면 ApiException(code: SIGNUP_REQUIRED)을 던진다 → 화면이 동의를 받아
  /// [birthDate] 등과 함께 다시 부른다.
  Future<void> socialLogin(
    SocialPending p, {
    DateTime? birthDate,
    bool terms = false,
    bool privacy = false,
    bool marketing = false,
    bool aiTransfer = false,
  }) async {
    await ref.read(apiProvider).socialLogin(p.provider.name, p.token,
        birthDate: birthDate, terms: terms, privacy: privacy, marketing: marketing, aiTransfer: aiTransfer);
    ref.read(signOutNoticeProvider.notifier).set(null);
    _reset();
    state = AuthStatus.signedIn;
    unawaited(ref.read(pushControllerProvider).syncDevice());
    unawaited(ref.read(billingControllerProvider).start());
  }

  /// 서버에 로그아웃 API 가 아직 없어 기기의 토큰만 지운다(가정: 1차는 이것으로 충분).
  Future<void> logout() async {
    await ref.read(pushControllerProvider).forgetDevice(); // 이 휴대폰으로 더는 알림이 오지 않게
    await ref.read(tokenStoreProvider).clear();
    await ref.read(socialAuthProvider).signOut(); // 다음에 다른 카카오·구글 계정을 고를 수 있게
    markSignedOut();
  }

  Future<void> withdraw() async {
    await ref.read(apiProvider).withdraw();
    markSignedOut();
  }

  /// reason 이 있으면(서버가 로그인을 거절해 풀린 경우) 로그인 화면에 까닭을 보여 준다.
  void markSignedOut({String? reason}) {
    _reset();
    ref.read(signOutNoticeProvider.notifier).set(reason == null ? null : '로그인이 풀렸어요. 다시 로그인해 주세요. ($reason)');
    state = AuthStatus.signedOut;
  }

  void _reset() {
    ref.invalidate(profilesProvider);
    ref.invalidate(selectedProfileIdProvider);
    ref.invalidate(compatListProvider);
    ref.invalidate(savedListProvider);
    ref.invalidate(inquiriesProvider);
    ref.invalidate(attendanceProvider);
    ref.invalidate(walletProvider);
    ref.invalidate(catalogProvider);
    ref.invalidate(aiStatusProvider);
    ref.invalidate(familyProvider);
    ref.invalidate(diaryProvider);
    ref.invalidate(wishBoardProvider);
    unawaited(ref.read(billingControllerProvider).stop());
  }
}

final authProvider = NotifierProvider<AuthController, AuthStatus>(AuthController.new);

// ---- 오늘의 운세 알림(오전·오후) ----

/// 테스트에서는 가짜로 바꿔 끼운다.
final pushServiceProvider = Provider<PushService>((ref) => FirebasePushService());

/// 이 휴대폰의 알림 토큰을 서버에 알려 두고(로그인할 때·토큰이 바뀔 때), 로그아웃 때 지운다.
/// 실패해도 앱 사용은 막지 않는다.
class PushController {
  PushController(this.ref) {
    _sub = ref.read(pushServiceProvider).onTokenRefresh.listen((t) async {
      if (ref.read(authProvider) == AuthStatus.signedIn) await _register(t);
    });
    ref.onDispose(() => _sub?.cancel());
  }

  final Ref ref;
  StreamSubscription<String>? _sub;

  Future<void> syncDevice() async {
    final push = ref.read(pushServiceProvider);
    if (!await push.available()) return;
    final t = await push.token();
    if (t != null) await _register(t);
    // 앱을 다시 깔면 휴대폰의 알림 허용이 초기화된다. 서버에 운세 알림(오전·오후)이 켜져 있으면 다시 허용을 묻는다
    // (이미 허용했거나 거절했으면 안드로이드가 창을 띄우지 않는다).
    try {
      if ((await ref.read(apiProvider).notificationSettings()).anyOn) await push.requestPermission();
    } catch (_) {}
  }

  Future<void> forgetDevice() async {
    try {
      final push = ref.read(pushServiceProvider);
      if (!await push.available()) return;
      final t = await push.token();
      if (t != null) await ref.read(apiProvider).removeDevice(t);
    } catch (_) {}
  }

  Future<void> _register(String token) async {
    try {
      await ref.read(apiProvider).registerDevice(token);
    } catch (_) {}
  }
}

final pushControllerProvider = Provider<PushController>(PushController.new);

final pushAvailableProvider = FutureProvider<bool>((ref) => ref.read(pushServiceProvider).available());

final notificationSettingsProvider = FutureProvider<NotificationSettings>(
  (ref) => ref.read(apiProvider).notificationSettings(),
);

/// 로그인이 저절로 풀렸을 때 로그인 화면에 띄울 안내
class SignOutNotice extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? v) => state = v;
}

final signOutNoticeProvider = NotifierProvider<SignOutNotice, String?>(SignOutNotice.new);

class ProfilesController extends AsyncNotifier<List<Profile>> {
  @override
  Future<List<Profile>> build() => ref.read(apiProvider).profiles();

  Future<Profile> create(ProfileInput input, {bool select = true}) async {
    final p = await ref.read(apiProvider).createProfile(input);
    await _reload();
    if (select) ref.read(selectedProfileIdProvider.notifier).select(p.id);
    return p;
  }

  Future<Profile> edit(String id, ProfileInput input) async {
    final p = await ref.read(apiProvider).updateProfile(id, input);
    ref.invalidate(sajuProvider(id));
    ref.invalidate(readingProvider(id));
    ref.invalidate(fortuneProvider);
    ref.invalidate(newyearProvider);
    ref.invalidate(compatListProvider);
    ref.invalidate(compatProvider);
    await _reload();
    return p;
  }

  Future<void> remove(String id) async {
    await ref.read(apiProvider).deleteProfile(id);
    ref.invalidate(compatListProvider);
    ref.invalidate(savedListProvider);
    await _reload();
  }

  Future<void> _reload() async {
    state = AsyncData(await ref.read(apiProvider).profiles());
  }
}

final profilesProvider =
    AsyncNotifierProvider<ProfilesController, List<Profile>>(ProfilesController.new);

/// 홈 위쪽 칩에서 고른 프로필. 고르지 않았으면 첫 번째(대개 본인).
class SelectedProfileId extends Notifier<String?> {
  @override
  String? build() => null;
  void select(String id) => state = id;
}

final selectedProfileIdProvider =
    NotifierProvider<SelectedProfileId, String?>(SelectedProfileId.new);

final selectedProfileProvider = Provider<Profile?>((ref) {
  final list = ref.watch(profilesProvider).value;
  if (list == null || list.isEmpty) return null;
  final id = ref.watch(selectedProfileIdProvider);
  return list.firstWhere((p) => p.id == id, orElse: () => list.first);
});

final sajuProvider = FutureProvider.family<SajuResult, String>(
    (ref, profileId) => ref.read(apiProvider).saju(profileId));

typedef FortuneQuery = ({String profileId, Period period, DateTime date});

final fortuneProvider = FutureProvider.family<Fortune, FortuneQuery>(
    (ref, q) => ref.read(apiProvider).fortune(q.profileId, q.period, q.date));

/// 사주 자세한 풀이(기본 풀이·오행·용신·격국·십성·신살·인생 흐름·대운·세운)
/// 신년운세 깊게 보기(합·충, 12신살·12운성·귀인, 학업·계약, 달별 분야)
final newyearProvider = FutureProvider.family<NewYearDeep, ({String profileId, int year})>(
    (ref, q) => ref.read(apiProvider).newyear(q.profileId, q.year));

final readingProvider =
    FutureProvider.family<SajuReading, String>((ref, profileId) => ref.read(apiProvider).reading(profileId));

/// MBTI × 사주 × 타로 함께 보기
final mbtiProvider = FutureProvider.family<MbtiReading, ({String profileId, String? type})>(
    (ref, q) => ref.read(apiProvider).mbti(q.profileId, q.type));

/// 프로필별로 고른 MBTI(기기 저장). null 이면 아직 안 골랐고, '' 이면 "몰라요"
String? savedMbti(WidgetRef ref, String profileId) => ref.read(sharedPrefsProvider).getString('mbti_$profileId');

Future<void> saveMbti(WidgetRef ref, String profileId, String type) =>
    ref.read(sharedPrefsProvider).setString('mbti_$profileId', type);

final lifetimeProvider =
    FutureProvider.family<Lifetime, String>((ref, profileId) => ref.read(apiProvider).lifetime(profileId));

/// 출석 현황. month 가 null 이면 이번 달.
final attendanceProvider =
    FutureProvider.family<Attendance, String?>((ref, month) => ref.read(apiProvider).attendance(month: month));

/// 오운완: 오늘의 운세를 다 불러오면 운세 화면이 이것을 본다(키 = 한국 날짜 yyyy-MM-dd, 날마다 한 번).
/// 이벤트가 켜져 있고 아직 도장이 없으면 via=fortune 으로 찍고, 이미 있으면 현황만. 이벤트가 꺼져 있으면 null.
final ounwanStampProvider = FutureProvider.family<Attendance?, String>((ref, day) async {
  final api = ref.read(apiProvider);
  final now = await api.attendance();
  if (!now.ounwanOn) return null;
  if (now.checkedToday) return now;
  final r = await api.checkIn(fromFortune: true);
  ref.invalidate(attendanceProvider);
  ref.invalidate(walletProvider);
  return r;
});

/// 하루 세 번 운세 미션 현황(출석 화면 등 보기만)
final missionsProvider = FutureProvider<Missions>((ref) => ref.read(apiProvider).missions());

/// 오늘의 운세를 다 불러오면 운세 화면이 이것을 본다(키 = 날짜+시간대, 시간대마다 한 번).
/// 지금 시간대 미션이 열려 있으면 완료를 보내고, 아니면 현황만. 꺼져 있거나 문제가 있으면 null.
final missionStampProvider = FutureProvider.family<Missions?, String>((ref, key) async {
  final api = ref.read(apiProvider);
  try {
    final now = await api.missions();
    if (!now.enabled) return null;
    final open = now.slots.where((s) => s.slot == now.current && s.state == 'open');
    if (open.isEmpty) return now;
    final r = await api.doMission(open.first.slot);
    ref.invalidate(missionsProvider);
    ref.invalidate(walletProvider);
    return r;
  } catch (_) {
    return null;
  }
});

typedef TojeongQuery = ({String profileId, int year});

final tojeongProvider = FutureProvider.family<Tojeong, TojeongQuery>(
    (ref, q) => ref.read(apiProvider).tojeong(q.profileId, q.year));

final zodiacProvider = FutureProvider.family<Zodiac, DateTime>((ref, d) => ref.read(apiProvider).zodiac(d));

final tarotTodayProvider = FutureProvider<TarotResult>((ref) => ref.read(apiProvider).tarotToday());
final tarotMonthProvider = FutureProvider<TarotResult>((ref) => ref.read(apiProvider).tarotMonth());
final tarotThemesProvider = FutureProvider<List<TarotTheme>>((ref) => ref.read(apiProvider).tarotThemes());

/// 뽑기 종류(켈틱 크로스 가격·오늘 열었는지). 예전 서버라 못 받으면 기본 목록.
final tarotSpreadsProvider = FutureProvider<TarotSpreads>((ref) async {
  try {
    return await ref.read(apiProvider).tarotSpreads();
  } catch (_) {
    return TarotSpreads.fallback;
  }
});

/// 카드 사전 78장
final tarotCardsProvider = FutureProvider<List<TarotDictEntry>>((ref) => ref.read(apiProvider).tarotCards());

typedef DreamQuery = ({String q, String? category});

final dreamsProvider = FutureProvider.family<DreamResult, DreamQuery>(
    (ref, q) => ref.read(apiProvider).dreams(q: q.q, category: q.category));

final compatListProvider = FutureProvider<List<CompatBrief>>((ref) => ref.read(apiProvider).compatibilityList());

final compatProvider =
    FutureProvider.family<Compatibility, String>((ref, id) => ref.read(apiProvider).compatibility(id));

final savedListProvider = FutureProvider<List<SavedBrief>>((ref) => ref.read(apiProvider).savedList());

final savedProvider = FutureProvider.family<SavedItem, String>((ref, id) => ref.read(apiProvider).saved(id));

final faqsProvider = FutureProvider<List<Faq>>((ref) => ref.read(apiProvider).faqs());

final legalDocProvider = FutureProvider.family<LegalDoc, String>((ref, kind) => ref.read(apiProvider).legalDoc(kind));

/// 상호·대표자·고객센터 이메일 등(운영자 웹 > 사업자 정보·약관)
final businessInfoProvider = FutureProvider<Map<String, String>>((ref) => ref.read(apiProvider).businessInfo());

final inquiriesProvider = FutureProvider<List<Inquiry>>((ref) => ref.read(apiProvider).inquiries());

final inquiryProvider = FutureProvider.family<Inquiry, int>((ref, id) => ref.read(apiProvider).inquiry(id));

final noticesProvider = FutureProvider<List<Notice>>((ref) => ref.read(apiProvider).notices());

/// main() 에서 미리 읽어 넣는다(라우터가 바로 써야 해서)
final sharedPrefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError());

/// 온보딩을 본 적 있는지(기기 저장)
bool onboardingSeen(Ref ref) => ref.read(sharedPrefsProvider).getBool('onboarding_seen') ?? false;

Future<void> markOnboardingSeen(WidgetRef ref) =>
    ref.read(sharedPrefsProvider).setBool('onboarding_seen', true);

/// 한국 날짜 기준 오늘(서버도 한국 날짜로 운세를 계산한다)
DateTime todayKst() {
  final n = DateTime.now().toUtc().add(const Duration(hours: 9));
  return DateTime(n.year, n.month, n.day);
}

/// AI 사주 상담 상태(공개 여부·가격·오늘 쓴 질문 수·동의)
final aiStatusProvider = FutureProvider<AiStatus>((ref) => ref.read(apiProvider).aiStatus());

/// 이 프로필로 나눈 AI 상담 대화 목록
final aiChatsProvider =
    FutureProvider.family<List<AiChatBrief>, String>((ref, profileId) => ref.read(apiProvider).aiChats(profileId: profileId));

// ---- 앱 활성화 ----

final familyProvider = FutureProvider<FamilyToday>((ref) {
  ref.watch(profilesProvider.select((p) => p.value?.length)); // 사람을 더하거나 지우면 다시
  return ref.read(apiProvider).familyToday();
});

/// 운세 일기: (프로필, 달 'yyyy-MM' 또는 null=이번 달)
final diaryProvider = FutureProvider.family<Diary, ({String profileId, String? month})>(
    (ref, q) => ref.read(apiProvider).diary(q.profileId, q.month));

final taeilProvider = FutureProvider.family<Taeil, ({String profileId, String purpose})>(
    (ref, q) => ref.read(apiProvider).taeil(q.profileId, q.purpose));

final zodiacWeeklyProvider = FutureProvider.family<ZodiacWeekly, DateTime>(
    (ref, d) => ref.read(apiProvider).zodiacWeekly(d));

final wishBoardProvider = FutureProvider<WishBoard>((ref) => ref.read(apiProvider).wishBoard());
