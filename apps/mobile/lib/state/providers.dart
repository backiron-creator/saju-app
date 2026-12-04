import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api.dart';
import '../core/config.dart';
import '../core/token_store.dart';
import '../models/models.dart';

/// 테스트에서는 MemoryTokenStore 로 바꿔 끼운다.
final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

final apiBaseUrlProvider = Provider<String>((ref) => AppConfig.apiBaseUrl);

final apiProvider = Provider<Api>((ref) => Api(
      ref.watch(apiBaseUrlProvider),
      ref.watch(tokenStoreProvider),
      onSignedOut: () => ref.read(authProvider.notifier).markSignedOut(),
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
  }

  Future<void> login(String email, String password) async {
    await ref.read(apiProvider).login(email, password);
    _reset();
    state = AuthStatus.signedIn;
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
  }

  /// 서버에 로그아웃 API 가 아직 없어 기기의 토큰만 지운다(가정: 1차는 이것으로 충분).
  Future<void> logout() async {
    await ref.read(tokenStoreProvider).clear();
    markSignedOut();
  }

  Future<void> withdraw() async {
    await ref.read(apiProvider).withdraw();
    markSignedOut();
  }

  void markSignedOut() {
    _reset();
    state = AuthStatus.signedOut;
  }

  void _reset() {
    ref.invalidate(profilesProvider);
    ref.invalidate(selectedProfileIdProvider);
  }
}

final authProvider = NotifierProvider<AuthController, AuthStatus>(AuthController.new);

class ProfilesController extends AsyncNotifier<List<Profile>> {
  @override
  Future<List<Profile>> build() => ref.read(apiProvider).profiles();

  Future<Profile> create(ProfileInput input) async {
    final p = await ref.read(apiProvider).createProfile(input);
    await _reload();
    ref.read(selectedProfileIdProvider.notifier).select(p.id);
    return p;
  }

  Future<Profile> edit(String id, ProfileInput input) async {
    final p = await ref.read(apiProvider).updateProfile(id, input);
    ref.invalidate(sajuProvider(id));
    ref.invalidate(fortuneProvider);
    await _reload();
    return p;
  }

  Future<void> remove(String id) async {
    await ref.read(apiProvider).deleteProfile(id);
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
