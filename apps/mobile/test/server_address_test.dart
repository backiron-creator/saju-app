import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saju_app/core/config.dart';
import 'package:saju_app/core/token_store.dart';
import 'package:saju_app/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('서버 주소를 바꾸면 기기에 저장하고, 이전 서버 로그인은 지운다', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = MemoryTokenStore();
    await store.write(const Tokens('a', 'r'));
    final c = ProviderContainer(overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      tokenStoreProvider.overrideWithValue(store),
    ]);
    addTearDown(c.dispose);

    expect(c.read(apiBaseUrlProvider), AppConfig.apiBaseUrl);
    await c.read(apiBaseUrlProvider.notifier).set('192.168.0.5:8000');
    expect(c.read(apiBaseUrlProvider), 'http://192.168.0.5:8000/api/v1');
    expect(prefs.getString('api_base_url'), 'http://192.168.0.5:8000/api/v1');
    expect(await store.read(), isNull);
    expect(c.read(authProvider), AuthStatus.signedOut);

    // 같은 주소를 다시 저장하면 로그인은 그대로
    await store.write(const Tokens('b', 'r2'));
    await c.read(apiBaseUrlProvider.notifier).set('http://192.168.0.5:8000/api/v1');
    expect(await store.read(), isNotNull);

    // 기본값으로 되돌리기
    await c.read(apiBaseUrlProvider.notifier).set('');
    expect(c.read(apiBaseUrlProvider), AppConfig.apiBaseUrl);
    expect(prefs.getString('api_base_url'), isNull);
  });
}
